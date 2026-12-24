"""Stalagmite-Bear (Épique, Montagnes glacées) : ours polaire massif, le dos couvert de stalagmites de glace.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_stalagmite_bear.py -- --out assets\\monsters\\stalagmite_bear [--norender] [--noanim]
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

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/stalagmite_bear")
HEX = {"w": "f5f3f8", "w_lt": "fcfbff", "w_dk": "dcdae6", "w_dd": "c4c3d3", "b": "cbe4f0", "b_lt": "dceef6", "b_dk": "a9d2e2", "teal": "93c8d2", "ice": "bfe3f2", "ice_lt": "dff4fb", "ice_dk": "95cbe3", "blk": "1b1c2e", "navy": "343863", "nose": "20202c", "brow": "b3adc4",
       "cheek": "8f8ba6", "pink": "f0dbe4", "claw": "9f9cb2", "dot": "8c889c", "whisk": "cfe6f2"}
GLOW = {"glint": ("ffffff", 0.9), "snow": ("dff4ff", 1.0)}
HEX = {"w": "eef0f5", "w_lt": "fcfcfe", "w_dk": "ccd5e1", "w_dd": "a9b7c9", "b": "b4c8db", "under": "7f93a8", "blk": "1a1b27", "blk_lt": "3a3c50", "lip": "0e0f16", "i0": "5aa6d2", "i1": "84cde2", "i2": "c2eef0", "t0": "74c6cc", "t1": "9ce0de", "t2": "c8f3ec"}
GLOW = {"eye": ("2fe0ff", 1.7), "frost": ("c4f6ff", 1.0)}
mk.setup("StalagmiteBear", HEX, GLOW, px_height=478, height=5.0, texel=0.05, seed=65, grain=0.12)
C = 13
mk.group("Torso_Grp", (0, 40, 220))
mk.group("Head_Grp", (0, -170, 262))
FEET = (("FL", 118, -52), ("FR", -118, -52), ("BL", 106, 206), ("BR", -106, 206))
for key, x, y in FEET:
    mk.group(f"Leg{key}_Grp", (x, y, 200))
mk.group("Tail_Grp", (0, 282, 230))


def fur(low, high):
    """Blanc uni, pixels gris bleu qui remontent du bas."""

    def f(x, y, z, n):
        if n[2] < -0.5:
            return "under"
        t = (z - low) / (high - low) + (cell(C, x, y, z) - 0.5) * 0.55 + (cell(C * 3, x, y, z) - 0.5) * 0.35
        if n[2] > 0.5:
            return "w_lt" if t > 0.4 else "w"
        return "w_dd" if t < 0.05 else "b" if t < 0.26 else "w_dk" if t < 0.42 else "b" if cell(C, x, y, z, 3) > 0.985 else "w"

    return f


# ---------------- CORPS ----------------
G = "Torso_Grp"
body = dk.union(dk.box(-104, 104, -150, 284, 156, 284), dk.box(-90, 90, -130, 262, 150, 300), dk.box(-114, 114, -110, 30, 160, 316), dk.box(-78, 78, -104, 200, 290, 330), dk.box(-96, 96, -170, -90, 170, 300))
dk.vox("Body", G, C, (-130, -182, 143), (130, 299, 338), body, fur(130, 300), jitter=0.012)
for i in range(9):  # fourrure du ventre
    fk.tuft(f"Bl{i}", G, ((i % 3 - 1) * 56, -60 + (i // 3) * 90, 176 - 14 * (i % 3 == 1)), 72, 62, 0, "w_dk", "under", d=88)
# collerette de poils taillés, puis collier de cristaux
for r, (y, z, q, m) in enumerate(((-142, 254, 104, 13), (-172, 258, 92, 13))):
    for i in range(m):
        a = (i / (m - 1) - 0.5) * 4.6 + math.pi
        x, zz = math.sin(a) * q, z + math.cos(a) * q * 0.92
        d = Vector((math.sin(a), -0.35, math.cos(a) * 1.0 - 0.2))
        if r:
            fk.icicle(f"Col{i}", G, (x * 0.9, y + 4, zz), d + Vector((0, -0.25, 0)), 46 + 14 * noise(i), 17, ("t0", "t1", "t2"), sides=4)
        else:
            for k in range(2):  # crinière en mèches taillées
                fk.tuft(f"Ruff{i}{k}", G, (x * (1.02 - 0.1 * k), y + 26 - 30 * k, zz + 26 - 10 * noise(i, k)), 58, 74, math.degrees(math.atan2(math.sin(a), 0.5)), "w_lt" if (i + k) % 2 else "w", "w_dk", d=34, tilt=-12)
# ---------------- STALAGMITES DU DOS ----------------
BIG = [(0, -48, 322, 150, 34, -0.02), (0, 66, 326, 116, 30, 0.12), (0, 124, 322, 142, 34, 0.24), (0, 190, 300, 106, 30, 0.36), (0, 262, 282, 66, 25, 0.8), (-46, -26, 316, 104, 27, 0.0), (46, -26, 316, 104, 27, 0.0), (42, 28, 322, 84, 24, 0.1), (-42, 28, 322, 84, 24, 0.1), (48, 96, 318, 92, 25, 0.25), (-48, 96, 318, 92, 25, 0.25), (44, 160, 304, 70, 22, 0.35), (-44, 160, 304, 70, 22, 0.35),
       (38, 226, 292, 56, 20, 0.6), (-38, 226, 292, 56, 20, 0.6), (0, -112, 312, 84, 24, -0.1), (40, -100, 306, 72, 21, -0.05), (-40, -100, 306, 72, 21, -0.05), (0, 16, 326, 74, 22, 0.05)]
for i, (x, y, z, L, r, lean) in enumerate(BIG):
    fk.icicle(f"St{i}", G, (x, y, z - 14), (x / 140, lean, 1), L * 1.08, r * 1.22, ("i0", "i1", "i2"), sides=6, facet=0.16)
for i, (x, y, z, L, r) in enumerate(((84, -70, 306, 72, 22), (92, 10, 306, 62, 20), (84, 84, 296, 54, 18), (88, 140, 290, 46, 17), (78, 204, 290, 48, 17), (108, -30, 296, 40, 15), (102, 46, 284, 36, 14), (98, -118, 292, 48, 17), (100, 180, 276, 32, 13), (80, 256, 276, 34, 14), (104, 110, 274, 28, 12), (40, 280, 268, 34, 14))):
    fk.icicle(f"Ss{i}", G, (x - 8, y, z - 8), (0.75, 0.25, 0.8), L, r, ("t0", "t1", "t2"), sides=5, sym=True)

# ---------------- PATTES ----------------
for key, x, y in FEET:
    G = f"Leg{key}_Grp"
    sx = 1 if x > 0 else -1
    if key[0] == "F":
        shape = dk.union(dk.box(x - 46, x + 46, y - 48, y + 62, 128, 300), dk.capsule((x, y + 14, 170), (x, y - 34, 40), 50, 44, 5), dk.box(x - 46, x + 46, y - 92, y + 16, 0, 50), dk.box(x - 40, x + 40, y - 30, y + 48, 280, 314))
    else:
        shape = dk.union(dk.box(x - 46, x + 46, y - 48, y + 62, 118, 274), dk.capsule((x, y + 6, 140), (x, y + 26, 40), 52, 42, 5), dk.box(x - 46, x + 46, y - 60, y + 60, 0, 48), dk.box(x - 40, x + 40, y - 34, y + 48, 256, 288))
    dk.vox(f"Leg{key}", G, C, (x - 65, y - 104, 0), (x + 65, y + 91, 325), shape, fur(0, 210), jitter=0.012)
    front = y - (92 if key[0] == "F" else 60)
    for i in range(4):
        mk.hull(f"Claw{key}{i}", [(x + (i - 1.5) * 22 + a * w, front + b, z) for a in (-1, 1) for w, b, z in ((9, 6, 34), (9, -14, 30), (8, -24, 14), (6, -26, 0), (9, 8, 0))], "blk", G, col_top="blk_lt")
    for r, (yy, zz, w, h) in enumerate(((y - 8, 244, 74, 96), (y - 24, 206, 56, 80), (y + 26, 196, 56, 84), (y + 34, 118, 50, 70), (y + 8, 100, 46, 60))):  # plaques de fourrure en relief
        fk.tuft(f"Pl{key}{r}", G, (x + 45 * sx, yy, zz - (24 if key[0] == "B" else 0)), w, h, 90 * sx, "w_lt" if r < 2 else "w", "w_dk", d=14, tilt=-3)
    for i in range(3):
        fk.tuft(f"Bk{key}{i}", G, (x + (i - 1) * 30, y + 56, 150 - 14 * i), 40, 66, 180, "w_dk", "w_dd", d=18, tilt=-6)

# ---------------- TÊTE ----------------
G = "Head_Grp"
head = dk.union(dk.box(-65, 65, -248, -160, 204, 300), dk.box(-52, 52, -258, -170, 216, 310), dk.box(-78, 78, -222, -160, 196, 278), dk.box(-52, 52, -238, -160, 182, 220))
dk.vox("Skull", G, C, (-91, -273, 169), (91, -143, 325), head, fur(120, 210), jitter=0.012)
mk.hull("Muzzle", [(x * w, y, z) for x in (-1, 1) for w, y, z in ((44, -246, 262), (42, -246, 196), (34, -312, 246), (36, -312, 196), (30, -318, 236))], "w_dk", G, col_top="w_lt")
mk.cbox("Jaw", (0, -282, 188), (64, 62, 24), "w_dk", G, ch=6, col_top="w")
mk.cbox("Lip", (0, -290, 203), (76, 58, 8), "lip", G, ch=0)
mk.cbox("Phil", (0, -319, 214), (8, 6, 24), "lip", G, ch=0)
mk.cbox("Nose", (0, -314, 244), (48, 26, 28), "blk", G, ch=5, col_top="blk_lt")
for sx in (1, -1):
    mk.cbox(f"Sock{sx}", (42 * sx, -258, 262), (38, 12, 24), "blk", G, ch=2, rot=(0, -16 * sx, 0))
    mk.cbox(f"Eye{sx}", (40 * sx, -264, 262), (20, 8, 15), "eye", G, ch=2, glow="eye", rot=(0, -16 * sx, 0))
    mk.cbox(f"EyeS{sx}", (65 * sx, -240, 262), (6, 22, 14), "blk", G, ch=0)
    mk.cbox(f"Brow{sx}", (38 * sx, -256, 284), (72, 24, 18), "w", G, ch=4, col_top="w_lt", rot=(0, -18 * sx, 0))
    mk.cbox(f"Ear{sx}", (64 * sx, -178, 306), (40, 26, 40), "w", G, ch=8, col_top="w_lt")
    mk.cbox(f"EarI{sx}", (64 * sx, -191, 304), (24, 5, 24), "blk", G, ch=5)
    for i, (y, z, w, h) in enumerate(((-214, 238, 44, 64), (-184, 232, 48, 74), (-160, 244, 46, 80))):
        fk.tuft(f"Jow{sx}{i}", G, (80 * sx, y, z), w, h, 80 * sx, "w_lt" if i % 2 else "w", "w_dk", d=20, tilt=-10)
for i, (x, y, z, L, r) in enumerate(((0, -196, 306, 42, 13), (30, -168, 304, 50, 15), (-30, -168, 304, 50, 15), (0, -160, 308, 58, 17))):
    fk.icicle(f"Hs{i}", G, (x, y, z - 4), (x / 90, 0.1, 1), L, r, ("t0", "t1", "t2"), sides=5)

G = "Tail_Grp"
for i, (x, L, w) in enumerate(((0, 96, 50), (20, 74, 36), (-20, 74, 36))):
    fk.plate(f"Tl{i}", G, (x, 280, 250 - abs(x) * 0.4), (x / 130, 0.62, -0.8), (0, 0.8, 0.6), L, w, "w", "i2", th=24 - abs(x) * 0.4, ridge=0.5)
wk.run(OUT, "stalagmite_bear.blend", RENDER, ANIM, "Head_Grp", fk.LEGS, ("Tail_Grp",), amp=16, glow="eye", fx="frost")
