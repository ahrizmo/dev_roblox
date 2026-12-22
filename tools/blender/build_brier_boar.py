"""Brier-Boar (Épique) : sanglier violet-noir enserré de ronces, épines vertes, baies, défenses, au plus près de la planche.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_brier_boar.py -- --out assets\\monsters\\brier_boar [--norender] [--noanim]
Coordonnées en pixels de la planche (mesh_kit) ; exporté en maillages par export_monster_mesh.py.
Animations (48 images chacune) : Move (galop lourd, terre soulevée), Idle (gratte le sol, secoue la tête, ronces
qui frémissent), Hook (s'ancre, glisse en labourant, puis rue en étant tracté), Attack (coup de boutoir, épines).
"""

import math
import os
import random
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
from voxel_kit import k, km  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/brier_boar")

HEX = {
    "fur": "3a304c", "fur_dk": "2a2239", "fur_lt": "4b3f63", "fur_hi": "5d4f77", "ink": "120e18",
    "vine": "654a46", "vine_lt": "7f6259", "vine_dk": "432f2c",
    "th_b": "2b6b3c", "th_t": "8bdc86", "ivy": "2a6b45", "ivy_t": "3f9a5c",
    "berry": "c93a63", "grape": "7643d6",
    "tusk": "e2d6c0", "tusk_dk": "a89883", "hoof": "5a4a60", "hoof_dk": "3c3044",
    "dirt": "6a4a30", "thorn_lt": "62c64c",
}
GLOW = {
    "eye": ("ff4a1c", 3.0),
    "eye_hot": ("ffb27a", 4.0),
    "fx_thorn": ("7ae05a", 1.4),
}
mk.setup("BrierBoar", HEX, GLOW, px_height=435, height=2.66, texel=0.055, seed=31)
rnd = random.Random(5)

mk.group("Torso_Grp", (0, 0, 200))
mk.group("Thorns_Grp", (0, 0, 235), "Torso_Grp")
mk.group("Head_Grp", (0, -125, 225))
mk.group("LegFL_Grp", (86, -50, 150))
mk.group("LegFR_Grp", (-86, -50, 150))
mk.group("LegBL_Grp", (82, 205, 160))
mk.group("LegBR_Grp", (-82, 205, 160))
mk.group("Tail_Grp", (0, 256, 262))

# ---------------- CORPS : tonneau à facettes, bosse des épaules ----------------
G = "Torso_Grp"
#      y, bas, haut, demi-largeur
PROF = ((-158, 128, 318, 98), (-110, 108, 356, 126), (-45, 98, 386, 142), (20, 95, 392, 146), (90, 97, 373, 142),
        (160, 103, 341, 134), (218, 116, 312, 122), (258, 142, 288, 98), (272, 170, 262, 70))
rings = []
for y, lo, hi, w in PROF:
    ring = []
    for j in range(14):
        a = (j + 0.5) / 14 * math.tau
        c, s = math.cos(a), math.sin(a)
        n = (abs(c) ** 2.7 + abs(s) ** 2.7) ** (-1 / 2.7)
        ring.append((c * n * w, y, (lo + hi) / 2 + s * n * (hi - lo) / 2))
    rings.append(ring)
body = mk.loft("Body", rings, lambda i, j: mk.mix("fur_dk", "fur", min(1, max(0, math.sin((j + 0.5) / 14 * math.tau) + 0.7))), G,
               facet=0.16)
# plaques de pelage taillées à la hache
hit = mk.surface(body)
for i in range(26):
    side = 1 if i % 2 else -1
    y, z = rnd.uniform(-120, 225), rnd.uniform(130, 330)
    p, n = hit((600 * side, y, z), (-side, 0, 0))
    if p is None:
        continue
    yaw = math.degrees(math.atan2(n.y, n.x * side)) * side
    pitch = math.degrees(math.asin(max(-1, min(1, n.z))))
    mk.cbox(f"Plate{i}", tuple(p), (12, rnd.uniform(40, 80), rnd.uniform(28, 50)), rnd.choice(("fur", "fur_lt", "fur_dk")), G,
            rot=(0, -pitch * side, yaw), ch=5)
