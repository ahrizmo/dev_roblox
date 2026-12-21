"""Exporte un monstre voxel (.blend de voxel_kit) en maillages texturés pour Roblox : un maillage par articulation
(groupe <Nom>_Grp), la texture pixel de chaque bloc cuite dans une seule image (atlas), et un maillage « _Glow » par
articulation pour les blocs lumineux (rendus en Neon dans Roblox, sans texture).

Usage (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \\
      assets\\monsters\\primordial_wyrm\\primordial_wyrm.blend --python tools\\blender\\export_monster_mesh.py -- \\
      <dossier de sortie> <Id> <Collection> <échelle> [blocs à lumière séparés par des virgules] [taille de l'atlas]

Sorties dans <dossier> : <Id>.glb (à publier en asset Model), <Id>_atlas.png (copie de contrôle de la texture),
<Id>_mesh.json (position, taille, pivot de chaque maillage dans le repère Roblox, lu par make_monster_mesh_data.py).
Repère Roblox : (x, y, z) Blender -> (-x, z, y) × échelle, comme export_voxel_model.py (sol à Y = 0).
"""

import json
import os
import sys

import bpy
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1 :]
OUT, MODEL_ID, COLLECTION, SCALE = os.path.abspath(argv[0]), argv[1], argv[2], float(argv[3])
LIGHT_BLOCKS = set(argv[4].split(",")) if len(argv) > 4 and argv[4] else set()
ATLAS = int(argv[5]) if len(argv) > 5 else 1024
os.makedirs(OUT, exist_ok=True)


def to_rbx(v):
    return [-v.x * SCALE, v.z * SCALE, v.y * SCALE]


def is_glow(mat):
    if mat is None or not mat.use_nodes:
        return False
    bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    return bsdf is not None and bsdf.inputs["Emission Strength"].default_value > 0


def hex_of(mat):
    c = mat.diffuse_color
    return "".join("%02x" % round(max(0, min(1, x)) ** (1 / 2.2) * 255) for x in c[:3])


scene = bpy.context.scene
col = bpy.data.collections[COLLECTION]
groups = [g for g in col.all_objects if g.type == "EMPTY" and g.name.endswith("_Grp")]
scene.frame_set(1)  # image 1 = pose de repos

# 1. un objet joint par (articulation, normal / lumineux), en coordonnées monde, sans biseau
built = []
for g in groups:
    gname = g.name[: -len("_Grp")]
    kids = [o for o in g.children if o.type == "MESH"]
    for glow in (False, True):
        parts = [o for o in kids if is_glow(o.active_material) == glow]
        if not parts:
            continue
        lights = [o for o in parts if o.name in LIGHT_BLOCKS]
        light_pos = [to_rbx(o.matrix_world.translation) for o in lights]
        copies = []
        for o in parts:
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
        bpy.ops.object.join()
        j = bpy.context.view_layer.objects.active
        j.name = f"{MODEL_ID}_{gname}" + ("_Glow" if glow else "")
        j.data.name = j.name
        # origine au centre de la boîte englobante (Roblox recentre les maillages sur leur boîte)
        ws = [j.matrix_world @ v.co for v in j.data.vertices]
        lo = Vector((min(v.x for v in ws), min(v.y for v in ws), min(v.z for v in ws)))
        hi = Vector((max(v.x for v in ws), max(v.y for v in ws), max(v.z for v in ws)))
        center = (lo + hi) / 2
        for v in j.data.vertices:
            v.co -= center
        j.location = center
        d = hi - lo
        built.append(
            {
                "obj": j,
                "name": j.name,
                "group": gname,
                "glow": glow,
                "color": hex_of(parts[0].active_material),
                "center": to_rbx(center),
                "size": [d.x * SCALE, d.z * SCALE, d.y * SCALE],
                "pivot": to_rbx(Vector(g["world"])),
                "lights": light_pos,
                "tris": sum(len(p.vertices) - 2 for p in j.data.polygons),
            }
        )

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
bpy.context.view_layer.objects.active = normal[0]
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.003, area_weight=0.0, scale_to_bounds=False)
bpy.ops.uv.pack_islands(margin=0.003, rotate=True)
bpy.ops.object.mode_set(mode="OBJECT")

# 3. cuisson de la couleur (texture pixel projetée) dans l'atlas
atlas = bpy.data.images.new(f"{MODEL_ID}_atlas", ATLAS, ATLAS)
for m in bpy.data.materials:
    if not m.use_nodes:
        continue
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
