"""Paradox-Wyrm (Secret, Dimension mystérieuse) : dragon-horloge du néant. Torse en anneaux de pierre autour d'un sablier,
triple halo d'épines, cadrans aux épaules, faux détachées, barbe de tentacules et queue finissant en astrolabe.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_paradox_wyrm.py -- --out assets\\monsters\\paradox_wyrm [--norender] [--noanim]
Coordonnées en pixels de la planche agrandie 2 fois ; exporté par export_monster_mesh.py. Les groupes Halo*, Gear*, Dial*, Core
et Astro tournent sur leur propre axe (rôle « wheel » ; axes affichés en fin de script, à recopier dans MonsterConfig).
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
import world_kit as wk  # noqa: E402
from desert_kit import cell, noise  # noqa: E402
from mathutils import Vector  # noqa: E402
from voxel_kit import k  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/paradox_wyrm")
HEX = {"ink": "0d0a18", "dp": "181428", "base": "242038", "mid": "332d4c", "lt": "4a4268", "ind": "33206e", "vio": "5630a4", "pur": "7e48d0", "lil": "ac74ee",
       "pinkm": "dc98f0", "blu": "5868dc", "gold": "ae8644", "gold_lt": "dcb566", "gold_dk": "715229"}
GLOW = {"core": ("fff0ff", 1.8), "nova": ("d79aff", 1.4), "rift": ("8a3cff", 1.2), "ember": ("ff6a1c", 1.6)}
mk.setup("ParadoxWyrm", HEX, GLOW, px_height=680, height=5.0, texel=0.05, seed=91)
rnd = random.Random(17)
SIDES = {"L": 1, "R": -1}
O = Vector((0, 0, 375))  # centre du torse
AXES = {}


# =================================================================== OUTILS : pièces posées dans un repère de roue
def frame(o, n, up=(0, 0, 1)):
    n = Vector(n).normalized()
    v = Vector(up)
    v = (v - n * v.dot(n)).normalized()
    return Vector(o), v.cross(n), v, n


def at(F, r, a, w=0.0):
    o, u, v, n = F
    return o + (u * math.cos(a) + v * math.sin(a)) * r + n * w


def wheel(name, F, speed=1.0, parent=None):
    mk.group(name + "_Grp", tuple(F[0]), parent)
    AXES[name] = F[3] * speed


def arc(name, grp, F, r0, r1, a0, a1, w0, w1, col, top=None, bevel=3.0, glow=None):
    """Bloc courbe chanfreiné entre deux rayons et deux angles (radians)."""
    pts = []
    m = 2 if a1 - a0 < 0.5 else 3
    for i in range(m):
        a = a0 + (a1 - a0) * i / (m - 1)
        for r, w in ((r0, w0), (r0, w1), (r1 - bevel, w0), (r1 - bevel, w1), (r1, w0 + bevel), (r1, w1 - bevel)):
            pts.append(tuple(at(F, r, a, w)))
    mk.hull(name, list(dict.fromkeys(pts)), col, grp, col_top=top, glow=glow)


def crown(name, grp, F, r0, r1, w0, w1, n, cols, gap=0.02, jut=4.0, start=0.0, skip=0.0, bevel=3.0):
    """Anneau de blocs de pierre légèrement décalés les uns des autres."""
    for i in range(n):
        if rnd.random() < skip:
            continue
        a = start + i / n * math.tau
        j, q = rnd.uniform(0, jut), rnd.uniform(-jut, jut) * 0.5
        c = cols[rnd.randrange(len(cols))]
        arc(f"{name}{i}", grp, F, r0, r1 + q, a + gap, a + math.tau / n - gap, w0 - j, w1 + j, c, bevel=bevel)


def hoop(name, grp, F, r, wr, wn, n, col, glow=None, w=0.0, a0=0.0, a1=math.tau, wob=0.0):
    """Cerceau à section carrée : demi-largeurs wr (rayon) et wn (épaisseur) ; ouvert si a1 - a0 < un tour."""
    full = a1 - a0 > math.tau - 0.01
    m = n if full else n + 1
    v, f, c = [], [], []
    colf = col if callable(col) else (lambda i: col)
    for i in range(m):
        a = a0 + (a1 - a0) * i / n
        s = 1 + wob * math.sin(i * 2.3)
        for dr, dw in ((-wr, -wn), (wr, -wn), (wr, wn), (-wr, wn)):
            v.append(tuple(at(F, r + dr * s, a, w + dw * s)))
    for i in range(n):
        j = (i + 1) % m
        for q, lit in ((0, 0.8), (1, 1.0), (2, 1.1), (3, 0.75)):
            p = (q + 1) % 4
            f.append([i * 4 + q, i * 4 + p, j * 4 + p, j * 4 + q])
            c.append([mk.shade(colf(i), lit)] * 4)
    if not full:
        f += [[3, 2, 1, 0], [n * 4 + q for q in range(4)]]
        c += [[colf(0)] * 4, [colf(n - 1)] * 4]
    if mk.volume(v, f) < 0:
        f, c = [q[::-1] for q in f], [q[::-1] for q in c]
    kw = {"mats": [vk.mat(glow)] * len(f)} if glow else {"cols": c}
    mk.add(name, v, f, grp, **kw)


def spoke(name, grp, F, r0, r1, a, w, d, col, tip=None, off=0.0, taper=1.0, glow=None):
    """Barre rayonnante ; taper = largeur du bout."""
    o, u, v, n = F
    dr = (u * math.cos(a) + v * math.sin(a))
    t = n.cross(dr)
    pts = [tuple(o + dr * r + t * x * w / 2 * s + n * (off + y * d / 2 * s)) for r, s in ((r0, 1), (r1, taper)) for x in (-1, 1) for y in (-1, 1)]
    mk.hull(name, pts, col, grp, glow=glow)
    if tip:
        mk.cbox(name + "T", tuple(o + dr * r1 + n * off), (w * 1.5, d * 1.5, w * 1.5), tip, grp, ch=2)


def hourglass(name, grp, F, h, r, caps=True, glow="core"):
    """Sablier dans le plan de la roue (axe = vertical de la roue)."""
    o, u, v, n = F
    for s in (1, -1):
        pts = []
        for z, q in ((0.04, 0.16), (0.55, 0.75), (0.86, 0.86)):
            pts += [tuple(o + v * z * h * s + (u * math.cos(a) + n * math.sin(a)) * r * q) for a in (i / 8 * math.tau for i in range(8))]
        mk.hull(f"{name}B{s}", pts, "ffffff", grp, glow=glow)
        if caps:
            pts = [tuple(o + v * z * h * s + (u * math.cos(a) + n * math.sin(a)) * r * 1.12) for z in (0.88, 1.06) for a in (i / 8 * math.tau for i in range(8))]
            mk.hull(f"{name}C{s}", pts, "gold", grp, col_top="gold_lt")
    if caps:
        for i in range(4):
            a = math.tau * (i + 0.5) / 4
            q = (u * math.cos(a) + n * math.sin(a)) * r * 0.98
            vo.seg(f"{name}P{i}", tuple(o - v * h * 0.92 + q), tuple(o + v * h * 0.92 + q), r * 0.16, "gold", grp, ch=0)


def plates(name, grp, P, R, i0, i1, color, sides=10, step=0.07):
    """Tronçon de corps en plaques : anneaux i0..i1 d'une courbe, un rang sur deux en retrait ; color(i, j) -> couleur."""
    v, f, c = [], [], []
    rows = range(i0, i1 + 1)
    s0 = Vector((1, 0, 0))
    for i in range(i1 + 1):
        d = (Vector(P[min(i + 1, len(P) - 1)]) - Vector(P[max(i - 1, 0)])).normalized()
        s0 = (s0 - d * s0.dot(d)).normalized()
        if i < i0:
            continue
        t0 = s0.cross(d)
        for j in range(sides):
            a = (j + 0.5) / sides * math.tau
            v.append(tuple(Vector(P[i]) + (s0 * math.cos(a) + t0 * math.sin(a)) * R[i] * (1 - step * (i % 2))))
    for q, i in enumerate(rows[:-1]):
        for j in range(sides):
            p = (j + 1) % sides
            f.append([q * sides + j, q * sides + p, (q + 1) * sides + p, (q + 1) * sides + j])
            c.append([mk.shade(color(i, j), rnd.uniform(0.9, 1.1))] * 4)
    m = (len(rows) - 1) * sides
    f += [list(range(sides))[::-1], [m + j for j in range(sides)]]
    c += [["dp"] * sides] * 2
    if mk.volume(v, f) < 0:
        f, c = [q[::-1] for q in f], [q[::-1] for q in c]
    mk.add(name, v, f, grp, cols=c)