for i, (y, w) in enumerate(((-120, 60), (-70, 70), (-10, 78), (50, 74), (110, 66), (170, 58), (220, 50))):
    p, _ = hit((0, y, 600), (0, 0, -1))
    mk.cbox(f"Spine{i}", (0, y, p.z), (w, 66, 20), "fur_lt" if i % 2 else "fur", G, rot=((-12, -8, -2, 8, 14, 20, 26)[i] * -1, 0, 0), ch=6)

# ---------------- PATTES ----------------
LEG = {}
for key, x, y in (("FL", 86, -50), ("FR", -86, -50), ("BL", 82, 212), ("BR", -82, 212)):
    G = f"Leg{key}_Grp"
    sx = 1 if x > 0 else -1
    if key[0] == "F":
        a = mk.cbox(f"Upper{key}", (x, y, 128), (92, 112, 110), "fur_dk", G, ch=16, taper=(1.05, 1.1), col_top="fur")
        b = mk.cbox(f"Lower{key}", (x, y - 4, 66), (80, 82, 70), "fur_dk", G, ch=10, taper=(1.05, 1.1))
        hy = y - 10
    else:
        a = mk.hull(f"Upper{key}", [(x + dx * 46, yy, z) for dx in (-1, 1) for yy, z in (
            (140, 200), (236, 230), (262, 180), (250, 110), (150, 130), (190, 92))], "fur_dk", G, col_top="fur")
        b = mk.hull(f"Lower{key}", [(x + dx * 38, yy, z) for dx in (-1, 1) for yy, z in (
            (182, 130), (262, 126), (258, 78), (238, 34), (178, 34), (176, 80))], "fur_dk", G)
        hy = y - 6
    LEG[key] = a + b
    # sabot fendu
    for q, dx in ((0, -23), (1, 23)):
        mk.hull(f"Hoof{key}{q}", [(x + dx + a_ * 20, hy + b_, z) for a_ in (-1, 1) for b_, z in (
            (-56, 0), (44, 0), (-40, 40), (36, 40), (-56, 14))], "hoof_dk", G, col_top="hoof")
    mk.cbox(f"HoofMid{key}", (x, hy, 20), (10, 72, 34), "ink", G, ch=0)

# ---------------- RONCES (relevées sur la vue de profil : x image, y image) ----------------
G = "Torso_Grp"


def side_path(pts):
    return [(0, px - 890, 517 - py) for px, py in pts]


SIDE_VINES = [
    [(868, 232), (838, 258), (795, 282), (822, 320), (822, 362), (858, 380), (882, 405)],
    [(1148, 250), (1090, 232), (1050, 268), (985, 285), (965, 330), (935, 375), (890, 372), (862, 345)],
    [(855, 215), (905, 205), (950, 225), (1000, 240)],
    [(945, 152), (1000, 162), (1060, 195), (1105, 190)],
    [(1135, 290), (1060, 292), (1050, 335), (1030, 385)],
    [(925, 296), (938, 345), (908, 376)],
    [(790, 250), (830, 200), (862, 168)],
    [(1010, 290), (1000, 350), (1020, 400)],
]
VINE_PTS = []
for sx, ax in ((1, "x+"), (-1, "x-")):
    for i, pts in enumerate(SIDE_VINES):
        P = mk.on(hit, side_path(pts), ax, out=9, steps=2)
        if len(P) > 2:
            mk.tube(f"Vine{ax[1]}{i}", P, [10, 14, 14, 14, 10], "vine", G, sides=6, sub=2, col2="vine_lt")
            VINE_PTS += [(p, sx) for p in P]
# dessus : ronces le long de l'échine et en travers
for i, pts in enumerate(([(34, -140), (42, -60), (30, 20), (46, 100), (30, 170), (44, 235)], [(-36, -140), (-28, -70), (-46, 0), (-30, 80), (-44, 160), (-34, 235)],
                         [(-90, -70), (-40, -30), (30, -45), (90, -10)], [(-95, 90), (-30, 120), (40, 100), (95, 140)],
                         [(-90, 180), (-20, 200), (60, 185), (92, 200)], [(80, -120), (88, -60), (74, 10), (90, 70)], [(-80, -120), (-88, -60), (-74, 10), (-90, 70)])):
    P = mk.on(hit, [(x, y, 0) for x, y in pts], "z+", out=8, steps=2)
    mk.tube(f"TopVine{i}", P, [9, 13, 13, 9], "vine", G, sides=6, sub=2, col2="vine_lt")
    VINE_PTS += [(p, 0) for p in P]
