"""Crater-Golem (Légendaire, Volcan) : colosse de basalte, cratère de lave ouvert dans le torse, un volcan sur chaque épaule.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_crater_golem.py -- --out assets\\monsters\\crater_golem [--norender] [--noanim]
Coordonnées en pixels de la planche agrandie 2 fois ; exporté par export_monster_mesh.py.
Chaque volume = un cœur de lave (Neon) recouvert de plaques de roche (cellules de Voronoï) : la lave se voit dans les fentes.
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

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/crater_golem")
HEX = {"blk": "2f2a30", "blk_lt": "565058", "blk_dk": "1f1b20", "hot": "6a2c22", "hot_lt": "96402a", "red": "b8321a", "red_core": "8a2616", "deep": "7a2016", "void": "120c0e", "smoke": "5d565a", "smoke_lt": "7a7276"}
GLOW = {"f_yel": ("ffd23c", 1.6), "f_org": ("ff8a22", 1.2), "lava": ("f0481a", 1.0), "eye": ("ffc42a", 1.8)}
mk.setup("CraterGolem", HEX, GLOW, px_height=548, height=6.0, texel=0.06, seed=31)
mk.group("Torso_Grp", (0, 10, 150))
mk.group("Head_Grp", (0, -40, 390), "Torso_Grp")
for key, sx in (("L", 1), ("R", -1)):
    mk.group(f"Arm{key}_Grp", (190 * sx, 0, 330), "Torso_Grp")
    mk.group(f"Fist{key}_Grp", (246 * sx, -6, 170), f"Arm{key}_Grp")
    mk.group(f"Leg{key}_Grp", (112 * sx, 6, 150))


def crust(name, grp, c, r, n, seed, e=2.6, gap=1.0, puff=1.1, col="blk", top="blk_lt", core="lava", skip=None, inner=0.82):
    """Cœur lumineux + n plaques de roche irrégulières sur un superellipsoïde ; skip(point) = pas de plaque ici."""
    sx = -1 if c[0] < 0 else 1  # gauche et droite en miroir
    rnd = random.Random(seed)

    def surf(d):
        k = sum(abs(d[i]) ** e for i in range(3)) ** (-1 / e)
        return Vector((d[0] * k, d[1] * k, d[2] * k))

    def sphere(m, turn=0.0):
        for i in range(m):
            z = 1 - 2 * (i + 0.5) / m
            q, a = math.sqrt(1 - z * z), math.pi * (1 + 5**0.5) * i + turn
            yield Vector((q * math.cos(a), q * math.sin(a), z))

    def place(v, f=1.0):
        return (c[0] + sx * v.x * r[0] * f, c[1] + v.y * r[1] * f, c[2] + v.z * r[2] * f)

    if core:
        mk.hull(f"{name}Core", [place(surf(d), inner) for d in sphere(48)], core, grp, glow=core if core in GLOW else None)
    S = [surf((d + Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1))) * 0.26).normalized()) for d in sphere(n, seed)]
    cells = [[] for _ in S]
    for d in sphere(n * 26, 0.3):
        p = surf(d)
        cells[min(range(n), key=lambda i: (S[i] - p).length_squared)].append(p)
    for i, P in enumerate(cells):
        if len(P) < 5:
            continue
        m = sum(P, Vector()) / len(P)
        if skip and skip(place(m)):
            continue
        # quelques points seulement, les plus éloignés les uns des autres : gros pans de roche
        keep = [max(P, key=lambda p: (p - m).length)]
        while len(keep) < min(12, len(P)):
            keep.append(max(P, key=lambda p: min((p - q).length for q in keep)))
        h = puff * rnd.uniform(0.97, 1.07)
        out = [m + (p - m) * gap for p in keep] + [(m + (p - m) * gap * 0.55) * h for p in keep[:7]] + [(m + (p - m) * gap * 0.8) * 0.74 for p in keep[:7]]
        f = rnd.uniform(0.86, 1.14)
        mk.hull(f"{name}{i}", [place(v) for v in out], mk.shade(col, f), grp, col_top=mk.shade(top, f))


def stone(name, grp, p, s, col, seed=0, col_top=None):
    """Roche à gros pans : enveloppe de quelques points irréguliers autour d'un ellipsoïde."""
    r = random.Random(f"{name.rstrip('LR0123456789-')}{seed}")
    pts = []
    for i in range(15):
        z = 1 - 2 * (i + 0.5) / 15
        q, a = math.sqrt(1 - z * z), math.pi * (1 + 5**0.5) * i + seed
        d = Vector((q * math.cos(a), q * math.sin(a), z)) * r.uniform(1.0, 1.28)
        pts.append(tuple(p[j] + d[j] * s[j] / 2 * (-1 if j == 0 and p[0] < 0 else 1) for j in range(3)))
    mk.hull(name, pts, col, grp, col_top=col_top)


