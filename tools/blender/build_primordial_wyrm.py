"""Primordial-Wyrm (Secret) : dragon de la forêt primordiale, écailles bleu nuit, ventre vert à chevrons, racines et ramure
en escalier, ailes de canopée festonnées, champignons turquoise lumineux, longue queue articulée ; au plus près de la planche.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_primordial_wyrm.py -- --out assets\\monsters\\primordial_wyrm [--norender] [--noanim]
Coordonnées en pixels de la planche (mesh_kit) ; exporté en maillages par export_monster_mesh.py.
Animations (48 images chacune) : Move (vol sinueux et ondulant), Idle (ondulation en S, ailes qui s'étirent, runes
en orbite), Hook (s'enroule en spirale, battements massifs, bourrasque de feuilles), Attack (rugit vers le ciel,
ailes déployées, coup de queue et onde de choc de sève).
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
from mathutils import Vector  # noqa: E402
from voxel_kit import box, k, km  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/primordial_wyrm")

HEX = {
    "body": "302f58", "body_dk": "211f40", "body_lt": "3f3f70", "ink": "14132a",
    "belly": "6fae78", "belly_lt": "93cc92", "belly_dk": "3f7a58",
    "teal": "237f70", "teal_dk": "175a55", "teal_lt": "45c39b", "leaf_lt": "8ed873",
    "root": "6a4138", "root_dk": "4d2f2b", "root_lt": "835448", "twig": "c08f4c",
    "claw": "d3ab7e", "tooth": "a5e88e", "stem": "9a7048",
    "wing_in": "1c6f68", "wing": "2f9a68", "wing_lt": "62bd60", "wing_edge": "b9d968",
    "fx_leaf": "6ab84a", "moss_lt": "5ea24a",
}
GLOW = {
    "eye": ("40f0c0", 3.0),
    "mush": ("3fdcb0", 1.6),
    "fx_rune": ("60ffc0", 2.4),
    "fx_sap": ("9aff6a", 2.4),
}
mk.setup("PrimordialWyrm", HEX, GLOW, px_height=985, height=9.15, texel=0.13, seed=61)
rnd = random.Random(17)


def side(px, py):
    """Point relevé sur la vue « full side » de la planche -> (y, z)."""
    return (px - 600) * 0.95, (900 - py) * 1.09


mk.group("Torso_Grp", (0, 30, 215))
mk.group("Head_Grp", (0, -255, 430))
mk.group("WingL_Grp", (115, -120, 390))
mk.group("WingR_Grp", (-115, -120, 390))
mk.group("Legs_Grp", (0, 0, 150))
TAIL = [(0, 170, 250), (0, 250, 160), (15, 340, 100), (75, 430, 84), (165, 505, 112), (245, 560, 195), (320, 610, 275)]
for i in range(len(TAIL) - 1):
    mk.group(f"Tail{i}_Grp", TAIL[i], f"Tail{i - 1}_Grp" if i else None)


def mushroom(name, p, s, grp, stem=1.0):
    x, y, z = p
    mk.cbox(name + "Stem", (x, y, z + s * 0.4 * stem), (s * 0.3, s * 0.3, s * 0.85 * stem), "stem", grp, ch=0, col_top="twig")
    z += s * 0.75 * stem
    mk.cbox(name + "Cap", (x, y, z + s * 0.2), (s, s, s * 0.42), "mush", grp, ch=s * 0.1, taper=(0.72, 0.72), glow="mush")
    mk.cbox(name + "Top", (x, y, z + s * 0.48), (s * 0.55, s * 0.55, s * 0.26), "mush", grp, ch=s * 0.07, taper=(0.6, 0.6), glow="mush")


def sprig(name, p, s, grp, sym=False):
    """Petite touffe de feuilles carrées au bout d'une branche."""
    x, y, z = p
    mk.cbox(name + "A", (x, y, z), (s, s * 0.8, s * 0.55), "teal_lt", grp, rot=(0, -18, 20), ch=0, col_top="leaf_lt", sym=sym)
    mk.cbox(name + "B", (x - s * 0.35, y - s * 0.1, z - s * 0.4), (s * 0.45, s * 0.45, s * 0.5), "twig", grp, ch=0, sym=sym)


def frond(name, p, d, n, length, width, grp, sym=False, lt=0.0):
    mk.leaf(name, p, d, n, length, width, mk.mix("teal_dk", "teal", 0.5 + lt), mk.mix("teal_lt", "leaf_lt", lt), grp, thick=0.22,
            col_mid=mk.mix("teal", "teal_lt", 0.3 + lt), sym=sym)


