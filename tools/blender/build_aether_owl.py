"""Aether-Owl (Peu commun, Îles célestes) : hibou de nuit étoilé qui porte une lanterne d'éther.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_aether_owl.py -- --out assets\\monsters\\aether_owl [--norender] [--noanim]
Coordonnées en pixels de la planche agrandie 2 fois ; exporté par export_monster_mesh.py.
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import desert_kit as dk  # noqa: E402
import fauna_kit as fk  # noqa: E402
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
import world_kit as wk  # noqa: E402
from desert_kit import cell, noise  # noqa: E402
from mathutils import Vector  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/aether_owl")
HEX = {"w": "f5f3f8", "w_lt": "fcfbff", "w_dk": "dcdae6", "w_dd": "c4c3d3", "b": "cbe4f0", "b_lt": "dceef6", "b_dk": "a9d2e2", "teal": "93c8d2", "ice": "bfe3f2", "ice_lt": "dff4fb", "ice_dk": "95cbe3", "blk": "1b1c2e", "navy": "343863", "nose": "20202c", "brow": "b3adc4",
       "cheek": "8f8ba6", "pink": "f0dbe4", "claw": "9f9cb2", "dot": "8c889c", "whisk": "cfe6f2"}
GLOW = {"glint": ("ffffff", 0.9), "snow": ("dff4ff", 1.0)}
HEX = {"n": "3a4394", "n_lt": "4c57ae", "n_dk": "2a3174", "n_dd": "1f2559", "l": "cfc9ea", "l_lt": "e6e2f6", "l_dk": "a9a3d6", "l_dd": "8f8fcb", "mid": "6f78c4", "blk": "14131c", "gold": "d9a245", "gold_lt": "f0c56c", "gold_dk": "a87430", "cy": "8fdbe6", "cy_lt": "c6f2f4", "cy_dk": "5fb6cc", "wh": "f3f1fa"}
GLOW = {"star": ("bdf6ff", 1.3), "iris": ("7fe4f6", 1.2), "sun": ("ffd766", 1.4), "glint": ("ffffff", 1.2), "lamp": ("ffe9a0", 1.8)}
mk.setup("AetherOwl", HEX, GLOW, px_height=445, height=3.6, texel=0.05, seed=73, grain=0.1)
C = 13
mk.group("Torso_Grp", (0, 0, 160))
mk.group("Head_Grp", (0, -6, 250))
mk.group("WingL_Grp", (116, -20, 268))
mk.group("WingR_Grp", (-116, -20, 268))
mk.group("Legs_Grp", (0, 20, 84))
mk.group("Tail_Grp", (0, 128, 128))
mk.group("Lantern_Grp", (0, -128, 222), "Torso_Grp")
mk.group("Motes_Grp", (0, -40, 480))


def dots(x, y, z, s=5):
    return cell(C, x, y, z, s) > 0.988


# ---------------- CORPS ----------------
G = "Torso_Grp"
SHAPE = [(65, -14, 84), (92, -56, 140), (130, -82, 156), (190, -100, 134), (262, -104, 100)]


def body(x, y, z, n):
    if y > 20 + (150 - z) * 0.2 or n[1] > 0.5:
        return "star" if dots(x, y, z) and n[2] < 0.5 else "n_lt" if n[2] > 0.5 else "n" if z > 130 else "n_dk"
    if z < 104 and cell(C, x, y, z) > 0.5:
        return "l_dk"
    if n[1] < -0.5 and 178 < z < 232 and abs(x) > 24 and (math.floor(abs(x) / C) * 2 + math.floor(z / C)) % 5 == 0:
        return "l_dd"
    return "l_lt" if z > 176 else "l"


dk.vox("Body", G, C, (-117, -117, 65), (117, 169, 273), dk.union(dk.prof(SHAPE, [(65, 62), (92, 92), (130, 106), (262, 108)])), body, jitter=0.02)
for r, (y, z, w, h) in enumerate(((112, 236, 120, 62), (134, 196, 104, 60), (150, 160, 78, 56))):  # chevrons du dos
    m = 5 - r
    for i in range(m):
        u = i - (m - 1) / 2
        fk.plate(f"Bk{r}{i}", G, (u * 38, y - abs(u) * 5, z + abs(u) * 12), (0, 0.42, -1), (u * 0.12, 1, 0.42), h, 46, "n_lt" if (i + r) % 2 else "n", "mid" if r < 2 else "l_dk", th=11, wide=0.66)

# ---------------- TÊTE ----------------
G = "Head_Grp"


def head(x, y, z, n):
    if n[1] < -0.5 and y < -90:
        ax = abs(x)
        if z < 398 and (ax - 58) ** 2 / 74**2 + (z - 316) ** 2 / 80**2 < 1 and z < 368 + ax * 0.32:
            return "l_lt" if z > 280 else "l"
        if z > 368 + ax * 0.2 and z < 384 + ax * 0.42 and ax > 14:
            return "l_lt"  # sourcils clairs en V
        return "n_lt" if ax < 40 and z > 370 else "n"
    if dots(x, y, z):
        return "star"
    return "n_lt" if n[2] > 0.5 else "n" if z > 300 else "n_dk"


dk.vox("Skull", G, C, (-130, -130, 234), (130, 104, 429), dk.union(dk.box(-122, 122, -104, 88, 260, 382), dk.box(-110, 110, -112, 96, 247, 396), dk.box(-96, 96, -112, 74, 390, 410), dk.box(-72, 72, -98, 56, 400, 429), dk.box(-84, 84, -112, 60, 234, 262)), head, jitter=0.02)
EYE = ["..####..", ".#iiii#.", "#iigiii#", "#iyyyii#", "#iyyyii#", "#iiyiii#", ".#iiii#.", "..####.."]
KEY = {"#": ("blk", 16), "i": ("iris", 12), "y": ("sun", 14), "g": ("glint", 17)}
for sx in (1, -1):
    dk.slab(f"Eye{sx}", G, EYE, KEY, ((60 * sx, -118, 320), (1, 0, 0), (0, 0, 1), (0, -1, 0)), 11.5, 12, back="blk")
    dk.vox(f"Ear{sx}", G, C, (-130 if sx < 0 else 78, -65, 390), (-78 if sx < 0 else 130, 13, 455), dk.union(dk.box(*sorted((92 * sx, 122 * sx)), -52, 4, 390, 446), dk.box(*sorted((78 * sx, 110 * sx)), -52, 4, 390, 420)), lambda x, y, z, n: "n_lt" if n[2] > 0.5 else "n_dk" if cell(C, x, y, z) > 0.6 else "n")
mk.cbox("BeakT", (0, -124, 304), (34, 26, 30), "gold", G, ch=3, col_top="gold_lt")
mk.hull("Beak", [(x * w, y, z) for x in (-1, 1) for w, y, z in ((15, -118, 312), (15, -148, 306), (13, -152, 284), (6, -146, 262), (10, -118, 272))], "blk", G, col_top="n_dd")

# ---------------- AILES ----------------
for key, sx in (("L", 1), ("R", -1)):
    G = f"Wing{key}_Grp"
    fk.soft(f"Sh{key}", G, (116 * sx, 14, 216), (40, 130, 130), "n_dk", "n_lt", e=5, sides=12, rows=6)
    N = Vector((sx, 0.12, 0.16))
    for r, (y0, z0, m, L, w, c, e) in enumerate(((84, 150, 6, 128, 40, "n_dk", "mid"), (52, 186, 6, 108, 42, "n", "l_dk"), (12, 214, 5, 92, 42, "n_lt", "mid"), (-22, 236, 4, 78, 44, "l_dk", "l_lt"))):
        for i in range(m):
            u = i - (m - 1) / 2  # du bas vers le haut
            p = Vector(((130 + r * 7 - abs(u) * 3) * sx, y0 + u * 16, z0 + u * 24))
            fk.plate(f"Fe{key}{r}{i}", G, p, (0.08 * sx, 0.92, -0.78 + u * 0.05), N, L, w, c, e, th=9, wide=0.7)
            if r < 3 and (i + r) % 2:
                q = p + Vector((0.08 * sx, 0.92, -0.78)).normalized() * L * 0.66 + Vector((8 * sx, 0, 1))
                mk.cbox(f"Dot{key}{r}{i}", tuple(q), (5, 8, 8), "star", G, ch=0, glow="star", rot=(-40, 0, 0))
    G = "Legs_Grp"
    mk.cbox(f"Shin{key}", (62 * sx, 26, 72), (30, 34, 34), "gold_dk", G, ch=2)
    for i in range(3):
        mk.cbox(f"Toe{key}{i}", (62 * sx + (i - 1) * 21, 0 - (i == 1) * 6, 62), (18, 60, 22), "gold", G, ch=2, col_top="gold_lt")
        mk.cbox(f"Cl{key}{i}", (62 * sx + (i - 1) * 21, -34 - (i == 1) * 6, 57), (12, 12, 14), "blk", G, ch=1)

G = "Tail_Grp"
for i, (x, L, c) in enumerate(((0, 178, "n"), (32, 160, "n_dk"), (-32, 160, "n_dk"), (56, 138, "n"), (-56, 138, "n"))):
    fk.plate(f"Tl{i}", G, (x, 112, 130 - abs(x) * 0.12 - (i % 2)), (x / 260, 0.86, -0.56), (0, 0.55, 0.9), L, 46, c, "l_dk", th=12, wide=0.75)

# ---------------- LANTERNE ----------------
G = "Lantern_Grp"
Y = -146
mk.cbox("HookA", (0, -122, 222), (46, 44, 18), "gold_dk", G, ch=2, col_top="gold")
mk.cbox("HookB", (0, Y, 206), (16, 16, 34), "gold", G, ch=2, col_top="gold_lt")
mk.cbox("Neck", (0, Y, 182), (34, 34, 12), "gold", G, ch=2, col_top="gold_lt")
oct_ = lambda r, z: [(math.cos((j + 0.5) / 8 * math.tau) * r, Y + math.sin((j + 0.5) / 8 * math.tau) * r, z) for j in range(8)]  # noqa: E731
mk.loft("Cap", [oct_(38, 134), oct_(36, 150), oct_(26, 168), oct_(12, 180)], lambda i, j: ("cy_dk", "cy", "cy_lt", "cy_lt")[i], G, facet=0.05)
mk.loft("RingA", [oct_(50, 122), oct_(50, 134)], "wh", G)
mk.loft("Glass", [oct_(34, 56), oct_(36, 122)], "cy_lt", G)
mk.hull("Flame", [(x * w, Y + y * w, z) for x in (-1, 1) for y in (-1, 1) for w, z in ((30, 72), (30, 106))], "lamp", G, glow="lamp")
for j in range(4):
    a = (j + 0.5) / 4 * math.tau
    mk.cbox(f"Bar{j}", (math.cos(a) * 45, Y + math.sin(a) * 45, 90), (8, 8, 66), "gold", G, ch=0, col_top="gold_lt")
    mk.hull(f"Win{j}", [(math.sin(j * math.pi / 2) * 37 + math.cos(j * math.pi / 2) * u * w, Y - math.cos(j * math.pi / 2) * 37 + math.sin(j * math.pi / 2) * u * w, z) for u in (-1, 1) for w, z in ((5, 66), (15, 90), (5, 114))] + [(0, Y, 90)], "lamp", G, glow="lamp")
mk.loft("RingB", [oct_(47, 46), oct_(47, 57)], "wh", G)
mk.loft("Foot", [oct_(10, 14), oct_(24, 26), oct_(34, 46)], lambda i, j: ("cy_dk", "cy", "cy_lt")[i], G)
mk.hull("Tip", [(x * 9, Y + y * 9, 16) for x in (-1, 1) for y in (-1, 1)] + [(0, Y, -2)], "gold", G)

for i, (x, y, z, s, c) in enumerate(((0, -60, 474, 52, "lamp"), (58, -40, 462, 28, "glint"), (-62, -30, 470, 18, "lamp"), (-44, 20, 486, 14, "star"), (40, 30, 492, 18, "star"))):
    w = s * 0.34
    mk.cbox(f"StA{i}", (x, y, z), (s, w, w), c, "Motes_Grp", ch=0, glow=c)
    mk.cbox(f"StB{i}", (x, y, z), (w, w * 0.96, s), c, "Motes_Grp", ch=0, glow=c)
vk.S["float"] = True
wk.run(OUT, "aether_owl.blend", RENDER, ANIM, "Head_Grp", None, ("Tail_Grp",), wings=(("WingL_Grp", -14), ("WingR_Grp", 14)), sway=(("Lantern_Grp", 8, 0, 2),), spin=("Motes_Grp",), glow="lamp", fx="star")