# ---------------- TORSE ET CRATÈRE ----------------
G = "Torso_Grp"
HOLE = lambda p: p[1] < -20 and abs(p[0]) < 30 + (p[2] - 150) * 0.42 and 172 < p[2] < 352  # noqa: E731
crust("Chest", G, (0, 10, 288), (176, 98, 112), 34, 5, skip=HOLE, core=None)
crust("Belly", G, (0, 14, 148), (120, 78, 40), 20, 8)
mk.hull("Back", [(x, y, z) for x, z in ((-130, 230), (130, 230), (-138, 330), (138, 330), (-90, 368), (90, 368), (-90, 200), (90, 200)) for y in (30, 76)], "lava", G, glow="lava")  # lave vue entre les plaques du dos
C = 14


def basin(x, y, z, n):
    """Lave : jaune au fond et en bas, rouge sombre vers les bords."""
    t = math.hypot(x / 128, (z - 196) / 178) + 0.16 * (cell(C, x, y, z) - 0.5)
    if n[2] > 0.5:
        t -= 0.12
    return "f_yel" if t < 0.32 else "f_org" if t < 0.56 else "lava" if t < 0.8 else "red" if t < 0.98 else "deep"


def rim(X, Y, Z):
    import numpy as np

    w = np.interp(Z, [154, 176, 220, 280, 340, 352], [16, 40, 84, 114, 110, 84])
    depth = -84 + 72 * np.sqrt(np.clip(1 - (X / (w + 8)) ** 2, 0, 1)) * np.clip((Z - 150) / 60, 0, 1)
    return (np.abs(X) < np.minimum(126, w + 22)) & (Z > 154) & (Z < 366) & (Y > np.where(np.abs(X) < w, depth, -84)) & (Y < 36)


def rim_col(x, y, z, n):
    if y < -70 and n[1] < -0.5:
        return "red" if cell(C, x, 0, z, 3) > 0.7 else "blk_dk"
    return basin(x, y, z, n)


dk.vox("Crater", G, C, (-126, -98, 154), (126, 42, 364), rim, rim_col)
rnd = random.Random(3)
for sx in (1, -1):  # lèvres de roche autour du cratère
    for i, (x, z, s) in enumerate(((130, 340, 46), (140, 296, 46), (128, 248, 48), (98, 206, 46), (58, 172, 44), (72, 368, 36))):
        stone(f"Lip{sx}{i}", G, (x * sx, -84, z), (s, 42, s + 6), "blk", i, col_top="blk_lt")
    stone(f"Peck{sx}", G, (156 * sx, -56, 322), (56, 76, 84), "blk_dk", 9, col_top="blk_lt")
