"""Sarcophagus-Cobra (Épique) : cobra de pierre gravée, némès bleu et or en guise de collerette, crocs, anneaux de blocs.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_sarcophagus_cobra.py -- --out assets\\monsters\\sarcophagus_cobra [--norender] [--noanim]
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

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/sarcophagus_cobra")

HEX = {
    "stone": "cdaa7a", "stone_lt": "dec194", "stone_dk": "a88458", "rock": "6a5040", "rock_lt": "84664f", "rock_dk": "46342b", "groove": "7a5c3e", "ink": "17130f",
    "blue": "35539a", "blue_lt": "4a6cba", "blue_dk": "27396f", "gold": "d9a034", "gold_lt": "eec25c", "gold_dk": "ad7a24", "fang": "ead2a8", "fang_dk": "c8a878",
}
GLOW = {"rune": ("35d8d0", 1.2), "eye": ("35f0f5", 2.0), "fx_rune": ("5cf5e8", 0.8)}
mk.setup("SarcophagusCobra", HEX, GLOW, px_height=550, height=4.0, texel=0.05, seed=37)
rnd = random.Random(18)
mk.group("Coil_Grp", (0, 60, 50))
mk.group("Neck_Grp", (0, -80, 60))
mk.group("Head_Grp", (0, -60, 440), "Neck_Grp")


def rough(x, y, z, a="rock", b="rock_lt"):
    return a if cell(16, x, y, z) > 0.45 else b


# ---------------- ANNEAUX DE BLOCS ----------------
G = "Coil_Grp"
CY = 62


def block(name, a0, a1, r0, r1, z0, z1, col, top, ch=14, tw=0.0):
    pts = []
    for a in (a0, (a0 + a1) / 2, a1):
        for r, z in ((r0, z0 + ch * 0.5), (r0 + ch * 0.5, z1 - 3), (r1 - ch * 1.5, z1), (r1 - ch * 0.2, z1 - ch * 1.5), (r1, (z0 + z1) / 2 - 4), (r1 - ch * 0.6, z0), (r0 + 4, z0)):
            pts.append((math.sin(a) * r, CY - math.cos(a) * r, z + tw * (a - a0)))
    mk.hull(name, pts, col, G, col_top=top)


N = 13
for i in range(N):
    a0, a1 = (i + 0.06) / N * math.tau, (i + 0.94) / N * math.tau
    am = (a0 + a1) / 2
    if min(am, math.tau - am) < 0.32:
        continue  # caché par le cou
    tan = i % 3 != 2
    h = 96 + 8 * (i % 2)
    block(f"Seg{i}", a0, a1, 136, 222, 0, h, "stone_dk" if tan else "rock_dk", "stone_lt" if tan else "rock_lt")
    if tan:
        block(f"SegCap{i}", a0 + 0.04, a1 - 0.04, 130, 190, h - 6, h + 14, "rock_dk", "rock", ch=8)
    n = Vector((math.sin(am), -math.cos(am), 0.0))
    side = Vector((0, 0, 1)).cross(n)
    dk.glyph(f"SegG{i}", G, Vector((0, CY, 46)) + n * 219, side, (0, 0, 1), n, 8, "rune" if i % 3 == 0 else "groove", i, under="stone_dk" if tan else "rock_dk")
for i in range(11):  # anneau intérieur, plus sombre
    a0, a1 = (i + 0.08) / 11 * math.tau + 0.2, (i + 0.92) / 11 * math.tau + 0.2
    block(f"In{i}", a0, a1, 84, 140, 30, 118 + 10 * (i % 3 == 0), "rock_dk", "rock" if i % 2 else "rock_lt", ch=10)
for i, a in enumerate((2.1, -2.35)):
    mk.cbox(f"Broken{i}", (math.sin(a) * 112, CY - math.cos(a) * 112, 142), (40, 34, 56), "rock_dk", G, rot=(8, 24 * (1 - 2 * i), 30), ch=5, col_top="rock")

# ---------------- COU EN PLAQUES EMPILÉES ----------------
G = "Neck_Grp"
#        z bas, z haut, centre y, demi-largeur, demi-profondeur, inclinaison
PL = [(0, 56, -92, 66, 74, -14), (54, 108, -122, 64, 66, -10), (106, 162, -134, 62, 62, -4), (160, 214, -134, 62, 58, 2), (212, 266, -124, 60, 56, 7), (264, 312, -112, 58, 54, 9), (310, 366, -100, 57, 52, 8),
      (364, 420, -88, 52, 48, 4)]
for i, (z0, z1, cy, hw, hd, r) in enumerate(PL):
    zc = (z0 + z1) / 2
    mk.cbox(f"Core{i}", (0, cy + 8, zc), (hw * 1.76, hd * 1.9, z1 - z0 + 8), "rock_dk", G, rot=(-r, 0, 0), ch=6, col_top="rock")
    mk.cbox(f"Plate{i}", (0, cy - hd * 0.45, zc), (hw * 2, hd * 1.15, z1 - z0 - 5), "stone_dk" if i % 2 else "stone", G, rot=(-r, 0, 0), ch=6, col_top="stone_lt", taper=(0.95, 0.97))
    mk.cbox(f"Back{i}", (0, cy + hd * 0.72, zc), (hw * 1.9, hd * 0.7, z1 - z0 - 5), "rock", G, rot=(-r, 0, 0), ch=6, col_top="rock_lt")
    a = math.radians(-r)
    U, V, F = Vector((1, 0, 0)), Vector((0, -math.sin(a), math.cos(a))), Vector((0, -math.cos(a), -math.sin(a)))
    c = Vector((0, cy - hd * 0.45, zc))
    if i < 7:
        p = c + F * hd * 0.575
        mk.hull(f"PanelU{i}", [tuple(p + U * x + V * y + F * z) for x in (-40, 40) for y in (-17, 17) for z in (-3, 0.8)], "groove", G)
        for s in (-1, 1):
            dk.glyph(f"PG{i}{s}", G, p + U * s * 18, U, V, F, 6.4, "rune" if (i + s) % 3 == 1 else "gold_dk", i * 2 + s)
        for s in (-1, 1):  # carreaux gravés sur les côtés
            q = Vector((s * hw, cy + 18, zc))
            mk.cbox(f"SG{i}{s}", tuple(q), (4, 34, 32), "gold_dk", G, rot=(-r, 0, 0), ch=0)
            mk.cbox(f"SGi{i}{s}", tuple(q), (6, 16, 15), "blue", G, rot=(-r, 0, 0), ch=0, glow="rune" if i % 3 == 0 else None)

# ---------------- COLLERETTE : némès bleu et or ----------------
EDGE = [6, 6, 7, 7, 8, 8, 8, 9, 10, 10, 11, 12, 12, 13, 14, 14, 15, 15, 16, 16, 16, 17, 17, 17, 17, 17, 17, 16, 16, 15, 15, 14, 12, 11, 10, 8, 7, 5]
FRONT, REAR = {}, {}
for j, e in enumerate(EDGE):
    for i in range(e):
        rim = i >= e - 2 or (i == e - 3 and noise(i, j) > 0.5) or j > 35
        band = abs(math.hypot(i / 1.0, (j - 23) / 1.35) - 11.2)  # bande de cartouches en arc
        if rim:
            c = "gold" if noise(i, j, 1) > 0.35 else "gold_lt"
        elif j < 14:
            c = "gold" if (j // 2) % 2 else "blue"
        elif 1.1 < band < 1.9 and i > 5:
            c = "gold_dk"
        elif band <= 1.1 and i > 5:
            c = "gold" if (j % 4 == 0 or noise(i, j // 2, 4) > 0.62) else "blue_dk"
        elif i < 7 and j < 26:
            c = "gold" if j % 5 < 2 else "blue"
        else:
            c = "blue_dk" if noise(i // 2, j // 2, 2) > 0.5 else "blue"
        for m, s in ((17 - i, 0), (18 + i, 1)):
            FRONT[(m, j)] = (c, 34 if rim else 20)
            r = noise(m // 2, j // 2, 3)
            REAR[(m, j)] = c if rim else "stone_dk" if r > 0.94 else "blue_lt" if r > 0.6 else "blue" if r > 0.25 else "blue_dk"


def cup(p):
    x, y, z = p
    t = (z - 160) / 380
    return (x, y + 80 * t - 70 * t * t - 0.0019 * x * x, z)


dk.slab_cells("Hood", G, FRONT, 36, 38, ((0, -56, 350), (1, 0, 0), (0, 0, 1), (0, -1, 0)), 10.2, back=REAR, side="gold_dk", xf=cup)
# bande dorsale gravée
rows = []
for j in range(24):
    row = ""
    for i in range(12):
        if j > 18:
            row += "b" if j % 2 else "g"
        elif i in (0, 11) or j in (0, 18) or i in (5, 6) and j < 18:
            row += "g" if i != 6 else "b"
        else:
            row += "g" if noise(i, j, 9) > 0.58 and j % 5 != 1 else "b"
    rows.append(row)
rows = rows[::-1]
names = dk.names()
dk.slab("Spine", G, rows, {"b": ("blue_dk", 20), "g": ("gold", 23)}, ((0, -26, 408), (-1, 0, 0), (0, 0, 1), (0, 1, 0)), 10.2, 20)
dk.bend(dk.since(names), cup)
for i, z in enumerate((262, 216)):
    for s in (-1, 1):
        dk.glyph(f"BG{i}{s}", G, (s * 24, -124 + 74 + 16 * i * 0 + (6 if i else 14), z), (-1, 0, 0), (0, 0, 1), (0, 1, 0), 8, "gold", i + 3 * (s > 0), thick=5)

# ---------------- TÊTE ----------------
G = "Head_Grp"
C = 10


def skin(x, y, z, n):
    ax = abs(x)
    if z > 510:  # coiffe rayée
        return "gold_lt" if cell(10, x, y, 1) > 0.7 and int(ax / 20) % 2 == 0 else "gold" if int(ax / 20) % 2 == 0 else "blue"
    if ax > 70 and y > -90:
        return "blue" if int((y + 200) / 20) % 2 else "gold"
    if 462 < z < 500 and ax > 40 and y < -70:
        return "rock_dk" if cell(10, x, y, z) > 0.4 else "rock"
    if n[2] < 0:
        return "stone_dk"
    return "stone_lt" if cell(10, x, y, z) > 0.6 else "stone"


head = dk.union(dk.box(-80, 80, -140, -20, 440, 510), dk.box(-70, 70, -150, -20, 440, 520), dk.box(-60, 60, -130, -10, 510, 540), dk.box(-90, 90, -90, -20, 460, 520),
                dk.box(-40, 40, -230, -140, 440, 480), dk.box(-50, 50, -190, -140, 440, 480), dk.prof([(480, -220, -130), (520, -150, -130)], 40))
dk.vox("Skull", G, C, (-100, -240, 440), (100, 0, 550), head, skin)
dk.vox("Lip", G, C, (-60, -220, 420), (60, -80, 440), dk.union(dk.box(-60, 60, -150, -80, 420, 440), dk.box(-40, 40, -210, -80, 430, 440)), lambda x, y, z, n: "stone_dk")
mk.cbox("Throat", (0, -120, 412), (84, 90, 30), "rock_dk", G, ch=4)
mk.cbox("JawL", (0, -132, 396), (92, 96, 22), "stone_dk", G, ch=5, col_top="stone")
for sx in (1, -1):
    mk.cbox(f"Nost{sx}", (20 * sx, -231, 466), (10, 5, 14), "ink", G, ch=0)
    mk.cbox(f"Socket{sx}", (62 * sx, -151, 482), (34, 6, 30), "ink", G, ch=0)
    mk.cbox(f"SocketS{sx}", (81 * sx, -122, 482), (6, 50, 30), "ink", G, ch=0)
    mk.cbox(f"Eye{sx}", (62 * sx, -154, 484), (18, 5, 18), "eye", G, ch=0, glow="eye")
    mk.cbox(f"EyeS{sx}", (84 * sx, -126, 484), (5, 20, 18), "eye", G, ch=0, glow="eye")
    mk.cbox(f"Brow{sx}", (62 * sx, -144, 506), (52, 30, 14), "gold", G, ch=2, rot=(0, -18 * sx, 0), col_top="gold_lt")
    F = [(38, -186, 440, 26), (39, -190, 410, 22), (38, -184, 382, 15), (37, -174, 360, 5)]
    mk.loft(f"Fang{sx}", [[(sx * x + a * w / 2, y + b * w / 2, z) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for x, y, z, w in F], lambda i, j: ("fang_dk", "fang", "fang", "fang")[i], G)

vk.ground()
# ---------------- ANIMATIONS ----------------
fx = vk.fx_burst("FX_Runes", (0, -2.0, 1.6), 18, 0.1, "fx_rune", radius=0.9, spread_z=0.6, seed=2)
for seg, amp in (("Move", 7), ("Idle", 4)):
    dk.anim_sway("Neck_Grp", seg, amp, axis=1)
    dk.anim_sway("Head_Grp", seg, amp, axis=2, phase=0.25)
dk.anim_hook("Head_Grp", 0.4)
for f, a in ((0, 0), (10, -12), (17, 24), (26, 14), (40, 0)):
    k("Neck_Grp", "Attack", f, rot=(a, 0, 0))
dk.anim_attack("Head_Grp", back=0, lunge=0.1, fx=fx, glow="rune")
mk.done(OUT, "sarcophagus_cobra.blend", RENDER, ANIM)
