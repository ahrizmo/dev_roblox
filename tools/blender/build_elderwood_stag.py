"""Elderwood-Stag (Légendaire) : cerf de bois vivant couvert de feuillage, runes dorées, ramure fleurie et lucioles, au
plus près de la planche.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_elderwood_stag.py -- --out assets\\monsters\\elderwood_stag [--norender] [--noanim]
Coordonnées en pixels de la planche (mesh_kit) ; exporté en maillages par export_monster_mesh.py.
Animations (48 images chacune) : Move (galop bondissant, traînée de pétales), Idle (tête fière, ramure qui ondule,
lucioles en orbite), Hook (se cabre, secoue sa ramure, explosion de pétales, puis tiré), Attack (frappe du sabot,
racines lumineuses, coup de tête circulaire).
"""

import math
import os
import random
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
from voxel_kit import box, k, km  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/elderwood_stag")

HEX = {
    "bark": "6d4634", "bark_dk": "55352a", "bark_lt": "82573f", "tan": "c49c7c", "tan_dk": "a07a5d",
    "leaf": "5f8a2c", "leaf_lt": "86ae3e", "leaf_dk": "3f6426", "leaf_deep": "2a4a28",
    "hoof": "4a2c26", "hoof_dk": "2f1b18", "antler": "573529", "antler_t": "a87c50",
    "pink": "ee9fb8", "pink_dk": "d27890", "yellow": "f5cf5a", "nose": "2e1c18", "cap": "4a3626",
}
GLOW = {
    "rune": ("ffc24a", 2.4),
    "eye": ("52e6f2", 2.0),
    "flower": ("4fcfe0", 1.2),
    "firefly": ("ffd65a", 4.0),
    "fx_petal": ("f8b4d2", 0.9),
    "fx_root": ("c8ff6a", 2.4),
}
mk.setup("ElderwoodStag", HEX, GLOW, px_height=500, height=6.05, texel=0.1, seed=41)
rnd = random.Random(9)

mk.group("Torso_Grp", (0, 0, 190))
mk.group("Head_Grp", (0, -108, 232))
mk.group("Fireflies_Grp", (0, -70, 410), "Head_Grp")
mk.group("LegFL_Grp", (40, -95, 150))
mk.group("LegFR_Grp", (-40, -95, 150))
mk.group("LegBL_Grp", (40, 90, 165))
mk.group("LegBR_Grp", (-40, 90, 165))
mk.group("Tail_Grp", (0, 132, 232))
C = 8


def noise(*k_):
    return random.Random(hash(tuple(round(float(v)) for v in k_))).random()


def seg_dist(y, z, a, b):
    ax, ay, bx, by = *a, *b
    t = max(0, min(1, ((y - ax) * (bx - ax) + (z - ay) * (by - ay)) / ((bx - ax) ** 2 + (by - ay) ** 2)))
    return math.hypot(y - ax - t * (bx - ax), z - ay - t * (by - ay))


