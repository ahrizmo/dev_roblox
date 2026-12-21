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
from mathutils import Quaternion, Vector  # noqa: E402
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
    "wing": "3f8a3a",
    "wing_lt": "62a844",
    "wing_edge": "94d058",
    "wing_dk": "2d6a30",
    "claw": "2a2a30",
    "horn": "c9c0a0",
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

# Proportions relevées sur la planche du porteur du projet (vues front / side / back / full side) :
# corps long et bas, poitrail haut, tête large tenue à l'horizontale, ailes levées depuis les épaules.
group("Torso_Grp", (0, 0.3, 2.0))
group("Head_Grp", (0, -1.4, 2.9))
group("WingL_Grp", (1.1, -0.2, 3.2))
group("WingR_Grp", (-1.1, -0.2, 3.2))
group("Legs_Grp", (0, 0, 1.4))
# queue : file vers l'arrière au ras du sol puis s'enroule sur le côté en remontant
TAIL = [(0, 2.6, 1.7), (0, 3.6, 1.2), (0.3, 4.5, 0.75), (0.9, 5.2, 0.6), (1.6, 5.6, 0.8), (2.0, 5.55, 1.5),
        (1.9, 5.15, 2.2)]
for i in range(len(TAIL) - 1):
    group(f"Tail{i}_Grp", TAIL[i], f"Tail{i - 1}_Grp" if i else None)


def mushroom(name, p, s, grp):
    box(name + "Stem", (p[0], p[1], p[2] + s * 0.4), (s * 0.35, s * 0.35, s * 0.8), "stem", grp, bevel=0.0)
    box(name + "Cap", (p[0], p[1], p[2] + s * 0.9), (s, s, s * 0.35), "mush", grp, bevel=0.0)


def spike(name, p, h, w, grp, tilt=30, lt=False):
    """Pique dorsale verte : base + pointe claire, inclinée vers l'arrière."""
    box(name + "Base", (p[0], p[1], p[2] + h * 0.25), (w, w * 1.3, h * 0.55), "moss_lt" if lt else "moss", grp,
        rot=(tilt, 0, 0))
    box(name + "Tip", (p[0], p[1] + h * 0.22, p[2] + h * 0.68), (w * 0.55, w * 0.7, h * 0.45), "wing_edge", grp,
        rot=(tilt + 10, 0, 0), bevel=0.0)


def ring(name, y, half_w, z0, z1, ph, grp, tilt=0.0, mat="root"):
    """Racine enroulée autour d'un volume (passe dessus, descend sur les flancs), légèrement en biais."""
    pts = []
    for i, (x, z) in enumerate(((half_w, z0), (half_w + 0.04, (z0 + z1) / 2), (half_w * 0.7, z1 - 0.1), (0.0, z1),
                                (-half_w * 0.7, z1 - 0.1), (-half_w - 0.04, (z0 + z1) / 2), (-half_w, z0))):
        pts.append((x, y + tilt * x + 0.12 * math.sin(i * 1.3 + ph), z))
    chain(name, pts, 0.17, mat, grp, bevel=0.12)


# ---------------- CORPS (poitrail haut, corps long et bas) ----------------
G = "Torso_Grp"
box("Chest", (0, -1.0, 2.0), (2.7, 2.0, 2.6), "body", G)
box("Shoulder", (1.2, -1.0, 2.8), (0.5, 1.4, 0.9), "body", G, sym=True)
box("Body", (0, 0.8, 1.95), (2.3, 1.8, 2.1), "body", G)
box("Haunch", (0, 2.1, 1.8), (2.2, 1.3, 1.9), "body_dk", G)
box("BellyLow", (0, 0.8, 0.88), (1.6, 3.4, 0.06), "belly_dk", G, bevel=0.0)
# ventre rayé en V sur tout le poitrail (large en haut, étroit en bas)
for i in range(8):
    z = 0.75 + i * 0.32
    w = 1.0 + (z / 3.2) * 0.95
    box(f"BellyPlate{i}", (0, -2.04 - (i % 2) * 0.04, z), (w, 0.12, 0.27), "belly_lt" if i % 2 else "belly", G, bevel=0.0)
