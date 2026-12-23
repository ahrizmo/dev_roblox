"""Frost-Pangolin (Peu commun, Montagnes glacées) : pangolin cuirassé d'écailles de glace taillées).

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_frost_pangolin.py -- --out assets\\monsters\\frost_pangolin [--norender] [--noanim]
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

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/frost_pangolin")
HEX = {"s0": "86c9da", "s1": "9cd6e3", "s2": "b4e3ec", "edge": "eafcfd", "core": "4f8fae", "skin": "7f9fc4", "skin_lt": "a4bcd8", "skin_dk": "5c7ba4", "leg": "5f86b2", "leg_lt": "7ea3c9", "leg_dk": "456a94", "pale": "c6d8e6", "claw": "ab9a90", "claw_lt": "cdbfb4",
       "blk": "17151c", "belly": "8fa9c6"}
GLOW = {"amber": ("ffa526", 1.2), "glint": ("ffffff", 0.9), "frost": ("cdf6ff", 1.0)}
mk.setup("FrostPangolin", HEX, GLOW, px_height=372, height=3.0, texel=0.05, seed=62, grain=0.15)
mk.group("Torso_Grp", (0, 20, 150))
mk.group("Head_Grp", (0, -128, 170))
for key, x, y in (("FL", 88, -98), ("FR", -88, -98), ("BL", 88, 88), ("BR", -88, 88)):
    mk.group(f"Leg{key}_Grp", (x, y, 110))
mk.group("Tail0_Grp", (0, 178, 140))
mk.group("Tail1_Grp", (0, 246, 92), "Tail0_Grp")
mk.group("Tail2_Grp", (0, 304, 56), "Tail1_Grp")
# axe du corps, de la nuque à la queue : (y, z, demi-largeur, demi-hauteur)
AX = [(-172, 176, 74, 56), (-120, 190, 104, 88), (-50, 200, 124, 112), (30, 196, 128, 120), (110, 172, 118, 104), (178, 136, 88, 78), (246, 90, 54, 48), (304, 56, 32, 29), (350, 34, 10, 10)]


def axis(t):
    """Point de l'axe à l'avancement t (0..1) : (y, z, demi-largeur, demi-hauteur)."""
    f = t * (len(AX) - 1)
    i = min(int(f), len(AX) - 2)
    return [a + (b - a) * (f - i) for a, b in zip(AX[i], AX[i + 1])]


def skin_pt(t, a):
    """Surface du corps ; a = angle autour de l'axe, 0 = dessus. Renvoie point et normale."""
    y, z, w, h = axis(t)
    y2, z2, *_ = axis(min(1, t + 0.02))
    y1, z1, *_ = axis(max(0, t - 0.02))
    d = Vector((0, y2 - y1, z2 - z1)).normalized()
    up = Vector((1, 0, 0)).cross(d)
    if up.z < 0:
        up = -up
    n = Vector((math.sin(a) * h, 0, 0)) + up * math.cos(a) * w
    return Vector((0, y, z)) + Vector((math.sin(a) * w, 0, 0)) + up * math.cos(a) * h, n.normalized(), d


def grp_at(t):
    y = axis(t)[0]
    return "Torso_Grp" if y < 176 else "Tail0_Grp" if y < 244 else "Tail1_Grp" if y < 302 else "Tail2_Grp"


# ---------------- PEAU SOUS LES ÉCAILLES ----------------
def body_col(i, j):
    return "belly" if 4 <= j <= 7 else "core"


for name, g, a, b in (("Trunk", "Torso_Grp", 0.0, 0.62), ("TailA", "Tail0_Grp", 0.6, 0.75), ("TailB", "Tail1_Grp", 0.74, 0.875), ("TailC", "Tail2_Grp", 0.87, 1.0)):
    m = 7 if name == "Trunk" else 3
    mk.loft(name, [[tuple(skin_pt(a + (b - a) * i / m, (j + 0.5) / 12 * math.tau)[0]) for j in range(12)] for i in range(m + 1)], body_col, g, facet=0.04)

# ---------------- ÉCAILLES ----------------
ROWS = [(0.02, 5, 40, 46, 0.9, 0.62), (0.08, 6, 44, 58, 1.1, 0.62), (0.15, 7, 50, 76, 1.35, 0.6), (0.23, 7, 60, 96, 1.55, 0.55), (0.315, 7, 68, 104, 1.6, 0.44), (0.40, 7, 70, 104, 1.6, 0.36), (0.48, 7, 68, 98, 1.55, 0.3), (0.555, 7, 62, 88, 1.5, 0.28),
        (0.625, 7, 52, 72, 1.5, 0.26), (0.69, 6, 44, 60, 1.6, 0.26), (0.75, 5, 38, 52, 1.6, 0.26), (0.81, 5, 31, 44, 1.6, 0.26), (0.87, 4, 25, 36, 1.55, 0.26), (0.93, 3, 19, 32, 1.4, 0.24)]
for r, (t, m, w, L, spread, lift) in enumerate(ROWS):
    for j in range(m if r % 2 == 0 else m + 1):
        k = m if r % 2 == 0 else m + 1
        a = 0 if k == 1 else (j / (k - 1) - 0.5) * 2 * spread * (1.0 if r % 2 == 0 else 1.08)
        p, n, d = skin_pt(t, a)
        # vers l'arrière, soulevées du dos ; les flancs tombent un peu
        dr = d + n * lift + Vector((0, 0, -0.35 * abs(math.sin(a))))
        c = ("s0", "s1", "s2")[int(noise(r, abs(j - (k - 1) / 2) * 2, 3) * 2.99)]
        fk.plate(f"Sc{r}_{j}", grp_at(t), p - n * 2, dr, n - d * lift, L * (1.0 if abs(a) < 1.2 else 0.86), w * 1.22, c, "edge", th=11 if w > 40 else 7, rim=0.15, ridge=0.5)