# croupe (vue de dos : x image, y image)
for i, pts in enumerate(([(258, 215), (250, 262), (258, 318), (300, 348), (318, 320)], [(372, 205), (392, 285), (345, 325), (322, 340)],
                         [(200, 215), (236, 292), (212, 372)], [(438, 215), (398, 290), (412, 372)])):
    P = mk.on(hit, [(-(x - 317) * 0.95, 0, 517 - y) for x, y in pts], "y+", out=6, steps=3)
    if len(P) > 2:
        mk.tube(f"RearVine{i}", P, [9, 13, 13, 9], "vine", G, sides=6, sub=2, col2="vine_lt")
        VINE_PTS += [(p, 2) for p in P]
# spirales autour des pattes
for key, x, y in (("FL", 86, -52), ("FR", -86, -52), ("BL", 82, 216), ("BR", -82, 216)):
    sx = 1 if x > 0 else -1
    for q in range(2):
        P = []
        for t in range(9):
            a = q * math.pi + t / 8 * math.tau * 0.85
            c, s = math.cos(a), math.sin(a)
            m = max(abs(c), abs(s))
            z = 152 - t * 13
            lean = 0 if key[0] == "F" else (z - 90) * 0.05
            P.append((x + sx * c / m * (50 if z > 90 else 45), y + s / m * (57 if z > 90 else 47) + lean, z + 6 * math.sin(t * 2 + q)))
        mk.tube(f"LegVine{key}{q}", P, [10, 13, 10], "vine", f"Leg{key}_Grp", sides=6, sub=2, col2="vine_lt")
        for t in (1, 3, 5, 7):
            p = P[t]
            d = (p[0] - x, p[1] - y, 6)
            if t % 2:
                mk.spike(f"LegThorn{key}{q}{t}", p, d, 30, 20, "th_b", "th_t", f"Leg{key}_Grp")
            else:
                mk.leaf(f"LegIvy{key}{q}{t}", p, (0.2, -0.3, -1), d, 28, 24, "ivy", "ivy_t", f"Leg{key}_Grp")

# ---------------- ÉPINES, LIERRE, BAIES ----------------
G = "Thorns_Grp"
for i, (px, base, top, w) in enumerate(((750, 196, 146, 36), (801, 172, 104, 42), (836, 148, 110, 30), (880, 146, 82, 50), (926, 150, 108, 34),
                                        (960, 150, 97, 44), (1024, 172, 130, 40), (1062, 192, 164, 28), (1122, 226, 204, 34))):
    y = px - 890
    p, n = hit((0, y, 600), (0, 0, -1))
    mk.spike(f"Crest{i}", (0, y, p.z - 4), (0, 0.32, 1), base - top + 34, w * 1.15, "th_b", "th_t", G, sides=5)
for i, (x, y, L) in enumerate(((52, -100, 62), (-52, -95, 62), (60, -30, 56), (-62, -20, 54), (58, 60, 48), (-56, 70, 50), (54, 140, 44), (-58, 130, 44),
                               (92, -80, 46), (-94, -84, 46), (50, 210, 40), (-50, 206, 40), (98, 30, 40), (-98, 40, 40))):
    p, n = hit((x, y, 600), (0, 0, -1))
    if p is not None:
        mk.spike(f"Top{i}", tuple(p), (n.x + x * 0.008, 0.25, n.z), L * 0.68, 26, "th_b", "th_t", G, sides=5)
for i in range(64):
    p, sx = VINE_PTS[(i * 37) % len(VINE_PTS)]
    c = (p[0], p[1] * 0.25, p[2] - 235)
    d = (sx if abs(sx) == 1 else c[0] * 0.01, 1 if sx == 2 else rnd.uniform(-0.4, 0.4), 1 if sx == 0 else rnd.uniform(-0.3, 0.6))
    if i % 5 < 3:
        mk.spike(f"Thorn{i}", p, d, rnd.uniform(26, 42), 22, "th_b", "th_t", G)
    else:
        mk.leaf(f"Ivy{i}", p, (rnd.uniform(-0.4, 0.4), rnd.uniform(-1, 1), -0.6), d, 34, 28, "ivy", "ivy_t", G)
