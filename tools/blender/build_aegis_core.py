"""Aegis-Core (monstre payant) : armure de combat à plaques claires et liserés orange, cœur cyan, auréole, dix lames d'énergie en
deux éventails dans le dos, cubes à noyau et arcs de lumière en orbite.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_aegis_core.py -- --out assets\\monsters\\aegis_core [--norender] [--noanim]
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

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/aegis_core")
HEX = {"ink": "14161d", "dark": "262932", "coal": "383c48", "mid": "565b69", "grey": "858a98", "light": "b9bdc9", "white": "e2e4ec",
       "org": "f07c14", "org_lt": "ffa63a", "org_dk": "a8480a", "cream": "dcc6a0"}
GLOW = {"cyan": ("18c4ff", 1.5), "core": ("b4f4ff", 1.7)}
mk.setup("AegisCore", HEX, GLOW, px_height=830, height=4.2, texel=0.05, seed=71, grain=0.35)
rnd = random.Random(33)
TAU = math.tau
SIDES = (("L", 1), ("R", -1))
T, H, A, O = "Torso_Grp", "Head_Grp", "Halo_Grp", "Orbit_Grp"
mk.group(T, (0, 0, 350))
mk.group(H, (0, 10, 585), T)
mk.group(A, (0, 10, 800), H)
mk.group(O, (0, 0, 420))


def box(name, c, s, col, grp, top=None, rot=(0, 0, 0), ch=5, taper=(1, 1), glow=None):
    mk.cbox(name, c, s, col, grp, rot=rot, ch=ch, col_top=top, taper=taper, glow=glow)


def pair(name, c, s, col, grp, top=None, rot=(0, 0, 0), ch=5, taper=(1, 1), glow=None):
    """Boîte symétrique ; {s} dans grp = côté."""
    for key, sx in SIDES:
        box(f"{name}{key}", (c[0] * sx, c[1], c[2]), s, col, grp.replace("{s}", key), top, (rot[0], rot[1] * sx, rot[2] * sx), ch, taper, glow)


def shape(name, pts, col, grp, top=None, glow=None):
    """Volume symétrique à facettes."""
    for key, sx in SIDES:
        mk.hull(f"{name}{key}", [(x * sx, y, z) for x, y, z in pts], col, grp.replace("{s}", key), col_top=top, glow=glow)


def whole(name, pts, col, grp, top=None, glow=None):
    """Volume central : points d'un seul côté, reflétés."""
    mk.hull(name, [(x * k, y, z) for k in (1, -1) for x, y, z in pts], col, grp, col_top=top, glow=glow)


# ================================================================ TORSE
whole("Core", [(92, -86, 540), (118, -60, 470), (60, -70, 380), (110, 90, 545), (112, 96, 430), (62, 70, 372)], "ink", T, "dark")
whole("Waist", [(58, -52, 400), (62, 60, 400), (50, -50, 318), (54, 54, 318)], "ink", T, "dark")
for i, z in enumerate((388, 364, 340)):  # abdomen en lamelles
    box(f"Abs{i}", (0, -48 + 4 * i, z), (84 - 8 * i, 34, 18), "dark", T, "coal", ch=4)
    pair(f"AbsS{i}", (62 - 4 * i, -30, z), (34, 60, 18), "ink", T, "coal", ch=4)
