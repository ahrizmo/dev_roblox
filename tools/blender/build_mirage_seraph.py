"""Mirage-Seraph (monstre payant) : séraphin d'os et d'or, grandes ailes de cristal turquoise et de lumière, double auréole, étoile
au cœur, longs rubans dorés, joyaux et cubes en orbite.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_mirage_seraph.py -- --out assets\\monsters\\mirage_seraph [--norender] [--noanim]
Coordonnées en pixels de la vue de face de la planche agrandie 2 fois (sol à 0) ; exporté par export_monster_mesh.py (échelle 2.5).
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

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/mirage_seraph")
HEX = {"bone": "d6b99c", "white": "f8e6d0", "shade": "9a7d66", "dark": "33282a", "dark_lt": "574846", "gold": "dd9626", "gold_lt": "ffd768", "gold_dk": "935714",
       "teal": "2aa39e", "teal_lt": "62ded4", "teal_dk": "14595a", "mint": "a9e8d8", "pale": "fff0b0", "sand": "e8c98a"}
GLOW = {"star": ("fffbe0", 1.6), "sun": ("ffd95e", 1.4), "aqua": ("4fe6f0", 1.4)}
mk.setup("MirageSeraph", HEX, GLOW, px_height=905, height=4.2, texel=0.05, seed=73, grain=0.35)
rnd = random.Random(8)
TAU = math.tau
SIDES = (("L", 1), ("R", -1))
T, H, A, Q, S, O = "Torso_Grp", "Head_Grp", "Halo_Grp", "Tail_Grp", "HangF_Grp", "Orbit_Grp"
mk.group(T, (0, 0, 400))
mk.group(H, (0, 6, 512), T)
mk.group(A, (0, 0, 760), H)
mk.group(S, (0, -20, 350), T)
mk.group(Q, (0, 60, 340), T)
mk.group(O, (0, 40, 330))
for key, sx in SIDES:
    mk.group(f"Arm{key}_Grp", (112 * sx, -10, 456), T)
    mk.group(f"LegF{key}_Grp", (52 * sx, 0, 300), T)
    mk.group(f"Wing{key}_Grp", (110 * sx, 60, 470), T)
    mk.group(f"Low{key}_Grp", (84 * sx, 60, 370), T)


def flip(p, sx):
    return (p[0] * sx, p[1], p[2])


# ================================================================ PLUME DE CRISTAL : lame à facettes, bord lumineux
SHARP = ((0.0, 0.5), (0.12, 0.86), (0.3, 1.0), (0.52, 0.76), (0.74, 0.42), (0.9, 0.16))  # os et or : effilées
PROFILE = ((0.0, 0.26), (0.14, 0.62), (0.36, 0.98), (0.6, 1.0), (0.8, 0.66), (0.92, 0.28))
TEAL = ((0, "teal_dk"), (0.45, "teal"), (0.8, "teal_lt"), (1, "mint"))
DEEP = ((0, "dark_lt"), (0.4, "teal_dk"), (0.8, "teal"), (1, "teal_lt"))
LIGHT = ((0, "teal"), (0.35, "mint"), (0.65, "pale"), (1, "pale"))
SUN = ((0, "gold_dk"), (0.35, "sand"), (0.7, "pale"), (1, "pale"))
GOLD = ((0, "gold_dk"), (0.45, "gold"), (0.85, "gold_lt"), (1, "gold_lt"))
BONE = ((0, "shade"), (0.4, "bone"), (0.8, "white"), (1, "white"))
BONEG = ((0, "shade"), (0.45, "white"), (0.72, "bone"), (0.8, "gold"), (1, "gold_lt"))


def blade(name, grp, a, b, width, normal, stops, thick=0.14, droop=0.0, rim=None, fleck=0.0):
    """Lame de a vers b. stops = [(part, couleur)] ; fleck = part de facettes dorées ; rim = matière lumineuse des bords."""
    a, b = Vector(a), Vector(b)
    d, L = (b - a).normalized(), (b - a).length
    n = Vector(normal)
    n = (n - d * n.dot(d)).normalized()
    s = d.cross(n)
    verts, faces, cols = [], [], []
    hard = stops in (BONE, BONEG, GOLD) or thick >= 0.2
    shape, noise = (SHARP, 0.06) if hard else (PROFILE, 0.16)

    def tint(t):
        t += rnd.uniform(-0.08, 0.08)
        c = stops[-1][1]
        for (t0, c0), (t1, c1) in zip(stops, stops[1:]):
            if t < t1:
                c = mk.mix(c0, c1, max(0, (t - t0) / (t1 - t0)))
                break
        if rnd.random() < fleck:
            c = mk.mix(c, rnd.choice(("gold", "gold_lt", "sand")), 0.6)
        return mk.shade(c, rnd.uniform(1 - noise, 1 + noise))

    for t, w in shape:
        c = a + d * L * t - Vector((0, 0, 1)) * droop * L * math.sin(t * math.pi)
        h = width / 2 * w
        for v in (s * h * rnd.uniform(0.92, 1.08), n * h * 2 * thick, -s * h * rnd.uniform(0.88, 1.04), -n * h * 2 * thick):
            verts.append(tuple(c + v))
    verts.append(tuple(b))
    m = len(shape)
    for i in range(m - 1):
        t = (shape[i][0] + shape[i + 1][0]) / 2
        for j in range(4):
            q = (j + 1) % 4
            p = (i * 4 + j, i * 4 + q, i * 4 + 4 + q, i * 4 + 4 + j)
            for tri in (((p[0], p[1], p[2]), (p[0], p[2], p[3])) if (i + j) % 2 else ((p[0], p[1], p[3]), (p[1], p[2], p[3]))):
                faces.append(list(tri))
                cols.append([tint(t)] * 3)
    for j in range(4):
        faces.append([(m - 1) * 4 + j, (m - 1) * 4 + (j + 1) % 4, m * 4])
        cols.append([tint(0.97)] * 3)
    faces.append([3, 2, 1, 0])
    cols.append([mk.hexof("dark")] * 4)
    if mk.volume(verts, faces) < 0:
        faces, cols = [f[::-1] for f in faces], [c[::-1] for c in cols]
    mk.add(name, verts, faces, grp, cols=cols)
    if rim:
        for side, k in (("a", 0), ("b", 2)):
            pts = [verts[i * 4 + k] for i in range(2, m)] + [tuple(b)]
            mk.tube(f"{name}_r{side}", pts, [1.4] + [2.6] * (len(pts) - 2) + [1.0], rim, grp, sides=3, sub=1, smooth=False, glow=rim)


def beam(name, grp, p, q, w, h, col, top=None, ch=None, over=1.08):
    """Bloc entre deux points."""
    p, q = Vector(p), Vector(q)
    rot = tuple(math.degrees(v) for v in (q - p).to_track_quat("X", "Z").to_euler())
    mk.cbox(name, tuple((p + q) / 2), ((q - p).length * over, w, h), col, grp, rot=rot, ch=min(w, h) * 0.2 if ch is None else ch, col_top=top)


def band(name, grp, pt, a0, a1, n, w, h, stud=0, glow=None):
    """Anneau d'or segmenté : pt(angle) -> (x, y, z) ; un bloc saillant tous les `stud`."""
    for i in range(n):
        p, q = (Vector(pt(a0 + (a1 - a0) * (i + k) / n)) for k in (0, 1))
        big = stud and i % stud == 0
        g = 1.35 if big else 1
        beam(f"{name}{i}", grp, p, q, w * g, h * g, "gold_dk", ("gold_lt", "gold", "gold_lt")[i % 3] if big or i % 2 else "gold", over=0.9 if big else 1.05)