def dorsal(i, p, d, s, grp):
    """Crête : lame verte dressée, pointe claire, et barrettes en croix (vue de dos de la planche)."""
    p, d = Vector(p), Vector(d).normalized()
    mk.leaf(f"Crest{i}", tuple(p - d * 8), tuple(d), (1, 0, 0), s, s * 0.62, "teal", "teal_lt" if i % 2 else "leaf_lt", grp, thick=0.42,
            col_mid="teal_lt")
    mk.cbox(f"CrestBar{i}", tuple(p + Vector((0, 0, 5))), (s * 1.05, s * 0.36, s * 0.22), "teal", grp, ch=3, col_top="teal_lt")
    mk.cbox(f"CrestBar2{i}", tuple(p + Vector((0, s * 0.3, 2))), (s * 0.7, s * 0.3, s * 0.2), "teal_dk", grp, ch=3, col_top="teal")


# ---------------- CORPS ----------------
G = "Torso_Grp"
#        y, bas, haut, demi-largeur
PROF = ((-392, 250, 430, 62), (-368, 165, 480, 96), (-300, 118, 505, 122), (-200, 122, 455, 130), (-90, 150, 380, 122), (30, 155, 352, 118),
        (130, 150, 338, 114), (200, 160, 305, 92), (235, 185, 270, 60))
rings = []
for y, lo, hi, w in PROF:
    ring_ = []
    for j in range(12):
        a_ = (j + 0.5) / 12 * math.tau
        c, s_ = math.cos(a_), math.sin(a_)
        n = (abs(c) ** 3 + abs(s_) ** 3) ** (-1 / 3)
        ring_.append((c * n * w, y, (lo + hi) / 2 + s_ * n * (hi - lo) / 2))
    rings.append(ring_)
body = mk.loft("Body", rings, lambda i, j: mk.mix("body_dk", "body", min(1, max(0, math.sin((j + 0.5) / 12 * math.tau) + 0.6))), G, facet=0.14)
hit = mk.surface(body)
for i in range(30):  # écailles-blocs des flancs
    sg = 1 if i % 2 else -1
    y, z = rnd.uniform(-330, 190), rnd.uniform(190, 430)
    p, n = hit((600 * sg, y, z), (-sg, 0, 0))
    if p is None:
        continue
    mk.cbox(f"Scale{i}", tuple(p), (16, rnd.uniform(44, 84), rnd.uniform(34, 60)), rnd.choice(("body", "body_lt", "body_dk")), G,
            rot=(0, -math.degrees(math.asin(max(-1, min(1, n.z)))) * sg, 0), ch=5)

# ventre : plaques en chevron le long du poitrail, joints bruns
CURVE = mk.spline([(0, *side(*q)) for q in ((262, 432), (212, 520), (186, 600), (188, 670), (228, 738), (300, 778), (400, 772), (520, 762), (600, 760))], 6)
LEN = [0.0]
for u_, v_ in zip(CURVE, CURVE[1:]):
    LEN.append(LEN[-1] + (v_ - u_).length)


def at(d):
    for i in range(len(CURVE) - 1):
        if LEN[i + 1] >= d:
            t = (d - LEN[i]) / (LEN[i + 1] - LEN[i])
            return CURVE[i].lerp(CURVE[i + 1], t), (CURVE[i + 1] - CURVE[i]).normalized()
    return CURVE[-1], (CURVE[-1] - CURVE[-2]).normalized()


NP = 17
STEP = LEN[-1] / NP
for i in range(NP):
    p, t = at((i + 0.35) * STEP)
    n = Vector((0, t.z, -t.y))  # vers l'extérieur (devant, puis dessous)
    w = 70 - 10 * max(0, (4 - i) / 4)
    push = 16 * max(0, (5 - i) / 5)  # gorge : les plaques passent devant le cou
    g = "Head_Grp" if i < 2 else G
    lit = 1 - 0.45 * max(0, (i - 6) / 8)
    for sg in (1, -1):
        for kind, a0, a1, h0, h1, col in (("Plate", -0.52, 0.24, -30, 16, "belly_lt"), ("Seam", 0.18, 0.56, -30, 9, "root" if i % 2 else "belly_dk")):
            P = []
            for x, dip in ((0, 24), (w * 1.04, -14)):
                for e in (a0, a1):
                    for h in (h0, h1 + push - (5 if x else 0) - (6 if e == a0 else 0)):
                        P.append(tuple(p + Vector((x * sg, 0, 0)) + t * (e * STEP + dip) + n * h))
            mk.hull(f"{kind}{i}{'L' if sg > 0 else 'R'}", P, mk.shade(col, lit * 0.86), g, col_top=mk.shade(col, lit))

