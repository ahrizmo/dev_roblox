"""Frost-Corsair (Mythique, Montagnes glacées) : capitaine squelette gelé, tricorne, manteau en lambeaux et pistolet de givre.
Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_frost_corsair.py -- --out assets\\monsters\\frost_corsair [--norender] [--noanim]
Coordonnées en pixels de la planche agrandie 2 fois ; exporté par export_monster_mesh.py.
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import desert_kit as dk  # noqa: E402
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
import world_kit as wk  # noqa: E402
from desert_kit import cell, noise  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/frost_corsair")
HEX = {"fur": "dfe3ee", "fur_lt": "eaedf6", "fur_dk": "d0d6e4", "b": "a9cbe6", "b_lt": "c4def0", "b_dk": "86aed0", "shade": "8f9db8", "blk": "1c1d28", "ear": "6f86a8", "ear_dk": "546a8c", "cry": "8ad2f0", "cry_lt": "e2f8ff", "cry_dk": "56aedd"}
HEX = {"coat": "343251", "coat_lt": "464469", "coat_dk": "28263d", "brz": "9a7048", "brz_lt": "bd9162", "brz_dk": "6e4d33", "lea": "5a3636", "lea_lt": "744848", "lea_dk": "432829", "bone": "c9d6da", "bone_lt": "e6eef0", "bone_dk": "93a5ae", "void": "14121d",
       "hair": "b7ccd6", "hair_lt": "dbe9ee", "hair_dk": "8ba6b6", "ice": "8fd6e6", "ice_lt": "d8f6fb", "ice_dk": "5aa9c4", "metal": "4c5a70"}
GLOW = {"eye": ("74fbf2", 1.8), "frost": ("8ff0f2", 1.2)}
mk.setup("FrostCorsair", HEX, GLOW, px_height=530, height=4.0, texel=0.045, seed=34, grain=0.45)
C = 9
mk.group("Torso_Grp", (0, 10, 160))
mk.group("Head_Grp", (0, 0, 288))
mk.group("Cape_Grp", (0, 70, 276))
mk.group("ArmL_Grp", (108, 10, 262))
mk.group("ArmR_Grp", (-108, 10, 262))
mk.group("LegL_Grp", (50, 0, 120))
mk.group("LegR_Grp", (-50, 0, 120))


def cloth(x, y, z, n):
    r = cell(C, x, y, z)
    return "coat_lt" if r > 0.86 or n[2] > 0.5 else "coat_dk" if r < 0.2 else "coat"


def leather(x, y, z, n):
    r = cell(C, x, y, z)
    return "lea_lt" if r > 0.82 or n[2] > 0.5 else "lea_dk" if r < 0.2 else "lea"


def gem(name, grp, p, d, r, L, glow=False):
    dk.crystal(name, p, d, r, L, grp, col="ice_dk" if noise(*p) > 0.6 else "ice", col_top="ice_lt")
    if glow:
        dk.crystal(name + "G", tuple(a - b for a, b in zip(p, (0, r * 0.35, 0))), d, r * 0.7, L * 0.9, grp, glow="frost")


# ---------------- MANTEAU ----------------
G = "Torso_Grp"
dk.vox("Coat", G, C, (-110, -70, 90), (110, 100, 300), dk.union(dk.box(-84, 84, -54, 78, 118, 210), dk.box(-96, 96, -58, 82, 196, 284), dk.box(-70, 70, -48, 72, 276, 298)), cloth)
mk.cbox("Vest", (0, -62, 210), (58, 14, 150), "coat_dk", G, ch=0)
for sx in (1, -1):
    mk.cbox(f"Lapel{sx}", (44 * sx, -64, 226), (18, 16, 126), "brz", G, ch=2, rot=(0, 7 * sx, 0), col_top="brz_lt")
    for i in range(3):
        mk.cbox(f"Btn{sx}{i}", (70 * sx, -62, 262 - i * 26), (16, 12, 9), "brz_lt", G, ch=2)
    mk.hull(f"Skirt{sx}", [(x * sx, y, z) for x, z in ((14, 158), (94, 158), (108, 74), (84, 46), (26, 84)) for y in (-66, -48)], "coat_dk", G, col_top="coat_lt")
    mk.cbox(f"Hem{sx}", (102 * sx, -58, 106), (9, 22, 92), "brz_dk", G, ch=1, rot=(0, -9 * sx, 0))
    mk.hull(f"SkirtS{sx}", [(x * sx, y, z) for x, y, z in ((92, -50, 158), (92, 70, 158), (112, -56, 60), (116, 84, 44), (100, -50, 74), (100, 70, 60))], "coat_dk", G, col_top="coat")
    for i, (x, h) in enumerate(((36, 26), (62, 36), (88, 24))):
        mk.spike(f"Ici{sx}{i}", (x * sx, -58, 84 - 22 * (i == 1)), (0, 0, -1), h, 15, "ice", "ice_lt", G)
mk.cbox("Belt", (0, 8, 168), (184, 148, 24), "lea", G, ch=3, col_top="lea_lt")
dk.slab("Buckle", G, ["#####", "#...#", "#.o.#", "#...#", "#####"], {"#": ("brz_lt", 16), "o": ("brz", 14)}, ((0, -70, 168), (1, 0, 0), (0, 0, 1), (0, -1, 0)), 9, 14)
mk.cbox("Strap", (-66, -60, 136), (20, 22, 60), "lea_dk", G, ch=2, rot=(0, 14, 0))
mk.cbox("Pouch", (-78, -62, 112), (40, 26, 38), "lea", G, ch=4, col_top="lea_lt")
mk.cbox("PouchB", (-78, -77, 118), (12, 6, 12), "brz_lt", G, ch=0)
SK = [".#####.", "#######", "#v###v#", "#v###v#", "###v###", ".#####.", ".#.#.#."]
dk.slab("Skull0", G, SK, {"#": ("bone_lt", 16), "v": ("void", 6)}, ((0, -78, 262), (1, 0, 0), (0, 0, 1), (0, -1, 0)), 7, 14, back="bone_dk")
dk.slab("SkullPlume", G, ["###", ".#.", ".#.", ".#."], {"#": ("brz_lt", 10)}, ((0, -74, 224), (1, 0, 0), (0, 0, 1), (0, -1, 0)), 7, 10)

# ---------------- CAPE EN LAMBEAUX ----------------
cells, W, H = {}, 42, 28
for i in range(W):
    q = i / W
    cut = 1 + 5 * abs(((q * 5.5) % 1) - 0.5) * 2 + 2 * noise(i // 2, 4)
    for j in range(H):
        t = j / H
        x = (i + 0.5 - W / 2) / (W / 2)
        if abs(x) > 0.62 + 0.38 * (1 - t) ** 0.8 or j < cut:
            continue
        if 0.16 < t < 0.44 and noise(i // 2, j // 3, 11) > 0.87 or 0.2 < t < 0.36 and noise(i // 3, j // 2, 5) > 0.92:
            continue
        r = noise(i // 2, j // 3, 7)
        cells[(i, j)] = ("ice" if j < cut + 1.6 else "ice_dk" if j < cut + 2.6 and r > 0.4 else "coat_lt" if r > 0.85 else "coat_dk" if r < 0.3 else "coat", 11)


def drape(p):
    x, y, z = p
    t = max(0, min(1, (z - 26) / 252))
    b = x / 190
    return (x, y + 82 + 98 * (1 - t) ** 1.2 - b * b * 118 * (1 - 0.35 * t) + 7 * math.sin(x * 0.07) * (1 - t), z)


dk.slab_cells("Cape", "Cape_Grp", cells, W, H, ((0, 0, 152), (1, 0, 0), (0, 0, 1), (0, 1, 0)), 9, back="coat_dk", side="coat_dk", xf=drape)
mk.hull("Yoke", [(x, y, z) for x, y, z in ((-118, 40, 286), (118, 40, 286), (-96, 112, 290), (96, 112, 290), (0, 168, 204), (0, 120, 200), (-64, 140, 240), (64, 140, 240), (0, 60, 296))], "coat_dk", "Cape_Grp", col_top="coat_lt")
for i, (x, z, L) in enumerate(((0, 208, 58), (-30, 224, 44), (30, 224, 44), (-62, 240, 40), (62, 240, 40), (-90, 254, 34), (90, 254, 34))):
    mk.spike(f"Fringe{i}", (x, 160 - abs(x) * 0.42, z + 8), (0, 0.15, -1), L, 24, "ice", "ice_lt", "Cape_Grp")

# ---------------- TÊTE ----------------
G = "Head_Grp"
hood = dk.minus(dk.union(dk.box(-80, 80, -44, 118, 296, 406), dk.box(-66, 66, -30, 134, 290, 400), dk.box(-88, 88, 6, 112, 288, 344)), dk.box(-56, 56, -80, 20, 280, 396))
dk.vox("Hood", G, C, (-100, -60, 280), (100, 150, 414), hood, cloth)


def bone(x, y, z, n):
    if n[1] < -0.5 and y < -50:
        if 340 < z < 368 and 9 < abs(x) < 46:
            return "void"
        if 324 < z < 342 and abs(x) < 9:
            return "void"
    r = cell(C, x, y, z)
    return "bone_lt" if r > 0.7 else "bone_dk" if r < 0.12 else "bone"


dk.vox("Skull", G, C, (-60, -90, 300), (60, 30, 410), dk.union(dk.box(-52, 52, -74, 20, 334, 402), dk.box(-44, 44, -78, 10, 318, 344)), bone)
mk.cbox("Maw", (0, -46, 314), (66, 44, 22), "void", G, ch=0)
mk.cbox("Jaw", (0, -48, 298), (70, 52, 17), "bone_dk", G, ch=4, col_top="bone")
for i in range(6):
    mk.cbox(f"TT{i}", ((i - 2.5) * 12, -76, 319), (9, 8, 15), "bone_lt", G, ch=1)
    mk.cbox(f"TB{i}", ((i - 2.5) * 11, -73, 307), (8, 7, 11), "bone", G, ch=1)
for sx in (1, -1):
    mk.cbox(f"Eye{sx}", (28 * sx, -78, 353), (25, 8, 15), "eye", G, ch=2, glow="eye", rot=(0, 10 * sx, 0))
    mk.cbox(f"Brow{sx}", (30 * sx, -79, 371), (46, 14, 13), "bone_lt", G, ch=2, rot=(0, -15 * sx, 0))
    for i, (x, y, z, w, h) in enumerate(((66, -78, 404, 24, 116), (78, -64, 400, 26, 156), (92, -40, 392, 26, 176), (72, -80, 350, 20, 104), (84, -74, 330, 22, 112), (96, -18, 380, 24, 150))):
        mk.hull(f"Hair{sx}{i}", [(x * sx + a * w / 2, y + b * 9, z) for a in (-1, 1) for b in (-1, 1)] + [(x * sx + a * w / 2 + 5 * sx, y + b * 9 - 5, z - h * 0.62) for a in (-1, 1) for b in (-1, 1)] + [(x * sx - 4 * sx, y - 10, z - h)], "hair_dk" if i % 3 == 2 else "hair", G, col_top="hair_lt")
# tricorne : calotte, trois rebords relevés bordés de bronze
mk.hull("Crown", [(x, y, z) for x in (-78, 78) for y in (-62, 98) for z in (402,)] + [(x, y, 470) for x in (-60, 60) for y in (-40, 76)], "coat_dk", G, col_top="coat_lt")
brim = lambda x, z: -104 + (abs(x) / 148) ** 1.5 * 64 - (z - 400) * 0.12  # noqa: E731
# panneau avant découpé en bandes symétriques (sa forme n'est pas convexe)
strips = [((0, 408), (0, 486), (24, 530), (44, 526), (66, 474), (60, 401)), ((60, 401), (66, 474), (132, 452), (148, 400), (112, 392))]
for sx in (1, -1):
    for i, st in enumerate(strips):
        mk.hull(f"Flap{sx}{i}", [(x * sx, brim(x, z) + d, z) for x, z in st for d in (0, 17)], "coat_dk", G, col_top="coat_lt")
    edge = [(0, 484), (24, 530), (44, 526), (66, 474), (132, 452), (148, 400)]
    for i, (a, b) in enumerate(zip(edge, edge[1:])):
        mk.tube(f"Trim{sx}{i}", [(a[0] * sx, brim(*a) - 1, a[1]), (b[0] * sx, brim(*b) - 1, b[1])], 8, "brz", G, sides=4, sub=1, smooth=False, col2="brz_lt")
    low = [(0, 408), (60, 400), (112, 392), (148, 400)]
    for i, (a, b) in enumerate(zip(low, low[1:])):
        mk.tube(f"TrimL{sx}{i}", [(a[0] * sx, brim(*a) - 1, a[1]), (b[0] * sx, brim(*b) - 1, b[1])], 6, "brz_dk", G, sides=4, sub=1, smooth=False)
    # rebords latéraux, relevés vers l'arrière
    mk.hull(f"SideB{sx}", [(x * sx, y, z) for x, y, z in ((146, -40, 398), (150, -34, 450), (112, 126, 398), (120, 130, 440), (70, 60, 398), (76, 60, 426), (128, -38, 398), (100, 118, 440))], "coat_dk", G, col_top="coat")
    mk.tube(f"TrimS{sx}", [(149 * sx, -36, 450), (138 * sx, 50, 444), (116 * sx, 132, 440)], 8, "brz", G, sides=4, sub=2, smooth=False)
    for i, (x, z) in enumerate(((78, 444), (112, 422))):
        gem(f"HatC{sx}{i}", G, (x * sx, brim(x, z) - 2, z + 6), (0.1 * sx, -0.35, -1), 9, 32)
mk.hull("BackB", [(x, y, z) for x, y, z in ((-116, 124, 396), (116, 124, 396), (-120, 132, 440), (120, 132, 440), (-70, 60, 398), (70, 60, 398), (0, 150, 396), (0, 158, 446))], "coat_dk", G, col_top="coat")
mk.tube("TrimB", [(-118, 133, 441), (0, 160, 447), (118, 133, 441)], 8, "brz", G, sides=4, sub=2, smooth=False)

# ---------------- BRAS ----------------
for key, sx in (("L", 1), ("R", -1)):
    G = f"Arm{key}_Grp"
    if sx > 0:
        el, fi = (138, 14, 178), (146, -6, 116)
    else:
        el, fi = (-146, -14, 212), (-150, -96, 222)
    dk.vox(f"Arm{key}", G, C, (min(90 * sx, 190 * sx), -130, 70), (max(90 * sx, 190 * sx), 60, 296), dk.capsule((114 * sx, 10, 262), el, 34, 32, 4), cloth)
    dk.vox(f"Glove{key}", G, C, (min(90 * sx, 200 * sx), -150, 66), (max(90 * sx, 200 * sx), 60, 270), dk.union(dk.capsule(el, fi, 34, 36, 5), dk.box(fi[0] - 30, fi[0] + 30, fi[1] - 32, fi[1] + 26, fi[2] - 34, fi[2] + 22)), leather)
    # épaulière de bronze hérissée de glace
    mk.hull(f"Pad{key}", [(x * sx, y, z) for x, y, z in ((78, -48, 306), (78, 66, 306), (150, -52, 278), (150, 70, 278), (170, -36, 256), (170, 54, 256), (100, -56, 268), (100, 72, 268), (110, -36, 322), (110, 52, 322))], "coat_dk", G, col_top="coat_lt")
    mk.tube(f"PadR{key}", [(84 * sx, -58, 292), (124 * sx, -62, 270), (172 * sx, -46, 250), (182 * sx, 10, 244), (172 * sx, 64, 250), (124 * sx, 80, 270), (84 * sx, 74, 292)], 11, "brz", G, sides=5, sub=2, smooth=False, col2="brz_lt")
    mk.tube(f"PadQ{key}", [(112 * sx, -54, 300), (150 * sx, -20, 304), (152 * sx, 34, 304), (112 * sx, 68, 300)], 8, "brz_lt", G, sides=5, sub=2, smooth=False)
    mk.spike(f"PadS{key}", (166 * sx, 8, 268), (sx, 0, 0.35), 44, 26, "brz_dk", "brz_lt", G)
    gem(f"PadC{key}0", G, (132 * sx, 6, 306), (0.12 * sx, 0, 1), 19, 74, True)
    for i, (x, y, z, d, L) in enumerate(((150, -30, 294, (0.6, -0.3, 1), 46), (108, 40, 308, (-0.1, 0.4, 1), 46), (152, 44, 292, (0.7, 0.4, 1), 42))):
        gem(f"PadC{key}{i + 1}", G, (x * sx, y, z), (d[0] * sx, d[1], d[2]), 13, L)
    for i in range(5):
        a = (i - 2) * 0.55
        mk.spike(f"PadI{key}{i}", ((150 + 26 * math.cos(a)) * sx, 8 + 58 * math.sin(a), 248), (0.12 * sx, 0, -1), 42 + 14 * (i % 2), 20, "ice", "ice_lt", G)
G = "ArmL_Grp"
mk.cbox("CuffL", (142, 6, 154), (78, 76, 18), "brz_dk", G, ch=4, col_top="brz")
for i in range(3):
    mk.cbox(f"FinL{i}", (128 + i * 20, -42, 100), (17, 14, 40), "lea_dk", G, ch=2)
mk.hull("Tag", [(x, y, z) for x, y, z in ((156, 64, 150), (196, 60, 150), (170, 70, 62), (208, 66, 74), (156, 74, 150), (196, 70, 150))], "coat_dk", G, col_top="coat_lt")

# ---------------- PISTOLET DE GIVRE ----------------
G = "ArmR_Grp"
X, Z = -150, 262
mk.cbox("CuffR", (-148, -60, 218), (80, 18, 76), "brz_dk", G, ch=4, col_top="brz")
mk.hull("Grip", [(X + x, y, z) for x in (-13, 13) for y, z in ((-84, 262), (-118, 262), (-62, 190), (-92, 182))], "lea_dk", G, col_top="lea_lt")
mk.cbox("Lock", (X, -124, Z + 6), (34, 84, 40), "brz", G, ch=5, col_top="brz_lt")
mk.cbox("Hammer", (X, -92, Z + 38), (12, 18, 34), "brz_lt", G, ch=2, rot=(-24, 0, 0))
mk.tube("Drum", [(X, -128, Z + 6), (X, -188, Z + 6)], 30, "metal", G, sides=8, sub=1, smooth=False)
for i in range(6):
    a = i / 6 * math.tau
    mk.cbox(f"Cham{i}", (X + 28 * math.cos(a), -160, Z + 6 + 28 * math.sin(a)), (9, 44, 9), "frost", G, ch=0, glow="frost", rot=(0, -math.degrees(a), 0))
mk.tube("Barrel", [(X, -184, Z + 8), (X, -270, Z + 8)], [22, 19], "lea", G, sides=8, sub=1, smooth=False, col2="lea_lt")
for y in (-192, -262):
    mk.tube(f"Ring{y}", [(X, y, Z + 8), (X, y - 15, Z + 8)], 27, "brz", G, sides=8, sub=1, smooth=False)
mk.tube("TrigG", [(X, -114, 240), (X, -128, 218), (X, -150, 226), (X, -154, 244)], 4, "brz", G, sides=4, sub=2, smooth=False)
gem("MuzzleC", G, (X, -268, Z + 8), (0, -1, 0.02), 22, 84, True)
for i in range(7):  # éclats de glace autour de la bouche
    a = i / 7 * math.tau
    c, s = math.cos(a), math.sin(a)
    gem(f"Muz{i}", G, (X + 18 * c, -262 - 6 * (i % 2), Z + 8 + 18 * s), (0.75 * c, -0.75, 0.75 * s), 11, 44 + 10 * (i % 3))
for i, (y, L) in enumerate(((-210, 30), (-234, 42), (-254, 30))):
    mk.spike(f"MuzI{i}", (X, y, Z - 8), (0, 0, -1), L, 14, "ice", "ice_lt", G)
wk.flame("Mist", G, 8, (X, -248, Z + 26), 30, 26, 76, 51, lean=(10, 14), tongues=2, cols=("frost", "frost", "ice_lt", "ice"))

# ---------------- JAMBES ----------------
for key, sx in (("L", 1), ("R", -1)):
    G = f"Leg{key}_Grp"
    cx = 50 * sx
    dk.vox(f"Leg{key}", G, C, (cx - 50, -90, 0), (cx + 50, 60, 140), dk.union(dk.box(cx - 32, cx + 32, -34, 36, 40, 140), dk.box(cx - 40, cx + 40, -44, 42, 0, 62), dk.box(cx - 42, cx + 42, -76, 42, 0, 30)), lambda x, y, z, n: "coat_dk" if z < 62 and cell(C, x, y, z) < 0.6 else "coat" if z < 62 else cloth(x, y, z, n))
    mk.cbox(f"Strap{key}", (cx, 0, 72), (80, 84, 16), "lea", G, ch=2, col_top="lea_lt")
    mk.cbox(f"StrB{key}", (cx, -45, 72), (24, 8, 20), "brz_lt", G, ch=2)
wk.run(OUT, "frost_corsair.blend", RENDER, ANIM, "Head_Grp", {"LegL_Grp": 0, "LegR_Grp": 0.5}, amp=18, sway=(("Cape_Grp", 6, 0, 2), ("ArmL_Grp", 8, 0, 1), ("ArmR_Grp", 3, 0, 1)), glow="eye", fx="frost")
