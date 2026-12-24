"""Rune-Owl (Rare) : hibou d'écorce couvert de mousse, ailes de feuilles, runes lumineuses, au plus près de la planche.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_rune_owl.py -- --out assets\\monsters\\rune_owl [--norender] [--noanim]
Coordonnées en pixels de la planche (mesh_kit) ; exporté en maillages par export_monster_mesh.py.
Animations (48 images chacune, à la suite) : Move (vol stationnaire puis bond), Idle (tête qui pivote par saccades,
runes qui pulsent), Hook (battements frénétiques, feuilles perdues), Attack (ailes déployées, éclat runique).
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

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/rune_owl")

HEX = {
    "bark": "5a4439", "bark_dk": "3d2e28", "bark_lt": "775c4d", "bark_red": "644339",
    "face": "a58a70", "face_dk": "846a55",
    "moss": "5f7d28", "moss_lt": "839f38", "moss_dk": "435c1e", "pale": "9fb07f",
    "leaf_b": "4d6b2b", "leaf_t": "a5b843",
    "teal_b": "3d5a45", "teal_m": "3b7667", "teal_t": "45b3ae",
    "claw": "33323d", "claw_lt": "4c4b58",
}
GLOW = {
    "rune": ("3fe6b4", 1.8),
    "shine": ("fbe9ff", 1.0),
    "fx_leaf": ("6af0b0", 1.6),
    "fx_rune": ("4ff0e0", 2.2),
}
mk.setup("RuneOwl", HEX, GLOW, px_height=480, height=2.5, texel=0.05, seed=21)
rnd = random.Random(8)

mk.group("Torso_Grp")
mk.group("Legs_Grp")
mk.group("Head_Grp", (0, 0, 245))
mk.group("Eyes_Grp", (0, -118, 340), "Head_Grp")
mk.group("WingL_Grp", (128, -10, 245))
mk.group("WingR_Grp", (-128, -10, 245))
mk.group("Tail_Grp", (0, 90, 130))


def noise(*k):
    return random.Random(hash(tuple(round(v) for v in k))).random()


BARKS = ("bark", "bark_dk", "bark_lt", "bark_red", "bark")

# ---------------- CORPS : douelles d'écorce en tonneau ----------------
G = "Torso_Grp"
CY = -34  # centre du tonneau
LV = ((72, 0.60), (88, 0.76), (115, 0.92), (150, 1.0), (195, 0.99), (235, 0.92), (262, 0.80))


def body(ang, z, out=0.0):
    """Point de la surface du tonneau : ang = 0 devant, + vers la gauche du monstre."""
    f = np.interp(z, [a for a, _ in LV], [b for _, b in LV])
    rx, ry = 124 * f + out, 112 * f + out
    c, s = math.cos(ang), math.sin(ang)
    p = 2.5
    n = (abs(s) ** p + abs(c) ** p) ** (-1 / p)
    return (s * n * rx, CY - c * n * ry, z)


N = 14
for i in range(N):
    a0, a1 = (i - 0.5) / N * math.tau, (i + 0.5) / N * math.tau
    g = 0.022
    push = (0, 5, 2, 7, 1, 6, 3)[i % 7]
    col = BARKS[i % 5]
    rings = []
    for z, _ in LV:
        zz = z + (noise(i, 5) * 14 if z == 72 else 0)
        o1, o2 = body(a0 + g, zz, push), body(a1 - g, zz, push)
        i2, i1 = body(a1 - g, zz, -22), body(a0 + g, zz, -22)
        rings.append([o1, o2, i2, i1])
    mk.loft(f"Stave{i}", rings, lambda r, j, col=col: mk.shade(col, (0.72 if r == 0 else 1.0) * (0.6 if j > 1 else 1)), G)
mk.loft("BodyCore", [[body(k / 12 * math.tau, z, -12) for k in range(12)] for z, _ in LV], "2c221e", G)
# éclats d'écorce sur le ventre
for i, (a, z, h, w) in enumerate(((0.9, 175, 90, 30), (-0.9, 165, 95, 28), (1.25, 140, 80, 30), (-1.25, 150, 85, 32),
                                  (0.62, 235, 50, 26), (-0.62, 238, 46, 26))):
    x, y, _ = body(a, z, 9)
    mk.cbox(f"Shard{i}", (x, y, z), (w, 12, h), BARKS[(i + 1) % 5], G, rot=(0, 0, math.degrees(a)), ch=4, taper=(0.7, 1))

# runes du torse : traits (abscisse, hauteur) relevés sur la planche
RUNES = [
    [(-27, 208), (26, 153), (0, 131), (-20, 117)], [(26, 212), (-24, 156), (0, 131)], [(-8, 104), (4, 98)],
    [(-43, 236), (-63, 205), (-84, 221)], [(-94, 196), (-72, 182), (-55, 168), (-53, 138)], [(-68, 128), (-78, 116), (-62, 106)],
    [(-92, 162), (-80, 158)],
    [(54, 236), (69, 221), (86, 218), (62, 199)], [(96, 196), (76, 185), (59, 168), (57, 141)], [(72, 126), (62, 117), (78, 108)],
    [(80, 162), (88, 158)],
]


def on_body(x, z, out, back=False):
    """Angle du tonneau dont l'abscisse vaut x à la hauteur z."""
    lo, hi = -1.45, 1.45
    for _ in range(24):
        m = (lo + hi) / 2
        if body(m, z)[0] < x:
            lo = m
        else:
            hi = m
    x, y, z = body(lo, z, out)
    return (x, y, z)


