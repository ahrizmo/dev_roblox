"""Glacier-Mammoth (Légendaire, Montagnes glacées) : mammouth de glace, un massif rocheux enneigé sur le dos, défenses fendues de lumière.
Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_glacier_mammoth.py -- --out assets\\monsters\\glacier_mammoth [--norender] [--noanim]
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

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/glacier_mammoth")
HEX = {"fur": "dfe3ee", "fur_lt": "eaedf6", "fur_dk": "d0d6e4", "b": "a9cbe6", "b_lt": "c4def0", "b_dk": "86aed0", "shade": "8f9db8", "blk": "1c1d28", "ear": "6f86a8", "ear_dk": "546a8c", "cry": "8ad2f0", "cry_lt": "e2f8ff", "cry_dk": "56aedd"}
HEX = {"sn": "e8eef5", "sn_lt": "f8fbff", "sn_dk": "c6d6e4", "b": "a6c6da", "b_lt": "c3dcea", "b_dk": "7fa6bf", "rock": "5b6f82", "rock_lt": "7d93a6", "rock_dk": "43546a", "ivory": "cbbfb4", "ivory_lt": "e3d9ce", "toe": "a79c98", "toe_lt": "c9c0ba", "ear": "46546c", "line": "5f8199"}
GLOW = {"vein": ("35e6ee", 1.5)}
mk.setup("GlacierMammoth", HEX, GLOW, px_height=506, height=4.0, texel=0.05, seed=33, grain=0.35)
C = 12
mk.group("Torso_Grp", (0, 40, 220))
mk.group("Head_Grp", (0, -150, 330))
mk.group("Trunk_Grp", (0, -262, 262), "Head_Grp")
for key, x, y, z in (("FL", 84, -90, 170), ("FR", -84, -90, 170), ("BL", 84, 166, 170), ("BR", -84, 166, 170)):
    mk.group(f"Leg{key}_Grp", (x, y, z))
mk.group("Tail_Grp", (0, 232, 226))
rnd = random.Random(9)


def ice(x, y, z, n):
    """Peau de glace, plus bleue vers le bas."""
    t = z / 170 + (cell(24, x, y, z) - 0.5) * 0.5
    r = cell(C, x, y, z)
    return "b_dk" if t < 0.1 else "b" if t < 0.55 else "b_lt" if t < 1 or r > 0.6 else "sn_dk"


def lock(name, grp, p, w, h, yaw, col, tip, d=30, tilt=0, sym=False):
    """Grosse mèche taillée : plaque qui finit en pointe ; yaw = direction de sa face (0 = devant)."""
    e = noise(*p, w) * 0.3 - 0.15
    pts = [(x * w * k, y * d / 2, z) for x in (-1, 1) for y in (-1, 1) for k, z in ((0.3, 8), (0.5, -h * 0.34))] + [(e * w - 5, 0, -h), (e * w + 5, 0, -h)]
    mk.hull(name, pts, tip, grp, col_top=col, at=p, rot=(tilt, 0, yaw), sym=sym)


def crack(name, grp, pts, r=3.4):
    mk.tube(name, pts, [r, r, r * 0.6] if len(pts) == 3 else r, "vein", grp, sides=4, sub=1, smooth=False, glow="vein")


G = "Torso_Grp"
dk.vox("Trunk", G, C, (-130, -160, 130), (130, 250, 400), dk.union(dk.box(-96, 96, -150, 232, 150, 330), dk.box(-104, 104, -144, 60, 170, 372)), lambda x, y, z, n: "b_dk" if n[2] < -0.5 else ice(x, y, z + 60, n))
mk.cbox("TopF", (0, -46, 384), (214, 206, 30), "sn", G, ch=8, col_top="sn_lt")
mk.cbox("TopB", (0, 146, 342), (206, 186, 30), "sn", G, ch=8, col_top="sn_lt")
# trois rangs de mèches, du bas vers le haut, tout autour du corps
ROWS = ((222, 112, -8), (272, 104, 4), (322, 104, 14), (372, 104, 24))
for r, (z, h, out) in enumerate(ROWS):
    for i in range(8):
        y = -128 + i * 47 + (r % 2) * 23
        zz = z - (34 if y > 70 and r == 3 else 0) - 10 * noise(i, r)
        for sx in (1, -1):
            lock(f"Fur{r}{i}{sx}", G, ((103 + out + 7 * ((i + r) % 2)) * sx, y, zz), 50, h * (0.85 + 0.4 * noise(i, r, sx)), 90 * sx, "sn_lt" if (i + r) % 2 else "sn", "b", tilt=-9)
    for i in range(4):
        x = (i - 1.5) * 52 + (r % 2) * 14 - 7
        lock(f"FurB{r}{i}", G, (x, 236 + out * 0.6, z - (30 if r == 3 else 0)), 56, h * (0.85 + 0.35 * noise(i, r, 8)), 180, "sn_lt" if (i + r) % 2 else "sn", "b", tilt=-9)
        lock(f"FurF{r}{i}", G, (x, -156 - out * 0.4, z), 56, h * 0.95, 0, "sn" if (i + r) % 2 else "sn_lt", "b_lt" if r else "b", tilt=-7)
for i, sx in enumerate((1, -1)):
    crack(f"FC{sx}", G, [(140 * sx, 150, 300), (138 * sx, 168, 270), (130 * sx, 160, 240)])
    crack(f"FD{sx}", G, [(138 * sx, 168, 270), (134 * sx, 194, 256)], 2.6)
    crack(f"FE{sx}", G, [(146 * sx, -30, 330), (148 * sx, -14, 298), (138 * sx, -34, 268)])


# ---------------- MASSIF ROCHEUX DU DOS ----------------
def peak(name, x, y, z, r, h, ry=None):
    """Roc à pans surmonté d'une calotte de neige qui suit ses arêtes."""
    ry = ry or r
    n = 7
    a0 = noise(x, y) * 6
    k = [(0.86 + 0.28 * noise(i, x, y)) for i in range(n)]
    ring = lambda s, zz: [(x + math.cos(a0 + i / n * math.tau) * r * s * k[i], y + math.sin(a0 + i / n * math.tau) * ry * s * k[i], zz) for i in range(n)]  # noqa: E731
    mk.loft(name, [ring(1, z), ring(0.78, z + h * 0.4), ring(0.3, z + h * 0.88)], lambda i, j: ("rock_dk", "rock", "rock_lt")[i], G, facet=0.14)
    zig = [z + h * (0.36 if i % 2 else 0.6) for i in range(n)]
    f = lambda i, s, zz: 1.06 * (1 - (zz - z) / h * 0.72) * s  # noqa: E731
    low = [(x + math.cos(a0 + i / n * math.tau) * r * f(i, 1, q) * k[i], y + math.sin(a0 + i / n * math.tau) * ry * f(i, 1, q) * k[i], q) for i, q in enumerate(zig)]
    mk.loft(name + "S", [low, ring(0.5, z + h * 0.76), ring(0.1, z + h)], lambda i, j: ("sn_dk", "sn", "sn_lt")[i], G, facet=0.03)