# racines qui courent sur les flancs (relevées sur la vue de profil)
ROOTS = [[(330, 440), (268, 500), (238, 560), (228, 640), (262, 690)], [(392, 440), (372, 500), (302, 545), (300, 590), (330, 640)],
         [(430, 600), (470, 640), (540, 640), (600, 610), (640, 590)], [(300, 690), (360, 700), (420, 660), (450, 610)]]
for sg, ax in ((1, "x+"), (-1, "x-")):
    for i, pts in enumerate(ROOTS):
        P = mk.on(hit, [(0, *side(*q)) for q in pts], ax, out=8, steps=2)
        if len(P) > 2:
            mk.tube(f"Root{ax[1]}{i}", P, [11, 15, 15, 11], "root", G, sides=5, sub=1, col2="root_lt", smooth=False)
            for q in range(1, len(P), 3):
                frond(f"RootLeaf{ax[1]}{i}{q}", P[q], (0.5 * sg, rnd.uniform(-0.6, 0.6), 0.7), (sg, 0, 0.2), 48, 36, G, lt=rnd.uniform(0, 0.3))
# feuillage du poitrail et de l'épaule
for i, (px, py) in enumerate(((290, 560), (330, 545), (372, 520), (262, 610), (440, 490), (410, 520), (300, 600), (350, 500), (560, 640), (620, 610))):
    y, z = side(px, py)
    for sg in (1, -1):
        p, n = hit((600 * sg, y, z), (-sg, 0, 0))
        if p is not None:
            frond(f"Flank{i}{sg}", tuple(p + n * 3), (0.5 * sg, 0.5 + 0.2 * (i % 3), -0.3 + 0.5 * (i % 2)), n, 62, 46, G, lt=0.12 * (i % 3))
# crête dorsale du dos
for i, (y, s_) in enumerate(((-215, 84), (-155, 84), (-95, 82), (-35, 80), (25, 78), (85, 78), (145, 74))):
    p, n = hit((0, y, 700), (0, 0, -1))
    dorsal(i, tuple(p), (0, 0.75, 0.75), s_, G)
for i, (x, y, z, s_) in enumerate(((88, -40, 360, 34), (-84, 60, 350, 32), (96, 120, 318, 38), (-96, -120, 390, 36))):
    mushroom(f"BodyMush{i}", (x, y, z), s_, G)
# champignons qui flottent autour du dragon
for i, (x, y, z, s_) in enumerate(((345, -250, 725, 56), (-345, -250, 725, 56), (270, -330, 215, 54), (-270, -330, 215, 54), (340, -290, 245, 42),
                                   (-340, -290, 245, 42), (430, 330, 235, 48), (-430, 330, 215, 48), (60, -470, 380, 46), (-250, 420, 330, 34))):
    mushroom(f"FloatMush{i}", (x, y, z), s_, G)

# ---------------- COU ET TÊTE ----------------
G = "Head_Grp"
NECK = [(0, -235, 415), (0, -300, 500), (0, -355, 580), (0, -385, 640)]
neck_rings = []
for (x, y, z), (hw, hd) in zip(NECK, ((118, 108), (108, 92), (96, 78), (84, 66))):
    d = Vector((0, -0.5, 0.86))
    f = Vector((0, 0.86, 0.5))
    ring_ = []
    for j in range(10):
        a_ = (j + 0.5) / 10 * math.tau
        c, s_ = math.cos(a_), math.sin(a_)
        n = (abs(c) ** 3 + abs(s_) ** 3) ** (-1 / 3)
        ring_.append(tuple(Vector((x, y, z)) + Vector((c * n * hw, 0, 0)) + f * s_ * n * hd))
    neck_rings.append(ring_)
neck = mk.loft("Neck", neck_rings, lambda i, j: "body" if j % 2 else "body_dk", G, facet=0.14)
nhit = mk.surface(neck)
for sg, ax in ((1, "x+"), (-1, "x-")):
    for i, pts in enumerate(([(330, 335), (372, 380), (376, 440), (345, 480)], [(300, 380), (322, 430), (300, 470)])):
        P = mk.on(nhit, [(0, *side(*q)) for q in pts], ax, out=8, steps=2)
        if len(P) > 1:
            mk.tube(f"NeckRoot{ax[1]}{i}", P, [12, 15, 12], "root", G, sides=5, sub=1, col2="root_lt", smooth=False)
# crâne : boîte large, front en gradins, museau carré
mk.hull("Skull", [(sx * x, y, z) for sx in (1, -1) for x, y, z in (
    (104, -385, 672), (110, -360, 600), (96, -365, 560), (92, -462, 662), (100, -470, 612), (88, -474, 572), (62, -470, 690), (76, -375, 704))],
    "body_dk", G, col_top="body")