def gem(name, grp, p, r, h, col="teal", top="mint", spin=None, rim=None):
    """Cristal à quatre pans allongé."""
    rot = spin or (rnd.uniform(-20, 20), rnd.uniform(-20, 20), rnd.uniform(0, 90))
    ring = [(math.cos(i / 4 * TAU) * r, math.sin(i / 4 * TAU) * r) for i in range(4)]
    mk.hull(name, [(x, y, h * 0.08) for x, y in ring] + [(0, 0, h / 2), (0, 0, -h / 2)], col, grp, col_top=top, at=p, rot=rot, glow=rim)


def star4(name, grp, p, r, w, glow=None, col="gold", top="gold_lt", low=1.0, cross=0.62):
    """Étoile à quatre branches (plan XZ)."""
    x, y, z = p
    kw = {"glow": glow} if glow else {"col_top": top}
    mk.hull(name + "V", [(x, y, z + r), (x, y, z - r * low), (x - w, y, z), (x + w, y, z), (x, y - w * 0.9, z), (x, y + w * 0.9, z)], glow or col, grp, **kw)
    mk.hull(name + "H", [(x - r * cross, y, z), (x + r * cross, y, z), (x, y, z + w), (x, y, z - w), (x, y - w * 0.8, z), (x, y + w * 0.8, z)], glow or col, grp, **kw)