# écailles plus claires sur les flancs
for i in range(6):
    box(f"FlankScale{i}", (1.17, -0.3 + i * 0.55, 1.6 + (i % 2) * 0.55), (0.06, 0.4, 0.35),
        "body_lt" if i % 2 else "body_dk", G, sym=True, bevel=0.0)
# racines enroulées en biais autour du corps
ring("RootA_", -0.35, 1.38, 0.9, 3.38, 0.0, G, tilt=0.25, mat="root")
ring("RootB_", 0.95, 1.2, 1.0, 3.08, 1.7, G, tilt=-0.3, mat="root_dk")
ring("RootC_", 2.15, 1.15, 0.95, 2.82, 3.1, G, tilt=0.2, mat="root")
# colonne dorsale verte
for i, (y, z, h) in enumerate(((-1.6, 3.3, 0.6), (-1.0, 3.3, 0.75), (-0.4, 3.3, 0.7), (0.2, 3.0, 0.7), (0.8, 3.0, 0.65),
                               (1.4, 2.95, 0.6), (2.0, 2.75, 0.55), (2.55, 2.65, 0.5))):
    spike(f"BackSpike{i}", (0, y, z), h, 0.34, G, lt=i % 2 == 1)
    box(f"BackMoss{i}", (0, y + 0.05, z + 0.02), (0.9, 0.5, 0.08), "moss" if i % 2 else "moss_lt", G, bevel=0.0)
for i, (x, y) in enumerate(((0.7, -0.6), (-0.8, 0.5), (0.6, 1.5), (-0.5, 2.3), (0.95, 0.4))):
    mushroom(f"BodyMush{i}", (x, y, 3.0 if y < 1.7 else 2.72), 0.17, G)
# champignons qui flottent autour du dragon (planche)
for i, p in enumerate(((2.0, -2.0, 1.6), (-2.1, -1.6, 2.2), (2.4, 0.9, 0.9), (-2.3, 1.8, 1.2), (1.3, -2.7, 0.7),
                       (-1.5, -2.6, 3.2))):
    mushroom(f"FloatMush{i}", p, 0.16, G)

# ---------------- COU ET TÊTE (cou court et épais, tête horizontale gueule ouverte) ----------------
G = "Head_Grp"
# cou plus haut que le crâne n'est placé ci-dessous : toute la tête est remontée de HEAD_LIFT après coup
# (relevé des silhouettes de la planche : sommet du crâne aux 2/3 de la hauteur totale)
HEAD_LIFT = Vector((0, -0.15, 0.95))
NECK_TOP = Vector((0, -2.25, 4.25)) + HEAD_LIFT
chain("Neck", [(0, -1.4, 2.9), (0, -2.0, 3.95), tuple(NECK_TOP)], [1.75, 1.55], "body", G)
# plaques vertes sous le cou (suite du ventre rayé)
nd = (NECK_TOP - Vector((0, -1.4, 2.9)))
ang = math.atan2(-nd.y, nd.z)
nrm = Vector((0, -math.cos(ang), -math.sin(ang)))
for i in range(5):
    t = 0.08 + i * 0.2
    c = Vector((0, -1.4, 2.9)) + nd * t + nrm * (0.86 + (i % 2) * 0.03)
    box(f"NeckPlate{i}", tuple(c), (1.55 - t * 0.2, 0.12, 0.4), "belly" if i % 2 else "belly_lt", G,
        rot=(math.degrees(ang), 0, 0), bevel=0.0)