mk.cbox("Cheek", (100, -412, 598), (34, 100, 74), "body", G, ch=9, sym=True, col_top="body_lt")
mk.hull("Snout", [(sx * x, y, z) for sx in (1, -1) for x, y, z in (
    (44, -548, 612), (46, -550, 566), (40, -548, 556), (58, -455, 634), (66, -455, 560))], "body", G, col_top="body_lt")
mk.cbox("SnoutTop", (0, -508, 622), (62, 70, 14), "body_lt", G, rot=(12, 0, 0), ch=4)
mk.cbox("Nostril", (24, -550, 592), (15, 6, 11), "ink", G, ch=0, sym=True)
# arcade en aile : du museau jusqu'aux tempes
mk.hull("Brow", [(10, -478, 640), (12, -490, 664), (14, -440, 684), (112, -474, 702), (120, -440, 714), (118, -400, 700), (116, -470, 676), (60, -488, 650)], "body", G,
        col_top="body_lt", sym=True)
mk.cbox("EyePit", (62, -474, 632), (58, 10, 38), "ink", G, ch=4, sym=True, rot=(0, -8, 0))
mk.cbox("EyePitS", (103, -444, 632), (10, 42, 36), "ink", G, ch=3, sym=True)
mk.cbox("Eye", (62, -480, 632), (30, 8, 25), "eye", G, ch=3, sym=True, glow="eye")
mk.cbox("EyeS", (108, -444, 632), (6, 24, 23), "eye", G, ch=0, sym=True, glow="eye")
# gueule : dents vertes, mâchoire, barbiche de racines
mk.cbox("Mouth", (0, -470, 546), (108, 110, 34), "ink", G, ch=5)
for i, (x, y, w) in enumerate(((50, -540, 17), (57, -512, 15), (62, -484, 17), (66, -456, 15), (72, -428, 15), (24, -544, 15))):
    mk.spike(f"Fang{i}", (x, y, 560), (0.05, 0, -1), 34 if i % 2 == 0 else 24, w * 1.3, "tooth", "leaf_lt", G, sym=True)
mk.hull("Jaw", [(sx * x, y, z) for sx in (1, -1) for x, y, z in (
    (40, -534, 524), (42, -530, 498), (74, -430, 548), (70, -420, 512), (52, -480, 490))], "belly_dk", G, col_top="belly_lt")
for i, (x, y) in enumerate(((40, -526), (52, -496), (60, -466))):
    mk.spike(f"LowFang{i}", (x, y, 520), (0.1, 0, 1), 26, 15, "tooth", "leaf_lt", G, sym=True)
mk.cbox("JawSide", (76, -418, 528), (22, 66, 32), "teal_lt", G, ch=5, sym=True, col_top="leaf_lt")
for i, (x, y, L) in enumerate(((30, -494, 60), (-30, -494, 56), (0, -500, 44), (46, -452, 40), (-46, -452, 40))):
    mk.spike(f"Beard{i}", (x, y, 500), (0.1 * (1 if x > 0 else -1), 0.1, -1), L, 24, "root", "root_dk", G)
mk.cbox("Tongue", (0, -486, 478), (30, 14, 46), "teal", G, ch=4, col_top="belly_dk")
# cristal du front
mk.hull("Crystal", [(0, -470, 816), (24, -472, 782), (-24, -472, 782), (28, -474, 722), (-28, -474, 722), (0, -496, 770), (0, -498, 724), (0, -440, 770), (0, -440, 720),
                    (17, -482, 690), (-17, -482, 690)], "teal", G, col_top="mush")
mk.tube("BrowTwig", [(28, -482, 690), (52, -480, 706), (62, -474, 738), (60, -470, 770)], [9, 8, 6], "twig", G, sides=4, sub=1, col2="leaf_lt", sym=True, smooth=False)
# collerette de feuilles autour des joues, puis crinière vers l'arrière
for r, (y, x, z0, L) in enumerate(((-420, 102, 0, 92), (-385, 96, 6, 112), (-345, 92, -14, 112))):
    for i in range(5):
        a_ = math.radians(58 - i * 34)
        z = 620 + z0 + math.sin(a_) * 72
        frond(f"Ruff{r}{i}", (x, y, z), (0.75 - r * 0.12, 0.55 + r * 0.15, math.sin(a_) * 0.75), (0.5, -0.8, 0.35), L, 52, G, sym=True, lt=0.1 * ((i + r) % 3))