CL = [((912, 176), "berry", 17), ((895, 262), "grape", 15), ((1012, 212), "grape", 15)]
for sx, ax in ((1, "+"), (-1, "-")):
    for i, ((px, py), m, r) in enumerate(CL):
        y, z = px - 890, 517 - py
        for q in range(5):  # lierre sous la grappe
            a = q / 5 * math.tau + 0.4
            p, n = hit((600 * sx, y + math.cos(a) * 14, z - 6 + math.sin(a) * 14), (-sx, 0, 0))
            mk.leaf(f"BIvy{ax}{i}{q}", tuple(p + n * 5), (0, math.cos(a), math.sin(a) - 0.3), n, 36, 28, "ivy", "ivy_t", G)
        spots = ((-0.9, 0.5), (0.9, 0.6), (0, -0.7), (-1.6, -0.6), (1.5, -0.7)) if m == "berry" else ((-1, 0), (1, 0), (0, 1.5), (0.1, -1.1))
        for q, (dy, dz) in enumerate(spots):
            p, n = hit((600 * sx, y + dy * r, z + dz * r), (-sx, 0, 0))
            mk.ball(f"Berry{ax}{i}{q}", tuple(p + n * r * 0.95), r * (1.08 if q % 2 else 0.98), m, G, col_top=mk.mix(m, "ffd0f0", 0.35))

# ---------------- TÊTE ----------------
G = "Head_Grp"
mk.cbox("Neck", (0, -128, 222), (196, 90, 190), "fur_dk", G, ch=26)
mk.hull("Skull", [(sx * x, y, z) for sx in (1, -1) for x, y, z in (
    (58, -120, 322), (92, -120, 280), (98, -170, 236), (100, -150, 150), (70, -212, 262), (52, -190, 304), (86, -215, 212), (84, -212, 150),
    (62, -130, 104), (60, -205, 104))], "fur_dk", G, col_top="fur")
mk.cbox("Cheek", (90, -178, 172), (32, 80, 88), "fur", G, ch=10, sym=True, rot=(0, 0, 8), taper=(0.9, 0.8))
mk.cbox("CheekLow", (74, -190, 126), (34, 62, 46), "fur_dk", G, ch=8, sym=True)
# front en gradins
for i, (y, z, w, h, d) in enumerate(((-150, 318, 84, 30, 60), (-182, 300, 74, 30, 48), (-204, 274, 64, 34, 34))):
    mk.cbox(f"Fore{i}", (0, y, z), (w, d, h), "fur_lt" if i % 2 == 0 else "fur", G, ch=7, rot=(-18, 0, 0))
    mk.cbox(f"ForeS{i}", (w / 2 + 16, y + 4, z - 12), (30, d, h), "fur", G, ch=6, rot=(-18, 16, 0), sym=True)
# arcades froncées
mk.hull("Brow", [(12, -232, 232), (12, -206, 236), (24, -238, 256), (24, -205, 262), (70, -232, 284), (70, -200, 290), (104, -212, 272),
                 (100, -184, 280), (104, -214, 250), (62, -236, 254), (40, -238, 236)], "fur", G, col_top="fur_hi", sym=True)
mk.hull("BrowTop", [(20, -224, 268), (62, -216, 300), (96, -196, 292), (60, -222, 286), (30, -200, 280), (70, -186, 306)], "fur_lt", G,
        col_top="fur_hi", sym=True)
# chanfrein et groin
for i, (y, z, w, h, d) in enumerate(((-222, 224, 54, 30, 40), (-236, 202, 72, 28, 46), (-246, 180, 86, 26, 52))):
    mk.cbox(f"Bridge{i}", (0, y, z), (w, d, h), ("fur_lt", "fur", "fur_lt")[i], G, ch=6, rot=(8, 0, 0), col_top="fur_hi")
