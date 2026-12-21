"""Primordial-Wyrm (Divin) : dragon de la forêt primordiale, écailles bleu nuit, ventre vert, racines et ramure,
ailes de canopée, champignons turquoise lumineux, longue queue articulée.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_primordial_wyrm.py -- --out assets\\monsters\\primordial_wyrm [--norender] [--noanim]
Animations (48 images chacune) : Move (vol sinueux et ondulant), Idle (ondulation en S, ailes qui s'étirent, runes
en orbite), Hook (s'enroule en spirale, battements massifs, bourrasque de feuilles), Attack (rugit vers le ciel,
ailes déployées, coup de queue et onde de choc de sève).
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_kit as vk  # noqa: E402
from mathutils import Vector  # noqa: E402
from voxel_kit import box, chain, group, k, km  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/primordial_wyrm")

HEX = {
    "body": "1f2542",
    "body_dk": "151a30",
    "body_lt": "2e3860",
    "belly": "4a8a3a",
    "belly_dk": "376c2c",
    "belly_lt": "6aa848",
    "moss": "3e7e36",
    "moss_lt": "5ea24a",
    "root": "5a3a22",
    "root_dk": "42291a",
    "wing": "357434",
    "wing_lt": "4f9640",
    "wing_edge": "74b84c",
    "wing_dk": "25582a",
    "claw": "2a2a30",
    "tooth": "e8e4d0",
    "stem": "b8d8c8",
    "fx_leaf": "6ab84a",
}
GLOW = {
    "eye": ("40f0c0", 3.0),
    "mush": ("40e0b0", 1.8),
    "fx_rune": ("60ffc0", 2.4),
    "fx_sap": ("9aff6a", 2.4),
}
vk.setup("PrimordialWyrm", HEX, GLOW, texel=0.08, seed=61)
rnd = random.Random(17)

group("Torso_Grp", (0, 0.2, 1.5))
group("Head_Grp", (0, -0.55, 2.1))
group("WingL_Grp", (0.68, 0.35, 2.35))
group("WingR_Grp", (-0.68, 0.35, 2.35))
group("Legs_Grp", (0, 0, 0.9))
TAIL = [(0, 1.05, 0.95), (0.15, 1.75, 0.62), (0.55, 2.35, 0.45), (1.15, 2.75, 0.45), (1.75, 2.85, 0.6),
        (2.15, 2.65, 0.9), (2.25, 2.35, 1.22)]
for i in range(len(TAIL) - 1):
    group(f"Tail{i}_Grp", TAIL[i], f"Tail{i - 1}_Grp" if i else None)


def mushroom(name, p, s, grp):
    box(name + "Stem", (p[0], p[1], p[2] + s * 0.4), (s * 0.35, s * 0.35, s * 0.8), "stem", grp, bevel=0.0)
    box(name + "Cap", (p[0], p[1], p[2] + s * 0.9), (s, s, s * 0.35), "mush", grp, bevel=0.0)


# ---------------- CORPS ----------------
G = "Torso_Grp"
box("Body", (0, 0.25, 1.45), (1.5, 1.9, 1.3), "body", G)
box("Chest", (0, -0.45, 1.75), (1.4, 0.8, 1.3), "body", G)
box("Haunch", (0, 0.85, 1.2), (1.45, 0.8, 1.0), "body_dk", G)
box("BellyPlate", (0, -0.87, 1.65), (0.9, 0.06, 1.1), "belly", G, bevel=0.0)
for i in range(6):
    box(f"BellyStripe{i}", (0, -0.905, 1.15 + i * 0.19), (0.92, 0.03, 0.06), "belly_dk", G, bevel=0.0)
box("BellyLow", (0, 0.1, 0.83), (0.9, 1.5, 0.06), "belly_lt", G, bevel=0.0)
# crête d'écailles moussues sur le dos
for i in range(9):
    y = -0.65 + i * 0.22
    z = 2.42 - i * 0.08 if y < 0.4 else 2.1 - (i - 5) * 0.08
    box(f"BackScale{i}", (0, y, z), (0.36, 0.2, 0.26), "moss_lt" if i % 2 else "moss", G)
    box(f"BackScaleL{i}", (0.42, y + 0.1, z - 0.1), (0.3, 0.2, 0.16), "moss" if i % 2 else "body_lt", G, sym=True)
# racines qui s'enroulent autour du corps
for j, (y, ph) in enumerate(((-0.4, 0.0), (0.3, 1.7), (0.95, 3.1))):
    pts = []
    for i, (x, z) in enumerate(((0.78, 0.95), (0.8, 1.5), (0.6, 2.2), (0.0, 2.45 - j * 0.15), (-0.6, 2.2), (-0.8, 1.5),
                                (-0.78, 0.95))):
        pts.append((x, y + 0.15 * math.sin(i * 1.2 + ph), z))
    chain(f"Root{j}_", pts, 0.13, "root" if j % 2 else "root_dk", G, bevel=0.12)
for i in range(8):
    side = rnd.choice((1, -1))
    mushroom(f"BodyMush{i}", (0.6 * side * rnd.uniform(0.3, 1.0), rnd.uniform(-0.5, 1.1), 2.3 - abs(side) * 0.2),
             0.14, G)

# ---------------- COU ET TÊTE ----------------
G = "Head_Grp"
chain("Neck", [(0, -0.55, 2.05), (0, -0.85, 2.65), (0, -1.0, 3.2)], [0.86, 0.74], "body", G)
for i in range(4):
    box(f"NeckPlate{i}", (0, -0.98 - i * 0.08, 2.3 + i * 0.25), (0.56, 0.08, 0.2), "belly" if i % 2 else "belly_lt", G,
        rot=(-20, 0, 0), bevel=0.0)
for i in range(4):
    box(f"NeckSpike{i}", (0, -0.55 - i * 0.12, 2.6 + i * 0.22), (0.18, 0.18, 0.3), "moss_lt", G, rot=(25, 0, 0))
box("Head", (0, -1.3, 3.45), (0.86, 1.0, 0.7), "body", G)
box("HeadTop", (0, -1.2, 3.84), (0.7, 0.8, 0.1), "moss", G)
box("Snout", (0, -1.98, 3.38), (0.6, 0.66, 0.42), "body", G)
box("SnoutTop", (0, -1.95, 3.62), (0.44, 0.56, 0.08), "body_lt", G)
box("Jaw", (0, -1.85, 3.06), (0.56, 0.62, 0.2), "body_dk", G)
box("Mouth", (0, -2.0, 3.18), (0.5, 0.5, 0.05), "root_dk", G, bevel=0.0)
for i, x in enumerate((-0.2, -0.07, 0.07, 0.2)):
    box(f"Tooth{i}", (x, -2.26, 3.14), (0.06, 0.05, 0.1), "tooth", G, bevel=0.0)
box("Nostril", (0.14, -2.31, 3.48), (0.08, 0.03, 0.06), "body_dk", G, sym=True, bevel=0.0)
box("Eye", (0.3, -1.78, 3.62), (0.2, 0.05, 0.09), "eye", G, rot=(0, -15, 0), sym=True, bevel=0.0)
box("Brow", (0.3, -1.76, 3.74), (0.3, 0.12, 0.1), "body_dk", G, rot=(0, -20, 0), sym=True)
box("Cheek", (0.46, -1.45, 3.3), (0.12, 0.5, 0.36), "belly_dk", G, sym=True)
box("CheekSpike", (0.58, -1.2, 3.3), (0.26, 0.14, 0.14), "moss_lt", G, rot=(0, 0, -30), sym=True)
# ramure de racines
chain("Antler", [(0.22, -1.1, 3.85), (0.38, -1.0, 4.3), (0.62, -0.9, 4.75), (0.72, -0.85, 5.1)],
      [0.16, 0.13, 0.1], "root", G, sym=True)
chain("AntlerTineA", [(0.38, -1.0, 4.3), (0.7, -1.1, 4.45), (0.92, -1.12, 4.7)], [0.1, 0.08], "root_dk", G, sym=True)
chain("AntlerTineB", [(0.62, -0.9, 4.75), (0.45, -0.95, 5.05), (0.42, -0.98, 5.3)], [0.09, 0.07], "root", G, sym=True)
box("AntlerMoss", (0.72, -0.85, 5.16), (0.16, 0.16, 0.1), "moss_lt", G, sym=True)
for i, p in enumerate(((0.92, -1.12, 4.74), (0.42, -0.98, 5.32), (0.5, -1.0, 4.55))):
    mushroom(f"AntlerMush{i}", p, 0.12, G)
    mushroom(f"AntlerMushR{i}", (-p[0], p[1], p[2]), 0.12, G)

# ---------------- AILES (bras + doigts osseux, membrane en tuiles) ----------------
for side, sx in (("L", 1), ("R", -1)):
    G = f"Wing{side}_Grp"
    S_, W = Vector((0.68 * sx, 0.35, 2.35)), Vector((2.4 * sx, 0.55, 4.15))
    tips = [Vector((3.6 * sx, 0.65, 3.7)), Vector((3.6 * sx, 0.75, 2.7)), Vector((3.0 * sx, 0.8, 1.85)),
            Vector((1.9 * sx, 0.7, 1.6))]
    chain(f"WingArm{side}", [tuple(S_), (1.4 * sx, 0.45, 3.5), tuple(W)], [0.22, 0.18], "body_dk", G)
    box(f"WingClaw{side}", (2.5 * sx, 0.5, 4.35), (0.1, 0.1, 0.3), "claw", G, rot=(0, -20 * sx, 0))
    for i, t in enumerate(tips):
        chain(f"WingFinger{side}{i}", [tuple(W), tuple(t)], 0.1, "body_dk", G)
    poly = [W] + tips + [S_]
    # membrane allégée pour Roblox (1 bloc = 1 Part) : 10 grandes tuiles par triangle de l'éventail, décalées
    # en profondeur une sur deux (jamais deux faces confondues)
    N = 4
    n = 0
    for a, b in zip(poly[1:], poly[2:]):
        span = max((a - W).length, (b - W).length)
        cell = span / N * 1.05
        for u in range(N):
            for v in range(N - u):
                fu, fv = (u + 0.33) / N, (v + 0.33) / N
                p = W + (a - W) * fu + (b - W) * fv
                edge = (u + v) >= N - 1
                if edge and rnd.random() < 0.2:
                    continue  # bord déchiqueté
                p = p + Vector((0, 0.06 if (u + v + n) % 2 else 0, 0))
                m = "wing_edge" if edge else rnd.choice(("wing", "wing", "wing_lt", "wing_dk"))
                box(f"Membrane{side}{n}", tuple(p), (cell, 0.05, cell), m, G, rot=(0, rnd.uniform(-10, 10), 0),
                    bevel=0.0)
                n += 1
    mushroom(f"WingMush{side}", (2.4 * sx, 0.55, 4.22), 0.14, G)

# ---------------- PATTES ----------------
G = "Legs_Grp"
for side, sx in (("L", 1), ("R", -1)):
    box(f"FrontLeg{side}", (0.62 * sx, -0.55, 0.62), (0.36, 0.42, 0.9), "body", G)
    box(f"FrontFoot{side}", (0.62 * sx, -0.7, 0.1), (0.46, 0.56, 0.2), "body_dk", G)
    box(f"Thigh{side}", (0.78 * sx, 0.75, 0.82), (0.42, 0.85, 0.85), "body_dk", G)
    box(f"HindFoot{side}", (0.8 * sx, 0.45, 0.12), (0.5, 0.75, 0.24), "body", G)
    box(f"ThighMoss{side}", (1.0 * sx, 0.75, 1.0), (0.04, 0.4, 0.3), "moss", G, bevel=0.0)
    for j, dx in enumerate((-0.14, 0.0, 0.14)):
        box(f"FrontClaw{side}{j}", ((0.62 + dx) * sx, -1.02, 0.06), (0.08, 0.14, 0.1), "claw", G)
        box(f"HindClaw{side}{j}", ((0.8 + dx) * sx, 0.0, 0.07), (0.08, 0.16, 0.12), "claw", G)

# ---------------- QUEUE (chaîne de segments) ----------------
for i in range(len(TAIL) - 1):
    G = f"Tail{i}_Grp"
    t = 0.72 - i * 0.08
    chain(f"Tail{i}_", [TAIL[i], TAIL[i + 1]], t, "body" if i % 2 else "body_dk", G)
    mid = (Vector(TAIL[i]) + Vector(TAIL[i + 1])) / 2
    box(f"TailSpike{i}", (mid.x, mid.y, mid.z + t * 0.55), (t * 0.35, t * 0.35, t * 0.4), "moss_lt" if i % 2 else "moss", G)
    box(f"TailBelly{i}", (mid.x, mid.y, mid.z - t * 0.48), (t * 0.6, t * 0.6, 0.05), "belly", G, bevel=0.0)
G = f"Tail{len(TAIL) - 2}_Grp"
tip = TAIL[-1]
for j, d in enumerate(((0.3, -0.1, 0.35), (-0.1, -0.25, 0.4), (0.25, 0.2, 0.15))):
    chain(f"TailRoot{j}_", [tip, (tip[0] + d[0], tip[1] + d[1], tip[2] + d[2]),
                            (tip[0] + d[0] * 1.6, tip[1] + d[1] * 1.8, tip[2] + d[2] * 1.4)], [0.12, 0.08], "root", G)
mushroom("TailMush", (tip[0], tip[1], tip[2] + 0.15), 0.16, G)

vk.ground()

# ---------------- EFFETS ----------------
ring = vk.group("FX_RuneRing", (0, 0.2, 2.2), fx=True)
ring["hidden"] = True
ring["base_scale"] = [1.0, 1.0, 1.0]
for i in range(12):
    a = i / 12 * math.tau
    box(f"FX_Rune{i}", (math.cos(a) * 2.0, 0.2 + math.sin(a) * 2.0, 2.2 + 0.3 * math.sin(a * 3)), (0.14, 0.14, 0.14),
        "fx_rune", "FX_RuneRing", rot=(45, 45, 0), bevel=0.0)
ring.scale = (0, 0, 0)
leaves = vk.fx_burst("FX_LeafGust", (0, 0.5, 2.2), 26, 0.14, "fx_leaf", radius=2.6, spread_z=1.2, seed=1)
leaves2 = vk.fx_burst("FX_LeafGust2", (0, 0.5, 2.4), 22, 0.12, "fx_sap", radius=2.2, spread_z=1.0, seed=2)
shock = vk.group("FX_Shockwave", (2.2, 2.4, 0.05), fx=True)
shock["hidden"] = True
shock["base_scale"] = [1.0, 1.0, 1.0]
for i in range(20):
    a = i / 20 * math.tau
    box(f"FX_Wave{i}", (2.2 + math.cos(a) * 1.0, 2.4 + math.sin(a) * 1.0, 0.08), (0.35, 0.12, 0.12), "fx_sap",
        "FX_Shockwave", rot=(0, 0, math.degrees(a) + 90), bevel=0.0)
shock.scale = (0, 0, 0)
vines = vk.fx_burst("FX_Vines", (2.2, 2.4, 0.4), 12, 0.12, "moss_lt", radius=1.4, spread_z=0.3, seed=3)

root = vk.S["root"]
NT = len(TAIL) - 1


def wings(seg, f, a, interp="BEZIER"):
    """a > 0 : ailes relevées."""
    k("WingL_Grp", seg, f, rot=(0, -a, 0), interp=interp)
    k("WingR_Grp", seg, f, rot=(0, a, 0), interp=interp)


def tail_wave(seg, f0, f1, amp, period, lift=0.0, curl=0.0):
    for f in range(f0, f1 + 1, 3):
        t = (f - f0) / period
        for i in range(NT):
            k(f"Tail{i}_Grp", seg, f, rot=(lift, 0, curl + amp * math.sin(math.tau * t - i * 0.8)))


# Move : décolle et nage dans l'air en ondulant
for f, z, r in ((0, 0, 0), (8, 1.0, 4), (16, 1.6, -5), (24, 1.8, 5), (32, 1.6, -5), (40, 1.2, 4), (47, 0, 0)):
    k(root, "Move", f, loc=(0, 0, z), rot=(-6 if 0 < f < 47 else 0, r, 0))
for f, a in ((0, 0), (6, 45), (12, -25), (18, 45), (24, -25), (30, 45), (36, -25), (42, 30), (47, 0)):
    wings("Move", f, a)
tail_wave("Move", 0, 45, 22, 24, lift=-8)
for f in range(0, 47, 6):
    k("Head_Grp", "Move", f, rot=(0, 0, 10 * math.sin(f / 24 * math.tau + 1.5)))
k("Legs_Grp", "Move", 8, rot=(30, 0, 0))
k("Legs_Grp", "Move", 40, rot=(30, 0, 0))

# Idle : ondulation majestueuse en S, ailes qui s'étirent lentement, runes en orbite
tail_wave("Idle", 0, 45, 14, 48)
for f in range(0, 47, 6):
    k("Head_Grp", "Idle", f, rot=(-4, 0, -8 * math.sin(f / 48 * math.tau)))
    k("Torso_Grp", "Idle", f, rot=(0, 3 * math.sin(f / 48 * math.tau), 4 * math.sin(f / 48 * math.tau)))
for f, a in ((0, 0), (16, 28), (28, 32), (44, 0)):
    wings("Idle", f, a)
k(ring, "Idle", 0, scl=1.0, rot=(0, 0, 0), interp="LINEAR")
k(ring, "Idle", 47, scl=1.0, rot=(0, 0, 180), interp="LINEAR")

# Hook : s'enroule en spirale (queue autour du corps), battements d'ailes massifs, bourrasques de feuilles
for f, c in ((0, 0), (10, -32), (36, -38), (47, 0)):
    for i in range(NT):
        k(f"Tail{i}_Grp", "Hook", f, rot=(6 if c else 0, 0, c))
for f in range(0, 44, 6):
    wings("Hook", f, 60)
    wings("Hook", f + 3, -30)
wings("Hook", 46, 0)
for f, y, z, p in ((0, 0, 0, 0), (8, 0.3, 0.3, -10), (20, 0.4, 0.4, -12), (30, 0.2, 0.3, -8), (38, -0.6, 0.2, 5),
                   (44, -1.0, 0.1, 4), (47, 0, 0, 0)):
    k(root, "Hook", f, loc=(0, y, z), rot=(p, 0, 0))
for f, x in ((0, 0), (8, 10), (20, 14), (30, 8), (40, 0)):
    k("Head_Grp", "Hook", f, rot=(x, 0, 0))
vk.fx_pop(leaves, "Hook", 6, 26, grow=2.0, rise=(0, 1.0, 0.4), spin=(0, 0, 120))
vk.fx_pop(leaves2, "Hook", 22, 42, grow=2.2, rise=(0, 0.8, 0.6), spin=(0, 0, -120))

# Attack : rugit vers le ciel, ailes grandes ouvertes, abat la queue : onde de choc de sève et lianes
for f, x in ((0, 0), (8, -35), (24, -38), (30, 10), (38, 0)):
    k("Head_Grp", "Attack", f, rot=(x, 0, 0))
for f, a in ((0, 0), (8, 40), (26, 42), (30, 10), (40, 0)):
    wings("Attack", f, a)
for f, lift in ((0, 0), (10, 22), (22, 26), (26, -12), (30, -8), (40, 0)):
    for i in range(NT):
        k(f"Tail{i}_Grp", "Attack", f, rot=(lift if i < 3 else lift * 0.6, 0, 0))
for f, z in ((0, 0), (8, 0.3), (24, 0.3), (27, 0), (47, 0)):
    k(root, "Attack", f, loc=(0, 0, z))
for f, s in ((0, 3.0), (8, 9.0), (26, 9.0), (34, 3.0)):
    km("eye", "Attack", f, s)
for f, s in ((0, 1.8), (26, 6.0), (36, 1.8)):
    km("mush", "Attack", f, s)
k(shock, "Attack", 25, scl=(0, 0, 0), interp="CONSTANT")
k(shock, "Attack", 26, scl=(0.4, 0.4, 1))
k(shock, "Attack", 40, scl=(3.6, 3.6, 1), interp="CONSTANT")
k(shock, "Attack", 41, scl=(0, 0, 0))
vk.fx_pop(vines, "Attack", 26, 42, grow=2.2, rise=(0, 0, 1.0), spin=(0, 0, 40))

vk.finalize_anim()
vk.studio()
if RENDER:
    vk.render_views(OUT, ("front", "side", "back", "front34", "back34"))
if ANIM:
    vk.anim_sheet(OUT, pad=1.25)
vk.save(OUT, "primordial_wyrm.blend")
