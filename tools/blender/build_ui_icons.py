"""Icônes voxel de l'interface : chaque dessin de tools/generate_ui_icons.py devient un relief en cubes, rendu en PNG.

  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_ui_icons.py -- <dossier des dessins> assets\\ui_icons\\voxel [noms]

Une case = un cube : couleur moyenne de la couche dominante, couches du dessus en relief, traits sombres en creux.
L'étoile et la pièce ont leur propre modèle (build_currency_icons.py). GRID et PIXELS servent aux retouches.
"""

import json
import math
import os
import sys

import bpy
import numpy as np

ARGS = sys.argv[sys.argv.index("--") + 1 :]
SRC, OUT, ONLY = os.path.abspath(ARGS[0]), os.path.abspath(ARGS[1]), ARGS[2:]
SIZE, CELL, COLUMNS = 512, 128, 8
OWN = {"star", "coin"}
DEFAULT_GRID = 17  # impair : une colonne exactement au centre
GRID = {"phone": 19, "blast": 21}  # finesse propre à une icône
# Icônes illisibles une fois réduites : dessinées case par case
PIXELS = {
    "unlock": (
        "..SSSSS......",
        ".SSSSSSS.....",
        ".SS...SS.....",
        ".SS...SS.....",
        ".SS..........",
        ".SS..........",
        "EEEEEEEEEEEEE",
        "EEEEEEEEEEEEE",
        "EEEEEKKKEEEEE",
        "EEEEEKKKEEEEE",
        "EEEEEEKEEEEEE",
        "EEEEEEKEEEEEE",
        "EEEEEEEEEEEEE",
        ".EEEEEEEEEEE.",
    ),
    "swords": (
        "SS...........SS",
        "SSS.........SSS",
        ".SSS.......SSS.",
        "..SSS.....SSS..",
        "...SSS...SSS...",
        "....SSS.SSS....",
        ".....SSSSS.....",
        "......SSS......",
        ".....SSSSS.....",
        ".G..SSS.SSS..G.",
        ".GGSSS...SSSGG.",
        "..GGS.....SGG..",
        "..bGGG...GGGb..",
        ".bb..G...G..bb.",
        "GG...........GG",
    ),
    "sparkle": (
        "............G..",
        "...........GGG.",
        ".....G......G..",
        ".....G.........",
        "....GGG........",
        "....GGG........",
        "..GGGGGGG......",
        "GGGGGGGGGGG....",
        "..GGGGGGG......",
        "....GGG.....G..",
        "....GGG....GGG.",
        ".....G......G..",
        ".....G.........",
    ),
    "trophy": (
        "..GGGGGGGGGGG..",
        "GGGGGGGYGGGGGGG",
        "G.GGGGYYYGGGG.G",
        "G.GGYYYYYYYGG.G",
        "G.GGGYYYYYGGG.G",
        "GGGGGYYGYYGGGGG",
        ".GGGGGGGGGGGGG.",
        "...GGGGGGGGG...",
        "....GGGGGGG....",
        "......ggg......",
        "......ggg......",
        "....bbbbbbb....",
        "...bbbbbbbbb...",
    ),
    "gem": (
        "...PPppwppPP...",
        "..PPppwwwppPP..",
        ".PPppwwwwwppPP.",
        "ppppppppppppppp",
        ".PPPPpppppPPPP.",
        "..PPPpppppPPP..",
        "...PPPpppPPP...",
        "....PPpppPP....",
        ".....PPpPP.....",
        "......PpP......",
        ".......P.......",
    ),
    "portal": (
        "....PPPPP....",
        "..PPPPPPPPP..",
        ".PPPNNNNNPPP.",
        ".PPNCCCCCNPP.",
        "PPNCCNNNCCNPP",
        "PPNCNNNNNCNPP",
        "PPNCNNWNNCNPP",
        "PPNCNCWNNCNPP",
        "PPNCNCNNCCNPP",
        "PPNCNCCCCNNPP",
        "PPNCCNNNNNNPP",
        ".PPNCCCCCNPP.",
        ".PPPNNNNNPPP.",
        "..PPPPPPPPP..",
        "....PPPPP....",
    ),
    "castle": (
        "..R.........R..",
        ".RRR.......RRR.",
        "RRRRR.....RRRRR",
        ".TTT.T.T.T.TTT.",
        ".TTT.TTTTT.TTT.",
        ".TTTTTTTTTTTTT.",
        ".TKTTTTTTTTTKT.",
        ".TKTTTTTTTTTKT.",
        ".TTTTTKKKTTTTT.",
        ".TTTTKKKKKTTTT.",
        ".TTTTKKKKKTTTT.",
        ".TTTTKKKKKTTTT.",
        ".TTTTKKKKKTTTT.",
    ),
    "auto": (
        ".....CCCCC....C",
        "...CCCCCCCCC.CC",
        "..CCC.....CCCCC",
        ".CCC.......CCCC",
        ".CC.......CCCCC",
        "CCC............",
        "CC.............",
        "...............",
        ".............CC",
        "............CCC",
        "CCCCC.......CC.",
        "CCCC.......CCC.",
        "CCCCC.....CCC..",
        "CC.CCCCCCCCC...",
        "C....CCCCC.....",
    ),
    "wrench": (
        ".........SSS...",
        "........SSS....",
        "........SS....S",
        "........SS...SS",
        "........SSSSSSS",
        ".......SSSSSSS.",
        "......SSSSSSS..",
        ".....SSSS......",
        "....SSSS.......",
        "...SSSS........",
        "..SSSS.........",
        ".SSSS..........",
        "SSKS...........",
        "SSSS...........",
        ".SS............",
    ),
    "gear": (
        "......SSS......",
        "..SS..SSS..SS..",
        ".SSSSSSSSSSSSS.",
        ".SSSSSSSSSSSSS.",
        "..SSSSSSSSSSS..",
        "..SSSSKKKSSSS..",
        "SSSSSKKKKKSSSSS",
        "SSSSSKKKKKSSSSS",
        "SSSSSKKKKKSSSSS",
        "..SSSSKKKSSSS..",
        "..SSSSSSSSSSS..",
        ".SSSSSSSSSSSSS.",
        ".SSSSSSSSSSSSS.",
        "..SS..SSS..SS..",
        "......SSS......",
    ),
    "target": (
        ".....RRRRR.....",
        "...RRRRRRRRR...",
        "..RRRRWWWRRRR..",
        ".RRRWWWWWWWRRR.",
        ".RRWWWRRRWWWRR.",
        "RRRWWRRRRRWWRRR",
        "RRWWRRRWRRRWWRR",
        "RRWWRRWWWRRWWRR",
        "RRWWRRRWRRRWWRR",
        "RRRWWRRRRRWWRRR",
        ".RRWWWRRRWWWRR.",
        ".RRRWWWWWWWRRR.",
        "..RRRRWWWRRRR..",
        "...RRRRRRRRR...",
        ".....RRRRR.....",
    ),
    "skull": (
        "...WWWWWWW...",
        ".WWWWWWWWWWW.",
        "WWWWWWWWWWWWW",
        "WWWWWWWWWWWWW",
        "WWKKKWWWKKKWW",
        "WWKKKWWWKKKWW",
        "WWKKKWWWKKKWW",
        "WWWWWWKWWWWWW",
        ".WWWWKKKWWWW.",
        "..WWWWWWWWW..",
        "..WWWWWWWWW..",
        "..WWKWWWKWW..",
        "..WWKWWWKWW..",
    ),
    "demon": (
        "YY...........YY",
        "YYY.........YYY",
        ".YYRRRRRRRRRYY.",
        "..RRRRRRRRRRR..",
        ".RRRRRRRRRRRRR.",
        ".RRRRRRRRRRRRR.",
        ".RyyRRRRRRRyyR.",
        ".RyKyyRRRyyKyR.",
        ".RRyyyRRRyyyRR.",
        ".RRRRRRRRRRRRR.",
        ".RRKKKKKKKKKRR.",
        ".RRKWKKKKKWKRR.",
        "..RRKKKKKKKRR..",
        "...RRRRRRRRR...",
        ".....RRRRR.....",
    ),
    "snow": (
        "......C......",
        "....C.C.C....",
        ".CC..CCC..CC.",
        ".CCC..C..CCC.",
        "...CC.C.CC...",
        ".C..CCCCC..C.",
        "CCCCCCCCCCCCC",
        ".C..CCCCC..C.",
        "...CC.C.CC...",
        ".CCC..C..CCC.",
        ".CC..CCC..CC.",
        "....C.C.C....",
        "......C......",
    ),
    "infinity": (
        "..PPPP.....PPPP..",
        ".PPPPPP...PPPPPP.",
        "PPP..PPP.PPP..PPP",
        "PP....PPPPP....PP",
        "PP.....PPP.....PP",
        "PP....PPPPP....PP",
        "PPP..PPP.PPP..PPP",
        ".PPPPPP...PPPPPP.",
        "..PPPP.....PPPP..",
    ),
    "chat": (
        ".WWWWWWWWWWWWWW.",
        "WWWWWWWWWWWWWWWW",
        "WWWWWWWWWWWWWWWW",
        "WWWBBWWBBWWBBWWW",
        "WWWBBWWBBWWBBWWW",
        "WWWWWWWWWWWWWWWW",
        "WWWWWWWWWWWWWWWW",
        ".WWWWWWWWWWWWWW.",
        "..WWWW..........",
        "..WWW...........",
        "..WW............",
    ),
    "ghost": (
        "....WWWWW....",
        "..WWWWWWWWW..",
        ".WWWWWWWWWWW.",
        ".WWWWWWWWWWW.",
        "WWWKKWWWKKWWW",
        "WWWKKWWWKKWWW",
        "WWWKKWWWKKWWW",
        "WWWWWWWWWWWWW",
        "WWWWWKKKWWWWW",
        "WWWWWKKKWWWWW",
        "WWWWWWWWWWWWW",
        "WWWWWWWWWWWWW",
        "WWWWWWWWWWWWW",
        "WWW.WWWWW.WWW",
        ".W...WWW...W.",
    ),
    "giant": (
        ".......g.......",
        "......ggg......",
        ".....ggggg.....",
        "......ggg......",
        "......ggg......",
        "..g...ggg...g..",
        ".ggggggggggggg.",
        "ggggggggggggggg",
        ".ggggggggggggg.",
        "..g...ggg...g..",
        "......ggg......",
        "......ggg......",
        ".....ggggg.....",
        "......ggg......",
        ".......g.......",
    ),
}
# Couleur en haut, couleur en bas (PALETTE de generate_ui_icons.py), couche
COLORS = {
    "S": ("f4f8ff", "8fa2c8", 1), "G": ("ffec6e", "f59a12", 1), "g": ("ffc04a", "ee6a12", 1), "C": ("c6fbff", "38b6e8", 2),
    "E": ("a6f04e", "2f9e1e", 1), "R": ("ff7a66", "cf1f33", 1), "P": ("c792ff", "6a2fd0", 1), "p": ("dcb8ff", "a878f0", 2),
    "w": ("fbf4ff", "e3c4ff", 3), "W": ("ffffff", "cfdcf5", 2), "T": ("d3d9ea", "8088a8", 1), "b": ("c98a4e", "7c4722", 1),
    "Y": ("fff4d2", "f4dc98", 3), "y": ("ffe45c", "ffe45c", 2), "B": ("3a66c8", "3a66c8", 3), "N": ("2a1366", "2a1366", 1),
    "K": ("0b1130", "0b1130", 4),
}


