"""Sapling-Turtle (Peu commun) : tortue de racines et de mousse, un arbre en fleurs pousse sur sa carapace.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_sapling_turtle.py -- --out assets\\monsters\\sapling_turtle [--norender] [--noanim]
Coordonnées en pixels de la planche agrandie 2 fois (mesh_kit) ; exporté en maillages par export_monster_mesh.py.
Animations (48 images chacune) : Move (pas lents), Idle (l'arbre se balance, lucioles), Hook (rentre la tête, s'ancre),
Attack (se dresse et retombe, feuilles et terre).
"""

import math
import os
import random
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
from mathutils import Vector  # noqa: E402
from voxel_kit import k, km  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/sapling_turtle")

HEX = {
    "bark": "7a5140", "bark_dk": "553528", "bark_lt": "96684f", "root": "85563f",
    "moss": "74902f", "moss_lt": "93ae3f", "moss_dk": "526f26", "moss_dp": "40561f",
    "skin": "98a573", "skin_lt": "b2ba8a", "skin_dk": "768656", "skin_sh": "5c6a42",
    "stone": "9a8c7e", "stone_dk": "766a60", "claw": "b09a84", "claw_dk": "857060", "ink": "2b2019",
    "lf": "6f9a35", "lf_lt": "93b948", "lf_dk": "4c7429", "lf_dp": "385a24", "pink": "ec8078", "pink_lt": "f7a698",
    "sprout": "4f9a45", "wing": "a9abc4",
}
GLOW = {"eye": ("ff9a1e", 1.5), "eye_hot": ("fff0c8", 1.8), "lamp": ("ffc53a", 2.2), "fx_leaf": ("a0c850", 0.6)}
mk.setup("SaplingTurtle", HEX, GLOW, px_height=517, height=3.0, texel=0.06, seed=29)
rnd = random.Random(21)

mk.group("Torso_Grp", (0, 0, 120))
mk.group("Tree_Grp", (0, 0, 290), "Torso_Grp")
mk.group("Head_Grp", (0, -120, 145))
mk.group("Tail_Grp", (0, 165, 105))
mk.group("Fireflies_Grp", (0, 0, 330))
for key, x, y in (("FL", 112, -100), ("FR", -112, -100), ("BL", 112, 120), ("BR", -112, 120)):
    mk.group(f"Leg{key}_Grp", (x, y, 125))


def pick(*cs):
    return rnd.choice(cs)


def ell(z, rx, ry, cy=0, n=20, e=2.3):
    out = []
    for j in range(n):
        a = (j + 0.5) / n * math.tau
        c, s = math.cos(a), math.sin(a)
        f = (abs(c) ** e + abs(s) ** e) ** (-1 / e)
        out.append((c * f * rx, cy + s * f * ry, z))
    return out


def moss_on(prefix, hit, grp, n, area, s=(12, 19), axis=None, thick=9):
    """Pavés de mousse en pixels, groupés par petites plaques, posés sur une surface."""
    i = 0
    for q in range(n):
        o, d = area()
        base, nn = hit(o, d)
        if base is None:
            continue
        for _ in range(rnd.randint(2, 5)):
            off = Vector((rnd.uniform(-20, 20), rnd.uniform(-20, 20), rnd.uniform(-20, 20)))
            p, m = hit(Vector(o) + off, d)
            if p is None or (p - base).length > 60:
                continue
            w = rnd.uniform(*s)
            q_ = m.to_track_quat("Z", "Y").to_euler()
            mk.cbox(f"{prefix}{i}", tuple(p + m * 1.5), (w, w * rnd.uniform(0.8, 1.5), thick), pick("moss", "moss_lt", "moss", "moss_dk"), grp, ch=0,
                    rot=tuple(math.degrees(a) for a in q_))
            i += 1


# ---------------- CARAPACE ----------------
G = "Torso_Grp"
mk.loft("Belly", [ell(z, rx, ry, 8) for z, rx, ry in ((44, 78, 100), (58, 112, 134), (96, 134, 156), (130, 138, 160))], "moss_dp", G, facet=0.12)
mk.cbox("Plastron", (0, -92, 68), (120, 60, 40), "bark_dk", G, ch=8, col_top="skin_sh")
for s in (1, -1):
    mk.cbox(f"BellyPl{s}", (126 * s, 14, 84), (20, 96, 26), "skin_sh", G, ch=5)
    mk.cbox(f"BellyPm{s}", (122 * s, 14, 60), (18, 80, 18), "bark_dk", G, ch=4)