for i, pts in enumerate(RUNES):
    P = []
    for a, b in zip(pts, pts[1:]):
        P += [on_body(a[0] + (b[0] - a[0]) * t / 3, a[1] + (b[1] - a[1]) * t / 3, 8) for t in range(3)]
    P.append(on_body(*pts[-1], 8))
    mk.tube(f"Rune{i}", P, 4.6, "rune", G, sides=4, sub=1, smooth=False, glow="rune")

# ---------------- DOS : planches pointues et runes ----------------


def plank(name, x, y, ztop, zbot, w, col, grp, tilt=0, yaw=0, th=20, point=0.6):
    """Planche verticale à bout pointu ; tilt = le bas s'écarte vers l'arrière."""
    h = ztop - zbot
    pts = []
    for yy in (-th / 2, th / 2):
        k = 3 if yy > 0 else 0
        for xx in (-1, 1):
            pts += [(xx * (w / 2 - k), yy, -k), (xx * (w / 2 - k), yy, -h + w * point), (xx * w * 0.12, yy, -h + k)]
    mk.hull(name, pts, mk.shade(col, 0.82), grp, col_top=col, at=(x, y, ztop), rot=(tilt, 0, yaw))


for i, (x, y, z1, z0, w, c, yaw) in enumerate((  # le bouclier central passe devant les feuilles
    (0, 108, 292, 116, 78, "bark_lt", 0), (-56, 96, 280, 150, 44, "bark", 8), (56, 96, 284, 146, 44, "bark_red", -8),
    (-88, 62, 280, 166, 38, "bark_dk", 28), (88, 62, 276, 160, 38, "bark", -28), (-112, 34, 270, 165, 38, "bark", 52),
    (112, 34, 268, 170, 38, "bark_dk", -52))):
    plank(f"BackPlank{i}", x, y, z1, z0, w, c, G, tilt=8, yaw=yaw)


def back_y(z, z1=292, y=108, tilt=8):
    return y + (z1 - z) * math.sin(math.radians(tilt)) + 13


for i, pts in enumerate((
    [(0, 270), (0, 200)], [(0, 262), (-22, 238), (0, 206), (22, 238), (0, 262)], [(20, 208), (-18, 186)],
    [(-18, 186), (4, 160), (18, 178), (-4, 196)], [(4, 160), (2, 142)])):
    mk.tube(f"BackRune{i}", [(-x, back_y(z), z) for x, z in pts], 4.6, "rune", G, sides=4, sub=1, smooth=False, glow="rune")
for i, (x, z, a, b) in enumerate(((52, 238, 12, 6), (50, 204, 0, 16), (-48, 268, 10, 8), (-54, 212, 0, 14), (-46, 196, 8, 4),
                                  (92, 226, 12, 8), (-94, 226, 10, -8))):
    y = (112 if abs(x) < 70 else 74) + (276 - z) * 0.14 + 4
    mk.tube(f"BackMark{i}", [(-x - a, y, z - b), (-x + a, y, z + b)], 4.4, "rune", G, sides=4, sub=1, smooth=False, glow="rune")