def linear(c):
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def load(name):
    image = bpy.data.images.load(os.path.join(SRC, name))
    image.colorspace_settings.name = "Non-Color"
    data = np.array(image.pixels[:], dtype=np.float32).reshape(image.size[1], image.size[0], 4)
    return data[::-1]


def cells_of(color, layer, n):
    """Liste (x, z, couleur, couche) ; z vers le haut."""
    cells = []
    edges = np.linspace(0, CELL, n + 1)
    for row in range(n):
        for col in range(n):
            box = np.s_[int(edges[row]) : int(math.ceil(edges[row + 1])), int(edges[col]) : int(math.ceil(edges[col + 1]))]
            c, k = color[box].reshape(-1, 4), layer[box].reshape(-1, 4)
            ids = np.rint(k[:, 0] * 25.5).astype(int) * (k[:, 3] > 0.5)
            if (ids > 0).mean() < 0.45:
                continue
            # Les détails du dessus gagnent même s'ils ne couvrent pas la moitié de la case
            best = max(set(ids[ids > 0]), key=lambda i: (ids == i).sum() * (1 + 0.12 * i))
            mask = (ids == best) & (c[:, 3] > 0.6)
            if not mask.any():
                mask = c[:, 3] > 0
            cells.append((col - (n - 1) / 2, (n - 1) / 2 - row, c[mask][:, :3].mean(0), best))
    return cells


