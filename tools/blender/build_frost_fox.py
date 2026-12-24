"""Frost-Fox (Rare, Montagnes glacées) : renard blanc aux cristaux de givre, queue terminée par un grand éclat de glace.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_frost_fox.py -- --out assets\\monsters\\frost_fox [--norender] [--noanim]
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

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/frost_fox")
HEX = {"fur": "dfe3ee", "fur_lt": "eaedf6", "fur_dk": "d0d6e4", "b": "a9cbe6", "b_lt": "c4def0", "b_dk": "86aed0", "shade": "8f9db8", "blk": "1c1d28", "ear": "6f86a8", "ear_dk": "546a8c", "cry": "8ad2f0", "cry_lt": "e2f8ff", "cry_dk": "56aedd"}
GLOW = {"eye": ("4fd8ff", 1.6), "ice": ("7fdcff", 0.9)}
mk.setup("FrostFox", HEX, GLOW, px_height=500, height=4.0, texel=0.05, seed=32, grain=0.3)
C = 10
mk.group("Torso_Grp", (0, 0, 200))
mk.group("Head_Grp", (0, -80, 270))
for key, x, y, z in (("FL", 58, -124, 170), ("FR", -58, -124, 170), ("BL", 58, 138, 180), ("BR", -58, 138, 180)):
    mk.group(f"Leg{key}_Grp", (x, y, z))
mk.group("Tail0_Grp", (0, 170, 216))
mk.group("Tail1_Grp", (0, 282, 168), "Tail0_Grp")


def fur(x, y, z, n):
    """Pelage gris-blanc : pixels bleutés en plaques, pattes et dessous bleu glace."""
    r, q = cell(C, x, y, z), cell(30, x, y, z, 3)
    if z < 90:
        t = z / 90 + (r - 0.5) * 0.7
        return "b_dk" if t < 0.18 else "b" if t < 0.62 else "b_lt" if t < 1 else "fur"
    if n[2] < -0.5:
        return "b"
    if q > 0.8 and r > 0.3 or r > 0.97:
        return "b_lt" if r > 0.6 else "b"
    return "fur_lt" if n[2] > 0.5 or r > 0.82 else "fur_dk" if r < 0.12 else "fur"


G = "Torso_Grp"
dk.vox("Trunk", G, C, (-100, -190, 110), (100, 190, 290), dk.union(dk.box(-80, 80, -160, -40, 130, 270), dk.box(-68, 68, -60, 110, 146, 262), dk.box(-74, 74, 80, 176, 140, 256), dk.box(-60, 60, -110, -30, 260, 290)), fur)
for sx in (1, -1):  # plaques d'épaule et de cuisse, comme taillées
    mk.cbox(f"Should{sx}", (76 * sx, -112, 212), (30, 104, 120), "fur", G, ch=8, col_top="fur_lt")
    mk.cbox(f"Haunch{sx}", (72 * sx, 132, 196), (34, 96, 132), "fur", G, ch=8, col_top="fur_lt")


def tuft(name, grp, p, w, d, h, col, tip, rot=(0, 0, 0), sym=False):
    """Mèche taillée : bloc qui finit en pointe vers le bas."""
    mk.hull(name, [(x * w / 2, y * d / 2, 0) for x in (-1, 1) for y in (-1, 1)] + [(x * w / 2, y * d / 2, -h * 0.45) for x in (-1, 1) for y in (-1, 1)] + [(0, d * 0.1, -h)], tip, grp, col_top=col, at=p, rot=rot, sym=sym)


# plastron en mèches, collerette
for row, (z, y, n, w, h) in enumerate(((264, -176, 5, 40, 74), (222, -186, 4, 42, 78), (178, -180, 3, 42, 82), (142, -168, 2, 40, 62))):
    for i in range(n):
        u = i - (n - 1) / 2
        tuft(f"Bib{row}{i}", G, (u * w * 0.95, y + abs(u) * 9, z), w * 1.05, 34, h, "fur_lt" if (i + row) % 2 else "fur", "fur_dk", rot=(-10, 0, 12 * u))
for sx in (1, -1):
    for i, (y, z, h) in enumerate(((-150, 270, 92), (-112, 278, 98), (-74, 274, 84))):
        tuft(f"Ruff{sx}{i}", G, (88 * sx, y, z), 34, 44, h, "fur_lt", "fur_dk" if i % 2 else "b_lt", rot=(0, -12 * sx, 0))
    for i, (y, w, h) in enumerate(((-30, 46, 44), (20, 50, 36), (70, 46, 46))):
        tuft(f"BellyT{sx}{i}", G, (58 * sx, y, 154), 26, w, h, "fur", "b_lt")


def gem(name, grp, p, d, r, L, glow=True):
    """Cristal bleu clair, arête lumineuse à l'intérieur."""
    dk.crystal(name, p, d, r, L, grp, col="cry_dk" if noise(*p) > 0.6 else "cry", col_top="cry_lt")
    if glow:
        dk.crystal(name + "G", tuple(a - b * r * 0.3 for a, b in zip(p, (0, 1, 0))), d, r * 0.72, L * 0.9, grp, glow="ice")


