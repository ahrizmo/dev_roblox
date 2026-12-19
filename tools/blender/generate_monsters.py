"""Génère les modèles (lisses, détaillés) des monstres de Hook Hunters avec Blender (sans interface).

Usage (depuis la racine du repo) :
    blender --background --factory-startup --python tools/blender/generate_monsters.py -- <dossier_sortie> <fichier_style_luau>
    ex. : ... -- assets/monsters src/server/World/MonsterModelStyle.luau

Produit pour chaque monstre :
- <sortie>/fbx/<Id>.fbx            à importer dans Studio (3D Importer), puis « Save to File » en
                                    assets/monsters/models/<Id>.rbxm (Rojo le place dans ServerStorage.MonsterModels) ;
- <sortie>/previews/<Id>.png       rendu de prévisualisation (+ previews/_lineup.png avec tous les monstres) ;
- le module Luau de style (couleur, matériau, rôle d'animation de chaque morceau), utilisé par MonsterBuilder.

Repère de travail : celui de Roblox (X droite, Y haut, l'avant du monstre regarde vers -Z), 1 unité = 1 stud,
origine = centre du Root du monstre. Trois marqueurs (MarkerOrigin, MarkerFront à 2 studs devant, MarkerUp à
2 studs au-dessus) permettent au jeu de retrouver orientation et échelle, quelles que soient les conversions
d'axes ou d'unités de l'import. Chaque morceau est un objet séparé (animable via Motor6D) ; les noms des morceaux
animés (WingL, Leg1, Shard1…) correspondent aux rôles d'animation du client.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

# ---------------------------------------------------------------------------------------------------------------
# Spécification des monstres (repère Roblox)
# part(nom, primitive, position, taille, couleur, matériau Roblox, rôle, rotation en degrés, options)
# primitives : sphere (ellipsoïde), spindle (fuseau pointu, cristaux), cylinder (axe vertical), cone (pointe en haut)
# Tout est lisse et finement subdivisé (choix du porteur du projet : pas de low-poly).
# ---------------------------------------------------------------------------------------------------------------


def rgb(r, g, b):
    return (r, g, b)


def part(name, prim, pos, size, color, material="SmoothPlastic", role="body", rot=(0, 0, 0), transparency=0.0,
         light=None, smooth=True):
    return {
        "name": name, "prim": prim, "pos": pos, "size": size, "color": color, "material": material,
        "role": role, "rot": rot, "transparency": transparency, "light": light, "smooth": smooth,
    }


WHITE = rgb(250, 250, 250)
BLACK = rgb(25, 25, 32)
BLUSH = rgb(255, 150, 170)


def eyes(y, z, spacing, w, h, pupil_scale=0.5, depth=0.35):
    """Yeux ovales + pupilles légèrement devant."""
    return [
        part("EyeL", "sphere", (-spacing, y, z), (w, h, depth), WHITE),
        part("EyeR", "sphere", (spacing, y, z), (w, h, depth), WHITE),
        part("PupilL", "sphere", (-spacing, y - h * 0.08, z - depth * 0.4), (w * pupil_scale, h * pupil_scale, depth * 0.5), BLACK),
        part("PupilR", "sphere", (spacing, y - h * 0.08, z - depth * 0.4), (w * pupil_scale, h * pupil_scale, depth * 0.5), BLACK),
    ]


MONSTERS = {
    "Mousselin": [
        part("Body", "sphere", (0, 0, 0), (3.4, 3.0, 3.4), rgb(96, 168, 74), "Grass"),
        part("Tuft1", "sphere", (0.7, 1.25, 0.4), (1.2, 0.8, 1.2), rgb(110, 185, 80), "Grass"),
        part("Tuft2", "sphere", (-0.8, 1.15, 0.6), (1.0, 0.7, 1.0), rgb(85, 155, 66), "Grass"),
        part("LeafStem", "cylinder", (0.1, 1.55, 0.0), (0.12, 0.6, 0.12), rgb(90, 140, 60), role="head"),
        part("Leaf", "sphere", (0.35, 2.05, 0.0), (0.15, 1.3, 0.75), rgb(160, 225, 95), role="head", rot=(0, 0, -25)),
        part("CheekL", "sphere", (-1.05, -0.15, -1.25), (0.55, 0.3, 0.15), BLUSH),
        part("CheekR", "sphere", (1.05, -0.15, -1.25), (0.55, 0.3, 0.15), BLUSH),
        part("FootL", "sphere", (-0.75, -1.45, -0.35), (0.9, 0.45, 1.1), rgb(70, 125, 55)),
        part("FootR", "sphere", (0.75, -1.45, -0.35), (0.9, 0.45, 1.1), rgb(70, 125, 55)),
        *eyes(0.4, -1.4, 0.6, 0.75, 0.9),
    ],
    "Glandouille": [
        part("Body", "sphere", (0, -0.4, 0), (3.0, 3.4, 3.0), rgb(205, 150, 80), "Wood"),
        part("Cap", "sphere", (0, 1.0, 0), (3.5, 1.6, 3.5), rgb(110, 72, 40), "Fabric"),
        part("CapRim", "cylinder", (0, 0.5, 0), (3.6, 0.35, 3.6), rgb(95, 62, 35), "Fabric"),
        part("Stem", "cylinder", (0.1, 2.0, 0), (0.3, 0.7, 0.3), rgb(85, 55, 30), "Wood", role="head", rot=(0, 0, -12)),
        part("ArmL", "sphere", (-1.55, -0.55, -0.1), (0.5, 0.9, 0.5), rgb(190, 135, 70), "Wood", role="wingL"),
        part("ArmR", "sphere", (1.55, -0.55, -0.1), (0.5, 0.9, 0.5), rgb(190, 135, 70), "Wood", role="wingR"),
        part("FootL", "sphere", (-0.65, -2.0, -0.3), (0.8, 0.4, 1.0), rgb(150, 100, 55)),
        part("FootR", "sphere", (0.65, -2.0, -0.3), (0.8, 0.4, 1.0), rgb(150, 100, 55)),
        part("CheekL", "sphere", (-0.95, -0.65, -1.2), (0.45, 0.25, 0.15), BLUSH),
        part("CheekR", "sphere", (0.95, -0.65, -1.2), (0.45, 0.25, 0.15), BLUSH),
        *eyes(-0.15, -1.3, 0.55, 0.6, 0.75),
    ],
    "Lucioline": [
        part("Abdomen", "sphere", (0, -0.15, 0.55), (1.6, 1.6, 2.2), rgb(225, 255, 120), "Neon", role="glow",
             light=rgb(210, 255, 120)),
        part("Thorax", "sphere", (0, 0.2, -0.45), (1.15, 1.0, 1.1), rgb(45, 52, 80)),
        part("Head", "sphere", (0, 0.4, -1.15), (1.15, 1.1, 1.1), rgb(55, 62, 95)),
        part("AntennaL", "cylinder", (-0.3, 1.25, -1.35), (0.08, 0.9, 0.08), rgb(45, 52, 80), role="head", rot=(0, 0, 20)),
        part("AntennaR", "cylinder", (0.3, 1.25, -1.35), (0.08, 0.9, 0.08), rgb(45, 52, 80), role="head", rot=(0, 0, -20)),
        part("AntennaTipL", "sphere", (-0.47, 1.68, -1.35), (0.28, 0.28, 0.28), rgb(225, 255, 120), "Neon", role="head"),
        part("AntennaTipR", "sphere", (0.47, 1.68, -1.35), (0.28, 0.28, 0.28), rgb(225, 255, 120), "Neon", role="head"),
        part("WingL", "sphere", (-1.1, 0.8, -0.1), (2.0, 0.06, 1.0), rgb(215, 240, 255), "Glass", role="wingL",
             rot=(0, 15, 0), transparency=0.35),
        part("WingR", "sphere", (1.1, 0.8, -0.1), (2.0, 0.06, 1.0), rgb(215, 240, 255), "Glass", role="wingR",
             rot=(0, -15, 0), transparency=0.35),
        *eyes(0.45, -1.62, 0.3, 0.38, 0.45, depth=0.2),
    ],
    "Champignard": [
        part("Stem", "sphere", (0, -1.0, 0), (1.9, 2.6, 1.9), rgb(245, 232, 205)),
        part("CapUnder", "cylinder", (0, 0.2, 0), (3.4, 0.3, 3.4), rgb(240, 200, 215)),
        part("Cap", "sphere", (0, 0.95, 0), (4.0, 2.2, 4.0), rgb(205, 60, 165)),
        part("Spot1", "sphere", (0.9, 1.75, -0.95), (0.8, 0.3, 0.8), rgb(255, 250, 240), rot=(-25, 0, -20)),
        part("Spot2", "sphere", (-1.25, 1.45, 0.35), (0.7, 0.3, 0.7), rgb(255, 250, 240), rot=(0, 0, 35)),
        part("Spot3", "sphere", (0.3, 2.05, 0.7), (0.6, 0.25, 0.6), rgb(255, 250, 240), rot=(20, 0, 0)),
        part("Spot4", "sphere", (1.45, 1.2, 0.5), (0.55, 0.25, 0.55), rgb(255, 250, 240), rot=(0, 0, -45)),
        part("FootL", "sphere", (-0.55, -2.3, -0.2), (0.8, 0.4, 1.0), rgb(220, 205, 175)),
        part("FootR", "sphere", (0.55, -2.3, -0.2), (0.8, 0.4, 1.0), rgb(220, 205, 175)),
        part("CheekL", "sphere", (-0.7, -1.0, -0.85), (0.4, 0.22, 0.12), BLUSH),
        part("CheekR", "sphere", (0.7, -1.0, -0.85), (0.4, 0.22, 0.12), BLUSH),
        *eyes(-0.55, -0.88, 0.4, 0.5, 0.65),
    ],
    "Cerfeuillu": [
        part("Body", "sphere", (0, 0.2, 0.2), (2.0, 1.9, 3.8), rgb(238, 232, 214), "Marble"),
        part("Neck", "cylinder", (0, 1.0, -1.35), (0.85, 1.4, 0.85), rgb(238, 232, 214), "Marble", rot=(-30, 0, 0)),
        part("Head", "sphere", (0, 1.75, -1.95), (1.3, 1.3, 1.7), rgb(238, 232, 214), "Marble", role="head"),
        part("Snout", "sphere", (0, 1.5, -2.7), (0.8, 0.7, 0.8), rgb(210, 200, 178), role="head"),
        part("Nose", "sphere", (0, 1.62, -3.08), (0.3, 0.22, 0.15), BLACK, role="head"),
        part("EarL", "sphere", (-0.7, 2.3, -1.8), (0.25, 0.85, 0.45), rgb(225, 215, 195), role="head", rot=(0, 0, 35)),
        part("EarR", "sphere", (0.7, 2.3, -1.8), (0.25, 0.85, 0.45), rgb(225, 215, 195), role="head", rot=(0, 0, -35)),
        # Bois : la base de chaque bois est plantée dans le haut de la tête, la branche part du tiers supérieur.
        part("AntlerL", "cylinder", (-0.35, 3.05, -1.9), (0.22, 1.5, 0.22), rgb(120, 255, 240), "Neon", role="head",
             rot=(0, 0, 20)),
        part("AntlerR", "cylinder", (0.35, 3.05, -1.9), (0.22, 1.5, 0.22), rgb(120, 255, 240), "Neon", role="head",
             rot=(0, 0, -20)),
        part("AntlerBranchL", "cylinder", (-0.81, 3.5, -1.9), (0.16, 0.85, 0.16), rgb(120, 255, 240), "Neon",
             role="head", rot=(0, 0, 65)),
        part("AntlerBranchR", "cylinder", (0.81, 3.5, -1.9), (0.16, 0.85, 0.16), rgb(120, 255, 240), "Neon",
             role="head", rot=(0, 0, -65)),
        part("Leg1", "cylinder", (-0.6, -1.3, -1.0), (0.45, 2.4, 0.45), rgb(205, 195, 172), role="legA"),
        part("Leg2", "cylinder", (0.6, -1.3, -1.0), (0.45, 2.4, 0.45), rgb(205, 195, 172), role="legB"),
        part("Leg3", "cylinder", (-0.6, -1.3, 1.3), (0.45, 2.4, 0.45), rgb(205, 195, 172), role="legB"),
        part("Leg4", "cylinder", (0.6, -1.3, 1.3), (0.45, 2.4, 0.45), rgb(205, 195, 172), role="legA"),
        part("Tail", "sphere", (0, 0.85, 2.15), (0.6, 0.6, 0.6), rgb(120, 255, 240), "Neon", role="glow",
             light=rgb(120, 255, 240)),
        part("Spot1", "sphere", (0.85, 0.6, 0.6), (0.2, 0.45, 0.45), rgb(140, 230, 220), "Neon"),
        part("Spot2", "sphere", (-0.85, 0.5, -0.2), (0.2, 0.4, 0.4), rgb(140, 230, 220), "Neon"),
        *eyes(1.9, -2.55, 0.45, 0.32, 0.4, depth=0.2),
    ],
    "Sylvaure": [
        part("Core", "sphere", (0, 0, 0), (1.7, 1.7, 1.7), rgb(255, 110, 220), "Neon", role="glow",
             light=rgb(255, 120, 230)),
        part("Shell", "sphere", (0, 0, 0), (2.8, 2.8, 2.8), rgb(205, 240, 255), "Glass", transparency=0.6),
        part("Crown1", "spindle", (0, 1.75, 0), (0.35, 1.0, 0.35), rgb(140, 230, 255), "Neon"),
        part("Crown2", "spindle", (-0.5, 1.55, 0), (0.3, 0.8, 0.3), rgb(140, 230, 255), "Neon", rot=(0, 0, 25)),
        part("Crown3", "spindle", (0.5, 1.55, 0), (0.3, 0.8, 0.3), rgb(140, 230, 255), "Neon", rot=(0, 0, -25)),
        part("Wisp", "cone", (0, -2.0, 0), (1.0, 1.6, 1.0), rgb(255, 160, 235), "Neon", rot=(180, 0, 0),
             transparency=0.3),
        part("Shard1", "spindle", (2.2, 0.3, 0), (0.5, 1.5, 0.5), rgb(140, 230, 255), "Neon", role="orbit"),
        part("Shard2", "spindle", (-1.1, -0.2, 1.9), (0.5, 1.5, 0.5), rgb(140, 230, 255), "Neon", role="orbit"),
        part("Shard3", "spindle", (-1.1, 0.5, -1.9), (0.5, 1.5, 0.5), rgb(140, 230, 255), "Neon", role="orbit"),
        *eyes(0.2, -1.3, 0.38, 0.45, 0.6, depth=0.2),
    ],
}

# ---------------------------------------------------------------------------------------------------------------
# Conversion repère Roblox -> Blender : (x, y, z)_roblox -> (x, -z, y)_blender (rotation, pas de miroir)
# ---------------------------------------------------------------------------------------------------------------
R2B = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))


def to_blender(v):
    return R2B @ Vector(v)


def roblox_rotation(rot_deg):
    # Même ordre qu'un CFrame.Angles(x, y, z) de Roblox (X puis Y puis Z, repère local)
    rx, ry, rz = (math.radians(a) for a in rot_deg)
    return (Matrix.Rotation(rx, 3, "X") @ Matrix.Rotation(ry, 3, "Y") @ Matrix.Rotation(rz, 3, "Z"))


def make_material(spec):
    key = f"{spec['color']}_{spec['material']}_{spec['transparency']}"
    existing = bpy.data.materials.get(key)
    if existing:
        return existing
    mat = bpy.data.materials.new(key)
    r, g, b = (c / 255 for c in spec["color"])
    alpha = 1.0 - spec["transparency"]
    mat.diffuse_color = (r, g, b, alpha)
    if bpy.app.version < (5, 0, 0):
        mat.use_nodes = True  # toujours actif à partir de Blender 5
    tree = getattr(mat, "node_tree", None)
    bsdf = tree.nodes.get("Principled BSDF") if tree else None
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (r, g, b, 1)
        bsdf.inputs["Roughness"].default_value = 0.6
        if "Alpha" in bsdf.inputs:
            bsdf.inputs["Alpha"].default_value = alpha
        if spec["material"] == "Neon":
            for name in ("Emission Color", "Emission"):
                if name in bsdf.inputs:
                    bsdf.inputs[name].default_value = (r, g, b, 1)
                    break
            if "Emission Strength" in bsdf.inputs:
                bsdf.inputs["Emission Strength"].default_value = 2.0
    return mat


def is_detailed(spec):
    return max(spec["size"]) >= 1.0


def build_mesh(spec):
    """Maillage lisse et détaillé (pas de low-poly) : sphères fines, cylindres et cônes aux bords arrondis.
    Les petits morceaux (yeux, taches…) ont moins de segments : invisibles de loin, moins coûteux sur mobile."""
    bm = bmesh.new()
    prim = spec["prim"]
    detailed = is_detailed(spec)
    if prim in ("sphere", "spindle"):
        u, v = (40, 24) if detailed else (24, 14)
        bmesh.ops.create_uvsphere(bm, u_segments=u, v_segments=v, radius=0.5)
        if prim == "spindle":
            # Fuseau lisse aux deux extrémités pointues (cristaux)
            for vert in bm.verts:
                t = max(-1.0, min(1.0, vert.co.z * 2))
                radial = Vector((vert.co.x, vert.co.y, 0))
                if radial.length > 1e-6:
                    radius = 0.5 * (1 - abs(t) ** 1.6) ** 0.9
                    radial = radial.normalized() * radius
                    vert.co.x, vert.co.y = radial.x, radial.y
    elif prim in ("cylinder", "cone"):
        segments = 40 if detailed else 24
        bmesh.ops.create_cone(
            bm,
            cap_ends=True,
            cap_tris=False,
            segments=segments,
            radius1=0.5,
            radius2=0.5 if prim == "cylinder" else 0.0,
            depth=1.0,
        )
    else:
        raise ValueError(prim)
    # Les primitives Blender ont leur axe sur Z (= Y Roblox). Taille Roblox (sx, sy, sz) -> Blender (sx, sz, sy).
    sx, sy, sz = spec["size"]
    scale = Matrix.Diagonal((sx, sz, sy)).to_4x4()
    rotation = (R2B @ roblox_rotation(spec["rot"]) @ R2B.inverted()).to_4x4()
    bmesh.ops.transform(bm, matrix=rotation @ scale, verts=bm.verts)

    if prim in ("cylinder", "cone"):
        # Arrondit le bord des faces planes (après mise à l'échelle, pour un arrondi régulier)
        rim_edges = {edge for face in bm.faces if len(face.verts) > 4 for edge in face.edges}
        offset = min(min(sx, sz) * 0.5 * 0.4, sy * 0.25)
        bmesh.ops.bevel(
            bm,
            geom=list(rim_edges),
            offset=offset,
            offset_type="OFFSET",
            segments=4,
            profile=0.5,
            affect="EDGES",
            clamp_overlap=True,
        )
        ngons = [face for face in bm.faces if len(face.verts) > 4]
        bmesh.ops.triangulate(bm, faces=ngons)

    for face in bm.faces:
        face.smooth = True
    mesh = bpy.data.meshes.new(spec["name"])
    bm.to_mesh(mesh)
    bm.free()
    return mesh


def build_monster(monster_id, specs, offset=(0, 0, 0), with_markers=True):
    collection = bpy.data.collections.new(monster_id)
    bpy.context.scene.collection.children.link(collection)
    objects = []
    for spec in specs:
        mesh = build_mesh(spec)
        mesh.materials.append(make_material(spec))
        obj = bpy.data.objects.new(spec["name"], mesh)
        obj.location = to_blender(spec["pos"]) + to_blender(offset)
        collection.objects.link(obj)
        objects.append(obj)
    if with_markers:
        for name, pos in (("MarkerOrigin", (0, 0, 0)), ("MarkerFront", (0, 0, -2)), ("MarkerUp", (0, 2, 0))):
            bm = bmesh.new()
            bmesh.ops.create_cube(bm, size=0.1)
            mesh = bpy.data.meshes.new(name)
            bm.to_mesh(mesh)
            bm.free()
            obj = bpy.data.objects.new(name, mesh)
            obj.location = to_blender(pos) + to_blender(offset)
            collection.objects.link(obj)
            objects.append(obj)
    return collection, objects


def clear_scene():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for collection in list(bpy.data.collections):
        bpy.data.collections.remove(collection)
    for mesh in list(bpy.data.meshes):
        bpy.data.meshes.remove(mesh)


def setup_render(scene):
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.show_shadows = True
    scene.display.shading.show_cavity = True
    scene.render.resolution_x = 640
    scene.render.resolution_y = 640
    scene.render.film_transparent = False
    scene.view_settings.view_transform = "Standard"  # couleurs fidèles (AgX/Filmic les délavent)
    if scene.world is None:
        scene.world = bpy.data.worlds.new("World")
    scene.world.color = (0.82, 0.88, 0.95)


def render(scene, path, target, distance, wide=False, front=False):
    cam_data = bpy.data.cameras.new("Camera")
    cam_data.lens = 50
    cam = bpy.data.objects.new("Camera", cam_data)
    scene.collection.objects.link(cam)
    # Vue de trois quarts avant (repère Roblox : devant = -Z), légèrement en hauteur
    target_b = to_blender(target)
    direction = (0.0, 0.25, -1.0) if front else (0.55, 0.35, -0.8)
    cam.location = target_b + to_blender(tuple(c * distance for c in direction))
    cam.rotation_euler = (target_b - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    if wide:
        scene.render.resolution_x = 1800
        scene.render.resolution_y = 600
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam, do_unlink=True)
    scene.render.resolution_x = 640
    scene.render.resolution_y = 640


def ensure_fbx_exporter():
    if hasattr(bpy.ops.export_scene, "fbx"):
        try:
            bpy.ops.export_scene.fbx.get_rna_type()
            return True
        except Exception:
            pass
    try:
        bpy.ops.preferences.addon_enable(module="io_scene_fbx")
        return True
    except Exception:
        return False


def export(objects, path):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.export_scene.fbx(
        filepath=path,
        use_selection=True,
        object_types={"MESH"},
        apply_scale_options="FBX_SCALE_ALL",
        mesh_smooth_type="FACE",
        add_leaf_bones=False,
        bake_anim=False,
        use_mesh_modifiers=True,
    )


def luau_color(color):
    return f"Color3.fromRGB({color[0]}, {color[1]}, {color[2]})"


def write_style(path):
    lines = [
        "--!strict",
        "-- GÉNÉRÉ par tools/blender/generate_monsters.py : ne pas modifier à la main (relancer le script).",
        "-- Apparence et rôle d'animation de chaque morceau des modèles Blender des monstres (utilisé par MonsterBuilder).",
        "",
        "export type MeshStyle = {",
        "\trole: string,",
        "\tcolor: Color3,",
        "\tmaterial: Enum.Material,",
        "\ttransparency: number,",
        "\tlight: Color3?,",
        "}",
        "",
        "local STYLES: { [string]: { [string]: MeshStyle } } = {",
    ]
    for monster_id, specs in MONSTERS.items():
        lines.append(f"\t{monster_id} = {{")
        for spec in specs:
            light = f", light = {luau_color(spec['light'])}" if spec["light"] else ""
            lines.append(
                f"\t\t{spec['name']} = {{ role = \"{spec['role']}\", color = {luau_color(spec['color'])}, "
                f"material = Enum.Material.{spec['material']}, transparency = {spec['transparency']}{light} }},"
            )
        lines.append("\t},")
    lines += ["}", "", "return STYLES", ""]
    with open(path, "w", encoding="utf-8", newline="\n") as file:
        file.write("\n".join(lines))


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out_dir = os.path.abspath(argv[0] if argv else "assets/monsters")
    style_path = os.path.abspath(argv[1] if len(argv) > 1 else "src/server/World/MonsterModelStyle.luau")
    os.makedirs(os.path.join(out_dir, "fbx"), exist_ok=True)
    os.makedirs(os.path.join(out_dir, "previews"), exist_ok=True)

    scene = bpy.context.scene
    has_fbx = ensure_fbx_exporter()
    if not has_fbx:
        print("[generate_monsters] ATTENTION : exportateur FBX indisponible")

    for monster_id, specs in MONSTERS.items():
        clear_scene()
        setup_render(scene)
        _, objects = build_monster(monster_id, specs)
        if has_fbx:
            export(objects, os.path.join(out_dir, "fbx", f"{monster_id}.fbx"))
        for obj in objects:
            if obj.name.startswith("Marker"):
                obj.hide_render = True
        render(scene, os.path.join(out_dir, "previews", f"{monster_id}.png"), (0, 0.3, 0), 11)
        print(f"[generate_monsters] {monster_id} : {len(specs)} morceaux")

    # Vue d'ensemble : les 6 monstres côte à côte, posés sur le même sol
    clear_scene()
    setup_render(scene)
    heights = {"Mousselin": 1.7, "Glandouille": 2.1, "Lucioline": 3.6, "Champignard": 2.5, "Cerfeuillu": 2.7,
               "Sylvaure": 4.2}
    spacing = 6.5
    count = len(MONSTERS)
    for index, (monster_id, specs) in enumerate(MONSTERS.items()):
        # Vu de face, +X est à gauche de l'image : on inverse pour lire de gauche à droite, du Commun au Mythique.
        x = -(index - (count - 1) / 2) * spacing
        build_monster(monster_id, specs, offset=(x, heights[monster_id], 0), with_markers=False)
    render(scene, os.path.join(out_dir, "previews", "_lineup.png"), (0, 2.6, 0), 54, wide=True, front=True)

    write_style(style_path)
    print(f"[generate_monsters] style écrit : {style_path}")


main()