DOME = ((118, 150, 172), (160, 148, 170), (200, 130, 150), (238, 104, 122), (270, 72, 86), (292, 36, 44))
dome = mk.loft("Dome", [ell(z, rx, ry, 10) for z, rx, ry in DOME], lambda i, j: mk.mix("moss_dp", "bark_dk", (j * 7 % 5) / 5), G, facet=0.18)
hit = mk.surface(dome)


def dome_pt(az, z):
    a = math.radians(az)
    o = Vector((math.sin(a), -math.cos(a), 0))
    return hit(Vector((0, 10, z)) + o * 500, -o)


# grosses racines tressées sur les flancs (azimut, hauteur)
ROOTS = [
    [(60, 262), (72, 222), (92, 214), (110, 190), (128, 196), (146, 164)], [(48, 226), (66, 190), (84, 184), (100, 160), (118, 150)],
    [(84, 268), (104, 244), (124, 234), (140, 206), (156, 188)], [(76, 160), (90, 176), (108, 210), (120, 240)],
    [(38, 250), (44, 214), (40, 180), (48, 152)], [(130, 158), (134, 190), (150, 226), (158, 262)], [(150, 156), (164, 190), (168, 230), (170, 262)],
    [(56, 156), (62, 176), (80, 200), (92, 232), (90, 266)], [(20, 262), (26, 236), (22, 212)],
]
for s in (1, -1):
    for i, path in enumerate(ROOTS):
        P = []
        for az, z in path:
            p, n = dome_pt(az * s, z)
            if p is not None:
                P.append(tuple(p + n * 5))
        r = (17, 15, 17, 13, 14, 16, 15, 12, 12)[i]
        mk.tube(f"RootS{s}{i}", P, [r * 0.7] + [r] * (len(P) - 2) + [r * 0.75], pick("bark", "root"), G, sides=6, sub=2, col2=pick("bark_lt", "bark"), smooth=False)
# plaques d'écorce à l'arrière
for i, (az, z, w, h) in enumerate(((180, 196, 52, 84), (180, 252, 60, 34), (156, 180, 46, 76), (-156, 180, 46, 76), (180, 142, 50, 44))):
    p, n = dome_pt(az, z)
    e = n.to_track_quat("Z", "Y").to_euler()
    mk.cbox(f"BackPl{i}", tuple(p + n * 6), (w, h, 26), "bark" if i % 2 else "root", G, ch=7, rot=tuple(math.degrees(a) for a in e), col_top="bark_lt")
mk.cbox("TopStone", (2, -106, 246), (92, 50, 28), "stone_dk", G, ch=8, rot=(28, 0, 0), col_top="stone")
mk.cbox("SideStone", (-60, -92, 252), (44, 40, 26), "stone_dk", G, ch=7, rot=(24, -18, 0), col_top="stone")


def dome_area():
    a = rnd.uniform(0, math.tau)
    o = Vector((math.sin(a), -math.cos(a), 0)) * 420 + Vector((0, 10, rnd.uniform(150, 260)))
    return o, -Vector((math.sin(a), -math.cos(a), 0))


def top_area():
    a, r = rnd.uniform(0, math.tau), 95 * math.sqrt(rnd.random())
    return Vector((math.sin(a) * r, 10 + math.cos(a) * r, 600)), Vector((0, 0, -1))


moss_on("DMoss", hit, G, 44, dome_area, thick=22)
moss_on("TMoss", hit, G, 44, top_area, s=(14, 22), thick=26)

# ---------------- BOURRELET : boudins d'écorce moussue ----------------
RIM = [  # (azimut, z, longueur, inclinaison)
    (0, 222, 104, 0), (36, 200, 92, 26), (62, 158, 84, 20), (90, 136, 108, 0), (122, 136, 96, 0), (152, 134, 84, 0), (180, 134, 62, 0)]