mk.cbox("Muzzle", (0, -232, 138), (112, 96, 76), "fur", G, ch=12, col_top="fur_lt")
mk.hull("Groin", [(sx * x, y, z) for sx in (1, -1) for x, y, z in (
    (36, -292, 172), (58, -286, 142), (64, -288, 104), (52, -286, 92), (36, -262, 176), (62, -262, 142), (66, -262, 100), (50, -262, 90))],
    "fur", G, col_top="fur_hi")
mk.hull("Nostril", [(10, -293.5, 104), (36, -293.5, 104), (28, -293.5, 138), (15, -293.5, 142), (12, -284, 106), (34, -284, 106), (26, -284, 136)],
        "ink", G, sym=True)
mk.cbox("Lip", (0, -238, 92), (132, 92, 20), "fur_dk", G, ch=5)
mk.cbox("Jaw", (0, -206, 74), (124, 110, 28), "fur_dk", G, ch=8, taper=(1.05, 1.05))
# yeux de braise
mk.hull("Eye", [(36, -229, 212), (36, -222, 212), (42, -230, 232), (76, -226, 246), (82, -222, 240), (82, -222, 212), (76, -214, 212), (60, -230, 210)],
        "eye", G, sym=True, glow="eye")
mk.cbox("EyeHot", (57, -231, 223), (11, 4, 18), "eye_hot", G, ch=0, sym=True, glow="eye_hot")
mk.cbox("Lid", (60, -224, 206), (54, 22, 10), "fur_dk", G, ch=3, sym=True, rot=(0, -4, 6))
# oreilles
mk.hull("Ear", [(62, -176, 296), (104, -172, 262), (100, -140, 262), (64, -140, 300), (142, -178, 378), (134, -166, 372), (136, -180, 306), (88, -184, 340)],
        "fur_dk", G, col_top="fur", sym=True)
mk.hull("EarIn", [(76, -187, 302), (102, -183, 278), (134, -186, 360), (128, -188, 308), (92, -191, 330), (100, -170, 300)], "ink", G, sym=True)
# défenses
mk.tube("Tusk", [(60, -236, 104), (90, -250, 104), (104, -254, 134), (94, -252, 184)], [15, 20, 16, 2], "tusk_dk", G, sides=6, sub=3, col2="f1e8d6",
        sym=True, smooth=False)
mk.tube("TuskS", [(50, -270, 88), (60, -276, 108), (60, -274, 136)], [11, 12, 3], "tusk_dk", G, sides=5, sub=2, col2="tusk", sym=True, smooth=False)
# épines, ronces et mousse de la tête
mk.spike("HeadSpike", (0, -196, 292), (0, 0.05, 1), 92, 48, "th_b", "th_t", G, sides=5)
mk.spike("HeadSpike2", (0, -144, 326), (0, 0.2, 1), 78, 44, "th_b", "th_t", G, sides=5)
for i, (x, y, z, d, L, w) in enumerate((
    (50, -168, 312, (0.35, -0.1, 0.9), 48, 30), (102, -160, 236, (1, -0.4, 0.3), 46, 34), (106, -150, 190, (1, -0.5, 0.05), 50, 36),
    (100, -170, 150, (1, -0.4, -0.35), 42, 30), (84, -150, 120, (0.8, 0, -0.8), 38, 26), (96, -130, 268, (1, 0, 0.5), 34, 26),
    (30, -214, 64, (0.1, -0.1, -1), 34, 24), (62, -196, 66, (0.3, 0, -1), 28, 22), (54, -160, 64, (0.3, 0.2, -1), 30, 22))):
    mk.spike(f"HThorn{i}", (x, y, z), d, L, w, "th_b", "th_t", G, sym=True)
mk.spike("ChinThorn", (0, -230, 64), (0, -0.1, -1), 36, 26, "th_b", "th_t", G)
for i, (x, y, z, s) in enumerate(((40, -226, 262, 13), (52, -222, 250, 11), (46, -212, 282, 15), (-88, -218, 180, 14), (-96, -206, 168, 12),
                                  (92, -214, 160, 14), (100, -200, 178, 12), (-84, -214, 150, 10), (30, -206, 296, 10))):
    mk.cbox(f"FaceMoss{i}", (x, y, z), (s, s, s * 1.3), "ivy" if i % 2 else "ivy_t", G, ch=0)
