"""Snow-Seal (Commun, Montagnes glacées) : bébé phoque des neiges tout rond, un flocon planté sur la tête).

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_snow_seal.py -- --out assets\\monsters\\snow_seal [--norender] [--noanim]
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

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/snow_seal")
HEX = {"w": "f5f3f8", "w_lt": "fcfbff", "w_dk": "dcdae6", "w_dd": "c4c3d3", "b": "cbe4f0", "b_lt": "dceef6", "b_dk": "a9d2e2", "teal": "93c8d2", "ice": "bfe3f2", "ice_lt": "dff4fb", "ice_dk": "95cbe3", "blk": "1b1c2e", "navy": "343863", "nose": "20202c", "brow": "b3adc4",
       "cheek": "8f8ba6", "pink": "f0dbe4", "claw": "9f9cb2", "dot": "8c889c", "whisk": "cfe6f2"}
GLOW = {"glint": ("ffffff", 0.9), "snow": ("dff4ff", 1.0)}
mk.setup("SnowSeal", HEX, GLOW, px_height=405, height=3.0, texel=0.05, seed=61, grain=0.12)
C = 17
mk.group("Torso_Grp", (0, 40, 110))
mk.group("Head_Grp", (0, -70, 150))
mk.group("ArmL_Grp", (128, -92, 78))
mk.group("ArmR_Grp", (-128, -92, 78))
mk.group("Tail_Grp", (0, 196, 96))


def fur(x, y, z, n):
    """Blanc lilas ; plaques bleu glace en pixels sur le dos."""
    if n[2] < -0.5 or z < 26:
        return "w_dk"
    k = noise(math.floor(x / 68), math.floor(y / 68), math.floor(z / 51)) + 0.3 * cell(C * 2, x, y, z)
    on = max(0, min(1, (y + 60) / 90)) * max(0, min(1, (z - 60) / 90))
    if y > -60 and z > 70 and k * on > 0.6:
        return "b_dk" if cell(C, x, y, z) > 0.8 else "b"
    if y > 30 and n[2] > 0.5 and math.floor(y / C) % 4 == 0 and abs(x) < 90:
        return "b_dk"  # rayures du dos
    if cell(C * 2, x, y, z) > 0.965 and y > -40:
        return "w_dd"
    return mk.mix("w_dk", "w", min(1, (z - 20) / 90)) if n[2] <= 0.5 else "w_lt"


# ---------------- CORPS ----------------
front = dk.ell(0, -118, 166, 178, 142, 172, 2.7)
rear = dk.union(dk.ell(0, 44, 118, 164, 160, 142, 2.6), dk.ell(0, 150, 92, 118, 100, 94, 2.6))
floor = dk.box(-400, 400, -400, 400, 0, 600)
cut = lambda f: (lambda X, Y, Z: f(X, Y, Z) & (Z > 0))  # noqa: E731
dk.vox("Rear", "Torso_Grp", C, (-190, -70, 0), (190, 270, 290), lambda X, Y, Z: rear(X, Y, Z) & (Z > 0) & (Y > -52), fur, jitter=0.012)
face = dk.box(-132, 132, -274, -150, 84, 276)
face2 = dk.box(-112, 112, -274, -150, 58, 300)
dk.vox("Front", "Head_Grp", C, (-195, -290, 0), (195, 40, 352), cut(dk.union(front, face, face2)), lambda x, y, z, n: "pink" if y < -268 and n[1] < 0 and abs(abs(x) - 118) < 16 and 130 < z < 172 else fur(x, y + (0 if z < 290 else 90), z, n), jitter=0.012)
for i in range(9):  # mèches des flancs
    x, y, z = ((168, -60, 132), (170, -30, 100), (158, 60, 96), (150, 110, 118), (152, 30, 64), (128, 170, 90), (172, -84, 70), (120, 140, 56), (160, 88, 150))[i]
    fk.tuft(f"Mc{i}", "Torso_Grp" if y > -52 else "Head_Grp", (x, y, z), 17, 30, 84, "w_lt", "w_dd", d=14, tilt=-16, roll=14, sym=True)
for i in range(9):  # barbe
    u = i - 4
    fk.tuft(f"Beard{i}", "Head_Grp", (u * 25, -268 + abs(u) * 7, 84 + abs(u) * 5), 32, 50 - abs(u) * 3 + 12 * noise(i, 4), u * 9, "w", "w_dd", d=22, tilt=-8)

# ---------------- VISAGE ----------------
G = "Head_Grp"
Y = -275
EYE = [".####.", "######", "##w###", "######", "######", "######", "n####n", ".nnnn."]
for sx in (1, -1):
    rows = EYE if sx < 0 else [r for r in EYE]
    dk.slab(f"Eye{sx}", G, rows, {"#": ("blk", 14), "w": ("glint", 18), "n": ("navy", 12)}, ((82 * sx, Y, 202), (1, 0, 0), (0, 0, 1), (0, -1, 0)), 10.5, 14, back="blk")
    mk.cbox(f"Brow{sx}", (62 * sx, Y, 262), (32, 8, 16), "brow", G, ch=4, rot=(0, -8 * sx, 0))
    mk.cbox(f"Chk{sx}", (128 * sx, -262, 178), (20, 28, 18), "cheek", G, ch=0, rot=(0, 0, 34 * sx))
    mk.cbox(f"Muz{sx}", (35 * sx, -285, 140), (62, 36, 52), "w", G, ch=11, col_top="w_lt")
    for i, (x, z) in enumerate(((24, 150), (40, 144), (28, 130), (50, 132), (42, 156))):
        mk.cbox(f"Dot{sx}{i}", (x * sx, -304, z), (5, 3, 5), "dot", G, ch=0)
    for i, (z, dz) in enumerate(((152, 8), (142, -16), (132, -42))):  # moustaches
        mk.tube(f"Wh{sx}{i}", [(62 * sx, -292, z), (100 * sx, -300, z + dz * 0.3), (134 * sx, -288, z + dz)], [3.4, 3, 1.2], "whisk", G, sides=4, sub=2, smooth=False)
mk.hull("Nose", [(x, y, z) for x, z in ((-22, 178), (22, 178), (-24, 166), (24, 166), (-9, 148), (9, 148)) for y in (-311, -280)], "nose", G, col_top="navy")
mk.cbox("Chin", (0, -276, 114), (44, 22, 22), "w_dk", G, ch=6)
fk.flake("Mark", G, (0, -274, 250), (1, 0, 0), (0, 0, 1), 24, 5, "ice", start=math.pi / 6)
fk.flake("Flake", G, (0, -196, 362), (1, 0, 0), (0, 0.42, 0.9), 47, 17, "ice_dk", "ice_lt", start=math.pi / 6)
mk.cbox("FlakeHub", (0, -196, 362), (24, 20, 24), "ice_lt", G, ch=5, rot=(-25, 0, 0))

# ---------------- NAGEOIRES ----------------
for key, sx in (("L", 1), ("R", -1)):
    G = f"Arm{key}_Grp"
    mk.hull(f"Flip{key}", [(x * sx, y, z) for x, y0, y1, z0, z1 in ((118, -140, -50, 34, 104), (176, -150, -48, 12, 76), (226, -154, -50, 2, 46)) for y in (y0, y1) for z in (z0, z1)], "w_dk", G, col_top="w_lt")
    for i in range(3):
        y = -134 + i * 32
        mk.cbox(f"Dig{key}{i}", (240 * sx, y, 19), (52, 29, 36), "w", G, ch=8, col_top="w_lt", rot=(0, 9 * sx, (i - 1) * 7 * sx))
        mk.cbox(f"Claw{key}{i}", (263 * sx, y - 1, 14), (12, 14, 14), "claw", G, ch=4)
    mk.cbox(f"Slit{key}0", (222 * sx, -118, 36), (46, 5, 20), "claw", G, ch=0, rot=(0, 24 * sx, 0))
    mk.cbox(f"Slit{key}1", (222 * sx, -86, 36), (46, 5, 20), "claw", G, ch=0, rot=(0, 24 * sx, 0))

# ---------------- QUEUE : deux palmes dressées ----------------
G = "Tail_Grp"
mk.cbox("Stump", (0, 236, 92), (110, 70, 80), "w", G, ch=16, col_top="b_lt", taper=(0.9, 0.8))
for sx in (1, -1):
    def web(x, y, z, n, sx=sx):
        t = (z - 70) / 130
        return "teal" if t < 0.25 and cell(12, x, y, z) > 0.3 else "b_dk" if t < 0.55 and cell(12, x, y, z) > 0.45 else "w_lt" if n[2] > 0.5 else "w"
    dk.vox(f"Palm{sx}", G, 12, (-110, 230, 48), (110, 320, 212), dk.union(dk.capsule((26 * sx, 240, 92), (62 * sx, 290, 168), 26, 32, 3.4), dk.capsule((60 * sx, 280, 160), (78 * sx, 296, 184), 26, 22, 4)), web)
wk.run(OUT, "snow_seal.blend", RENDER, ANIM, "Head_Grp", None, ("Tail_Grp",), wings=(("ArmL_Grp", -10), ("ArmR_Grp", 10)), glow="glint", fx="snow")
