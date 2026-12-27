"""Planche de contrôle des ennemis voxel (EnemyModelConfig), sans Studio : face, trois quarts, dos, profil, marche.
  lune run tools/dump_enemy_models <modeles.json>
  blender --background --factory-startup --python tools/blender/preview_enemy_models.py -- <modeles.json> <dossier> [Id ...]
Repère du jeu (X droite, Y haut, -Z avant) -> Blender (x, -z, y)."""
import json, math, os, sys
import bpy
from mathutils import Euler, Matrix, Vector

args = sys.argv[sys.argv.index("--") + 1:]
models, out, only = json.load(open(args[0], encoding="utf-8")), args[1], args[2:]
os.makedirs(out, exist_ok=True)
TO_BLENDER = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))


def angles(r):  # CFrame.Angles : Rx * Ry * Rz
    return Matrix.Rotation(r[0], 4, "X") @ Matrix.Rotation(r[1], 4, "Y") @ Matrix.Rotation(r[2], 4, "Z")


def linear(v):
    return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4


CORNERS = [Vector((x, y, z)) for x in (-0.5, 0.5) for y in (-0.5, 0.5) for z in (-0.5, 0.5)]
FACES = ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3))


def build(model, base, posed, verts, faces, colors):
    """Ajoute les pièces au maillage unique de la planche (bien plus rapide qu'un objet par pièce)."""
    pose = model.get("pose") if posed else None
    body = Matrix.Translation((0, pose["lift"], 0)) @ angles(pose["body"]) if pose else Matrix()
    for part in model["parts"]:
        if part.get("shield") and part.get("alpha") and base.translation.y > -0.1 and (posed or base.translation.x < 1):
            continue  # coque transparente : montrée sur deux vues seulement
        local = Matrix.Translation(part["offset"]) @ angles([math.radians(v) for v in part.get("rot") or (0, 0, 0)])
        limb = part.get("limb")
        if pose and limb:
            pivot = Matrix.Translation(model["pivots"][limb])
            local = pivot @ angles(pose["limbs"].get(limb, (0, 0, 0))) @ pivot.inverted() @ local
        world = base @ TO_BLENDER @ body @ local @ Matrix.Diagonal((*part["size"], 1))
        first, c = len(verts), part["color"]
        verts += [world @ v for v in CORNERS]
        faces += [[first + i for i in face] for face in FACES]
        colors += [(*[linear(int(c[i:i + 2], 16) / 255) for i in (0, 2, 4)], 1)] * 6


for name, model in models.items():
    if only and name not in only:
        continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    verts, faces, colors = [], [], []
    for i, (yaw, posed) in enumerate(((180, False), (140, False), (0, False), (-90, False), (140, True), (-90, True))):
        base = Matrix.Translation(((i % 3) * 1.5, 0, -(i // 3) * 1.45)) @ Matrix.Rotation(math.radians(yaw), 4, "Z")
        build(model, base, posed, verts, faces, colors)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    layer = mesh.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
    for face, color in zip(mesh.polygons, colors):
        for loop in face.loop_indices:
            layer.data[loop].color = color
    scene.collection.objects.link(bpy.data.objects.new(name, mesh))
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scene.collection.objects.link(cam)
    cam.data.type, cam.data.ortho_scale = "ORTHO", 4.6
    cam.location, cam.rotation_euler = (1.5, -10, 0.9), Euler((math.radians(84), 0, 0))
    scene.camera = cam
    scene.render.engine = "BLENDER_WORKBENCH"
    shading = scene.display.shading
    shading.light, shading.color_type, shading.show_shadows, shading.show_cavity = "STUDIO", "VERTEX", False, True
    scene.world = bpy.data.worlds.new("w")
    scene.world.color = (0.62, 0.78, 0.66)
    shading.background_type = "WORLD"
    scene.view_settings.view_transform = "Standard"
    scene.render.resolution_x, scene.render.resolution_y = 1380, 940
    scene.render.filepath = os.path.join(out, f"{name}.png")
    bpy.ops.render.render(write_still=True)