mk.tube("HeadVine", [(30, -118, 338), (36, -160, 326), (34, -196, 304), (34, -214, 282)], [9, 9, 6], "vine", G, sides=6, sub=2, col2="vine_lt", sym=True)
mk.tube("CheekVine", [(104, -112, 250), (106, -140, 226), (104, -156, 196), (108, -140, 160), (96, -120, 140)], [8, 10, 9, 8], "vine", G, sides=6, sub=2,
        col2="vine_lt", sym=True)

# ---------------- QUEUE EN VRILLE ----------------
G = "Tail_Grp"
mk.tube("Tail", [(0, y - 890, 517 - z) for y, z in ((1140, 252), (1160, 290), (1158, 330), (1176, 366), (1208, 376), (1232, 354), (1222, 326), (1200, 330),
                                                    (1198, 350), (1210, 354))], [12, 12, 11, 10, 9, 8, 6], "vine", G, sides=6, sub=3, col2="vine_lt")
mk.spike("TailThorn", (0, 340, 178), (0, 0.8, 0.7), 28, 20, "th_b", "th_t", G)
mk.leaf("TailIvy", (0, 268, 230), (0.4, 0.6, -0.5), (1, 0, 0.2), 30, 24, "ivy", "ivy_t", G)

vk.ground()

# ---------------- EFFETS ----------------
dirtF = vk.fx_burst("FX_DirtF", (0, -0.7, 0.15), 12, 0.12, "dirt", radius=0.8, spread_z=0.1, seed=1)
dirtB = vk.fx_burst("FX_DirtB", (0, 0.8, 0.15), 10, 0.1, "dirt", radius=0.7, spread_z=0.1, seed=2)
dirtH = vk.fx_burst("FX_DirtHook", (0, -0.9, 0.12), 14, 0.13, "dirt", radius=0.9, spread_z=0.1, seed=3)
leafH = vk.fx_burst("FX_LeafHook", (0, -0.4, 0.4), 10, 0.09, "thorn_lt", radius=1.0, spread_z=0.2, seed=8)
thorns = vk.fx_burst("FX_ThornBurst", (0, -1.8, 1.1), 20, 0.1, "fx_thorn", radius=1.1, spread_z=0.8, seed=4)
scrape = vk.fx_burst("FX_Scrape", (0.5, -0.9, 0.1), 7, 0.08, "dirt", radius=0.4, spread_z=0.05, seed=5)

LEGS = ("LegFL_Grp", "LegFR_Grp", "LegBL_Grp", "LegBR_Grp")
PHASE = {"LegFL_Grp": 0.0, "LegFR_Grp": 0.12, "LegBL_Grp": 0.5, "LegBR_Grp": 0.62}


def gallop(seg, f0, f1, period, amp, bob, pitch):
    for f in range(f0, f1 + 1, 2):
        t = (f - f0) / period
        for leg in LEGS:
            k(leg, seg, f, rot=(amp * math.sin(math.tau * (t + PHASE[leg])), 0, 0))
        k("Torso_Grp", seg, f, loc=(0, 0, bob * abs(math.sin(math.pi * t * 2))),
          rot=(pitch * math.sin(math.tau * t), 0, 0))


# Move : galop lourd (2 foulées), terre soulevée
gallop("Move", 0, 46, 24, 38, 0.12, 4)
for f in range(0, 47, 6):
    k("Head_Grp", "Move", f, rot=(6 * math.sin(f / 24 * math.tau), 0, 0))
vk.fx_pop(dirtF, "Move", 4, 16, grow=1.8, rise=(0, 0.5, 0.3))
vk.fx_pop(dirtB, "Move", 14, 26, grow=1.8, rise=(0, 0.8, 0.3))
vk.fx_pop(dirtF, "Move", 28, 40, grow=1.8, rise=(0, 0.5, 0.3))

# Idle : gratte le sol de la patte avant, grogne en secouant la tête, ronces qui frémissent
for f, a, z in ((0, 0, 0), (4, -25, 0.15), (8, 28, 0.02), (12, -25, 0.15), (16, 28, 0.02), (20, 0, 0)):
    k("LegFL_Grp", "Idle", f, rot=(a, 0, 0), loc=(0, 0, z))