def wood(x, y, z, n):
    """Bois : veines verticales, quelques pixels clairs."""
    r, v = noise(x, y, z, *n), noise(x // 16 if n[1] else y // 16, 7, n[0])
    c = mk.mix("bark_dk", "bark", 0.35 + 0.65 * v)
    return "bark_lt" if r > 0.9 else mk.shade(c, 1.05 if r > 0.5 else 0.96)


# ---------------- CORPS ----------------
G = "Torso_Grp"


def torso_solid(X, Y, Z, grow=0):
    g = grow
    a = np.abs(X)
    body = (a < 58 + g) & (Y > -118 - g) & (Y < 138 + g) & (Z > 128 - g + np.maximum(0, Y) * 0.05) & (Z < 238 + g)
    body &= ~((a > 48 + g) & ((Z > 228 + g) | (Z < 138 - g))) & ~((Y > 126 + g) & (Z < 160 - g))
    chest = (a < 62 + g) & (Y > -152 - g) & (Y < -48 + g) & (Z > 118 - g + np.maximum(0, -118 - Y) * 0.9) & (Z < 246 + g)
    chest &= ~((a > 46 + g) & (Y < -142 - g))
    return body | chest


RUNES = {
    "side": (((-80, 148), (-88, 176)), ((-88, 176), (-62, 198)), ((-20, 146), (28, 212)), ((66, 192), (84, 160)), ((68, 160), (102, 128)),
             ((-74, 160), (-66, 150))),
    "neck": (((-100, 284), (-146, 204)),),
}


def rune_at(y, z, which):
    return any(seg_dist(y, z, a, b) < 5.2 for a, b in RUNES[which]) and noise(y, z, 77) < 0.86


def torso_color(x, y, z, n):
    if n[0] and rune_at(y, z, "side"):
        return "rune"
    if n[2] < 0 or (z < 138 and abs(y) < 60):
        return "tan" if noise(x, y, z) > 0.3 else "tan_dk"
    if n[1] < 0 and abs(x) < 16 and z > 160:
        return "tan"
    return wood(x, y, z, n)


mk.vgrid("Body", G, C, (-64, -152, 112), (64, 144, 248), torso_solid, torso_color)
GREENS = ("leaf", "leaf_lt", "leaf", "leaf_dk", "leaf")


def leaf_color(x, y, z, n):
    c = GREENS[int(noise(x // 12, y // 12, z // 12, 5) * 5)]
    return mk.shade(c, (1.12 if n[2] > 0 else 0.92) * (0.93 + 0.14 * noise(x, y, z, *n)))


def mantle(X, Y, Z):
    """Manteau de feuilles du dos et des épaules : coque d'un voxel ou deux autour du corps."""
    shell = torso_solid(X, Y, Z, 12) & ~torso_solid(X, Y, Z)
    F = np.zeros(X.shape, bool)
    for i, j, q in zip(*np.nonzero(shell)):
        x, y, z = X[i, j, q], Y[i, j, q], Z[i, j, q]
        r = noise(y // 16, x > 0, 2)
        if y < -128:
            low = 138 + abs(x) * 0.85 + 10 * r
        elif y < -46:
            low = 176 + (y + 128) * 0.45 + 22 * r
        elif y > 62:
            low = 206 - 30 * r
        else:
            low = 232 - 14 * r
        if y < -140 and abs(x) < 14 and z > 178:
            continue
        F[i, j, q] = z > low and (y > -112 or z < 226 + (y + 112) * 0.4) and noise(x, y, z, 8) < 0.93
    return F


mk.vgrid("Mantle", G, C, (-80, -168, 104), (80, 152, 256), mantle, leaf_color, jitter=0.07)
# relief : feuilles-plaquettes et pousses sur le manteau
for i in range(90):
    sx = rnd.choice((1, -1))
    zone = i % 3
    if zone == 0:
        p, d = (sx * 74, rnd.uniform(-140, -60), 0), (sx, 0, 0)
        p = (p[0], p[1], 190 + (p[1] + 128) * 0.45 + rnd.uniform(0, 48))
    elif zone == 1:
        p, d = (rnd.uniform(-60, 60), rnd.uniform(-60, 140), 252), (0, 0, 1)
    else:
        x = rnd.uniform(-62, 62)
        p, d = (x, -166, 146 + abs(x) * 0.8 + rnd.uniform(0, 34)), (0, -1, 0)
        if abs(x) < 16 and p[2] > 180:
            continue
    mk.cbox(f"MLeaf{i}", p, (16, 16, 6) if d[2] else (7, 15, 18) if d[0] else (15, 7, 18), rnd.choice(GREENS), G,
            rot=(rnd.uniform(-22, 22), rnd.uniform(-22, 22), rnd.uniform(-25, 25)), ch=0)
for i, (x, y) in enumerate(((20, -20), (-30, 30), (34, 70), (-16, 100), (6, 50), (-40, -10))):
    mk.cbox(f"Sprout{i}", (x, y, 262), (6, 6, 18), "leaf_dk", G, ch=0)
    mk.cbox(f"SproutL{i}", (x + 7, y, 272), (15, 11, 8), "leaf_lt", G, ch=0, rot=(0, -20, 30 * i))

# ---------------- COU ET TÊTE ----------------
G = "Head_Grp"


def neck_c(Z):
    t = np.clip((Z - 220) / 110, 0, 1)
    return -104 - 24 * t, 50 - 14 * t, 46 - 13 * t  # centre y, demi-profondeur, demi-largeur


def neck_solid(X, Y, Z, g=0):
    cy, hd, hw = neck_c(Z)
    ax, ay = np.abs(X), np.abs(Y - cy)
    return (ax < hw + g) & (ay < hd + g) & ~((ax > hw + g - 8) & (ay > hd + g - 8)) & (Z > 214) & (Z < 322 + g)


def neck_color(x, y, z, n):
    if n[0] and rune_at(y, z, "neck"):
        return "rune"
    if n[1] < 0 and 20 < abs(x) < 34 and seg_dist(abs(x), z, (34, 286), (20, 214)) < 5 and noise(x, z, 3) < 0.85:
        return "rune"
    if n[1] < 0 and abs(x) < 20:
        return mk.mix("tan", "tan_dk", noise(x, y, z) * 0.6)
    return wood(x, y, z, n)


mk.vgrid("Neck", G, C, (-48, -160, 214), (48, -48, 326), neck_solid, neck_color)


def mane(X, Y, Z):
    shell = neck_solid(X, Y, Z, 11) & ~neck_solid(X, Y, Z)
    F = np.zeros(X.shape, bool)
    for i, j, q in zip(*np.nonzero(shell)):
        x, y, z = X[i, j, q], Y[i, j, q], Z[i, j, q]
        cy = float(neck_c(np.array(z))[0])
        F[i, j, q] = y > cy + 20 + (z - 250) * 0.1 + 14 * noise(z // 16, x > 0, 4) and noise(x, y, z, 9) < 0.93
    return F


mk.vgrid("Mane", G, C, (-64, -168, 214), (64, -32, 342), mane, leaf_color, jitter=0.07)
for i in range(34):
    z = rnd.uniform(236, 326)
    cy, hd, hw = (float(v) for v in neck_c(np.array(z)))
    if i % 2:
        p, s = (rnd.uniform(-hw, hw), cy + hd + 12, z), (16, 7, 18)
    else:
        p, s = (rnd.choice((1, -1)) * (hw + 12), cy + rnd.uniform(34, hd + 6), z), (7, 16, 18)
    mk.cbox(f"NLeaf{i}", p, s, rnd.choice(GREENS), G, rot=(rnd.uniform(-25, 25), rnd.uniform(-25, 25), rnd.uniform(-25, 25)), ch=0)

SKULL = mk.boxes((-33, 33, -166, -96, 282, 334), (-27, 27, -160, -100, 334, 340), (-26, 26, -182, -160, 274, 318), (-20, 20, -204, -176, 268, 304),
                 (-24, 24, -176, -110, 272, 284))


def skull_color(x, y, z, n):
    ax = abs(x)
    if y < -192 and z > 286 and (n[1] < 0 or n[2] > 0) and ax < 14:
        return "nose"
    if n[2] < 0 or z < 276:
        return "tan_dk"
    if 276 <= z < 280 and y < -168:
        return "hoof_dk"
    if (n[1] < 0 or n[2] > 0) and 304 < z < 326 and ax < 10:
        return "tan" if noise(x, y, z) > 0.4 else "tan_dk"
    if n[1] < 0 and z < 300 and ax < 12:
        return "tan_dk"
    if n[0] and -162 < y < -134 and 292 < z < 300:
        return "tan"
    return wood(x, y, z, n)


mk.vgrid("Skull", G, 6, (-36, -204, 266), (36, -96, 344), SKULL, skull_color)
mk.vgrid("Crown", G, 7, (-35, -168, 330), (35, -91, 351),
         lambda X, Y, Z: (Z < 337 + 7 * (np.abs(X) < 24) + 6 * (np.abs(X) < 14)) & (Y > -150 - 14 * (np.abs(X) < 14)) & (np.sin(X * 9.1 + Y * 7.7) < 0.9),
         leaf_color)
mk.cbox("EyeSide", (34, -150, 311), (4, 20, 13), "eye", G, ch=0, sym=True, glow="eye")
mk.cbox("EyeFront", (30, -167, 311), (12, 4, 13), "eye", G, ch=0, sym=True, glow="eye")
mk.cbox("EyeLine", (34, -148, 320), (5, 30, 6), "hoof_dk", G, ch=0, sym=True)
mk.hull("Ear", [(28, -122, 330), (28, -104, 332), (30, -116, 310), (56, -122, 346), (58, -100, 342), (58, -114, 316), (84, -112, 338), (80, -108, 328)],
        "bark_dk", G, col_top="bark_lt", sym=True)
mk.hull("EarIn", [(36, -123, 328), (56, -125, 338), (56, -122, 320), (76, -116, 333), (50, -114, 326)], "tan_dk", G, sym=True)

# ramure : perches de bois à section carrée
for nm, pts, r in (
    ("Beam", [(16, -122, 332), (40, -116, 352), (92, -108, 362), (136, -98, 378), (158, -94, 414), (152, -92, 480)], [12, 12, 11, 11, 9, 7]),
    ("TineA", [(32, -118, 346), (38, -126, 378), (36, -128, 412)], [9, 8, 6]),
    ("TineB", [(18, -114, 338), (14, -108, 366), (17, -106, 392)], [8, 7, 6]),
    ("TineC", [(90, -106, 362), (92, -104, 416), (80, -102, 446), (62, -100, 474)], [10, 9, 8, 6]),
    ("TineD", [(136, -96, 380), (184, -80, 392), (206, -70, 432), (200, -66, 468)], [9, 9, 8, 6]),
    ("TineE", [(110, -104, 366), (130, -40, 372), (150, 0, 398), (146, 10, 440)], [9, 9, 8, 6]),
    ("TineF", [(60, -112, 356), (70, -150, 372), (74, -168, 408), (70, -168, 440)], [9, 8, 7, 5]),
):
    mk.tube(nm, pts, r, "antler", G, sides=4, sub=2, col2=mk.mix("antler", "antler_t", 0.55), sym=True, smooth=False)
# feuillage : masse sombre trouée puis feuilles-plaquettes
BL = ((168, -8, 408, 74, 74, 66), (214, -20, 420, 44, 52, 50), (128, 6, 372, 48, 50, 34), (110, -36, 462, 34, 36, 24))


def in_blob(x, y, z, k_=1.0):
    return min(((x - a) / (d * k_)) ** 2 + ((y - b) / (e * k_)) ** 2 + ((z - c) / (f * k_)) ** 2 for a, b, c, d, e, f in BL)


def foliage(X, Y, Z):
    F = np.zeros(X.shape, bool)
    for i, j, q in np.ndindex(X.shape):
        x, y, z = X[i, j, q], Y[i, j, q], Z[i, j, q]
        d = in_blob(x, y, z, 0.86)
        # creux devant : on voit les perches, comme sur la planche
        F[i, j, q] = d < 1 and y > -62 and noise(x, y, z, 12) < 0.66 - 0.25 * d
    return F


mk.vgrid("Foliage", G, 15, (76, -128, 320), (256, 67, 500), foliage,
         lambda x, y, z, n: mk.mix("leaf_deep", "leaf_dk", noise(x, y, z, *n)), sym=True, jitter=0.08)
i = 0
while i < 105:
    b = BL[(0, 0, 1, 2, 3, 0, 1)[i % 7]]
    v = [rnd.gauss(0, 1) for _ in range(3)]
    n = math.sqrt(sum(c * c for c in v))
    p = [b[q] + v[q] / n * b[q + 3] * rnd.uniform(0.86, 1.06) for q in range(3)]
    if in_blob(*p) < 0.72 or (p[1] < -56 and 84 < p[0] < 200 and p[2] < 470 and rnd.random() < 0.8):
        i += rnd.random() < 0.2
        continue
    mk.cbox(f"FLeaf{i}", tuple(p), (rnd.uniform(15, 22), 6, rnd.uniform(17, 25)), rnd.choice(("leaf", "leaf_lt", "leaf", "leaf_dk", "leaf_lt")), G,
            rot=(rnd.uniform(-50, 50), rnd.uniform(-50, 50), rnd.uniform(0, 180)), ch=0, sym=True)
    i += 1


def flower(name, p, n, r, kind, grp):
    """Fleur à pétales carrés tournée vers n (4 pétales lumineux, ou 5 roses)."""
    n = np.array(n, float) / np.linalg.norm(n)
    s = np.cross((0, 0, 1), n)
    s /= np.linalg.norm(s)
    t = np.cross(n, s)
    m = 4 if kind == "flower" else 5
    p = np.array(p, float)
    for q in range(m):
        a = q / m * math.tau + math.pi / 2
        d, e = s * math.cos(a) + t * math.sin(a), t * math.cos(a) - s * math.sin(a)
        c = p + d * r * 0.62
        P = [tuple(c + d * r * 0.4 * i_ + e * r * 0.3 * j_ + n * h) for i_ in (-1, 1) for j_ in (-1, 1) for h in (-3, 3 + (i_ > 0) * 2)]
        mk.hull(f"{name}P{q}", P, kind, grp, glow=kind if kind == "flower" else None)
    P = [tuple(p + s * r * 0.24 * i_ + t * r * 0.24 * j_ + n * h) for i_ in (-1, 1) for j_ in (-1, 1) for h in (-3, 7)]
    mk.hull(f"{name}C", P, "yellow" if kind == "pink" else "ffffff", grp)


for i, (p, n, r, kd) in enumerate((
    ((226, -92, 456), (0.3, -1, 0.1), 24, "pink"), ((142, -122, 446), (0, -1, 0.1), 23, "pink"), ((134, -124, 392), (0, -1, 0), 25, "flower"),
    ((84, -118, 472), (0, -1, 0.2), 20, "flower"), ((186, -104, 372), (0, -1, -0.2), 12, "pink"), ((244, -30, 430), (1, -0.2, 0.1), 22, "pink"),
    ((214, -112, 414), (0.1, -1, 0), 14, "flower"), ((170, 48, 452), (0, 1, 0.2), 22, "pink"), ((120, 42, 396), (0, 1, 0), 15, "pink"),
    ((226, 14, 398), (0.8, 0.6, 0), 14, "pink"), ((72, -178, 404), (0, -1, 0), 22, "flower"), ((236, 0, 470), (0.8, 0.3, 0.4), 20, "pink"))):
    for sx in (1, -1):
        flower(f"Fl{i}{'L' if sx > 0 else 'R'}", (p[0] * sx, p[1], p[2]), (n[0] * sx, n[1], n[2]), r * (0.8 if kd == "flower" else 1), kd, G)
# petites lanternes de lucioles accrochées aux branches
for i, (x, y, z) in enumerate(((132, -92, 326), (228, -70, 366), (166, -90, 498), (150, 40, 344), (236, 20, 484), (196, 50, 372))):
    mk.cbox(f"Lamp{i}", (x, y, z), (11, 11, 15), "firefly", G, ch=0, sym=True, glow="firefly")
    mk.cbox(f"LampCap{i}", (x, y, z + 11), (14, 14, 9), "cap", G, ch=0, sym=True)
    if i not in (2, 4):
        mk.cbox(f"LampStr{i}", (x, y, z + 24), (3, 3, 20), "cap", G, ch=0, sym=True)
for i in range(10):
    a = i / 10 * math.tau
    r = 200 + 70 * (i % 2)
    mk.cbox(f"Firefly{i}", (math.cos(a) * r, -70 + math.sin(a) * 110, 410 + 70 * math.sin(a * 2 + 0.6)), (6, 6, 6), "firefly", "Fireflies_Grp", ch=0,
            glow="firefly")

# ---------------- PATTES ----------------


def leg(key, x0, y0, back):
    g = f"Leg{key}_Grp"

    def cy(Z):
        return np.interp(Z, (0, 50, 84, 130, 180), (y0 + 2, y0 + 6, y0 + 20, y0 + 2, y0 - 4)) if back else np.interp(Z, (0, 60, 150), (y0 - 4, y0, y0 + 2))

    def hd(Z):
        return np.interp(Z, (0, 50, 84, 120, 180), (18, 16, 20, 36, 46)) if back else np.interp(Z, (0, 40, 90, 160), (20, 18, 20, 30))

    def hw(Z):
        return np.interp(Z, (0, 60, 120, 180), (19, 18, 21, 25)) if back else np.interp(Z, (0, 60, 150), (20, 19, 23))

    top = 178 if back else 158

    def solid(X, Y, Z):
        return (np.abs(X - x0) < hw(Z)) & (np.abs(Y - cy(Z)) < hd(Z)) & (Z < top)

    def color(x, y, z, n):
        if z < 26:
            return "hoof_dk" if n[1] < 0 and abs(x - x0) < 4 else ("hoof" if noise(x, y, z) > 0.3 else "hoof_dk")
        if back and n[0] and rune_at(y, z, "side"):
            return "rune"
        return wood(x, y, z, n)

    mk.vgrid(f"Leg{key}", g, C, (x0 - 28, y0 - 52, 0), (x0 + 28, y0 + 60, 184), solid, color)
    # liane de feuilles en spirale, plus touffue à la cheville
    for i in range(20):
        t = i / 19
        z = 34 + t * 112
        a = t * math.tau * 1.25 + (0.5 if x0 > 0 else 2.2) + (1 if back else 0)
        c, s = math.cos(a), math.sin(a)
        m = max(abs(c), abs(s))
        p = (x0 + c / m * (float(hw(z)) + 3), float(cy(z)) + s / m * (float(hd(z)) + 3), z)
        mk.cbox(f"LLeaf{key}{i}", p, (10, 10, 10), ("leaf_dk", "leaf", "leaf_dk", "leaf_deep", "leaf")[i % 5], g, rot=(rnd.uniform(-30, 30), rnd.uniform(-30, 30), rnd.uniform(0, 90)), ch=0)
    for i in range(10):
        a = i / 10 * math.tau
        c, s = math.cos(a), math.sin(a)
        m = max(abs(c), abs(s))
        z = 34 + 16 * noise(i, x0, y0)
        mk.cbox(f"Ankle{key}{i}", (x0 + c / m * 24, float(cy(z)) + s / m * 23, z), (11, 11, 12), ("leaf_dk", "leaf", "leaf_dk")[i % 3], g,
                rot=(rnd.uniform(-30, 30), 0, rnd.uniform(0, 90)), ch=0)


leg("FL", 40, -95, False)
leg("FR", -40, -95, False)
leg("BL", 40, 88, True)
leg("BR", -40, 88, True)

# ---------------- QUEUE : cascade de feuilles ----------------
G = "Tail_Grp"
for r in range(8):
    z = 236 - r * 20
    n = (3, 4, 5, 5, 4, 4, 3, 1)[r]
    for i in range(n):
        x = (i - (n - 1) / 2) * (24 if r < 5 else 20)
        y = 134 + r * 5 - abs(x) * 0.22
        c = ("leaf", "leaf_dk", "leaf_lt", "leaf_deep")[(i * 3 + r) % 4] if r < 4 else ("leaf_dk", "leaf_deep", "leaf")[(i + r) % 3]
        mk.leaf(f"Tail{r}_{i}", (x, y, z), (x * 0.006, 0.42, -0.9), (x * 0.012, 1, 0.45), 54 + r * 3, 34, mk.shade(c, 0.8), mk.shade(c, 1.15), G, thick=0.16)
for sx in (1, -1):  # épaisseur de la queue, vue de côté
    for i in range(11):
        y, z = 128 + (i % 3) * 15 + i * 1.5, 232 - i * 13
        c = ("leaf_dk", "leaf", "leaf_deep")[i % 3]
        mk.leaf(f"TailS{sx}{i}", (sx * (30 - i * 1.6), y, z), (0.1 * sx, 0.5, -0.86), (sx, 0.3, 0.3), 52, 32, mk.shade(c, 0.8), mk.shade(c, 1.15), G, thick=0.16)
for i, (x, y, z, r) in enumerate(((14, 176, 170, 17), (-26, 172, 144, 14), (8, 186, 116, 19), (22, 150, 230, 12))):
    flower(f"TailFl{i}", (x, y - 12, z), (0, 1, 0.35), r, "pink", G)

vk.ground()

# ---------------- EFFETS ----------------
petals = vk.fx_burst("FX_Petals", (0, 0.8, 2.0), 16, 0.1, "fx_petal", radius=1.1, spread_z=0.8, seed=1)
petals2 = vk.fx_burst("FX_Petals2", (0, -1.4, 4.8), 22, 0.11, "fx_petal", radius=1.6, spread_z=0.8, seed=2)
glowpet = vk.fx_burst("FX_GlowPetals", (0, -1.4, 5.0), 14, 0.09, "flower", radius=1.4, spread_z=0.6, seed=3)
roots = vk.group("FX_Roots", (0, -1.4, 0.0), fx=True)
roots["hidden"] = True
roots["base_scale"] = [1.0, 1.0, 1.0]
for i in range(9):
    a = i / 9 * math.tau
    r = 0.5 + 0.5 * (i % 3) / 2
    h = 0.6 + 0.3 * (i % 2)
    box(f"FX_Root{i}", (math.cos(a) * r, -1.4 + math.sin(a) * r, h / 2), (0.12, 0.12, h), "fx_root", "FX_Roots",
        rot=(math.sin(a) * 25, -math.cos(a) * 25, 0), bevel=0.0)
roots.scale = (0, 0, 0)

LEGS_F = ("LegFL_Grp", "LegFR_Grp")
LEGS_B = ("LegBL_Grp", "LegBR_Grp")
root = vk.S["root"]
REST = tuple(root.location)

# Move : galop bondissant (2 bonds) : il semble flotter au sommet de chaque foulée
for f0 in (0, 24):
    for f, z, p, fr, br in ((0, 0, 0, 30, -25), (5, 0.2, -6, -10, 35), (10, 0.75, -2, -45, 25), (14, 0.9, 4, -40, -20),
                            (18, 0.45, 8, 20, -35), (22, 0.05, 2, 30, -25)):
        if f0 + f > 46:
            continue
        k(root, "Move", f0 + f, loc=(0, 0, z), rot=(p, 0, 0))
        for leg in LEGS_F:
            k(leg, "Move", f0 + f, rot=(fr, 0, 0))
        for leg in LEGS_B:
            k(leg, "Move", f0 + f, rot=(br, 0, 0))
k(root, "Move", 47, loc=(0, 0, 0), rot=(0, 0, 0))
for f in range(0, 47, 6):
    k("Head_Grp", "Move", f, rot=(-5 + 5 * math.sin(f / 24 * math.tau), 0, 0))
vk.fx_pop(petals, "Move", 10, 26, grow=1.6, rise=(0, 1.0, -0.6), spin=(0, 0, 40))
vk.fx_pop(petals, "Move", 30, 46, grow=1.6, rise=(0, 1.0, -0.6), spin=(0, 0, -40))
for f in range(0, 47, 4):
    k("Fireflies_Grp", "Move", f, rot=(0, 0, f * 7.5), interp="LINEAR")

# Idle : tête dressée, ramure qui ondule au vent, lucioles en orbite
for f, x, y in ((0, 0, 0), (8, -8, 2), (18, -8, -3), (28, -7, 3), (38, -8, -2), (47, 0, 0)):
    k("Head_Grp", "Idle", f, rot=(x, y, 0))
for f in range(0, 48, 4):
    k("Fireflies_Grp", "Idle", min(f, 47), rot=(0, 0, min(f, 47) * 7.5), interp="LINEAR")
for f, z in ((0, 0), (12, 0.02), (24, 0), (36, 0.02), (47, 0)):
    k("Torso_Grp", "Idle", f, loc=(0, 0, z))
for f, s in ((0, 2.0), (12, 3.2), (24, 2.0), (36, 3.2), (47, 2.0)):
    km("flower", "Idle", f, s)

# Hook : se cabre sur les pattes arrière, pattes avant qui battent, ramure secouée, pétales lumineux, puis tiré
HIND = (0, 1.0, 0.0)
for f, a, y in ((0, 0, 0), (8, -32, 0), (14, -38, 0.1), (20, -34, 0.05), (26, -38, 0.1), (32, -20, -0.3),
                (38, -5, -0.8), (44, 0, -1.2), (47, 0, 0)):
    off = vk.pivot_offset((a, 0, 0), HIND, REST)
    k(root, "Hook", f, loc=(off[0], off[1] + y, off[2]), rot=(a, 0, 0))
for f in range(8, 32, 3):
    a = -45 if (f // 3) % 2 else 10
    k("LegFL_Grp", "Hook", f, rot=(a, 0, 0))
    k("LegFR_Grp", "Hook", f, rot=(-35 - a, 0, 0))
for leg in LEGS_F:
    k(leg, "Hook", 36, rot=(0, 0, 0))
for leg in LEGS_B:
    k(leg, "Hook", 8, rot=(20, 0, 0))
    k(leg, "Hook", 32, rot=(20, 0, 0))
    k(leg, "Hook", 38, rot=(0, 0, 0))
for f, y in ((8, 0), (12, 16), (15, -16), (18, 16), (21, -16), (24, 14), (27, -12), (30, 0)):
    k("Head_Grp", "Hook", f, rot=(10, y, 0))
k("Head_Grp", "Hook", 36, rot=(0, 0, 0))
vk.fx_pop(petals2, "Hook", 12, 30, grow=2.4, rise=(0, 0.8, 0.6), spin=(0, 0, 70))
vk.fx_pop(glowpet, "Hook", 16, 32, grow=2.2, rise=(0, 0.6, 0.8), spin=(0, 0, -60))

# Attack : lève et abat le sabot avant, racines lumineuses, puis grand coup de tête circulaire
for f, a in ((0, 0), (6, -55), (10, -60), (13, 8), (16, 0)):
    k("LegFL_Grp", "Attack", f, rot=(a, 0, 0))
for f, p, z in ((0, 0, 0), (6, -5, 0.1), (13, 3, 0), (20, 0, 0)):
    k(root, "Attack", f, rot=(p, 0, 0), loc=(0, 0, z))
roots_pop = (13, 34)
k(roots, "Attack", roots_pop[0] - 1, scl=(0, 0, 0), interp="CONSTANT")
k(roots, "Attack", roots_pop[0], scl=(1, 1, 0.05))
k(roots, "Attack", roots_pop[0] + 5, scl=(1.1, 1.1, 1.2))
k(roots, "Attack", roots_pop[1] - 4, scl=(1.2, 1.2, 1.0))
k(roots, "Attack", roots_pop[1], scl=(1.3, 1.3, 0.05), interp="CONSTANT")
k(roots, "Attack", roots_pop[1] + 1, scl=(0, 0, 0))
for f, x, z in ((16, 0, 0), (20, 22, 0), (24, 22, -35), (29, 18, 0), (34, 22, 35), (39, 8, 0), (44, 0, 0)):
    k("Head_Grp", "Attack", f, rot=(x, 0, z))
for f, s in ((0, 2.4), (13, 6.0), (30, 6.0), (40, 2.4)):
    km("rune", "Attack", f, s)

mk.done(OUT, "elderwood_stag.blend", RENDER, ANIM)