for i, (px, py, L) in enumerate(((330, 270, 120), (372, 300, 110), (400, 335, 105), (420, 372, 100), (440, 408, 92))):
    y, z = side(px, py)
    for x in (26, 62):
        frond(f"Mane{i}{x}", (x, y - 34 - x * 0.2, z - 22 - x * 0.3), (x * 0.008, 0.95, 0.25 - i * 0.05), (0.3, 0.1, 1), L, 48, G, sym=True, lt=0.08 * (i % 3))
    dorsal(20 + i, (0, y - 22, z - 14), (0, 0.85, 0.55), 88, G)
# ramure de racines en escalier (agrandie de 25 % autour du front)


def horn(q):
    return tuple(o + (c - o) * 1.25 for c, o in zip(q, (60, -400, 690)))


for nm, pts, r in (
    ("AntlerA", [(52, -412, 690), (96, -372, 742), (140, -350, 762), (150, -322, 800), (120, -306, 824), (122, -300, 880), (150, -286, 890), (152, -262, 918), (178, -250, 926),
                 (182, -232, 952)], [30, 34, 34, 32, 28, 26, 18, 15, 12, 10]),
    ("AntlerB", [(78, -400, 690), (132, -352, 712), (180, -318, 722), (222, -262, 726), (228, -190, 742), (204, -166, 752), (208, -150, 800), (232, -96, 806), (236, -76, 836)],
     [26, 27, 26, 24, 21, 20, 18, 14, 12]),
    ("AntlerC", [(72, -388, 716), (70, -372, 780), (62, -366, 812)], [15, 13, 9]),
    ("AntlerD", [(122, -304, 862), (92, -296, 884), (86, -294, 906)], [14, 12, 9]),
    ("AntlerE", [(206, -164, 770), (180, -168, 790), (182, -166, 822)], [13, 12, 9]),
    ("AntlerF", [(180, -318, 722), (178, -330, 760), (160, -334, 772)], [13, 11, 9]),
    ("AntlerG", [(104, -430, 676), (128, -400, 680), (170, -372, 684), (176, -350, 706)], [15, 14, 13, 10]),
):
    mk.tube(nm, [horn(q) for q in pts], [x * 1.12 for x in r], "root_dk", G, sides=4, sub=1, col2="root_lt", sym=True, smooth=False)
for i, (p, s_) in enumerate((((196, -226, 964), 36), ((250, -66, 850), 38), ((58, -364, 824), 28), ((80, -292, 920), 30), ((156, -336, 784), 26), ((178, -344, 720), 28),
                             ((150, -284, 902), 24), ((206, -140, 812), 22), ((112, -368, 770), 26), ((224, -188, 764), 24))):
    sprig(f"Sprig{i}", horn(p), s_ * 1.15, G, sym=True)
for sg in (1, -1):
    mushroom(f"AntlerMush{sg}", (horn((182, -166, 818))[0] * sg, *horn((182, -166, 818))[1:]), 44, G, stem=0.7)

# ---------------- AILES ----------------
WING = 1.3  # agrandissement des ailes autour de l'épaule


def lattice(name, W, a, b, grp, soft, flip):
    """Membrane entre deux doigts : mosaïque de facettes, du turquoise (poignet) au vert-jaune (bord), feston en dents."""
    M, N = 10, 7
    nrm = (a - W).cross(b - W).normalized()
    reach = []
    for j in range(M + 1):
        s_ = j / M
        dip = 0.34 * math.sin(math.pi * s_) ** 0.75 * (0.5 if soft else 1)
        reach.append(1 - dip + (0.05 if j % 3 == 1 else -0.04 if j % 3 == 2 else 0) * (0 < j < M))
    V, F, C_ = [], [], []
    for h in (3.5, -3.5):
        for i in range(N + 1):
            for j in range(M + 1):
                r = i / N * reach[j]
                V.append(tuple(W + ((a - W).lerp(b - W, j / M)) * r + nrm * h))
    size = (N + 1) * (M + 1)
    for h in (0, 1):
        for i in range(N):
            for j in range(M):
                q = [i * (M + 1) + j, i * (M + 1) + j + 1, (i + 1) * (M + 1) + j + 1, (i + 1) * (M + 1) + j]
                t = (i + 0.5) / N + rnd.uniform(-0.12, 0.12)
                c = mk.mix("wing_in", "wing", t / 0.4) if t < 0.4 else mk.mix("wing", "wing_lt", (t - 0.4) / 0.35) if t < 0.75 else mk.mix("wing_lt", "wing_edge", min(1, (t - 0.75) / 0.2))
                if rnd.random() < 0.09:
                    c = mk.mix(c, "leaf_lt", 0.6)
                elif rnd.random() < 0.14:
                    c = mk.mix(c, "teal_lt", 0.5)
                q = [v + h * size for v in q]
                F.append(q if h == 0 else q[::-1])
                C_.append([c] * 4)
    for j in range(M):  # tranche du bord
        e = N * (M + 1) + j
        F.append([e, e + 1, e + 1 + size, e + size][::-1])
        C_.append([mk.shade("wing_edge", 0.8)] * 4)
    # orientation : la face h = +3.5 doit regarder du côté de nrm
    q = [Vector(V[v]) for v in F[M]]
    if (q[1] - q[0]).cross(q[2] - q[0]).dot(nrm) < 0:
        F, C_ = [f[::-1] for f in F], [c[::-1] for c in C_]
    for o in mk.add(name, V, F, grp, cols=C_):
        o["open"] = True


