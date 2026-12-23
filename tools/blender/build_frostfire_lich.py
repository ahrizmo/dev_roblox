"""Frostfire-Lich (Secret, Volcan) : roi squelette mi-glace mi-lave, couronne d'os, cape en lambeaux, bâton de flamme.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_frostfire_lich.py -- --out assets\\monsters\\frostfire_lich [--norender] [--noanim]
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

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/frostfire_lich")
HEX = {"bone": "d8ccb0", "bone_lt": "ece2c8", "bone_dk": "a8997c", "void": "150e14", "cape": "3a2d48", "cape_lt": "4f3f5e", "cape_dk": "271e33", "teal": "2f4a5c", "loin": "5a3a52",
       "blue": "3f5f8a", "blue_lt": "5a7ea8", "blue_dk": "2c456a", "red": "78352a", "red_lt": "964838", "red_dk": "54241e", "wood": "5e4334", "wood_dk": "3f2c24", "belt": "4a3426", "gold": "b09468", "stone": "6c6f76", "stone_dk": "52555c", "stone_lt": "83868c", "thorn": "3a2820"}
GLOW = {"ice": ("5ad0ff", 1.5), "lava": ("ff7a22", 1.4), "fire": ("ff5a3a", 1.4)}
mk.setup("FrostfireLich", HEX, GLOW, px_height=437, height=4.0, texel=0.045, seed=18)
rnd = random.Random(5)
C = 7
mk.group("Torso_Grp", (0, 10, 130))
mk.group("Head_Grp", (0, -30, 236))
mk.group("Cape_Grp", (0, 60, 262))
mk.group("Loin_Grp", (0, -50, 132))
for key, sx in (("L", 1), ("R", -1)):
    mk.group(f"Arm{key}_Grp", (112 * sx, 6, 244))
    mk.group(f"Leg{key}_Grp", (56 * sx, 0, 112))
mk.group("Staff_Grp", (182, -60, 142), "ArmL_Grp")
mk.group("Disc_Grp", (0, 0, 0))


def side(x):
    """Moitié de glace (sa droite, -X) ou de lave (sa gauche)."""
    return ("blue", "ice") if x < 0 else ("red", "lava")


def armor(plates, w, s=None):
    def f(x, y, z, n):
        base, glow = side(s if s else x)
        g, i = plates.at(x, y, z)
        if g < w * (0.6 if base == "red" else 1):
            if base == "red":
                return glow
            return glow if noise(i, 3) > 0.72 else "blue_dk"
        r = cell(C, x, y, z, 1)
        return mk.shade(base + ("_lt" if r > 0.72 else "_dk" if r < 0.22 else ""), 0.9 + 0.2 * noise(i, 9))

    return f


G = "Torso_Grp"
P = wk.Plates(wk.seeds((-100, -80, 110), (100, 70, 280), 34, 2))
dk.vox("Trunk", G, C, (-120, -90, 98), (120, 84, 294), dk.union(dk.prof([(104, -46, 46), (140, -52, 50), (190, -72, 62), (250, -74, 68), (284, -50, 60)], [(104, 62), (140, 68), (200, 94), (256, 104), (284, 80)]), dk.ell(-46, -52, 222, 46, 34, 34, 2.6), dk.ell(46, -52, 222, 46, 34, 34, 2.6)), armor(P, 3.6))
STAR = ["...#...", ".#.#.#.", "..#o#..", "##ooo##", "..#o#..", ".#.#.#.", "...#..."]
dk.slab("Star", G, STAR, {"#": ("ice", 14), "o": ("bone_lt", 20)}, ((0, -92, 216), (1, 0, 0), (0, 0, 1), (0, -1, 0)), 7, 14, back="blue_dk")
SWIRL = ["####.", "#..#.", "#.##.", "#....", ".###."]
dk.slab("Swirl", G, SWIRL, {"#": ("ice", 8)}, ((-52, -86, 230), (1, 0, 0), (0, 0, 1), (0, -1, 0)), 7, 8, back="blue_dk")
mk.cbox("Belt", (0, -2, 134), (146, 118, 20), "belt", G, ch=3)
dk.slab("Buckle", G, ["..#..", ".#o#.", "#ooo#", ".#o#.", "..#.."], {"#": ("gold", 18), "o": ("ice", 24)}, ((0, -66, 136), (1, 0, 0), (0, 0, 1), (0, -1, 0)), 9, 18, back="gold")
# grands ergots d'os dans le dos
for i, (x, z, d, L, w) in enumerate(((-84, 262, (-0.45, 0.35, 1), 96, 44), (84, 262, (0.45, 0.35, 1), 96, 44), (-34, 236, (-0.2, 1, 0.25), 60, 32), (34, 236, (0.2, 1, 0.25), 60, 32))):
    mk.spike(f"Spur{i}", (x, 56, z), d, L, w, "bone_dk", "bone_lt", G, sides=5, belly=0.45)


def rag(name, grp, w0, w1, z1, z0, y1, y0, cols, seed, curve=0.0, back=True):
    """Tissu en voxels, plus large en bas, ourlet déchiqueté et trous ; entre (z1, y1) en haut et (z0, y0) en bas."""
    cells, W, H = {}, round(2 * w1 / C), round((z1 - z0) / C)
    for i in range(W):
        cut = 1 + 9 * noise(seed, i // 3) + 4 * noise(seed, i, 2)
        for j in range(H):
            t = j / H
            x = (i + 0.5 - W / 2) * C
            if abs(x) < w1 + (w0 - w1) * t and j > cut and not (t < 0.4 and noise(seed, i // 2, j // 2, 4) > 0.93):
                r = noise(seed, i // 2, j // 3, 7)
                cells[(i, j)] = (cols[0] if r < 0.55 else cols[1] if r < 0.8 else cols[2], 8 + 5 * noise(i // 2, seed))

    def bend(p):
        x, y, z = p
        t = max(0, min(1, (z - z0) / (z1 - z0)))
        fold = 8 * math.sin(x * 0.09) * (1 - t)
        return (x, y + y0 + (y1 - y0) * t**0.8 + fold - curve * (abs(x) / w1) ** 2 * 60, z)

    dk.slab_cells(name, grp, cells, W, H, ((0, 0, (z0 + z1) / 2), (1, 0, 0), (0, 0, 1), (0, 1 if back else -1, 0)), C, back=cols[1], side=cols[2], xf=bend)


rag("Cape", "Cape_Grp", 86, 150, 290, 34, 66, 170, ("cape", "cape_lt", "cape_dk"), 1, 0.6)
rag("Tabard", "Loin_Grp", 40, 46, 132, 24, -64, -86, ("loin", "cape_lt", "cape"), 2, 0.2, False)
for i, (x, z) in enumerate(((-40, 196), (52, 206))):  # épines accrochées à la cape
    for q in range(3):
        mk.tube(f"Vine{i}{q}", [(x, 96, z), (x + 20 * math.cos(q * 2.1), 106, z + 20 * math.sin(q * 2.1)), (x + 40 * math.cos(q * 2.1 + 0.4), 112, z + 34 * math.sin(q * 2.1 + 0.4))], [5, 4, 1.5], "thorn", "Cape_Grp", sides=4, smooth=False)

# ---------------- TÊTE : crâne, capuche, couronne ----------------
G = "Head_Grp"
dk.vox("Hood", G, C, (-84, -84, 224), (84, 70, 378), dk.minus(dk.union(dk.ell(0, -6, 300, 74, 70, 74, 2.6), dk.ell(0, 14, 250, 82, 62, 36, 2.6)), dk.box(-52, 52, -120, -10, 226, 352)), lambda x, y, z, n: "cape_lt" if cell(C, x, y, z) > 0.8 else "cape_dk" if cell(C, x, y, z) < 0.3 else "cape")


def bone(x, y, z, n):
    if n[1] < -0.5 or y < -70:
        if 296 < z < 330 and 11 < abs(x) < 41 and y > -104:
            return "void"
        if 276 < z < 294 and abs(x) < 9:
            return "void"
    r = cell(C, x, y, z)
    return "bone_lt" if r > 0.7 else "bone_dk" if r < 0.15 else "bone"


dk.vox("Skull", G, C, (-56, -112, 259), (56, 0, 357), dk.union(dk.ell(0, -44, 316, 50, 58, 42, 3), dk.box(-42, 42, -96, -20, 270, 310), dk.box(-49, 49, -88, -30, 286, 300)), bone)
dk.vox("Jaw", G, C, (-49, -112, 217), (49, -21, 273), dk.minus(dk.union(dk.box(-35, 35, -98, -40, 220, 241), dk.box(-44, 44, -70, -28, 228, 272)), dk.box(-30, 30, -92, -30, 236, 300)), bone)
mk.cbox("Maw", (0, -56, 256), (72, 40, 38), "void", G, ch=0)
for i in range(6):
    x = (i - 2.5) * 12
    mk.cbox(f"TT{i}", (x, -97, 264), (9, 9, 17), "bone_lt", G, ch=1.5)
    mk.cbox(f"TB{i}", (x * 0.9, -97, 246), (8, 8, 14), "bone", G, ch=1.5)
for sx, gl in ((1, "fire"), (-1, "ice")):
    mk.cbox(f"Eye{sx}", (26 * sx, -100, 313), (19, 8, 15), gl, G, ch=3, glow=gl)
    mk.cbox(f"EyeW{sx}", (26 * sx, -105, 314), (8, 4, 7), "ffffff", G, ch=0)
    mk.cbox(f"Brow{sx}", (27 * sx, -100, 331), (40, 14, 13), "bone_lt", G, ch=2, rot=(0, 17 * sx, 0))
    mk.cbox(f"Cheek{sx}", (45 * sx, -76, 290), (12, 36, 14), "bone_dk", G, ch=2)
for i in range(11):  # couronne : bandeau et pointes
    a = i / 11 * math.tau - math.pi / 2
    x, y = 70 * math.cos(a), -22 + 74 * math.sin(a)
    mk.cbox(f"Band{i}", (x, y, 350), (44, 13, 28), "bone_dk" if i % 2 else "bone", G, ch=3, rot=(0, 0, math.degrees(a) + 90))
    L = 86 if i == 0 else 58 if i % 2 else 44
    mk.cbox(f"Pt{i}", (x * 1.04, y * 1.04, 360 + L / 2), (17, 13, L), "bone", G, ch=2, rot=(0, 0, math.degrees(a) + 90), taper=(0.25, 0.5), col_top="bone_lt")
dk.slab("CrownGem", G, ["..#..", ".#o#.", "#ooo#", ".#o#.", "..#.."], {"#": ("gold", 12), "o": ("ice", 18)}, ((0, -106, 354), (1, 0, 0), (0, 0, 1), (0, -1, 0)), 7, 12, back="gold")

# ---------------- BRAS ----------------
for key, sx in (("L", 1), ("R", -1)):
    G = f"Arm{key}_Grp"
    fist = (sx * (182 if sx > 0 else 166), -58 if sx > 0 else -30, 142 if sx > 0 else 92)
    elbow = (sx * 160, 6, 182)
    PA = wk.Plates(wk.seeds((sx * 90 - 60 if sx < 0 else 80, -100, 60), (sx * 90 + 40 if sx < 0 else 230, 60, 290), 26, 3 + sx))
    arm = dk.union(dk.ell(sx * 124, 6, 250, 50, 56, 44, 2.8), dk.capsule((sx * 124, 6, 236), elbow, 34, 33, 3), dk.capsule(elbow, fist, 38, 42, 3), dk.box(fist[0] - 27, fist[0] + 27, fist[1] - 32, fist[1] + 30, fist[2] - 28, fist[2] + 26))
    dk.vox(f"Arm{key}", G, C, (min(sx * 63, sx * 245), -112, 49), (max(sx * 63, sx * 245), 77, 308), arm, armor(PA, 3.6, sx))
    mk.hull(f"Paul{key}", [(sx * x, y, z) for x in (82, 176) for y in (-56, 66) for z in (226, 240)] + [(sx * x, y, 300) for x in (92, 150) for y in (-34, 44)], ("blue" if sx < 0 else "red") + "_dk", G, col_top=("blue" if sx < 0 else "red") + "_lt")
    for i in range(4):
        mk.cbox(f"Fing{key}{i}", (fist[0], fist[1] - 32, fist[2] + 18 - i * 14), (50, 16, 12), ("blue" if sx < 0 else "red") + "_lt", G, ch=2)
dk.slab("RuneP", "ArmR_Grp", SWIRL, {"#": ("ice", 9)}, ((-140, -56, 262), (1, -0.25, 0), (0, 0.1, 1), (-0.25, -1, 0.1)), 7, 9, back="blue_dk")
dk.slab("RuneA", "ArmR_Grp", ["###", "#..", "###", "..#", "###"], {"#": ("ice", 9)}, ((-164, -58, 140), (1, 0, 0), (0, 0.2, 1), (0, -1, 0.2)), 7, 9, back="blue_dk")
for i, (x, y, z, d, L) in enumerate(((-122, 10, 290, (-0.15, 0, 1), 78), (-150, 0, 284, (-0.5, -0.1, 1), 62), (-98, 20, 288, (0.2, 0.1, 1), 50), (-190, 0, 176, (-0.8, 0, 1), 66), (-198, -10, 150, (-1, 0, 0.6), 52), (-188, 16, 200, (-0.5, 0.2, 1), 48))):
    dk.crystal(f"Ice{i}", (x, y, z), d, 13, L, "ArmR_Grp", col="7fc4ee", col_top="d8f4ff")
    dk.crystal(f"IceG{i}", (x + 5, y - 5, z), d, 7, L * 0.8, "ArmR_Grp", glow="ice")
for i, (x, y, z, d, L) in enumerate(((172, 10, 262, (1, 0, 0.7), 50), (150, 30, 288, (0.4, 0.4, 1), 48), (200, -20, 176, (1, 0, 0.6), 46), (196, 10, 200, (1, 0.3, 0.8), 40))):
    mk.spike(f"RSpk{i}", (x, y, z), d, L, 28, "red_dk", "red_lt", "ArmL_Grp")
for i in range(5):  # ronces de l'épaule
    a = 0.5 + i * 0.5
    p0 = (146, 18, 286)
    p1 = (p0[0] + 44 * math.cos(a), 24, p0[2] + 40 * math.sin(a))
    mk.tube(f"Thorn{i}", [p0, p1, (p1[0] + 26 * math.cos(a + 0.8), 30, p1[2] + 28 * math.sin(a + 0.8))], [6, 4.5, 1.5], "thorn", "ArmL_Grp", sides=4, smooth=False)
    mk.tube(f"ThornB{i}", [p1, (p1[0] + 20 * math.cos(a - 0.9), 20, p1[2] + 20 * math.sin(a - 0.9))], [4, 1.2], "thorn", "ArmL_Grp", sides=4, sub=1, smooth=False)

# ---------------- BÂTON TORSADÉ ----------------
G = "Staff_Grp"
mk.tube("Shaft", [(150, -62, 8), (170, -62, 90), (186, -60, 170), (196, -60, 236)], [9, 10, 11, 11], "wood", G, sides=6, col2="wood_dk", smooth=False)
for s in (1, -1):  # deux brins qui se croisent puis s'ouvrent autour du feu
    mk.tube(f"Twist{s}", [(196, -60 + 8 * s, 226), (199 + 13 * s, -60, 252), (203 - 13 * s, -60, 280), (207 + 30 * s, -60, 306), (209 + 38 * s, -60, 336), (210 + 22 * s, -60, 372)], [9, 9, 9, 10, 9, 3], "wood", G, sides=5, col2="wood_dk", smooth=False)
for z, x in ((100, 172), (150, 183), (212, 193)):
    mk.cbox(f"Ring{z}", (x, -61, z), (28, 28, 8), "gold", G, ch=3)
dk.slab("StaffGem", G, ["..#..", ".###.", "##o##", "##o##", ".###.", "..#.."], {"#": ("fire", 16), "o": ("bone_lt", 20)}, ((209, -60, 334), (1, 0, 0), (0, 0, 1), (0, -1, 0)), 9, 16)
wk.flame("StaffFire", G, C, (209, -60, 352), 38, 30, 84, 80, tongues=2, cols=("fire", "fire", "e8604a", "f08a70"))
dk.slab("Foot", G, [".#.", "###", "###", ".#."], {"#": ("fire", 14)}, ((149, -62, 20), (1, 0, 0), (0, 0, 1), (0, -1, 0)), 8, 14)

# ---------------- JAMBES ET DISQUE ----------------
for key, sx in (("L", 1), ("R", -1)):
    PL = wk.Plates(wk.seeds((sx * 60 - 44, -60, 0), (sx * 60 + 44, 50, 130), 12, 8 + sx))
    f = dk.union(dk.capsule((sx * 52, 0, 112), (sx * 62, -14, 64), 37, 34, 3), dk.box(sx * 64 - 36, sx * 64 + 36, -42, 34, 12, 60), dk.box(sx * 66 - 38, sx * 66 + 38, -74, 34, 6, 28))
    dk.vox(f"Leg{key}", f"Leg{key}_Grp", C, (sx * 60 - 56, -84, 0), (sx * 60 + 56, 56, 147), f, armor(PL, 3.6, sx))
    wk.toes(f"Toe{key}", f"Leg{key}_Grp", sx * 66, -78, 4, (17, 22, 20), 19, ("blue" if sx < 0 else "red") + "_dk", ("blue" if sx < 0 else "red") + "_lt", z=15)
for i in range(16):
    a = i / 16 * math.tau
    p = [(r * math.cos(a + d), r * math.sin(a + d) * 0.98, z) for r in (96, 184 - 6 * (i % 2)) for d in (-0.19, 0.19) for z in (0, 9 - (i % 3))]
    mk.hull(f"Slab{i}", p, "stone_dk", "Disc_Grp", col_top="stone_lt" if i % 3 else "stone")
mk.hull("Core", [(100 * math.cos(i / 12 * math.tau), 100 * math.sin(i / 12 * math.tau), z) for i in range(12) for z in (0, 7)], "stone_dk", "Disc_Grp", col_top="stone")
for i in range(28):
    if i % 7 < 5:
        a = (i + 0.5) / 28 * math.tau
        mk.cbox(f"Rune{i}", (138 * math.cos(a), 138 * math.sin(a), 9), (28, 7, 4), "ice", "Disc_Grp", ch=0, glow="ice", rot=(0, 0, math.degrees(a) + 90))
wk.run(OUT, "frostfire_lich.blend", RENDER, ANIM, "Head_Grp", {"LegL_Grp": 0, "LegR_Grp": 0.5}, amp=16, sway=(("Cape_Grp", 5, 0, 2), ("ArmR_Grp", 8, 0, 1), ("ArmL_Grp", 4, 0, 1)), spin=("Disc_Grp",), glow="ice", fx="fire")