# feuilles sarcelle sous les planches
for i, (x, z, L, w) in enumerate(((-104, 190, 62, 40), (104, 190, 62, 40), (-72, 182, 62, 42), (72, 182, 62, 42),
                                  (-86, 150, 66, 42), (86, 150, 66, 42), (-44, 172, 64, 42), (44, 172, 64, 42))):
    mk.leaf(f"BackLeaf{i}", (x, 70 - abs(x) * 0.12, z), (x * 0.0015, 0.5, -0.85), (x * 0.004, 1, 0.3), L, w, "teal_b", "teal_t", G,
            col_mid="teal_m")

# ---------------- COL DE MOUSSE ----------------


def collar(X, Y, Z):
    F = np.zeros(X.shape, bool)
    for i, j, k in np.ndindex(X.shape):
        x, y, z = X[i, j, k], Y[i, j, k], Z[i, j, k]
        d = ((abs(x) / 128) ** 2.6 + (abs(y + 18) / 118) ** 2.6) ** (1 / 2.6)
        if not 0.86 < d < 1.2:
            continue
        if y < -60 and abs(x) < 58 + max(0, 262 - z):
            continue
        r = noise(x // 24, y // 24, 1)
        low = 226 - 26 * r if y > -60 else 236 - 24 * r
        top = 276 + 18 * noise(x // 24, y // 24, 2) - 40 * max(0, d - 1)
        F[i, j, k] = low < z < top and noise(x, y, z) < 0.86 and (y < 78 or abs(x) > 70)
    return F


MOSS = ("moss", "moss_lt", "moss_dk", "moss", "moss_lt")
mk.vgrid("Collar", G, 13, (-156, -156, 196), (156, 130, 300), collar,
         lambda x, y, z, n: mk.shade(MOSS[int(noise(x, y, z) * 5)], 1.12 if n[2] > 0 else 0.95), jitter=0.07)
# brindilles aux épaules
for sx in (1, -1):
    mk.tube(f"Twig{sx}", [(142 * sx, -16, 280), (152 * sx, -18, 306), (156 * sx, -18, 332)], [7, 5], "bark", G, sides=5, sub=2)
    mk.tube(f"TwigB{sx}", [(152 * sx, -18, 306), (168 * sx, -20, 318)], [5, 4], "bark_dk", G, sides=5, sub=1)
    for i, (x, z, s) in enumerate(((154, 342, 19), (176, 320, 17), (140, 300, 14))):
        mk.cbox(f"TwigLeaf{sx}{i}", (x * sx, -18, z), (s, s, s), "moss_lt" if i else "moss", G, ch=2, rot=(0, 0, 15))

# ---------------- TÊTE ----------------
G = "Head_Grp"
mk.cbox("HeadCore", (0, -4, 345), (236, 206, 190), "2f2520", G, ch=16)


def ring_point(t):
    """Contour de la tête vu du dessus : t de 0 (joue gauche) à 1 (joue droite) en passant par l'arrière."""
    path = [(126, -92), (128, 60), (96, 100), (-96, 100), (-128, 60), (-126, -92)]
    seg = [math.dist(a, b) for a, b in zip(path, path[1:])]
    d = t * sum(seg)
    for (a, b), L in zip(zip(path, path[1:]), seg):
        if d <= L:
            f = d / L
            return a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f, math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))
        d -= L
    return *path[-1], -90


NP = 17
for i in range(NP):
    x, y, yaw = ring_point((i + 0.5) / NP)
    back = y > 60
    top = 425 + 22 * noise(i, 1)
    bot = (262 - 22 * noise(i, 2)) if not back else 250 - 34 * noise(i, 2) - (26 if abs(x) < 50 else 0)
    plank(f"HeadPlank{i}", x, y, top, bot, 40, BARKS[(i * 3) % 5], G, tilt=2 if back else 0, yaw=yaw + 180, th=16 + 8 * noise(i, 3),
          point=0.45 if back else 0.2)