for i, q in enumerate(((0, -40, 384, 92, 142, 84), (-60, 14, 372, 60, 102), (62, 4, 372, 60, 96), (30, 74, 350, 62, 94), (-34, 98, 346, 58, 74), (62, 110, 346, 42, 48), (-70, -96, 384, 42, 44), (72, -92, 384, 40, 42), (4, 140, 344, 48, 40), (-76, 150, 344, 34, 28))):
    peak(f"Rock{i}", *q)
for i, pts in enumerate(([(66, -72, 398), (56, -78, 424), (62, -58, 446)], [(100, -20, 392), (92, 8, 412), (94, 30, 396)], [(-98, -4, 392), (-88, 20, 414), (-92, 44, 392)], [(70, 78, 366), (60, 96, 386), (72, 112, 398)], [(-60, 116, 362), (-68, 100, 386), (-56, 84, 402)], [(-40, -106, 402), (-22, -112, 428), (-32, -92, 452)])):
    crack(f"RC{i}", G, pts, 4)

# ---------------- PATTES ----------------
for key, sx in (("L", 1), ("R", -1)):
    for bk, y in (("F", -92), ("B", 168)):
        g = f"Leg{bk}{key}_Grp"
        cx = 84 * sx
        dk.vox(f"Leg{bk}{key}", g, C, (cx - 72, y - 80, 0), (cx + 72, y + 80, 200), dk.union(dk.box(cx - 46, cx + 46, y - 50, y + 50, 0, 200), dk.box(cx - 54, cx + 54, y - 58, y + 56, 0, 50)), ice)
        wk.toes(f"Toe{bk}{key}", g, cx, y - 62, 4, (22, 22, 28), 25, "toe", "toe_lt")
        for i in range(3):  # fourrure du haut de la patte
            lock(f"LgF{bk}{key}{i}", g, (cx + (i - 1) * 32, y - 54, 176), 38, 70 + 22 * noise(i, sx, y), 0, "sn", "b_lt", 22, -3)
            lock(f"LgS{bk}{key}{i}", g, (cx + 52 * sx, y + (i - 1) * 34, 176), 40, 66 + 26 * noise(i, sx, y, 2), 90 * sx, "sn", "b", 22, -8)
        crack(f"LC{bk}{key}", g, [(cx + 55 * sx, y - 30, 94), (cx + 56 * sx, y - 8, 66), (cx + 57 * sx, y - 22, 30)])
        crack(f"LD{bk}{key}", g, [(cx + 56 * sx, y - 8, 66), (cx + 56 * sx, y + 22, 78)], 2.8)
        crack(f"LE{bk}{key}", g, [(cx + 20 * sx, y - 58, 86), (cx + 4 * sx, y - 60, 62), (cx + 16 * sx, y - 62, 40)])