vk.fx_pop(scrape, "Idle", 8, 18, grow=1.5, rise=(0, 0.4, 0.2))
for f, a, b in ((22, 0, 0), (26, 14, -6), (29, -14, 4), (32, 12, -4), (35, -10, 3), (38, 6, 0), (42, 0, 0)):
    k("Head_Grp", "Idle", f, rot=(b, 0, a))
for f in range(0, 47, 2):
    s = 1.0 + (0.035 if (f // 2) % 2 else -0.01) if 22 <= f <= 40 else 1.0
    k("Thorns_Grp", "Idle", f, scl=s, interp="CONSTANT")
for f, z in ((0, 0), (12, 0.03), (24, 0), (36, 0.03), (47, 0)):
    k("Torso_Grp", "Idle", f, loc=(0, 0, z))

# Hook : s'ancre, glisse vers le joueur (-Y) en labourant, puis cède et rue en étant tracté
for f, fl, bl in ((0, 0, 0), (4, -35, 20), (30, -38, 22), (32, 0, 0)):
    for leg in ("LegFL_Grp", "LegFR_Grp"):
        k(leg, "Hook", f, rot=(fl, 0, 0))
    for leg in ("LegBL_Grp", "LegBR_Grp"):
        k(leg, "Hook", f, rot=(bl, 0, 0))
root = vk.S["root"]
for f, y, p in ((0, 0, 0), (4, 0.05, -10), (10, -0.15, -12), (14, -0.12, -9), (20, -0.35, -13), (24, -0.32, -10),
                (30, -0.55, -12)):
    k(root, "Hook", f, loc=(0, y, 0.02 if f else 0), rot=(p, 0, 0))
for f in range(4, 31, 3):
    k("Torso_Grp", "Hook", f, loc=(0.03 if (f // 3) % 2 else -0.03, 0, 0))
vk.fx_pop(dirtH, "Hook", 6, 18, grow=1.6, rise=(0, 0.3, 0.25))
vk.fx_pop(dirtH, "Hook", 18, 30, grow=1.6, rise=(0, 0.3, 0.25))
# ruade : tangage avant / arrière en étant tiré
for f, y, p, z in ((32, -0.6, 15, 0.2), (35, -0.8, -18, 0.35), (38, -1.0, 16, 0.25), (41, -1.2, -14, 0.3),
                   (44, -1.3, 8, 0.1), (47, 0, 0, 0)):
    k(root, "Hook", f, loc=(0, y, z), rot=(p, 0, 0))
for f, a in ((32, 0), (35, 30), (38, -25), (41, 25), (44, 0)):
    for leg in ("LegBL_Grp", "LegBR_Grp"):
        k(leg, "Hook", f, rot=(a, 0, 0))
vk.fx_pop(leafH, "Hook", 32, 46, grow=2.0, rise=(0, 0.6, 0.4), spin=(0, 0, 60))

# Attack : tête baissée, recul, charge, coup de boutoir (tête qui remonte), épines qui jaillissent
for f, y, p in ((0, 0, 0), (8, 0.35, 4), (14, 0.35, 4), (20, -1.4, -3), (24, -1.7, 0), (30, -1.6, 0), (44, 0, 0)):
    k(root, "Attack", f, loc=(0, y, 0), rot=(p, 0, 0))
for f, a in ((0, 0), (8, 18), (20, 22), (23, -28), (28, -10), (36, 0)):
    k("Head_Grp", "Attack", f, rot=(a, 0, 0))
gallop("Attack", 14, 22, 8, 45, 0.15, 5)
for f in (24, 44):
    for leg in LEGS:
        k(leg, "Attack", f, rot=(0, 0, 0))
    k("Torso_Grp", "Attack", f, loc=(0, 0, 0), rot=(0, 0, 0))
for f, s in ((0, 3.0), (8, 6.0), (24, 8.0), (34, 3.0)):
    km("eye", "Attack", f, s)
vk.fx_pop(thorns, "Attack", 23, 38, grow=2.6, rise=(0, -0.4, 0.5), spin=(0, 0, 40))
vk.fx_pop(dirtF, "Attack", 18, 28, grow=1.8, rise=(0, 0.5, 0.3))

mk.done(OUT, "brier_boar.blend", RENDER, ANIM)