for sd, sx in (("L", 1), ("R", -1)):
    G = f"Wing{sd}_Grp"

    def v3(x, y, z):
        # ailes agrandies et relevées par rapport à la planche (demande du porteur : dragon plus imposant)
        x, y, z = x + max(0, x - 200) * 0.2 - 112, y + 130, z - 370
        lift = 0.34 * math.hypot(x, y) * (z > 0) + 0.2 * math.hypot(x, y) * (z <= 0)
        return Vector(((112 + x * WING) * sx, -130 + y * WING, 370 + z * WING + lift))

    S_, E_, W = v3(112, -130, 370), v3(190, -40, 500), v3(262, -14, 642)
    TIPS = [v3(425, 140, 690), v3(530, 370, 640), v3(600, 540, 430), v3(445, 430, 330), v3(245, 262, 318), v3(150, 130, 352), v3(118, -60, 345)]
    mk.tube(f"Arm{sd}", [tuple(S_), tuple(E_), tuple(v3(214, -44, 580)), tuple(W)], [58, 48, 40, 42], "body_dk", G, sides=6, sub=2, col2="body_lt", smooth=False)
    mk.tube(f"ArmTop{sd}", [tuple(W), tuple(v3(340, 60, 684)), tuple(TIPS[0])], [40, 31, 20], "body", G, sides=5, sub=2, col2="body_lt", smooth=False)
    mk.cbox(f"Wrist{sd}", tuple(W), (80, 80, 74), "body", G, rot=(0, -20 * sx, 0), ch=14, col_top="body_lt")
    for i in range(6):
        lattice(f"Web{sd}{i}", W, TIPS[i], TIPS[i + 1], G, i in (0, 5), sx < 0)
    for i, e in ((2, 0.86), (3, 0.86), (4, 0.84), (1, 0.6)):
        t = TIPS[i]
        mid = W.lerp(t, 0.45 * e) + Vector((0, 0, 16))
        mk.tube(f"Finger{sd}{i}", [tuple(W), tuple(mid), tuple(W.lerp(t, e))], [21, 17, 9], "body_dk", G, sides=5, sub=3, col2="body_dk", smooth=False)
    # bord d'attaque feuillu
    for i in range(6):
        t = i / 5
        p = TIPS[0].lerp(TIPS[1], t) if t < 1 else TIPS[1]
        mk.cbox(f"Edge{sd}{i}", tuple(p + Vector((0, 0, 4))), (34, 40, 20), mk.mix("teal", "wing_edge", t), G, rot=(rnd.uniform(-20, 20), -25 * sx, rnd.uniform(0, 60)), ch=3,
                col_top=mk.mix("teal_lt", "wing_edge", t))
    sprig(f"WingSprig{sd}", tuple(TIPS[0] + Vector((0, 0, 22))), 38, G)
    # racine dressée et champignons du poignet
    mk.tube(f"WingRoot{sd}", [tuple(v3(236, -56, 590)), tuple(v3(238, -72, 640)), tuple(v3(228, -76, 690))], [22, 20, 15], "root_dk", G, sides=5, sub=1, col2="root_lt",
            smooth=False)
    mushroom(f"WingMush{sd}", tuple(v3(228, -76, 688)), 56, G, stem=0.5)
    mushroom(f"WingMushB{sd}", tuple(v3(300, 24, 690)), 56, G)
    for i, (x, y, z) in enumerate(((244, -50, 596), (262, -48, 578), (150, -80, 420), (132, -60, 380))):
        frond(f"WingLeaf{sd}{i}", tuple(v3(x, y, z)), (0.7 * sx, 0.3, -0.6), (0.5 * sx, -0.8, 0.3), 58, 42, G, lt=0.15)

