"""Tempest-Pegasus (Épique, Îles célestes) : pégase gris-bleu, ailes et crinière de nuées d'orage, éclairs d'or.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_tempest_pegasus.py -- --out assets\\monsters\\tempest_pegasus [--norender] [--noanim]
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
from mathutils import Vector  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/tempest_pegasus")
HEX = {"coat": "c2c9dc", "coat_lt": "dce1ee", "coat_b": "93abcf", "coat_d": "6f8fc0", "hoof": "4a6ba4", "navy": "2b3f72", "navy_lt": "3d568f", "navy_dk": "1f2d56", "nose": "3a4a78", "gold": "e2b23e", "gold_dk": "b98828"}
GLOW = {"bolt": ("f0b030", 1.0)}
mk.setup("TempestPegasus", HEX, GLOW, px_height=516, height=4.0, texel=0.05, seed=22)
rnd = random.Random(6)
C = 10
mk.group("Torso_Grp", (0, 0, 210))
mk.group("Head_Grp", (0, -128, 330))
for key, x, y, z in (("FL", 44, -84, 210), ("FR", -44, -84, 210), ("BL", 44, 100, 215), ("BR", -44, 100, 215)):
    mk.group(f"Leg{key}_Grp", (x, y, z))
mk.group("WingL_Grp", (52, -20, 262))
mk.group("WingR_Grp", (-52, -20, 262))
mk.group("Tail0_Grp", (0, 134, 240))
mk.group("Tail1_Grp", (0, 212, 176), "Tail0_Grp")


def coat(x, y, z, n):
    t = z / 260 + (cell(C, x, y, z) - 0.5) * 0.16 + (0.1 if n[2] > 0.5 else 0)
    return "coat_d" if t < 0.22 else "coat_b" if t < 0.56 else "coat" if t < 1.05 else "coat_lt"


G = "Torso_Grp"
trunk = dk.union(dk.capsule((0, -80, 214), (0, 20, 208), 62, 52, 3.4), dk.capsule((0, 20, 208), (0, 96, 218), 52, 60, 3.4), dk.capsule((0, -96, 228), (0, -136, 316), 50, 36, 3.4))
dk.vox("Trunk", G, C, (-80, -190, 140), (80, 170, 370), trunk, coat)


def zig(name, grp, pts, w=9, glow="bolt"):
    """Éclair en ligne brisée."""
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        d = [b[k] - a[k] for k in range(3)]
        L = math.hypot(*d) or 1
        yaw = math.degrees(math.atan2(d[1], d[0])) if abs(d[0]) + abs(d[1]) > 0.1 else 0
        pitch = -math.degrees(math.atan2(d[2], math.hypot(d[0], d[1])))
        mk.cbox(f"{name}{i}", tuple((a[k] + b[k]) / 2 for k in range(3)), (L + w * 0.7, w, w), "bolt", grp, ch=0, glow=glow, rot=(0, pitch, yaw))


for sx in (1, -1):
    zig(f"FlA{sx}", G, [(62 * sx, -60, 240), (62 * sx, -36, 216), (62 * sx, -20, 228), (60 * sx, 4, 196)])
    zig(f"FlB{sx}", G, [(60 * sx, 70, 246), (62 * sx, 90, 222), (62 * sx, 104, 234), (62 * sx, 124, 200)])

# ---------------- CRINIÈRE ET QUEUE : nuées en boules cubiques ----------------


def cloud(name, grp, pts, seed, c=C):
    puffs = [dk.ell(x, y, z, r * 0.8, r, r, 3) for x, y, z, r in pts]
    lo = [min(p[k] - p[3] for p in pts) - c for k in range(3)]
    hi = [max(p[k] + p[3] for p in pts) + c for k in range(3)]

    def col(x, y, z, n):
        i = min(range(len(pts)), key=lambda k: ((x - pts[k][0]) ** 2 + (y - pts[k][1]) ** 2 + (z - pts[k][2]) ** 2) / pts[k][3] ** 2)
        q = noise(i, seed)
        return mk.shade("navy_lt" if q > 0.66 or n[2] > 0.5 and q > 0.35 else "navy_dk" if q < 0.2 else "navy", 0.95 + 0.1 * cell(c, x, y, z))

    dk.vox(name, grp, c, lo, hi, dk.union(*puffs), col)


cloud("Mane", G, [(0, -92, 360, 34), (0, -66, 326, 36), (0, -44, 290, 36), (0, -30, 256, 30), (0, -52, 346, 28), (0, -20, 312, 26), (0, 6, 288, 22), (0, 4, 334, 18)], 1)
for sx in (1, -1):
    zig(f"MnZ{sx}", G, [(28 * sx, -100, 376), (32 * sx, -78, 346), (32 * sx, -58, 356), (32 * sx, -44, 314), (30 * sx, -22, 324), (28 * sx, -8, 280)])
cloud("TailA", "Tail0_Grp", [(0, 148, 238, 26), (0, 176, 218, 30), (0, 204, 190, 32)], 2)
cloud("TailB", "Tail1_Grp", [(0, 226, 160, 34), (0, 246, 126, 32), (0, 284, 116, 26), (0, 312, 92, 22), (0, 262, 84, 24), (0, 296, 144, 18), (0, 334, 112, 13), (0, 284, 60, 14)], 3)
for sx in (1, -1):
    zig(f"TlZ{sx}", "Tail1_Grp", [(26 * sx, 212, 190), (28 * sx, 232, 150), (28 * sx, 252, 160), (26 * sx, 272, 112), (20 * sx, 298, 120), (16 * sx, 330, 84)])

# ---------------- TÊTE ----------------
G = "Head_Grp"
skull = dk.union(dk.prof([(312, -190, -110), (340, -206, -100), (372, -196, -96), (396, -170, -104)], [(312, 28), (350, 34), (396, 28)]), dk.prof([(300, -250, -180), (322, -256, -170), (346, -236, -170), (360, -212, -170)], [(300, 22), (330, 24), (360, 24)]))
dk.vox("Skull", G, C, (-50, -270, 290), (50, -80, 410), skull, lambda x, y, z, n: "coat_b" if z < 318 or cell(C, x, y, z) < 0.12 else "coat_lt" if n[2] > 0.5 else "coat")
for sx in (1, -1):
    mk.cbox(f"Eye{sx}", (35 * sx, -186, 366), (5, 22, 13), "bolt", G, ch=0, glow="bolt", rot=(12, 0, 0))
    mk.cbox(f"EyeF{sx}", (24 * sx, -205, 366), (16, 6, 12), "bolt", G, ch=0, glow="bolt")
    mk.cbox(f"Lid{sx}", (34 * sx, -186, 377), (10, 30, 9), "coat_d", G, ch=0, rot=(14, 0, 0))
    mk.cbox(f"Nos{sx}", (14 * sx, -254, 324), (9, 8, 9), "nose", G, ch=0)
    mk.spike(f"Ear{sx}", (26 * sx, -120, 390), (0.25 * sx, 0.1, 1), 48, 26, "coat", "coat_lt", G)
    zig(f"Horn{sx}", G, [(22 * sx, -176, 392), (34 * sx, -186, 416), (28 * sx, -196, 430), (44 * sx, -186, 474)], 8)
    zig(f"HornB{sx}", G, [(34 * sx, -186, 416), (52 * sx, -170, 428), (54 * sx, -160, 452)], 7)
    zig(f"Cheek{sx}", G, [(36 * sx, -150, 372), (38 * sx, -124, 352), (38 * sx, -108, 364), (38 * sx, -84, 338)], 9)
mk.cbox("Crown", (0, -186, 412), (14, 14, 70), "gold", G, ch=2, taper=(0.4, 0.4), col_top="gold")
cloud("Fore", G, [(0, -128, 402, 30), (0, -100, 410, 28), (0, -150, 398, 20), (0, -80, 392, 24)], 4)

# ---------------- PATTES ----------------
for key, sx in (("L", 1), ("R", -1)):
    f = dk.union(dk.prof([(0, -108, -62), (24, -106, -62), (90, -102, -70), (130, -108, -62), (220, -116, -48)], [(0, 22), (90, 18), (130, 22), (220, 28)], 44 * sx))
    dk.vox(f"FLeg{key}", f"LegF{key}_Grp", C, (44 * sx - 40, -130, 0), (44 * sx + 40, -30, 230), f, lambda x, y, z, n: "hoof" if z < 26 else coat(x, y, z, n))
    f = dk.union(dk.prof([(0, 92, 138), (24, 94, 138), (80, 108, 144), (130, 96, 146), (230, 62, 146)], [(0, 22), (90, 18), (140, 26), (230, 32)], 44 * sx))
    dk.vox(f"BLeg{key}", f"LegB{key}_Grp", C, (44 * sx - 40, 50, 0), (44 * sx + 40, 160, 240), f, lambda x, y, z, n: "hoof" if z < 26 else coat(x, y, z, n))
    for bk, y in (("F", -60), ("B", 142)):
        cloud(f"Fet{bk}{key}", f"Leg{bk}{key}_Grp", [(44 * sx, y, 46, 16), (44 * sx, y + 18, 60, 13), (44 * sx, y + 8, 26, 12)], 5)
        zig(f"FetZ{bk}{key}", f"Leg{bk}{key}_Grp", [(66 * sx, y - 14, 90), (66 * sx, y + 2, 66), (66 * sx, y - 6, 56), (64 * sx, y + 14, 30)], 7)

# ---------------- AILES : rémiges en escalier ----------------
for key, sx in (("L", 1), ("R", -1)):
    G = f"Wing{key}_Grp"
    U = Vector((0.80 * sx, 0.34, 0.5)).normalized()  # bras de l'aile
    root = Vector((54 * sx, -26, 262))
    N = Vector((0.45 * sx, -0.85, 0.1))
    V = U.cross(N).normalized()
    if V.z < 0:
        V = -V
    N = V.cross(U).normalized()
    # Rémiges séparées, en marches : les hautes gris clair, les basses en nuée d'orage ; un éclair sous une sur deux
    cells, W, H = {}, 30, 34
    for k in range(7, -1, -1):
        a = math.radians(24 - k * 11.5)
        L = (22, 27, 27, 25, 22, 19, 15, 11)[k]
        fill = ("coat_lt", "navy", "navy_lt", "navy", "navy_dk", "navy_lt", "navy", "navy_dk")[k]
        for step in range(L * 2):
            q = step / 2
            t = q / L
            i = round(1 + q * math.cos(a))
            j = round(19 - k * 1.2 + q * math.sin(a)) + (int(q) // 4) % 2
            half = 1 if t > 0.8 else 2
            for o in range(-half, half + 1):
                if 0 <= i < W and 0 <= j + o < H:
                    col = "coat" if k == 0 and o < 0 or k == 1 and t < 0.45 or k == 2 and t < 0.25 else "navy_lt" if o == half and k else fill
                    cells[(i, j + o)] = (col, 26 - 2 * k)
            if k in (1, 3, 5) and t > 0.2 and 0 <= i < W and 0 <= j - half < H:
                cells[(i, j - half)] = ("bolt", 30 - 2 * k)
    dk.slab_cells(f"Wing{key}", G, cells, W, H, (tuple(root + U * 150 + V * 10), tuple(U), tuple(V), tuple(N)), 10.5, back={k: v[0] for k, v in cells.items()}, side="navy_dk")
wk.run(OUT, "tempest_pegasus.blend", RENDER, ANIM, "Head_Grp", {"LegFL_Grp": 0, "LegBR_Grp": 0.05, "LegFR_Grp": 0.5, "LegBL_Grp": 0.55}, ("Tail0_Grp", "Tail1_Grp"), wings=(("WingL_Grp", -18), ("WingR_Grp", 18)), glow="bolt", fx="bolt")
