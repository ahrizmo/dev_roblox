"""Exporte un monstre voxel (.blend de voxel_kit) en maillages texturés pour Roblox : un maillage par articulation
(groupe <Nom>_Grp), la texture pixel de chaque bloc cuite dans une seule image (atlas), et un maillage « _Glow » par
articulation pour les blocs lumineux (rendus en Neon dans Roblox, sans texture).

Usage (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \\
      assets\\monsters\\primordial_wyrm\\primordial_wyrm.blend --python tools\\blender\\export_monster_mesh.py -- \\
      <dossier de sortie> <Id> <Collection> <échelle> [blocs à lumière séparés par des virgules] [taille de l'atlas] [force des ombres 0..1] [émission minimale d'un bloc lumineux]

Sorties dans <dossier> : <Id>.glb (à publier en asset Model), <Id>_atlas.png (copie de contrôle de la texture),
<Id>_mesh.json (position, taille, pivot de chaque maillage dans le repère Roblox, lu par make_monster_mesh_data.py).
Repère Roblox : (x, y, z) Blender -> (-x, z, y) × échelle, comme export_voxel_model.py (sol à Y = 0).
"""

import json
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1 :]
OUT, MODEL_ID, COLLECTION, SCALE = os.path.abspath(argv[0]), argv[1], argv[2], float(argv[3])
LIGHT_BLOCKS = set(argv[4].split(",")) if len(argv) > 4 and argv[4] else set()
ATLAS = int(argv[5]) if len(argv) > 5 else 1024
AO = float(argv[6]) if len(argv) > 6 else 0.5  # force des ombres cuites (0 = sans)
GLOW_MIN = float(argv[7]) if len(argv) > 7 else 0.0  # en dessous, le bloc est cuit dans l'atlas (familiers : 0.3)
os.makedirs(OUT, exist_ok=True)


def to_rbx(v):
    return [-v.x * SCALE, v.z * SCALE, v.y * SCALE]


def is_glow(mat):
    if mat is None or not mat.use_nodes:
        return False
    bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    return bsdf is not None and bsdf.inputs["Emission Strength"].default_value > GLOW_MIN


def hex_of(mat):
    c = mat.diffuse_color
    return "".join("%02x" % round(max(0, min(1, x)) ** (1 / 2.2) * 255) for x in c[:3])


scene = bpy.context.scene
col = bpy.data.collections[COLLECTION]
groups = [g for g in col.all_objects if g.type == "EMPTY" and g.name.endswith("_Grp")]
scene.frame_set(1)  # image 1 = pose de repos

# 1. par articulation : tout joindre en coordonnées monde (sans biseau), puis séparer les faces normales et les faces
#    lumineuses (un maillage par couleur lumineuse : un MeshPart Neon n'a qu'une couleur)
def world_center(o):
    ws = [o.matrix_world @ v.co for v in o.data.vertices]
    return (Vector([min(v[i] for v in ws) for i in range(3)]) + Vector([max(v[i] for v in ws) for i in range(3)])) / 2


def keep_faces(o, wanted):
    """Ne garde que les faces dont le matériau est dans `wanted`."""
    names = {i for i, m in enumerate(o.data.materials) if m in wanted}
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index not in names], context="FACES")
    bm.to_mesh(o.data)
    bm.free()


built = []
for g in groups:
    gname = g.name[: -len("_Grp")]
    kids = [o for o in g.children if o.type == "MESH"]
    if not kids:
        continue
    lights = {}
    copies = []
    for o in kids:
        if o.name in LIGHT_BLOCKS:
            glow_mat = next((m for m in o.data.materials if is_glow(m)), None)
            lights.setdefault(glow_mat, []).append(to_rbx(world_center(o)))
        c = o.copy()
        c.data = o.data.copy()
        for m in list(c.modifiers):
            c.modifiers.remove(m)
        c.parent = None
        c.matrix_world = o.matrix_world.copy()
        scene.collection.objects.link(c)
        copies.append(c)
    bpy.ops.object.select_all(action="DESELECT")
    for c in copies:
        c.select_set(True)
    bpy.context.view_layer.objects.active = copies[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(copies) > 1:
        bpy.ops.object.join()
    joined = bpy.context.view_layer.objects.active
    used = {joined.data.materials[p.material_index] for p in joined.data.polygons}
    glows = [m for m in dict.fromkeys(joined.data.materials) if m in used and is_glow(m)]
    normal_mats = [m for m in used if not is_glow(m)]
    sets = ([(None, normal_mats)] if normal_mats else []) + [(m, [m]) for m in glows]
    for glow, wanted in sets:
        j = joined.copy()
        j.data = joined.data.copy()
        scene.collection.objects.link(j)
        keep_faces(j, wanted)
        rank = glows.index(glow) + 1 if glow else 0
        j.name = f"{MODEL_ID}_{gname}" + (f"_Glow{rank if rank > 1 else ''}" if glow else "")
        j.data.name = j.name
        # origine au centre de la boîte englobante (Roblox recentre les maillages sur leur boîte)
        ws = [j.matrix_world @ v.co for v in j.data.vertices]
        lo = Vector([min(v[i] for v in ws) for i in range(3)])
        hi = Vector([max(v[i] for v in ws) for i in range(3)])
        center = (lo + hi) / 2
        for v in j.data.vertices:
            v.co = j.matrix_world @ v.co - center
        j.matrix_world = Matrix.Translation(center)
        d = hi - lo
        built.append(
            {
                "obj": j,
                "name": j.name,
                "group": gname,
                "glow": glow is not None,
                "color": hex_of(glow or normal_mats[0]),
                "center": to_rbx(center),
                "size": [d.x * SCALE, d.z * SCALE, d.y * SCALE],
                "pivot": to_rbx(Vector(g["world"])),
                "lights": lights.get(glow, []),
                "tris": sum(len(p.vertices) - 2 for p in j.data.polygons),
            }
        )
    bpy.data.objects.remove(joined)
missing = LIGHT_BLOCKS - {o.name for o in col.all_objects}
if missing:
    raise SystemExit(f"Error: blocs à lumière introuvables : {missing}")

# masquer tout le reste (rendu de cuisson et export ne prennent que les objets joints)
for o in list(scene.objects):
    if o not in [b["obj"] for b in built]:
        o.hide_render = True
        o.hide_set(True)

# 2. UV de tous les maillages normaux dans un même atlas
normal = [b["obj"] for b in built if not b["glow"]]
bpy.ops.object.select_all(action="DESELECT")
for o in normal:
    o.select_set(True)
    layer = o.data.uv_layers.new(name="atlas")  # la couche « paint » de mesh_kit sert encore à la cuisson
    o.data.uv_layers.active = layer
    layer.active_render = True
bpy.context.view_layer.objects.active = normal[0]
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.0015, area_weight=0.0, scale_to_bounds=False)
bpy.ops.uv.pack_islands(margin=0.0015, rotate=True)
bpy.ops.object.mode_set(mode="OBJECT")