# ---------------- PATTES ----------------
G = "Legs_Grp"
for sg in (1, -1):
    sd = "L" if sg > 0 else "R"
    # avant : épaule en blocs, patte colonne, pied griffu
    mk.cbox(f"Shoulder{sd}", (142 * sg, -222, 312), (100, 150, 170), "body", G, ch=14, col_top="body_lt")
    mk.cbox(f"ShoulderB{sd}", (178 * sg, -222, 300), (60, 104, 120), "body_dk", G, ch=12, col_top="body")
    mk.cbox(f"Upper{sd}", (164 * sg, -236, 190), (112, 134, 170), "body_dk", G, ch=12, col_top="body")
    mk.cbox(f"UpperP{sd}", (150 * sg, -296, 200), (68, 30, 130), "body", G, ch=7, col_top="body_lt")
    mk.cbox(f"Fore{sd}", (166 * sg, -262, 90), (124, 126, 90), "body_dk", G, ch=9, col_top="body")
    mk.cbox(f"Foot{sd}", (164 * sg, -302, 34), (148, 164, 66), "body_dk", G, ch=8, col_top="body_lt")
    for i in range(4):
        x = 164 + (i - 1.5) * 37
        mk.cbox(f"Toe{sd}{i}", (x * sg, -380, 24), (31, 34, 46), "body", G, ch=5)
        mk.cbox(f"Claw{sd}{i}", (x * sg, -396, 17), (24, 26, 34), "claw", G, ch=4, taper=(0.9, 0.7))
    for i, (pts, r) in enumerate((
        ([(222, -300, 12), (228, -290, 70), (222, -262, 110), (230, -230, 150), (222, -200, 210), (206, -170, 232)], [16, 18, 18, 16, 14, 10]),
        ([(236, -214, 10), (238, -220, 76), (230, -180, 118), (236, -150, 158), (252, -122, 172)], [15, 17, 15, 13, 8]),
        ([(140, -332, 66), (152, -312, 120), (186, -312, 150), (206, -296, 190)], [13, 15, 14, 9]),
        ([(228, -250, 130), (258, -250, 146), (272, -252, 178)], [12, 11, 7]),
    )):
        mk.tube(f"LegRoot{sd}{i}", [(x * sg, y, z) for x, y, z in pts], r, "root_dk", G, sides=4, sub=1, col2="root_lt", smooth=False)
    for i, (x, y, z) in enumerate(((236, -262, 214), (250, -160, 176), (240, -240, 118), (212, -290, 178), (222, -190, 250))):
        frond(f"LegLeaf{sd}{i}", (x * sg, y, z), (0.8 * sg, rnd.uniform(-0.4, 0.4), 0.55), (sg, -0.4, 0.4), 50, 38, G, lt=0.1 * (i % 3))
    mushroom(f"LegMush{sd}", (248 * sg, -150, 190), 44, G)
    mushroom(f"ShMush{sd}", (196 * sg, -190, 356), 40, G, stem=0.6)
    # arrière : cuisse ronde à facettes, jarret, pied
    mk.hull(f"Thigh{sd}", [(x * sg, y, z) for x in (92, 176) for y, z in ((-30, 250), (30, 318), (110, 318), (158, 240), (140, 130), (50, 104), (-34, 160))]
            + [(206 * sg, y, z) for y, z in ((10, 246), (56, 286), (104, 272), (124, 220), (92, 156), (30, 160))], "body_dk", G, col_top="body_lt")
    mk.cbox(f"Shin{sd}", (156 * sg, 84, 92), (104, 116, 96), "body_dk", G, ch=10, rot=(-8, 0, 0), col_top="body")
    mk.cbox(f"HFoot{sd}", (160 * sg, 34, 32), (134, 156, 62), "body_dk", G, ch=8, col_top="body_lt")
    for i in range(3):
        x = 160 + (i - 1) * 43
        mk.cbox(f"HToe{sd}{i}", (x * sg, -42, 23), (35, 34, 44), "body", G, ch=5)
        mk.cbox(f"HClaw{sd}{i}", (x * sg, -58, 17), (26, 26, 33), "claw", G, ch=4, taper=(0.9, 0.7))
    for i, (pts, r) in enumerate((
        ([(204, 88, 288), (214, 40, 262), (214, 18, 206), (212, 48, 172), (212, 64, 196)], [12, 16, 16, 14, 9]),
        ([(200, 120, 200), (208, 142, 150), (214, 134, 80), (222, 104, 24)], [13, 16, 16, 14]),
        ([(200, 60, 140), (214, 90, 128), (208, 130, 146)], [11, 13, 11]),
    )):
        mk.tube(f"ThighRoot{sd}{i}", [(x * sg, y, z) for x, y, z in pts], r, "root_dk", G, sides=4, sub=1, col2="root_lt", smooth=False)
    mushroom(f"ThighMush{sd}", (196 * sg, 84, 296), 46, G)
    frond(f"ThighLeaf{sd}", (204 * sg, 60, 300), (0.6 * sg, 0.6, 0.5), (sg, 0, 0.5), 56, 42, G, lt=0.2)

