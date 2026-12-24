"""Marble-Lion (Légendaire, Îles célestes) : lion de marbre veiné d'or, crinière de nuages, pattes-colonnes et fronton de temple.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_marble_lion.py -- --out assets\\monsters\\marble_lion [--norender] [--noanim]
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

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/marble_lion")
HEX = {"mar": "e9e6e4", "mar_lt": "f7f5f3", "mar_dk": "c9c5c6", "vein": "b9b3b6", "flute": "8f8b92", "gold": "d9a53a", "gold_lt": "f3cc62", "gold_dk": "a87726", "blk": "2a2424", "ear": "4a3a34"}
GLOW = {"eye": ("35e0e8", 1.5)}
mk.setup("MarbleLion", HEX, GLOW, px_height=526, height=4.0, texel=0.05, seed=23)
C = 10
mk.group("Torso_Grp", (0, 40, 200))
mk.group("Head_Grp", (0, -130, 320))
for key, x, y, z in (("FL", 104, -90, 176), ("FR", -104, -90, 176), ("BL", 84, 150, 200), ("BR", -84, 150, 200)):
    mk.group(f"Leg{key}_Grp", (x, y, z))
mk.group("Tail0_Grp", (0, 196, 220))
mk.group("Tail1_Grp", (0, 276, 120), "Tail0_Grp")


def marble(x, y, z, n):
    """Marbre blanc : veines d'or et grises en diagonales brisées."""
    w = 18 * math.sin((y + x) * 0.035) + 14 * math.sin(z * 0.06 + x * 0.02)
    if abs(((z + y * 0.9 + x * 0.6 + w + 1000) % 96) - 48) < 4.5 and cell(30, x, y, z, 2) > 0.3:
        return "gold" if cell(C, x, y, z) > 0.25 else "gold_dk"
    if abs(((z * 0.8 - y + x * 0.4 - w + 1000) % 74) - 37) < 4 and cell(30, x, y, z, 7) > 0.45:
        return "vein"
    r = cell(20, x, y, z)
    return "mar_lt" if r > 0.7 else "mar_dk" if r < 0.1 else "mar"


G = "Torso_Grp"
dk.vox("Trunk", G, C, (-110, -150, 110), (110, 220, 280), dk.union(dk.box(-82, 82, -120, 110, 130, 240), dk.box(-94, 94, 70, 196, 126, 236), dk.box(-74, 74, 80, 206, 140, 246)), marble)
for i in range(16):  # arête dorée du dos
    y = -40 + i * 15
    mk.cbox(f"Ridge{i}", (0, y, 252 - i * 0.6), (46 - (i % 2) * 14, 16, 26 + 10 * (i % 2)), "gold_dk" if i % 3 == 0 else "gold", G, ch=0, col_top="gold_lt")
# fronton de temple sur chaque épaule
PED = [".......#.......", "......###......", ".....##o##.....", "....##ooo##....", "...##ooooo##...", "..##ooooooo##..", ".#############.", "###############"]
for sx in (1, -1):
    dk.slab(f"Ped{sx}", G, PED, {"#": ("gold", 40), "o": ("gold_dk", 28)}, ((122 * sx, -78, 252), (0, 1, 0), (0, 0, 1), (sx, 0, 0)), 14, 40, back="gold_dk")
    mk.cbox(f"Arch{sx}", (122 * sx, -78, 188), (54, 196, 18), "gold", G, ch=0, col_top="gold_lt")
    mk.cbox(f"Arch2{sx}", (120 * sx, -78, 172), (46, 176, 14), "gold_dk", G, ch=0)
    mk.cbox(f"Band{sx}", (86 * sx, 60, 150), (12, 120, 12), "gold", G, ch=0)