# ---------------- TÊTE ----------------
G = "Head_Grp"
skull = dk.union(dk.box(-78, 78, -250, -120, 250, 404), dk.box(-62, 62, -262, -130, 244, 350), dk.box(-56, 56, -236, -130, 396, 428), dk.box(-44, 44, -278, -230, 226, 330))
dk.vox("Skull", G, C, (-90, -290, 210), (90, -100, 440), skull, lambda x, y, z, n: "sn_lt" if n[2] > 0.5 else ice(x, y, z - 90, n) if z < 330 else "sn")
for r, (z, y, n, w, h) in enumerate(((356, -258, 3, 50, 62), (392, -250, 4, 48, 66), (430, -232, 3, 48, 66))):  # frange du front
    for i in range(n):
        u = i - (n - 1) / 2
        lock(f"Fr{r}{i}", G, (u * w * 0.94, y + abs(u) * 6, z), w, h * (1.15 if abs(u) < 0.6 else 0.9), 10 * u, "sn_lt" if (i + r) % 2 else "sn", "b", 26, -10)
mk.cbox("Cap", (0, -178, 434), (112, 104, 26), "sn", G, ch=8, col_top="sn_lt", taper=(0.8, 0.8))
for sx in (1, -1):
    mk.cbox(f"Sock{sx}", (56 * sx, -262, 318), (54, 16, 34), "ear", G, ch=2, rot=(0, 16 * sx, 0))
    mk.cbox(f"Eye{sx}", (55 * sx, -271, 316), (34, 8, 20), "vein", G, ch=3, glow="vein", rot=(0, 16 * sx, 0))
    mk.cbox(f"Pup{sx}", (52 * sx, -276, 316), (9, 4, 16), "ear", G, ch=0)
    mk.cbox(f"EyeS{sx}", (80 * sx, -240, 318), (6, 26, 16), "vein", G, ch=0, glow="vein")
    mk.cbox(f"Brow{sx}", (58 * sx, -268, 340), (70, 28, 20), "sn", G, ch=4, col_top="sn_lt", rot=(0, -16 * sx, 0))
    for i, (y, z, h) in enumerate(((-226, 372, 60), (-184, 380, 80), (-146, 372, 96), (-212, 296, 74), (-168, 290, 92))):
        lock(f"Chk{sx}{i}", G, (80 * sx, y, z), 48, h, 90 * sx, "sn_lt" if i % 2 else "sn", "b" if i < 3 else "b_dk", 24, -10)
    # oreille : pavillon sombre sous une bordure de neige
    mk.hull(f"Ear{sx}", [(x * sx, y, z) for x, z in ((84, 372), (132, 366), (146, 336), (134, 296), (108, 284), (84, 310)) for y in (-172, -146)], "sn_dk", G, col_top="sn_lt")
    mk.hull(f"EarI{sx}", [(x * sx, y, z) for x, z in ((90, 354), (122, 350), (132, 332), (122, 304), (106, 296), (90, 316)) for y in (-178, -168)], "ear", G)
    # défenses : base d'ivoire, courbe de glace veinée
    A = [(58, -262, 262), (76, -292, 196), (112, -330, 134), (156, -366, 122), (176, -392, 168), (168, -396, 224), (146, -384, 290)]
    P = mk.spline([(x * sx, y, z) for x, y, z in A], 4)
    mk.tube(f"TuskA{sx}", [tuple(p) for p in P[:9]], [25, 26, 27], "ivory_lt", G, sides=6, sub=1, col2="ivory", smooth=False)
    mk.tube(f"TuskB{sx}", [tuple(p) for p in P[7:]], [30, 31, 29, 24, 17, 4], "b", G, sides=6, sub=1, col2="sn_lt", smooth=False)
    for i in range(7):  # veines lumineuses en zigzag sur la glace
        j = 8 + i * 2
        a, b = P[j], P[min(j + 2, len(P) - 1)]
        rad = 29 - i * 2.3
        s = 1 if i % 2 else -1
        crack(f"TV{sx}{i}", G, [(a.x + rad * 0.7 * sx * s, a.y - rad * 0.75, a.z), ((a.x + b.x) / 2, (a.y + b.y) / 2 - rad * 1.02, (a.z + b.z) / 2), (b.x - rad * 0.6 * sx * s, b.y - rad * 0.75, b.z)], 3.2)
        crack(f"TW{sx}{i}", G, [(a.x + rad * 0.98 * sx, a.y, a.z + 6 * s), (b.x + rad * 0.92 * sx, b.y + 6 * s, b.z)], 3)