# ---------------- QUEUE ----------------
R_ = [98, 84, 70, 58, 48, 38, 28]
for i in range(6):
    G = f"Tail{i}_Grp"
    a, b = Vector(TAIL[i]), Vector(TAIL[i + 1])
    d = (b - a).normalized()
    s_ = d.cross(Vector((0, 0, 1))).normalized()
    up = s_.cross(d)
    mk.tube(f"Tail{i}", [tuple(a - d * R_[i] * 0.42), tuple(a.lerp(b, 0.5)), tuple(b + d * R_[i + 1] * 0.2)], [R_[i], (R_[i] + R_[i + 1]) / 2, R_[i + 1]],
            "body_dk" if i % 2 else "body", G, sides=8, sub=1, col2="body", smooth=False)
    r = (R_[i] + R_[i + 1]) / 2
    for q in range(2):
        c = a.lerp(b, 0.25 + q * 0.5)
        rr = R_[i] + (R_[i + 1] - R_[i]) * (0.25 + q * 0.5)
        P = [tuple(c - up * rr * h + s_ * rr * w + d * e) for h, w in ((0.62, 0.72), (0.62, -0.72), (1.12, 0.42), (1.12, -0.42)) for e in (-30, 24)]
        mk.hull(f"TailBelly{i}{q}", P, "belly_dk", G, col_top="belly" if q else "belly_lt")
        dorsal(40 + i * 2 + q, tuple(c + up * rr * 0.86), tuple(d * 0.75 + up * 0.75), 74 - i * 4, G)
    if i < 3:
        for sg in (1, -1):
            frond(f"TailLeaf{i}{sg}", tuple(a.lerp(b, 0.5) + s_ * sg * r * 0.9), tuple(s_ * sg + d * 0.7 + up * 0.2), tuple(up), 72, 48, G, lt=0.1 * i)
    if i >= 2:
        P = [a.lerp(b, t) + (s_ * math.cos(w) + up * math.sin(w)) * (R_[i] + (R_[i + 1] - R_[i]) * t + 5) for t, w in ((0, 0.2), (0.35, -0.6), (0.7, 0.1), (1, 0.6))]
        mk.tube(f"TailRoot{i}", [tuple(p) for p in P], [11, 14, 14, 11], "root", G, sides=4, sub=1, col2="root_lt", smooth=False)
        P = [a.lerp(b, t) + (-s_ * math.cos(w) + up * math.sin(w)) * (R_[i] + (R_[i + 1] - R_[i]) * t + 4) for t, w in ((0, 0.4), (0.5, -0.3), (1, 0.3))]
        mk.tube(f"TailRootB{i}", [tuple(p) for p in P], [10, 13, 10], "root_dk", G, sides=4, sub=1, col2="root", smooth=False)
mushroom("TailMushA", (52, 262, 205), 46, "Tail0_Grp")
# bout de queue : cascade de feuilles-blocs en escalier
G = "Tail5_Grp"
T, d = Vector(TAIL[6]), Vector((0.62, 0.42, 0.55)).normalized()
for i, (t, o, sz) in enumerate(((0, 0, 62), (38, 14, 60), (72, 10, 54), (104, 26, 46), (134, 36, 38))):
    c = T + d * t + Vector((0, 0, o))
    mk.cbox(f"TipBlock{i}", tuple(c), (sz, sz * 0.8, sz * 0.62), "teal", G, rot=(0, 0, 30), ch=5, col_top="teal_lt")
    mk.cbox(f"TipLow{i}", tuple(c + Vector((6, 0, -sz * 0.66))), (sz * 0.72, sz * 0.6, sz * 0.5), "teal_dk", G, rot=(0, 0, 30), ch=4, col_top="teal")
for i, (dd, L) in enumerate(((d, 110), ((0.2, 0.2, 1), 104), ((0.8, 0.5, 0.1), 96), ((-0.3, 0.2, 0.9), 90), ((0.7, 0.2, -0.3), 74), ((0.5, 0.7, 0.7), 100))):
    p = T + d * (110 if i in (0, 2) else 34)
    frond(f"TipLeaf{i}", tuple(p), dd, (0.4, -0.8, 0.4), L, 54, G, lt=0.12 * (i % 3))
mk.tube("TipTwig", [tuple(T + Vector((-16, -10, 10))), tuple(T + Vector((-26, -16, 62)))], [12, 9], "root_lt", G, sides=4, sub=1, col2="twig", smooth=False)
mushroom("TailMush", tuple(T + Vector((-26, -16, 58))), 44, G, stem=0.5)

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

mk.done(OUT, "primordial_wyrm.blend", RENDER, ANIM)
