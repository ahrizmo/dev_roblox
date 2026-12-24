"""Eclipse-Jackal (Mythique) : chacal d'ombre marqué de runes dorées, éclipse solaire derrière la tête, fumée noire.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_eclipse_jackal.py -- --out assets\\monsters\\eclipse_jackal [--norender] [--noanim]
Coordonnées en pixels de la planche agrandie 2 fois (mesh_kit, desert_kit) ; exporté par export_monster_mesh.py.
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import desert_kit as dk  # noqa: E402
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
from desert_kit import cell, noise, prism  # noqa: E402
from mathutils import Vector  # noqa: E402
from voxel_kit import k  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/eclipse_jackal")

HEX = {
    "blk": "2a2530", "blk_lt": "3a3442", "blk_dk": "1c1822", "brown": "5a3530", "brown_dk": "432a28", "rune": "d9822a", "rune_lt": "f0a23c", "gold": "f0b04a", "gold_lt": "f8cc74", "gold_dk": "c98528", "void": "050305",
    "ear": "a85a2a",
}
GLOW = {"eye": ("ffd24a", 2.0), "sun": ("ffb63e", 1.4), "mark": ("ff9c2e", 1.0), "fx_ecl": ("ffb63e", 0.8)}
mk.setup("EclipseJackal", HEX, GLOW, px_height=555, height=4.0, texel=0.05, seed=43)
rnd = random.Random(26)
C = 9
mk.group("Torso_Grp", (0, 0, 220))
mk.group("Head_Grp", (0, -160, 320))
mk.group("Eclipse_Grp", (0, -72, 395))
for key, x, y, z in (("FL", 52, -110, 200), ("FR", -52, -110, 200), ("BL", 56, 110, 240), ("BR", -56, 110, 240)):
    mk.group(f"Leg{key}_Grp", (x, y, z))
mk.group("Tail0_Grp", (0, 165, 270))
mk.group("Tail1_Grp", (0, 222, 170), "Tail0_Grp")
mk.group("Smoke_Grp", (0, 300, 90), "Tail1_Grp")

# runes dessinées sur les flancs : (colonne y, ligne z), en voxels
SHO = [".......#...", "......#....", ".....#.....", "....#......", "...#.......", "..#........", "...#.......", "....#......", ".....#.....", "....#......"]
HAU = ["..#....", "...#...", "....#..", ".....#.", "....#..", "...#...", "..#....", "...#...", "....#.."]
BACK = ["....#......#..", "...#......#...", "..#......#....", "...#......#...", "....#......#.."]


def fur(x, y, z, n):
    r = cell(9, x, y, z)
    if z < 62 + 46 * cell(18, x, y, 3):
        return "brown" if r > 0.35 else "brown_dk"
    return "blk_lt" if r > 0.8 else "blk_dk" if r < 0.15 else "blk"


def marks(rows, y0, z1, colr=("rune", "rune_lt", "mark")):
    f = dk.art(rows, {"#": True}, y0, z1, C)
    return lambda x, y, z: (colr[2] if noise(round(y / 9), round(z / 9), 4) > 0.6 else colr[0] if noise(round(y / 9), round(z / 9)) > 0.4 else colr[1]) if f(y, z) or f(y + C, z) else None


back = marks(BACK, -72, 292)


def torso(x, y, z, n):
    ax = abs(x)
    if y < -92 or z > 270:  # collier doré en V
        front = 300 - max(0, 62 - ax) * 1.35 if y < -125 else 300 + (y + 125) * 0.7
        d = z - front
        if -20 < d < 9 and y < -40:
            return "gold_lt" if cell(9, x, y, z) > 0.6 else "gold" if cell(9, x, y, z) > 0.2 else "gold_dk"
        if d >= 9 and y < -120 and int(ax / 9 + z / 9) % 4 == 0 and cell(9, x, z) > 0.4:
            return "ear"
    if abs(n[0]) > 0.5:
        m = back(x, y, z)
        if m:
            return m
    return fur(x, y, max(z, 120), n)


G = "Torso_Grp"
trunk = dk.union(dk.capsule((0, -108, 236), (0, 60, 246), 72, 60, 4), dk.capsule((0, 60, 246), (0, 122, 252), 60, 56, 5), dk.capsule((0, -120, 262), (0, -168, 340), 64, 56, 4), dk.ell(0, -128, 214, 60, 60, 66, 2.6))
dk.vox("Trunk", G, C, (-81, -243, 135), (81, 189, 400), trunk, torso)
for i in range(9):  # crête du dos
    mk.cbox(f"Mane{i}", (rnd.choice((-9, 0, 9)), -60 + i * 21, 306 + rnd.uniform(-3, 6)), (27, 22, 14), "blk_lt" if i % 2 else "blk", G, ch=0)

# ---------------- PATTES ----------------
sho, hau = marks(SHO, -170, 268), marks(HAU, 74, 258)
for key, sx in (("L", 1), ("R", -1)):
    def front(x, y, z, n):
        m = sho(x, y, z) if n[0] * sx > 0.5 else None
        if n[1] < -0.5 and 150 < z < 200 and abs(x) > 60 - (z - 150) * 0.3:
            m = "rune" if cell(9, x, z) > 0.4 else "rune_lt"
        return m or fur(x, y, z, n)

    f = dk.union(dk.prof([(0, -178, -104), (60, -176, -108), (130, -178, -92), (190, -186, -70), (268, -160, -62)], [(0, 25), (150, 27), (200, 32), (268, 28)], 55 * sx), dk.box(55 * sx - 29, 55 * sx + 29, -207, -110, 0, 33))
    dk.vox(f"FLeg{key}", f"LegF{key}_Grp", C, (55 * sx - 36, -216, 0), (55 * sx + 36, -54, 270), f, front)

    def rear(x, y, z, n):
        m = hau(x, y, z) if n[0] * sx > 0.5 else None
        return m or fur(x, y, z, n)

    f = dk.union(dk.prof([(0, 92, 160), (54, 100, 160), (104, 112, 178), (140, 88, 182), (200, 66, 184), (276, 60, 172)], [(0, 24), (110, 25), (180, 32), (276, 30)], 57 * sx), dk.box(57 * sx - 28, 57 * sx + 28, 62, 150, 0, 33))
    dk.vox(f"BLeg{key}", f"LegB{key}_Grp", C, (57 * sx - 36, 54, 0), (57 * sx + 36, 198, 279), f, rear)
    for bk, y in (("F", -208), ("B", 61)):
        for t in (-1, 1):
            mk.cbox(f"Toe{bk}{key}{t}", ((55 if bk == "F" else 57) * sx + t * 9, y, 13), (4, 5, 22), "blk_dk", f"Leg{bk}{key}_Grp", ch=0)
    # volutes de fumée au pied
    for i, (x, y, z, w, h) in enumerate(((98, -160, 12, 30, 12), (112, -160, 28, 12, 34), (100, -160, 46, 30, 12), (90, -160, 66, 40, 12), (76, -160, 86, 12, 34), (100, -160, 100, 30, 12))):
        mk.cbox(f"Curl{key}{i}", (x * sx, y + 40 * (i % 2 == 0) * 0.3, z), (w, 14, h), "blk_lt" if i % 2 else "blk", f"LegF{key}_Grp", ch=0)

# ---------------- TÊTE ----------------
G = "Head_Grp"
MOON = ["...#...", "..#.#..", ".##.##.", ".#...#.", ".##.##.", "..###..", "...#...", "...#..."]
moon = dk.art(MOON, {"#": "gold"}, -31.5, 436, C)


def face(x, y, z, n):
    if n[1] < -0.3 or n[2] > 0.5:
        m = moon(x, z if n[2] < 0.5 else 436 - (y + 232) * 0.2) if z > 366 else None
        if m:
            return m if cell(9, x, z) > 0.4 else "mark"
    if n[0] and abs(x) > 50 and y > -190 and cell(9, y, z, 5) > 0.8 and z < 372:
        return "rune"
    r = cell(9, x, y, z)
    return "blk_lt" if r > 0.7 else "blk"


skull = dk.union(dk.box(-63, 63, -234, -126, 315, 414), dk.box(-54, 54, -225, -126, 405, 432), dk.box(-72, 72, -198, -126, 306, 369), dk.box(-45, 45, -243, -140, 324, 396))
dk.vox("Skull", G, C, (-81, -252, 297), (81, -117, 441), skull, face)
mk.hull("Snout", [(sx * x, y, z) for sx in (-1, 1) for x, y, z in ((34, -236, 366), (34, -236, 306), (22, -308, 338), (24, -306, 304), (20, -250, 374))], "blk", G, col_top="blk_lt")
mk.cbox("Nose", (0, -308, 332), (30, 18, 20), "void", G, ch=4)
mk.cbox("JawL", (0, -266, 300), (40, 70, 14), "blk_dk", G, ch=3)
for sx in (1, -1):
    mk.cbox(f"Eye{sx}", (43 * sx, -243, 360), (24, 8, 16), "eye", G, ch=0, glow="eye")
    mk.cbox(f"EyeS{sx}", (62 * sx, -226, 360), (6, 18, 15), "eye", G, ch=0, glow="eye")
    mk.cbox(f"Brow{sx}", (42 * sx, -242, 375), (40, 12, 10), "blk_dk", G, ch=0, rot=(0, -16 * sx, 0))
EAR = ["....##.", "....##.", "...###.", "...####", "..#####", "..##e##", ".##ee##", ".#eee##", ".#eee##", "##eoe##", "##eoe##", "##ooe##", "##ooe##", "#oooe##", "#ooee##", "#######", "#######"]
for sx in (1, -1):
    dk.slab(f"Ear{sx}", G, EAR, {"#": ("blk", 34), "e": ("ear", 16), "o": ("rune_lt", 16)}, ((57 * sx, -166, 484), (sx, 0.1, 0), (0, 0.08, 1), (0.1 * sx, -1, 0.05)), 8.8, 34, back="blk_dk")

# ---------------- ÉCLIPSE ----------------
cells, B = {}, {}
n_ = 30
for i in range(n_):
    for j in range(n_):
        dx, dy = i + 0.5 - n_ / 2, j + 0.5 - n_ / 2
        r, a = math.hypot(dx, dy), math.atan2(dy, dx)
        ray = abs(((a / math.tau * 11 + 0.25) % 1) - 0.5) * math.tau * r / 11
        if r < 8.2:
            cells[(i, j)] = ("void", 8)
        elif r < 9.4:
            cells[(i, j)] = ("sun", 24)
        elif r < 11.1:
            cells[(i, j)] = ("gold_lt" if noise(i, j) > 0.5 else "gold", 30)
        elif r < 14.4 and ray < 1.35 - (r - 11) * 0.22:
            cells[(i, j)] = ("gold" if noise(i, j) > 0.4 else "gold_dk", 20)
dk.slab_cells("Eclipse", "Eclipse_Grp", cells, n_, n_, ((0, -72, 395), (1, 0, 0), (0, 0, 1), (0, -1, 0)), 9.6, side="gold_dk")

# ---------------- QUEUE DE FUMÉE ----------------


def tail(x, y, z, n):
    if n[2] > 0.5 and abs(x) < 9 and z > 190:
        return "rune" if cell(9, y, 2) > 0.45 else fur(x, y, 200, n)
    return fur(x, y, 200, n)


dk.vox("TailA", "Tail0_Grp", C, (-45, 135, 126), (45, 270, 297), dk.capsule((0, 164, 262), (0, 224, 166), 26, 38, 4), tail)
dk.vox("TailB", "Tail1_Grp", C, (-54, 190, 40), (54, 340, 200), dk.union(dk.capsule((0, 224, 166), (0, 268, 104), 38, 42, 3), dk.capsule((0, 268, 104), (0, 318, 82), 40, 18, 3)), tail)
for i in range(16):
    t = rnd.random()
    mk.cbox(f"Tuft{i}", (rnd.choice((-1, 1)) * rnd.uniform(24, 44), 214 + 90 * t, 176 - 90 * t + rnd.uniform(-16, 16)), (rnd.choice((18, 27)), 18, 9), "blk_lt" if i % 2 else "blk", "Tail1_Grp", ch=0)
for i, (x, y, z, w, h) in enumerate(((0, 330, 62, 60, 12), (0, 356, 78, 14, 34), (0, 344, 98, 36, 12), (0, 326, 116, 14, 30), (0, 340, 134, 46, 12), (0, 376, 172, 40, 12), (0, 390, 160, 12, 18), (0, 372, 104, 26, 12), (14, 300, 50, 40, 10))):
    mk.cbox(f"Smoke{i}", (x + 12 * (i % 3 - 1), y, z), (18, w, h), "blk_lt" if i % 2 else "blk", "Smoke_Grp", ch=0)

vk.ground()
# ---------------- ANIMATIONS ----------------
fx = vk.fx_burst("FX_Eclipse", (0, -2.2, 1.8), 22, 0.1, "fx_ecl", radius=1.0, spread_z=0.6, seed=2)
dk.anim_walk({"LegFL_Grp": 0, "LegBR_Grp": 0.05, "LegFR_Grp": 0.5, "LegBL_Grp": 0.55}, amp=26)
dk.anim_sway("Head_Grp", "Idle", 12)
for i in range(2):
    dk.anim_sway(f"Tail{i}_Grp", "Idle", 9, turns=2, phase=i * 0.2)
    dk.anim_sway(f"Tail{i}_Grp", "Move", 7, turns=2, phase=i * 0.2)
dk.anim_spin("Eclipse_Grp", axis=1)
dk.anim_hook("Head_Grp")
dk.anim_attack("Head_Grp", fx=fx, glow="sun")
mk.done(OUT, "eclipse_jackal.blend", RENDER, ANIM)
