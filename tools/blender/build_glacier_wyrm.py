"""Glacier-Wyrm (monstre payant) : serpent-dragon d'obsidienne et de glace, collerette de cristaux en deux éventails, couronne de
pointes flottante, corps enroulé en arche derrière lui, queue terminée par des lames de glace, rubans de vent en orbite.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_glacier_wyrm.py -- --out assets\\monsters\\glacier_wyrm [--norender] [--noanim]
Coordonnées en pixels de la vue de face de la planche agrandie 2 fois (sol à 0) ; exporté par export_monster_mesh.py (échelle 2.45).
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import clock_kit as ck  # noqa: E402
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
import world_kit as wk  # noqa: E402
from mathutils import Vector  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/glacier_wyrm")
HEX = {"ink": "12142a", "navy": "1c2042", "navy_lt": "2c3260", "slate": "363f72", "edge": "5968a8", "belly": "8fb0c0", "belly_lt": "c2dae4", "belly_dk": "5d7c92",
       "deep": "1450b8", "blue": "1f86e0", "sky": "4cc0f6", "ice": "8fe2fb", "frost": "c8f3fd", "white": "f3fdff", "mouth": "4a1c40", "tongue": "9a4a86", "tooth": "eef4f6"}
GLOW = {"eye": ("b8fbff", 1.7), "vein": ("28b4f4", 1.4), "wind": ("8fe6fb", 1.3)}
mk.setup("GlacierWyrm", HEX, GLOW, px_height=880, height=4.4, texel=0.05, seed=67, grain=0.35)
rnd = random.Random(31)
TAU = math.tau
SIDES = (("L", 1), ("R", -1))
N, H = "Neck_Grp", "Head_Grp"
mk.group("Torso_Grp", (0, 0, 90))
mk.group(N, (0, -20, 170), "Torso_Grp")
mk.group(H, (0, -40, 480), N)
mk.group("Halo_Grp", (0, -40, 480), N)
mk.group("Orbit_Grp", (0, 60, 380))


def V(*p):
    return Vector(p)


def shard(name, p, d, length, width, grp, tone=0, sides=5, belly=0.36):
    """Cristal : du bleu profond à la base au blanc de givre à la pointe."""
    lo, mid, hi = (("blue", "sky", "white"), ("deep", "blue", "ice"), ("ink", "deep", "sky"), ("sky", "ice", "white"), ("ink", "navy", "edge"))[tone]
    d, s, t = mk._frame(d)
    p = Vector(p)
    spin = rnd.uniform(0, TAU)
    v, c = [], []
    for k, w, col in ((0.0, 0.62, lo), (belly, 1.0, mid), (0.74, 0.62, hi)):  # taille franche, facettes inégales
        for j in range(sides):
            a = spin + j / sides * TAU
            f = k + (rnd.uniform(-0.07, 0.07) if k else 0)
            v.append(tuple(p + d * length * f + (s * math.cos(a) + t * math.sin(a)) * width / 2 * w * rnd.uniform(0.86, 1.1)))
            c.append(col)
    v.append(tuple(p + d * length + (s * rnd.uniform(-1, 1) + t * rnd.uniform(-1, 1)) * width * 0.1))
    faces, cols = [], []
    for j in range(sides):
        n = (j + 1) % sides
        lit = (1.16, 0.86, 1.0, 0.78, 1.08, 0.92)[j % 6]
        for i in range(2):
            faces.append([i * sides + j, i * sides + n, (i + 1) * sides + n, (i + 1) * sides + j])
            cols.append([mk.shade(c[q], lit * (1 + 0.05 * i)) for q in faces[-1]])
        faces.append([2 * sides + j, 2 * sides + n, 3 * sides])
        cols.append([mk.shade(hi, lit * 1.04)] * 2 + [mk.shade(hi, lit * 1.12)])
    faces.append(list(range(sides))[::-1])
    cols.append([mk.shade(lo, 0.8)] * sides)
    if mk.volume(v, faces) < 0:
        faces, cols = [q[::-1] for q in faces], [q[::-1] for q in cols]
    mk.add(name, v, faces, grp, cols=cols)


def diamond(name, p, d, half, width, grp, lo="deep", hi="ice"):
    """Cristal flottant à deux pointes."""
    d, s, t = mk._frame(d)
    p = Vector(p)
    ring = [p + (s * math.cos(a) + t * math.sin(a)) * width for a in (i / 5 * TAU for i in range(5))]
    mk.hull(name, [tuple(q + d * half * k) for q in ring for k in (-0.22, 0.3)] + [tuple(p + d * half), tuple(p - d * half)], lo, grp, col_top=hi)


# ================================================================ CORPS : (point, rayon, dos)
PATH = [
    ((0, -40, 520), 70, (0, 1, 0.3)), ((0, -14, 440), 80, (0, 1, 0)), ((0, -34, 330), 94, (0, 1, 0)), ((0, -46, 220), 104, (0, 1, 0.1)), ((14, -8, 122), 104, (0, 0.8, 0.7)),
    ((86, 90, 92), 94, (-0.2, 0, 1)), ((190, 196, 116), 86, (-0.3, -0.2, 1)), ((300, 262, 196), 80, (-0.4, -0.2, 1)), ((408, 304, 278), 74, (0, 0, 1)), ((510, 336, 270), 67, (0.7, 0.1, 0.7)),
    ((566, 380, 176), 61, (1, 0.1, 0.1)), ((524, 440, 76), 56, (0.7, 0.4, 0.8)), ((390, 486, 50), 50, (0, 0.3, 1)), ((200, 500, 48), 46, (0, 0.2, 1)), ((10, 490, 58), 43, (0, 0.1, 1)),
    ((-180, 460, 104), 39, (0.2, 0, 1)), ((-340, 408, 196), 35, (0.2, 0, 1)), ((-460, 330, 262), 31, (-0.5, 0, 1)), ((-540, 220, 236), 27, (-1, -0.2, 0.5)), ((-560, 124, 160), 22, (-1, -0.5, 0.2)),
]
JOINTS = (4.0, 5.6, 10.0, 14.0, 17.0)  # fin du cou, puis de chaque tronçon (rang dans PATH)
GROUPS = (N, "Torso_Grp", "Coil0_Grp", "Coil1_Grp", "Coil2_Grp", "Coil3_Grp")


def at(u):
    """Point, rayon, dos à la position u de la courbe."""
    i = min(len(PATH) - 2, max(0, int(u)))
    t = u - i
    q = [PATH[min(len(PATH) - 1, max(0, k))] for k in (i - 1, i, i + 1, i + 2)]
    a, b, c, d = (Vector(k[0]) for k in q)
    p = 0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t**3)
    return p, q[1][1] + (q[2][1] - q[1][1]) * t, Vector(q[1][2]).normalized().lerp(Vector(q[2][2]).normalized(), t)


def frame(u):
    p, r, back = at(u)
    d = (at(min(len(PATH) - 1.001, u + 0.02))[0] - at(max(0, u - 0.02))[0]).normalized()
    back = (back - d * back.dot(d)).normalized()
    return p, r, d, back, d.cross(back)


for i, g in enumerate(GROUPS[2:]):
    mk.group(g, tuple(at(JOINTS[i + 1])[0]), "Torso_Grp" if i == 0 else GROUPS[i + 1])


def owner(u):
    return GROUPS[sum(u >= j for j in JOINTS)]


rows, u = [], 0.0
last = len(PATH) - 1.0
while u < last:
    rows.append(u)
    _, r, *_ = frame(u)
    step = 0.4 * r + 9
    a = at(u)[0]
    while u < last and (at(u)[0] - a).length < step:
        u += 0.01
start = 0
for k, g in enumerate(GROUPS):  # cœur sombre, d'un seul tenant par tronçon (ils se recouvrent)
    lo, hi = (0 if k == 0 else JOINTS[k - 1] - 0.12), (JOINTS[k] + 0.12 if k < len(JOINTS) else last - 0.01)
    us = [lo + (hi - lo) * i / 12 for i in range(13)]
    mk.tube(f"Core{k}", [tuple(at(q)[0]) for q in us], [at(q)[1] * 0.86 for q in us], "ink", g, sides=9, sub=1, smooth=False, col2="navy")


def scale(name, p, d, n, side, w, h, lift, col, tip, grp):
    """Écaille en cerf-volant épaisse ; pointe relevée vers l'arrière."""
    b = p - d * h * 0.35
    m = p + d * h * 0.18 + n * lift * 0.6
    e = p + d * h * 0.75 + n * lift
    k = side * w / 2
    pts = [b + k * 0.55, b - k * 0.55, m + k, m - k, e, m + n * w * 0.16, b + n * w * 0.1, m + k * 0.8 - n * w * 0.2, m - k * 0.8 - n * w * 0.2, b - n * w * 0.2]
    mk.hull(name, [tuple(q) for q in pts], col, grp, col_top=tip)


