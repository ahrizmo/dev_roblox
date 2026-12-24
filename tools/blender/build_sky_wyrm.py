"""Sky-Wyrm (Rare, Îles célestes) : dragon-serpent turquoise à motifs dorés, ses pattes marchent sur des nuages.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_sky_wyrm.py -- --out assets\\monsters\\sky_wyrm [--norender] [--noanim]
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

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/sky_wyrm")
HEX = {"w": "f5f3f8", "w_lt": "fcfbff", "w_dk": "dcdae6", "w_dd": "c4c3d3", "b": "cbe4f0", "b_lt": "dceef6", "b_dk": "a9d2e2", "teal": "93c8d2", "ice": "bfe3f2", "ice_lt": "dff4fb", "ice_dk": "95cbe3", "blk": "1b1c2e", "navy": "343863", "nose": "20202c", "brow": "b3adc4",
       "cheek": "8f8ba6", "pink": "f0dbe4", "claw": "9f9cb2", "dot": "8c889c", "whisk": "cfe6f2"}
GLOW = {"glint": ("ffffff", 0.9), "snow": ("dff4ff", 1.0)}
HEX = {"t": "5fcbd0", "t_lt": "8adfe0", "t_dk": "48b2be", "t_dd": "2a7f92", "cr": "f1e6d4", "cr_dk": "d6c4a8", "line": "bfa680", "gold": "e2b04c", "gold_lt": "f6d07c", "gold_dk": "b98430", "mane": "a9dfe8", "mane_lt": "d8f3f6", "mane_dk": "78c0d2", "w": "f4f8fb", "w_dk": "cadcea", "cl_dk": "a4bdd4", "blk": "1c2f3e", "pink": "e89a98", "mouth": "a8384a"}
GLOW = {"eye": ("2ff0ff", 1.6), "spark": ("f4feff", 1.0)}
mk.setup("SkyWyrm", HEX, GLOW, px_height=322, height=4.0, texel=0.045, seed=74, grain=0.12)
C = 7
mk.group("Torso_Grp", (0, -40, 90))
mk.group("Head_Grp", (0, -98, 108))
FEET = (("FL", 40, -86), ("FR", -40, -86), ("BL", 18, 92), ("BR", -62, 92))
for key, x, y in FEET:
    mk.group(f"Leg{key}_Grp", (x, y, 84))
mk.group("Tail0_Grp", (16, 138, 68))
mk.group("Tail1_Grp", (62, 194, 100), "Tail0_Grp")
mk.group("Motes_Grp", (0, 60, 200))
ALL = [(0, -112, 214), (0, -106, 168), (0, -104, 122), (0, -78, 84), (-14, -28, 92), (-32, 12, 126), (-42, 48, 140), (-34, 84, 116), (-6, 116, 76), (30, 156, 62), (62, 190, 84), (72, 196, 128), (76, 190, 166)]
RAD = [25, 26, 29, 30, 30, 30, 30, 30, 28, 24, 20, 16, 12]
WHOLE = wk.Path(ALL, RAD, sub=5)


def scales(x, y, z, n):
    f, off = WHOLE.at(x, y, z)
    i = min(len(WHOLE.P) - 1, max(0, round(f * (len(WHOLE.P) - 1))))
    up, t = fk.dorsal(WHOLE, i)
    r = WHOLE.R[i]
    o = Vector(off)
    h, s = o.dot(up) / r, o.dot(up.cross(t)) / r
    arc = f * 480
    if h < -0.52:
        return "line" if arc % 21 < 5 else "cr" if h < -0.7 else "cr_dk"
    k = arc % 58 - 29  # losanges d'or sur les flancs
    if abs(s) > 0.4 and f < 0.9:
        a, b = abs(k), abs(h * r - 3)
        if 7 < a + b < 15 and not (a > 4 and b > 4 and cell(C, x, y, z) > 0.75):
            return "gold"
    if h > 0.62:
        return "t_dk" if cell(C, x, y, z) > 0.75 else "t"
    c = cell(C, x, y, z, 2)
    return "t_lt" if c > 0.92 else "t_dk" if c < 0.06 else "t"


def seg(name, grp, a, b):
    """Tronçon du corps entre deux points de la courbe d'ensemble."""
    p = wk.Path(ALL[a : b + 1], RAD[a : b + 1], sub=1)
    i0, i1 = a * 5, b * 5
    p.P, p.R = WHOLE.P[i0 : i1 + 1], WHOLE.R[i0 : i1 + 1]
    p.vox(name, grp, C, scales, jitter=0.02)