def drawn(name):
    rows = PIXELS[name]
    height, width = len(rows), len(rows[0])
    cells = []
    for y, line in enumerate(rows):
        for x, char in enumerate(line):
            if char != ".":
                top, bottom, layer = COLORS[char]
                rgb = [np.array([int(c[i : i + 2], 16) / 255 for i in (0, 2, 4)]) for c in (top, bottom)]
                t = y / (height - 1)
                cells.append((x - (width - 1) / 2, (height - 1) / 2 - y, rgb[0] * (1 - t) + rgb[1] * t, layer))
    return cells


def build(name, cells):
    ranks = {k: i for i, k in enumerate(sorted({c[3] for c in cells}))}
    depth = 3.0
    verts, faces, colors = [], [], []
    for x, z, color, layer in cells:
        dark = color @ np.array([0.3, 0.59, 0.11]) < 0.2
        front = -depth / 2 - (-0.5 if dark else min(ranks[layer], 3) * 0.55)
        base = len(verts)
        for dx in (-0.5, 0.5):
            for y in (front, depth / 2):
                for dz in (-0.5, 0.5):
                    verts.append((x + dx, y, z + dz))
        for f in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
            faces.append([base + i for i in f])
        colors += [(*linear(color), 1.0)] * 24
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.color_attributes.new("tint", "FLOAT_COLOR", "CORNER").data.foreach_set("color", np.array(colors, dtype=np.float32).ravel())
    mesh.materials.append(MATERIAL)
    ob = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(ob)
    return ob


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
sc.eevee.taa_render_samples = 16