for i, u in enumerate(rows):
    p, r, d, back, side = frame(u)
    g = owner(u)
    h = 0.4 * r + 9
    # plaques du ventre, en chevrons
    for sx in (1, -1):
        pts = []
        for a, v in ((0, 0.5), (32, 0.1), (64, -0.34)):
            q = -back * math.cos(math.radians(a)) + side * sx * math.sin(math.radians(a))
            for along, rad in ((-1.3, 0.86), (-1.0, 0.95), (0.5, 1.07), (0.6, 0.9)):
                pts.append(tuple(p + q * r * rad + d * h * (along + v)))
        mk.hull(f"Belly{i}{sx}", pts, "belly_dk", g, col_top="belly_lt" if i % 2 else "belly")
    # écailles d'obsidienne
    for j in range(-4, 5):
        a = (j + (0.5 if i % 2 else 0)) * 27
        if abs(a) > 122:
            continue
        n = back * math.cos(math.radians(a)) + side * math.sin(math.radians(a))
        across = d.cross(n)
        size = r * rnd.uniform(0.54, 0.66)
        col = rnd.choice(("ink", "navy", "navy", "navy_lt"))
        out = r * (0.22 + 0.2 * (abs(a) > 60)) * rnd.uniform(0.7, 1.4)
        scale(f"Sc{i}_{j}", p + n * r * 0.9, d, n, across, size, h * 1.75, out, col, rnd.choice(("slate", "navy_lt", "slate", "edge")), g)
        if rnd.random() < 0.05 and u > 1.5 and abs(a) < 90:  # veines de glace entre les écailles
            q = p + n * r * 1.06 + d * h * 0.8
            mk.hull(f"Vein{i}_{j}", [tuple(q + v) for v in (d * h * 0.6, -d * h * 0.5, across * size * 0.13, -across * size * 0.13, n * r * 0.1, -n * r * 0.1)], "sky", g, glow="vein")
    # crête de cristaux
    if u > 1.2:
        grow = 1.0 if u < 14 else 1.25
        big = i % 2 == 0
        for k, (a, l, w, lean) in enumerate(((0, 1.35, 0.42, 0.62), (30, 0.95, 0.32, 0.9), (-30, 0.95, 0.32, 0.9), (56, 0.72, 0.26, 1.2), (-56, 0.72, 0.26, 1.2))):
            if (k == 0) != big and k < 3 or k > 2 and i % 3:
                continue
            a += rnd.uniform(-9, 9)
            n = back * math.cos(math.radians(a)) + side * math.sin(math.radians(a))
            l *= rnd.uniform(0.8, 1.2) * (0.75 if u < 4 else 1)
            shard(f"Cr{i}_{k}", p + n * r * 0.86, n + d * lean, (l * r + 26) * grow, w * r + 8, g, rnd.choice((1, 1, 2, 0)))