for i, t in enumerate((0.35, 0.75)):
    c = Vector((0, -1.4, 2.9)) + nd * t - nrm * 0.7
    spike(f"NeckSpike{i}", tuple(c), 0.55 - i * 0.05, 0.3 - i * 0.02, G, tilt=40 + i * 5, lt=i == 1)
NECK_OBJECTS = {o.name for o in vk.GROUPS[G].children}
# crâne large
box("Head", (0, -2.95, 4.55), (2.0, 1.9, 1.3), "body", G)
box("HeadTop", (0, -2.85, 5.22), (1.6, 1.4, 0.1), "body_lt", G, bevel=0.0)
box("Snout", (0, -4.3, 4.75), (1.4, 1.1, 0.7), "body", G)
box("SnoutTop", (0, -4.25, 5.13), (1.0, 0.95, 0.1), "body_lt", G, bevel=0.0)
box("Nostril", (0.32, -4.86, 4.9), (0.16, 0.04, 0.1), "body_dk", G, sym=True, bevel=0.0)
box("UpperLip", (0, -4.3, 4.36), (1.36, 1.05, 0.12), "body_dk", G, bevel=0.0)
for i, y in enumerate((-3.85, -4.2, -4.55, -4.78)):
    box(f"Fang{i}", (0.6, y, 4.2), (0.12, 0.12, 0.3 if i in (0, 3) else 0.2), "tooth", G, sym=True, bevel=0.0)
box("Mouth", (0, -3.95, 4.08), (1.2, 1.3, 0.35), "root_dk", G, bevel=0.0)
box("Jaw", (0, -3.85, 3.72), (1.35, 1.6, 0.35), "body_dk", G, rot=(-14, 0, 0))
box("JawBelly", (0, -3.7, 3.52), (1.0, 1.3, 0.06), "belly", G, rot=(-14, 0, 0), bevel=0.0)
for i, y in enumerate((-4.0, -4.35)):
    box(f"LowFang{i}", (0.5, y, 4.0 + (y + 4.0) * 0.25), (0.11, 0.11, 0.22), "tooth", G, sym=True, bevel=0.0)
box("Eye", (0.55, -3.92, 4.85), (0.5, 0.06, 0.16), "eye", G, rot=(0, -10, 0), sym=True, bevel=0.0)
box("Brow", (0.55, -3.85, 5.12), (0.8, 0.5, 0.3), "body_dk", G, rot=(0, -14, 0), sym=True)
box("Cheek", (1.02, -2.9, 4.4), (0.12, 1.3, 0.85), "body_dk", G, sym=True)
box("CheekSpike", (1.2, -2.4, 4.35), (0.55, 0.2, 0.2), "moss", G, rot=(0, 0, -30), sym=True)
box("CheekSpike2", (1.12, -2.25, 4.0), (0.42, 0.16, 0.16), "moss_lt", G, rot=(0, 20, -45), sym=True)
# petites touffes turquoise sur le front
for i, p in enumerate(((0.35, -3.45, 5.3), (-0.35, -3.45, 5.3), (0.0, -3.0, 5.33), (0.6, -2.6, 5.3), (-0.6, -2.6, 5.3))):
    box(f"Tuft{i}", p, (0.16, 0.16, 0.16), "mush", G, rot=(0, 0, 45), bevel=0.0)