seg("Neck", "Head_Grp", 0, 3)
seg("Body", "Torso_Grp", 3, 8)
seg("TailA", "Tail0_Grp", 8, 10)
seg("TailB", "Tail1_Grp", 10, 12)
for j in range(4, len(WHOLE.P) - 3, 3):  # crête dorée
    up, t = fk.dorsal(WHOLE, j)
    g = "Head_Grp" if j < 15 else "Torso_Grp" if j < 40 else "Tail0_Grp" if j < 50 else "Tail1_Grp"
    p = Vector(WHOLE.P[j]) + up * WHOLE.R[j] * 0.85
    s = 0.6 + 0.4 * WHOLE.R[j] / 30
    mk.hull(f"Crest{j}", [tuple(p + t * a * s + up * b * s + Vector((c, 0, 0))) for a, b, c in ((-12, 0, -4), (-12, 0, 4), (10, 0, -4), (10, 0, 4), (2, 14, -3), (2, 14, 3), (12, 26, 0), (14, 14, 0))], "gold_dk", g, col_top="gold_lt")

# ---------------- TÊTE ----------------
G = "Head_Grp"


def skull(x, y, z, n):
    if z < 212 and y < -120:
        return "cr" if cell(C, x, y, z) > 0.2 else "cr_dk"
    c = cell(C, x, y, z)
    return "t_lt" if n[2] > 0.5 or c > 0.92 else "t_dk" if c < 0.06 else "t"