# lames de glace au bout de la queue
p, r, d, back, side = frame(last - 0.02)
g = GROUPS[-1]
end = (V(-470, 0, 26) - p).normalized()
for i, (a, b, l, w, tone) in enumerate(((0, 0, 250, 92, 1), (0.3, 0.1, 190, 50, 0), (-0.34, 0.1, 176, 46, 2), (0.1, 0.42, 170, 44, 0), (-0.12, -0.36, 150, 44, 2), (0.62, 0.3, 140, 36, 1), (-0.66, -0.1, 130, 36, 0), (0.5, -0.36, 130, 34, 4), (-0.4, 0.5, 126, 34, 4))):
    shard(f"End{i}", p - end * 14, end + side * a + back * b, l * 1.1, w * 1.25, g, tone, 6, 0.42)
for i, u in enumerate((15.4, 16.4, 17.3, 18.2)):  # nageoires de glace le long de la queue
    p, r, d, back, side = frame(u)
    for sx in (1, -1):
        shard(f"Fin{i}{sx}", p + side * sx * r * 0.7, side * sx * 0.7 + d + back * 0.2, 96 + 12 * i, 30, owner(u), (0, 1)[i % 2], 5)

# ================================================================ COLLERETTE : deux éventails de cristaux par côté
for key, sx in SIDES:
    W, L = f"Wing{key}_Grp", f"Low{key}_Grp"
    mk.group(W, (70 * sx, 20, 490), N)
    mk.group(L, (74 * sx, 10, 410), N)
    root = V(66 * sx, 14, 482)
    for i, (x, y, z, w, tone) in enumerate((
        (250, 150, 800, 56, 3), (380, 170, 812, 74, 0), (330, 230, 730, 60, 1), (486, 190, 716, 78, 3), (430, 250, 650, 62, 1), (506, 170, 636, 70, 0), (560, 200, 560, 78, 3), (470, 250, 530, 60, 1),
    )):  # grandes lames claires
        q = V(x * sx, y, z)
        o = root.lerp(q, 0.12) + V(0, 0, (z - 640) * 0.12)
        shard(f"Wa{key}{i}", o, q - o, (q - o).length, w * 1.3, W, tone, 6, 0.52)
    for i, (x, y, z, w, tone) in enumerate(((200, 60, 640, 46, 4), (300, 60, 600, 52, 4), (180, 30, 700, 40, 0), (340, 70, 520, 54, 4), (270, 20, 548, 46, 0), (390, 110, 590, 44, 2), (240, 90, 680, 44, 2))):  # lames sombres devant
        q = V(x * sx, y, z)
        o = root.lerp(q, 0.1) + V(0, -20, 0)
        shard(f"Wb{key}{i}", o, q - o, (q - o).length, w * 1.2, W, tone, 5, 0.42)
    root = V(70 * sx, 10, 420)
    for i, (x, y, z, w, tone) in enumerate((
        (520, 180, 452, 66, 0), (440, 200, 380, 60, 1), (400, 150, 310, 62, 3), (300, 190, 330, 50, 2), (350, 60, 440, 52, 4), (320, 40, 372, 50, 4), (240, 20, 318, 46, 4), (190, 10, 384, 42, 0), (180, 30, 270, 40, 4), (260, 90, 280, 42, 1),
    )):
        q = V(x * sx, y, z)
        o = root.lerp(q, 0.1)
        shard(f"Lo{key}{i}", o, q - o, (q - o).length, w * 1.25, L, tone, 6 if tone != 4 else 5, 0.48)
    for g, z0, spots in ((W, 482, ((210, 70, 590), (300, 120, 650), (380, 150, 600))), (L, 420, ((220, 60, 400), (300, 110, 380)))):
        for i, (x, y, z) in enumerate(spots):  # lueurs entre les lames
            q = V(x * sx, y, z)
            o = V(66 * sx, 14, z0).lerp(q, 0.3)
            mk.spike(f"Gl{g[:5]}{z0}{i}", tuple(o), tuple(q - o), (q - o).length, 17, "sky", "white", g, sides=4)
            vk_obj = [k for k in vk.mesh_objects() if k.name.startswith(f"Gl{g[:5]}{z0}{i}")][-1]
            vk_obj.data.materials.clear()
            vk_obj.data.materials.append(vk.mat("vein"))
    # manchon d'écailles sombres à la base
    for i, (x, y, z, dx, dz) in enumerate(((84, -30, 520, 1, 0.8), (96, -34, 470, 1, 0.1), (100, -30, 420, 1, -0.5), (92, -24, 372, 0.9, -1), (70, 40, 540, 0.7, 1))):
        shard(f"Ruff{key}{i}", (x * sx * 0.72, y, z), (dx * sx, 0.35, dz), 128, 58, N, 4, 5, 0.3)