for i, (x, y, z, d, r, L) in enumerate(((0, 10, 262, (0, 0.05, 1), 24, 98), (30, -26, 262, (0.35, -0.1, 1), 19, 66), (-30, -22, 262, (-0.35, 0, 1), 19, 70), (4, 62, 256, (0, 0.3, 1), 20, 66), (-26, 48, 256, (-0.45, 0.2, 1), 15, 48),
                                        (28, 44, 256, (0.45, 0.2, 1), 15, 50), (0, 104, 250, (0, 0.5, 1), 15, 44), (0, -44, 268, (0, -0.2, 1), 18, 56))):
    gem(f"Back{i}", G, (x, y, z), d, r, L, i < 5)
for sx in (1, -1):
    for i, (y, z, r, L) in enumerate(((-86, 246, 20, 50), (-128, 262, 17, 42), (-26, 240, 15, 36))):
        gem(f"Sh{sx}{i}", G, (80 * sx, y, z - 14), (0.7 * sx, 0, 0.75), r, L, False)

# ---------------- PATTES ----------------
for key, sx in (("L", 1), ("R", -1)):
    cx = 60 * sx
    f = dk.union(dk.box(cx - 35, cx + 35, -158, -84, 18, 190), dk.box(cx - 38, cx + 38, -174, -82, 0, 32))
    dk.vox(f"FLeg{key}", f"LegF{key}_Grp", C, (cx - 50, -190, 0), (cx + 50, -70, 190), f, fur)
    f = dk.union(dk.prof([(0, 100, 170), (60, 108, 176), (92, 112, 188), (130, 96, 186), (190, 92, 178)], [(0, 32), (90, 33), (190, 38)], cx), dk.box(cx - 36, cx + 36, 86, 172, 0, 32))
    dk.vox(f"BLeg{key}", f"LegB{key}_Grp", C, (cx - 50, 70, 0), (cx + 50, 200, 200), f, fur)
    for bk, y in (("F", -176), ("B", 84)):
        for i in range(2):
            mk.cbox(f"Slit{bk}{key}{i}", (cx + (i - 0.5) * 26, y - 1, 13), (5, 8, 20), "shade", f"Leg{bk}{key}_Grp", ch=0)

# ---------------- TÊTE ----------------
G = "Head_Grp"
skull = dk.union(dk.box(-94, 94, -224, -84, 276, 384), dk.box(-80, 80, -214, -84, 256, 398), dk.box(-104, 104, -186, -110, 284, 350))


def face(x, y, z, n):
    if n[1] < -0.5 and abs(x) < 24 and z > 340 and cell(C, x, z) > 0.4:
        return "b_lt"
    return "fur_lt" if cell(C, x, y, z) > 0.6 or n[2] > 0.5 else "b_lt" if cell(C, x, y, z) < 0.05 else "fur"


dk.vox("Skull", G, C, (-120, -240, 246), (120, -70, 410), skull, face)
mk.hull("Muzzle", [(x * sx, y, z) for sx in (1, -1) for x, y, z in ((48, -216, 254), (48, -216, 306), (34, -282, 258), (32, -282, 292), (24, -216, 330), (22, -274, 304))], "fur", G, col_top="fur_lt")
mk.cbox("Nose", (0, -284, 292), (40, 18, 22), "blk", G, ch=3)
mk.cbox("NoseS", (0, -285, 268), (7, 8, 28), "blk", G, ch=0)
mk.cbox("Mouth", (0, -283, 257), (46, 8, 6), "shade", G, ch=0)
for sx in (1, -1):
    mk.cbox(f"EyeF{sx}", (54 * sx, -225, 312), (52, 8, 42), "ear_dk", G, ch=0)
    mk.cbox(f"Eye{sx}", (54 * sx, -230, 310), (38, 6, 32), "eye", G, ch=0, glow="eye")
    mk.cbox(f"Pup{sx}", (54 * sx, -234, 310), (16, 5, 28), "blk", G, ch=0)
    mk.cbox(f"Glint{sx}", (54 * sx - 11, -235, 319), (9, 5, 9), "cry_lt", G, ch=0)
    mk.cbox(f"Lid{sx}", (56 * sx, -228, 335), (62, 16, 12), "fur_lt", G, ch=0, rot=(0, -7 * sx, 0))
    for i, (z, y, L) in enumerate(((332, -174, 44), (304, -180, 58), (278, -172, 44))):  # joues en mèches
        mk.hull(f"Cheek{sx}{i}", [(92 * sx, y - 22, z + 20), (92 * sx, y + 40, z + 20), (92 * sx, y - 22, z - 18), (92 * sx, y + 40, z - 18), ((98 + L) * sx, y + 16, z - 22), ((96 + L * 0.5) * sx, y - 14, z - 4)], "fur_dk", G, col_top="fur_lt")
    # oreilles hautes, creux bleu
    o = [(108, 374), (112, 420), (94, 494), (74, 494), (36, 398)]
    mk.hull(f"Ear{sx}", [(x * sx, y, z) for x, z in o for y in ((-150, -112) if z < 480 else (-140, -122))], "b", G, col_top="fur_lt")
    mk.hull(f"EarI{sx}", [(x * sx, y, z) for x, z in ((98, 380), (100, 420), (84, 470), (54, 402)) for y in (-154, -144)], "ear_dk", G, col_top="ear")
    tuft(f"EarT{sx}", G, (66 * sx, -156, 428), 24, 12, -10, "fur_lt", "fur_lt")
    for i in range(2):
        mk.spike(f"EarF{sx}{i}", ((56 + i * 20) * sx, -156, 384), (0.1 * sx, -0.1, 1), 48 - i * 8, 24, "fur", "fur_lt", G)