# plastron : deux grandes plaques en pointe, visière lumineuse
shape("Chest", [(12, -146, 520), (30, -152, 430), (18, -128, 392), (150, -92, 548), (156, -84, 486), (118, -92, 416), (150, -10, 552), (150, 0, 440), (12, -92, 540), (70, -118, 556)], "mid", T, "light")
shape("ChestLow", [(26, -142, 430), (112, -96, 424), (92, -80, 384), (30, -110, 372), (100, -20, 420), (40, -40, 370)], "dark", T, "coal")
shape("Slit", [(44, -152, 452), (142, -106, 484), (142, -106, 468), (54, -150, 430), (48, -120, 446), (136, -84, 476)], "cyan", T, glow="cyan")
shape("SlitB", [(36, -148, 470), (148, -98, 502), (148, -96, 486), (40, -148, 456), (60, -110, 470), (140, -80, 494)], "light", T, "white")
pair("Side", (142, -8, 512), (46, 130, 84), "coal", T, "mid", ch=8)
pair("SideB", (134, 30, 432), (44, 110, 66), "dark", T, "coal", ch=8)
pair("Rib", (112, -64, 398), (38, 40, 30), "org_dk", T, "org", rot=(0, 24, 0), ch=6)
pair("RibB", (102, -50, 372), (40, 50, 24), "ink", T, "dark", rot=(0, 24, 0), ch=5)
# cœur
whole("HeartF", [(38, -138, 540), (42, -166, 500), (34, -166, 402), (22, -140, 372), (40, -110, 520), (24, -100, 390)], "coal", T, "grey")
box("HeartG", (0, -166, 454), (40, 18, 76), "cyan", T, ch=5, glow="cyan")
box("HeartC", (0, -172, 456), (22, 18, 54), "core", T, ch=4, glow="core")
box("HeartD", (0, -158, 392), (34, 18, 12), "cyan", T, ch=3, glow="cyan")
box("HeartT", (0, -146, 528), (42, 24, 24), "cyan", T, ch=5, rot=(-18, 0, 0), glow="cyan")
pair("HeartO", (31, -160, 507), (12, 20, 26), "org_dk", T, "org", ch=3)
# col
shape("CollarO", [(24, -128, 548), (72, -96, 572), (72, -86, 552), (30, -132, 526), (40, -90, 560), (66, -70, 566)], "org_dk", T, "org_lt")
pair("Collar", (112, -34, 582), (62, 92, 56), "coal", T, "grey", ch=9, taper=(0.82, 0.86))
pair("CollarI", (64, -40, 566), (40, 80, 40), "ink", T, "dark", ch=6)
box("Neck", (0, 6, 580), (92, 84, 70), "ink", T, "dark", ch=10)
# dos : réacteur vertical et six hublots
box("PackB", (0, 104, 470), (92, 44, 214), "dark", T, "coal", ch=12)
box("Pack", (0, 126, 476), (66, 30, 190), "coal", T, "grey", ch=9)
box("PackG", (0, 138, 476), (42, 18, 148), "cyan", T, ch=6, glow="cyan")
box("PackC", (0, 142, 478), (22, 18, 112), "core", T, ch=5, glow="core")
pair("PackS", (102, 88, 474), (76, 50, 190), "dark", T, "mid", ch=12, taper=(1.05, 1))
for i, (x, z, w, h) in enumerate(((102, 528, 34, 40), (96, 462, 28, 28), (90, 408, 22, 28))):
    pair(f"Port{i}", (x, 112, z), (w + 14, 12, h + 14), "ink", T, ch=4)
    pair(f"PortG{i}", (x, 116, z), (w, 14, h), "cyan", T, ch=4, glow="cyan")
box("PackD", (0, 112, 360), (54, 44, 44), "coal", T, "mid", ch=8, taper=(1.3, 1))
# bassin
box("Hip", (0, 0, 322), (150, 110, 44), "dark", T, "coal", ch=9)
pair("HipP", (62, -48, 330), (84, 44, 34), "coal", T, "grey", rot=(0, 14, 0), ch=7)
whole("Tasset", [(34, -76, 336), (34, -72, 268), (22, -66, 226), (32, -34, 330), (20, -30, 230)], "mid", T, "light")
whole("TassetB", [(34, 76, 336), (32, 72, 268), (20, 62, 232), (32, 30, 330), (20, 26, 236)], "dark", T, "mid")
pair("HipJ", (92, 0, 304), (40, 74, 56), "ink", T, "dark", ch=9)