dk.vox("Skull", G, C, (-49, -224, 189), (49, -70, 266), dk.union(dk.box(-35, 35, -150, -80, 196, 256), dk.box(-28, 28, -160, -84, 200, 263), dk.box(-24, 24, -212, -140, 207, 233), dk.box(-29, 29, -218, -196, 206, 236), dk.box(-20, 20, -196, -150, 224, 243), dk.box(-42, 42, -140, -100, 200, 226)), skull, jitter=0.03)
mk.cbox("Jaw", (0, -172, 190), (40, 62, 12), "cr_dk", G, ch=2, col_top="cr")
mk.cbox("Mouth", (0, -176, 201), (42, 66, 11), "mouth", G, ch=0)
for sx in (1, -1):
    mk.cbox(f"Nos{sx}", (13 * sx, -219, 226), (9, 5, 7), "blk", G, ch=0)
    mk.cbox(f"Fang{sx}", (20 * sx, -204, 199), (6, 6, 12), "w", G, ch=0)
    mk.cbox(f"Sock{sx}", (30 * sx, -152, 232), (24, 22, 20), "blk", G, ch=0)
    mk.cbox(f"Eye{sx}", (32 * sx, -155, 231), (22, 20, 14), "eye", G, ch=0, glow="eye")
    mk.cbox(f"Pup{sx}", (30 * sx, -164, 231), (7, 5, 13), "blk", G, ch=0)
    mk.cbox(f"Brow{sx}", (30 * sx, -150, 249), (32, 34, 12), "cr", G, ch=2, col_top="w", rot=(8, -20 * sx, 0))
    mk.cbox(f"Chk{sx}", (40 * sx, -118, 214), (12, 36, 26), "cr", G, ch=2, col_top="w")
    fk.plate(f"Ear{sx}", G, (36 * sx, -104, 238), (0.72 * sx, 0.7, 0.5), (0.4 * sx, -0.8, 0.4), 46, 28, "t", "t_lt", th=8)
    fk.plate(f"EarI{sx}", G, (40 * sx, -104, 240), (0.72 * sx, 0.7, 0.5), (0.4 * sx, -0.8, 0.4), 32, 15, "pink", "pink", th=10)
    # bois dorés
    mk.tube(f"AntA{sx}", [(22 * sx, -122, 256), (34 * sx, -106, 276), (44 * sx, -92, 296), (40 * sx, -84, 322)], [7, 6.4, 5.6, 4], "gold", G, sides=4, sub=2, col2="gold_lt", smooth=False)
    mk.tube(f"AntB{sx}", [(33 * sx, -108, 274), (24 * sx, -118, 290), (24 * sx, -120, 306)], [5, 4.6, 3.4], "gold", G, sides=4, sub=1, col2="gold_lt", smooth=False)
    mk.tube(f"AntC{sx}", [(43 * sx, -92, 296), (54 * sx, -86, 306), (56 * sx, -84, 320)], [4.6, 4, 3], "gold", G, sides=4, sub=1, col2="gold_lt", smooth=False)
    # longues moustaches
    mk.tube(f"Whk{sx}", [(26 * sx, -206, 214), (50 * sx, -190, 206), (70 * sx, -160, 188), (88 * sx, -136, 186), (98 * sx, -120, 206), (84 * sx, -112, 214)], [4.4, 4.2, 3.8, 3.4, 3, 2], "gold", G, sides=4, sub=3, smooth=False)
    # crinière qui flotte vers l'arrière
    for i, (y, z, a, b, L) in enumerate(((-98, 250, 0.35, 0.55, 92), (-92, 232, 0.55, 0.3, 84), (-92, 212, 0.6, 0.05, 78), (-90, 194, 0.5, -0.2, 64), (-104, 204, 0.95, -0.15, 50), (-100, 226, 1.0, 0.1, 54))):
        p = Vector((30 * sx, y, z))
        d = Vector((a * sx, 1, b)).normalized()
        q = Vector((0, 0, 10 if i % 2 else -10))
        mk.tube(f"Mane{sx}{i}", [tuple(p), tuple(p + d * L * 0.35 + q * 0.6), tuple(p + d * L * 0.7 - q * 0.5), tuple(p + d * L + q)], [9, 10.5, 7.5, 1.5], "mane_dk" if i % 3 == 0 else "mane", G, sides=4, sub=2, col2="mane_lt", smooth=False, flat=0.6)
for i, (y, z, b, L) in enumerate(((-128, 262, 0.95, 44), (-112, 264, 0.6, 72), (-96, 256, 0.35, 96), (-86, 236, 0.1, 92), (-82, 212, -0.15, 78), (-82, 186, -0.4, 60))):
    p, d = Vector((0, y, z)), Vector((0, 1, b)).normalized()
    q = Vector((8 if i % 2 else -8, 0, 7))
    mk.tube(f"ManeC{i}", [tuple(p), tuple(p + d * L * 0.35 + q * 0.5), tuple(p + d * L * 0.7 - q * 0.5), tuple(p + d * L + q)], [11, 13, 9, 1.5], "mane", G, sides=4, sub=2, col2="mane_lt", smooth=False, flat=0.8)
for i, x in enumerate((-10, 0, 10)):  # barbiche
    mk.hull(f"Beard{i}", [(x + a * 5, -188 + b * 5, 186) for a in (-1, 1) for b in (-1, 1)] + [(x, -184, 166 - 8 * (i == 1))], "mane", G, col_top="mane_lt")