MATERIAL = bpy.data.materials.new("voxel")
MATERIAL.use_nodes = True
tree = MATERIAL.node_tree
shader = next(k for k in tree.nodes if k.type == "BSDF_PRINCIPLED")
shader.inputs["Roughness"].default_value = 0.6
shader.inputs["Emission Strength"].default_value = 0.35
tint = tree.nodes.new("ShaderNodeVertexColor")
tint.layer_name = "tint"
tree.links.new(tint.outputs[0], shader.inputs["Base Color"])
tree.links.new(tint.outputs[0], shader.inputs["Emission Color"])

# Mêmes lumières et même vue que l'étoile et la pièce
for energy, rot in ((2.2, (50, 0, -35)), (0.8, (75, 0, 40))):
    d = bpy.data.lights.new("sun", "SUN")
    d.energy = energy
    lamp = bpy.data.objects.new("sun", d)
    lamp.rotation_euler = [math.radians(a) for a in rot]
    sc.collection.objects.link(lamp)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
sc.collection.objects.link(cam)
sc.camera = cam
cam.data.type = "ORTHO"
yaw, pitch = math.radians(-14), math.radians(8)
cam.rotation_euler = (math.pi / 2 - pitch, 0, yaw)

names = json.load(open(os.path.join(SRC, "names.json")))
sheets = {}
for index, name in enumerate(names):
    if name in OWN or (ONLY and name not in ONLY):
        continue
    if name in PIXELS:
        cells = drawn(name)
    else:
        number, at = index // COLUMNS**2 + 1, index % COLUMNS**2
        if number not in sheets:
            sheets[number] = (load(f"color_{number}.png"), load(f"layer_{number}.png"))
        box = np.s_[at // COLUMNS * CELL : (at // COLUMNS + 1) * CELL, at % COLUMNS * CELL : (at % COLUMNS + 1) * CELL]
        cells = cells_of(sheets[number][0][box], sheets[number][1][box], GRID.get(name, DEFAULT_GRID))
    ob = build(name, cells)
    xs, zs = [c[0] for c in cells], [c[1] for c in cells]
    cx, cz = (min(xs) + max(xs)) / 2, (min(zs) + max(zs)) / 2
    cam.location = (cx + math.sin(yaw) * 40, -math.cos(yaw) * 40, cz + math.tan(pitch) * 40)
    cam.data.ortho_scale = max(max(xs) - min(xs), max(zs) - min(zs)) + 2.3
    sc.render.filepath = os.path.join(OUT, name + ".png")
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(ob)