# ---------------- TÊTE ----------------
G = "Head_Grp"
SK = [(-150, 100, 206, 88), (-196, 92, 196, 90), (-240, 74, 166, 70), (-290, 52, 116, 45), (-322, 48, 88, 34)]  # y, bas, haut, demi-largeur
rings = []
for y, z0, z1, w in SK:
    zz = z0 + (z1 - z0) * 0.62
    rings.append([(-w * 0.62, y, z0), (w * 0.62, y, z0), (w, y, z0 + (z1 - z0) * 0.3), (w * 0.94, y, zz), (w * 0.5, y, z1), (-w * 0.5, y, z1), (-w * 0.94, y, zz), (-w, y, z0 + (z1 - z0) * 0.3)])
mk.loft("Skull", rings, lambda i, j: "pale" if j in (0, 1) else "skin_lt" if j in (2, 7) else "skin" if i < 3 else "skin_lt", G, facet=0.05)
mk.hull("Bridge", [(x, y, z) for x, y, z in ((-26, -200, 200), (26, -200, 200), (-22, -300, 116), (22, -300, 116), (-26, -200, 180), (26, -200, 180), (-20, -304, 100), (20, -304, 100))], "s1", G, col_top="s2")
for sx in (1, -1):
    mk.cbox(f"Nos{sx}", (17 * sx, -323, 66), (9, 6, 12), "blk", G, ch=2)
    mk.hull(f"Brow{sx}", [(x * sx, y, z) for x, y, z in ((26, -244, 170), (30, -232, 186), (92, -206, 206), (88, -190, 212), (28, -248, 156), (92, -216, 188), (60, -190, 208))], "s1", G, col_top="s2")
    # œil : amande d'ambre bordée de noir, sur le côté de la tête
    N, U = Vector((0.86 * sx, -0.5, 0.1)).normalized(), Vector((-0.5 * sx, -0.86, 0)).normalized()
    c = Vector((76 * sx, -224, 143))
    W = N.cross(U)
    W = W if W.z > 0 else -W
    for nm, s, off, colr in (("E", 1.0, 3, "blk"), ("I", 0.72, 6, "amber")):
        pts = [(-25, 13), (-4, 24), (20, 6), (22, -12), (6, -20), (-16, -16)]
        mk.hull(f"Eye{nm}{sx}", [tuple(c + U * (u * s) + W * (v * s) + N * h) for u, v in pts for h in (off - 6, off)], colr, G, glow=colr if colr in GLOW else None)
    mk.hull(f"Pup{sx}", [tuple(c + U * (u + 5) + W * v + N * h) for u, v in ((-13, 13), (7, 15), (10, -11), (-8, -14)) for h in (4, 8.4)], "blk", G)
    mk.hull(f"Gl{sx}", [tuple(c + U * (u - 1) + W * (v + 7) + N * h) for u, v in ((-4, 4), (4, 4), (4, -4), (-4, -4)) for h in (6, 10)], "glint", G, glow="glint")
    fk.plate(f"Ear{sx}", G, (78 * sx, -158, 190), (0.72 * sx, 0.35, 0.36), (0.1 * sx, -0.8, 0.5), 66, 50, "skin", "s2", th=16, wide=0.45, base=0.9)
for r, (y, z, m, w) in enumerate(((-250, 158, 1, 24), (-226, 176, 2, 28), (-200, 196, 3, 34), (-172, 208, 4, 40), (-150, 212, 5, 40))):  # petites écailles du front
    for j in range(m):
        u = j - (m - 1) / 2
        fk.plate(f"Fr{r}{j}", G, (u * w * 0.95, y + abs(u) * 5, z - abs(u) * 7), (u * 0.2, 0.7, 1.05), (u * 0.3, -0.75, 0.6), 40 + r * 9, w * 1.25, ("s2", "s1", "s0")[(r + j) % 3], "edge", th=8, ridge=0.5)

# ---------------- PATTES ----------------
for key, sx in (("L", 1), ("R", -1)):
    for bk, y in (("F", -98), ("B", 88)):
        G = f"Leg{bk}{key}_Grp"
        cx = 90 * sx
        mk.hull(f"Shank{bk}{key}", [(cx + x * w, y + q * l, z) for x in (-1, 1) for q in (-1, 1) for w, l, z in ((40, 46, 0), (43, 48, 26), (38, 42, 80), (32, 40, 140))], "leg_dk", G, col_top="leg_lt")
        wk.toes(f"Toe{bk}{key}", G, cx, y - 52, 4, (20, 26, 28), 22, "claw", "claw_lt", ch=6)
        for r, (z, m, L) in enumerate(((176, 3, 62), (142, 4, 56), (108, 3, 54), (78, 2, 48))):  # manchon d'écailles
            for j in range(m):
                a = (j - (m - 1) / 2) * 0.62 + (0.75 if bk == "F" else 0.95)
                n = Vector((math.sin(a) * sx, -math.cos(a), 0.12))
                p = Vector((cx, y, z)) + Vector((n.x * (50 - r * 2), n.y * (54 - r * 2), 0))
                fk.plate(f"Ls{bk}{key}{r}{j}", G, p, (n.x * 0.25, n.y * 0.25, -1), n + Vector((0, 0, 0.2)), L, 46, ("s1", "s0", "s2")[(r + j) % 3], "edge", th=9, ridge=0.5)
wk.run(OUT, "frost_pangolin.blend", RENDER, ANIM, "Head_Grp", fk.LEGS, ("Tail0_Grp", "Tail1_Grp", "Tail2_Grp"), amp=18, glow="amber", fx="frost")