mk.hull("Wedge", [(-34, -78, 172), (34, -78, 172), (-26, -40, 176), (26, -40, 176), (0, -66, 106), (0, -92, 150)], "blk_dk", G, col_top="blk")
for i in range(28):  # dos hérissé de lames de roche
    row = i // 5
    x = (i % 5 - 2) * 50 + (25 if row % 2 else 0) - 12
    z = 182 + row * 40
    y = 84 - abs(x) * 0.22
    mk.spike(f"Quill{i}", (x, y - 14, z), (x * 0.002, 0.42, 1), 104 - abs(x) * 0.16 + rnd.uniform(-8, 8), 66, "blk_dk", "blk_lt", G)
mk.spike("TailRock", (0, 66, 164), (0, 0.55, -1), 92, 62, "blk", "blk_lt", G)
mk.spike("TailRock2", (0, 80, 196), (0, 0.8, -0.8), 74, 54, "blk", "blk_lt", G)

# ---------------- VOLCANS D'ÉPAULE ----------------
for key, sx in (("L", 1), ("R", -1)):
    o = Vector((134 * sx, 6, 362))
    for j in range(7):
        a, b = j / 7 * math.tau, (j + 0.86) / 7 * math.tau
        pts = [(o.x + math.cos(t) * q, o.y + math.sin(t) * q, o.z + h) for t in (a, b) for q, h in ((50, 0), (22, 78 + 6 * (j % 2)), (12, 74), (26, 0))]
        mk.hull(f"Cone{key}{j}", pts, "blk", G, col_top="blk_lt")
    mk.hull(f"ConeCore{key}", [(o.x + math.cos(j / 8 * math.tau) * q, o.y + math.sin(j / 8 * math.tau) * q, o.z + h) for j in range(8) for q, h in ((42, 0), (17, 80))], "f_org", G, glow="f_org")
    for j, (dx, dy, l) in enumerate(((-6, -30, 40), (14, -26, 26), (22, 18, 34), (-14, 28, 30))):  # coulées
        mk.cbox(f"Drip{key}{j}", (o.x + dx * sx, o.y + dy, o.z + 82 - l / 2 - 8), (9, 9, l), "f_yel", G, ch=0, glow="f_yel", rot=(-math.copysign(16, -dy), 0, 0))
    for j, (dx, dy, dz, s) in enumerate(((0, 0, 98, 26), (-14, 4, 116, 32), (12, -4, 122, 36), (30, 2, 132, 26), (-26, 0, 132, 24), (2, 2, 142, 32))):
        mk.cbox(f"Smoke{key}{j}", (o.x + dx * sx, o.y + dy, o.z + dz), (s, s, s * 0.8), "smoke", G, ch=4, col_top="smoke_lt")

# ---------------- TÊTE ----------------
G = "Head_Grp"
c = 11


def face(x, y, z, n):
    if z < 396 and n[1] < -0.5:
        return "red" if cell(c, x, y, z) > 0.45 else "deep"
    r = cell(c, x, y, z, 1)
    return "blk_lt" if r > 0.74 else "blk_dk" if r < 0.24 else "blk"


skull = dk.union(dk.box(-55, 55, -96, 12, 407, 484), dk.box(-44, 44, -88, 6, 385, 497), dk.box(-44, 44, -122, -60, 396, 440), dk.box(-66, 66, -70, -10, 418, 473), dk.box(-55, 55, -78, 0, 352, 396))
dk.vox("Skull", G, c, (-77, -132, 352), (77, 22, 506), skull, face)
mk.cbox("BrowBar", (0, -100, 474), (112, 26, 18), "blk_dk", G, ch=0, col_top="blk_lt")
mk.cbox("Muzzle", (0, -124, 434), (66, 14, 18), "blk", G, ch=0, col_top="blk_lt")
mk.cbox("Mouth", (0, -123, 405), (66, 6, 12), "void", G, ch=0)
for sx in (1, -1):
    mk.cbox(f"Eye{sx}", (32 * sx, -98, 457), (28, 8, 13), "eye", G, ch=0, glow="eye", rot=(0, 10 * sx, 0))
    mk.cbox(f"Nos{sx}", (14 * sx, -131, 430), (11, 4, 9), "void", G, ch=0)
    for i, x in enumerate((9, 27)):
        mk.cbox(f"Tooth{sx}{i}", (x * sx, -127, 408), (10, 6, 10), "blk_lt", G, ch=0)
    for i, (x, z, s) in enumerate(((64, 478, 32), (80, 492, 30), (88, 512, 26), (82, 530, 20), (72, 542, 13))):  # cornes de taureau
        mk.cbox(f"Horn{sx}{i}", (x * sx, -36, z), (s, s, s), "blk", G, ch=2, col_top="blk_lt")
    stone(f"Neck{sx}", G, (58 * sx, -30, 384), (46, 66, 56), "blk", 2, col_top="blk_lt")