def ribbon(name, grp, pts, w, col, glow, sx=1, sub=3, thin=0.22):
    """Ruban : bande dorée et liseré lumineux de chaque côté."""
    P = mk.spline([flip(p, sx) for p in pts], sub)
    n = len(P) - 1
    verts, faces, cols, edges = [], [], [], ([], [])
    for i, p in enumerate(P):
        d = (P[min(i + 1, n)] - P[max(i - 1, 0)]).normalized()
        s = d.cross(Vector((0.25 * sx, -1, 0.35)).normalized()).normalized()
        k = d.cross(s)
        h = w * (0.25 + 0.75 * math.sin(math.pi * min(1, 0.12 + i / n)) ** 0.7) / 2
        for v in (s * h, k * h * thin, -s * h, -k * h * thin):
            verts.append(tuple(p + v))
        edges[0].append(tuple(p + s * h))
        edges[1].append(tuple(p - s * h))
    for i in range(n):
        c = mk.mix(col[0], col[1], i / n)
        for j in range(4):
            q = (j + 1) % 4
            faces.append([i * 4 + j, i * 4 + q, i * 4 + 4 + q, i * 4 + 4 + j])
            cols.append([mk.shade(c, rnd.uniform(0.88, 1.14))] * 4)
    faces += [[3, 2, 1, 0], [n * 4 + j for j in range(4)]]
    cols += [[mk.hexof(col[0])] * 4, [mk.hexof(col[1])] * 4]
    if mk.volume(verts, faces) < 0:
        faces, cols = [f[::-1] for f in faces], [c[::-1] for c in cols]
    mk.add(name, verts, faces, grp, cols=cols)
    for e, pts2 in enumerate(edges):
        mk.tube(f"{name}g{e}", pts2, [1] + [w * 0.09 + 1.2] * (len(pts2) - 2) + [0.8], glow, grp, sides=4, sub=1, smooth=False, glow=glow)


# ================================================================ TORSE
mk.hull("Core", [(x * k, y, z) for k in (-1, 1) for x, y, z in ((74, -50, 492), (84, -56, 420), (56, -40, 380), (72, 60, 490), (78, 64, 420), (50, 50, 384), (40, 0, 512))], "dark", T, col_top="dark_lt")
for i, (z, w) in enumerate(((372, 98), (346, 90), (320, 96), (296, 112))):  # taille en anneaux sombres
    mk.cbox(f"Waist{i}", (0, 0, z), (w, w * 0.82, 25), "dark", T, ch=7, col_top="dark_lt")
for _, sx in SIDES:
    for i, (x, y, z, w, d, h, r) in enumerate(((66, -58, 470, 60, 40, 62, 6), (92, -44, 440, 44, 66, 72, 0), (72, -60, 408, 48, 38, 48, -8), (98, 6, 476, 52, 96, 46, 4), (60, 66, 470, 74, 38, 66, 0), (78, 58, 412, 54, 42, 56, 0), (94, 14, 414, 34, 74, 50, 0), (44, -28, 500, 44, 60, 28, 0))):
        wk.rock(f"Ch{i}{sx}", T, (x * sx, y, z), (w, d, h), "bone", col_top="white", seed=2)
    blade(f"Pec{sx}", T, (98 * sx, -64, 500), (30 * sx, -92, 440), 34, (0, -1, 0.1), GOLD, thick=0.3)
    blade(f"Pec2{sx}", T, (88 * sx, -66, 412), (26 * sx, -84, 366), 30, (0, -1, 0.1), GOLD, thick=0.3)
    for i, (x, y, z, tx, ty, tz, w) in enumerate(((70, -20, 498, 96, -26, 548, 24), (100, 10, 490, 136, 20, 536, 26), (60, 50, 500, 84, 84, 552, 26))):  # col en éclats
        blade(f"Neck{sx}{i}", T, (x * sx, y, z), (tx * sx, ty, tz), w, (0, -1, 0.2), BONE, thick=0.4)
    for i, (x, y, z, s) in enumerate(((74, -34, 340, 52), (92, 10, 322, 58), (76, 48, 338, 50))):  # hanches
        wk.rock(f"Hip{sx}{i}", T, (x * sx, y, z), (s, s, s * 0.85), "bone", col_top="white", seed=5)


def sunstar(name, y, z, s, sg):
    """Cœur : soleil d'or, étoile blanche, pointe vers le bas."""
    F = ck.frame((0, y, z), (0, sg, 0))
    for i in range(8):
        a = i / 8 * TAU + TAU / 4
        ck.spoke(f"{name}S{i}", T, F, s * 0.2, s * (1.0 if i % 2 == 0 else 0.86), a, s * 0.62, 26, "gold_dk" if i % 2 else "gold", taper=0.05, top="gold_lt")
    ck.disc(f"{name}D", T, F, s * 0.62, 4, 18, 8, "gold", top="gold_lt")
    mk.hull(f"{name}P", [(-s * 0.55, y, z - s * 0.4), (s * 0.55, y, z - s * 0.4), (0, y + sg * 26, z - s * 0.5), (0, y + sg * 6, z - s * 2.05)], "gold_dk", T, col_top="gold_lt")
    mk.hull(f"{name}Q", [(-s * 0.26, y + sg * 14, z - s * 0.5), (s * 0.26, y + sg * 14, z - s * 0.5), (0, y + sg * 33, z - s * 0.5), (0, y + sg * 17, z - s * 1.6)], "sun", T, glow="sun")
    mk.hull(f"{name}G", [(0, y + sg * 16, z + s * 0.76), (0, y + sg * 16, z - s * 0.76), (-s * 0.72, y + sg * 16, z), (s * 0.72, y + sg * 16, z), (0, y + sg * 26, z)], "sun", T, glow="sun")
    star4(f"{name}W", T, (0, y + sg * 24, z), s * 0.62, s * 0.19, glow="star", cross=0.95)