# ---------------- TROMPE ----------------
G = "Trunk_Grp"
Q = [(0, -266, 280), (0, -284, 210), (0, -286, 140), (0, -278, 72), (0, -292, 30), (0, -326, 16), (0, -348, 34)]
dk.pipe("Trk", G, Q, [(44, 34), (38, 32), (33, 29), (27, 25), (22, 20), (17, 15), (11, 10)], lambda s, a, p, n: "line" if s % 34 < 7 else "sn_dk" if n.y < -0.5 and s < 60 else "b" if noise(s // 9, a * 3) > 0.35 else "b_lt", px=8, sub=4)
for i, (z, y, s) in enumerate(((236, -315, 1), (190, -318, -1), (132, -316, 1), (92, -308, -1))):
    crack(f"TK{i}", G, [(26 * s, y + 6, z + 16), (6 * s, y - 2, z), (18 * s, y + 3, z - 18)], 3)

# ---------------- QUEUE ----------------
mk.tube("TailA", [(0, 226, 236), (0, 262, 214), (0, 280, 164), (0, 286, 130)], [15, 13, 11, 10], "sn", "Tail_Grp", sides=5, col2="b_lt", smooth=False)
mk.hull("Tuft", [(x * 20, 286 + y * 18, z) for x in (-1, 1) for y in (-1, 1) for z in (120, 84)] + [(0, 292, 146), (0, 296, 50)], "b_lt", "Tail_Grp", col_top="sn_lt")
wk.run(OUT, "glacier_mammoth.blend", RENDER, ANIM, "Head_Grp", {"LegFL_Grp": 0, "LegBR_Grp": 0.05, "LegFR_Grp": 0.5, "LegBL_Grp": 0.55}, ("Tail_Grp",), amp=13, sway=(("Trunk_Grp", 7, 0, 1),), glow="vein", fx="vein")