for az, z, L, tilt in RIM:
    for s in ((1, -1) if az not in (0, 180) else (1,)):
        a = math.radians(az * s)
        rx, ry = 156, 180
        p = Vector((math.sin(a) * rx, 10 - math.cos(a) * ry, z))
        if az == 0:
            p.y = -148
        t = Vector((math.cos(a) * rx, math.sin(a) * ry, 0)).normalized()
        yaw = math.degrees(math.atan2(t.y, t.x))
        rot = (0, tilt * s, yaw)
        nm = f"Rim{az}{'L' if s > 0 else 'R'}"
        lo = mk.cbox(nm, tuple(p), (L * 1.04, 58, 62), "bark_dk", G, ch=17, rot=rot, col_top="bark")
        mk.cbox(nm + "M", tuple(p + Vector((0, 0, 17))), (L, 62, 30), "moss_dk", G, ch=13, rot=rot, col_top="moss_lt")
        out = Vector((t.y, -t.x, 0))
        for q in range(5):  # coulures de mousse sur la face avant
            u = (q - 2) * L * 0.19 + rnd.uniform(-5, 5)
            h = rnd.uniform(12, 28)
            zz = 2 - h / 2 - u * math.tan(math.radians(tilt * s))
            mk.cbox(f"{nm}D{q}", tuple(p + t * u + out * 29.5 + Vector((0, 0, zz))), (rnd.uniform(12, 18), 5, h), pick("moss", "moss_dk", "moss_lt"), G, ch=0,
                    rot=rot)
        if az in (90, 152):
            c = p + t * L * 0.22 * s + out * 28 + Vector((0, 0, -10))
            mk.hull(nm + "St", [tuple(c + t * x + out * y + Vector((0, 0, zz))) for x, zz in ((-20, -13), (18, -13), (20, 6), (2, 17), (-16, 8)) for y in (0, 5)],
                    "stone_dk", G, col_top="stone")


# pousses à deux feuilles carrées
def sprout(name, p, h, g):
    x, y, z = p
    mk.cbox(name + "S", (x, y, z + h / 2), (6, 6, h), "lf_dk", g, ch=0)
    mk.cbox(name + "A", (x - 10, y, z + h * 0.72), (17, 9, 13), "lf", g, ch=2)
    mk.cbox(name + "B", (x + 10, y, z + h * 0.98), (15, 9, 17), "lf_lt", g, ch=2)


for i, (x, y, z, h) in enumerate(((92, -30, 252, 38), (-92, -24, 252, 36), (150, 40, 158, 34), (-152, 30, 158, 36), (70, 100, 236, 40), (-78, 96, 232, 34),
                                  (150, -66, 172, 30), (-146, -66, 176, 30), (120, 120, 162, 34), (-120, 120, 162, 34), (134, 90, 194, 30))):
    sprout(f"Sprout{i}", (x, y, z), h, G)
for i, (x, y, z, dx) in enumerate(((128, 60, 224, 1), (-128, 40, 224, -1), (64, -40, 282, 1))):
    mk.tube(f"Snag{i}", [(x, y, z), (x + 14 * dx, y, z + 8), (x + 20 * dx, y, z + 22)], [8, 7, 6], "bark_dk", G, sides=5, sub=1, col2="bark", smooth=False)

# ---------------- PATTES ----------------
for key, x, y in (("FL", 126, -112), ("FR", -126, -112), ("BL", 124, 130), ("BR", -124, 130)):
    G = f"Leg{key}_Grp"
    s = 1 if x > 0 else -1
    f = -1 if key[0] == "F" else 1
    leg = mk.loft(f"Leg{key}", [ell(z, rx, ry, 0, n=10, e=2.8) for z, rx, ry in ((0, 52, 54), (14, 55, 57), (54, 46, 48), (100, 38, 42), (136, 30, 34))],
                  lambda i, j: ("bark_dk", "bark", "bark_lt", "bark")[(j * 3) % 4], G, facet=0.1)
    gw = Vector(vk.GROUPS[G]["world"]) / mk.S["u"]
    for o in leg:  # patte évasée vers l'extérieur
        for v in o.data.vertices:
            w = v.co / mk.S["u"] + gw
            lean = max(0, 136 - w.z) / 136
            v.co = (Vector((w.x + x - s * 26 + s * 32 * lean, w.y + y + f * 12 * lean, w.z)) - gw) * mk.S["u"]
        o.data.update()
    lh = mk.surface(leg)
    cx, cy = x + s * 4, y + f * 8

    def leg_area(cx=cx, cy=cy):
        a = rnd.uniform(0, math.tau)
        o = Vector((math.sin(a), -math.cos(a), 0))
        return Vector((cx, cy, 24 + 78 * rnd.random())) + o * 300, -o

    moss_on(f"LMoss{key}", lh, G, 15, leg_area, s=(12, 18), thick=11)
    for q in range(4):
        u = (q - 1.5) * 25
        mk.hull(f"Claw{key}{q}", [(x + s * 6 + u + a * 10, y + f * 12 - 46 + b, z) for a in (-1, 1) for b, z in ((-18, 0), (20, 0), (-15, 18), (-2, 36), (20, 38))],
                "claw_dk", G, col_top="claw")

