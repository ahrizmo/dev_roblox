"""Frost-Yeti (Rare, Montagnes glacées) : yéti à la fourrure en couches, cornes et poings de glace.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_frost_yeti.py -- --out assets\\monsters\\frost_yeti [--norender] [--noanim]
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

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/frost_yeti")
HEX = {"w": "f5f3f8", "w_lt": "fcfbff", "w_dk": "dcdae6", "w_dd": "c4c3d3", "b": "cbe4f0", "b_lt": "dceef6", "b_dk": "a9d2e2", "teal": "93c8d2", "ice": "bfe3f2", "ice_lt": "dff4fb", "ice_dk": "95cbe3", "blk": "1b1c2e", "navy": "343863", "nose": "20202c", "brow": "b3adc4",
       "cheek": "8f8ba6", "pink": "f0dbe4", "claw": "9f9cb2", "dot": "8c889c", "whisk": "cfe6f2"}
GLOW = {"glint": ("ffffff", 0.9), "snow": ("dff4ff", 1.0)}
HEX = {"w": "eceaf2", "w_lt": "fbfafd", "w_mid": "cfcedd", "w_dk": "c3c2d3", "w_dd": "aeb3c4", "b": "cfe8f0", "b_dk": "a9d3e2", "skin": "5f93c4", "skin_dk": "4576a8", "skin_lt": "7dadd6", "blk": "1a2138", "nose": "3d4a7c", "iris_dk": "0c6e64", "fang": "fffdf4", "pink": "e79fb8", "blush": "8d92c8",
       "ice": "8ad6de", "ice_lt": "c4f0f2", "ice_dk": "5cb2c4", "horn": "7fb4dc", "horn_lt": "c2e2f4", "horn_dk": "5a8cc0", "toe": "5277b4", "toe_lt": "86a8d8"}
GLOW = {"eye": ("2fd6b4", 1.3), "glint": ("ffffff", 1.0), "spark": ("f4feff", 1.0)}
mk.setup("FrostYeti", HEX, GLOW, px_height=528, height=4.2, texel=0.05, seed=64, grain=0.12)
mk.group("Torso_Grp", (0, 10, 130))
mk.group("Head_Grp", (0, 0, 262), "Torso_Grp")
for key, sx in (("L", 1), ("R", -1)):
    mk.group(f"Arm{key}_Grp", (128 * sx, 6, 300), "Torso_Grp")
    mk.group(f"Leg{key}_Grp", (76 * sx, 4, 120))
mk.group("Tail_Grp", (0, 130, 150), "Torso_Grp")
mk.group("Motes_Grp", (0, 0, 230))


def coat(name, grp, c, rx, ry, rows, skip=None, seed=0):
    """Fourrure en couches : rows = (hauteur, facteur de rayon, mèches, largeur, longueur, écart, teinte)."""
    for r, (z, f, m, w, h, tilt, hue) in enumerate(rows):
        for i in range(m):
            a = (i + (r % 2) * 0.5) / m * math.tau
            if skip and skip(math.atan2(math.sin(a), math.cos(a)), z):
                continue
            x, y = c[0] + math.sin(a) * rx * f, c[1] - math.cos(a) * ry * f
            top = {"w": "w_lt", "b": "b", "d": "w"}[hue]
            tip = {"w": "w_mid", "b": "b_dk", "d": "w_dd"}[hue]
            fk.tuft(f"{name}{r}_{i}", grp, (x, y, z + 8 * noise(i, r, seed)), w, h * (0.92 + 0.2 * noise(i, r, seed, 2)), math.degrees(math.atan2(math.sin(a) * ry, math.cos(a) * rx)), top, tip, d=30, tilt=tilt, point=0.08)


# ---------------- CORPS ----------------
G = "Torso_Grp"
mk.loft("Belly", [[(math.cos(j / 14 * math.tau) * rx, 6 + math.sin(j / 14 * math.tau) * ry, z) for j in range(14)] for z, rx, ry in ((66, 86, 92), (100, 112, 118), (180, 122, 128), (260, 112, 118), (310, 84, 92))], "w_dd", G)
coat("Fur", G, (0, 6), 116, 122, ((142, 1.0, 15, 58, 84, -8, "d"), (188, 1.06, 15, 60, 84, -8, "d"), (234, 1.07, 15, 60, 84, -10, "d"), (278, 1.04, 14, 62, 86, -12, "w"), (318, 0.93, 12, 64, 88, -16, "b")))
for i in range(5):  # pans de fourrure sur les cuisses
    a = (i - 2) * 0.5
    for sx in (1, -1):
        fk.tuft(f"Hip{sx}{i}", G, ((76 + math.sin(a) * 52) * sx, -math.cos(a) * 62 - 8, 124), 46, 66, math.degrees(a) * sx, "w", "w_dk", d=22, tilt=-8)
        fk.tuft(f"HipB{sx}{i}", G, ((76 + math.sin(a) * 52) * sx, math.cos(a) * 72 + 10, 124), 46, 66, 180 - math.degrees(a) * sx, "w", "w_dk", d=22, tilt=-8)

# ---------------- TÊTE ----------------
G = "Head_Grp"
mk.loft("Skull", [[(math.cos(j / 14 * math.tau) * rx, -14 + math.sin(j / 14 * math.tau) * ry, z) for j in range(14)] for z, rx, ry in ((258, 96, 92), (290, 116, 116), (350, 120, 120), (410, 104, 104), (446, 64, 66), (462, 20, 24))], "w_dk", G)
# visage bleu : masque lisse
FACE = [(-88, 330), (-84, 290), (-62, 264), (62, 264), (84, 290), (88, 330), (74, 352), (0, 340), (-74, 352)]
mk.hull("Face", [(x, -112 + abs(x) * 0.1, z) for x, z in FACE] + [(x * 0.9, -142 + abs(x) * 0.26, 306 + (z - 306) * 0.88) for x, z in FACE], "skin_dk", G, col_top="skin_lt")
mk.cbox("Snout", (0, -136, 308), (44, 24, 26), "skin", G, ch=8, col_top="skin_lt")
mk.hull("Nose", [(x, y, z) for x, z in ((-16, 326), (16, 326), (-14, 316), (14, 316), (0, 306)) for y in (-153, -138)], "nose", G)
mk.tube("Mouth", [(x, -150 + abs(x) * 0.2, 287 + (abs(x) / 58) ** 2 * 9) for x in (-58, -36, -12, 12, 36, 58)], 2.6, "blk", G, sides=4, sub=2, smooth=False)
for sx in (1, -1):
    mk.cbox(f"Sock{sx}", (54 * sx, -133, 326), (50, 14, 52), "blk", G, ch=8, rot=(0, 0, 15 * sx))
    mk.cbox(f"Eye{sx}", (53 * sx, -139, 325), (38, 10, 44), "eye", G, ch=8, glow="eye", rot=(0, 0, 15 * sx))
    mk.cbox(f"Pup{sx}", (50 * sx, -144, 325), (17, 6, 28), "iris_dk", G, ch=5, rot=(0, 0, 15 * sx))
    mk.cbox(f"Gl{sx}", (58 * sx - 6, -147, 338), (12, 5, 12), "glint", G, ch=3, glow="glint")
    mk.cbox(f"Blush{sx}", (74 * sx, -128, 296), (22, 6, 14), "blush", G, ch=2, rot=(0, 0, 24 * sx))
    mk.hull(f"Fang{sx}", [(46 * sx + x, y, z) for x, y, z in ((-10, -154, 296), (10, -152, 298), (-10, -138, 296), (10, -136, 298), (0, -152, 270))], "fang", G)
    # oreille rose bordée de fourrure
    fk.plate(f"Ear{sx}", G, (122 * sx, -44, 330), (1, 0.1, 0.3), (0, -1, 0.1), 66, 60, "w", "w_lt", th=22, wide=0.35) if sx > 0 else fk.plate(f"Ear{sx}", G, (-122, -44, 330), (-1, 0.1, 0.3), (0, -1, 0.1), 66, 60, "w", "w_lt", th=22, wide=0.35)
    fk.plate(f"EarI{sx}", G, (130 * sx, -59, 330), (1 * sx, 0.1, 0.3), (0, -1, 0.1), 46, 38, "pink", "pink", th=6, wide=0.35)
    # corne : prisme de glace coudé, neige au sommet
    A = [Vector((86 * sx, -52, 372)), Vector((108 * sx, -58, 420)), Vector((106 * sx, -60, 462)), Vector((72 * sx, -64, 528))]
    R = [38, 34, 27, 3]
    rings = []
    for i, p in enumerate(A):
        d = (A[min(i + 1, 3)] - A[max(i - 1, 0)]).normalized()
        s = Vector((0, 1, 0))
        u = d.cross(s).normalized()
        rings.append([tuple(p + s * math.cos((j + 0.5) / 6 * math.tau) * R[i] + u * math.sin((j + 0.5) / 6 * math.tau) * R[i]) for j in range(6)])
    mk.loft(f"Horn{sx}", rings, lambda i, j: ("horn_dk", "horn", "horn_lt", "w_lt")[i], G, facet=0.12)
    for i, (t, w, h) in enumerate(((0.5, 34, 40), (0.7, 26, 34))):
        q = A[1].lerp(A[3], (t - 0.3) / 0.7)
        fk.tuft(f"Snow{sx}{i}", G, tuple(q + Vector((10 * sx * (1 - i * 0.6), -8, 14))), w, h, 10 * sx, "w_lt", "w", d=w * 0.9, tilt=0, point=0.2)
hole = lambda a, z: abs(a) < 0.9 and z < 440  # noqa: E731
coat("Hd", G, (0, -14), 116, 116, ((312, 1.05, 14, 62, 92, -12, "w"), (352, 1.1, 14, 62, 92, -14, "w"), (392, 1.03, 13, 62, 90, -22, "w"), (428, 0.84, 10, 62, 84, -38, "w"), (454, 0.52, 7, 60, 76, -58, "w"), (468, 0.16, 4, 56, 66, -78, "w")), skip=hole, seed=5)
for i in range(7):  # frange du front, puis longue barbe
    u = i - 3
    fk.tuft(f"Fringe{i}", G, (u * 30, -124 + abs(u) * 10, 420 - abs(u) * 5), 46, 62 - 3 * abs(u) + (6 if u == 0 else 0), u * 15, "w_lt", "w_mid", d=34, tilt=-14, roll=-u * 9)
for r, (z, m, w, h) in enumerate(((250, 7, 50, 92), (270, 8, 48, 76))):
    for i in range(m):
        u = i - (m - 1) / 2
        fk.tuft(f"Beard{r}{i}", G, (u * 28, -126 - r * 4 + abs(u) * 11, z - 12 + abs(u) * (13 if r else 9)), w, h * (1.1 - 0.06 * abs(u)), u * 17, "w_lt" if r else "w", "w_mid" if r else "w_dk", d=30, tilt=-6)

# ---------------- BRAS ET POINGS DE GLACE ----------------
for key, sx in (("L", 1), ("R", -1)):
    G = f"Arm{key}_Grp"
    mk.tube(f"Arm{key}", [(118 * sx, 4, 304), (152 * sx, -8, 236), (186 * sx, -22, 170)], [46, 48, 40], "w_dd", G, sides=8, sub=1, smooth=False)
    for r, (z, x, y, q, m, w, h, hue) in enumerate(((236, 158, -10, 46, 8, 46, 70, "d"), (280, 140, -2, 46, 8, 48, 74, "w"), (322, 122, 4, 40, 7, 48, 72, "b"))):
        for i in range(m):
            a = i / m * math.tau + r * 0.4
            fk.tuft(f"Am{key}{r}{i}", G, ((x + math.sin(a) * q) * sx, y - math.cos(a) * q, z), w, h, math.degrees(a) * sx, {"d": "w", "w": "w_lt", "b": "b"}[hue], {"d": "w_dk", "w": "w_mid", "b": "b_dk"}[hue], d=24, tilt=-10)
    mk.hull(f"Gaunt{key}", [((190 + x * w) * sx, -28 + y * d, z) for x in (-1, 1) for y in (-1, 1) for w, d, z in ((40, 42, 190), (50, 52, 172), (50, 54, 124), (44, 48, 104))], "ice_dk", G, col_top="ice_lt")
    for i in range(5):  # rebord de glace en dents
        a = (i - 2) * 0.62 + 0.3
        fk.plate(f"Cuff{key}{i}", G, ((190 + math.sin(a) * 46) * sx, -28 - math.cos(a) * 48, 196), (0, 0, -1), (math.sin(a) * sx, -math.cos(a), 0), 44, 46, "ice", "ice_lt", th=8)
    for i in range(3):
        mk.cbox(f"Fin{key}{i}", ((170 + i * 24) * sx, -58, 98), (22, 34, 34), "toe", G, ch=5, col_top="toe_lt")
        fk.icicle(f"Cl{key}{i}", G, ((171 + i * 26) * sx, -66, 92), (0.02 * sx, -0.18, -1), 52, 13, ("ice", "ice_lt", "w_lt"))
    mk.cbox(f"Thumb{key}", (142 * sx, -52, 126), (20, 34, 40), "toe", G, ch=5, col_top="toe_lt")
    fk.icicle(f"ClT{key}", G, (140 * sx, -62, 110), (0.1 * sx, -0.2, -1), 40, 11, ("ice", "ice_lt", "w_lt"))
    for i, (y, z) in enumerate(((-50, 158), (-20, 136), (-34, 116), (-4, 160))):
        mk.cbox(f"Dot{key}{i}", (241 * sx, y, z), (4, 8, 8), "w_lt", G, ch=0)
    # ---------------- PIEDS ----------------
    G = f"Leg{key}_Grp"
    mk.cbox(f"Shin{key}", (78 * sx, 8, 88), (96, 104, 84), "w_dd", G, ch=14)
    mk.hull(f"Foot{key}", [(80 * sx + x * w, y, z) for x in (-1, 1) for w, y, z in ((58, -56, 0), (58, 72, 0), (56, -52, 34), (54, 70, 44), (48, -30, 62), (46, 60, 64))], "ice_dk", G, col_top="ice_lt")
    for i in range(4):
        mk.cbox(f"Toe{key}{i}", (80 * sx + (i - 1.5) * 29, -66 + 6 * abs(i - 1.5), 20), (27, 36, 38), "toe", G, ch=6, col_top="toe_lt")

G = "Tail_Grp"
mk.tube("TailCore", [(0, 110, 150), (0, 170, 156), (0, 214, 172)], [24, 34, 14], "w_dk", G, sides=6, sub=1, smooth=False)
for r, (y, z, q, m, L) in enumerate(((150, 154, 24, 6, 52), (180, 160, 32, 7, 50), (206, 170, 24, 6, 46), (222, 176, 8, 4, 40))):
    for i in range(m):
        a = (i + r * 0.5) / m * math.tau
        d = Vector((math.sin(a) * 0.62, 0.8, math.cos(a) * 0.62))
        fk.plate(f"Tl{r}{i}", G, (math.sin(a) * q, y, z + math.cos(a) * q), d, (math.sin(a), 0.6, math.cos(a)), L, 40, "w" if r % 2 else "w_mid", "w_lt", th=14, ridge=0.6)
fk.lump("TailEnd", G, (0, 216, 174), (46, 40, 46), "w_mid", "w_lt")
for i, (x, y, z, s) in enumerate(((-236, -60, 300, 40), (232, -40, 320, 26), (214, -90, 278, 22), (-226, 40, 250, 24), (240, 60, 230, 28), (-250, -30, 190, 18))):
    fk.spark(f"Spk{i}", "Motes_Grp", (x, y, z), s, "spark")
for i in range(16):
    a = i / 16 * math.tau
    mk.cbox(f"Mote{i}", (250 * math.cos(a) * (0.9 + 0.2 * noise(i)), 170 * math.sin(a), 160 + 170 * noise(i, 3)), (7, 7, 7), "spark", "Motes_Grp", ch=0, glow="spark", rot=(30, 20, 45))
wk.run(OUT, "frost_yeti.blend", RENDER, ANIM, "Head_Grp", {"LegL_Grp": 0, "LegR_Grp": 0.5, "ArmR_Grp": 0.05, "ArmL_Grp": 0.55}, ("Tail_Grp",), amp=16, spin=("Motes_Grp",), glow="eye", fx="spark")