sunstar("Heart", -84, 446, 62, -1)
sunstar("HeartB", 82, 450, 46, 1)

# ================================================================ TÊTE : visage d'os, heaume d'or, crête d'ailettes
mk.hull("NeckB", [(x, y, z) for x in (-34, 34) for y, z in ((-26, 490), (30, 490), (-30, 540), (34, 540))], "dark", H, col_top="shade")
mk.hull("Skull", [(x * k, y, z) for k in (-1, 1) for x, y, z in ((62, -30, 640), (70, 20, 620), (60, -44, 560), (52, 60, 560), (40, 70, 650), (34, 10, 690), (28, -50, 672), (52, 30, 530))], "bone", H, col_top="white")
mk.hull("Mask", [(x * k, y, z) for k in (-1, 1) for x, y, z in ((56, -52, 588), (52, -58, 548), (30, -72, 526), (8, -84, 510), (10, -92, 556), (50, -20, 530), (46, -60, 600))], "bone", H, col_top="white")
for _, sx in SIDES:
    mk.hull(f"Socket{sx}", [(x * sx, y, z) for x, y, z in ((8, -92, 584), (60, -60, 588), (62, -54, 552), (22, -86, 546), (30, -60, 570))], "dark", H)
    mk.hull(f"Eye{sx}", [(x * sx, y, z) for x, y, z in ((18, -93, 572), (54, -70, 578), (54, -67, 562), (26, -89, 555), (38, -76, 566))], "aqua", H, glow="aqua")
    # sourcils d'or qui se rejoignent en bec
    mk.hull(f"Brow{sx}", [(x * sx, y, z) for x, y, z in ((0, -100, 540), (0, -98, 604), (16, -98, 582), (68, -62, 592), (72, -56, 618), (30, -84, 622), (0, -86, 624), (40, -60, 606))], "gold", H, col_top="gold_lt")
    mk.hull(f"Helm{sx}", [(x * sx, y, z) for x, y, z in ((0, -90, 618), (30, -84, 616), (72, -52, 612), (66, -40, 650), (28, -66, 684), (0, -72, 690), (40, -20, 670))], "gold_dk", H, col_top="gold")
    # ailettes d'os
    for i, (a, b, w) in enumerate((((52, -34, 612), (138, 18, 700), 58), ((60, -14, 590), (150, 50, 650), 50), ((58, 10, 566), (126, 74, 588), 44), ((54, -20, 548), (92, 20, 530), 34), ((44, 30, 640), (96, 110, 720), 54), ((40, 50, 610), (84, 150, 660), 50), ((36, 60, 576), (66, 146, 594), 46))):
        blade(f"Fin{sx}{i}", H, flip(a, sx), flip(b, sx), w, (0.3 * sx, -1, 0.1), BONE if i % 3 else ((0, "bone"), (0.5, "white"), (1, "white")), thick=0.22)
    # couronne
    for i, (a, b, w) in enumerate((((44, -58, 640), (80, -34, 736), 40), ((60, -36, 634), (112, 0, 700), 34), ((24, -72, 656), (40, -52, 716), 28))):
        blade(f"Crown{sx}{i}", H, flip(a, sx), flip(b, sx), w, (0, -1, 0.1), GOLD, thick=0.4)
blade("CrownC", H, (0, -78, 660), (0, -60, 740), 46, (0, -1, 0.1), GOLD, thick=0.4)
blade("CrownB", H, (0, 30, 670), (0, 100, 744), 50, (1, 0, 0), BONE, thick=0.4)
mk.hull("Jewel", [(0, -92, 684), (0, -104, 618), (-19, -92, 652), (19, -92, 652), (0, -112, 652), (0, -80, 650)], "teal", H, col_top="mint")
mk.hull("JewelG", [(0, -106, 670), (0, -110, 634), (-8, -106, 652), (8, -106, 652), (0, -117, 652)], "aqua", H, glow="aqua")
# arc d'or derrière la nuque
band("Nape", H, lambda a: (186 * math.cos(a), 24 + 122 * math.sin(a), 604 - 34 * math.sin(a)), 0.0, math.pi, 14, 20, 20, stud=4)

# ================================================================ AURÉOLES : tournent autour de l'axe vertical
band("HaloA", A, lambda a: (222 * math.cos(a), 222 * math.sin(a), 744 + 10 * math.sin(a)), 0, TAU, 30, 26, 26, stud=5)
band("HaloB", A, lambda a: (160 * math.cos(a), 160 * math.sin(a), 764 - 8 * math.sin(a)), 0, TAU, 24, 18, 20, stud=0)
for i in range(10):
    a = i / 10 * TAU
    d = Vector((math.cos(a), math.sin(a), 0))
    p = d * 226 + Vector((0, 0, 748 + 10 * math.sin(a)))
    mk.spike(f"HaloS{i}", tuple(p), tuple(d * 0.8 + Vector((0, 0, 0.7))), 44 if i % 2 else 62, 20, "gold", "gold_lt", A)
