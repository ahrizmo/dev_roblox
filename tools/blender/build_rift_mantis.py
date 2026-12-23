"""Rift-Mantis (Épique) : mante du vide, faux dégradées du noir au rose, une faille en anneau ouverte au-dessus du dos.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_rift_mantis.py -- --out assets\\monsters\\rift_mantis [--norender] [--noanim]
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
import numpy as np  # noqa: E402
from mathutils import Vector  # noqa: E402
from voxel_kit import k  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/rift_mantis")

HEX = {"ink": "0c0916", "dp": "17122a", "base": "231c3c", "mid": "32284f", "vio": "4e2769", "pur": "7f3a92", "mag": "b055bd", "pink": "dd84e2", "pale": "f3c4f4"}
GLOW = {"eye": ("ffb4fb", 1.6), "eye_dk": ("e060dc", 1.3), "rift": ("ee8cee", 1.2), "rift_lt": ("fbc0fa", 1.5), "rift_dk": ("c05ccc", 1.0), "fx_rift": ("ee8cee", 1.0)}
mk.setup("RiftMantis", HEX, GLOW, px_height=490, height=3.8, texel=0.055, seed=54)
rnd = random.Random(4)
mk.group("Torso_Grp", (0, -20, 200))
mk.group("Head_Grp", (0, -138, 296))
mk.group("Abdomen_Grp", (0, 24, 184))
RING = (0, 122, 384)
mk.group("Ring_Grp", RING)
SIDES = {"L": 1, "R": -1}
for key, sx in SIDES.items():
    mk.group(f"Arm{key}_Grp", (44 * sx, -122, 250))
LEGS = {"FL": (1, -14), "FR": (-1, -14), "BL": (1, 46), "BR": (-1, 46)}
for key, (sx, y) in LEGS.items():
    mk.group(f"Leg{key}_Grp", (40 * sx, y, 140))

# ---------------- THORAX ----------------
G = "Torso_Grp"


def shell(x, y, z):
    r = cell(12, x, y, z)
    return "mid" if r > 0.86 else "dp" if r < 0.22 else "base"


vo.limb("Thorax", G, [(0, -150, 292), (0, -96, 246), (0, -34, 190), (0, 34, 166)], [(26, 26), (40, 36), (46, 44), (44, 44)], shell, sides=8, px=12, sub=2)
for i in range(6):  # plaques du dos, en escalier
    t = i / 5
    mk.cbox(f"Plate{i}", (0, -128 + 148 * t, 304 - 96 * t), (54 + 34 * t, 40, 20), "base" if i % 2 else "dp", G, rot=(-33, 0, 0), ch=3, col_top="mid")
    mk.cbox(f"Spine{i}", (0, -122 + 148 * t, 317 - 96 * t), (20, 26, 12), "mid", G, rot=(-33, 0, 0), ch=2, col_top="vio")
for i, z in enumerate((206, 184, 160)):  # ventre rayé, vu de face
    mk.cbox(f"Belly{i}", (0, -92 + (206 - z) * 0.9, z), (56 - i * 6, 14, 15), "pur" if i % 2 == 0 else "vio", G, rot=(38, 0, 0), ch=2)
mk.cbox("Collar", (0, -126, 268), (84, 44, 36), "dp", G, rot=(-30, 0, 0), ch=8, col_top="base")

# ---------------- ABDOMEN RAYÉ ----------------
G = "Abdomen_Grp"


def stripe(s, a, p, n):
    if n.z < -0.5:
        return "dp"
    return ("pur" if cell(12, p.x, p.y) > 0.6 else "vio") if int(s / 15) % 2 else ("base" if cell(12, p.x, p.y, 2) > 0.3 else "dp")


dk.pipe("Abdo", G, [(0, 14, 178), (0, 66, 172), (0, 122, 164), (0, 172, 158), (0, 212, 154)], [(44, 40), (62, 52), (60, 48), (40, 32), (8, 8)], stripe, sides=10, px=12, sub=3)
for i in range(7):
    y = 40 + i * 24
    w = (92, 104, 104, 94, 76, 54, 32)[i]
    mk.cbox(f"Tergite{i}", (0, y, 222 - abs(i - 1.2) * 7.5 - max(0, i - 4) * 5), (w, 17, 16), "vio" if i % 2 else "base", G, rot=(-12, 0, 0), ch=2, col_top="pur" if i % 2 else "mid")

# ---------------- TÊTE ----------------
G = "Head_Grp"
C = 9


def skull(X, Y, Z):
    w = np.interp(Z, [246, 268, 296, 326, 352], [14, 22, 34, 50, 58])
    d = np.interp(Z, [246, 290, 352], [16, 26, 34])
    return (Z > 246) & (Z < 354) & (np.abs(X) < w) & (np.abs(Y + 172) < d)


dk.vox("Skull", G, C, (-63, -216, 243), (63, -126, 360), dk.union(skull, dk.box(-64, 64, -172, -138, 336, 358), dk.mirror(dk.box(6, 20, -200, -180, 230, 250))), lambda x, y, z, n: "pur" if z < 250 and n[1] < 0 else "mid" if n[2] > 0 else shell(x, y, z))
for sx in (1, -1):
    for i, (x, y, z, w, h, c) in enumerate(((44, -202, 326, 26, 26, "eye"), (28, -204, 310, 22, 22, "eye_dk"), (50, -196, 306, 18, 16, "eye_dk"), (56, -180, 322, 12, 30, "eye_dk"))):
        mk.cbox(f"Eye{sx}{i}", (x * sx, y, z), (w, 18 if i < 3 else 34, h), c, G, ch=0, glow=c)
    P = [(16, -184, 356), (20, -186, 374), (32, -188, 388), (38, -186, 404), (52, -182, 416), (56, -176, 434), (70, -170, 444), (72, -164, 466)]
    for i, (a, b) in enumerate(zip(P, P[1:])):
        vo.seg(f"Ant{sx}{i}", (a[0] * sx, *a[1:]), (b[0] * sx, *b[1:]), 10, "dp" if i < 4 else "vio" if i < 6 else "pur", G, over=4, ch=0)

# ---------------- FAUX ----------------
for key, sx in SIDES.items():
    g = f"Arm{key}_Grp"
    S, E, P = (44 * sx, -122, 250), (112 * sx, -156, 182), (172 * sx, -262, 366)
    vo.seg(f"Coxa{key}", S, E, 38, "base", g, over=12, ch=6, col_top="dp")
    vo.seg(f"Femur{key}", E, P, 44, "dp", g, over=14, ch=6, col_top="base", taper=(0.9, 0.9), deep=40)
    a, b = Vector(E), Vector(P)
    for i in range(6):  # épines le long du fémur
        q = a.lerp(b, 0.12 + 0.13 * i)
        mk.cbox(f"Barb{key}{i}", tuple(q + Vector((10 * sx, -24, -12))), (13, 13, 13), ("pur", "mag", "pink")[i % 3], g, ch=0, rot=(20, 0, 0))
    # lame : dessin en pixels entre deux arcs, du noir au rose pâle
    cells, W, H, c = {}, 16, 36, 10
    for j in range(H):
        z = j / (H - 1)  # 0 = pointe
        out = 0.5 + 9.6 * math.sin(math.pi * min(1, z * 0.94 + 0.06)) ** 0.8 * (1 - 0.35 * max(0, z - 0.75))
        wide = 0.9 + 6.2 * min(1, z / 0.55) - 1.4 * max(0, z - 0.7)
        for i in range(W):
            if out - wide <= i - 1 <= out:
                r = noise(i, j, 6)
                edge = i - 1 < out - wide + 1.4  # tranchant, côté corps
                v = z + (r - 0.5) * 0.2 - (0.16 if edge else 0)
                col = "pale" if v < 0.1 else "pink" if v < 0.3 else "mag" if v < 0.44 else "pur" if v < 0.58 else "vio" if v < 0.72 else "base" if r > 0.4 else "dp"
                if col == "pink" and r > 0.8:
                    col = "rift_lt"
                cells[(i, j)] = (col, 20 if edge else 32)
        if j % 4 == 1 and 0.2 < z < 0.85:
            cells[(max(0, round(out - wide)), j)] = ("rift" if j % 8 == 1 else "mag", 16)
    U = Vector((0.84 * sx, -0.54, 0))
    o = Vector(P) + U * (c * W / 2 - 16) + Vector((0, 0, -c * H / 2 + 12))
    dk.slab_cells(f"Blade{key}", g, cells, W, H, (tuple(o), tuple(U), (0, 0, 1), tuple(Vector((-0.54 * sx, -0.84, 0)))), c)
    mk.cbox(f"Knee{key}", tuple(Vector(P) + Vector((0, 0, 4))), (50, 46, 36), "dp", g, ch=8, col_top="mid", rot=(0, 0, 33 * sx))

# ---------------- PATTES ----------------
for key, (sx, y) in LEGS.items():
    g, f = f"Leg{key}_Grp", key[0] == "F"
    A = (34 * sx, y, 136)
    B, D = ((100 * sx, -96, 162), (138 * sx, -122, 0)) if f else ((104 * sx, 112, 160), (146 * sx, 168, 0))
    vo.seg(f"Thigh{key}", A, B, 32, "base", g, over=10, ch=5, col_top="dp")
    m = Vector(B).lerp(Vector(D), 0.62)
    vo.seg(f"Shin{key}", B, tuple(m), 30, "dp", g, over=8, ch=5, taper=(0.94, 0.94), col_top="mid")
    vo.seg(f"Cuff{key}", tuple(Vector(B).lerp(Vector(D), 0.52)), tuple(Vector(B).lerp(Vector(D), 0.78)), 34, "vio", g, ch=3, col_top="pur")
    vo.seg(f"Tip{key}", tuple(m), D, 25, "dp", g, over=4, ch=3)
    for i in range(3):
        q = Vector(B).lerp(Vector(D), 0.5 + 0.13 * i)
        mk.cbox(f"Thorn{key}{i}", tuple(q + Vector((17 * sx, 0, 0))), (11, 11, 12), "mag" if i % 2 else "pur", g, ch=0)

# ---------------- FAILLE ----------------
def rift(r, a, i, j):
    n = noise(i, j, 12)
    if r < 74:
        return ("rift_lt" if n > 0.5 else "rift", 22)
    if r < 86:
        return ("vio" if n > 0.4 else "pur", 30)
    if r < 98:
        return ("rift" if n > 0.3 else "rift_lt", 24)
    return ("rift_dk" if n > 0.55 else "rift", 16)


vo.disc("Rift", "Ring_Grp", RING, 63, 116, 9, rift, ragged=16, seed=8)
vo.motes("RMote", "Ring_Grp", [(math.cos(a) * r, 122 + d, 384 + math.sin(a) * r, s) for a, r, d, s in ((0.3, 124, 0, 12), (0.8, 118, 8, 9), (1.2, 126, -6, 11), (1.9, 122, 4, 10), (2.4, 130, 0, 12), (2.9, 120, 6, 9), (3.4, 126, -8, 11), (4.0, 120, 0, 10), (4.7, 124, 8, 12), (5.3, 118, -4, 9), (5.9, 128, 2, 11))],
         ["rift_dk", "pur", "rift"], spin=False)

vk.ground()
# ---------------- ANIMATIONS ----------------
fx = vk.fx_burst("FX_Rift", (0, -2.6, 1.4), 24, 0.12, "fx_rift", radius=1.1, spread_z=0.8, seed=2)
dk.anim_walk({"LegFL_Grp": 0, "LegBR_Grp": 0.06, "LegFR_Grp": 0.5, "LegBL_Grp": 0.56}, amp=16, bob=0.05)
vo.anim_roll("Ring_Grp")
for key, sx in SIDES.items():
    g = f"Arm{key}_Grp"
    for sg, amp in (("Move", 6), ("Idle", 5)):
        dk.anim_sway(g, sg, amp, axis=0, phase=0.0 if sx > 0 else 0.5)
    a = 17 if sx > 0 else 23  # deux coups de faux croisés
    for f, p, y in ((0, 0, 0), (9, -34, 14), (a, 40, -26), (a + 6, 30, -18), (41, 0, 0)):
        k(g, "Attack", f, rot=(p, 0, y * sx))
    for f in range(4, 33, 4):
        k(g, "Hook", f, rot=(22 if (f // 4 + (sx > 0)) % 2 else -20, 0, 0))
dk.anim_sway("Abdomen_Grp", "Idle", 3, axis=0)
dk.anim_sway("Head_Grp", "Idle", 12, axis=2)
dk.anim_hook("Head_Grp", 0.5)
dk.anim_attack("Head_Grp", lunge=0.5, fx=fx, glow="rift", dip=8)
mk.done(OUT, "rift_mantis.blend", RENDER, ANIM)
