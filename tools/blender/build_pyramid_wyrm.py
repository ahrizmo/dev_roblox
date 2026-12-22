"""Pyramid-Wyrm (Secret) : ver des sables bâti en blocs de temple, gueule béante, pyramidion d'or flottant, tourbillons de sable.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_pyramid_wyrm.py -- --out assets\\monsters\\pyramid_wyrm [--norender] [--noanim]
Coordonnées en pixels de la planche agrandie 2 fois (mesh_kit, desert_kit) ; exporté par export_monster_mesh.py.
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import desert_kit as dk  # noqa: E402
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
from desert_kit import cell, noise, prism  # noqa: E402
from mathutils import Vector  # noqa: E402
from voxel_kit import k  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/pyramid_wyrm")

HEX = {
    "stone": "c8a06c", "stone_lt": "dfbd8c", "stone_dk": "a67f54", "stone_dp": "6e5238", "maw": "5a2a26", "maw_dk": "2c1213", "maw_dp": "0c0506", "tongue": "8a4238", "tongue_lt": "a65448", "tooth": "ece2d4", "tooth_dk": "c9b9a6",
    "gold": "d9a437", "gold_lt": "f2ca60", "gold_dk": "a97a26", "sand": "e0b676", "sand_lt": "f2d59c", "sand_dk": "c2955a", "teal": "45b79c", "grey": "b8b0ac",
}
GLOW = {"rune": ("35e6bc", 1.2), "cap": ("ffc23a", 1.3), "beam": ("fff2b0", 2.4), "fx_sand": ("ffe09a", 0.7)}
mk.setup("PyramidWyrm", HEX, GLOW, px_height=530, height=5.0, texel=0.07, seed=47)
rnd = random.Random(30)
C = 12
mk.group("Torso_Grp", (0, 20, 60))
mk.group("Head_Grp", (0, 10, 170))
mk.group("Cap_Grp", (0, -40, 490), "Head_Grp")
SEG = [("Seg0", 160, 96, 132, 128, 118), ("Seg1", 270, 78, 80, 104, 84), ("Seg2", 356, 62, 74, 82, 70)]  # nom, y, demi-largeur, profondeur, hauteur, base du pyramidion
mk.group("Seg0_Grp", (0, 90, 40))
mk.group("Seg1_Grp", (0, 226, 40), "Seg0_Grp")
mk.group("Seg2_Grp", (0, 314, 40), "Seg1_Grp")
mk.group("Tip_Grp", (0, 396, 40), "Seg2_Grp")
mk.group("Storm_Grp", (0, 0, 250))
mk.group("Shard_Grp", (0, 0, 251))
mk.group("Sand_Grp", (0, 0, 0))


def stone(x, y, z, n):
    r = cell(12, x, y, z)
    if n[2] < -0.5:
        return "stone_dp"
    if math.floor(z / 12) % 4 == 0 and n[2] == 0:  # joints des assises
        return "stone_dk" if r > 0.3 else "stone_dp"
    return "stone_lt" if r > 0.8 or n[2] > 0.5 else "stone_dk" if r < 0.12 else "stone"


# ---------------- GORGE EN ASSISES ----------------
G = "Torso_Grp"
for i, (hw, y0, y1, z0, z1) in enumerate(((66, -84, 40, 6, 36), (84, -98, 60, 30, 66), (98, -108, 74, 60, 100), (110, -112, 84, 94, 140))):
    dk.vox(f"Throat{i}", G, C, (-120, -120, z0), (120, 96, z1), dk.union(dk.box(-hw, hw, y0 + 24, y1, z0 - 1, z1 + 9), dk.box(-hw + 26, hw - 26, y0, y1, z0 - 1, z1 + 9)), stone)
for z, h, w in ((38, 30, 7), (82, 26, 7), (118, 22, 7)):
    mk.cbox(f"Slit{z}", (0, -110 if z > 60 else -98, z), (w, 14, h), "rune", G, ch=0, glow="rune")
# grande dalle gravée inclinée, de la nuque au sol
A = 42
U, V, N = Vector((1, 0, 0)), Vector((0, math.cos(math.radians(A)), math.sin(math.radians(A)))), Vector((0, -math.sin(math.radians(A)), math.cos(math.radians(A))))
mk.cbox("Slab", (0, 40, 128), (252, 268, 74), "stone_dk", G, rot=(A, 0, 0), ch=10, col_top="stone")
mk.cbox("SlabIn", (0, 58, 116), (230, 280, 74), "stone_dp", G, rot=(A, 0, 0), ch=10, col_top="stone_dk")
for sx in (1, -1):
    for i in range(6):
        p = Vector((0, 40, 128)) + V * (-104 + i * 41)
        dk.glyph(f"SlabG{sx}{i}", G, p + Vector((sx * 126, 0, 0)), V * sx, N, (sx, 0, 0), 8.6, "rune" if i % 3 == 1 else "teal", i + (sx > 0), thick=4)
    # contreforts en marches
    for i, (x, y, w, d, h) in enumerate(((118, -20, 40, 60, 96), (132, 34, 44, 70, 120), (142, -4, 34, 60, 60), (128, 88, 44, 56, 96))):
        dk.vox(f"But{sx}{i}", G, C, (sx * x - w / 2, y - d / 2, 0), (sx * x + w / 2, y + d / 2, h), dk.box(-999, 999, -999, 999, -1, 999), stone)
    dk.glyph(f"ButG{sx}", G, (sx * 156, 34, 84), (0, sx, 0), (0, 0, 1), (sx, 0, 0), 10, "rune", 3, thick=4)
    dk.glyph(f"ButF{sx}", G, (sx * 132, -52, 66), (1, 0, 0), (0, 0, 1), (0, -1, 0), 7, "rune", 5, thick=4)

# ---------------- TÊTE : gueule béante ----------------
G = "Head_Grp"
import numpy as np  # noqa: E402

FZ, FY_ = [126, 156, 168, 246, 258, 342, 354, 378], [-228, -228, -204, -96, -96, -216, -246, -246]


def yfront(z):
    return np.interp(z, FZ, FY_)


def cav(z):
    return np.interp(z, [150, 168, 246, 262, 330, 348], [34, 50, 84, 84, 56, 40])


def width(y, z):
    w = np.interp(z, [126, 150, 210, 300, 378], [70, 90, 112, 112, 92])
    return np.where(y < -90, np.minimum(w, np.interp(y, [-246, -90], [66, 108])), w)


def head(X, Y, Z):
    solid = (Z > 120) & (Z < 378) & (Y > yfront(Z)) & (Y < 72) & (np.abs(X) < width(Y, Z))
    hole = (Z > 150) & (Z < 348) & (np.abs(X) < cav(Z) * np.interp(Y, [-246, -20, 0], [1, 0.86, 0.7])) & (Y < 12)
    return solid & ~hole


def head_color(x, y, z, n):
    inside = 144 < z < 354 and abs(x) < cav(z) + 7 and y < 20
    toward = (n[0] * x < 0) or n[1] < 0 or (n[2] > 0 and z < 240) or (n[2] < 0 and z > 250)
    if inside and toward and y > yfront(z) + 14:
        return "maw_dp" if y > -40 else "maw_dk" if y > -100 or cell(12, x, y, z) > 0.6 else "maw"
    if n[2] < 0:
        return "stone_dp"
    if abs(n[0]) > 0.5 and y < -90 and z > 318 and z < 350 and cell(12, y, z) > 0.45:
        return "rune"
    return stone(x, y, z, n)


dk.vox("Head", G, C, (-120, -252, 120), (120, 84, 378), head, head_color)
mk.hull("Tongue", [(sx * x, y, z) for sx in (-1, 1) for x, y, z in ((26, -6, 236), (28, -90, 200), (24, -186, 166), (26, -186, 152), (30, -90, 172), (28, -6, 200))], "maw", G, col_top="tongue_lt")
for i in range(5):  # crocs le long des deux mâchoires
    zu, zl = 340 - i * 18, 164 + i * 17
    for sx in (1, -1):
        x = float(cav(zu)) - 4
        mk.cbox(f"TU{sx}{i}", (sx * x, float(yfront(zu)) + 12, zu - 6), (15, 17, 34 - i * 3), "tooth", G, ch=3, taper=(1.25, 1.25), col_top="tooth_dk")
        x = float(cav(zl)) - 4
        mk.cbox(f"TL{sx}{i}", (sx * x, float(yfront(zl)) + 12, zl + 4), (15, 17, 32 - i * 3), "tooth_dk", G, ch=3, taper=(0.7, 0.7), col_top="tooth")
for x in (-20, 20):
    mk.cbox(f"TUc{x}", (x, -236, 336), (15, 17, 26), "tooth", G, ch=3, taper=(1.25, 1.25))
    mk.cbox(f"TLc{x}", (x, -218, 164), (15, 17, 24), "tooth_dk", G, ch=3, taper=(0.7, 0.7), col_top="tooth")
mk.cbox("LipU", (0, -240, 366), (150, 30, 24), "stone", G, ch=3, col_top="stone_lt")
mk.cbox("LipL", (0, -226, 134), (128, 34, 26), "stone", G, ch=3, col_top="stone_lt")


def frame(name, p, U_, V_, N_, w, h, g, i, gl="rune", c=5.6):
    """Cartouche doré à fond de pierre et glyphes turquoise."""
    U_, V_, N_, p = Vector(U_), Vector(V_).normalized(), Vector(N_).normalized(), Vector(p)

    def slab(nm, cu, cv, a, b, d, col, top):
        mk.hull(nm, [tuple(p + U_ * (cu + s * a / 2) + V_ * (cv + t * b / 2) + N_ * z) for s in (-1, 1) for t in (-1, 1) for z in (-6, d)], col, g, col_top=top)

    slab(name + "B", 0, 0, w, h, 3, "stone_dk", "stone_dk")
    slab(name + "T", 0, h / 2 - 5, w, 10, 9, "gold", "gold_lt")
    slab(name + "D", 0, -h / 2 + 5, w, 10, 9, "gold_dk", "gold")
    slab(name + "L", -w / 2 + 5, 0, 10, h, 8, "gold_dk", "gold_lt")
    slab(name + "R", w / 2 - 5, 0, 10, h, 8, "gold_dk", "gold_lt")
    n = max(1, round((h - 22) / (c * 4.6)))
    m = max(1, round((w - 22) / (c * 4.6)))
    for a in range(n):
        for b in range(m):
            dk.glyph(f"{name}G{a}{b}", g, p + V_ * ((a - (n - 1) / 2) * c * 4.6) + U_ * ((b - (m - 1) / 2) * c * 4.6) + N_ * 2, U_, V_, N_, c, gl if (a + b + i) % 3 == 0 else "teal", i + a * 3 + b, thick=4)


for sx in (1, -1):
    frame(f"FrA{sx}", (sx * 113, -46, 292), (0, sx, 0), (0, 0, 1), (sx, 0, 0), 58, 106, G, 1)
    frame(f"FrB{sx}", (sx * 113, 30, 304), (0, sx, 0), (0, 0, 1), (sx, 0, 0), 44, 74, G, 4)
    dk.glyph(f"BrowG{sx}", G, (sx * 74, -247, 330), (sx, 0, 0), (0, 0, 1), (0, -1, 0), 7, "rune", 2, thick=4)
# coiffe : pyramide à degrés
for i, (hw, y0, y1, z0, z1, g_) in enumerate(((92, -150, 60, 376, 392, 0), (76, -130, 44, 390, 406, 0), (60, -108, 26, 404, 420, 1), (44, -88, 8, 418, 434, 1))):
    mk.cbox(f"Tier{i}", (0, (y0 + y1) / 2, (z0 + z1) / 2), (hw * 2, y1 - y0, z1 - z0), "gold_dk" if g_ else "stone_dk", G, ch=3, col_top="gold_lt" if g_ else "stone_lt")
mk.hull("Trap", [(sx * x, y, z) for sx in (-1, 1) for x, y, z in ((44, -168, 376), (30, -140, 404), (44, -120, 376), (30, -118, 404))], "gold_dk", G, col_top="gold_lt")
mk.hull("TrapG", [(sx * x, y, z) for sx in (-1, 1) for x, y, z in ((30, -169, 382), (22, -148, 399), (30, -160, 382), (22, -140, 399))], "rune", G, glow="rune")
for i, z in enumerate((348, 292, 236)):  # cartouches de la nuque
    frame(f"Nape{i}", (0, 73 + i * 3, z), (-1, 0, 0), (0, 0, 1), (0, 1, 0), 92, 42, G, i * 2)
for i, (hw, y, z0, z1) in enumerate(((84, 84, 150, 214), (100, 78, 210, 262), (84, 76, 262, 322))):
    mk.cbox(f"NapeB{i}", (0, y - 14, (z0 + z1) / 2), (hw * 2, 30, z1 - z0 - 4), "stone_dk", G, ch=5, col_top="stone_lt")

# ---------------- PYRAMIDION FLOTTANT ----------------
G = "Cap_Grp"
for i in range(6):
    s = 54 - i * 9
    mk.cbox(f"Cap{i}", (0, -40, 474 + i * 10.5), (s * 2, s * 2, 10), "gold_dk", G, ch=1.5, taper=(0.88, 0.88), col_top="gold_lt")
mk.cbox("CapTip", (0, -40, 536), (10, 10, 10), "gold_lt", G, ch=1, taper=(0.3, 0.3))
for sx in (1, -1):
    for sy in (1, -1):
        mk.hull(f"CapEdge{sx}{sy}", [(sx * a + dx, -40 + sy * a + dy, z) for a, z in ((53, 470), (4, 536)) for dx in (-4, 4) for dy in (-4, 4)], "gold", G, col_top="gold_lt")
mk.hull("CapLow", [(a * s, -40 + b * s, z) for a in (-1, 1) for b in (-1, 1) for s, z in ((52, 470), (24, 452))], "cap", G, glow="cap")
mk.cbox("Beam", (0, -40, 443), (54, 54, 14), "beam", G, ch=0, glow="beam")

# ---------------- CORPS : blocs de temple à pyramidions ----------------
for q, (nm, y, hw, d, h, base) in enumerate(SEG):
    G = nm + "_Grp"
    dk.vox(nm, G, C, (-hw, y - d / 2, 0), (hw, y + d / 2, h), dk.box(-999, 999, -999, 999, -1, 999), stone)
    dk.vox(nm + "J", G, C, (-hw * 0.78, y - d / 2 - 24, 0), (hw * 0.78, y - d / 2 + 6, h * 0.8), dk.box(-999, 999, -999, 999, -1, 999), lambda x, y_, z, n: "stone_dp")
    for sx in (1, -1):
        w = min(d - 16, h - 18)
        frame(f"{nm}F{sx}", (sx * (math.ceil(hw / C) * C + 1), y, h * 0.52), (0, sx, 0), (0, 0, 1), (sx, 0, 0), (d - 14), w, G, q * 2 + 1, c=8 - q)
    z = h
    for i, f in enumerate((1.0, 0.72, 0.42)):
        s, hh = base * f, 34 - q * 5
        mk.cbox(f"{nm}P{i}", (0, y, z + hh / 2), (s * 1.25, min(s, d * 0.95), hh), "gold_dk", G, ch=3, taper=(0.86, 0.86), col_top="gold_lt")
        if i < 2:
            for sx in (1, -1):
                mk.cbox(f"{nm}PG{i}{sx}", (sx * s * 0.585, y, z + hh / 2), (8, s * 0.42, hh * 0.36), "rune", G, ch=0, glow="rune", rot=(0, -10 * sx, 0))
        z += hh - 2
frame("TailF", (0, 393, 44), (-1, 0, 0), (0, 0, 1), (0, 1, 0), 84, 62, "Seg2_Grp", 2)
G = "Tip_Grp"
dk.vox("Tip", G, C, (-36, 384, 0), (36, 480, 72), dk.union(dk.box(-36, 36, 384, 432, 0, 60), dk.box(-24, 24, 432, 468, 12, 48), dk.box(-12, 12, 456, 480, 12, 36)), stone)

# ---------------- SABLE ----------------
G = "Sand_Grp"


def outline(sc, n=26):
    out = []
    for j in range(n):
        a = (j + 0.5) / n * math.tau
        r = 1 + 0.07 * math.sin(3 * a) + 0.05 * math.sin(7 * a + 1)
        out.append((math.cos(a) * 214 * r * sc, 116 + math.sin(a) * 340 * r * sc))
    return out


prism("Dune", G, [(0, outline(1)), (6, outline(0.95)), (16, outline(0.8))], lambda x, y, z, n: "sand_lt" if cell(16, x, y) > 0.55 else "sand", px=16)
for i in range(64):  # éboulis
    a = i / 64 * math.tau + rnd.uniform(-0.05, 0.05)
    t = rnd.uniform(0.62, 0.86)
    h = rnd.choice((16, 24, 30, 40, 54)) * (1.25 - t) * 1.8
    s = rnd.uniform(22, 44)
    mk.cbox(f"Rub{i}", (math.cos(a) * 208 * t, 116 + math.sin(a) * 330 * t, h / 2), (s * 1.2, s, h), rnd.choice(("stone_dk", "stone", "sand_dk", "stone_dk", "grey" if i % 9 == 0 else "stone")), G,
            rot=(0, 0, 90 * rnd.randint(0, 1) + rnd.uniform(-8, 8)), ch=2, col_top="stone_lt" if i % 3 else "sand")

S = ["sand_lt", "sand_lt", "f8e6b8", "sand"]


def helix(r, z0, z1, a0, a1, n=16, bulge=0.0):
    out = []
    for i in range(n + 1):
        t = i / n
        a = math.radians(a0 + (a1 - a0) * t)
        q = r + bulge * math.sin(math.pi * t)
        out.append((math.sin(a) * q, math.cos(a) * -q, z0 + (z1 - z0) * t))
    return out


dk.ribbon("WindA", "Storm_Grp", helix(206, 130, 300, 62, 215), 15, 16, 22, S, crumbs=12, seed=3)
dk.ribbon("WindB", "Storm_Grp", helix(206, 150, 330, 200, 300), 15, 16, 22, S, crumbs=12, seed=5)
dk.ribbon("WindC", "Storm_Grp", helix(176, 330, 440, 62, 185, 10), 14, 14, 18, S, crumbs=6, seed=7)
dk.ribbon("WindD", "Storm_Grp", helix(176, 350, 446, 215, 305, 10), 14, 14, 18, S, crumbs=6, seed=9)
for i, (a, r, z, s) in enumerate(((40, 226, 120, 1.25), (100, 214, 214, 0.9), (150, 206, 300, 0.8), (205, 218, 160, 1.0), (262, 226, 110, 1.25), (300, 206, 280, 0.9), (345, 214, 380, 0.7), (75, 190, 400, 0.75), (235, 186, 420, 0.65))):
    x, y = math.sin(math.radians(a)) * r, -math.cos(math.radians(a)) * r
    mk.hull(f"Shard{i}", [(x + p * w * s, y + q * w * s, z + h * s) for p in (-1, 1) for q in (-1, 1) for w, h in ((11, -34), (13, 22))] + [(x, y, z + 42 * s), (x, y, z - 46 * s)], "stone_dp", "Shard_Grp", col_top="gold" if i % 2 == 0 else "stone")
    if s > 0.95:
        for px_, py_ in ((0, -1), (0, 1), (1, 0), (-1, 0)):
            mk.cbox(f"ShardG{i}{px_}{py_}", (x + px_ * 12.5 * s, y + py_ * 12.5 * s, z - 4), (3 if px_ else 8, 3 if py_ else 8, 34 * s), "rune", "Shard_Grp", ch=0, glow="rune")

vk.ground()
# ---------------- ANIMATIONS ----------------
fx = vk.fx_burst("FX_Sand", (0, -3.0, 1.5), 26, 0.14, "fx_sand", radius=1.4, spread_z=0.8, seed=2)
for seg, amp in (("Move", 5), ("Idle", 4)):
    dk.anim_sway("Head_Grp", seg, amp, axis=0)
    for i, g in enumerate(("Seg0_Grp", "Seg1_Grp", "Seg2_Grp", "Tip_Grp")):
        dk.anim_sway(g, seg, 4, axis=2, turns=2, phase=-0.12 * i)
dk.anim_spin("Cap_Grp")
dk.anim_spin("Storm_Grp")
dk.anim_spin("Shard_Grp", turns=-1)
dk.anim_hook("Head_Grp", 0.4)
dk.anim_attack("Head_Grp", back=0.1, lunge=0.3, fx=fx, glow="beam", dip=16)
mk.done(OUT, "pyramid_wyrm.blend", RENDER, ANIM)