F0 = ck.frame((0, 0, 772), (0, 0, 1), up=(0, 1, 0))
ck.hoop("HaloG", A, F0, 122, 5, 5, 28, "sun", glow="sun")
ck.hoop("HaloH", A, ck.frame((0, 0, 842), (0, 0, 1), up=(0, 1, 0)), 226, 6, 6, 36, "sun", glow="sun")
for i in range(4):
    a = i / 4 * TAU
    star4(f"HaloT{i}", A, (228 * math.cos(a), 228 * math.sin(a), 842), 42, 14, cross=0.8)
for i in range(4):
    a = (i + 0.5) / 4 * TAU
    gem(f"HaloC{i}", A, (238 * math.cos(a), 238 * math.sin(a), 796), 18, 54, "teal", "teal_lt")
mk.hull("Spire", [(0, 0, 905), (0, 0, 784)] + [(27 * math.cos(q / 4 * TAU), 27 * math.sin(q / 4 * TAU), 832) for q in range(4)], "gold", A, col_top="gold_lt")
for i in range(4):
    a = (i + 0.5) / 4 * TAU
    mk.spike(f"SpireS{i}", (0, 0, 822), (math.cos(a), math.sin(a), 0.1), 50, 18, "gold", "gold_lt", A)

# ================================================================ BRAS
for key, sx in SIDES:
    G = f"Arm{key}_Grp"
    for i, (x, y, z, a, b, c) in enumerate(((128, -16, 458, 66, 74, 56), (150, -24, 432, 54, 60, 50))):
        wk.rock(f"Sh{key}{i}", G, (x * sx, y, z), (a, b, c), "bone", col_top="white", seed=3)
    blade(f"ShB{key}", G, (112 * sx, -44, 474), (188 * sx, -40, 440), 50, (0.3 * sx, -1, 0.4), BONEG, thick=0.3)
    E, W = (206, -44, 398), (268, -132, 414)
    beam(f"Up{key}", G, flip((146, -20, 436), sx), flip(E, sx), 32, 32, "dark", "dark_lt")
    wk.rock(f"Elb{key}", G, flip(E, sx), (46, 46, 42), "bone", col_top="white")
    blade(f"ElbS{key}", G, flip(E, sx), (266 * sx, 6, 396), 34, (0, -1, 0.2), GOLD, thick=0.4)
    beam(f"Fore{key}", G, flip(E, sx), flip((254, -112, 410), sx), 46, 42, "bone", "white")
    blade(f"ForeP{key}", G, flip((206, -70, 426), sx), flip((286, -128, 446), sx), 40, (0, -0.4, 1), BONEG, thick=0.3)
    gem(f"ForeG{key}", G, (238 * sx, -92, 440), 14, 46, "teal", "mint", spin=(60, 0, 35 * sx))
    beam(f"Cuff{key}", G, flip((244, -98, 408), sx), flip((258, -118, 412), sx), 58, 54, "gold", "gold_lt")
    mk.cbox(f"Hand{key}", flip((272, -138, 416), sx), (40, 40, 22), "shade", G, rot=(0, 0, -34 * sx), ch=6, col_top="white")
    for i in range(4):
        x, y = 268 + 13 * i, -160 + 8 * i
        beam(f"Fi{key}{i}", G, flip((x, y, 420), sx), flip((x + 13, y - 26, 432), sx), 10, 10, "shade", "white")
        mk.spike(f"Fj{key}{i}", flip((x + 12, y - 24, 431), sx), (0.35 * sx, -0.5, 0.8), 28, 10, "bone", "white", G)
    gem(f"Palm{key}", G, flip((278, -148, 446), sx), 12, 30, "aqua", rim="aqua")

# ================================================================ JAMBES : os et genouillères, pieds d'or en pointe
for key, sx in SIDES:
    G = f"LegF{key}_Grp"
    beam(f"Th{key}", G, (52 * sx, -4, 306), (66 * sx, -16, 206), 48, 48, "dark", "dark_lt")
    wk.rock(f"ThP{key}", G, (62 * sx, -26, 250), (50, 34, 80), "bone", col_top="white")
    wk.rock(f"Kn{key}", G, (68 * sx, -34, 196), (42, 40, 44), "white", col_top="white")
    beam(f"Shin{key}", G, (68 * sx, -16, 196), (76 * sx, 4, 104), 36, 36, "shade", "white")
    blade(f"ShinB{key}", G, (68 * sx, -34, 190), (78 * sx, -12, 96), 38, (0, -1, 0), BONEG, thick=0.35)
    for i, (dx, dy, w) in enumerate(((0, 0, 40), (-14, 8, 26), (14, 8, 26))):
        blade(f"Foot{key}{i}", G, ((77 + dx) * sx, 4 + dy, 118), ((80 + 1.6 * dx) * sx, -18 + dy, 20 + 14 * (i > 0)), w, (0, -1, 0.1), GOLD, thick=0.5)