# ================================================================ TÊTE : casque à visière en V, oreillettes en aileron
whole("Skull", [(62, -56, 742), (82, -40, 706), (80, -46, 640), (56, 74, 738), (78, 70, 690), (70, 60, 622), (46, -86, 716), (40, -96, 660)], "ink", H, "coal")
whole("Helm", [(28, -102, 728), (58, -86, 716), (70, -76, 690), (32, -72, 754), (52, -50, 750), (40, 40, 758), (62, 36, 736), (80, -20, 706), (78, 40, 700), (22, -116, 700)], "grey", H, "white")
box("Crest", (0, -62, 750), (44, 96, 24), "mid", H, "light", ch=7, rot=(-6, 0, 0))
box("CrestG", (0, -106, 738), (28, 14, 22), "cyan", H, ch=4, rot=(-24, 0, 0), glow="cyan")
shape("Visor", [(0, -122, 676), (0, -120, 654), (66, -88, 700), (74, -76, 686), (70, -80, 668), (30, -108, 664), (30, -70, 680)], "cyan", H, glow="cyan")
shape("VisorC", [(6, -126, 670), (6, -124, 661), (56, -98, 686), (52, -100, 674), (30, -80, 672)], "core", H, glow="core")
shape("Brow", [(0, -128, 692), (0, -126, 678), (62, -96, 716), (78, -80, 708), (80, -72, 696), (20, -100, 706), (50, -60, 712)], "mid", H, "light")
shape("Cheek", [(20, -118, 652), (72, -82, 664), (82, -40, 672), (74, -44, 612), (50, -92, 600), (18, -116, 604), (40, -50, 610)], "coal", H, "grey")
box("Mouth", (0, -112, 628), (36, 26, 46), "ink", H, "dark", ch=4)
box("Chin", (0, -114, 598), (30, 26, 22), "org_dk", H, "org", ch=5)
box("HelmB", (0, 70, 690), (112, 40, 92), "dark", H, "mid", ch=12)
box("HelmN", (0, 66, 624), (128, 44, 40), "ink", H, "coal", ch=8)
pair("Ear", (88, -8, 674), (28, 62, 66), "coal", H, "mid", ch=8)
pair("EarG", (103, -18, 680), (8, 34, 24), "cyan", H, ch=3, glow="cyan")
shape("Fin", [(80, 6, 706), (104, 4, 700), (84, 40, 664), (106, 44, 668), (88, 92, 776), (104, 88, 772), (90, 104, 752), (102, 62, 704)], "mid", H, "light")
shape("FinB", [(82, 30, 660), (102, 32, 662), (86, 94, 712), (100, 92, 708), (84, 52, 632), (98, 50, 636)], "ink", H, "coal")

# ================================================================ AURÉOLE
FH = ck.frame((0, 10, 800), (0, 0, 1), up=(0, 1, 0))
ck.crown("Halo", A, FH, 146, 176, -17, 17, 18, ("dark", "coal", "mid"), gap=0.012, jut=5, bevel=5, top="light")
ck.hoop("HaloG", A, FH, 143, 4, 6, 36, "cyan", glow="cyan")
ck.hoop("HaloU", A, FH, 162, 6, 3, 36, "cyan", glow="cyan", w=-18)

# ================================================================ BRAS
for key, sx in SIDES:
    mk.group(f"Arm{key}_Grp", (190 * sx, 0, 566), T)
G = "Arm{s}_Grp"
pair("ShJ", (176, 0, 548), (74, 96, 96), "ink", G, "dark", ch=16)
# épaulière : grande plaque claire facettée, tranche orange en escalier
shape("Pau", [(214, -92, 632), (296, -74, 644), (246, -60, 660), (346, -70, 604), (344, -84, 566), (318, -88, 506), (236, -108, 530), (222, -100, 596), (226, 88, 632), (290, 74, 646), (344, 70, 604), (340, 80, 552), (314, 82, 506), (236, 98, 530)], "grey", G, "white")
pair("PauK", (300, 0, 636), (54, 88, 26), "light", G, "white", ch=8, rot=(0, 14, 0))
for i, (x, y, z, w, d, h) in enumerate(((206, 0, 610, 30, 196, 64), (218, 0, 560, 30, 212, 54), (240, 0, 524, 40, 216, 30), (272, 0, 502, 44, 204, 26))):
    pair(f"PauO{i}", (x, y, z), (w, d, h), "org_dk", G, "org_lt" if i < 2 else "org", ch=5)