# ================================================================ TÊTE (gueule ouverte, vers -Y)
def both(pts):
    return [(x * sx, y, z) for sx in (1, -1) for x, y, z in pts]


mk.hull("Skull", both(((84, -190, 470), (74, -170, 560), (58, -70, 574), (88, -70, 440), (66, -90, 408), (50, -268, 500), (56, -262, 420), (30, -210, 566))), "navy", H, col_top="navy_lt")
mk.hull("Snout", both(((58, -240, 508), (28, -372, 476), (40, -380, 432), (60, -240, 414), (44, -366, 404), (30, -384, 452))), "ink", H, col_top="navy_lt")
mk.hull("Bridge", both(((26, -236, 536), (14, -376, 488), (30, -360, 470), (40, -240, 500))), "navy", H, col_top="slate")
mk.hull("NoseTop", both(((8, -396, 486), (24, -378, 470), (24, -340, 480), (6, -344, 520))), "navy", H, col_top="edge")
mk.hull("Crest", both(((0, -252, 520), (22, -214, 556), (0, -218, 600), (14, -150, 570), (0, -130, 628))), "navy_lt", H, col_top="edge")
mk.hull("Palate", both(((48, -170, 416), (34, -366, 410), (44, -170, 396), (28, -350, 396))), "mouth", H, col_top="mouth")
for _, sx in SIDES:
    mk.hull(f"Nostril{sx}", [(x * sx, y, z) for x, y, z in ((14, -392, 452), (36, -384, 462), (40, -370, 440), (20, -388, 432), (30, -350, 470))], "navy_lt", H, col_top="slate")
    mk.hull(f"Lip{sx}", [(x * sx, y, z) for x, y, z in ((36, -376, 424), (46, -364, 396), (66, -240, 398), (70, -236, 432), (52, -240, 392), (86, -170, 420), (80, -160, 396))], "ink", H, col_top="navy_lt")
    mk.hull(f"Brow{sx}", [(x * sx, y, z) for x, y, z in ((16, -318, 506), (30, -300, 498), (92, -214, 530), (104, -160, 586), (66, -190, 572), (24, -262, 544), (84, -200, 516))], "navy", H, col_top="edge")
    mk.hull(f"Eye{sx}", [(x * sx, y, z) for x, y, z in ((40, -306, 474), (44, -300, 484), (74, -254, 488), (95, -210, 512), (94, -208, 500), (70, -262, 474), (50, -220, 482))], "white", H, glow="eye")
    mk.hull(f"Socket{sx}", [(x * sx, y, z) for x, y, z in ((30, -300, 466), (58, -266, 456), (92, -200, 484), (98, -186, 520), (60, -190, 470), (56, -200, 500))], "ink", H)
    mk.hull(f"Cheek{sx}", [(x * sx, y, z) for x, y, z in ((60, -250, 450), (96, -170, 470), (112, -110, 452), (84, -180, 404), (96, -100, 400), (60, -120, 430))], "navy", H, col_top="slate")
    # cornes : segments emboîtés
    horn = [V(x * sx, y, z) for x, y, z in ((78, -120, 560), (128, -70, 610), (176, -24, 664), (204, 14, 716), (212, 44, 778))]
    for i in range(4):
        a, b = horn[i], horn[i + 1]
        mk.spike(f"Horn{sx}{i}", tuple(a - (b - a) * 0.12), tuple(b - a), (b - a).length * (1.5 if i < 3 else 1.2), 52 - 9 * i, "ink", "slate", H, sides=5, belly=0.4)
        shard(f"HornS{sx}{i}", a, (b - a).normalized() + V(0.75 * sx, 0.5, 0.1), 62 - 8 * i, 24 - 3 * i, H, 4)
    # couronne de pointes sombres, cristaux clairs derrière
    for i, (x, y, z, dx, dy, dz, l, w, t) in enumerate((
        (34, -170, 570, 0.2, 0.6, 1, 120, 40, 4), (62, -130, 560, 0.5, 0.7, 0.9, 130, 42, 4), (84, -110, 520, 1, 0.8, 0.5, 140, 44, 4), (92, -100, 470, 1, 0.8, 0.1, 130, 42, 4), (28, -96, 590, 0.16, 0.5, 1, 128, 38, 0),
        (54, -70, 580, 0.4, 0.6, 1, 176, 46, 3), (92, -130, 500, 1.1, 0.9, 0.42, 200, 46, 3), (96, -140, 462, 1.2, 0.9, 0.12, 196, 44, 0), (92, -140, 430, 1.1, 0.8, -0.18, 160, 38, 3), (80, -150, 402, 0.8, 0.7, -0.5, 110, 34, 0), (76, -110, 390, 0.6, 0.7, -0.8, 100, 32, 2),
    )):
        shard(f"Mane{sx}{i}", (x * sx, y, z), (dx * sx, dy, dz), l, w, H, t, 5 if t == 4 else 6, 0.34)
    for i, (y, x, l) in enumerate(((-366, 32, 44), (-336, 46, 26), (-306, 52, 34), (-274, 57, 24), (-244, 62, 30), (-212, 70, 22))):  # dents du haut
        mk.spike(f"Tu{sx}{i}", (x * sx, y, 404), (0, -0.12, -1), l, 15, "belly_lt", "tooth", H, sides=4, belly=0.12)