# ================================================================ PAGNE : chevrons, lamelles, plumes de hanche
rows = ((352, 40), (298, 46), (244, 44), (190, 38), (136, 31), (86, 23))
for i, (z, w) in enumerate(rows):
    y = -70 - 5 * math.sin(i / 5 * math.pi)
    col = (("teal", "teal_lt"), ("gold_dk", "gold_lt"), ("teal", "mint"), ("bone", "white"), ("teal_dk", "teal_lt"), ("teal", "mint"))[i]
    low = z - 96 if i < 5 else 4
    mk.hull(f"Tab{i}", [(-w, y + 2 * i, z), (w, y + 2 * i, z), (0, y - 14 + 2 * i, z + 6), (-w, y + 8 + 2 * i, z - 42), (w, y + 8 + 2 * i, z - 42), (0, y - 6 + 2 * i, low), (-w, y + 20, z), (w, y + 20, z), (0, y + 22, low + 8)], col[0], S, col_top=col[1])
    if i < 5:
        for _, sx in SIDES:
            mk.tube(f"TabG{i}{sx}", [(w * sx, y + 1 + 2 * i, z - 34), (w * sx, y + 3 + 2 * i, z - 44), (0, y - 10 + 2 * i, low - 1)], [2, 5, 4], "gold", S, sides=4, sub=1, smooth=False, col2="gold_lt")
star4("TabStar", S, (0, -92, 350), 44, 18, col="teal", top="mint", cross=0.5)
mk.hull("TabGl", [(0, -112, 372), (0, -112, 326), (-9, -108, 350), (9, -108, 350), (0, -114, 350)], "aqua", S, glow="aqua")
for _, sx in SIDES:
    for i, (x, z1, w, st) in enumerate(((52, 96, 26, TEAL), (74, 132, 28, BONE), (96, 104, 24, LIGHT))):
        blade(f"Lam{sx}{i}", S, (x * 0.8 * sx, -56 + 8 * i, 344), (x * 1.15 * sx, -76 + 12 * i, z1), w, (0.1 * sx, -1, 0), st, thick=0.2)
    # (départ, pointe, largeur, teinte, bord lumineux)
    for i, (a, b, w, st, rim) in enumerate((((64, -44, 356), (150, -86, 196), 56, BONEG, None), ((78, -30, 352), (210, -70, 178), 58, BONEG, None), ((86, -20, 340), (176, -56, 66), 44, SUN, "sun"), ((92, 0, 346), (262, -30, 146), 50, GOLD, None), ((90, 10, 336), (232, -20, 60), 44, TEAL, "aqua"),
                                            ((88, 30, 344), (300, 40, 116), 52, SUN, "sun"), ((80, 50, 340), (220, 90, 50), 50, GOLD, None), ((60, 66, 344), (150, 150, 44), 52, TEAL, "aqua"), ((36, 74, 350), (70, 190, 40), 54, BONEG, None), ((92, 30, 356), (250, 70, 240), 54, BONE, None), ((24, 78, 352), (24, 150, 90), 50, TEAL, None))):
        blade(f"Hf{sx}{i}", S, flip(a, sx), flip(b, sx), w, (0.5 * sx, -1 if a[1] < 40 else 1, 0.1), st, thick=0.2, rim=rim, fleck=0.12)