# 3. cuisson de la couleur (texture pixel projetée) dans l'atlas
atlas = bpy.data.images.new(f"{MODEL_ID}_atlas", ATLAS, ATLAS)
for m in bpy.data.materials:
    if not m.use_nodes:
        continue
    for n in m.node_tree.nodes:
        if n.type == "BSDF_PRINCIPLED":  # un métal n'a pas de couleur diffuse : il serait cuit en noir
            for link in list(n.inputs["Metallic"].links):
                m.node_tree.links.remove(link)
            n.inputs["Metallic"].default_value = 0
    node = m.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = atlas
    node.interpolation = "Closest"
    m.node_tree.nodes.active = node
scene.render.engine = "CYCLES"
scene.cycles.samples = 1
scene.cycles.device = "CPU"
bake = scene.render.bake
bake.use_pass_direct = False
bake.use_pass_indirect = False
bake.use_pass_color = True
bake.margin = 3
bpy.ops.object.bake(type="DIFFUSE", use_clear=True)

# ombres de contact (occlusion ambiante) mêlées à la couleur : volumes lisibles sous la lumière de Roblox
if AO > 0:
    top = max(b["obj"].location.z + b["obj"].dimensions.z / 2 for b in built)
    scene.world.light_settings.distance = top * 0.12
    shadow = bpy.data.images.new(f"{MODEL_ID}_ao", ATLAS, ATLAS)
    for m in bpy.data.materials:
        if m.use_nodes and m.node_tree.nodes.active and m.node_tree.nodes.active.type == "TEX_IMAGE":
            m.node_tree.nodes.active.image = shadow
    scene.cycles.samples = 24
    bpy.ops.object.bake(type="AO", use_clear=True)
    c = np.array(atlas.pixels[:], dtype=np.float32).reshape(-1, 4)
    k = np.array(shadow.pixels[:], dtype=np.float32).reshape(-1, 4)
    c[:, :3] *= 1 - AO + AO * k[:, :1]
    atlas.pixels.foreach_set(c.ravel())
atlas.filepath_raw = os.path.join(OUT, f"{MODEL_ID}_atlas.png")
atlas.file_format = "PNG"
atlas.save()

# 4. matériaux simples pour l'export : atlas pour les maillages normaux, couleur unie pour les lumineux
tex_mat = bpy.data.materials.new(f"{MODEL_ID}_Atlas")
nt = tex_mat.node_tree
bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
img = nt.nodes.new("ShaderNodeTexImage")
img.image = atlas
img.interpolation = "Closest"
nt.links.new(img.outputs["Color"], bsdf.inputs["Base Color"])
bsdf.inputs["Roughness"].default_value = 0.8
for b in built:
    o = b["obj"]
    for layer in [u.name for u in o.data.uv_layers if u.name != "atlas"]:
        o.data.uv_layers.remove(o.data.uv_layers[layer])
    while o.data.color_attributes:
        o.data.color_attributes.remove(o.data.color_attributes[0])
    o.data.materials.clear()
    if b["glow"]:
        gm = bpy.data.materials.new(o.name + "_Mat")
        gb = next(n for n in gm.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        gb.inputs["Base Color"].default_value = (*[int(b["color"][i : i + 2], 16) / 255 for i in (0, 2, 4)], 1)
        o.data.materials.append(gm)
    else:
        o.data.materials.append(tex_mat)

bpy.ops.object.select_all(action="DESELECT")
for b in built:
    b["obj"].hide_set(False)
    b["obj"].select_set(True)
glb = os.path.join(OUT, f"{MODEL_ID}.glb")
bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", use_selection=True, export_apply=True,
                          export_image_format="AUTO")

meta = [{k: v for k, v in b.items() if k != "obj"} for b in built]
with open(os.path.join(OUT, f"{MODEL_ID}_mesh.json"), "w", encoding="utf-8") as f:
    json.dump({"id": MODEL_ID, "scale": SCALE, "meshes": meta}, f, indent=1)
print("MESH_EXPORT", MODEL_ID, len(meta), "maillages,", sum(m["tris"] for m in meta), "triangles ->", glb)
for m in meta:
    print("  ", m["name"], m["tris"], "tris", "glow" if m["glow"] else "")