# ramure de racines très touffue
BR = [
    ("Antler", [(0.45, -2.6, 5.15), (0.7, -2.55, 5.8), (1.1, -2.45, 6.4), (1.45, -2.35, 7.0), (1.6, -2.3, 7.6)],
     [0.26, 0.22, 0.17, 0.13], "root"),
    ("AntlerB", [(0.7, -2.55, 5.8), (1.3, -2.75, 6.0), (1.85, -2.85, 6.4), (2.2, -2.85, 6.85)], [0.16, 0.13, 0.1],
     "root_dk"),
    ("AntlerC", [(1.1, -2.45, 6.4), (0.75, -2.5, 6.9), (0.65, -2.55, 7.45)], [0.13, 0.1], "root"),
    ("AntlerD", [(1.45, -2.35, 7.0), (1.95, -2.4, 7.25), (2.3, -2.4, 7.6)], [0.11, 0.09], "root_dk"),
    ("AntlerE", [(1.85, -2.85, 6.4), (2.4, -2.9, 6.45), (2.7, -2.9, 6.7)], [0.1, 0.08], "root"),
    ("AntlerF", [(0.55, -2.3, 5.4), (0.9, -1.9, 5.8), (1.1, -1.6, 6.35)], [0.14, 0.11], "root_dk"),
    ("AntlerG", [(1.6, -2.3, 7.6), (1.5, -2.3, 8.05)], [0.09], "root"),
]
for nm, pts, th, m in BR:
    chain(nm, pts, th, m, G, sym=True)
box("AntlerMoss", (1.1, -2.45, 6.45), (0.32, 0.32, 0.12), "moss", G, sym=True, bevel=0.0)
box("AntlerMoss2", (1.85, -2.85, 6.45), (0.26, 0.26, 0.1), "moss_lt", G, sym=True, bevel=0.0)
for i, p in enumerate(((1.5, -2.3, 8.07), (0.65, -2.55, 7.47), (2.3, -2.4, 7.62), (2.7, -2.9, 6.72),
                       (2.2, -2.85, 6.87), (1.1, -1.6, 6.37))):
    mushroom(f"AntlerMush{i}", p, 0.16, G)
    mushroom(f"AntlerMushR{i}", (-p[0], p[1], p[2]), 0.16, G)
for o in vk.GROUPS["Head_Grp"].children:
    if o.name not in NECK_OBJECTS:
        o.location += HEAD_LIFT

# ---------------- AILES (levées depuis les épaules, membrane en festons) ----------------
for side, sx in (("L", 1), ("R", -1)):
    G = f"Wing{side}_Grp"
    S_, W = Vector((1.1 * sx, -0.2, 3.2)), Vector((2.4 * sx, 0.25, 6.6))
    # ailes inclinées vers l'arrière (~40°) : larges de face comme de profil (planche)
    tips = [Vector((4.1 * sx, 0.9, 7.2)), Vector((5.0 * sx, 1.7, 5.8)), Vector((5.0 * sx, 2.5, 4.1)),
            Vector((4.2 * sx, 3.1, 2.5)), Vector((1.8 * sx, 2.0, 2.5))]
    chain(f"WingArm{side}", [tuple(S_), (1.9 * sx, -0.05, 5.1), tuple(W)], [0.46, 0.38], "body_dk", G)
    chain(f"WingArmRoot{side}", [(1.35 * sx, -0.45, 3.6), (1.9 * sx, -0.3, 4.7), (2.25 * sx, 0.0, 6.1)], 0.12,
          "root", G)
    box(f"WingClaw{side}", (2.45 * sx, 0.2, 7.0), (0.2, 0.2, 0.6), "claw", G, rot=(0, -15 * sx, 0))
    for i, t in enumerate(tips[:4]):
        chain(f"WingFinger{side}{i}", [tuple(W), tuple(t)], 0.19, "body_dk", G)
        box(f"WingTip{side}{i}", tuple(t), (0.18, 0.18, 0.18), "claw", G)
    poly = [W] + tips + [S_]
    # membrane allégée pour Roblox (1 bloc = 1 Part) : tuiles d'éventail entre deux doigts ; le bord se creuse en
    # festons entre les doigts (pointes au bout de chaque doigt) ; tuiles décalées en profondeur une sur deux
    N = 5
    n = 0
    for a, b in zip(poly[1:], poly[2:]):
        span = max((a - W).length, (b - W).length)
        soft = b == S_ or a == tips[-1]
        nrm = (a - W).cross(b - W).normalized()
        if nrm.y < 0:
            nrm = -nrm
        orient = Vector((0, 1, 0)).rotation_difference(nrm)
        for u in range(N):
            for v in range(N - u):
                fu, fv = (u + 0.4) / N, (v + 0.4) / N
                tot = fu + fv
                dip = (0.12 if soft else 0.4) * math.sin(math.pi * fv / tot)
                if tot > 1.0 - dip:
                    continue
                edge = tot > 0.8 - dip
                cell = span / N * (0.95 if edge else 1.15)
                p = W + (a - W) * fu + (b - W) * fv + nrm * (0.07 if (u + v + n) % 2 else 0)
                m = "wing_edge" if edge else rnd.choice(("wing", "wing", "wing_lt", "wing_dk", "wing_lt"))
                q = orient @ Quaternion((0, 1, 0), math.radians(rnd.uniform(-12, 12)))
                box(f"Membrane{side}{n}", tuple(p), (cell, 0.06, cell), m, G,
                    rot=tuple(math.degrees(x) for x in q.to_euler()), bevel=0.0)
                n += 1
    mushroom(f"WingMush{side}", (2.4 * sx, 0.25, 6.7), 0.2, G)