for i, pts in enumerate(([(-40, 338), (-52, 326)], [(-22, 322), (-36, 306), (-18, 296), (-10, 310), (-22, 322)], [(-34, 344), (-46, 350)])):
    mk.tube(f"HeadRune{i}", [(-x, 116, z) for x, z in pts], 4.4, "rune", G, sides=4, sub=1, smooth=False, glow="rune")

# disque facial en pixels : contour en escalier, paupières noires
FC = 9.5


def face_fill(X, Y, Z):
    ax = np.abs(X)
    disc = (ax < 118) & (Z < 392 - np.maximum(0, 70 - ax) * 0.2) & (Z > 268 + np.maximum(0, ax - 70) * 0.75 + np.maximum(0, 24 - ax) * 0.4)
    disc &= Z < 330 + ax * 0.62
    return disc & ((Y > -118) | (Z < 316) | (ax > 98))


def face_color(x, y, z, n):
    ax, r = abs(x), noise(x, z, 4)
    if n[1] >= 0:
        return "face_dk"
    ex, ez = ax - 64, z - 341
    if (abs(ex) < 36 and abs(ez) < 30) and not (abs(ex) > 26 and abs(ez) > 20):
        return "1b1614"
    if abs(ex) < 45 and -42 < ez < 36:
        return "6b5443" if r < 0.6 else "face_dk"
    if ax > 100 or z < 284:
        return "face_dk" if r < 0.6 else "face"
    return "b79b80" if r > 0.6 else "face"


mk.vgrid("Face", G, FC, (-123.5, -127, 262), (123.5, -98.5, 404.5), face_fill, face_color)
# front : planche centrale et rune en losange
mk.hull("Forehead", [(-48, -112, 440), (48, -112, 440), (-40, -126, 432), (40, -126, 432), (-20, -124, 360), (20, -124, 360),
                     (0, -122, 348), (-44, -100, 380), (44, -100, 380)], "bark_dk", G, col_top="bark_lt")
for nm, h, r in (("Rhomb", 32, 4.8), ("RhombIn", 8, 6)):
    P = [(0, 398 + h), (h * 0.92, 398), (0, 398 - h), (-h * 0.92, 398), (0, 398 + h)]
    mk.tube(nm, [(x, -128 + (z - 398) * 0.02, z) for x, z in P], r, "rune", G, sides=4, sub=1, smooth=False, glow="rune")


# sourcils : V vert pâle en pixels puis mousse épaisse
def brow_fill(X, Y, Z):
    ax = np.abs(X)
    line = 352 + np.maximum(0, ax - 22) * 0.42
    return (Z > line - 2) & (Z < line + 22) & (ax < 74) | ((ax < 26) & (Z > 340) & (Z < 362))


mk.vgrid("PaleBrow", G, 9, (-76.5, -140, 336), (76.5, -113, 399), brow_fill,
         lambda x, y, z, n: "b4c394" if n[2] > 0 or noise(x, z) > 0.6 else "8ba06a")


