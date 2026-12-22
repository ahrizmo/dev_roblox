"""Bramble-Bunny (Commun) : lapin de feuillage, oreilles en feuilles dentelées, fleurs roses, moustaches de brindilles.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_bramble_bunny.py -- --out assets\\monsters\\bramble_bunny [--norender] [--noanim]
Coordonnées en pixels de la planche agrandie 2 fois (mesh_kit) ; exporté en maillages par export_monster_mesh.py.
Animations (48 images chacune) : Move (bonds), Idle (nez qui frémit, tête penchée, queue), Hook (s'aplatit puis se
débat), Attack (coup de tête bondissant, gerbe de feuilles).
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
from mathutils import Vector  # noqa: E402
from voxel_kit import k  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/bramble_bunny")

HEX = {
    "body": "6f8432", "body_dk": "566b26", "face": "b3c26c", "face_dk": "93a552",
    "lf": "7a9236", "lf_t": "a0b550", "lf_lt": "98b04a", "lf_lt_t": "bfce6c",
    "ear": "8aa142", "ear_bk": "728a36", "ear_in": "a2b358", "vein": "49641f",
    "twig": "6b3530", "twig_lt": "87483d", "paw": "c39a7c", "paw_dk": "94705a",
    "pink": "e48a94", "heart": "f2c27a", "tail": "b7c983", "tail_t": "dbe5ae",
}
GLOW = {"fx_leaf": ("a8c850", 0.6)}
mk.setup("BrambleBunny", HEX, GLOW, px_height=510, height=2.5, texel=0.05, seed=17)
rnd = random.Random(9)

mk.group("Torso_Grp", (0, 0, 60))
mk.group("Head_Grp", (0, -70, 135))
mk.group("Tail_Grp", (0, 160, 105))
mk.group("LegFL_Grp", (72, -110, 70))
mk.group("LegFR_Grp", (-72, -110, 70))
mk.group("LegBL_Grp", (98, 60, 80))
mk.group("LegBR_Grp", (-98, 60, 80))


def ring(y, lo, hi, w, n=14, e=2.6):
    out = []
    for j in range(n):
        a = (j + 0.5) / n * math.tau
        c, s = math.cos(a), math.sin(a)
        f = (abs(c) ** e + abs(s) ** e) ** (-1 / e)
        out.append((c * f * w, y, (lo + hi) / 2 + s * f * (hi - lo) / 2))
    return out


def coat(prefix, hit, grp, rows, center, size, dark, light, flat=0.0):
    """Rangées de feuilles tombantes : rows = [(z, azimuts)] ; chaque feuille suit la surface."""
    i = 0
    for z, azs in rows:
        for az in azs:
            a = math.radians(az + rnd.uniform(-5, 5))
            out = Vector((math.sin(a), -math.cos(a), 0))
            zz = z + rnd.uniform(-7, 7)
            p, n = hit(Vector((center[0], center[1], zz)) + out * 600, -out)
            if p is None:
                continue
            d = Vector((0, 0, -1)) + out * rnd.uniform(0.15, 0.4) + Vector((out.y, -out.x, 0)) * rnd.uniform(-0.3, 0.3)
            L = size * rnd.uniform(0.85, 1.2)
            c1, c2 = (light if rnd.random() < 0.35 else dark)
            mk.oval(f"{prefix}{i}", tuple(p + n * (2 + flat)), d, n + out * 0.4, L, L * 0.72, c1, c2, grp)
            i += 1


DK, LT = ("lf", "lf_t"), ("lf_lt", "lf_lt_t")

# ---------------- CORPS ----------------
G = "Torso_Grp"
body = mk.loft("Body", [ring(*r) for r in (
    (-128, 34, 120, 78), (-112, 14, 150, 98), (-70, 10, 172, 106), (-20, 12, 196, 104), (20, 8, 228, 122), (60, 4, 246, 136),
    (110, 6, 232, 136), (150, 16, 194, 118), (174, 40, 150, 88))], lambda i, j: mk.mix("body_dk", "body", 0.5 + 0.5 * math.sin((j + 0.5) / 14 * math.tau)),
    G, facet=0.06)
hit = mk.surface(body)
coat("CoatB", hit, G, [(z, [az + (o * 9) for az in range(20, 341, 18) if 60 < az + o * 9 < 300]) for o, z in enumerate((80, 118, 152, 186, 212))],
     (0, 70), 40, DK, LT)
coat("CoatF", hit, G, [(z, range(-84 + o * 9, 90, 16)) for o, z in enumerate((74, 98, 122, 142))], (0, -40), 38, DK, LT)
for i, (y, xs) in enumerate(((-10, (-60, -20, 22, 62)), (24, (-80, -40, 0, 42, 82)), (58, (-62, -20, 24, 66)), (92, (-80, -40, 4, 44, 82)),
                             (126, (-58, -18, 22, 62)))):
    for q, x in enumerate(xs):
        p, n = hit((x, y, 600), (0, 0, -1))
        if p is not None:
            d = Vector((x * 0.006, 0.8, -0.1 if y < 100 else -0.6))
            c1, c2 = LT if (i + q) % 3 == 0 else DK
            mk.oval(f"CoatT{i}{q}", tuple(p + n * 3), d, n, 44, 32, c1, c2, G)
# petites feuilles carrées éparses au bas du corps
for i in range(26):
    az = math.radians(rnd.uniform(0, 360))
    o = Vector((math.sin(az), -math.cos(az), 0))
    p, n = hit(Vector((0, 20, rnd.uniform(26, 70))) + o * 600, -o)
    mk.cbox(f"Bit{i}", tuple(p), (12, 12, 13), "lf_t" if i % 2 else "lf", G, rot=(0, 0, math.degrees(az)), ch=2)
mk.oval("Sprout", (6, 28, 232), (0.1, 0.5, 1), (0, -1, 0.4), 40, 26, *LT, G)
for i, (x, y, z, n, r) in enumerate(((58, 70, 240, (0.4, 0.3, 1), 22), (-70, 100, 224, (-0.5, 0.4, 1), 21), (132, 44, 178, (1, 0, 0.2), 25),
                                     (-132, 60, 172, (-1, 0, 0.2), 24), (96, 154, 150, (0.7, 1, 0.3), 22), (-90, 160, 146, (-0.7, 1, 0.3), 22),
                                     (12, 118, 236, (0, 0.6, 1), 24))):
    mk.flower(f"BodyFl{i}", (x, y, z), n, r, "pink", "heart", G, spin=i)

# ---------------- PATTES ----------------
for key, sx in (("L", 1), ("R", -1)):
    G = f"LegF{key}_Grp"
    mk.cbox(f"FrontLeg{key}", (72 * sx, -112, 58), (66, 62, 76), "body_dk", G, ch=9, col_top="body")
    for t in (-1, 0, 1):
        mk.cbox(f"FToe{key}{t}", (72 * sx + t * 21, -136, 17), (20, 78, 34), "paw_dk", G, ch=4, col_top="paw")
    G = f"LegB{key}_Grp"
    mk.hull(f"Thigh{key}", [(x * sx, y, z) for x in (62, 128) for y, z in ((-4, 40), (0, 120), (50, 176), (112, 150), (140, 70), (120, 4), (6, 4))],
            "body_dk", G, col_top="body")
    for t in (-1, 0, 1):
        mk.cbox(f"BToe{key}{t}", (100 * sx + t * 18, 2, 15), (17, 76, 30), "paw_dk", G, ch=4, col_top="paw")
    for i in range(16):
        y, z = 14 + (i % 4) * 30 + rnd.uniform(-6, 6), 60 + (i // 4) * 30 + rnd.uniform(-6, 6)
        x = 128 - max(0, z - 120) * 0.25
        c1, c2 = LT if i % 5 == 0 else DK
        mk.oval(f"ThighLf{key}{i}", (x * sx, y, z), (sx * 0.3, rnd.uniform(-0.1, 0.5), -1), (sx, 0, 0.3), 40, 29, c1, c2, G)

# ---------------- TÊTE ----------------
G = "Head_Grp"
FY = -214  # plan du visage
skull = mk.cbox("Skull", (0, -138, 194), (214, 146, 158), "face_dk", G, ch=17, col_top="face")
hood = mk.loft("Hood", [ring(*r, e=2.6) for r in ((-206, 256, 290, 84), (-184, 236, 306, 106), (-130, 210, 318, 114), (-70, 150, 318, 116), (-30, 120, 300, 116),
                                           (0, 130, 268, 98), (14, 160, 230, 60))], "body", G, facet=0.05)
B, D, A, Y, W = "3a1512", "6e2a1c", "b9541c", "ee9a2c", "fff2e4"
EYE = ["..BBBBB..", ".BBDDDBB.", "BBWWDDDBB", "BDWWDDDDB", "BDDDDDDDB", "BDAAAAADB", "BAYYYYYAB", "BAYYYYYAB", ".BAYYYAB.", "..BBBBB.."]
KEY = {"B": B, "D": D, "A": A, "Y": Y, "W": W}
CELL = 5.4


def skin(x, z):
    c = mk.mix("8fa850", "b3c574", max(0, 1 - ((x / 130) ** 2 + ((z - 180) / 90) ** 2)))
    blush = max(0, 1 - (((abs(x) - 84) / 30) ** 2 + ((z - 158) / 24) ** 2))
    return mk.mix(c, "dd8f74", blush * 0.75)


mk.face_panel("Face", G, -92, 92, 130, 258, FY + 2.4, [(-88, 230, EYE, KEY), (39.5, 230, EYE, KEY)], skin, CELL)
mk.hull("Nose", [(-17, FY + 1, 182), (17, FY + 1, 182), (-15, FY - 8, 180), (15, FY - 8, 180), (-5, FY + 1, 165), (5, FY + 1, 165), (0, FY - 6, 167)], "c9686c", G,
        col_top="ef98a0")
mk.cbox("NoseLine", (0, FY + 1, 161), (4, 5, 10), "a85a4c", G, ch=0)
for s in (1, -1):
    mk.tube(f"Mouth{s}", [(0, FY + 1, 156), (9 * s, FY, 150), (19 * s, FY + 1, 152), (25 * s, FY + 2, 159)], 2.6, "b0604f", G, sides=4, sub=1)
# moustaches de brindilles (fourchues)
for i, pts in enumerate(([(88, -208, 172), (112, -200, 180), (142, -184, 192)], [(88, -208, 158), (114, -196, 156), (144, -176, 148)])):
    mk.tube(f"Whisk{i}", pts, [8, 8, 7], "twig", G, sides=5, sub=2, col2="twig_lt", sym=True, smooth=False)
mk.tube("WhiskF", [(110, -198, 178), (126, -170, 174), (132, -146, 190)], [6, 6, 6], "twig", G, sides=5, sub=1, col2="twig_lt", sym=True, smooth=False)
# frange et pelage de feuilles
hh = mk.surface(hood)
i = 0
for z0, L, cols in ((0, 34, LT), (1, 36, DK), (2, 38, LT), (3, 38, DK)):
    n = (9, 8, 6, 5)[z0]
    for q in range(n):
        x = -98 + (q + 0.5 + rnd.uniform(-0.2, 0.2)) * 196 / n
        y = (-192, -172, -146, -112)[z0] + rnd.uniform(-5, 5)
        p, nn = hh((x, y, 600), (0, 0, -1))
        if p is None:
            p, nn = Vector((x, y, 262)), Vector((0, -1, 1))
        d = Vector((x * 0.006, -1, -0.75 if z0 == 0 else -0.3))
        c = LT if (q + z0) % 2 else DK
        mk.oval(f"Fringe{i}", tuple(p + nn * (3 + 2 * z0)), d, (0, -0.6, 1), L, L * 0.74, *c, G)
        i += 1
for i, (x, y) in enumerate([(x, y) for y in (-76, -44, -14) for x in (-84, -44, -4, 38, 80)]):
    p, nn = hh((x + rnd.uniform(-8, 8), y, 600), (0, 0, -1))
    if p is not None:
        mk.oval(f"HoodT{i}", tuple(p + nn * 3), (x * 0.008, 1, 0.12), nn, 42, 30, *(LT if i % 2 else DK), G)
coat("HoodS", hh, G, [(z, [a for a in list(range(62 + o * 8, 180, 19)) + list(range(180 + o * 8, 300, 19))]) for o, z in enumerate((166, 200, 234, 266))],
     (0, -50), 38, DK, LT)
# grandes feuilles nervurées sur les joues
FL = [(0, 0), (22, 6), (30, -8), (46, -14), (44, -34), (56, -52), (44, -66), (46, -88), (28, -94), (16, -116), (0, -106), (-16, -112), (-26, -92), (-42, -86),
      (-40, -64), (-50, -48), (-38, -32), (-38, -12), (-20, -6)]
for s in (1, -1):
    U, V, N = Vector((0, 1, 0)), Vector((-0.26 * s, 0.08, 1)).normalized(), Vector((s, -0.22, 0.26)).normalized()
    o = Vector((126 * s, -84, 250))
    mk.plate(f"Flap{s}", FL, 8, "lf_t", G, (o, U, V, N), col_back="lf")
    for q, (a, b) in enumerate((((0, -8), (0, -100)), ((0, -40), (30, -20)), ((0, -40), (-26, -22)), ((0, -66), (32, -50)), ((0, -66), (-30, -52)),
                                ((0, -86), (20, -80)), ((0, -86), (-18, -80)))):
        mk.tube(f"FlapV{s}{q}", [tuple(o + U * u + V * v + N * 4) for u, v in (a, b)], [3.2, 1.8], "vein", G, sides=4, sub=1)
    mk.flower(f"FlapFl{s}", tuple(o + N * 10 + V * -4 + U * -24), (s, -0.4, 0.2), 25, "pink", "heart", G, spin=0.4)
    mk.flower(f"NeckFl{s}", (122 * s, -20, 150), (s, 0, 0), 15, "pink", "heart", G, spin=1)

# ---------------- OREILLES : feuilles dentelées creuses ----------------
EAR = [(-14, 0), (18, 0), (34, 22), (54, 34), (50, 56), (70, 78), (62, 96), (76, 118), (62, 134), (62, 158), (44, 170), (24, 184), (4, 178), (-14, 166),
       (-24, 146), (-34, 118), (-38, 88), (-36, 56), (-28, 26)]
for s in (1, -1):
    U, V, N = Vector((s, 0, 0)), Vector((0.13 * s, 0.06, 1)).normalized(), Vector((0, -1, 0.06))
    o = Vector((46 * s, -98, 300))
    mk.plate(f"Ear{s}", EAR, 32, "ear", G, (o, U, V, N), col_back="ear_bk", inset=0.46, col_in="ear_in", depth=0.55)
    back = -N
    for q, (a, b) in enumerate((((6, 14), (18, 152)), ((10, 56), (44, 84)), ((12, 88), (48, 116)), ((14, 118), (42, 142)), ((9, 48), (-22, 74)),
                                ((12, 82), (-20, 106)), ((14, 112), (-10, 134)))):
        mk.tube(f"EarV{s}{q}", [tuple(o + U * u + V * v + back * 16) for u, v in (a, b)], [4.5, 2.4], "vein", G, sides=4, sub=1)
    # brindille fourchue au pied
    P = lambda u, v, w: tuple(o + U * u + V * v + N * w)
    mk.tube(f"EarTwig{s}", [P(-6, -4, 22), P(16, 26, 24), P(34, 52, 24), P(56, 58, 24)], [9, 9, 8, 7], "twig", G, sides=5, sub=1, col2="twig_lt", smooth=False)
    mk.tube(f"EarTwigB{s}", [P(32, 48, 24), P(36, 74, 22)], [7, 7], "twig", G, sides=5, sub=1, col2="twig_lt", smooth=False)
    for q, (u, v) in enumerate(((-18, 70), (6, 110), (30, 60), (-24, 120), (52, 130))):
        mk.cbox(f"EarBit{s}{q}", P(u, v, 14), (13, 6, 16), "lf_lt_t" if q % 2 else "lf_t", G, ch=2, rot=(0, 20 * q, 0))
    mk.oval(f"EarSpr{s}", P(28, 2, 14), (s, -0.3, 0.5), (0, -1, 0.3), 34, 24, *LT, G)
mk.flower("EarFlA", (-92, -114, 482), (-0.15, -0.8, 0.6), 29, "pink", "heart", G, spin=0.3)
mk.tube("EarBrA", [(96, -122, 432), (106, -124, 456), (110, -118, 480)], [8, 8, 8], "twig", G, sides=5, sub=1, col2="twig_lt", smooth=False)
mk.flower("EarFlB", (110, -122, 488), (0.2, -0.5, 1), 21, "pink", "heart", G, spin=0.8)
mk.flower("EarFlC", (100, -130, 446), (0.1, -1, 0.1), 11, "pink", "heart", G)
mk.flower("HairFl", (-4, -168, 330), (0, -0.9, 0.5), 25, "pink", "heart", G, spin=0.2)

# ---------------- QUEUE ----------------
G = "Tail_Grp"
mk.ball("TailCore", (0, 186, 104), 46, "tail", G)
i = 0
for el, n in ((50, 6), (15, 9), (-20, 9), (-52, 6)):
    for q in range(n):
        az = math.tau * (q + (el % 3) * 0.3) / n
        n_ = Vector((math.cos(az) * math.cos(math.radians(el)), math.sin(az) * math.cos(math.radians(el)), math.sin(math.radians(el))))
        if n_.y < -0.5:
            continue
        mk.oval(f"TailLf{i}", tuple(Vector((0, 186, 104)) + n_ * 45), n_ * 0.55 + Vector((0, 0.15, -1)), n_, 42, 31, "tail", "tail_t", G)
        i += 1

vk.ground()

# =================================================================== ANIMATIONS
root = vk.S["root"]
fx = vk.fx_burst("FX_Leaves", (0, -1.0, 0.5), 14, 0.09, "fx_leaf", radius=0.8, spread_z=0.3, seed=2)
FL_, BL_ = ("LegFL_Grp", "LegFR_Grp"), ("LegBL_Grp", "LegBR_Grp")
for f0 in (0, 16, 32):
    for f, z, p in ((0, 0, 0), (3, -0.02, 4), (7, 0.4, -10), (11, 0.3, 8), (14, 0, 3), (15, 0, 0)):
        k(root, "Move", f0 + f, loc=(0, 0, z), rot=(p, 0, 0))
    for f, a, b in ((0, 0, 0), (7, 34, -38), (12, -24, 22), (15, 0, 0)):
        for g in FL_:
            k(g, "Move", f0 + f, rot=(-a, 0, 0))
        for g in BL_:
            k(g, "Move", f0 + f, rot=(-b, 0, 0))
    for f, a in ((4, 8), (10, -9), (15, 0)):
        k("Head_Grp", "Move", f0 + f, rot=(a, 0, 0))
for f, a, b in ((0, 0, 0), (8, 0, 12), (18, 4, 12), (24, 0, 0), (32, 0, -12), (42, 4, -10), (47, 0, 0)):
    k("Head_Grp", "Idle", f, rot=(a, b, 0))
for f in range(0, 47, 4):
    k("Tail_Grp", "Idle", f, rot=(0, 0, 12 if (f // 4) % 2 else -12) if 8 < f < 40 else (0, 0, 0))
for f, sq in ((0, 1), (5, 0.78), (22, 0.76), (26, 1.08), (47, 1)):
    k(root, "Hook", f, scl=(1 + (1 - sq) * 0.5, 1 + (1 - sq) * 0.5, sq))
for f, y, z, r in ((22, 0, 0, 0), (27, -0.3, 0.45, 18), (32, -0.5, 0, -12), (37, -0.8, 0.4, -20), (42, -1, 0, 10), (47, 0, 0, 0)):
    k(root, "Hook", f, loc=(0, y, z), rot=(0, 0, r))
for f, a in ((24, 0), (28, 40), (33, -30), (38, 40), (44, 0)):
    for g in BL_:
        k(g, "Hook", f, rot=(a, 0, 0))
for f, y, z, p in ((0, 0, 0, 0), (8, 0.25, 0, 6), (15, -0.7, 0.5, 14), (19, -1.1, 0.1, 0), (28, -0.9, 0, 0), (44, 0, 0, 0)):
    k(root, "Attack", f, loc=(0, y, z), rot=(p, 0, 0))
for f, a in ((0, 0), (8, -16), (17, 28), (26, 0)):
    k("Head_Grp", "Attack", f, rot=(a, 0, 0))
vk.fx_pop(fx, "Attack", 17, 34, grow=2, rise=(0, -0.3, 0.5), spin=(0, 0, 50))

mk.done(OUT, "bramble_bunny.blend", RENDER, ANIM)
