"""Nimbus-Chirp (Commun, Îles célestes) : poussin-nuage tout rond, porté par un petit tourbillon.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_nimbus_chirp.py -- --out assets\\monsters\\nimbus_chirp [--norender] [--noanim]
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

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/nimbus_chirp")
HEX = {"w": "f5f3f8", "w_lt": "fcfbff", "w_dk": "dcdae6", "w_dd": "c4c3d3", "b": "cbe4f0", "b_lt": "dceef6", "b_dk": "a9d2e2", "teal": "93c8d2", "ice": "bfe3f2", "ice_lt": "dff4fb", "ice_dk": "95cbe3", "blk": "1b1c2e", "navy": "343863", "nose": "20202c", "brow": "b3adc4",
       "cheek": "8f8ba6", "pink": "f0dbe4", "claw": "9f9cb2", "dot": "8c889c", "whisk": "cfe6f2"}
GLOW = {"glint": ("ffffff", 0.9), "snow": ("dff4ff", 1.0)}
HEX = {"w": "f7f8fd", "lil": "e6e2f8", "lil_dk": "cfcdf0", "b": "cfe4f6", "b_lt": "e2f1fb", "b_dk": "a9cdea", "b_dd": "8fb8dd", "blk": "16305e", "iris": "1f5fae", "iris_lt": "62d6f2", "beak": "f0a63c", "beak_lt": "fbcb70", "beak_dk": "d98a2a", "pink": "f4c3d8", "foot": "b8694a", "foot_lt": "cf8562"}
GLOW = {"glint": ("ffffff", 1.0), "wind": ("f2f8ff", 0.9)}
mk.setup("NimbusChirp", HEX, GLOW, px_height=395, height=3.0, texel=0.05, seed=71, grain=0.05)
mk.group("Torso_Grp", (0, 0, 90))
mk.group("Head_Grp", (0, 0, 150))
mk.group("WingL_Grp", (140, 10, 170))
mk.group("WingR_Grp", (-140, 10, 170))
mk.group("Legs_Grp", (0, 0, 40))
mk.group("Tail_Grp", (0, 130, 80))
mk.group("Swirl_Grp", (0, 0, 10))
# ---------------- CORPS : gros blocs de nuage empilés ----------------
G = "Torso_Grp"
fk.soft("Low", G, (0, 6, 112), (314, 286, 132), "b_dk", "b", e=8)
fk.soft("Under", G, (0, 4, 68), (226, 208, 88), "b_dd", "b_dk", e=4)
fk.soft("Apron", G, (0, -50, 98), (106, 194, 118), "b_dk", "b_lt", e=8)
fk.soft("LowB", G, (0, 90, 118), (150, 150, 140), "b_dk", "b", e=8)
for sx in (1, -1):
    fk.soft(f"Side{sx}", G, (108 * sx, 52, 88), (90, 110, 76), "b_dd", "b_dk", e=3.4)
    fk.soft(f"Chest{sx}", G, (104 * sx, -52, 124), (104, 180, 112), "b_dk", "b_lt", e=8)
G = "Head_Grp"
fk.soft("Mid", G, (0, 10, 196), (284, 262, 122), "lil_dk", "lil", e=9)
fk.soft("MidB", G, (0, 82, 206), (130, 146, 126), "lil_dk", "lil", e=9)
fk.soft("Up", G, (0, 6, 264), (234, 216, 84), "lil_dk", "lil", e=9)
fk.soft("Top", G, (0, 2, 294), (180, 168, 70), "lil", "w", e=8)
fk.soft("Face", G, (0, -84, 190), (226, 116, 190), "b_lt", "w", e=5)
fk.soft("ForeL", G, (-34, -88, 290), (120, 112, 84), "b_lt", "w", e=12)
fk.soft("ForeR", G, (61, -84, 288), (60, 108, 78), "b_lt", "w", e=12)
for i, (x, y, z, s) in enumerate(((0, 4, 350, 76), (26, 6, 364, 56), (-34, 0, 340, 54), (34, -26, 338, 46), (-10, 34, 342, 58))):
    fk.soft(f"Tuft{i}", G, (x, y, z), (s, s, s), "b_dk", "b_lt", e=2.8, sides=12, rows=6)


def oval(name, c, rx, rz, th, col, col_top=None, glow=None, yaw=0):
    """Disque ovale bombé, face vers l'avant."""
    pts = [(math.cos(i / 16 * math.tau) * rx * k, y * th, math.sin(i / 16 * math.tau) * rz * k) for i in range(16) for y, k in ((0, 1), (-0.6, 0.9), (-1, 0.62))]
    mk.hull(name, pts, col, G, col_top=col_top, at=c, rot=(0, 0, yaw), glow=glow)