def vmoss(X, Y, Z):
    F = np.zeros(X.shape, bool)
    for i, j, k in np.ndindex(X.shape):
        x, y, z = abs(X[i, j, k]), Y[i, j, k], Z[i, j, k]
        s = 1 if X[i, j, k] > 0 else -1
        line = 372 + (x - 34) * 0.92  # diagonale du V
        w = 22 + 10 * noise(x // 22 * s, y // 22, 6)
        v = abs(z - line) < w and 34 < x < 128 and y < -92 - (x > 100) * -14
        top = z > 432 and z < 450 + 14 * noise(x // 24 * s, y // 24, 7) and x < 126 and y < 100 and (
            noise(x // 36 * s, y // 36, 8) < 0.42)
        side = x > 122 and -10 < y < 96 and noise(y // 39, s, 11) < 0.6 and z > 425 - 80 * noise(y // 26, s, 9) ** 2 and z < 446
        back = y > 98 and x < 126 and z > 440 - 70 * noise(x // 26 * s, 10) ** 2 and z < 446 and x > 58
        F[i, j, k] = (v or top or side or back) and noise(x * s, y, z) < 0.88
    return F


mk.vgrid("HeadMoss", G, 13, (-143, -143, 339), (143, 117, 469), vmoss,
         lambda x, y, z, n: mk.shade(MOSS[int(noise(x, y, z, 2) * 5)], 1.15 if n[2] > 0 else 0.95), jitter=0.07)
for i, (y, z, s) in enumerate(((20, 330, 20), (60, 352, 16), (-30, 372, 16), (40, 300, 13))):
    mk.cbox(f"SideTuft{i}", (138, y, z), (s, s, s), "moss_lt" if i % 2 == 0 else "moss", G, ch=2, sym=True)

# bec
mk.hull("Beak", [(-21, -122, 344), (21, -122, 344), (-23, -122, 310), (23, -122, 310), (0, -154, 336), (-13, -158, 316), (13, -158, 316),
                 (-9, -164, 290), (9, -164, 290), (0, -160, 263), (-10, -132, 284), (10, -132, 284)], "claw", G, col_top="claw_lt")
# aigrettes : éclats de bois et plume sombre
for i, (p, d, L, w, c, t) in enumerate((
    ((96, -104, 398), (0.84, 0.0, 0.5), 104, 44, "bark_dk", "bark_lt"), ((104, -92, 380), (0.9, 0.2, 0.36), 84, 38, "bark", "bark_red"),
    ((112, -66, 404), (0.72, 0.4, 0.56), 96, 40, "bark_dk", "bark"), ((118, -34, 398), (0.55, 0.62, 0.5), 92, 36, "bark", "bark_lt"),
    ((112, -58, 426), (0.42, 0.1, 0.9), 84, 38, "34433b", "4c7568"), ((112, -26, 424), (0.45, 0.5, 0.8), 74, 32, "2f3f37", "44695d"))):
    mk.leaf(f"Tuft{i}", p, d, (0.2, -0.9, 0.5), L, w, c, t, G, thick=0.42, wide=0.5, sym=True)
# feuilles au sommet et sur la nuque
for i, (p, d, n, L, w, a, b) in enumerate((
    ((0, 40, 452), (0, 0.9, 0.12), (0, 0, 1), 74, 52, "teal_b", "teal_m"), ((-20, 20, 450), (-0.7, 0.4, 0.2), (0, 0, 1), 56, 40, "teal_b", "teal_m"),
    ((20, 20, 450), (0.7, 0.4, 0.2), (0, 0, 1), 56, 40, "teal_b", "teal_m"), ((0, 0, 452), (0, -0.8, 0.25), (0, 0, 1), 46, 36, "teal_b", "teal_m"),
    ((-14, 104, 448), (-0.62, 0.3, -0.72), (0, 1, 0.3), 66, 46, "teal_b", "teal_m"), ((14, 104, 448), (0.62, 0.3, -0.72), (0, 1, 0.3), 66, 46, "teal_b", "teal_m"),
    ((0, 106, 380), (0, 0.22, -0.97), (0, 1, 0.2), 70, 50, "leaf_b", "leaf_t"), ((-36, 104, 404), (-0.35, 0.2, -0.9), (0, 1, 0.2), 58, 42, "teal_b", "teal_m"),
    ((38, 104, 404), (0.35, 0.2, -0.9), (0, 1, 0.2), 58, 42, "teal_b", "teal_m"), ((0, 112, 440), (0, 0.3, -0.95), (0, 1, 0.25), 78, 58, "leaf_b", "leaf_t"))):
    mk.leaf(f"Nape{i}", p, d, n, L, w, a, b, G)

# yeux : iris en dégradé de pixels, pupille ronde
E = "Eyes_Grp"


def eye_color(x, y, z, n):
    ex, ez = abs(x) - 64, z - 341
    if (ex + 3) ** 2 + (ez - 4) ** 2 < 14.5**2:
        return "17110f"
    t = (ez + 24) / 48
    return mk.mix(mk.mix("ffd23a", "f08a1e", min(1, t * 1.7)), "c8401c", max(0, t * 1.8 - 0.9))


mk.vgrid("Iris", E, 6, (34, -132, 317), (94, -114, 365),
         lambda X, Y, Z: ~((np.abs(X - 64) > 24) & (np.abs(Z - 341) > 16)) & ~((np.abs(X - 64) > 18) & (np.abs(Z - 341) > 20)),
         eye_color, sym=True, jitter=0.03)
mk.cbox("Shine", (56, -133, 354), (9, 4, 9), "shine", E, ch=0, sym=True, glow="shine")

# ---------------- AILES ----------------
for side, sx in (("L", 1), ("R", -1)):
    G = f"Wing{side}_Grp"
    mk.hull(f"WingCore{side}", [(sx * x, y, z) for x, y, z in (
        (118, -88, 240), (118, 60, 250), (146, -80, 236), (150, 50, 240), (122, -70, 110), (172, -30, 130), (166, 80, 110), (124, 130, 90))],
        "bark_dk", G, col_top="bark")
    # plumes de bois à l'avant de l'aile
    for i, (y, z, L, x) in enumerate(((-104, 226, 130, 132), (-96, 206, 140, 150), (-80, 196, 135, 168), (-60, 180, 130, 172), (-88, 160, 96, 142),
                                      (-20, 168, 130, 150), (20, 160, 125, 150))):
        mk.leaf(f"WoodFeather{side}{i}", (sx * x, y, z), (sx * 0.12, 0.22 + i * 0.04, -0.95), (sx, -0.55 if i < 5 else 0, 0.1), L, 38,
                "bark_dk", ("bark_lt", "bark_red", "bark")[i % 3], G, thick=0.2, wide=0.55)
    # rangées de plumes-feuilles, de bas en haut (les hautes recouvrent les basses)
    for r in range(6):
        n = (5, 5, 5, 5, 4, 4)[r]
        for i in range(n):
            f = i / (n - 1)
            y = -84 + r * 27 + f * (150 - r * 3)
            z = 238 - r * 29 + f * (22 - r * 8) + (4 if i % 2 else -4)
            back = 0.22 + 0.45 * f + r * 0.05
            d = (sx * (0.42 - 0.04 * r), back, -0.9 + 0.08 * f)
            L, w = 82 + 4 * r + 10 * f, 60
            green = max(0, 1 - r * 0.62 - 0.1 * f)
            j = rnd.uniform(-0.12, 0.12)
            b = mk.shade(mk.mix("teal_b", "leaf_b", green), 1 + j)
            m = mk.shade(mk.mix("teal_m", "71902f", green), 1 + j)
            t = mk.mix("teal_t", "leaf_t", green)
            if r > 1 and (i * 5 + r * 3) % 7 == 0:
                b, m, t = "bark_dk", "bark", "bark_lt"
            mk.leaf(f"Feather{side}{r}_{i}", (sx * (154 + r * 11 - 5 * f * r), y, z), d, (sx, -0.1, 0.42), L, w, b, t, G, col_mid=m, thick=0.17)
    # plumes tournées vers l'avant et vers l'arrière (silhouette de face et de dos)
    for r in range(4):
        for i in range(3 if r < 3 else 2):
            green = max(0, 1 - r * 0.55)
            b, m, t = mk.mix("teal_b", "leaf_b", green), mk.mix("teal_m", "71902f", green), mk.mix("teal_t", "leaf_t", green)
            x, z = 146 + i * 17 + r * 5, 246 - r * 36 - i * 14
            mk.leaf(f"FrontF{side}{r}{i}", (sx * x, -92 + i * 22 + r * 6, z), (sx * 0.26, 0.06, -0.96), (sx * 0.62, -0.78, 0.2),
                    76, 50, b, t, G, col_mid=m, thick=0.17)
            mk.leaf(f"RearF{side}{r}{i}", (sx * (x - 4), 74 + r * 14 - i * 16, z), (sx * 0.24, 0.4, -0.88), (sx * 0.55, 0.8, 0.3),
                    78, 52, b, t, G, col_mid=m, thick=0.17)
    # rémiges : longues plumes vers l'arrière
    for i, (y, z, L) in enumerate(((120, 176, 110), (132, 150, 120), (134, 124, 118), (110, 100, 104), (84, 82, 88))):
        mk.leaf(f"Primary{side}{i}", (sx * (152 - i * 4), y, z), (sx * 0.06, 0.8, -0.62), (sx, 0.1, 0.4), L, 40, "teal_b", "teal_t", G,
                col_mid="teal_m", thick=0.14)

# ---------------- QUEUE ----------------
G = "Tail_Grp"
mk.hull("TailCore", [(-60, 60, 150), (60, 60, 150), (-50, 70, 80), (50, 70, 80), (-30, 190, 70), (30, 190, 70)], "bark_dk", G)
for i, (x, y, z, dx, L, w, c) in enumerate((
    (-84, 96, 118, -0.22, 150, 50, 1), (84, 96, 118, 0.22, 150, 50, 1), (-46, 112, 116, -0.12, 176, 54, 0), (46, 112, 116, 0.12, 176, 54, 0),
    (0, 124, 116, 0, 200, 62, 0), (-28, 104, 136, -0.08, 128, 48, 1), (28, 104, 136, 0.08, 128, 48, 1), (-64, 88, 140, -0.15, 104, 50, 0),
    (64, 88, 140, 0.15, 104, 50, 0), (0, 108, 128, 0, 100, 58, 0))):
    if c:
        mk.leaf(f"TailBark{i}", (x * 0.9, y, z + 6), (dx, 0.78, -0.6), (0, 0.6, 0.8), L * 0.86, w * 0.8, "bark_dk", "bark_lt", G, thick=0.2)
    mk.leaf(f"Tail{i}", (x, y, z), (dx, 0.80, -0.56), (0, 0.6, 0.8), L, w, "teal_b", "teal_t", G, col_mid="teal_m", thick=0.14)

# ---------------- PATTES ----------------
G = "Legs_Grp"


def thigh(X, Y, Z):
    return (((np.abs(X) - 62) / 40) ** 2 + ((Y + 14) / 46) ** 2 < 1) & (Z < 112)


mk.vgrid("Thigh", G, 13, (-104, -66, 48), (104, 38, 113), thigh,
         lambda x, y, z, n: MOSS[int(noise(x, y, z, 5) * 5)] if noise(x, z) < 0.8 else "bark", jitter=0.08)
for sx in (1, -1):
    mk.cbox(f"Ankle{sx}", (68 * sx, -16, 38), (56, 60, 40), "bark_dk", G, ch=5, col_top="bark")
    mk.cbox(f"Foot{sx}", (72 * sx, -34, 22), (86, 84, 28), "bark_red", G, ch=4, col_top="bark_lt")
    for t in (-1, 0, 1):
        x = (74 + t * 31) * sx
        mk.cbox(f"Toe{sx}{t}", (x, -80 + abs(t) * 6, 21), (28, 48, 34), "bark", G, ch=4, col_top="bark_lt")
        mk.hull(f"Claw{sx}{t}", [(x + a, y + abs(t) * 6, z) for a, y, z in (
            (-11, -100, 34), (11, -100, 34), (-11, -100, 4), (11, -100, 4), (-8, -122, 24), (8, -122, 24), (-5, -126, 0), (5, -126, 0))],
            "claw", G, col_top="claw_lt")
    mk.cbox(f"BackToe{sx}", (72 * sx, 24, 14), (30, 40, 26), "bark", G, ch=4)
mk.leaf("BellyLeaf", (0, -70, 82), (0, -0.1, -1), (0, -1, 0), 44, 52, "teal_b", "teal_m", "Torso_Grp")

vk.ground()

# ---------------- EFFETS ----------------
leaves = vk.fx_burst("FX_Leaves", (0, 0.1, 0.9), 14, 0.1, "fx_leaf", radius=1.2, spread_z=0.6, seed=3)
leaves2 = vk.fx_burst("FX_Leaves2", (0, 0.2, 1.1), 10, 0.08, "fx_leaf", radius=1.0, spread_z=0.5, seed=4)
runeburst = vk.fx_burst("FX_RuneBurst", (0, -0.7, 1.1), 18, 0.09, "fx_rune", radius=0.9, spread_z=0.7, seed=5)
hop_leaves = vk.fx_burst("FX_HopLeaves", (0, 0, 0.1), 8, 0.07, "fx_leaf", radius=0.8, spread_z=0.05, seed=6)

# =================================================================== ANIMATIONS
R = "RuneOwl_Root"
root = vk.GROUPS.get(R) or vk.S["root"]


def flap(seg, f, a):
    k("WingL_Grp", seg, f, rot=(0, -a, 0))
    k("WingR_Grp", seg, f, rot=(0, a, 0))


# Move : décolle, vol stationnaire bas (battements doux), puis bond rapide et atterrissage
for f, z, a in ((0, 0, 0), (4, 0.15, 70), (8, 0.45, 15), (12, 0.55, 75), (16, 0.48, 15), (20, 0.56, 75),
                (24, 0.5, 15), (28, 0.55, 70), (32, 0.4, 20)):
    k(root, "Move", f, loc=(0, 0, z))
    flap("Move", f, a)
for f, z, y in ((36, 0.9, -0.6), (40, 0.25, -1.0), (42, 0.0, -1.0), (47, 0.0, 0.0)):
    k(root, "Move", f, loc=(0, y, z))
flap("Move", 36, 90)
flap("Move", 40, 30)
flap("Move", 43, 0)
k(root, "Move", 43, scl=(1.08, 1.08, 0.88))
k(root, "Move", 46, scl=1.0)
k(root, "Move", 0, scl=1.0)
vk.fx_pop(hop_leaves, "Move", 42, 47, grow=1.8, rise=(0, 0, 0.2))

# Idle : la tête pivote par saccades (jusqu'à 180°), les runes pulsent, léger dandinement
for f, a in ((0, 0), (6, 0), (7, 55), (12, 55), (13, 120), (16, 180), (26, 180), (27, 90), (32, 90), (33, 0),
             (38, 0), (39, -70), (44, -70), (45, 0)):
    k("Head_Grp", "Idle", f, rot=(0, 0, a), interp="CONSTANT")
for f, r in ((0, 0), (12, 3), (24, 0), (36, -3), (47, 0)):
    k("Torso_Grp", "Idle", f, rot=(0, r, 0))
for f, s in ((0, 1.8), (8, 4.5), (16, 1.0), (24, 4.5), (32, 1.0), (40, 4.5), (47, 1.8)):
    km("rune", "Idle", f, s)
flap("Idle", 0, 0)
flap("Idle", 20, 10)
flap("Idle", 24, 0)

# Hook : bat frénétiquement des ailes en reculant, puis cède et est tiré vers l'avant (le joueur, -Y)
for f in range(0, 44, 4):
    flap("Hook", f, 25)
    flap("Hook", f + 2, 95)
flap("Hook", 46, 10)
for f, y, z, tilt in ((0, 0, 0, 0), (6, 0.35, 0.35, -18), (14, 0.5, 0.45, -22), (20, 0.4, 0.4, -15),
                      (26, 0.55, 0.5, -24), (32, 0.1, 0.35, -5), (38, -0.7, 0.25, 15), (44, -1.1, 0.1, 10),
                      (47, 0, 0, 0)):
    k(root, "Hook", f, loc=(0, y, z), rot=(tilt, 0, 0))
vk.fx_pop(leaves, "Hook", 6, 26, grow=2.2, rise=(0, 0.6, -0.4), spin=(0, 0, 90))
vk.fx_pop(leaves2, "Hook", 22, 42, grow=2.0, rise=(0, 0.4, -0.5), spin=(0, 0, -80))

# Attack : déploie ses ailes, relève la tête (hululement), runes éblouissantes, éclat d'énergie runique
for f, a in ((0, 0), (6, 110), (30, 115), (36, 60), (44, 0)):
    flap("Attack", f, a)
for f, r in ((0, 0), (6, -10), (10, -22), (14, -18), (18, -24), (26, -20), (32, 0), (44, 0)):
    k("Head_Grp", "Attack", f, rot=(r, 0, 0))
for f, z in ((0, 0), (8, 0.25), (28, 0.25), (36, 0)):
    k(root, "Attack", f, loc=(0, 0, z))
for f, s in ((0, 1.8), (6, 3.0), (12, 9.0), (26, 9.0), (34, 1.8)):
    km("rune", "Attack", f, s)
vk.fx_pop(runeburst, "Attack", 12, 30, grow=3.2, rise=(0, -0.8, 0.2), spin=(0, 0, 45))

mk.done(OUT, "rune_owl.blend", RENDER, ANIM)