for i, (x, y, z, dx, dy, dz, l, w, t) in enumerate(((0, -110, 580, 0, 0.22, 1, 214, 56, 3), (0, -60, 560, 0, 0.7, 1, 190, 50, 1), (0, -20, 540, 0, 1, 0.8, 190, 48, 0), (22, -100, 580, 0.2, 0.3, 1, 130, 34, 1), (-22, -100, 580, -0.2, 0.3, 1, 130, 34, 1))):
    shard(f"Top{i}", (x, y, z), (dx, dy, dz), l, w, H, t, 6, 0.36)

# mâchoire
J0, J1 = V(0, -160, 408), V(0, -338, 300)  # charnière, bout
fwd = (J1 - J0).normalized()
upj = V(1, 0, 0).cross(fwd) * -1
if upj.z < 0:
    upj = -upj


def jaw(x, f, h):
    q = J0.lerp(J1, f) + upj * h
    return (x, q.y, q.z)


mk.hull("Jaw", both(()) + [jaw(x * s, f, h) for s in (1, -1) for x, f, h in ((74, -0.08, 14), (76, 0.1, -34), (58, 0.62, 2), (54, 0.64, -34), (30, 1.02, 4), (24, 1.0, -30), (60, 0.1, 6))], "ink", H, col_top="navy_lt")
mk.hull("JawIn", [jaw(x * s, f, h) for s in (1, -1) for x, f, h in ((60, 0.02, 14), (46, 0.6, 8), (22, 0.94, 8), (40, 0.1, 0))], "mouth", H, col_top="mouth")
mk.hull("Tongue", [jaw(x * s, f, h) for s in (1, -1) for x, f, h in ((26, 0.02, 16), (28, 0.4, 26), (20, 0.7, 24), (6, 0.88, 34), (22, 0.4, 10), (14, 0.8, 10))], "tongue", H, col_top="tongue")
mk.hull("Throat", both(((56, -150, 410), (50, -180, 400), (40, -176, 370), (52, -140, 370))), "mouth", H)
for _, sx in SIDES:
    for i, (f, x, l) in enumerate(((0.98, 24, 40), (0.86, 36, 24), (0.72, 46, 32), (0.57, 52, 22), (0.42, 57, 28), (0.27, 62, 20))):
        q = jaw(x * sx, f, 2)
        mk.spike(f"Tl{sx}{i}", q, tuple(upj + fwd * 0.12), l, 14, "belly_lt", "tooth", H, sides=4, belly=0.12)
    for i, (f, x, dx, l, t) in enumerate(((0.9, 22, 0.2, 80, 0), (0.7, 40, 0.5, 74, 1), (0.45, 56, 0.8, 80, 2), (0.2, 66, 1, 90, 0))):  # barbiche de glace
        shard(f"Chin{sx}{i}", jaw(x * sx, f, -24), V(dx * sx, 0.5, -1), l, 28, H, t, 5)
    mk.hull(f"JawP{sx}", [jaw(x * sx, f, h) for x, f, h in ((66, 0, 24), (92, -0.12, 0), (84, 0.18, -28), (62, 0.5, -10), (66, 0.1, -36))], "navy", H, col_top="slate")