# ---------------- PATTES (courtes et massives, accroupi) ----------------
G = "Legs_Grp"
for side, sx in (("L", 1), ("R", -1)):
    box(f"FrontArm{side}", (1.42 * sx, -1.2, 1.55), (0.95, 1.05, 1.45), "body", G)
    box(f"FrontArmPlate{side}", (1.91 * sx, -1.2, 1.75), (0.05, 0.7, 0.6), "body_lt", G, bevel=0.0)
    box(f"FrontLeg{side}", (1.45 * sx, -1.45, 0.55), (0.8, 0.85, 0.85), "body_dk", G)
    box(f"FrontFoot{side}", (1.45 * sx, -1.75, 0.17), (1.05, 1.2, 0.34), "body", G)
    chain(f"LegRoot{side}", [(1.95 * sx, -1.9, 0.35), (1.95 * sx, -1.0, 0.75), (0.95 * sx, -0.65, 1.1),
                             (0.95 * sx, -1.75, 1.6), (1.95 * sx, -1.5, 2.15)], 0.13, "root", G)
    box(f"Thigh{side}", (1.25 * sx, 2.0, 1.4), (1.0, 1.5, 1.55), "body_dk", G)
    chain(f"ThighRoot{side}", [(1.8 * sx, 1.3, 0.75), (1.8 * sx, 2.0, 1.6), (1.8 * sx, 2.7, 1.25),
                               (1.7 * sx, 2.75, 0.45)], 0.13, "root_dk", G)
    box(f"Shin{side}", (1.3 * sx, 2.4, 0.5), (0.75, 0.8, 0.8), "body", G, rot=(-10, 0, 0))
    box(f"HindFoot{side}", (1.3 * sx, 2.0, 0.16), (1.0, 1.3, 0.32), "body_dk", G)
    for j, dx in enumerate((-0.32, 0.0, 0.32)):
        box(f"FrontClaw{side}{j}", ((1.45 + dx) * sx, -2.45, 0.12), (0.17, 0.3, 0.2), "claw", G)
        box(f"HindClaw{side}{j}", ((1.3 + dx) * sx, 1.27, 0.12), (0.16, 0.28, 0.18), "claw", G)

