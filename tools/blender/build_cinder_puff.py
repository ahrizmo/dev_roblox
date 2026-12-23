"""Cinder-Puff (Commun, Volcan) : boule de cendre boudeuse, gros sourcils, une flamme sur la tête.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_cinder_puff.py -- --out assets\\monsters\\cinder_puff [--norender] [--noanim]
Coordonnées en pixels de la planche agrandie 2 fois ; exporté par export_monster_mesh.py.
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import desert_kit as dk  # noqa: E402
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
import world_kit as wk  # noqa: E402
from desert_kit import cell  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/cinder_puff")
HEX = {"ash": "3a2d35", "ash_lt": "54444c", "ash_dk": "281e24", "brow": "4a3c44", "blush": "5a3034", "void": "150e11", "red": "e0441c", "dark": "b02c14", "iris": "a8401a", "claw": "54474d"}
GLOW = {"f_yel": ("ffd048", 1.6), "f_org": ("ff8a26", 1.2), "ember": ("f0502a", 1.0)}
mk.setup("CinderPuff", HEX, GLOW, px_height=426, height=3.0, texel=0.05, seed=21)
C = 12
# Tout le corps est la tête ; l’articulation « Head » (demandée par les scènes de capture) porte la flamme.
mk.group("Torso_Grp", (0, 0, 60))
mk.group("Head_Grp", (0, 0, 330), "Torso_Grp")
for key, sx in (("L", 1), ("R", -1)):
    mk.group(f"Arm{key}_Grp", (150 * sx, -6, 190), "Torso_Grp")
    mk.group(f"Leg{key}_Grp", (84 * sx, -20, 60))
mk.group("Tail_Grp", (0, 140, 84), "Torso_Grp")


def ash(x, y, z, n):
    r = cell(C, x, y, z, 1)
    big = cell(C * 2, x, y, z, 4)
    if big > 0.88 or r > 0.95:
        return "ash_lt"
    return "ash_dk" if r < 0.07 or z < 54 else "ash"


def brow(x, y, z, n):
    if n[2] < -0.5:
        return "void"
    return "ash_lt" if cell(C, x, y, z, 2) > 0.7 else "ash_dk" if z < 204 else "brow"


def body(x, y, z, n):
    if y < -100 and 108 < z < 146 and 84 < abs(x) < 134:
        return "blush" if cell(C, x, y, z, 6) > 0.35 else "ash"
    return ash(x, y, z, n)


G = "Torso_Grp"
ball = dk.ell(0, 0, 186, 172, 168, 158, 2.25)
dk.vox("Ball", G, C, (-180, -180, 24), (180, 180, 348), dk.union(ball, dk.box(-120, 120, -168, -60, 72, 252), dk.box(-96, 96, -168, -60, 60, 84)), body)
EYE = ["kkkkk", "yrryy", "yrryy", "yyyyo", ".ooo."]  # regard tourné vers le nez
for sx in (1, -1):
    rows = EYE if sx > 0 else [r[::-1] for r in EYE]
    dk.slab(f"Eye{sx}", G, rows, {"k": ("void", 14), "y": ("f_yel", 14), "r": ("iris", 18), "o": ("f_org", 14)}, ((76 * sx, -172, 166), (1, 0, 0), (0, 0, 1), (0, -1, 0)), 14, 22, back="ash_dk")
    dk.vox(f"Brow{sx}", G, C, (min(36 * sx, 120 * sx), -204, 192), (max(36 * sx, 120 * sx), -120, 252), lambda X, Y, Z: X > -999, brow)
for i, (x, z, w) in enumerate(((0, 178, 18), (-18, 162, 18), (18, 162, 18))):
    mk.cbox(f"Nose{i}", (x, -172, z), (w, 14, 16), "void", G, ch=0)

for key, sx in (("L", 1), ("R", -1)):
    g = f"Arm{key}_Grp"
    lo, hi = min(156 * sx, 192 * sx), max(156 * sx, 192 * sx)
    dk.vox(f"Arm{key}", g, C, (lo, -48, 108), (hi, 48, 204), dk.union(dk.box(lo, hi, -36, 36, 132, 204), dk.box(lo, hi, -48, 48, 120, 168)), ash)
    for i in range(4):
        mk.cbox(f"Fing{key}{i}", (176 * sx, -36 + i * 24, 112), (24, 17, 22), "claw", g, ch=0)
    g = f"Leg{key}_Grp"
    lo, hi = min(48 * sx, 120 * sx), max(48 * sx, 120 * sx)
    dk.vox(f"Leg{key}", g, C, (lo, -120, 0), (hi, 36, 72), dk.union(dk.box(lo, hi, -108, 24, 0, 36), dk.box(lo, hi, -84, 36, 24, 72)), ash)
    for i in range(3):
        mk.cbox(f"Toe{key}{i}", (84 * sx + (i - 1) * 24, -116, 13), (19, 28, 26), "claw", g, ch=0)

dk.vox("TailB", "Tail_Grp", C, (-36, 132, 60), (36, 204, 108), dk.union(dk.box(-36, 36, 132, 180, 60, 108), dk.box(-24, 24, 170, 204, 60, 96)), ash)
mk.cbox("TailEmber", (0, 206, 86), (22, 14, 22), "f_org", "Tail_Grp", ch=0, glow="f_org")
for i, (x, z) in enumerate(((0, 104), (-17, 86), (17, 86), (0, 68))):
    mk.cbox(f"TailE{i}", (x, 205, z), (13, 12, 13), "ember", "Tail_Grp", ch=0, glow="ember")

wk.flame("Flame", "Head_Grp", C, (0, 0, 330), 92, 84, 100, 4, cols=("f_yel", "f_org", "red", "dark"))
# Braises qui flottent autour de lui (tournent en jeu).
mk.group("Motes_Grp", (0, 0, 80))
for i, (x, y, z, s) in enumerate(((196, 60, 88, 13), (212, 40, 60, 10), (-200, -40, 70, 13), (-214, -10, 104, 10), (40, 214, 60, 12), (-30, -208, 48, 10))):
    mk.cbox(f"Mote{i}", (x, y, z), (s, s, s), "ember", "Motes_Grp", ch=0, glow="ember")
wk.run(OUT, "cinder_puff.blend", RENDER, ANIM, "Torso_Grp", {"LegL_Grp": 0, "LegR_Grp": 0.5}, ("Tail_Grp",), sway=(("Head_Grp", 8, 0, 3),), glow="f_yel", fx="f_org")