# ---------------- BRAS, POINGS, JAMBES ----------------
for key, sx in (("L", 1), ("R", -1)):
    g = f"Arm{key}_Grp"
    crust(f"Shoulder{key}", g, (214 * sx, 0, 330), (70, 82, 62), 11, 12, core="red_core")
    stone(f"Spur{key}", g, (244 * sx, 4, 384), (42, 48, 60), "blk", 5, col_top="blk_lt")
    crust(f"Upper{key}", g, (232 * sx, 0, 236), (58, 64, 74), 14, 17)
    for i, (z, l) in enumerate(((286, 48), (236, 44), (200, 36))):  # lames sur le côté du bras
        mk.spike(f"Blade{key}{i}", (262 * sx, 10, z), (0.62 * sx, 0.3, 0.9), l + 14, 40, "blk", "blk_lt", g)
    g = f"Fist{key}_Grp"
    crust(f"Wrist{key}", g, (236 * sx, -6, 152), (62, 66, 48), 12, 23, col="blk", top="hot", core="lava")
    crust(f"Hand{key}", g, (232 * sx, -14, 98), (58, 62, 46), 12, 29, col="hot", top="hot_lt", core="f_org")
    for i in range(4):  # doigts repliés, chauffés au rouge
        mk.cbox(f"Finger{key}{i}", (232 * sx + (i - 1.5) * 27, -64, 80), (24, 38, 50), "hot", g, ch=4, col_top="hot_lt", rot=(8, 0, 0))
    mk.cbox(f"Thumb{key}", (174 * sx, -46, 92), (24, 40, 30), "hot", g, ch=4, col_top="hot_lt")
    g = f"Leg{key}_Grp"
    crust(f"Thigh{key}", g, (106 * sx, 4, 120), (74, 76, 56), 14, 37)
    crust(f"Shin{key}", g, (110 * sx, 4, 58), (68, 68, 42), 13, 41)
    for i in range(4):
        stone(f"Toe{key}{i}", g, (110 * sx + (i - 1.5) * 40, -62 + 12 * abs(i - 1.5), 19), (44, 62, 44), "blk_dk", i, col_top="blk_lt")
    for i in range(3):
        stone(f"Heel{key}{i}", g, (110 * sx + (i - 1) * 50, 34, 18), (48, 74, 38), "blk_dk", 7 + i, col_top="blk")

# Tête agrandie autour du cou, comme sur la planche.
dk.bend([o for o in vk.mesh_objects() if o.parent and o.parent.name == "Head_Grp"], lambda p: (p[0] * 1.2, (p[1] + 40) * 1.12 - 46, 380 + (p[2] - 380) * 1.1))
# Carrure élargie (hors tête) : sur la planche, il est plus large que haut.
dk.bend([o for o in vk.mesh_objects() if o.parent and o.parent.name != "Head_Grp"], lambda p: (p[0] * 1.07, p[1], p[2]))
wk.run(OUT, "crater_golem.blend", RENDER, ANIM, "Head_Grp", {"LegL_Grp": 0, "LegR_Grp": 0.5, "ArmR_Grp": 0.05, "ArmL_Grp": 0.55}, amp=16, glow="f_yel", fx="f_org")