for i, (x, z, w, h) in enumerate(((186, 590, 24, 92), (202, 536, 28, 54), (226, 504, 36, 32), (262, 482, 52, 26))):
    pair(f"PauD{i}", (x, 0, z), (w, 186, h), "ink", G, "dark", ch=5)
pair("PauV", (337, 0, 552), (20, 116, 42), "coal", G, "mid", ch=5)
pair("PauG", (344, 0, 548), (12, 84, 20), "cyan", G, ch=4, glow="cyan")
pair("PauGo", (342, 0, 580), (14, 90, 12), "org_dk", G, "org", ch=3)
# bras et avant-bras
pair("Up", (238, 0, 470), (108, 104, 86), "dark", G, "coal", ch=10)
pair("UpF", (240, -48, 468), (78, 24, 60), "coal", G, "mid", ch=6)
pair("Elb", (268, 0, 424), (96, 92, 50), "ink", G, "dark", ch=10)
pair("For", (284, -10, 350), (132, 142, 156), "dark", G, "coal", ch=12, taper=(0.92, 0.94))
shape("ForF", [(226, -96, 424), (330, -96, 424), (222, -100, 292), (336, -100, 288), (232, -70, 436), (326, -70, 436), (228, -72, 276), (330, -72, 276)], "grey", G, "light")
pair("ForW", (278, -104, 384), (42, 16, 72), "ink", G, "dark", ch=5)
pair("ForWi", (278, -108, 376), (30, 14, 36), "mid", G, "light", ch=4)
pair("ForN", (262, -106, 304), (40, 12, 24), "mid", G, "coal", ch=3)
shape("ForO", [(346, -84, 448), (374, -60, 446), (384, -64, 300), (352, -92, 288), (348, 62, 452), (372, 48, 448), (384, 58, 292), (352, 72, 270), (372, -40, 266)], "grey", G, "white")
pair("ForOg", (382, -8, 392), (10, 40, 66), "cyan", G, ch=4, glow="cyan")
pair("ForOd", (380, -8, 320), (12, 70, 20), "mid", G, "grey", ch=3)
pair("ForI", (208, -8, 352), (28, 112, 122), "coal", G, "mid", ch=8)
pair("ForB", (284, 66, 356), (96, 26, 136), "coal", G, "grey", ch=8)
pair("ForBg", (292, 80, 374), (34, 10, 52), "cyan", G, ch=4, glow="cyan")
pair("ForBh", (268, 80, 414), (28, 10, 22), "cyan", G, ch=4, glow="cyan")
# mains
pair("Palm", (290, -14, 246), (84, 78, 50), "ink", G, "dark", ch=9)
for i in range(3):
    pair(f"Fa{i}", (322, -44 + 28 * i, 214), (30, 24, 46), "dark", G, "coal", rot=(0, -8, 0), ch=5)
    pair(f"Fb{i}", (308, -46 + 28 * i, 180), (30, 22, 34), "ink", G, "coal", rot=(0, 34, 0), ch=5)
pair("Th0", (250, -44, 226), (28, 30, 44), "dark", G, "coal", rot=(0, -20, 0), ch=5)
pair("Th1", (256, -50, 196), (24, 26, 30), "ink", G, "coal", rot=(0, 16, 0), ch=5)

# ================================================================ JAMBES
for key, sx in SIDES:
    mk.group(f"Leg{key}_Grp", (96 * sx, 0, 306), T)