for sx in (1, -1):
    oval(f"Rim{sx}", (64 * sx, -137, 204), 31, 36, 9, "blk", yaw=9 * sx)
    oval(f"Eye{sx}", (64 * sx, -140, 203), 27, 32, 11, "iris_lt", "blk", yaw=9 * sx)
    oval(f"Gl{sx}", (57 * sx if sx < 0 else 55, -152, 217), 9, 10, 4, "ffffff", glow="glint")
    oval(f"Gm{sx}", (72 * sx if sx > 0 else -53, -150, 190), 5, 5, 4, "ffffff", glow="glint")
    oval(f"Pink{sx}", (86 * sx, -130, 164), 22, 13, 9, "pink", yaw=16 * sx)
mk.hull("BeakT", [(-29, -134, 184), (29, -134, 184), (0, -138, 212), (0, -178, 190), (-14, -160, 194), (14, -160, 194), (0, -176, 182)], "beak", G, col_top="beak_lt")
mk.hull("BeakB", [(-28, -134, 183), (28, -134, 183), (0, -172, 182), (0, -138, 157), (-10, -150, 168), (10, -150, 168)], "beak_dk", G, col_top="beak")
fk.soft("PuffA", "Torso_Grp", (-78, -146, 128), (50, 42, 44), "b_lt", "w", e=2.6, sides=12, rows=6)
# ---------------- AILES, QUEUE, PATTES ----------------
for key, sx in (("L", 1), ("R", -1)):
    G = f"Wing{key}_Grp"
    fk.soft(f"Rt{key}", G, (158 * sx, 14, 170), (52, 56, 76), "b_dk", "b", e=4, sides=12, rows=6)
    for i, (x, z, s) in enumerate(((182, 176, 58), (208, 196, 58), (228, 212, 52), (212, 168, 46), (194, 154, 44))):
        fk.soft(f"Wg{key}{i}", G, (x * sx, 14, z), (s, 46, s * 0.86), "lil", "w", e=2.8, sides=12, rows=6)
    G = "Legs_Grp"
    mk.cbox(f"Foot{key}", (50 * sx, -10, 10), (48, 54, 24), "foot", G, ch=6, col_top="foot_lt")
    mk.cbox(f"Shin{key}", (50 * sx, 0, 26), (28, 28, 24), "foot", G, ch=4)
    for i in (-1, 1):
        mk.cbox(f"Toe{key}{i}", (50 * sx + i * 8, -37, 9), (3, 4, 16), "blk", G, ch=0)
G = "Tail_Grp"
for i, (x, y, z, s) in enumerate(((0, 168, 108, 92), (-56, 178, 76, 76), (56, 178, 76, 76), (0, 200, 74, 80), (30, 224, 96, 62), (-26, 228, 88, 60), (0, 244, 68, 54))):
    fk.soft(f"Tl{i}", G, (x, y, z), (s, s, s * 0.92), "b_dk", "b_lt", e=2.5, sides=12, rows=6)
# tourbillon de vent sous les pattes
for i, (r, z, a, n) in enumerate(((172, -14, 0.3, 0.42), (140, -26, 2.3, 0.4), (184, -22, 3.6, 0.3), (110, -36, 4.6, 0.36), (150, -34, 0.9, 0.24))):
    fk.swirl(f"Sw{i}", "Swirl_Grp", (0, 0, z), r, "w", turns=n, w=15, start=a, V=(0, 1, 0), glow="wind", shrink=0.78)
wk.run(OUT, "nimbus_chirp.blend", RENDER, ANIM, "Head_Grp", None, ("Tail_Grp",), wings=(("WingL_Grp", -18), ("WingR_Grp", 18)), spin=("Swirl_Grp",), glow="glint", fx="wind")