# ---------------- QUEUE (chaîne de segments) ----------------
for i in range(len(TAIL) - 1):
    G = f"Tail{i}_Grp"
    t = 1.2 - i * 0.15
    chain(f"Tail{i}_", [TAIL[i], TAIL[i + 1]], t, "body" if i % 2 else "body_dk", G)
    mid = (Vector(TAIL[i]) + Vector(TAIL[i + 1])) / 2
    spike(f"TailSpike{i}", (mid.x, mid.y, mid.z + t * 0.42), 0.6 - i * 0.05, t * 0.3, G, tilt=50, lt=i % 2 == 1)
    box(f"TailBelly{i}", (mid.x, mid.y, mid.z - t * 0.5 - 0.02), (t * 0.6, t * 0.7, 0.05), "belly", G, bevel=0.0)
    if i in (1, 3):
        chain(f"TailRing{i}_", [(mid.x + t * 0.55, mid.y - 0.2, mid.z - t * 0.4), (mid.x + t * 0.58, mid.y, mid.z + t * 0.2),
                                (mid.x - t * 0.58, mid.y + 0.2, mid.z + t * 0.2)], 0.12, "root", G)
G = f"Tail{len(TAIL) - 2}_Grp"
tip = TAIL[-1]
# bout de queue : lame verte + racines + champignon lumineux
box("TailBlade", (tip[0], tip[1] - 0.1, tip[2] + 0.25), (0.16, 0.7, 0.7), "moss_lt", G, rot=(30, 0, 0))
for j, d in enumerate(((0.3, -0.25, 0.3), (-0.25, -0.3, 0.35), (0.25, 0.25, 0.15))):
    chain(f"TailRoot{j}_", [tip, (tip[0] + d[0], tip[1] + d[1], tip[2] + d[2]),
                            (tip[0] + d[0] * 1.6, tip[1] + d[1] * 1.8, tip[2] + d[2] * 1.4)], [0.14, 0.1], "root", G)
mushroom("TailMush", (tip[0], tip[1], tip[2] + 0.45), 0.24, G)

vk.ground()

# ---------------- EFFETS ----------------
ring = vk.group("FX_RuneRing", (0, 0.2, 3.0), fx=True)
ring["hidden"] = True
ring["base_scale"] = [1.0, 1.0, 1.0]
for i in range(12):
    a = i / 12 * math.tau
    box(f"FX_Rune{i}", (math.cos(a) * 3.2, 0.2 + math.sin(a) * 3.2, 3.0 + 0.4 * math.sin(a * 3)), (0.2, 0.2, 0.2),
        "fx_rune", "FX_RuneRing", rot=(45, 45, 0), bevel=0.0)
ring.scale = (0, 0, 0)
leaves = vk.fx_burst("FX_LeafGust", (0, 0.5, 3.0), 26, 0.2, "fx_leaf", radius=3.8, spread_z=1.6, seed=1)
leaves2 = vk.fx_burst("FX_LeafGust2", (0, 0.5, 3.2), 22, 0.17, "fx_sap", radius=3.2, spread_z=1.4, seed=2)
shock = vk.group("FX_Shockwave", (1.6, 5.4, 0.05), fx=True)
shock["hidden"] = True
shock["base_scale"] = [1.0, 1.0, 1.0]
for i in range(20):
    a = i / 20 * math.tau
    box(f"FX_Wave{i}", (1.6 + math.cos(a) * 1.4, 5.4 + math.sin(a) * 1.4, 0.08), (0.5, 0.16, 0.16), "fx_sap",
        "FX_Shockwave", rot=(0, 0, math.degrees(a) + 90), bevel=0.0)
shock.scale = (0, 0, 0)
vines = vk.fx_burst("FX_Vines", (1.6, 5.4, 0.4), 12, 0.16, "moss_lt", radius=2.0, spread_z=0.4, seed=3)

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
k(shock, "Attack", 40, scl=(4.0, 4.0, 1), interp="CONSTANT")
k(shock, "Attack", 41, scl=(0, 0, 0))
vk.fx_pop(vines, "Attack", 26, 42, grow=2.2, rise=(0, 0, 1.0), spin=(0, 0, 40))

vk.finalize_anim()
vk.studio()
if RENDER:
    vk.render_views(OUT, ("front", "side", "back", "front34", "back34"))
if ANIM:
    vk.anim_sheet(OUT, pad=1.2)
vk.save(OUT, "primordial_wyrm.blend")