# ================================================================ AILES : bras d'os, trois rangs de plumes
K = 0.9  # envergure ramenée à 90 % de la planche, pour les socles
for key, sx in SIDES:
    G = f"Wing{key}_Grp"

    def P(p):
        return (p[0] * (K if p[0] > 240 else 1) * sx, p[1], p[2])

    bone = [Vector(P(p)) for p in ((104, 40, 474), (170, 60, 452), (226, 80, 476), (246, 92, 560), (300, 120, 650), (400, 168, 740), (520, 226, 812))]
    for i, (p, q) in enumerate(zip(bone, bone[1:])):  # os principal
        w = 62 - 6.5 * i
        beam(f"Bo{key}{i}", G, p, q, w, w, "shade", "white", over=1.16)
    for i in range(1, len(bone) - 1):  # plaques en écailles
        p, q = bone[i], bone[i + 1]
        n = Vector((-(q - p).z * sx, 0, (q - p).x * sx)).normalized()
        blade(f"Pl{key}{i}", G, p + n * 10 + Vector((0, -22, 0)), q.lerp(q + (q - p), 0.35) + n * 26 + Vector((0, -6, 0)), 62 - 5 * i, (0.2 * sx, -1, 0.1), ((0, "bone"), (0.5, "white"), (1, "white")), thick=0.26)
        blade(f"Pg{key}{i}", G, p - n * 16 + Vector((0, -26, 0)), q.lerp(q + (q - p), 0.2) - n * 20 + Vector((0, -10, 0)), 34 - 2 * i, (0.2 * sx, -1, 0.1), GOLD, thick=0.35)
    blade(f"Lead{key}", G, P((440, 180, 764)), P((640, 290, 872)), 60, (0.25 * sx, -1, 0.1), ((0, "bone"), (0.5, "white"), (1, "teal_lt")), thick=0.2, rim="star")
    far = (  # grandes rémiges
        ((330, 150, 660), (822, 400, 880), 96, SUN, "sun"),
        ((330, 160, 650), (626, 300, 850), 84, TEAL, "aqua"),
        ((310, 140, 620), (786, 420, 728), 104, LIGHT, "star"),
        ((300, 160, 600), (700, 350, 700), 92, TEAL, None),
        ((290, 130, 575), (690, 400, 604), 98, TEAL, "aqua"),
        ((280, 150, 550), (720, 440, 520), 96, LIGHT, "star"),
        ((270, 130, 530), (640, 400, 440), 98, LIGHT, "sun"),
        ((256, 150, 510), (622, 380, 350), 92, TEAL, "aqua"),
        ((240, 130, 490), (540, 350, 282), 88, SUN, "sun"),
        ((222, 140, 475), (450, 330, 232), 82, TEAL, None),
        ((200, 120, 465), (356, 290, 214), 76, GOLD, None),
    )
    for i, (a, b, w, st, rim) in enumerate(far):
        blade(f"F{key}{i:02d}", G, P(a), P(b), w, (0.3 * sx, -1, 0.1), st, thick=0.1, droop=-0.03, rim=rim, fleck=0.1)
    mid = (  # couvertures, devant
        ((290, 96, 640), (560, 210, 770), 66, DEEP), ((280, 90, 610), (590, 220, 690), 68, TEAL), ((270, 84, 580), (560, 220, 612), 66, LIGHT), ((262, 84, 555), (560, 230, 545), 64, TEAL),
        ((250, 80, 530), (510, 220, 478), 62, LIGHT), ((236, 80, 510), (470, 210, 412), 60, DEEP), ((220, 80, 490), (404, 200, 356), 58, TEAL), ((196, 74, 474), (320, 180, 318), 54, LIGHT), ((172, 70, 462), (252, 160, 306), 50, DEEP),
    )
    for i, (a, b, w, st) in enumerate(mid):
        blade(f"M{key}{i:02d}", G, P(a), P(b), w, (0.3 * sx, -1, 0.1), st, thick=0.14, fleck=0.16, rim="aqua" if i in (1, 3) else None)
    near = (  # petites couvertures d'os et d'or, devant l'os
        ((262, 60, 590), (420, 110, 640), 54, GOLD), ((250, 50, 566), (400, 100, 588), 56, BONEG), ((244, 46, 540), (392, 96, 536), 54, GOLD), ((236, 40, 514), (366, 90, 482), 54, BONEG),
        ((214, 34, 494), (324, 80, 436), 50, GOLD), ((190, 30, 478), (272, 70, 402), 48, BONEG), ((160, 30, 468), (214, 60, 392), 44, GOLD), ((226, 40, 560), (300, 60, 640), 46, BONE),
    )
    for i, (a, b, w, st) in enumerate(near):
        blade(f"N{key}{i:02d}", G, P(a), P(b), w, (0.3 * sx, -1, 0.1), st, thick=0.24)
    # chaînette et losange au bout de l'aile
    for i, (x, y, z) in enumerate(((600, 330, 500), (650, 350, 536), (700, 368, 580))):
        gem(f"Ch{key}{i}", G, P((x, y, z)), 13, 58, "gold_dk", "gold_lt", spin=(10, 40 * sx, 0))
    gem(f"ChE{key}", G, P((744, 384, 632)), 24, 74, "teal", "mint", spin=(10, 30 * sx, 0))

    # ------------------------------------------------------------ BAS : plumes, grand anneau, ruban en boucle
    G = f"Low{key}_Grp"
    for i, (a, b, w, st, rim) in enumerate((((100, 70, 396), (420, 250, 250), 70, TEAL, "aqua"), ((96, 74, 386), (352, 240, 176), 72, SUN, "sun"), ((90, 78, 376), (262, 230, 128), 66, GOLD, None), ((104, 60, 402), (380, 200, 330), 60, DEEP, None), ((80, 80, 370), (190, 230, 104), 60, LIGHT, "star"))):
        blade(f"L{key}{i}", G, P(a), P(b), w, (0.3 * sx, -1, 0.1), st, thick=0.14, rim=rim, fleck=0.12)
    cx, cy, cz, r = 560 * K, 170, 430, 158
    band(f"Ri{key}", G, lambda a: ((cx + r * math.cos(a)) * sx, cy + r * math.sin(a), cz + 16 * math.sin(a)), -2.2, 2.7, 22, 22, 24, stud=5)
    mk.cbox(f"RiC{key}", ((cx + r) * sx * 0.97, cy - 30, cz - 44), (5, 5, 50), "gold_dk", G, ch=0)
    gem(f"RiG{key}", G, ((cx + r) * sx * 0.97, cy - 30, cz - 100), 24, 80, "teal_dk", "teal_lt", spin=(0, 0, 20))
    mk.cbox(f"RiH{key}", ((cx + r) * sx * 0.97, cy - 30, cz - 94), (26, 38, 20), "gold", G, ch=4, col_top="gold_lt")
    ribbon(f"Rb{key}", G, ((86, 20, 330), (220, -40, 270), (400, -60, 232), (560, 10, 214), (612, 120, 176), (520, 200, 134), (380, 170, 122), (270, 110, 176), (180, 84, 262), (110, 80, 330)), 46, ("gold", "pale"), "sun", sx)
    star4(f"RbS{key}", G, (408 * sx, 178, 116), 50, 19, cross=0.75)

