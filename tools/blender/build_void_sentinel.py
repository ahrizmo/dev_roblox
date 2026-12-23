"""Void-Sentinel (Rare) : gardien de pierre qui flotte, un trou de vide dans la poitrine, poings détachés reliés par des éclairs.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_void_sentinel.py -- --out assets\\monsters\\void_sentinel [--norender] [--noanim]
Coordonnées en pixels de la planche agrandie 2 fois (mesh_kit, desert_kit, void_kit) ; exporté par export_monster_mesh.py.
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import desert_kit as dk  # noqa: E402
import mesh_kit as mk  # noqa: E402
import void_kit as vo  # noqa: E402
import voxel_kit as vk  # noqa: E402
from desert_kit import cell, noise  # noqa: E402
from mathutils import Vector  # noqa: E402
from voxel_kit import k  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/void_sentinel")

HEX = {"ink": "0a0614", "dp": "1f1936", "base": "322b52", "mid": "453c68", "lt": "5d5284", "top": "75689c"}
GLOW = {"rune": ("e860e8", 1.4), "eye": ("ffb8ff", 1.5), "rim": ("ff98f6", 1.3), "bolt": ("f08af0", 1.0), "fx_void": ("e860e8", 1.0)}
mk.setup("VoidSentinel", HEX, GLOW, px_height=505, height=3.4, texel=0.055, seed=53)
mk.group("Torso_Grp", (0, 0, 200))
mk.group("Head_Grp", (0, -20, 390))
FIST = {"L": 1, "R": -1}
for key, sx in FIST.items():
    mk.group(f"Fist{key}_Grp", (222 * sx, -96, 236))
mk.group("Rocks_Grp", (0, 0, 200))
C = 11


def stone(x, y, z, n, z0=20, z1=400):
    r = cell(22, x, y, z)
    if n[2] > 0:
        return "top" if r > 0.7 else "lt"
    if n[2] < 0:
        return "dp"
    if cell(11, x, y, z) > 0.93:
        return "lt"
    return mk.mix("base", "mid", 0.75 * r + 0.25 * cell(44, x, y, z)) if r > 0.16 else "dp"


# ---------------- CORPS ----------------
ROWS = [
    (22, 40, 22, -22, 22), (40, 56, 44, -40, 40), (56, 74, 74, -58, 58), (74, 92, 104, -72, 70), (92, 112, 134, -88, 84), (112, 160, 146, -100, 92), (160, 204, 156, -92, 92),
    (204, 232, 124, -78, 88), (232, 280, 108, -66, 90), (280, 292, 142, -84, 92), (292, 338, 162, -90, 92), (338, 352, 134, -84, 84), (352, 368, 112, -78, 76), (368, 384, 90, -70, 66), (384, 402, 64, -58, 50),
]
HOLE = (0, 248)
CUT = dk.union(dk.box(-86, 86, -200, -62, 156, 336), lambda X, Y, Z: (X**2 + (Z - 248) ** 2 < 64**2) & (Y < 8))
LEDGE = dk.box(-120, 120, -108, -60, 104, 156)
STEP = [(114, 168), (114, 157), (103, 157), (103, 146), (103, 135), (92, 135), (81, 135)]
STEP = {(math.floor(a / C), math.floor(b / C)) for a, b in STEP}
BACK = [(136, 212), (136, 201), (125, 201), (125, 190), (114, 190), (103, 190), (92, 190), (81, 190), (81, 179), (81, 168), (81, 157), (81, 146), (81, 135), (81, 124)]
BACK = {(math.floor(a / C), math.floor(b / C)) for a, b in BACK}
SIDE = {(-4, 14), (-3, 14), (-3, 15), (-2, 15), (-2, 16), (-1, 16), (2, 20)}


def body(x, y, z, n):
    a, b = math.floor(abs(x) / C), math.floor(z / C)
    if x * x + (z - 248) ** 2 < 68**2 and -60 < y < 12:
        return "ink"
    if n[1] < 0:
        if (a, b) in STEP and y < -60:
            return "rune"
        if abs(x) < 86 and 156 < z < 336:
            return "ink" if noise(a, b, 4) > 0.25 else "dp"
    if n[1] > 0:
        if (a, b) in BACK or (b == 19 and abs(x) < 108) or (b == 30 and abs(x) < 56):
            return "rune"
    if n[0] and abs(x) > 90 and (math.floor(y / C), b) in SIDE:
        return "rune"
    return stone(x, y, z, n)


PLATES = dk.union(dk.box(-104, 104, 80, 104, 116, 216), dk.box(-114, 114, 80, 112, 206, 222), dk.box(-84, 84, 80, 108, 226, 300), dk.box(-68, 68, 70, 104, 300, 330), dk.box(-54, 54, 60, 96, 330, 368))
SHO = dk.mirror(dk.union(dk.box(84, 150, -112, -70, 288, 336), dk.box(46, 84, -104, -60, 324, 356), dk.box(108, 158, -108, -80, 170, 206)))
dk.vox("Body", "Torso_Grp", C, (-170, -115, 20), (170, 115, 405), dk.minus(dk.union(vo.layers(ROWS, 16), LEDGE, PLATES, SHO), CUT), body)


def rim(r, a, i, j):
    return ("rim", 24) if 60 <= r < 72 else ("rune", 16)


vo.disc("Rim", "Torso_Grp", (0, -64, 248), 59, 80, 8, rim, ragged=6, seed=4)

# ---------------- TÊTE DE GARGOUILLE ----------------
HEAD = dk.union(
    vo.layers([(388, 404, 36, -84, 10), (404, 424, 56, -92, 22), (424, 470, 72, -80, 34), (470, 484, 54, -76, 26)], 12), dk.box(-42, 42, -108, -60, 400, 466), dk.box(-20, 20, -114, -80, 404, 430),
    dk.mirror(dk.union(dk.box(16, 38, -96, -52, 460, 506), dk.box(60, 80, -60, 0, 430, 470), dk.box(26, 44, -112, -80, 392, 414))),
)


def head(x, y, z, n):
    if n[1] < 0 and abs(x) < 12 and z < 414:
        return "ink"
    return stone(x, y, z, n)


dk.vox("Skull", "Head_Grp", C, (-88, -120, 385), (88, 40, 510), HEAD, head)
for sx in (1, -1):
    mk.cbox(f"Eye{sx}", (26 * sx, -110, 440), (24, 6, 15), "eye", "Head_Grp", ch=0, rot=(0, -14 * sx, 0), glow="eye")
    mk.cbox(f"EyeT{sx}", (13 * sx, -110, 432), (10, 5, 10), "rune", "Head_Grp", ch=0, glow="rune")
    mk.cbox(f"Brow{sx}", (28 * sx, -110, 455), (36, 16, 12), "lt", "Head_Grp", ch=0, rot=(0, -14 * sx, 0), col_top="top")

# ---------------- POINGS FLOTTANTS ----------------
VEIN = {(-2, 3), (-2, 2), (-1, 2), (-1, 1), (0, 1), (0, 0), (0, -1), (1, -1), (1, -2), (2, -2), (2, -3), (3, -3)}
for key, sx in FIST.items():
    g = f"Fist{key}_Grp"
    f = dk.union(dk.box(-46, 46, -58, 58, -44, 44), dk.box(-54, 54, -40, 46, -32, 32), dk.box(-36, 36, -50, 50, -56, 56), dk.box(-50, -8, -72, -40, -30, 34), dk.box(4, 48, -72, -40, -36, 28), dk.box(-30, 30, 50, 70, -32, 32))

    def fist(x, y, z, n):
        a, b, c = math.floor(x / C), math.floor(y / C), math.floor(z / C)
        if n[0] and (b, c) in VEIN:
            return "rune"
        if n[1] < 0 and ((a, c) in {(-1, 2), (-1, 1), (-1, 0), (0, 0), (0, -1), (0, -2), (1, -2)}):
            return "rune"
        if n[2] > 0 and (a, b) in {(-2, -2), (-1, -2), (-1, -1), (0, -1), (0, 0), (1, 0)}:
            return "rune"
        return stone(x, y, z, n)

    dk.vox(f"Rock{key}", g, C, (-66, -77, -66), (66, 77, 66), f, fist, at=(222 * sx, -96, 236), rot=(26, 8 * sx, 10 * sx))
    Z = [(214, 300), (214, 322), (200, 322), (200, 344), (182, 344), (182, 366), (170, 366)]
    vo.bolt(f"BoltT{key}", g, [(x * sx, -80, z) for x, z in Z], 7, "bolt")
    Z = [(212, 172), (212, 150), (198, 150), (198, 126), (184, 126), (184, 106), (172, 106), (172, 84)]
    vo.bolt(f"BoltB{key}", g, [(x * sx, -80, z) for x, z in Z], 7, "bolt")

SPOTS = [(-206, -30, 366, 34), (-172, 10, 398, 15), (-156, 30, 412, 13), (186, 20, 410, 26), (160, 30, 374, 14), (204, -10, 370, 15), (244, 10, 334, 26), (-232, -40, 144, 16), (-208, -50, 110, 28), (-176, -60, 64, 32), (-116, -70, 54, 14),
         (-110, -40, 30, 20), (110, -70, 42, 36), (170, -40, 70, 18), (196, -30, 114, 36), (40, 120, 40, 22), (-60, 130, 70, 18), (100, 120, 90, 24)]
vo.motes("Rock", "Rocks_Grp", SPOTS, ["base", "mid", "base", "lt"], seed=9)

# ---------------- ANIMATIONS ----------------
fx = vk.fx_burst("FX_Void", (0, -1.7, 1.6), 24, 0.12, "fx_void", radius=1.0, spread_z=0.6, seed=2)
vo.anim_hover(0.12, 6)
dk.anim_spin("Rocks_Grp")
for key, sx in FIST.items():
    g = f"Fist{key}_Grp"
    for sg, amp in (("Move", 0.14), ("Idle", 0.1)):
        for f in range(0, 48, 4):
            f = min(f, 47)
            k(g, sg, f, loc=(0, 0, amp * math.sin(math.tau * f / 47 + sx)))
    a = 17 if sx > 0 else 22
    for f, y, z, p in ((0, 0, 0, 0), (9, 0.5, 0.2, -20), (a, -1.3, 0.1, 25), (a + 7, -1.1, 0, 20), (41, 0, 0, 0)):
        k(g, "Attack", f, loc=(-0.25 * sx if y < 0 else 0, y, z), rot=(p, 0, 0))
    for f in range(4, 33, 4):
        k(g, "Hook", f, loc=(0.12 * sx, 0, 0.35 if (f // 4 + (sx > 0)) % 2 else -0.15))
dk.anim_hook("Head_Grp", 0.5)
dk.anim_attack("Head_Grp", lunge=0.3, fx=fx, glow="rim", dip=8)
mk.done(OUT, "void_sentinel.blend", RENDER, ANIM)
