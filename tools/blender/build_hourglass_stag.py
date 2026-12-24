"""Hourglass-Stag (Rare, Dimension mystérieuse) : cerf d'os creux, du sable d'or coule dans son poitrail et sa queue.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_hourglass_stag.py -- --out assets\\monsters\\hourglass_stag [--norender] [--noanim]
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
from desert_kit import cell  # noqa: E402
from mathutils import Vector  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/hourglass_stag")
HEX = {"w": "f5f3f8", "w_lt": "fcfbff", "w_dk": "dcdae6", "w_dd": "c4c3d3", "b": "cbe4f0", "b_lt": "dceef6", "b_dk": "a9d2e2", "teal": "93c8d2", "ice": "bfe3f2", "ice_lt": "dff4fb", "ice_dk": "95cbe3", "blk": "1b1c2e", "navy": "343863", "nose": "20202c", "brow": "b3adc4",
       "cheek": "8f8ba6", "pink": "f0dbe4", "claw": "9f9cb2", "dot": "8c889c", "whisk": "cfe6f2"}
GLOW = {"glint": ("ffffff", 0.9), "snow": ("dff4ff", 1.0)}
import numpy as np  # noqa: E402
import void_kit as vo  # noqa: E402

HEX = {"bone": "cfc3bb", "bone_lt": "e8dfd6", "bone_dk": "a4958f", "bone_dd": "786a6c", "ink": "1c1828", "dk": "2a2440", "dk2": "3d3260", "pur": "6b4fa0", "pur_lt": "9f78cc", "lil": "c9b2e6", "blk": "100d18"}
GLOW = {"sand": ("ffd98a", 1.5), "sand_lt": ("fff2cf", 1.6), "halo": ("ffe6b8", 1.3), "eye": ("f2fbff", 1.6), "dust": ("d79cf0", 1.0)}
mk.setup("HourglassStag", HEX, GLOW, px_height=500, height=5.0, texel=0.05, seed=83, grain=0.15)
C = 9
mk.group("Torso_Grp", (0, 20, 210))
mk.group("Head_Grp", (0, -104, 262))
mk.group("Halo_Grp", (0, -40, 426), "Head_Grp")
FEET = (("FL", 42, -76), ("FR", -42, -76), ("BL", 42, 122), ("BR", -42, 122))
for key, x, y in FEET:
    mk.group(f"Leg{key}_Grp", (x, y, 170))
mk.group("Tail_Grp", (0, 156, 236))


def bone(x, y, z, n):
    r = cell(C, x, y, z)
    if r > 0.975:
        return "pur_lt" if cell(C, x, y, z, 3) > 0.5 else "bone_dd"
    if n[2] < -0.5:
        return "bone_dk"
    return "bone_lt" if n[2] > 0.5 or r > 0.9 else "bone" if r > 0.06 else "bone_dk"


def void(x, y, z, n):
    r = cell(C, x, y, z)
    return "ink" if r < 0.7 else "dk" if r < 0.94 else "dk2"


# ---------------- TORSE : épaules et hanches d'os, cage ouverte ----------------
G = "Torso_Grp"
dk.vox("Shoulder", G, C, (-72, -144, 135), (72, -27, 279), dk.minus(dk.union(dk.box(-54, 54, -118, -46, 146, 262), dk.box(-63, 63, -100, -46, 162, 244), dk.box(-45, 45, -132, -60, 162, 252), dk.box(-36, 36, -110, -30, 252, 272)), dk.box(-26, 26, -200, -112, 168, 236)), bone, jitter=0.03)
dk.vox("Hip", G, C, (-72, 72, 135), (72, 171, 270), dk.union(dk.box(-54, 54, 82, 160, 150, 252), dk.box(-63, 63, 90, 152, 160, 240), dk.box(-45, 45, 76, 156, 240, 261)), bone, jitter=0.03)
dk.vox("Spine", G, C, (-27, -45, 243), (27, 90, 279), dk.union(dk.box(-18, 18, -45, 90, 246, 264), lambda X, Y, Z: (np.abs(X) < 9) & (Z > 260) & (Z < 276) & (np.floor(Y / C) % 2 == 0)), bone, jitter=0.03)
dk.vox("VoidA", G, C, (-45, -54, 153), (45, 90, 252), dk.union(dk.box(-36, 36, -50, 86, 160, 250), dk.box(-42, 42, -30, 72, 178, 236)), void, jitter=0.03)
dk.vox("Pane", G, C, (-27, -117, 162), (27, -99, 243), dk.box(-27, 27, -117, -99, 162, 243), lambda x, y, z, n: "pur" if cell(C, x, y, z) > 0.4 else "pur_lt", jitter=0.03)
SAND = ["LLLLL", ".LLL.", "..L..", "..L..", ".LsL.", "LLLLL", "sLLLs"]  # sablier dessiné dans le poitrail
dk.slab("Glass", G, SAND, {"L": ("sand_lt", 7), "s": ("sand", 7)}, ((0, -119, 202), (1, 0, 0), (0, 0, 1), (0, -1, 0)), 9.4, 7)
for sx in (1, -1):  # sable d'or vu entre les côtes
    dk.slab(f"Core{sx}", G, ["ppsspp", "psLLsp", "sLLLLs", "sLLLLs", "psLLsp", "ppsspp"], {"p": ("pur", 6), "s": ("sand", 9), "L": ("sand_lt", 11)}, ((46 * sx, 24, 208), (0, sx, 0), (0, 0, 1), (sx, 0, 0)), 10, 8)
    mk.cbox(f"Dot{sx}", (46 * sx, -40, 212), (4, 8, 8), "sand", G, ch=0, glow="sand")
    for i in range(5):  # côtes
        y = -28 + i * 25
        k = 1 - 0.05 * abs(i - 1.5)
        P = [(10 * sx, y + 4, 262), (46 * sx * k, y + 1, 254), (64 * sx * k, y - 4, 218), (60 * sx * k, y - 9, 176), (38 * sx, y - 13, 148)]
        mk.tube(f"Rib{sx}{i}", P, [5, 6, 6, 5.5, 4], "bone_lt", G, sides=4, sub=2, col2="bone_dk", smooth=False)
    for i in range(3):
        mk.tube(f"Rf{sx}{i}", [(28 * sx, -124, 176 + i * 25), (48 * sx, -122, 180 + i * 25), (62 * sx, -98, 184 + i * 25)], [5, 6, 5], "bone_lt", G, sides=4, sub=1, col2="bone", smooth=False)

# ---------------- PATTES ----------------
for key, x, y in FEET:
    G = f"Leg{key}_Grp"
    sx = 1 if x > 0 else -1
    if key[0] == "F":
        shape = dk.union(dk.box(x - 20, x + 20, y - 24, y + 24, 126, 200), dk.box(x - 14, x + 14, y - 16, y + 16, 30, 140), dk.box(x - 17, x + 17, y - 22, y + 18, 0, 36))
        fy = y
    else:
        shape = dk.union(dk.box(x - 22, x + 22, y - 34, y + 30, 130, 206), dk.capsule((x, y, 150), (x, y + 34, 96), 24, 15, 4), dk.capsule((x, y + 34, 96), (x, y + 14, 30), 14, 13, 4), dk.box(x - 17, x + 17, y - 10, y + 30, 0, 36))
        fy = y + 10

    def leg(a, b, z, n):
        t = z + (cell(C, a, b, z) - 0.5) * 22
        return bone(a, b, z, n) if t > 122 else "bone_dd" if t > 104 else "dk" if t > 62 else "pur" if t > 40 or z < 10 else "ink"

    dk.vox(f"Leg{key}", G, C, (x - 36, y - 45, 0), (x + 36, y + 72, 216), shape, leg, jitter=0.03)
    vo.motes(f"Ash{key}", G, [(x + 20 * sx, fy + 26, 34, 11), (x + 25 * sx, fy + 34, 52, 9), (x + 14 * sx, fy + 30, 70, 8), (x - 16 * sx, fy + 28, 20, 9)], ["pur", "dk2", "pur_lt"], spin=False)

# ---------------- COU ET TÊTE ----------------
G = "Head_Grp"
neck = dk.union(dk.capsule((0, -84, 246), (0, -112, 340), 42, 30, 3.4), dk.box(-30, 30, -140, -72, 236, 296), dk.box(-24, 24, -72, -45, 240, 300))
dk.vox("Neck", G, C, (-54, -153, 216), (54, -27, 378), neck, void, jitter=0.03)


def skull(x, y, z, n):
    if y < -196:
        return "ink" if z > 306 or cell(C, x, y, z) > 0.5 else "blk"
    if z < 305:
        return "blk" if y < -130 else "ink"
    return "bone_lt" if n[2] > 0.5 else "bone" if cell(C, x, y, z) > 0.05 else "bone_dk"


dk.vox("Skull", G, C, (-36, -216, 288), (36, -90, 378), dk.union(dk.box(-32, 32, -164, -100, 306, 368), dk.box(-27, 27, -182, -110, 306, 350), dk.box(-22, 22, -212, -160, 306, 333), dk.box(-20, 20, -204, -120, 292, 308)), skull, jitter=0.02)
for sx in (1, -1):
    mk.cbox(f"Sock{sx}", (32 * sx, -150, 343), (6, 27, 20), "blk", G, ch=0)
    mk.cbox(f"SockF{sx}", (28 * sx, -166, 343), (11, 6, 16), "blk", G, ch=0)
    mk.cbox(f"Eye{sx}", (35 * sx, -152, 343), (4, 14, 11), "eye", G, ch=0, glow="eye")
    mk.cbox(f"EyeF{sx}", (29 * sx, -169, 343), (7, 4, 9), "eye", G, ch=0, glow="eye")
    dk.vox(f"Ear{sx}", G, C, (-90 if sx < 0 else 27, -108, 330), (-27 if sx < 0 else 90, -81, 384), dk.union(dk.box(*sorted((27 * sx, 54 * sx)), -108, -81, 342, 366), dk.box(*sorted((45 * sx, 81 * sx)), -108, -90, 351, 378)), void)
    # bois : poutre principale, branche basse, andouillers
    B = lambda *p: [(x * sx, y, z) for x, y, z in p]  # noqa: E731
    for i, (pts, r) in enumerate((
        (B((15, -112, 366), (28, -100, 388), (58, -84, 402), (92, -66, 428), (112, -52, 462), (114, -46, 505)), [12, 12, 12, 11, 9, 6]),
        (B((56, -84, 400), (92, -86, 392), (128, -84, 392), (148, -80, 412), (142, -78, 434)), [10, 10, 9, 8, 5]),
        (B((44, -92, 396), (52, -104, 420), (54, -108, 444)), [8, 7, 4]),
        (B((96, -64, 432), (128, -48, 446), (150, -40, 470), (148, -38, 488)), [8, 8, 7, 4]),
        (B((108, -54, 456), (88, -50, 472), (84, -48, 492)), [7, 6, 4]),
        (B((20, -104, 378), (22, -124, 400), (20, -128, 420)), [8, 7, 4]),
        (B((30, -98, 388), (56, -58, 392), (80, -20, 404), (88, 2, 428), (86, 8, 446)), [9, 9, 8, 7, 4]),
    )):
        P = mk.spline(pts, 3)
        n = len(P) - 1
        for j in range(n):  # segments en blocs, violet sombre puis bout d'os
            t = j / max(1, n - 1)
            w = 2 * (r[0] + (r[-1] - r[0]) * t)
            col = "ink" if t < 0.3 else "dk2" if t < 0.62 else "pur" if t < 0.85 else "bone_dk"
            vo.seg(f"Ant{sx}{i}_{j}", P[j], P[j + 1], w, col, G, over=1.5, ch=0)

G = "Halo_Grp"
tilt = math.radians(13)
N = 28
pt = lambda a, r=172: Vector((math.cos(a) * r, -40 + math.sin(a) * r * 0.62 * math.cos(tilt), 426 + math.sin(a) * r * 0.62 * math.sin(tilt)))  # noqa: E731
mk.loft("Ring", [[tuple(pt(i / N * math.tau, 172 + dx) + Vector((0, 0, dz))) for dx, dz in ((-4, -4), (4, -4), (4, 4), (-4, 4))] for i in range(N + 1)], "halo", G)
for o in vk.mesh_objects():
    if o.name == "Ring":
        o.data.materials.clear()
        o.data.materials.append(vk.mat("halo"))
        o["open"] = True
for i, a in enumerate((0.1, 0.9, 2.2, 3.0, 3.9, 5.3)):
    p = pt(a)
    s = 24 if i % 2 else 16
    mk.cbox(f"SpA{i}", tuple(p), (s, 5, 5), "sand_lt", G, ch=0, glow="sand_lt")
    mk.cbox(f"SpB{i}", tuple(p), (5, 4.6, s), "sand_lt", G, ch=0, glow="sand_lt")

# ---------------- QUEUE DE SABLE ----------------
G = "Tail_Grp"
rnd = random.Random(12)
P = mk.spline([(0, 150, 240), (0, 186, 222), (0, 212, 176), (0, 226, 122), (0, 262, 78), (0, 322, 58)], 4)
n = len(P) - 1
dk.vox("TailBase", G, C, (-27, 144, 171), (27, 216, 261), dk.union(dk.capsule((0, 156, 238), (0, 186, 218), 22, 24, 4), dk.capsule((0, 186, 218), (0, 204, 184), 24, 18, 4)), lambda x, y, z, n: "ink" if cell(C, x, y, z) < 0.35 else "dk2" if cell(C, x, y, z) < 0.7 else "pur")
for i in range(74):
    t = 0.3 + 0.7 * (i / 73) ** 0.9
    p = P[min(n, int(t * n))].lerp(P[min(n, int(t * n) + 1)], t * n % 1)
    spread = 13 + 20 * t
    s = max(5, 17 * (1 - t) + 6) * rnd.uniform(0.75, 1.15)
    c = "pur" if t < 0.45 and i % 3 else "dust" if t < 0.6 and i % 2 else "sand" if i % 3 else "sand_lt"
    mk.cbox(f"Snd{i}", (p.x + rnd.uniform(-1, 1) * spread * 0.7, p.y + rnd.uniform(-1, 1) * spread, p.z + rnd.uniform(-1, 1) * spread), (s, s, s), c, G, ch=0, glow=c if c in GLOW else None)
for i in range(7):  # filet de sable sous le poitrail
    s = 8 - i * 0.6
    mk.cbox(f"Fall{i}", (rnd.uniform(-9, 9), -112 + rnd.uniform(-6, 6), 142 - i * 13), (s, s, s), "sand" if i % 2 else "sand_lt", "Torso_Grp", ch=0, glow="sand" if i % 2 else "sand_lt")
wk.run(OUT, "hourglass_stag.blend", RENDER, ANIM, "Head_Grp", {"LegFL_Grp": 0, "LegBR_Grp": 0.05, "LegFR_Grp": 0.5, "LegBL_Grp": 0.55}, ("Tail_Grp",), amp=20, spin=("Halo_Grp",), glow="sand", fx="sand")