G = "Leg{s}_Grp"
pair("Thigh", (106, 0, 272), (84, 92, 96), "ink", G, "dark", rot=(0, -10, 0), ch=10)
pair("ThighF", (112, -48, 270), (58, 24, 78), "mid", G, "light", rot=(4, -8, 0), ch=7)
pair("ThighO", (162, 0, 278), (26, 80, 88), "dark", G, "coal", rot=(0, -12, 0), ch=7)
pair("KneeJ", (120, 6, 208), (78, 80, 50), "ink", G, "dark", ch=10)
shape("Knee", [(100, -82, 234), (164, -82, 234), (96, -94, 198), (168, -94, 198), (102, -84, 160), (162, -84, 160), (104, -44, 236), (160, -44, 236), (106, -46, 162), (158, -46, 162)], "cream", G, "white")
shape("Shin", [(80, -70, 186), (182, -70, 186), (74, -72, 74), (190, -72, 74), (84, 62, 196), (180, 62, 196), (78, 74, 72), (186, 74, 72), (88, -76, 130), (178, -76, 130)], "coal", G, "grey")
pair("ShinF", (132, -80, 104), (66, 18, 82), "mid", G, "light", ch=6)
# liseré orange sous le genou, qui descend sur les côtés
for i, (x, y, z, w, d, h) in enumerate(((132, -76, 152, 100, 26, 16), (88, -72, 172, 20, 30, 40), (178, -72, 172, 20, 30, 40), (189, -36, 166, 12, 50, 18), (191, 8, 146, 12, 48, 18), (192, 44, 122, 12, 34, 18), (76, -36, 166, 12, 50, 18), (75, 8, 146, 12, 48, 18))):
    pair(f"ShO{i}", (x, y, z), (w, d, h), "org_dk", G, "org_lt" if i < 3 else "org", ch=3)
pair("ShinO", (196, 4, 104), (18, 78, 56), "dark", G, "mid", ch=6)
pair("ShinB", (132, 74, 146), (56, 24, 94), "dark", G, "mid", ch=7)
pair("ShinBo", (92, 76, 146), (16, 14, 84), "org_dk", G, "org", ch=3)
pair("ShinBp", (172, 76, 146), (16, 14, 84), "org_dk", G, "org", ch=3)
pair("Ankle", (132, 4, 62), (92, 92, 34), "ink", G, "dark", ch=8)
shape("Foot", [(90, -106, 6), (180, -106, 6), (96, -96, 44), (174, -96, 44), (92, -30, 64), (178, -30, 64), (88, -20, 0), (182, -20, 0), (92, -104, 0), (178, -104, 0)], "mid", G, "light")
pair("Heel", (134, 38, 26), (106, 72, 52), "dark", G, "mid", ch=8)
pair("FootO", (194, -10, 26), (24, 76, 48), "ink", G, "coal", ch=6)
pair("FootI", (74, -10, 26), (22, 76, 48), "ink", G, "coal", ch=6)

# ================================================================ LAMES D'ÉNERGIE
UPV = Vector((0, 0, 1))