# ---------------- TÊTE ----------------
G = "Head_Grp"
mk.cbox("Neck", (0, -128, 146), (128, 84, 96), "skin_sh", G, ch=16, col_top="moss_dk")
FY = -272
mk.cbox("Skull", (0, -206, 143), (164, 128, 122), "skin_dk", G, ch=12, col_top="skin")
mk.cbox("SkullTop", (0, -190, 204), (132, 88, 12), "moss_dk", G, ch=4, col_top="moss")
R, K, O, H, B = "6a4030", "3a2119", "eye", "eye_hot", "553226"
EYE = ["RRRRRRR.", "RBBBBBRR", "RBOOOKBR", "RBHOOKBR", "RBOOOKBR", ".BKOOKBR", ".RBBBBR.", "..RRRR.."]
KEY = {"R": R, "K": K, "O": O, "H": H, "B": B}
KEYM = dict(KEY)
CELL = 7.0


def skin(x, z):
    q = random.Random(hash((round(x / 7) // 2, round(z / 7) // 2))).random()
    if z > 186 and q > 0.45:
        return "moss_dk" if q > 0.75 else "skin_dk"
    if z < 104:
        return "skin_dk" if q < 0.7 else "skin"
    return "skin_lt" if q > 0.66 and z < 180 else "skin" if q > 0.12 else "skin_dk"


mk.face_panel("Face", G, -70, 70, 93, 193, FY + 1.6, [(-70, 184, [r[::1] for r in EYE], KEY), (14, 184, [r[::-1] for r in EYE], KEYM)], skin, CELL)
# joues : l'œil fait le tour de l'angle
for s, ax in ((1, 1), (-1, -1)):
    def side_col(i, j, p):
        u, z = p.y - (FY + 12), p.z
        if u < 58 and 124 < z < 186:
            if 8 < u < 44 and 134 < z < 176:
                return "eye_hot" if u < 16 and 156 < z < 168 else "eye" if u < 34 else K
            return R if (round(u / 7) + round(z / 7)) % 5 else B
        return skin(u + 200, z)

    a, b = (82 * s + 1.4 * s, FY + 13, 0), (82 * s + 1.4 * s, -156, 0)
    lo, hi = (a, b) if s > 0 else (b, a)
    mk.panel(f"Side{s}", G, [((lo[0], lo[1], 93), (hi[0], hi[1], 93)), ((lo[0], lo[1], 193), (hi[0], hi[1], 193))], 15, [14], side_col, jitter=0.02)
mk.cbox("Beak", (0, FY - 4, 146), (60, 14, 62), "skin", G, ch=5, col_top="skin_lt")
mk.cbox("Nostril", (12, FY - 11, 152), (8, 3, 13), "ink", G, ch=0, sym=True)
mk.cbox("MouthM", (0, FY - 6, 111), (62, 14, 5), "ink", G, ch=0)
mk.cbox("MouthS", (52, FY - 1, 105), (48, 8, 5), "ink", G, ch=0, sym=True)
mk.cbox("MouthSide", (83, -226, 105), (4, 66, 5), "ink", G, ch=0, sym=True)
mk.cbox("Jaw", (0, -212, 88), (150, 118, 30), "skin_dk", G, ch=8, col_top="skin")
mk.leaf("HeadLeaf", (52, -252, 196), (0.55, -0.1, 1), (0, -1, 0.4), 46, 30, "sprout", "7cc05a", G, sym=True)
mk.leaf("HeadLeafB", (60, -214, 200), (0.4, 0.3, 1), (0, -1, 0.5), 34, 24, "sprout", "7cc05a", G, sym=True)
for i, (x, y, z) in enumerate(((-20, FY - 2, 186), (-34, FY - 2, 190), (8, FY - 2, 190), (-84, -190, 176), (84, -178, 160), (84, -190, 180), (-84, -174, 150))):
    mk.cbox(f"HMoss{i}", (x, y, z), (13, 13, 13), "moss" if i % 2 else "moss_lt", G, ch=0)

# ---------------- QUEUE ----------------
mk.hull("Tail", [(sx * w, y, z) for sx in (1, -1) for w, y, z in ((26, 150, 124), (30, 150, 84), (16, 206, 110), (18, 206, 82), (7, 246, 100), (8, 246, 84))],
        "bark_dk", "Tail_Grp", col_top="bark")

# ---------------- ARBRE ----------------
G = "Tree_Grp"
mk.tube("Trunk", [(-14, 4, 280), (6, 0, 312), (0, 2, 342), (4, 0, 372), (-4, 0, 404)], [30, 23, 20, 18, 16], "bark", G, sides=7, sub=2, col2="bark_dk", smooth=False)
mk.tube("TrunkB", [(28, 10, 282), (22, -10, 306), (-6, -18, 322), (-14, -8, 350), (-10, 0, 384)], [15, 14, 12, 10, 9], "bark_lt", G, sides=6, sub=2, col2="bark", smooth=False)
for i, pts in enumerate(([(2, 0, 356), (34, 0, 360), (44, 0, 374), (48, 0, 404)], [(-4, 0, 352), (-38, 0, 358), (-46, 0, 372), (-46, 0, 402)],
                         [(0, 6, 360), (2, 34, 366), (4, 44, 400)], [(0, -6, 362), (-2, -32, 368), (-4, -42, 400)])):
    mk.tube(f"Branch{i}", pts, [11, 10, 9, 8], "bark_dk", G, sides=5, sub=1, col2="bark", smooth=False)
for i, pts in enumerate(([(0, -10, 306), (-34, -34, 296), (-52, -56, 272), (-50, -74, 246)], [(8, -10, 304), (38, -36, 292), (40, -62, 270), (58, -76, 240)],
                         [(6, 10, 304), (30, 44, 290), (40, 74, 262)], [(-8, 10, 304), (-34, 40, 292), (-44, 76, 258)],
                         [(14, 0, 306), (56, 4, 294), (84, 10, 262)], [(-14, 0, 306), (-54, 8, 294), (-86, 10, 258)])):
    mk.tube(f"TRoot{i}", pts, [15, 14, 13, 10], "bark", G, sides=6, sub=2, col2="root", smooth=False)
C = 17


def noise(*q):
    return random.Random(hash(tuple(round(v) for v in q))).random()


BLOBS = ((0, 0, 452, 92, 58), (-74, 0, 424, 62, 44), (78, 4, 430, 62, 44), (0, 66, 428, 66, 44), (0, -62, 430, 68, 44), (6, 0, 490, 62, 34))


def can_fill(X, Y, Z):
    m = np.zeros(X.shape, bool)
    for x, y, z, r, h in BLOBS:
        m |= ((X - x) / r) ** 2 + ((Y - y) / r) ** 2 + ((Z - z) / h) ** 2 < 1
    m &= Z > np.where(np.hypot(X, Y) < 66, 416, 394)
    N = np.vectorize(noise)(X, Y, Z)
    inner = m & np.roll(m, 1, 0) & np.roll(m, -1, 0) & np.roll(m, 1, 1) & np.roll(m, -1, 1) & np.roll(m, 1, 2) & np.roll(m, -1, 2)
    grow = (np.roll(m, 1, 0) | np.roll(m, -1, 0) | np.roll(m, 1, 1) | np.roll(m, -1, 1) | np.roll(m, 1, 2)) & (N > 0.86)
    return inner | (m & (N > 0.2)) | grow


FLOWERS = ((78, -66, 446), (-84, -44, 450), (-60, 74, 452), (96, 40, 452), (40, 84, 470))


def can_color(x, y, z, n):
    r = noise(x // 34, y // 34, z // 34, 5) * 0.55 + noise(x, y, z, *n) * 0.45
    t = r + (z - 440) / 160 + (0.18 if n[2] > 0 else -0.35 if n[2] < 0 else 0)
    return "lf_dp" if t < 0.14 else "lf_dk" if t < 0.4 else "lf" if t < 0.68 else "lf_lt"


canopy = mk.surface(mk.vgrid("Canopy", G, C, (-153, -153, 376), (153, 153, 546), can_fill, can_color))
# fleurs en croix, posées contre le feuillage
for i, (x, y, z) in enumerate(FLOWERS):
    n = Vector((x, y, 0)).normalized()
    t = Vector((-n.y, n.x, 0))
    c = (canopy(n * 400 + Vector((0, 0, z)), -n)[0] or n * 118 + Vector((0, 0, z))) - n * 1.5
    yaw = math.degrees(math.atan2(t.y, t.x))
    for q, (u, v) in enumerate(((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1))):
        mk.cbox(f"Fl{i}{q}", tuple(c + t * u * 13 + Vector((0, 0, v * 13))), (13, 14, 13), "pink_lt" if q == 0 else "pink", G, ch=0, rot=(0, 0, yaw))
for i, (x, y, z) in enumerate(((-92, -80, 436), (-104, -60, 424), (-78, -86, 458), (-66, -92, 446), (-112, 20, 440), (60, 104, 432))):
    mk.cbox(f"Bud{i}", (x, y, z), (14, 14, 14), "pink" if i % 2 else "pink_lt", G, ch=0)

# ---------------- LUCIOLES-LANTERNES ----------------
G = "Fireflies_Grp"
for i, (x, y, z) in enumerate(((-108, -40, 318), (108, 10, 352))):
    mk.cbox(f"Fly{i}", (x, y, z), (20, 20, 20), "lamp", G, ch=2, glow="lamp")
    mk.cbox(f"FlyCap{i}", (x, y, z + 14), (22, 22, 9), "ink", G, ch=2)
    for s in (1, -1):
        mk.cbox(f"FlyWing{i}{s}", (x + 11 * s, y, z + 25), (15, 12, 7), "wing", G, ch=0, rot=(0, -28 * s, 0))

vk.ground()

# =================================================================== ANIMATIONS
root = vk.S["root"]
LEGS = {"LegFL_Grp": 0.0, "LegBR_Grp": 0.1, "LegFR_Grp": 0.5, "LegBL_Grp": 0.6}
fx = vk.fx_burst("FX_Leaves", (0, -0.6, 0.3), 18, 0.1, "fx_leaf", radius=1.2, spread_z=0.2, seed=3)
for f in range(0, 47, 3):
    for g, ph in LEGS.items():
        t = math.tau * (f / 47 + ph)
        k(g, "Move", f, rot=(20 * math.sin(t), 0, 0), loc=(0, 0, 0.08 * max(0, math.cos(t))))
    k("Torso_Grp", "Move", f, rot=(0, 2.5 * math.sin(math.tau * f / 47), 0))
    k("Tree_Grp", "Move", f, rot=(3 * math.sin(math.tau * f / 23.5), 3 * math.sin(math.tau * f / 47 - 0.8), 0))
    k("Head_Grp", "Move", f, rot=(4 * math.sin(math.tau * f / 23.5), 0, 0))
for seg in ("Move", "Idle", "Hook", "Attack"):
    for f, a in ((0, 0), (24, 14), (47, 0)):
        k("Fireflies_Grp", seg, f, rot=(0, 0, a), loc=(0, 0, a / 120))
for f, a, b in ((0, 0, 0), (12, 5, 2), (24, 0, 0), (36, -5, -2), (47, 0, 0)):
    k("Tree_Grp", "Idle", f, rot=(b, a, 0))
    k("Head_Grp", "Idle", f, rot=(b * 2, 0, a * 2.4))
for f, y, z in ((0, 0, 0), (6, 0.42, 0), (26, 0.42, 0), (32, -0.1, 0), (47, 0, 0)):
    k("Head_Grp", "Hook", f, loc=(0, y, z))
for f, y, z, p in ((0, 0, 0, 0), (6, 0, -0.12, 0), (14, -0.05, -0.12, -4), (20, -0.15, -0.12, -3), (28, -0.3, -0.1, -5), (34, -0.7, 0.1, 6), (47, 0, 0, 0)):
    k(root, "Hook", f, loc=(0, y, z), rot=(p, 0, 0))
for f in range(6, 34, 3):
    k("Tree_Grp", "Hook", f, rot=(0, 5 if (f // 3) % 2 else -5, 0))
for f, z, p in ((0, 0, 0), (12, 0.35, -20), (16, 0.35, -21), (20, 0, 4), (24, 0, 0), (47, 0, 0)):
    k(root, "Attack", f, loc=(0, 0, z), rot=(p, 0, 0))
for f, a in ((0, 0), (12, 10), (20, -16), (26, 8), (34, -3), (42, 0)):
    k("Tree_Grp", "Attack", f, rot=(a, 0, 0))
for f, s in ((0, 2.6), (14, 7), (26, 2.6)):
    km("eye", "Attack", f, s * 0.6)
vk.fx_pop(fx, "Attack", 20, 38, grow=2.2, rise=(0, -0.2, 0.4), spin=(0, 0, 30))

mk.done(OUT, "sapling_turtle.blend", RENDER, ANIM)