# ================================================================ COURONNE FLOTTANTE
F = ck.frame((0, -30, 792), (0, -0.2, 1), up=(0, 1, 0.2))
ck.crown("Ring", "Halo_Grp", F, 146, 170, -11, 11, 16, ("ink", "navy", "navy_lt"), jut=4, top="slate")
ck.hoop("RingG", "Halo_Grp", F, 145, 3, 4, 24, "sky", glow="vein")
for i in range(12):
    a = i / 12 * TAU + TAU / 24
    p = ck.at(F, 164, a)
    out = p - F[0]
    mk.spike(f"RingS{i}", tuple(p), tuple(out.normalized() + F[3] * (0.3 if i % 2 else -0.3)), 34, 18, "navy", "edge", "Halo_Grp", sides=4)
for i in range(4):
    p = ck.at(F, 166, i / 4 * TAU)
    diamond(f"RingD{i}", p, F[3], 54, 19, "Halo_Grp", "navy", "slate")
    q = p + (p - F[0]).normalized() * 9
    diamond(f"RingC{i}", q, F[3], 27, 14, "Halo_Grp", "blue", "white")
for i in range(6):
    p = ck.at(F, 200, i / 6 * TAU + 0.3, 20 * (-1) ** i)
    diamond(f"RingF{i}", p, V(rnd.uniform(-0.3, 0.3), 0, 1), 26, 12, "Halo_Grp")