def blade(name, grp, a, b, w, seed, bright=True):
    """Canon-lame de a vers b : corps sombre en gradins, capot clair, liseré orange, tranche de lumière dessous."""
    r = random.Random(seed)
    a, b = Vector(a), Vector(b)
    d = b - a
    L = d.length
    d.normalize()
    s = d.cross(UPV).normalized()
    n = s.cross(d)
    if n.z < 0:
        n = -n

    def bar(tag, t0, t1, wide0, wide1, n0, n1, col, top=None, side=0.0, glow=None, nose=0.0):
        pts = []
        for t, wd, cut in ((t0, wide0, 0), (t1, wide1, nose)):
            for x in (-1, 1):
                for q in (n0, n1):
                    p = a + d * (L * t - (cut * w if q == n1 else 0)) + s * (side + x * wd / 2) * w + n * q * w
                    pts.append(tuple(p))
        mk.hull(f"{name}{tag}", pts, col, grp, col_top=top, glow=glow)

    bar("a", 0.0, 0.42, 0.7, 0.86, -0.42, 0.3, "ink", "dark")
    bar("b", 0.3, 0.93, 0.8, 0.72, -0.34, 0.26, "dark", "coal")
    bar("c", 0.74, 1.0, 0.86, 0.8, -0.38, 0.36, "coal", "mid", nose=0.35)
    bar("m", 0.965, 1.012, 0.4, 0.34, -0.14, 0.12, "cyan", glow="cyan")
    bar("p", 0.1, 0.52, 0.62, 0.74, 0.2, 0.54, "mid" if bright else "coal", "light" if bright else "mid", nose=0.3)
    bar("q", 0.47, 0.9, 0.7, 0.56, 0.16, 0.44, "grey" if bright else "coal", "white" if bright else "grey", nose=0.4)
    for x in (-1, 1):  # liserés des flancs
        t = r.uniform(0.3, 0.42)
        bar(f"o{x}", t, t + (0.42 if bright else 0.16), 0.1, 0.1, -0.06, 0.12, "org_dk", "org_lt", side=x * 0.42)
        bar(f"u{x}", 0.18, 0.3, 0.12, 0.12, -0.24, 0.1, "coal", "grey", side=x * 0.42)
    bar("g", 0.24, 0.9, 0.3, 0.16, -0.74, -0.3, "cyan", glow="cyan")


def shardlight(name, grp, a, b, w):
    """Éclat de lumière plat entre deux lames."""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    s = d.cross(UPV).normalized()
    n = s.cross(d)
    m = a.lerp(b, 0.62)
    mk.hull(name, [tuple(p) for p in (a, m + n * w * 0.5, m - n * w * 0.5, b, m + s * w * 0.12, m - s * w * 0.12)], "cyan", grp, glow="cyan")


for key, sx in SIDES:
    mk.group(f"Wing{key}_Grp", (130 * sx, 120, 540), T)
    mk.group(f"Low{key}_Grp", (120 * sx, 124, 470), T)
    W, D = f"Wing{key}_Grp", f"Low{key}_Grp"

    def m(x, y, z):
        return (x * sx, y, z)

    box(f"Root{key}", m(150, 130, 530), (84, 86, 104), "ink", W, "dark", ch=16)
    box(f"RootB{key}", m(196, 150, 548), (60, 70, 70), "dark", W, "coal", ch=12, rot=(0, -14 * sx, 24 * sx))
    box(f"RootC{key}", m(140, 134, 452), (76, 74, 80), "ink", D, "dark", ch=14)
    blade(f"B0{key}", W, m(188, 150, 580), m(400, 330, 806), 66, 1, True)
    blade(f"B1{key}", W, m(206, 160, 556), m(588, 440, 764), 92, 2, True)
    blade(f"B2{key}", W, m(200, 164, 520), m(664, 440, 540), 86, 3, True)
    blade(f"B3{key}", D, m(180, 160, 484), m(620, 450, 352), 82, 4, False)
    blade(f"B4{key}", D, m(160, 160, 448), m(440, 440, 208), 74, 5, True)
    shardlight(f"S0{key}", W, m(270, 210, 610), m(560, 420, 850), 52)
    shardlight(f"S1{key}", W, m(300, 230, 560), m(716, 480, 666), 76)
    shardlight(f"S2{key}", D, m(290, 230, 486), m(720, 470, 446), 70)
    shardlight(f"S3{key}", D, m(240, 220, 430), m(560, 470, 250), 66)
    shardlight(f"S4{key}", D, m(180, 190, 400), m(300, 400, 160), 48)
    # lames détachées, au bout de l'éventail
    for i, (p, q, w) in enumerate(((m(700, 420, 470), m(800, 460, 460), 40), (m(650, 470, 300), m(742, 520, 268), 38), (m(480, 470, 170), m(540, 520, 116), 32))):
        blade(f"D{key}{i}", D, p, q, w, 9 + i, False)

