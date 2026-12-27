"""Images voxel des deux monnaies : étoile (la même que celle des packs de la Boutique, UI/ShopArt) et pièce au grappin.

  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_currency_icons.py -- assets\\ui_icons\\voxel

Écrit star.png et coin.png (512 x 512, fond transparent), repris par tools/generate_ui_icons.py dans la planche d'icônes.
"""

import math
import os
import sys

import bpy

OUT = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
SIZE = 512

# Même dessin que STAR dans UI/ShopArt.luau
STAR = ("....#....", "....#....", "...###...", "#########", ".#######.", "..#####..", "..#####..", ".###.###.", ".#.....#.")
# Grappin en relief sur la pièce : la distingue de l'étoile, même en tout petit
HOOK = ("...#...", "..#.#..", "...#...", "#..#..#", "##.#.##", ".#####.", "...#...")


def srgb(rgb):
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in (c / 255 for c in rgb)] + [1]


def mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def block(x, z, front, depth, color, col):
    """Cube d'une case, face avant à y = -front."""
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x, -front + depth / 2, z))
    ob = bpy.context.object
    ob.scale = (1, depth, 1)
    m = bpy.data.materials.new("m")
    m.use_nodes = True
    n = next(k for k in m.node_tree.nodes if k.type == "BSDF_PRINCIPLED")
    n.inputs["Base Color"].default_value = srgb(color)
    n.inputs["Roughness"].default_value = 0.6
    n.inputs["Emission Color"].default_value = srgb(color)
    n.inputs["Emission Strength"].default_value = 0.35
    ob.data.materials.append(m)
    for c in ob.users_collection:
        c.objects.unlink(ob)
    col.objects.link(ob)


def star(col):
    for row, line in enumerate(STAR):
        color = mix((255, 200, 30), (255, 255, 255), max(0, 4 - row) * 0.09)
        color = mix(color, (240, 130, 10), max(0, row - 4) * 0.12)
        for x, cell in enumerate(line):
            if cell == "#":
                block(x - 4, 4 - row, 1.2, 2.4, color, col)


def coin(col):
    for x in range(-6, 7):
        for z in range(-6, 7):
            d = math.hypot(x, z)
            if d > 6.4:
                continue
            down = (6 - z) / 12
            hook = abs(x) <= 3 and abs(z) <= 3 and HOOK[3 - z][x + 3] == "#"
            if d > 5.3:
                block(x, z, 1.5, 3, mix((255, 214, 64), (232, 128, 14), down), col)
            elif hook:
                block(x, z, 1.4, 2.4, mix((255, 250, 205), (255, 232, 130), down), col)
            else:
                block(x, z, 0.8, 1.6, mix((250, 178, 34), (222, 122, 12), down), col)


bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.world = bpy.data.worlds.new("w")
sc.view_settings.view_transform = "Standard"
sc.render.film_transparent = True
sc.render.resolution_x = sc.render.resolution_y = SIZE
sc.render.image_settings.file_format = "PNG"
sc.render.image_settings.color_mode = "RGBA"
for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
    try:
        sc.render.engine = engine
        break
    except TypeError:
        pass
for energy, rot in ((2.2, (50, 0, -35)), (0.8, (75, 0, 40))):
    d = bpy.data.lights.new("sun", "SUN")
    d.energy = energy
    ob = bpy.data.objects.new("sun", d)
    ob.rotation_euler = [math.radians(a) for a in rot]
    sc.collection.objects.link(ob)

cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
sc.collection.objects.link(cam)
sc.camera = cam
cam.data.type = "ORTHO"
# Vue légèrement de côté et d'en haut, comme dans la Boutique
yaw, pitch = math.radians(-14), math.radians(8)
cam.location = (math.sin(yaw) * 40, -math.cos(yaw) * 40, math.tan(pitch) * 40)
cam.rotation_euler = (math.pi / 2 - pitch, 0, yaw)

sets = {}
for name, build in (("star", star), ("coin", coin)):
    sets[name] = bpy.data.collections.new(name)
    sc.collection.children.link(sets[name])
    build(sets[name])
for name, width in (("star", 10.2), ("coin", 14.2)):
    for other, col in sets.items():
        col.hide_render = other != name
    cam.data.ortho_scale = width
    sc.render.filepath = os.path.join(OUT, name + ".png")
    bpy.ops.render.render(write_still=True)
