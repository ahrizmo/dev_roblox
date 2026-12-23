"""Shard-Chameleon (Peu commun) : caméléon taillé dans des éclats de cristal violet, casque pointu, queue en spirale.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_shard_chameleon.py -- --out assets\\monsters\\shard_chameleon [--norender] [--noanim]
Coordonnées en pixels de la planche agrandie 2 fois (mesh_kit, desert_kit, void_kit) ; exporté par export_monster_mesh.py.
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import desert_kit as dk  # noqa: E402
import mesh_kit as mk  # noqa: E402
import void_kit as vo  # noqa: E402
import voxel_kit as vk  # noqa: E402
from desert_kit import cell, noise  # noqa: E402
from mathutils import Vector  # noqa: E402
from voxel_kit import k  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/shard_chameleon")

HEX = {
    "dp": "231c50", "base": "3a3080", "mid": "5548a0", "blue": "6370b0", "sky": "8fb4dc", "vio": "7e4da4", "pink": "c078d2", "rose": "e6a8ee", "pale": "ecd4f4", "ink": "0c0818", "claw": "e0b4ee", "iris": "b65ed8",
    "iris_lt": "e29cf4", "white": "ffffff",
}
GLOW = {"spark": ("ffd8ff", 1.6), "fx_shard": ("d88af0", 0.8)}
mk.setup("ShardChameleon", HEX, GLOW, px_height=410, height=2.4, texel=0.05, seed=52)
rnd = random.Random(8)
mk.group("Torso_Grp", (0, 30, 200))
mk.group("Head_Grp", (0, -90, 235))
mk.group("Tail0_Grp", (0, 150, 150))
mk.group("Tail1_Grp", (-60, 236, 40), "Tail0_Grp")
LEGS = {"FL": (1, -50), "FR": (-1, -50), "BL": (1, 112), "BR": (-1, 112)}
for key, (sx, y) in LEGS.items():
    mk.group(f"Leg{key}_Grp", (92 * sx, y, 200 if key[0] == "F" else 165))


def shard(x, y, z, dark=0.0, edges=()):
    """Reflets de cristal : facettes bleu nuit aux arêtes claires, quelques plaques bleues ou roses à bords en pixels."""
    if any(abs(y - e) < 5 for e in edges) and cell(30, x, z, y) > 0.3:
        return "vio" if cell(20, x, z) > 0.45 else "blue"
    jx, jz = 6 * cell(10, y, z), 6 * cell(10, x, y)  # bords dentelés
    q = (x + jx + 9, y + jz, z + jx)
    a, b = cell(48, *q), cell(48, *q, 7)  # une teinte par plaque
    if a > 0.87 - dark * 0.2:
        return "sky" if b > 0.6 else "blue"
    if a < 0.09:
        return "pink" if b > 0.5 else "vio"
    return mk.mix("dp", "mid", max(0, 0.1 + 0.9 * cell(58, x, y, z) - dark))


def ring(hw, z0, z1, rw, y=0.0):
    h = z1 - z0
    r = [(rw * 0.9, z0), (hw * 0.84, z0 + h * 0.2), (hw, z0 + h * 0.5), (hw * 0.84, z0 + h * 0.8), (rw, z1)]
    return r + [(-x, z) for x, z in reversed(r)]


EDGES = (150, 100, 30, -40)
# ---------------- CORPS ----------------
G = "Torso_Grp"
BODY = [(178, 34, 100, 178, 14), (150, 62, 96, 228, 22), (100, 92, 98, 288, 34), (30, 112, 104, 318, 40), (-40, 108, 112, 322, 40), (-96, 84, 132, 306, 34)]
vo.along("Body", G, [(y, ring(hw, a, b, rw)) for y, hw, a, b, rw in BODY], lambda x, y, z: shard(x, y, z, 0 if z > 150 else 0.35, EDGES), px=9)
for i, (y, z, s, a) in enumerate(((-84, 312, 40, 0.3), (-40, 322, 46, 0.35), (10, 320, 48, 0.4), (58, 308, 46, 0.5), (100, 284, 42, 0.65), (134, 250, 38, 0.9), (160, 212, 32, 1.1), (178, 172, 26, 1.3))):
    mk.spike(f"Ridge{i}", (0, y, z - 10), (0, a, 1), s, s * 0.9, "vio", "rose", G)
for i, (y, z, s) in enumerate(((-10, 262, 34), (34, 232, 40), (76, 206, 34), (66, 258, 32), (112, 226, 28), (2, 206, 26), (-52, 246, 28))):  # éclats incrustés dans les flancs
    x = 102 - abs(z - 212) * 0.36 - max(0, y - 40) * 0.24
    mk.spike(f"Stud{i}", (x, y, z), (1, 0.05, 0.3), 24, s, "blue", "pale", G, belly=0.12, sym=True)

# ---------------- TÊTE ----------------
G = "Head_Grp"


def face(x, y, z):
    if y < -307.5:
        return "vio"
    if 184 < z < 193 and y < -110:
        return "ink"
    if (193 < z < 202 or 175 < z < 184) and y < -110:
        return "vio" if cell(16, x, y) > 0.35 else "pink"
    if z > 215 and abs(x) < 60 and cell(34, abs(x), y, z) > 0.5:
        return "sky" if cell(34, abs(x), y, z) > 0.75 else "blue"
    if z > 270 and cell(26, x, y, z) < 0.2:
        return "pink"
    return shard(x, y, z, 0, (-130, -190, -246, -290))


HEAD = [(-78, 104, 166, 326, 50), (-130, 108, 144, 334, 56), (-180, 92, 136, 318, 52), (-246, 82, 138, 284, 44), (-288, 72, 146, 246, 38), (-308, 58, 158, 226, 32)]
vo.along("Skull", G, [(y, ring(hw, a, b, rw)) for y, hw, a, b, rw in HEAD], face, px=9)
mk.hull("Casque", [(98, -86, 296), (-98, -86, 296), (88, -196, 296), (-88, -196, 296), (30, -236, 288), (-30, -236, 288), (0, -70, 410), (0, -100, 404), (62, -74, 352), (-62, -74, 352), (54, -130, 348), (-54, -130, 348)], "base", G, col_top="mid")
for sx in (1, -1):  # facettes claires et bord dentelé du casque
    mk.hull(f"Fac{sx}", [(12 * sx, -196, 322), (60 * sx, -170, 322), (52 * sx, -124, 353), (12 * sx, -112, 396), (30 * sx, -150, 352)], "blue", G, col_top="sky")
    for i, (x, y, z, s) in enumerate(((108, -90, 300, 32), (88, -82, 330, 30), (66, -76, 356, 28), (36, -74, 384, 26))):
        mk.spike(f"Edge{sx}{i}", (x * sx * 0.92, y, z), (0.75 * sx, -0.1, 0.65), s * 0.75, 30, "vio", "pink", G)
    for i, (x, y, z, s) in enumerate(((74, -204, 304, 26), (62, -234, 286, 24), (50, -262, 264, 22), (36, -286, 244, 18))):  # arcade jusqu'au museau
        mk.spike(f"Brow{sx}{i}", (x * sx, y, z - 4), (0.4 * sx, -0.5, 1), s * 0.8, 30, "vio", "rose", G)
    for i, (y, z) in enumerate(((-110, 158), (-150, 146), (-190, 142), (-232, 146), (-268, 154))):  # barbe d'éclats
        mk.spike(f"Beard{sx}{i}", ((74 - i * 6) * sx, y, z + 6), (0.25 * sx, -0.1, -1), 32, 26, "vio", "pink", G)
    mk.cbox(f"Nost{sx}", (20 * sx, -307, 208), (9, 6, 11), "ink", G, ch=0)
    mk.cbox(f"NostB{sx}", (46 * sx, -286, 210), (8, 12, 11), "ink", G, ch=0)
    # oeil : orbite, globe, iris, pupille fendue
    o, d = Vector((72 * sx, -208, 250)), Vector((0.66 * sx, -0.75, 0.03)).normalized()
    mk.ball(f"Orbit{sx}", tuple(o), 48, "ink", G, col_top="dp")
    mk.ball(f"Globe{sx}", tuple(o + d * 12), 42, "iris", G, col_top="iris_lt")
    r = tuple(math.degrees(v) for v in d.to_track_quat("X", "Z").to_euler())
    mk.cbox(f"IrisB{sx}", tuple(o + d * 50), (10, 36, 38), "iris_lt", G, rot=r, ch=4, col_top="rose")
    mk.cbox(f"Pupil{sx}", tuple(o + d * 55), (6, 15, 33), "ink", G, rot=r, ch=0)
    mk.cbox(f"Shine{sx}", tuple(o + d * 58 + Vector((0, -5, 9))), (4, 7, 9), "spark", G, rot=r, ch=0, glow="spark")
mk.cbox("LipT", (0, -309, 198), (92, 6, 9), "pink", G, ch=0)
mk.cbox("LipM", (0, -310, 188), (98, 6, 9), "ink", G, ch=0)
mk.cbox("LipB", (0, -309, 179), (90, 6, 8), "vio", G, ch=0)
mk.spike("Chin", (0, -270, 160), (0, -0.1, -1), 44, 34, "vio", "rose", G)
for i, (y, z) in enumerate(((-210, 304), (-240, 280), (-268, 256))):
    mk.spike(f"Nose{i}", (0, y, z + 8), (0, -0.5, 1), 30, 26, "vio", "rose", G)

# ---------------- PATTES ----------------
for key, (sx, y) in LEGS.items():
    g = f"Leg{key}_Grp"
    if key[0] == "F":
        pts = [(88 * sx, -52, 226), (126 * sx, -22, 116), (138 * sx, -92, 30)]
        size, ty = [(44, 56), (43, 50), (34, 34)], -92
    else:
        pts = [(84 * sx, 128, 190), (122 * sx, 72, 122), (130 * sx, 124, 28)]
        size, ty = [(48, 68), (46, 56), (34, 36)], 112
    vo.limb(f"Limb{key}", g, pts, size, shard, px=11, e=4)
    mk.cbox(f"Foot{key}", (138 * sx, ty - 14, 14), (62, 74, 28), "base", g, ch=7, col_top="mid")
    for i, tx in enumerate((-26, 0, 26)):
        mk.cbox(f"Toe{key}{i}", ((138 + tx) * sx, ty - 54, 12), (19, 36, 24), "vio", g, ch=5, col_top="mid")
        mk.cbox(f"Claw{key}{i}", ((138 + tx) * sx, ty - 76, 9), (15, 18, 18), "claw", g, ch=4, taper=(0.7, 0.7), col_top="pale")

# ---------------- QUEUE EN SPIRALE ----------------
def tail(x, y, z):
    r = cell(13, x, y, z)
    return "pink" if r > 0.9 else "vio" if r > 0.66 or z % 40 < 8 else shard(x, y, z)


T = [(0, 140, 150), (-6, 186, 84), (-60, 236, 34), (-118, 278, 32), (-162, 306, 74), (-168, 308, 128), (-134, 286, 166), (-88, 256, 166), (-62, 238, 134), (-72, 246, 102), (-102, 266, 94), (-116, 274, 118)]
vo.limb("TailA", "Tail0_Grp", T[:4], [(46, 40), (36, 34), (28, 26), (25, 23)], tail, px=11, e=2.2)
vo.limb("TailB", "Tail1_Grp", T[2:], [(28, 26), (25, 23), (22, 21), (20, 19), (17, 17), (15, 15), (13, 13), (11, 11), (9, 9), (7, 7)], tail, px=10, e=2.2)
for i, (p, d) in enumerate((((0, 172, 128), (0, 1, 0.7)), ((-24, 208, 80), (0.2, 1, 0.5)))):
    mk.spike(f"TSpike{i}", p, d, 34, 26, "vio", "rose", "Tail0_Grp")

vk.ground()
# ---------------- ANIMATIONS ----------------
fx = vk.fx_burst("FX_Shards", (0, -2.0, 1.1), 20, 0.1, "fx_shard", radius=0.8, spread_z=0.5, seed=2)
dk.anim_walk({"LegFL_Grp": 0, "LegBR_Grp": 0.08, "LegFR_Grp": 0.5, "LegBL_Grp": 0.58}, amp=20, bob=0.05)
for sg, amp in (("Move", 6), ("Idle", 5)):
    dk.anim_sway("Tail0_Grp", sg, amp, axis=2)
    dk.anim_sway("Tail1_Grp", sg, amp * 1.6, axis=2, phase=-0.15)
    dk.anim_sway("Head_Grp", sg, 5, axis=2, phase=0.25)
dk.anim_hook("Head_Grp", 0.6)
dk.anim_attack("Head_Grp", lunge=0.8, fx=fx)
mk.done(OUT, "shard_chameleon.blend", RENDER, ANIM)