# ================================================================ ORBITE : cubes à noyau, éclats, arcs de lumière
def coreCube(name, p, s, spin):
    F = ck.frame(p, (math.cos(spin), math.sin(spin), 0))
    o, u, v, n = F
    pts = []
    for x in (-1, 1):
        for y in (-1, 1):
            for z in (-1, 1):
                for k in ((0.72, 1, 1), (1, 0.72, 1), (1, 1, 0.72)):
                    pts.append(tuple(o + (u * x * k[0] * 0.9 + v * y * k[1] * 1.12 + n * z * k[2] * 0.9) * s / 2))
    mk.hull(name, pts, "ink", O, col_top="mid")
    for q in range(4):
        d = u if q == 0 else -u if q == 1 else n if q == 2 else -n
        e = n if q < 2 else u
        c = o + d * s * 0.45
        mk.hull(f"{name}g{q}", [tuple(c + e * a * s * 0.2 + v * b * s * 0.24 + d * w) for a in (-1, 1) for b in (-1, 1) for w in (-2, 2.5)], "cyan", O, glow="cyan")


for i, (a, r, z, s) in enumerate(((-128, 300, 770, 58), (-52, 300, 770, 58), (-160, 560, 250, 74), (-20, 560, 250, 74), (-140, 470, 178, 46), (-40, 470, 178, 46), (-150, 450, 86, 56), (-30, 450, 86, 56), (100, 470, 120, 66), (150, 520, 170, 48), (35, 540, 150, 52), (72, 420, 800, 50), (118, 440, 780, 46))):
    b = math.radians(a)
    coreCube(f"Cube{i}", (r * math.cos(b), r * math.sin(b), z), s, b + rnd.uniform(-0.3, 0.3))
for i in range(12):
    a, r, z = i / 12 * TAU + rnd.uniform(-0.2, 0.2), rnd.uniform(380, 560), rnd.uniform(110, 720)
    s = rnd.uniform(16, 30)
    box(f"Bit{i}", (r * math.cos(a), r * math.sin(a), z), (s, s, s * 1.4), "ink", O, "mid", rot=tuple(rnd.uniform(-40, 40) for _ in range(3)), ch=s * 0.15)


def swoosh(name, r, z, a0, a1, w, tilt):
    """Arc de lumière plat, effilé aux deux bouts."""
    n = 16
    v, f = [], []
    for i in range(n + 1):
        k = i / n
        a = a0 + (a1 - a0) * k
        h = w * math.sin(math.pi * k) ** 0.6 + 0.8
        c = Vector((r * math.cos(a), r * math.sin(a), z + tilt * math.sin(a)))
        out = Vector((math.cos(a), math.sin(a), 0))
        for q in (out * h * 0.35, UPV * h, -out * h * 0.35, -UPV * h):
            v.append(tuple(c + q))
    for i in range(n):
        for q in range(4):
            p = (q + 1) % 4
            f.append([i * 4 + q, i * 4 + p, i * 4 + 4 + p, i * 4 + 4 + q])
    f += [[3, 2, 1, 0], [n * 4 + q for q in range(4)]]
    if mk.volume(v, f) < 0:
        f = [q[::-1] for q in f]
    mk.add(name, v, f, O, mats=[vk.mat("cyan")] * len(f))


swoosh("Arc0", 620, 400, -3.0, -1.95, 13, 50)
swoosh("Arc1", 620, 400, -1.2, -0.15, 13, 50)
swoosh("Arc2", 600, 380, 0.7, 2.44, 13, 50)
swoosh("Arc3", 480, 130, -2.9, -1.8, 10, 24)
swoosh("Arc4", 480, 130, -1.35, -0.2, 10, 24)
swoosh("Arc5", 470, 120, 0.5, 2.5, 10, 24)

wk.run(OUT, "aegis_core.blend", RENDER, ANIM, H, None,
       sway=(("ArmL_Grp", 5, 0, 1), ("ArmR_Grp", -5, 0, 1), ("WingL_Grp", 6, 2, 1), ("WingR_Grp", -6, 2, 1), ("LowL_Grp", 5, 2, 1), ("LowR_Grp", -5, 2, 1)),
       spin=(O,), glow="cyan", fx="cyan")