# ---------------- PATTES ----------------
for key, sx in (("L", 1), ("R", -1)):
    G = f"LegF{key}_Grp"
    cx = 106 * sx

    def column(x, y, z, n, cx=cx):
        """Colonne cannelée."""
        if 44 < z < 156 and n[2] == 0:
            u = (x - cx) if n[1] else (y + 90)
            return "flute" if int((u + 200) // C) % 2 == 0 else "mar_lt"
        return marble(x, y, z, n)

    dk.vox(f"FLeg{key}", G, C, (cx - 60, -170, 0), (cx + 60, -30, 180), dk.union(dk.box(cx - 40, cx + 40, -130, -50, 36, 170), dk.box(cx - 46, cx + 46, -138, -44, 152, 176), dk.box(cx - 48, cx + 48, -160, -44, 0, 42)), column)
    G = f"LegB{key}_Grp"
    cx = 88 * sx
    f = dk.union(dk.prof([(0, 92, 190), (40, 100, 190), (70, 130, 196), (110, 104, 204), (230, 92, 200)], [(0, 38), (70, 34), (110, 42), (230, 40)], cx))
    dk.vox(f"BLeg{key}", G, C, (cx - 60, 80, 0), (cx + 60, 220, 240), f, marble)
    for bk, x, y in (("F", 106, -164), ("B", 88, 88)):
        wk.toes(f"Toe{bk}{key}", f"Leg{bk}{key}_Grp", x * sx, y, 4, (19, 26, 30), 22, "mar", "mar_lt")

# ---------------- CRINIÈRE DE NUAGES ----------------
rnd = random.Random(5)
puffs = [(0, -60, 300, 120)]
for i in range(34):
    a, b = rnd.uniform(0, math.tau), rnd.uniform(-0.65, 1.2)
    c = math.cos(b)
    puffs.append((118 * c * math.cos(a), -52 + 104 * c * abs(math.sin(a)) * (1 if i % 5 else -0.2), 302 + 124 * math.sin(b), rnd.uniform(36, 54)))
puffs += [(0, -150, 210, 54), (40, -140, 236, 50), (-40, -140, 236, 50), (0, -160, 170, 34), (84, -120, 270, 50), (-84, -120, 270, 50), (96, -116, 330, 50), (-96, -116, 330, 50), (62, -108, 396, 48), (-62, -108, 396, 48), (0, -96, 420, 46)]


def mane(x, y, z, n):
    i = min(range(len(puffs)), key=lambda k: ((x - puffs[k][0]) ** 2 + (y - puffs[k][1]) ** 2 + (z - puffs[k][2]) ** 2) / puffs[k][3] ** 2)
    q = noise(i, 4)
    return mk.shade("mar_lt" if q > 0.4 else "mar", 0.93 + 0.09 * q + (0.03 if n[2] > 0.5 else 0))


G = "Head_Grp"
hollow = dk.minus(dk.union(*[dk.ell(x, y, z, r, r, r * 0.8, 3) for x, y, z, r in puffs]), dk.box(-60, 60, -400, -140, 236, 392))
dk.vox("Mane", G, 12, (-200, -230, 110), (200, 130, 490), hollow, mane)
skull = dk.union(dk.box(-58, 58, -190, -100, 260, 390), dk.box(-36, 36, -226, -180, 256, 322), dk.box(-24, 24, -206, -180, 236, 262))


def face(x, y, z, n):
    if n[1] < -0.5 and y > -200 and 334 < z < 372 and abs(x) < 58:
        return "gold_lt" if cell(C, x, z) > 0.5 else "gold"
    return marble(x, y, z, n)


dk.vox("Skull", G, C, (-70, -230, 230), (70, -90, 400), skull, face)
dk.slab("Nose", G, ["#####", ".###.", "..#..", "..#..", "#####"], {"#": ("blk", 14)}, ((0, -230, 296), (1, 0, 0), (0, 0, 1), (0, -1, 0)), 10, 14, back="mar")
for sx in (1, -1):
    mk.cbox(f"Eye{sx}", (34 * sx, -193, 340), (32, 8, 13), "eye", G, ch=0, glow="eye")
    mk.cbox(f"EyeD{sx}", (22 * sx, -196, 330), (14, 8, 9), "blk", G, ch=0)
    mk.cbox(f"Brow{sx}", (36 * sx, -194, 356), (46, 14, 12), "gold", G, ch=0, rot=(0, 14 * sx, 0), col_top="gold_lt")
    mk.cbox(f"Ear{sx}", (78 * sx, -150, 408), (44, 30, 42), "ear", G, ch=6)
    mk.cbox(f"EarI{sx}", (78 * sx, -166, 406), (24, 6, 24), "blk", G, ch=0)
    # lauriers : feuilles d'or de part et d'autre de la tête, puis en collier
    for i in range(6):
        t = i / 5
        x, y, z = (112 + 14 * math.sin(t * 3)) * sx, -168 - 6 * t, 300 + t * 116
        for s in (1, -1):
            mk.cbox(f"Lau{sx}{i}{s}", (x + s * 14, y, z + 6), (15, 14, 28), "gold" if i % 2 else "gold_lt", G, ch=2, rot=(0, s * 32, 0), taper=(0.6, 0.6))
    for i in range(5):
        t = i / 4
        x, y, z = (92 - 66 * t) * sx, -186 - 12 * t, 240 - 54 * t
        for s in (1, -1):
            mk.cbox(f"Col{sx}{i}{s}", (x + s * 8, y, z + s * 9), (26, 14, 13), "gold" if i % 2 else "gold_lt", G, ch=2, rot=(0, 36 * sx, 0))
dk.slab("Crown", G, ["..#..", "..#..", ".###.", "#.#.#", "##o##", ".###.", "..#.."], {"#": ("gold", 16), "o": ("gold_lt", 22)}, ((0, -196, 404), (1, 0, 0), (0, 0.1, 1), (0, -1, 0.1)), 12, 16, back="gold_dk")

# ---------------- QUEUE ----------------
wk.Path([(0, 194, 226), (0, 236, 190), (0, 280, 118)], [20, 17, 15]).vox("TailA", "Tail0_Grp", C, marble)
wk.Path([(0, 276, 124), (0, 310, 70), (0, 336, 44)], [15, 13, 12]).vox("TailB", "Tail1_Grp", C, marble)
dk.vox("Tuft", "Tail1_Grp", C, (-40, 310, 0), (40, 410, 80), dk.capsule((0, 338, 40), (0, 384, 26), 27, 14, 2.6), lambda x, y, z, n: "gold_lt" if cell(C, x, y, z) > 0.6 else "gold_dk" if cell(C, x, y, z) < 0.2 else "gold")
for i in range(7):
    mk.cbox(f"TailR{i}", (0, 206 + i * 13, 236 - i * 14), (14, 14, 14), "gold", "Tail0_Grp", ch=0)
wk.run(OUT, "marble_lion.blend", RENDER, ANIM, "Head_Grp", {"LegFL_Grp": 0, "LegBR_Grp": 0.05, "LegFR_Grp": 0.5, "LegBL_Grp": 0.55}, ("Tail0_Grp", "Tail1_Grp"), amp=16, glow="eye", fx="gold_lt")