# ================================================================ TRAÎNE : rubans qui flottent derrière
for key, sx in SIDES:
    ribbon(f"Ta{key}", Q, ((40, 70, 340), (74, 200, 300), (70, 360, 200), (110, 520, 96), (150, 680, 90), (170, 800, 190), (140, 830, 290)), 60, ("gold", "pale"), "sun", sx, thin=0.3)
    ribbon(f"Tb{key}", Q, ((56, 66, 320), (130, 190, 240), (170, 340, 130), (180, 480, 60), (230, 620, 70), (270, 720, 150)), 50, ("gold_dk", "gold_lt"), "sun", sx, thin=0.3)
    ribbon(f"Tc{key}", Q, ((20, 74, 330), (30, 240, 250), (44, 420, 150), (40, 600, 130), (60, 760, 200), (50, 860, 320), (30, 850, 400)), 46, ("teal", "mint"), "aqua", sx, thin=0.3)
    for i, (a, b, w, st) in enumerate((((40, 90, 320), (120, 420, 176), 66, TEAL), ((30, 92, 310), (60, 470, 110), 64, SUN), ((60, 84, 300), (190, 340, 90), 60, GOLD))):
        blade(f"Tf{key}{i}", Q, flip(a, sx), flip(b, sx), w, (0.2 * sx, -0.3, 1), st, thick=0.14, rim="aqua" if i == 0 else None, fleck=0.1)
star4("TailS", Q, (0, 560, 130), 54, 20, cross=0.8)

# ================================================================ ORBITE : joyaux, cubes évidés, étoiles, éclats
for i in range(22):
    a = (i + rnd.uniform(0.15, 0.85)) / 22 * TAU
    r = rnd.uniform(400, 500)
    p = (r * math.cos(a), 40 + r * 0.92 * math.sin(a), rnd.uniform(60, 330) if i % 3 else rnd.uniform(560, 760))
    if i % 5 == 0:  # cube évidé : cadre turquoise, cœur lumineux
        s, rot = 46, tuple(rnd.uniform(-30, 30) for _ in range(3))
        F = ck.frame(p, (math.cos(a + 0.5), math.sin(a + 0.5), 0.2))
        ck.hoop(f"Cu{i}", O, F, s * 0.62, s * 0.2, s * 0.32, 4, "teal", a0=TAU / 8, a1=TAU / 8 + TAU)
        mk.cbox(f"CuG{i}", p, (s * 0.36,) * 3, "aqua", O, rot=rot, ch=2, glow="aqua")
    elif i % 5 == 2:
        star4(f"OS{i}", O, p, 34, 12, cross=0.7)
    else:
        h = rnd.uniform(52, 84)
        gem(f"OG{i}", O, p, h * 0.27, h, "teal" if i % 2 else "teal_dk", "mint" if i % 2 else "teal_lt")
for i in range(14):
    a, r, s = rnd.uniform(0, TAU), rnd.uniform(380, 480), rnd.uniform(9, 16)
    mk.cbox(f"Mo{i}", (r * math.cos(a), 40 + r * math.sin(a), rnd.uniform(60, 760)), (s, s, s), "star", O, rot=(rnd.uniform(0, 90),) * 3, ch=0, glow="star" if i % 2 else "sun")
for i in range(3):  # filets de lumière
    b, z = i / 3 * TAU + 0.6, (130, 250, 640)[i]
    mk.tube(f"Fil{i}", [(450 * math.cos(b + q * 1.5), 40 + 430 * math.sin(b + q * 1.5), z + 34 * math.sin(q * 5)) for q in (j / 14 for j in range(15))], [0.8 + 3.4 * math.sin(math.pi * j / 14) for j in range(15)], "sun", O, sides=4, sub=1, smooth=False, glow="sun")

wk.run(OUT, "mirage_seraph.blend", RENDER, ANIM, H, None,
       wings=(("WingL_Grp", -11), ("WingR_Grp", 11)),
       sway=(("ArmL_Grp", 6, 0, 1), ("ArmR_Grp", -6, 0, 1), ("LowL_Grp", 5, 1, 1), ("LowR_Grp", -5, 1, 1), ("Tail_Grp", 6, 0, 1), ("HangF_Grp", 4, 0, 1)),
       spin=(O,), glow="star", fx="sun")