for i, (x, y, z, d, r, L) in enumerate(((0, -170, 390, (0, -0.1, 1), 27, 108), (28, -180, 384, (0.35, -0.15, 1), 17, 60), (-28, -180, 384, (-0.35, -0.15, 1), 17, 60), (0, -212, 380, (0, -0.3, 1), 18, 52), (0, -150, 392, (0, 0.2, 1), 19, 70))):
    gem(f"Crest{i}", G, (x, y, z), d, r, L, i in (0, 4))

# ---------------- QUEUE ----------------
def tail(x, y, z, n):
    r = cell(C, x, y, z)
    t = (y - 170) / 150 + (r - 0.5) * 0.5
    return "fur_lt" if t < 0.35 and r > 0.4 else "fur" if t < 0.6 else "b_lt" if t < 0.95 else "b"


wk.Path([(0, 164, 222), (0, 216, 208), (0, 288, 172)], [30, 42, 54], e=3.4).vox("TailA", "Tail0_Grp", C, tail)
for i in range(6):
    a = i / 6 * math.tau + 0.5
    c, s = math.cos(a), math.sin(a)
    mk.hull(f"TailT{i}", [(c * 40 + dx * 22 * -s, 236 + dy, 200 + s * 40 + dx * 22 * c) for dx in (-1, 1) for dy in (0, 50)] + [(c * 54, 246, 196 + s * 52), (c * 62, 346, 150 + s * 56)], "fur", "Tail0_Grp", col_top="fur_lt")
T = "Tail1_Grp"
A, B, M = (0, 276, 178), (0, 452, 124), (0, 372, 146)  # grand éclat : base, pointe, ventre
ring = [(76 * math.cos(i / 8 * math.tau), 66 * math.sin(i / 8 * math.tau)) for i in range(8)]
big = [(x * 0.72, 290 + z * 0.1, 172 + z * 0.8) for x, z in ring] + [(x, 366 + z * 0.25, 148 + z) for x, z in ring] + [B]
mk.hull("Shard", big, "cry", T, col_top="cry_lt")
for i in range(8):  # facettes lumineuses et arêtes blanches
    x, z = ring[i]
    p0, p1 = (x * 1.0, 366 + z * 0.25, 148 + z), B
    mk.tube(f"Edge{i}", [p0, tuple(a + (b - a) * 0.96 for a, b in zip(p0, p1))], [4.5, 3], "cry_lt", T, sides=4, sub=1, smooth=False)
    mk.tube(f"EdgeB{i}", [(x * 0.73, 292 + z * 0.1, 172 + z * 0.81), p0], [3.5, 4.5], "cry_lt", T, sides=4, sub=1, smooth=False)
rnd = random.Random(4)
for i in range(16):
    a, t = rnd.uniform(0, math.tau), rnd.uniform(0.0, 0.7)
    q = tuple(p + (b - p) * t for p, b in zip((74 * math.cos(a), 366 + 16 * math.sin(a), 148 + 64 * math.sin(a)), B))
    mk.cbox(f"Spk{i}", q, (11, 11, 11), "ice", T, ch=0, glow="ice", rot=(30, 40, 20))
for i, (x, z, d, L) in enumerate(((44, 196, (0.5, 1, 0.3), 90), (-44, 196, (-0.5, 1, 0.3), 90), (0, 214, (0, 1, 0.35), 96), (0, 120, (0, 1, -0.5), 80))):
    dk.crystal(f"TailC{i}", (x, 270, z - 10), d, 24, L, T, col="cry_dk", col_top="cry_lt")
wk.run(OUT, "frost_fox.blend", RENDER, ANIM, "Head_Grp", {"LegFL_Grp": 0, "LegBR_Grp": 0.05, "LegFR_Grp": 0.5, "LegBL_Grp": 0.55}, ("Tail0_Grp", "Tail1_Grp"), glow="eye", fx="ice")