# ================================================================ ORBITE : cristaux, cubes, rubans de vent
O = "Orbit_Grp"
for i in range(7):
    a, r, z = i / 7 * TAU + 0.5, rnd.uniform(470, 540), rnd.uniform(230, 660)
    diamond(f"Gem{i}", (r * math.cos(a), 60 + r * math.sin(a), z), V(rnd.uniform(-0.4, 0.4), rnd.uniform(-0.4, 0.4), 1), rnd.uniform(48, 74), rnd.uniform(18, 26), O, "deep", "frost" if i % 2 else "ice")
for i in range(12):
    a, r, z = i / 12 * TAU, rnd.uniform(430, 560), rnd.uniform(120, 740)
    s = rnd.uniform(16, 30)
    mk.cbox(f"Cube{i}", (r * math.cos(a), 60 + r * math.sin(a), z), (s, s, s), "deep" if i % 3 else "ink", O, rot=tuple(rnd.uniform(0, 90) for _ in range(3)), ch=s * 0.18, col_top="sky" if i % 3 else "slate")
for i in range(3):  # rubans
    b = i / 3 * TAU + 0.4
    pts, k = [], 20
    for j in range(k + 1):
        q = j / k
        a = b + q * 2.3
        r = 520 + 24 * math.sin(q * 6 + i)
        pts.append((r * math.cos(a), 60 + r * math.sin(a), (150, 230, 720)[i] + 50 * math.sin(q * 4 + i * 2)))
    mk.tube(f"Wind{i}", pts, [1.5 + 9 * math.sin(math.pi * j / k) for j in range(k + 1)], "ice", O, sides=4, sub=1, smooth=False, glow="wind", flat=0.4)

wk.run(OUT, "glacier_wyrm.blend", RENDER, ANIM, H, None,
       sway=((N, 5, 1, 1), ("WingL_Grp", 7, 1, 1), ("WingR_Grp", -7, 1, 1), ("LowL_Grp", 5, 1, 1), ("LowR_Grp", -5, 1, 1), ("Coil0_Grp", 3, 0, 1), ("Coil1_Grp", 3, 2, 1), ("Coil2_Grp", 4, 2, 1), ("Coil3_Grp", 7, 0, 1)),
       spin=("Orbit_Grp",), glow="vein", fx="vein")