STONE = ("base", "base", "mid", "dp", "base", "mid", "dp", "lt")
VOIDY = ("vio", "ind", "pur", "ind", "vio", "lil")


# =================================================================== TORSE : anneaux de pierre, faille, sablier
T = "Torso_Grp"
mk.group(T, tuple(O))
F0 = frame(O, (0, -1, 0))
crown("RimA", T, F0, 104, 136, -46, 46, 22, STONE, jut=6)
crown("RimB", T, F0, 84, 107, -56, 56, 18, ("mid", "base", "lt", "base", "mid"), start=0.12, jut=3, bevel=0)
crown("Rift", T, F0, 66, 86, -42, 42, 24, VOIDY, gap=0.0, jut=3, bevel=0)
hoop("RimGold", T, F0, 108, 3, 58, 44, "gold_dk")
for w in (50, -50):
    hoop(f"GlowA{w}", T, F0, 70, 5.5, 3, 40, "core", glow="rift", w=w * 0.94)
    hoop(f"GlowB{w}", T, F0, 60, 6.5, 4, 40, "core", glow="nova", w=w * 0.82)
    hoop(f"GlowC{w}", T, F0, 50.5, 4.5, 4, 40, "core", glow="core", w=w * 0.7)
mk.add("Veil", *(lambda v: (v, [list(range(24)), list(range(24, 48))[::-1]]))([tuple(at(F0, 58, i / 24 * math.tau, w)) for w in (2, -2) for i in range(24)]), T, mats=[vk.mat("rift")] * 2)[0]["open"] = True
for i in range(18):  # veines de néant et rivets sur la jante
    a = i / 18 * math.tau + rnd.uniform(-0.1, 0.1)
    s = 1 if i % 2 else -1
    if i % 3 == 0:
        arc(f"Vein{i}", T, F0, 110, 139, a, a + 0.22, 48 * s - 3, 48 * s + 5, ("pur", "lil", "vio")[i // 3 % 3], bevel=2)
    else:
        p = at(F0, 121, a, 53 * s)
        mk.cbox(f"Rivet{i}", tuple(p), (13, 8, 9), "gold" if i % 4 else "gold_lt", T, ch=1.5, rot=(0, -math.degrees(a), 0))
for i in range(12):  # graduations du cadran
    for s in (1, -1):
        spoke(f"Tick{i}{s}", T, F0, 90, 103, i / 12 * math.tau, 5 if i % 3 else 9, 5, "gold" if i % 3 else "gold_lt", off=59 * s)

wheel("Core", frame(O, (0, -1, 0)), 1.0)
FC = frame(O, (0, -1, 0))
hourglass("Hour", "Core_Grp", FC, 36, 25)
hoop("CoreRing", "Core_Grp", FC, 44, 3.2, 5, 28, "gold")
hoop("CoreRing2", "Core_Grp", frame(O, (1, 0, 0)), 42, 3, 5, 24, "gold_dk")
for i in range(4):  # coques sombres entrouvertes
    a = math.radians(45 + 90 * i)
    for s in (1, -1):
        arc(f"Shell{i}{s}", "Core_Grp", FC, 27, 41, a - 0.42, a + 0.42, 9 * s - 7, 9 * s + 7, "dp" if i % 2 else "mid", bevel=4)

# bosse des épaules et épines du néant
for i, (y, z, w, d, h) in enumerate(((26, 498, 118, 74, 44), (48, 474, 146, 72, 46), (62, 438, 120, 50, 60), (8, 520, 84, 66, 34))):
    mk.cbox(f"Hump{i}", (0, y, z), (w, d, h), ("base", "dp", "ind", "mid")[i], T, ch=9, col_top=("lt", "mid", "vio", "lt")[i], rot=(-8, 0, 0))
for sx in (1, -1):
    for i, (x, y, z, dx, dy, dz, L, w) in enumerate(((30, 56, 508, 0.2, 0.7, 0.8, 62, 26), (54, 60, 486, 0.6, 0.7, 0.7, 58, 24), (74, 50, 456, 0.9, 0.6, 0.5, 50, 22), (22, 84, 470, 0.1, 1, 0.35, 48, 24), (50, 78, 430, 0.5, 1, 0.1, 40, 20))):
        mk.spike(f"Void{sx}{i}", (x * sx, y, z), (dx * sx, dy, dz), L, w, "vio", "lil", T)
    # épaulières : pierre, bandes d'or, tissu du néant
    for i, (x, y, z, w, d, h, r) in enumerate(((122, 20, 452, 60, 82, 54, 28), (146, 26, 432, 46, 74, 60, 40), (112, 24, 484, 40, 62, 34, 18), (140, 30, 398, 40, 54, 44, 20))):
        mk.cbox(f"Paul{sx}{i}", (x * sx, y, z), (w, d, h), ("base", "ind", "mid", "dp")[i], T, ch=8, rot=(0, r * sx, 0), col_top=("lt", "pur", "lt", "vio")[i])
    FS = frame((136 * sx, 22, 432), (0.8 * sx, -0.1, 0.55))
    hoop(f"Band{sx}", T, FS, 52, 6, 8, 24, "gold")
    hoop(f"Band2{sx}", T, FS, 47, 4, 13, 24, "dp")
    # fermoirs du torse
    mk.cbox(f"Clasp{sx}", (116 * sx, -52, 392), (54, 22, 38), "gold", T, ch=5, col_top="gold_lt")
    mk.cbox(f"ClaspIn{sx}", (114 * sx, -62, 392), (30, 8, 20), "ink", T, ch=2)
    mk.cbox(f"ClaspGem{sx}", (114 * sx, -67, 392), (10, 6, 10), "nova", T, ch=0, glow="nova")
    for z in (402, 382):
        vo.seg(f"Bar{sx}{z}", (138 * sx, -50, z), (172 * sx, -14, z + 14), 8, "gold", T, ch=1)
mk.cbox("BackPlate", (0, 60, 468), (24, 14, 46), "gold", T, ch=4, col_top="gold_lt")

# =================================================================== COU, TÊTE, BARBE
mk.group("Neck_Grp", (0, 24, 490))
mk.group("Head_Grp", (0, -116, 512), "Neck_Grp")
NECK = wk.Path([(0, 40, 492), (0, -10, 520), (0, -70, 528), (0, -128, 512)], [50, 46, 41, 34], sub=5, e=3)
plates("Neck", "Neck_Grp", NECK.P, NECK.R, 0, len(NECK.P) - 1, lambda i, j: STONE[int(noise(i, j) * 7.99)])
for i in range(9):  # écailles en tuiles et crête
    t = i / 8
    q = min(len(NECK.P) - 1, int(t * (len(NECK.P) - 1)))
    p, r = Vector(NECK.P[q]), NECK.R[q]
    for sx in (1, -1):
        for j, (ax, az) in enumerate(((0.93, 0.35), (0.72, 0.82), (0.98, -0.2))):
            mk.cbox(f"Scale{i}{sx}{j}", (p.x + ax * r * sx, p.y + (j % 2) * 6, p.z + az * r), (20, 26, 26), ("mid", "lt", "base")[(i + j) % 3], "Neck_Grp", ch=0, rot=(-28, (50 - 34 * j) * sx, 0))
    mk.spike(f"Crest{i}", (0, p.y, p.z + r * 0.8), (0, 0.85, 0.75), 44 + 8 * (i % 2), 22, "base", "vio" if i % 2 else "lt", "Neck_Grp")

H = "Head_Grp"
mk.cbox("Skull", (0, -150, 512), (82, 92, 58), "base", H, ch=12, col_top="mid")
mk.cbox("Crown", (0, -146, 546), (54, 80, 26), "mid", H, ch=8, col_top="lt")
mk.cbox("Muzzle", (0, -214, 492), (56, 76, 34), "base", H, ch=8, col_top="mid", rot=(7, 0, 0))
mk.cbox("Bridge", (0, -204, 512), (30, 80, 16), "lt", H, ch=5, rot=(9, 0, 0))
mk.cbox("Nose", (0, -250, 488), (44, 18, 28), "mid", H, ch=6, col_top="lt")
mk.cbox("Jaw", (0, -196, 448), (48, 92, 17), "dp", H, ch=5, col_top="base", rot=(-9, 0, 0))
mk.cbox("Chin", (0, -232, 436), (30, 24, 18), "base", H, ch=5)
mk.cbox("Throat", (0, -200, 466), (36, 74, 14), "ember", H, ch=0, glow="ember")
for sx in (1, -1):
    mk.cbox(f"Eye{sx}", (31 * sx, -190, 517), (24, 10, 10), "ember", H, ch=0, glow="ember", rot=(0, -20 * sx, 26 * sx))
    mk.cbox(f"EyeS{sx}", (41.5 * sx, -178, 520), (5, 22, 9), "ember", H, ch=0, glow="ember", rot=(-14, 0, 0))
    mk.cbox(f"Brow{sx}", (30 * sx, -190, 531), (44, 30, 13), "lt", H, ch=4, rot=(0, -20 * sx, 24 * sx))
    mk.cbox(f"Cheek{sx}", (39 * sx, -156, 486), (22, 66, 34), "mid", H, ch=6, rot=(0, 10 * sx, 6 * sx), col_top="lt")
    mk.cbox(f"Hinge{sx}", (31 * sx, -160, 456), (18, 40, 32), "base", H, ch=5)
    mk.cbox(f"Nostril{sx}", (12 * sx, -260, 493), (9, 5, 7), "ink", H, ch=0)
    for i, (y, h) in enumerate(((-250, 22), (-226, 13), (-204, 15))):
        mk.cbox(f"Fang{sx}{i}", (24 * sx, y, 476 - h / 2), (7, 8, h), "pinkm", H, ch=1, taper=(1, 1), rot=(180, 0, 0))
        mk.cbox(f"FangB{sx}{i}", (20 * sx, y + 8, 458 + h / 3), (6, 7, h * 0.8), "pinkm", H, ch=1, taper=(0.4, 0.4))
    for i, (z, dz, L) in enumerate(((530, 0.5, 66), (508, 0.12, 74), (482, -0.25, 58), (462, -0.55, 42))):  # collerette de piquants
        mk.spike(f"Ruff{sx}{i}", (38 * sx, -132, z), (0.75 * sx, 0.8, dz), L, 24, "base", "lt" if i % 2 else "vio", H)
    # ramure à nœuds, deux cors
    A = [(24, -150, 548), (44, -130, 578), (58, -104, 606), (57, -84, 640), (48, -74, 676)]
    mk.tube(f"Horn{sx}", [(x * sx, y, z) for x, y, z in A], [17, 15, 12.5, 9, 2.5], "base", H, sides=6, sub=2, col2="ind", smooth=False)
    mk.tube(f"HornB{sx}", [(x * sx, y, z) for x, y, z in ((58, -106, 604), (76, -92, 628), (82, -84, 662))], [10, 7.5, 2], "base", H, sides=5, sub=2, col2="lt", smooth=False)
    mk.tube(f"HornC{sx}", [(x * sx, y, z) for x, y, z in ((36, -140, 538), (66, -118, 552), (94, -92, 572), (104, -74, 600))], [13, 11, 8, 2], "mid", H, sides=5, sub=2, col2="lt", smooth=False)
    for i in range(3):
        mk.spike(f"Knot{sx}{i}", tuple((A[i + 1][0] * sx, A[i + 1][1], A[i + 1][2])), (0.9 * sx * (1 if i % 2 else -0.5), 0.4, 0.5), 24, 13, "mid", "lt", H)

mk.group("Beard_Grp", (0, -200, 446), H)
B = [[(16, -196, 446), (50, -216, 452), (84, -238, 428), (82, -254, 388), (52, -268, 352), (62, -288, 316), (92, -292, 284)],
     [(12, -214, 436), (28, -240, 402), (22, -268, 356), (46, -296, 318), (42, -314, 276), (64, -322, 240)],
     [(8, -190, 440), (18, -200, 394), (40, -212, 346), (74, -216, 306), (112, -204, 276)]]
for sx in (1, -1):
    for i, P in enumerate(B):
        j = 1 + (0.09 * (i + 1) if sx < 0 else 0)
        P = [(x * sx * j, y * (1 if sx > 0 else 1.02), 446 + (z - 446) * (1 if sx > 0 else 1.1 - 0.12 * i)) for x, y, z in P]
        mk.tube(f"Tent{sx}{i}", P, [9 - i, 8 - i * 0.5, 7, 6, 4.6, 1.6], "blu", "Beard_Grp", sides=6, sub=4, col2="pinkm")

# =================================================================== TRIPLE HALO D'ÉPINES (deux roues en sens contraire)
TILT = math.radians(27)
FH = frame((0, -46, 630), (0, -math.sin(TILT), math.cos(TILT)), (0, 1, 0))
wheel("Halo", FH, 0.6)
wheel("HaloIn", FH, -1.0)
GOLDS = lambda i: ("gold", "gold", "gold_lt", "gold", mk.mix("gold", "gold_dk", 0.6))[i % 5]  # noqa: E731
hoop("HaloA", "Halo_Grp", FH, 142, 5, 5, 56, GOLDS, wob=0.2)
hoop("HaloB", "HaloIn_Grp", FH, 108, 4.5, 4.5, 44, GOLDS, wob=0.2)
hoop("HaloC", "HaloIn_Grp", FH, 84, 3.5, 3.5, 30, "gold_lt", a0=0.5, a1=5.6)
for i in range(28):
    a = i / 28 * math.tau
    spoke(f"Thorn{i}", "Halo_Grp", FH, 144, 158 if i % 4 else 176, a, 7, 7, "gold_dk", taper=0.15)
    if i % 7 == 3:
        mk.cbox(f"HGem{i}", tuple(at(FH, 142, a)), (15, 15, 15), "nova", "Halo_Grp", ch=0, glow="nova", rot=(45, 35, 0))
for i in range(12):
    a = i / 12 * math.tau + 0.1
    spoke(f"ThornB{i}", "HaloIn_Grp", FH, 106, 95 if i % 3 else 86, a, 7, 7, "gold", taper=0.4)
    if i % 4 == 0:
        spoke(f"ThornC{i}", "HaloIn_Grp", FH, 110, 130, a, 8, 8, "gold_lt", taper=0.15)

# =================================================================== CADRANS, AILES DU NÉANT, FAUX
for key, sx in SIDES.items():
    g = f"Gear{key}"
    FG = frame((206 * sx, 34, 462), (0.8 * sx, -0.55, 0.2))
    wheel(g, FG, 0.8 * sx)
    g += "_Grp"
    hoop(g + "A", g, FG, 101, 6.5, 8, 44, GOLDS)
    hoop(g + "B", g, FG, 87, 9, 5, 40, lambda i: ("ind", "dp", "base", "ind", "vio")[i % 5])
    hoop(g + "C", g, FG, 75, 4, 7, 36, "gold")
    for i in range(12):
        a = i / 12 * math.tau + math.pi / 2
        big = i == 0
        if i % 3 == 0 or i in (2, 7):
            spoke(f"{g}S{i}", g, FG, 100, 168 if big else 134 if i % 3 == 0 else 124, a, 15 if big else 11, 11, "gold", taper=0.3)
        spoke(f"{g}K{i}", g, FG, 80, 94, a, 5, 13, "gold_lt" if i % 3 == 0 else "gold_dk")
    d = f"Dial{key}"
    wheel(d, FG, -1.3 * sx)
    d += "_Grp"
    hoop(d + "A", d, FG, 53, 5, 7, 32, GOLDS)
    hoop(d + "B", d, FG, 41, 7, 4, 28, "ind")
    hoop(d + "G", d, FG, 34, 2.5, 6, 28, "nova", glow="rift")
    hourglass(d + "H", d, FG, 27, 16)
    for i, (a, r1, w) in enumerate(((0.6, 98, 10), (0.6 + math.pi, 72, 10), (2.3, 84, 8), (4.9, 72, 7))):  # aiguilles
        spoke(f"{d}N{i}", d, FG, 52, r1, a, w, 7, "gold_lt" if i == 0 else "gold", taper=0.5, off=12)
    # aile du néant : traîne de tissu cosmique qui se défait derrière le cadran
    w = f"Wing{key}_Grp"
    mk.group(w, (176 * sx, 56, 456))
    wing = [(168 * sx, 60, 460), (214 * sx, 110, 450), (258 * sx, 160, 404), (290 * sx, 196, 336), (300 * sx, 214, 262)]
    W = wk.Path(wing, [40, 58, 60, 46, 20], sub=5, e=2.2)

    def shape(X, Y, Z, W=W, sx=sx):
        import numpy as np

        best = np.full(X.shape, 9e9)
        at_ = np.zeros(X.shape)
        for i, (p, r) in enumerate(zip(W.P, W.R)):
            q = np.sqrt((((X - p[0]) * 0.62 + (Y - p[1]) * 0.62 * sx) / 0.42) ** 2 + (((X - p[0]) * sx - (Y - p[1])) * 0.7) ** 2 + (Z - p[2]) ** 2) / r
            hit = q < best
            best, at_ = np.where(hit, q, best), np.where(hit, i / (len(W.P) - 1), at_)
        m = best < 1
        for idx in zip(*np.nonzero(m)):  # bords rongés, de plus en plus vers le bout
            t = at_[idx]
            if noise(X[idx] / 10, Y[idx] / 10, Z[idx] / 10) < (best[idx] - 0.62) * (0.9 + t) + max(0, t - 0.72) * 1.3:
                m[idx] = False
        return m

    def cosmos(x, y, z, n, W=W):
        t, _ = W.at(x, y, z)
        q, s = cell(10, x, y, z), cell(30, x, y, z)
        if q > 0.992:
            return "core"
        v = t * 1.25 + (q - 0.5) * 0.2 + (s - 0.5) * 0.24
        return "dp" if v < 0.16 else "vio" if v < 0.36 else "pur" if v < 0.56 else "lil" if v < 0.8 else "blu" if v < 0.9 else "ind" if v < 1.08 else "dp"

    lo, hi = W.box(10)
    dk.vox(f"Cloth{key}", w, 10, lo, hi, shape, cosmos)
    vo.seg(f"Lance{key}", (196 * sx, 96, 516), (318 * sx, 214, 372), 13, "gold", w, ch=2, taper=(0.5, 0.5))
    vo.seg(f"Lance2{key}", (190 * sx, 104, 500), (286 * sx, 204, 398), 22, "base", w, ch=4)
    vo.motes(f"Ash{key}", w, [(p[0] + rnd.uniform(-26, 40) * sx, p[1] + rnd.uniform(-34, 34), p[2] + rnd.uniform(-60, 30), rnd.uniform(9, 19)) for p in list(W.P)[8:] for _ in range(2)], ["dp", "vio", "base", "pur", "ind", "lil", "base"], seed=5 + sx)
    # bras qui se dissout sous le cadran
    for i, (x, y, z, s) in enumerate(((168, 26, 384, 50), (184, 20, 356, 44), (196, 16, 332, 34))):
        mk.cbox(f"Arm{key}{i}", (x * sx, y, z), (s, s, s * 0.95), ("dp", "base", "ind")[i], T, ch=6, rot=(10, 28 * sx, 12), col_top="mid")
    vo.motes(f"ArmM{key}", T, [((176 + rnd.uniform(-34, 34)) * sx, rnd.uniform(-20, 40), rnd.uniform(300, 380), rnd.uniform(9, 16)) for _ in range(9)], ["dp", "base", "pur"], seed=2 + sx)

    # ---- faux détachée
    s = f"Scythe{key}_Grp"
    mk.group(s, (222 * sx, -8, 318))
    FA = frame((214 * sx, -6, 318), (0.25 * sx, -0.1, 1), (0, 1, 0))
    crown(f"Cuff{key}", s, FA, 24, 52, -17, 17, 9, STONE, jut=3, gap=0.03)
    hoop(f"CuffG{key}", s, FA, 50, 4.5, 6, 20, "gold")
    hoop(f"CuffR{key}", s, FA, 24, 4, 12, 16, "nova", glow="rift")
    mk.cbox(f"Fore{key}", (232 * sx, -14, 272), (62, 56, 66), "base", s, ch=10, rot=(6, 14 * sx, 0), col_top="mid")
    mk.cbox(f"Fore2{key}", (250 * sx, -18, 246), (54, 48, 44), "mid", s, ch=8, rot=(6, 20 * sx, 0), col_top="lt")
    FM = frame((262 * sx, -36, 274), (0.72 * sx, -0.68, 0.1))
    hoop(f"MedA{key}", s, FM, 29, 5, 7, 20, "gold")
    hoop(f"MedB{key}", s, FM, 20, 5, 4, 18, "ind")
    pts = [tuple(at(FM, 15, i / 10 * math.tau, q)) for q in (-4, 5) for i in range(10)]
    mk.hull(f"MedG{key}", pts, "ffffff", s, glow="nova")
    mk.spike(f"Fin{key}", tuple(at(FM, 26, math.pi / 2)), (0.12 * sx, 0.1, 1), 82, 24, "gold", "gold_lt", s)
    mk.spike(f"FinB{key}", tuple(at(FM, 26, 2.5 if sx > 0 else 0.64)), (-0.4 * sx, 0.1, 0.8), 44, 16, "gold_dk", "gold", s)
    # lame : tranche d'or, corps du néant, fil incandescent
    outer = mk.spline([(272, -16, 262), (298, -26, 206), (300, -42, 150), (282, -62, 98), (240, -88, 46)], 4)
    inner = mk.spline([(214, -16, 250), (238, -26, 196), (246, -42, 146), (246, -62, 102), (240, -88, 46)], 4)
    n = len(outer)
    bands = ((0.0, 0.15, "gold", "gold_lt", 11, 13), (0.15, 0.42, "dp", "vio", 13, 12), (0.42, 0.8, "vio", "pinkm", 12, 8), (0.8, 1.0, None, None, 8, 2))
    for b, (f0, f1, c0, c1, t0, t1) in enumerate(bands):
        rings = []
        for i in range(n):
            f = 1 - 0.86 * (i / (n - 1)) ** 1.6
            p, q = (outer[i].lerp(inner[i], v) for v in (f0, f1))
            rings.append([(p.x * sx, p.y - t0 * f, p.z), (q.x * sx, q.y - t1 * f, q.z), (q.x * sx, q.y + t1 * f, q.z), (p.x * sx, p.y + t0 * f, p.z)])
        rings[-1] = [tuple(Vector(p) + Vector((0, 0, -1)) * j * 0.01) for j, p in enumerate(rings[-1])]
        if c0:
            mk.loft(f"Blade{key}{b}", rings, lambda i, j, c0=c0, c1=c1: mk.mix(c0, c1, (i / (n - 1)) ** 0.7 * (1 if b != 2 else 0.95) + (0.12 if noise(i, j, b) > 0.7 else 0)), s, facet=0.05)
        else:
            v = [p for r in rings for p in r]
            f = [[i * 4 + j, i * 4 + (j + 1) % 4, (i + 1) * 4 + (j + 1) % 4, (i + 1) * 4 + j] for i in range(n - 1) for j in range(4)] + [[3, 2, 1, 0], [(n - 1) * 4 + j for j in range(4)]]
            if mk.volume(v, f) < 0:
                f = [q[::-1] for q in f]
            mk.add(f"Blade{key}{b}", v, f, s, mats=[vk.mat("nova")] * len(f))
    for i, P in enumerate((((214, -30, 254), (184, -44, 232), (172, -58, 200), (182, -70, 168)), ((210, 6, 250), (186, 2, 226), (180, -8, 196), (190, -20, 172)))):
        P = [(x * sx, y, z) for x, y, z in P]
        mk.tube(f"Hook{key}{i}", P, [17, 14, 10, 2], "base", s, sides=6, sub=3, col2="pur", smooth=False)
    vo.motes(f"Chip{key}", s, [((rnd.uniform(296, 330)) * sx, rnd.uniform(-60, 20), rnd.uniform(90, 280), rnd.uniform(8, 17)) for _ in range(9)], ["dp", "base", "gold_dk", "vio", "base"], seed=9 + sx)

# =================================================================== QUEUE CERCLÉE ET ASTROLABE
TAIL = [(0, 16, 262), (62, 60, 226), (66, 138, 194), (-28, 186, 168), (-122, 150, 128), (-152, 58, 96), (-100, -18, 82), (-20, -48, 82), (40, -66, 87)]
RAD = [46, 47, 44, 41, 37, 32, 27, 22, 16]


def tail_skin(i, j):
    q = noise(i // 2, j // 2, 7)
    return VOIDY[int(noise(i, j) * 5.99)] if q > 0.7 else STONE[int(noise(i, j, 3) * 7.99)]


mk.group("Tail0_Grp", (0, 16, 262))
CUT = (0.30, 0.62, 1.0)
P_, R_, T_ = vo.path(TAIL, RAD, 6)
piv = [Vector(P_[int(abs(T_ - c).argmin())]) for c in CUT[:2]]
mk.group("Tail1_Grp", tuple(piv[0]), "Tail0_Grp")
mk.group("Tail2_Grp", tuple(piv[1]), "Tail1_Grp")
K = [0] + [int(abs(T_ - c).argmin()) for c in CUT]
for i in range(3):  # un anneau de recouvrement : pas de jour quand la queue se plie
    plates(f"Tail{i}", f"Tail{i}_Grp", P_, R_, max(0, K[i] - 1), K[i + 1], tail_skin)
for i, t in enumerate((0.09, 0.21, 0.36, 0.47, 0.57, 0.69, 0.79, 0.9)):
    q = int(abs(T_ - t).argmin())
    d = Vector(P_[min(q + 1, len(P_) - 1)]) - Vector(P_[max(q - 1, 0)])
    F = frame(P_[q], tuple(d), (0, 0, 1) if abs(d.normalized().z) < 0.9 else (0, 1, 0))
    grp = "Tail0_Grp" if t < CUT[0] else "Tail1_Grp" if t < CUT[1] else "Tail2_Grp"
    r = R_[q] * 1.14 + 5
    hoop(f"TR{i}", grp, F, r, 5, 13, 16, lambda j: ("dp", "base", "mid")[j % 3])
    for w in (-13, 13):
        hoop(f"TR{i}{w}", grp, F, r + 1, 6.5, 3.5, 16, "gold", w=w)
    for a in (math.pi / 2, math.pi / 2 + 2.2, math.pi / 2 - 2.2):
        spoke(f"TS{i}{a:.1f}", grp, F, r + 4, r + 22 if i % 2 else r + 14, a, 13, 12, "gold_lt", taper=0.35)

FT = frame((104, -84, 92), (0.18, -0.52, 0.84), (0, 1, 0.3))
wheel("Astro", FT, 1.6, "Tail2_Grp")
A = "Astro_Grp"
mk.hull("AstroHub", [tuple(at(FT, r, i / 12 * math.tau, w)) for r, w in ((58, -8), (62, 0), (56, 8)) for i in range(12)], "ind", A, col_top="vio")
hoop("AstroA", A, FT, 63, 6, 11, 36, GOLDS)
hoop("AstroB", A, FT, 33, 5, 14, 24, "gold")
for s in (1, -1):
    mk.hull(f"AstroG{s}", [tuple(at(FT, r, i / 10 * math.tau, w * s)) for r, w in ((26, 8), (22, 15), (8, 20)) for i in range(10)], "ffffff", A, glow="nova")
for i in range(10):
    a = i / 10 * math.tau
    L = 150 if i % 5 == 0 else 122 if i % 2 else 134
    o, u, v, n = FT
    dr, t = u * math.cos(a) + v * math.sin(a), n.cross(u * math.cos(a) + v * math.sin(a))
    for nm, w0, w1, d, c, ct in (("E", 13, 4, 5, "gold", None), ("M", 8.5, 1.5, 8, "vio" if i % 2 else "pur", None)):
        r1 = L if nm == "E" else L - 9
        pts = [tuple(o + dr * r + t * x * w + n * y * d) for r, w in ((64, w0 * 0.7), (84, w0), (r1, w1)) for x in (-1, 1) for y in (-1, 1)]
        mk.hull(f"Ray{nm}{i}", pts, c, A)
    if i % 2:
        mk.cbox(f"RayT{i}", tuple(o + dr * L), (15, 15, 12), "gold_lt", A, ch=2)

# =================================================================== DÉBRIS EN ORBITE
mk.group("Debris_Grp", (0, 0, 340))
for i in range(30):
    a, r, z = i / 30 * math.tau + rnd.uniform(-0.1, 0.1), *((rnd.uniform(236, 310), rnd.uniform(570, 660)) if i % 3 == 0 else (rnd.uniform(332, 356), rnd.uniform(170, 500)))
    p = (math.cos(a) * r, math.sin(a) * r, z)
    if i % 4 == 0:
        mk.cbox(f"Rod{i}", p, (10, 10, rnd.uniform(48, 74)), "gold", "Debris_Grp", ch=2, rot=(rnd.uniform(-14, 14), rnd.uniform(-14, 14), 0), col_top="gold_lt")
    elif i % 7 == 1:
        mk.cbox(f"Spark{i}", p, (11, 11, 26), "nova", "Debris_Grp", ch=0, glow="nova", rot=(0, rnd.uniform(-20, 20), 0))
    else:
        s = rnd.uniform(15, 27)
        mk.cbox(f"Slab{i}", p, (s, s * 0.8, s * rnd.uniform(1.3, 2.3)), ("base", "dp", "mid", "vio")[i % 4], "Debris_Grp", ch=3, rot=tuple(rnd.uniform(-18, 18) for _ in range(3)))

vk.ground()
vk.S["root"].location.z += 26 * mk.S["u"]  # il flotte : l'astrolabe ne touche jamais le sol

# =================================================================== ANIMATIONS D'APERÇU
fx = vk.fx_burst("FX_Rift", (0, -2.6, 2.6), 34, 0.16, "nova", radius=2.0, spread_z=1.4, seed=4)
vo.anim_hover(0.16, 5)
for i in range(3):
    dk.anim_sway(f"Tail{i}_Grp", "Idle", 8, phase=i * 0.15)
    dk.anim_sway(f"Tail{i}_Grp", "Move", 12, turns=2, phase=i * 0.15)
dk.anim_spin("Debris_Grp", ("Move", "Idle", "Hook", "Attack"))
dk.anim_sway("Beard_Grp", "Idle", 9, axis=0)
dk.anim_sway("Beard_Grp", "Move", 14, axis=0, turns=2)
for key, sx in SIDES.items():
    dk.anim_sway(f"Wing{key}_Grp", "Idle", 8 * sx, axis=1)
    dk.anim_sway(f"Wing{key}_Grp", "Move", 14 * sx, axis=1, turns=2)
    for f, a, b in ((0, 0, 0), (10, 60, 16), (17, -52, -10), (26, -34, 0), (41, 0, 0)):
        k(f"Scythe{key}_Grp", "Attack", f, rot=(a, -b * sx, 0))
    dk.anim_sway(f"Scythe{key}_Grp", "Hook", 26, axis=0, turns=4)
dk.anim_hook("Neck_Grp", 0.6)
dk.anim_attack("Neck_Grp", lunge=0.7, fx=fx, glow="nova", dip=10)
for nm, v in AXES.items():  # repère Roblox : (x, y, z) -> (-x, z, y) ; longueur = vitesse, signe = sens
    print(f"AXIS {nm} = Vector3.new({-v.x:.3f}, {v.z:.3f}, {v.y:.3f}),")
mk.done(OUT, "paradox_wyrm.blend", RENDER, ANIM)