# ---------------- PATTES SUR LEUR NUAGE ----------------
for key, x, y in FEET:
    G = f"Leg{key}_Grp"
    s = 1 if key[1] == "L" else -1
    leg = wk.Path([(x - 18 * s, y + 12, 86), (x + 2 * s, y + 6, 68), (x + 4 * s, y + 10, 50), (x + 4 * s, y - 4, 38)], [19, 17, 11, 10], sub=3)
    leg.vox(f"Leg{key}", G, C, lambda a, b, z, n: "t_lt" if n[2] > 0.5 or cell(C, a, b, z) > 0.8 else "t_dk" if z < 52 else "t")
    cx = x + 4 * s
    for i in range(3):
        mk.cbox(f"Toe{key}{i}", (cx + (i - 1) * 11, y - 20, 36), (9, 24, 10), "t_lt", G, ch=1)
        mk.cbox(f"Cl{key}{i}", (cx + (i - 1) * 11, y - 34, 34), (7, 10, 8), "gold", G, ch=1, col_top="gold_lt")
    PF = ((0, -6, 18, 36), (-20, 0, 14, 28), (20, 0, 14, 28), (0, 24, 15, 32), (-12, -22, 13, 25), (13, -22, 13, 25), (4, 44, 13, 22))
    dk.vox(f"Cloud{key}", G, C, (cx - 49, y - 49, 0), (cx + 49, y + 70, 35), dk.union(*[dk.ell(cx + a, y + b, c, r * 0.72, r * 0.72, r * 0.52, 2.6) for a, b, c, r in PF]), lambda a, b, z, n: "w" if n[2] > 0.5 else "cl_dk" if z < 7 else "w_dk" if cell(C, a, b, z) > 0.45 else "w")
    for q in (1, -1):
        fk.swirl(f"Vol{key}{q}", G, (cx + 34 * q, y - 2, 16), 11, "cl_dk", turns=1.3, w=4.5, U=(0, 1, 0), V=(0, 0, 1))
    mk.tube(f"Wisp{key}", [(cx, y + 48, 14), (cx + 4, y + 66, 20), (cx, y + 84, 28)], [8, 6, 1], "w", G, sides=4, sub=2, col2="w_dk", smooth=False)

# ---------------- FLAMME DE LA QUEUE ----------------
G = "Tail1_Grp"
o = Vector((76, 190, 160))
for i, (a, b, c, L) in enumerate(((0.05, 1.0, 1.0, 100), (0.2, 0.55, 1.25, 86), (-0.1, 1.25, 0.6, 88), (0.4, 0.2, 1.3, 64), (0.1, 1.3, 0.25, 66), (0.5, 0.8, 0.9, 74), (-0.4, 0.8, 0.9, 74))):
    d = Vector((a, b, c)).normalized()
    q = Vector((0, -d.z, d.y)) * (7 if i % 2 else -7)
    mk.tube(f"Fl{i}", [tuple(o), tuple(o + d * L * 0.4 + q), tuple(o + d * L * 0.75 - q * 0.4), tuple(o + d * L + q)], [8, 11, 7, 1.2], "mane_lt" if i % 2 else "w", G, sides=4, sub=2, col2="w", smooth=False)
    if i < 5:
        mk.tube(f"FlG{i}", [tuple(o + d * 8 + Vector((8, 0, 0))), tuple(o + d * L * 0.36 + q * 0.8 + Vector((9, 0, 0))), tuple(o + d * L * 0.62 + Vector((7, 0, 0)))], [3, 4.4, 1], "gold", G, sides=4, sub=2, col2="gold_lt", smooth=False, sym=False)
        mk.tube(f"FlH{i}", [tuple(o + d * 8 - Vector((8, 0, 0))), tuple(o + d * L * 0.36 + q * 0.8 - Vector((9, 0, 0))), tuple(o + d * L * 0.62 - Vector((7, 0, 0)))], [3, 4.4, 1], "gold", G, sides=4, sub=2, col2="gold_lt", smooth=False)
for i, (x, y, z, s) in enumerate(((104, 230, 268, 16), (40, 270, 236, 12), (110, 150, 226, 12), (30, 150, 250, 10), (118, 250, 170, 14), (-60, 60, 220, 10))):
    fk.spark(f"Spk{i}", "Motes_Grp", (x, y, z), s, "spark")
fk.swirl("Curl", "Motes_Grp", (112, 246, 140), 15, "w", turns=1.2, w=4, U=(0, 1, 0), glow="spark")
wk.run(OUT, "sky_wyrm.blend", RENDER, ANIM, "Head_Grp", fk.LEGS, ("Tail0_Grp", "Tail1_Grp"), amp=14, spin=("Motes_Grp",), glow="eye", fx="spark")
