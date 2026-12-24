"""Snowball-Penguin (Commun, Montagnes glacées) : manchot boule de neige, disque de glace bleue sur le ventre.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_snowball_penguin.py -- --out assets\\monsters\\snowball_penguin [--norender] [--noanim]
Coordonnées en pixels de la planche agrandie 2 fois ; exporté par export_monster_mesh.py.
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import desert_kit as dk  # noqa: E402
import mesh_kit as mk  # noqa: E402
import numpy as np  # noqa: E402
import voxel_kit as vk  # noqa: E402
import world_kit as wk  # noqa: E402
from desert_kit import cell, noise  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/snowball_penguin")
HEX = {"sn": "f1f3fa", "sn_lt": "fcfdff", "sn_b": "d6ecf8", "sn_bb": "b3dff0", "blk": "17161c", "pink": "f3bccb", "pink_lt": "f6d3dc", "beak": "63bfd2", "beak_lt": "8ad8e4", "beak_dk": "4aa3b8", "navy": "2b2a45", "navy_lt": "3c3a5a", "navy_dk": "201f35",
       "ice": "3b7fdc", "ice_dk": "2f6ccb", "ice_lt": "6aa6ec", "ice_hi": "a9d0f8"}
GLOW = {"spark": ("dff6ff", 1.0)}
mk.setup("SnowballPenguin", HEX, GLOW, px_height=464, height=4.0, texel=0.05, seed=31, grain=0.3)
C = 14
NECK = 210  # la tête est le haut de la boule : elle tourne sur le ventre sans se détacher
mk.group("Torso_Grp", (0, 0, 60))
mk.group("Head_Grp", (0, 0, NECK))
mk.group("WingL_Grp", (164, 0, 268))
mk.group("WingR_Grp", (-164, 0, 268))
mk.group("LegL_Grp", (72, -30, 40))
mk.group("LegR_Grp", (-72, -30, 40))
mk.group("Tail_Grp", (0, 170, 92))


def ball(X, Y, Z):
    """Boule de neige : ellipsoïde dont un voxel sur huit dépasse ou manque."""
    q = ((X / 178) ** 2) ** 1.12 + ((Y / 172) ** 2) ** 1.12 + (np.abs(Z - 232) / 218) ** 2.3
    i, j, k = (np.floor(v / C).astype(int) for v in (X, Y, Z))
    h = ((i * 73856093) ^ (j * 19349663) ^ (k * 83492791)) & 1023
    return q < 1 + np.where(h < 120, 0.13, 0) - np.where(h > 960, 0.08, 0)


def snow(x, y, z, n):
    r = cell(C, x, y, z)
    # coulée bleutée sur le sommet, entre les yeux et en traînée dans le dos
    trail = abs(x) < 70 and (y < 0 and z > 300 or z > 400) or y > 40 and abs(x * 0.7 + 210 - z) < 34
    if r < (0.3 if trail else 0.035):
        return "sn_bb" if r < 0.015 or trail and r < 0.08 else "sn_b"
    if z < 76 and r < 0.3:
        return "sn_b"
    if y < -90 and 98 < abs(x) < 158 and 224 < z < 266:
        return "pink" if r > 0.3 else "pink_lt"
    return "sn_lt" if n[2] > 0.5 or r > 0.7 else "sn"


BOX = ((-206, -206, 0), (206, 206, 476))
dk.vox("Belly", "Torso_Grp", C, *BOX, lambda X, Y, Z: ball(X, Y, Z) & (Z < NECK), snow)
dk.vox("Head", "Head_Grp", C, *BOX, lambda X, Y, Z: ball(X, Y, Z) & (Z > NECK), snow)


def disc(x, y, z, n):
    if y < -150 and (24 < x < 52 and 146 < z < 174 or -52 < x < -10 and 90 < z < 104 or 66 < x < 80 and 118 < z < 132):
        return "ice_hi"
    if 94 < z < 110 or z < 66 and cell(C, x, z) > 0.5:
        return "ice_lt"
    return "ice_dk" if cell(C, x, y, z) < 0.25 or abs(x) > 84 else "ice"


dk.vox("Disc", "Torso_Grp", C, (-120, -220, 30), (120, -60, 224), dk.ell(0, -104, 128, 106, 104, 90, 2.5), disc)

# ---------------- VISAGE ----------------
G = "Head_Grp"
for sx in (1, -1):
    mk.cbox(f"EyeB{sx}", (78 * sx, -166, 292), (62, 30, 62), "blk", G, ch=0)
    mk.cbox(f"EyeC{sx}", (104 * sx, -160, 292), (18, 28, 40), "blk", G, ch=0)
    mk.cbox(f"EyeH{sx}", ((78 - 16 * sx) if sx > 0 else -62, -182, 304), (18, 6, 22), "sn_lt", G, ch=0)
    mk.cbox(f"EyeL{sx}", (78 * sx + 4, -182, 272), (10, 5, 9), "navy_lt", G, ch=0)
    mk.cbox(f"Lid{sx}", (80 * sx, -166, 332), (66, 28, 11), "sn_lt", G, ch=0, rot=(0, 5 * sx, 0))
mk.cbox("BeakT", (0, -192, 268), (52, 62, 26), "beak", G, ch=0, col_top="beak_lt")
mk.cbox("BeakF", (0, -224, 260), (30, 24, 24), "beak", G, ch=0, col_top="beak_lt")
mk.cbox("BeakB", (0, -188, 246), (36, 48, 18), "beak_dk", G, ch=0)
for i, (x, y, z) in enumerate(((0, 0, 470), (-34, 30, 462), (40, -20, 460), (16, -70, 446), (-52, -50, 440), (70, 40, 430), (-90, 0, 424), (4, 80, 440))):
    mk.cbox(f"Flake{i}", (x, y, z), (15, 15, 17), "sn_b" if i % 2 else "sn_lt", G, ch=0)

# ---------------- AILES, PATTES, QUEUE ----------------
for key, sx in (("L", 1), ("R", -1)):
    def wing(X, Y, Z, sx=sx):
        out = 176 + (268 - Z) * 0.34  # s'écarte vers le bas
        q = (np.abs(Y - 6) / 66) ** 2.6 + (np.abs(Z - 176) / 96) ** 2.6
        return (np.abs(X * sx - out) < 23) & (q < 1)

    dk.vox(f"Wing{key}", f"Wing{key}_Grp", C, (min(140 * sx, 280 * sx), -80, 70), (max(140 * sx, 280 * sx), 90, 280), wing,
           lambda x, y, z, n: "navy_lt" if cell(C, x, y, z) > 0.8 or abs(n[0]) > 0.5 and abs(y - 6) < 28 and 130 < z < 180 else "navy_dk" if cell(C, x, y, z) < 0.25 else "navy")
    G = f"Leg{key}_Grp"
    mk.cbox(f"Foot{key}", (74 * sx, -76, 14), (80, 120, 26), "beak_dk", G, ch=0, col_top="beak")
    for i in range(3):
        mk.cbox(f"Toe{key}{i}", (74 * sx + (i - 1) * 30, -142, 12), (24, 34, 24), "beak", G, ch=0, col_top="beak_lt")
dk.vox("Tail", "Tail_Grp", C, (-60, 140, 56), (60, 240, 130), dk.union(dk.box(-42, 42, 150, 196, 70, 112), dk.box(-14, 14, 180, 214, 84, 126)), lambda x, y, z, n: "sn_lt" if n[2] > 0.5 else "sn")
wk.run(OUT, "snowball_penguin.blend", RENDER, ANIM, "Head_Grp", {"LegL_Grp": 0, "LegR_Grp": 0.5}, ("Tail_Grp",), wings=(("WingL_Grp", -16), ("WingR_Grp", 16)), amp=20, fx="spark")
