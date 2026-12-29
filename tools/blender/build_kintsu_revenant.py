"""Kintsu-Revenant (monstre payant) : renard-esprit de porcelaine fêlée réparée à l'or, cornes reliées par un cerceau, cœur de
braise, neuf queues noires et rouges en deux éventails, lanternes, talismans et feuilles d'érable en orbite.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_kintsu_revenant.py -- --out assets\\monsters\\kintsu_revenant [--norender] [--noanim]
Coordonnées en pixels de la vue de face de la planche agrandie 2 fois (sol à 0) ; exporté par export_monster_mesh.py (échelle 2.5).
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import clock_kit as ck  # noqa: E402
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
import world_kit as wk  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/kintsu_revenant")
HEX = {"ink": "17131b", "coal": "262029", "ash": "3a323e", "bone": "b5a294", "porc": "d8c9bb", "white": "f4ebe0", "shade": "a89688", "gold": "d99a2b", "gold_lt": "ffd873", "gold_dk": "8a5716",
       "red": "c01a22", "red_lt": "ee3a30", "red_dk": "7a0d18", "wine": "4c0a16", "paper": "f3dcb0", "paper_dk": "cda670", "wood": "4a2c1a", "wood_lt": "7a4a26"}
GLOW = {"ember": ("ff5a1c", 1.4), "flame": ("ffb03a", 1.5), "core": ("fff0b0", 1.7)}
mk.setup("KintsuRevenant", HEX, GLOW, px_height=1014, height=4.2, texel=0.05, seed=61, grain=0.4)
rnd = random.Random(21)
TAU = math.tau
SIDES = (("L", 1), ("R", -1))
T, H, O = "Torso_Grp", "Head_Grp", "Orbit_Grp"
mk.group(T, (0, 0, 420))
mk.group(H, (0, 10, 590), T)
mk.group(O, (0, 0, 620))
HUB = (0, 190, 372)  # attache des queues


def up(z, x=0, y=0):
    return ck.frame((x, y, z), (0, 0, 1), up=(0, 1, 0))


def ray(o, d):
    """Point de la surface déjà construite, en pixels ; None si rien."""
    u = vk.S["u"]
    bpy.context.view_layer.update()
    ok, p, *_ = bpy.context.scene.ray_cast(bpy.context.evaluated_depsgraph_get(), Vector(o) * u, Vector(d))
    return p / u if ok else None


def front(x, z, lift=0.0):
    p = ray((x, -900, z), (0, 1, 0))
    return None if p is None else (x, p.y - lift, z)


def flank(sx, y, z, lift=0.0):
    p = ray((900 * sx, y, z), (-sx, 0, 0))
    return None if p is None else (p.x + lift * sx, y, z)


def seam(name, grp, pts, r, col, glow=None):
    """Trait posé sur la surface : fêlure d'or ou peinture."""
    pts = [p for p in pts if p]
    if len(pts) > 1:
        rs = [r * 0.35] + [r] * (len(pts) - 2) + [r * 0.35]
        mk.tube(name, pts, rs, col, grp, sides=4, sub=1, smooth=False, glow=glow)


def crack(name, grp, on, start, length, a, r=4.5, glow=None, forks=2):
    """Fêlure en zigzag ; on(u, v) -> point de la surface."""
    p, pts, steps = Vector(start), [], 5
    for i in range(steps + 1):
        pts.append(on(p.x, p.y))
        b = a + rnd.uniform(-0.75, 0.75)
        q = p + Vector((math.cos(b), math.sin(b))) * length / steps
        if forks and i in (1, 3):
            c = b + rnd.choice((-1, 1)) * 1.1
            seam(f"{name}f{i}", grp, [on(*(p + Vector((math.cos(c), math.sin(c))) * length * k)) for k in (0, 0.14, 0.26)], r * 0.75, "gold")
        p = q
    seam(name, grp, pts, r, "flame" if glow else "gold", glow)


def tassel(name, grp, p, s, cord=40):
    x, y, z = p
    mk.cbox(f"{name}c", (x, y, z - cord / 2), (s * 0.24, s * 0.24, cord), "red_dk", grp, ch=0)
    mk.ball(f"{name}b", (x, y, z - cord - s * 0.2), s * 0.42, "gold", grp, col_top="gold_lt", sub=1)
    ck.disc(f"{name}k", grp, up(z - cord - s * 0.95, x, y), s * 0.42, 0, s * 0.4, 6, "red", top="red_lt")
    pts = [(math.cos(i / 6 * TAU) * r + x, math.sin(i / 6 * TAU) * r + y, z - cord - h) for h, r in ((s * 0.8, s * 0.34), (s * 3.1, s * 0.6)) for i in range(6)]
    mk.hull(f"{name}t", pts, "red_dk", grp, col_top="red_lt")


# ================================================================ TORSE : corps sombre, plaques de porcelaine
mk.hull("Body", [(x * sx, y, z) for sx in (1, -1) for x, y, z in ((92, -120, 560), (112, -140, 430), (84, -110, 262), (60, -40, 230), (88, 130, 560), (112, 172, 420), (80, 176, 290), (60, 60, 610))], "ink", T, col_top="coal")
mk.hull("Neck", [(x * sx, y, z) for sx in (1, -1) for x, y, z in ((66, -110, 560), (60, -104, 640), (78, 70, 560), (64, 60, 660))], "ink", T, col_top="wine")
for i in range(5):  # cordes rouges du cou
    mk.cbox(f"NeckCord{i}", (-52 + 26 * i, -118 - 5 * (2 - abs(i - 2)), 590), (12, 16, 96), ("red_dk", "red")[i % 2], T, ch=3, rot=(8, 0, (i - 2) * 5))
# bas de robe
for _, sx in SIDES:
    for i, (x, w, z0, z1) in enumerate(((40, 60, 312, 196), (88, 44, 330, 176))):
        mk.cbox(f"Skirt{sx}{i}", (x * sx, -122 + 10 * i, (z0 + z1) / 2), (w, 30, z0 - z1), "bone", T, rot=(-6, 0, 0), ch=6, col_top="porc", taper=(1.12, 1))
        mk.cbox(f"SkirtG{sx}{i}", (x * sx, -132 + 10 * i, z1 + 8), (w * 0.96, 26, 12), "gold", T, rot=(-6, 0, 0), ch=2)
    mk.hull(f"SkirtS{sx}", [(x * sx, y, z) for x, y, z in ((104, -96, 340), (118, -60, 180), (106, 150, 350), (126, 128, 214), (92, -90, 330), (96, 130, 210), (92, 150, 340))], "bone", T, col_top="porc")
mk.cbox("SkirtB", (0, 178, 268), (150, 26, 130), "bone", T, rot=(8, 0, 0), ch=6, col_top="porc")
# plastron et dos : plaques décalées
for _, sx in SIDES:
    for i, (x, y, z, w, d, h, r) in enumerate(((70, -146, 508, 84, 40, 84, -8), (96, -138, 414, 56, 44, 104, 6), (62, 160, 520, 104, 44, 96, 6), (84, 176, 424, 74, 40, 92, -5), (104, 20, 540, 60, 210, 60, 0))):
        mk.cbox(f"Plate{sx}{i}", (x * sx, y, z), (w, d, h), "bone", T, rot=(0, 0, r * sx), ch=3, col_top="white")
    # grand col ouvert, pointes vers le haut
    for i, (a, b, c) in enumerate((((60, -152, 566), (146, -156, 560), (206, -124, 640)), ((120, -92, 556), (190, -60, 556), (246, -40, 620)), ((90, 120, 566), (178, 70, 556), (218, 110, 634)))):
        a, b, c = (Vector((p[0] * sx, p[1], p[2])) for p in (a, b, c))
        q = Vector((0, 34, -56))
        mk.hull(f"Collar{sx}{i}", [tuple(p) for p in (a, b, c, a + q, b + q, a + Vector((0, 40, 26)), b + Vector((0, 40, 20)))], "porc", T, col_top="white")
        mk.tube(f"CollarG{sx}{i}", [tuple(a + Vector((0, -4, 6))), tuple(b * 0.5 + a * 0.5 + Vector((0, -5, 2))), tuple(b + Vector((0, -4, 4))), tuple(c + Vector((0, -3, 2)))], [4, 7, 7, 2], "gold", T, sides=4, sub=1, smooth=False, col2="gold_lt")
    # flammes d'or au col
    mk.spike(f"CollarF{sx}", (150 * sx, -150, 552), (0.75 * sx, -0.1, 0.65), 120, 26, "gold", "gold_lt", T)


def heart(name, y, z, s, d):
    """Étoile d'or à huit pointes, cœur de braise."""
    F = ck.frame((0, y, z), (0, d, 0))
    for i in range(8):
        a = i / 8 * TAU + TAU / 4
        long = 1.0 if i % 2 == 0 else 0.76
        ck.spoke(f"{name}S{i}", T, F, s * 0.3, s * long, a, s * 0.62, 26, "gold_dk" if i % 2 else "gold", taper=0.02, top="gold_lt")
        ck.spoke(f"{name}E{i}", T, F, s * 0.12, s * long * 0.66, a, s * 0.4, 20, "red", off=10, taper=0.03, glow="ember")
    ck.disc(f"{name}D", T, F, s * 0.34, 8, 26, 8, "flame", glow="flame")
    ck.disc(f"{name}C", T, F, s * 0.17, 22, 36, 6, "core", glow="core")
    for i in range(4):
        ck.spoke(f"{name}R{i}", T, F, s * 0.1, s * 0.5, i / 4 * TAU, s * 0.1, 10, "core", off=24, taper=0.1, glow="core")


heart("Heart", -166, 408, 92, -1)
heart("HeartB", 196, 500, 74, 1)
mk.ball("Hub", (0, 214, 372), 40, "gold", T, col_top="gold_lt", sub=1)
mk.ball("HubIn", (0, 240, 376), 24, "white", T, sub=1)
for _, sx in SIDES:  # moustaches d'encre derrière les épaules
    mk.tube(f"Whisk{sx}", [(x * sx, y, z) for x, y, z in ((120, 110, 560), (196, 170, 590), (226, 190, 680), (176, 180, 736), (150, 172, 690))], [15, 14, 11, 7, 2], "ink", T, sides=5, smooth=False, col2="coal")

# ================================================================ TÊTE
mk.hull("Skull", [(x * sx, y, z) for sx in (1, -1) for x, y, z in ((148, -52, 700), (112, -118, 764), (72, -108, 806), (96, 10, 838), (92, 20, 606), (58, -150, 612), (52, -172, 724), (120, 60, 800), (110, 70, 660))], "porc", H, col_top="white")
mk.hull("Muzzle", [(x * sx, y, z) for sx in (1, -1) for x, y, z in ((58, -120, 706), (30, -170, 722), (64, -120, 604), (24, -300, 636), (26, -300, 612), (18, -282, 592), (50, -120, 582))], "bone", H, col_top="white")
mk.hull("Jaw", [(x * sx, y, z) for sx in (1, -1) for x, y, z in ((44, -110, 590), (40, -120, 560), (14, -264, 578), (12, -258, 566))], "ink", H, col_top="coal")
mk.hull("Nose", [(x * sx, y, z) for sx in (1, -1) for x, y, z in ((20, -296, 644), (22, -312, 628), (10, -312, 608), (18, -290, 612))], "ink", H, col_top="ash")
for i, (x, y, z, w, d, h) in enumerate(((0, 40, 790, 200, 110, 100), (0, 96, 740, 176, 80, 110), (0, 72, 668, 206, 100, 74), (0, 120, 690, 130, 60, 96), (0, 10, 838, 110, 110, 40))):  # arrière du crâne en blocs
    mk.cbox(f"Back{i}", (x, y, z), (w, d, h), "bone", H, ch=4, col_top="porc")
for _, sx in SIDES:
    mk.hull(f"Cheek{sx}", [(x * sx, y, z) for x, y, z in ((96, -122, 690), (150, -60, 720), (204, -10, 668), (118, -84, 622), (92, -60, 620), (110, 20, 690))], "porc", H, col_top="white")
    mk.hull(f"Cheek2{sx}", [(x * sx, y, z) for x, y, z in ((80, -96, 640), (124, -40, 650), (158, 10, 600), (90, -60, 588), (70, -20, 590))], "bone", H, col_top="porc")
    mk.hull(f"Brow{sx}", [(x * sx, y, z) for x, y, z in ((20, -186, 716), (112, -136, 742), (142, -84, 758), (96, -112, 786), (26, -150, 776), (60, -100, 740))], "white", H)
    # oreilles
    E = [Vector((x * sx, y, z)) for x, y, z in ((40, -40, 800), (128, -20, 776), (128, 46, 780), (52, 40, 810), (98, -4, 918))]
    mk.hull(f"Ear{sx}", [tuple(p) for p in E], "porc", H, col_top="white")
    m = (E[0] + E[1]) / 2
    mk.hull(f"EarIn{sx}", [tuple(p) for p in (m.lerp(E[0], 0.62) + Vector((0, -7, 8)), m.lerp(E[1], 0.62) + Vector((0, -7, 8)), m.lerp(E[4], 0.8) + Vector((0, -10, 0)), m + Vector((0, 24, 20)))], "wine", H, col_top="red_lt")

for _, sx in SIDES:  # yeux, peintures rouges, fêlures : posés sur la surface
    rim = [front(x * sx, z) for x, z in ((22, 654), (62, 636), (110, 662), (138, 716), (78, 706))]
    mk.hull(f"EyeR{sx}", [(p[0], p[1] + dy, p[2]) for p in rim for dy in (-4, 14)], "wine", H)
    eye = [front(x * sx, z) for x, z in ((34, 660), (64, 646), (102, 670), (124, 704), (74, 696))]
    mk.hull(f"Eye{sx}", [(p[0], p[1] + dy, p[2]) for p in eye for dy in (-3, 12)], "ember", H, glow="ember")
    lit = [front(x * sx, z) for x, z in ((56, 666), (78, 667), (96, 684), (74, 684))]
    mk.hull(f"EyeC{sx}", [(p[0], p[1] + dy, p[2]) for p in lit for dy in (-4, 12)], "core", H, glow="core")
    for i, path in enumerate((((30, 640), (24, 672), (34, 706), (28, 742)), ((60, 716), (86, 734), (112, 742), (132, 764)), ((44, 740), (62, 764), (58, 792)), ((112, 660), (136, 676), (160, 684)), ((104, 640), (124, 648), (142, 646)))):
        seam(f"Mark{sx}{i}", H, [front(x * sx, z, 1) for x, z in path], 8, "red")
seam("MarkF1", H, [front(x, z, 1) for x, z in ((0, 700), (-16, 734), (0, 758), (-4, 796))], 10, "red_lt")
seam("MarkF2", H, [front(x, z, 1) for x, z in ((0, 700), (17, 728), (10, 752), (0, 768))], 10, "red_lt")
for i, (x, z, a) in enumerate(((-90, 780, -0.6), (84, 640, 2.4), (-20, 640, 1.3))):
    crack(f"HCrack{i}", H, lambda u, v: front(u, v, 1), (x, z), 90, a, 3.2)

# cornes, bagues d'or, cerceau, médaillon
RING_Y = 30
for _, sx in SIDES:
    horn = [(x * sx, y, z) for x, y, z in ((92, 40, 806), (152, 44, 800), (212, 40, 842), (232, 34, 902), (206, 30, 960), (164, 30, 984))]
    P = [Vector(p) for p in mk.spline(horn, 3)]
    n = len(P) - 1
    for i in range(n):  # corne en anneaux de blocs
        a, b = P[i], P[i + 1]
        w = 60 - 26 * i / n + 5 * (i % 2)
        d = (b - a).normalized()
        rot = (0, -math.degrees(math.atan2(d.z, d.x)), 0)
        mk.cbox(f"Horn{sx}{i}", tuple((a + b) / 2), ((b - a).length * 1.25, w, w), ("ink", "coal", "ash")[i % 3], H, rot=rot, ch=w * 0.2, col_top="ash")
    for i, k in enumerate((0.2, 0.62, 0.92)):
        j = k * n
        a, b = P[int(j)], P[min(n, int(j) + 1)]
        p, d = a.lerp(b, j - int(j)), (b - a).normalized()
        F = ck.frame(tuple(p), tuple(d), up=(0, 1, 0))
        r = 41 - 17 * k
        ck.disc(f"Band{sx}{i}", H, F, r, -9, 9, 10, "gold", top="gold_lt")
        ck.disc(f"BandB{sx}{i}", H, F, r + 5, -3, 3, 10, "gold_dk")
    # pendeloque
    mk.cbox(f"TagC{sx}", (236 * sx, 32, 846), (6, 6, 60), "gold_dk", H, ch=0)
    mk.cbox(f"Tag{sx}", (236 * sx, 32, 796), (26, 26, 56), "gold", H, ch=6, col_top="gold_lt")
    mk.cbox(f"TagD{sx}", (236 * sx, 32, 760), (16, 16, 16), "gold_lt", H, ch=3, rot=(0, 45, 0))
arcs = [(164 * math.cos(a), RING_Y, 984 + 34 * math.sin(a)) for a in (i / 10 * math.pi for i in range(11))]
mk.tube("Ring", arcs, 9, "wood_lt", H, sides=5, sub=1, smooth=False)
mk.cbox("RingK", (0, RING_Y, 1016), (34, 30, 26), "gold", H, ch=5, col_top="gold_lt")
F = ck.frame((0, RING_Y, 960), (0, -1, 0))
mk.cbox("MedC", (0, RING_Y, 996), (8, 8, 34), "gold_dk", H, ch=0)
ck.disc("Med", H, F, 27, -8, 8, 8, "gold", top="gold_lt")
ck.disc("MedI", H, F, 17, 6, 12, 8, "gold_dk")
ck.disc("MedG", H, F, 9, 10, 16, 6, "flame", glow="flame")
mk.cbox("MedT", (0, RING_Y, 922), (12, 12, 24), "gold_lt", H, ch=3)

# ================================================================ BRAS ET PATTES
for key, sx in SIDES:
    G = f"Arm{key}_Grp"
    mk.group(G, (150 * sx, -60, 520), T)
    spec = (  # manche de porcelaine en gradins : (x, y, z, l, p, h, inclinaison)
        (160, -58, 520, 104, 170, 84, 6), (172, -66, 446, 112, 180, 84, 2), (166, -72, 372, 100, 164, 80, -2), (172, -86, 300, 112, 168, 92, -3), (168, -92, 216, 96, 140, 92, -2),
    )
    for i, (x, y, z, w, d, h, r) in enumerate(spec):
        mk.cbox(f"Arm{key}{i}", (x * sx, y, z), (w, d, h * 1.06), "bone", G, rot=(r, 0, 2 * sx * (-1) ** i), ch=4, col_top="white" if i % 2 == 0 else "porc", taper=(0.9, 0.92))
    for i, (x, y, z, w, d, h) in enumerate(((206, -110, 486, 40, 84, 96), (214, -40, 400, 34, 96, 70), (212, -112, 318, 36, 80, 110), (206, -30, 246, 30, 80, 80), (150, -164, 452, 74, 30, 70), (166, -170, 300, 70, 26, 96))):
        mk.cbox(f"ArmP{key}{i}", (x * sx, y, z), (w, d, h), "porc", G, ch=3, col_top="white", rot=(0, (4 if i % 2 else -4) * sx, 0))
    for i, (a, b, c, t) in enumerate((((120, -150, 556), (236, -120, 520), (250, -60, 566), 60), ((130, -160, 470), (246, -140, 440), (256, -60, 486), 54), ((128, -168, 392), (244, -150, 352), (250, -60, 404), 50), ((116, -170, 306), (232, -152, 262), (238, -50, 318), 50))):
        q = [Vector((p[0] * sx, p[1], p[2])) for p in (a, b, c)]
        k = Vector((-10 * sx, 30, -t))
        mk.hull(f"Scale{key}{i}", [tuple(p) for p in q + [q[0] + k, q[1] + k * 0.7, q[2] + k * 0.7]], "bone", G, col_top="white")
        mk.tube(f"ScaleG{key}{i}", [tuple(q[0] + Vector((0, -2, 2))), tuple(q[1] + Vector((3 * sx, -3, 2))), tuple(q[2] + Vector((3 * sx, 0, 2)))], [2, 5, 2], "gold", G, sides=4, sub=1, smooth=False, col2="gold_lt")
    mk.cbox(f"Cuff{key}", (168 * sx, -92, 168), (104, 146, 14), "gold", G, ch=4, col_top="gold_lt")
    mk.cbox(f"Hand{key}", (166 * sx, -98, 128), (66, 90, 74), "ink", G, ch=10, col_top="ash")
    for i in range(3):
        mk.cbox(f"Fing{key}{i}", ((142 + 24 * i) * sx, -136, 92), (19, 30, 60), "coal", G, ch=4, rot=(16, 0, 0))
        mk.spike(f"Claw{key}{i}", ((142 + 24 * i) * sx, -142, 68), (0, 0.15, -1), 46, 18, "ink", "ash", G)
    for i, (y, z, a) in enumerate(((-60, 520, -1.2), (-110, 400, -1.9), (-50, 330, -1.3), (-120, 280, 1.2))):
        crack(f"ACr{key}{i}", G, lambda u, v: flank(sx, u, v, 1), (y, z), 150, a, 5, "flame" if i == 1 else None)
    for i, (x, z, a) in enumerate(((168, 500, -1.4), (150, 330, -1.9), (190, 250, 2.0))):
        crack(f"AFr{key}{i}", G, lambda u, v: front(u * sx, v, 1), (x, z), 130, a, 5, "flame" if i == 0 else None)
    # joyau et pompon d'épaule
    J = ck.frame((236 * sx, -96, 420), (sx, 0, 0))
    ck.disc(f"Jewel{key}", G, J, 34, -8, 10, 4, "gold", top="gold_lt")
    ck.disc(f"JewelI{key}", G, J, 18, 8, 18, 4, "red_lt")
    tassel(f"ArmT{key}", G, (240 * sx, -96, 392), 26, 30)
    # pattes arrière
    G = f"LegB{key}_Grp"
    mk.group(G, (66 * sx, 80, 300), T)
    for i, (x, y, z, w, d, h, r) in enumerate(((62, 92, 270, 84, 130, 130, 8), (60, 112, 176, 66, 92, 100, -16), (60, 116, 104, 50, 62, 90, 10), (60, 86, 40, 62, 92, 44, 0))):
        mk.cbox(f"Leg{key}{i}", (x * sx, y, z), (w, d, h), "bone" if i % 2 == 0 else "porc", G, rot=(r, 0, 0), ch=3, col_top="white")
    G2 = f"LegF{key}_Grp"
    mk.group(G2, (44 * sx, -50, 280), T)
    for i, (x, y, z, w, d, h, r) in enumerate(((46, -56, 236, 62, 86, 110, 4), (46, -60, 140, 48, 62, 110, -5), (46, -62, 66, 42, 50, 70, 4), (46, -78, 22, 56, 84, 42, 0))):
        mk.cbox(f"LegF{key}{i}", (x * sx, y, z), (w, d, h), "bone" if i % 2 else "porc", G2, rot=(r, 0, 0), ch=3, col_top="white")
    for g, x, y in ((G, 60, 34), (G2, 46, -124)):
        for i in (-1, 0, 1):
            mk.spike(f"Toe{key}{y}{i}", ((x + 17 * i) * sx, y + 8, 18), (0, -1, -0.32), 36, 15, "ink", "ash", g)
    crack(f"LCr{key}", G2, lambda u, v: front(u * sx, v, 1), (46, 260), 170, -1.6, 4, "flame")

# pompons du plastron
mk.group("HangF_Grp", (0, -170, 380), T)
for i, (x, z, s) in enumerate(((78, 380, 24), (-78, 380, 24), (38, 332, 20), (-38, 332, 20), (112, 350, 20), (-112, 350, 20))):
    tassel(f"ChestT{i}", "HangF_Grp", (x, -188, z), s, 24)


# ================================================================ NEUF QUEUES
def tail(name, grp, pts, w):
    """Queue de renard : mèches noires, ventre rouge, braises, liseré clair, pointe en crochet."""
    P = [Vector(p) for p in mk.spline(pts, 3)]
    n = len(P)
    girth = [w * (0.34 + 0.66 * math.sin(min(1, i / (n - 1) / 0.46) * math.pi / 2)) * max(0, 1 - max(0, (i / (n - 1) - 0.42) / 0.58)) ** 0.9 + 1.5 for i in range(n)]
    side = None
    frames = []
    for i in range(n):
        d = (P[min(i + 1, n - 1)] - P[max(i - 1, 0)]).normalized()
        if side is None:
            side = d.cross(Vector((0, 0, 1))).normalized()
        side = (side - d * side.dot(d)).normalized()
        frames.append((d, side, side.cross(d)))
    # face « creuse » de la courbe : là où brûlent les braises
    bow = P[n // 2] - (P[0] + P[-1]) / 2

    def strand(tag, a, off, thick, col, col2, i0, i1, glow=None, sides=5, twist=0.0, wave=0.0):
        pts, rs = [], []
        for i in range(i0, i1 + 1, 1):
            d, s, u = frames[i]
            k = (i - i0) / max(1, i1 - i0)
            b = a + twist * k + wave * math.sin(k * 9)
            pts.append(tuple(P[i] + (s * math.cos(b) + u * math.sin(b)) * girth[i] * off))
            rs.append(max(0.8, girth[i] * thick * math.sin(math.pi * (0.12 + 0.88 * k) if i1 < n - 1 else math.pi / 2)))
        mk.tube(f"{name}{tag}", pts, rs, col, grp, sides=sides, sub=1, smooth=False, col2=col2, glow=glow)

    d, s, u = frames[n // 2]
    inner = math.atan2(-bow.dot(u), -bow.dot(s))
    strand("m", 0, 0, 0.8, "ink", "coal", 0, n - 1, sides=6)
    for i in range(4):
        strand(f"k{i}", inner + math.pi + (i - 1.5) * 0.72, 0.52, 0.5, ("ink", "coal", "ash", "ink")[i], ("coal", "wine")[i % 2], 0, n - 1 - i % 2, wave=0.1)
    strand("r0", inner - 0.55, 0.55, 0.52, "red_dk", "red_lt", 1, n - 1, wave=0.1)
    strand("r1", inner + 0.55, 0.55, 0.52, "wine", "red", 1, n - 1, wave=-0.1)
    strand("e0", inner, 0.94, 0.2, "ember", "ember", n // 4, n - 2, "ember", 4, 0.5, 0.35)
    strand("e1", inner + 1.1, 1.0, 0.11, "flame", "flame", n // 3, n - 3, "flame", 4, -0.8, 0.3)
    strand("b0", inner + math.pi + 0.36, 1.0, 0.13, "red", "red_lt", n // 6, n - 2, None, 4, 0.3, 0.2)
    strand("b1", inner + math.pi - 0.8, 1.0, 0.1, "ember", "ember", n // 3, n - 3, "ember", 4, 0.5, 0.3)
    strand("g", inner - 1.2, 0.98, 0.12, "gold", "gold_lt", n // 5, n - 1, None, 4, 0.4)
    for i in range(3):  # langues qui se détachent
        j = int(n * (0.5 + 0.13 * i))
        d, s, u = frames[j]
        b = inner + (i - 1) * 0.6
        o = s * math.cos(b) + u * math.sin(b)
        mk.spike(f"{name}s{i}", tuple(P[j] + o * girth[j] * 0.75), tuple(o * 0.62 + d), girth[j] * 1.5, girth[j] * 0.5, ("red_dk", "red", "ink")[i], ("flame", "red_lt", "red")[i], grp)


for key, sx in SIDES:
    mk.group(f"Wing{key}_Grp", (26 * sx, 196, 392), T)
    mk.group(f"Low{key}_Grp", (30 * sx, 196, 350), T)

    def P(*pts):
        return [(HUB[0] + 14 * sx, HUB[1] - 20, HUB[2])] + [(x * sx, y, z) for x, y, z in pts]

    tail(f"Ta{key}", f"Wing{key}_Grp", P((70, 330, 450), (150, 470, 620), (236, 540, 800), (360, 570, 900), (480, 540, 880), (540, 490, 790), (500, 460, 720), (450, 450, 730)), 82)
    tail(f"Tb{key}", f"Wing{key}_Grp", P((130, 310, 410), (290, 420, 480), (400, 480, 620), (510, 480, 720), (620, 430, 690), (660, 390, 600), (616, 370, 540), (570, 366, 556)), 84)
    tail(f"Tc{key}", f"Low{key}_Grp", P((150, 320, 340), (320, 440, 330), (450, 500, 420), (570, 480, 480), (664, 430, 430), (680, 396, 340), (630, 380, 300), (590, 380, 326)), 80)
    tail(f"Td{key}", f"Low{key}_Grp", P((110, 330, 280), (240, 460, 180), (380, 530, 170), (500, 520, 240), (590, 470, 210), (610, 430, 130), (560, 420, 90), (520, 420, 116)), 74)
mk.group("Tail_Grp", (0, 196, 372), T)
tail("Tm", "Tail_Grp", [(0, 172, 372), (0, 350, 330), (4, 520, 250), (0, 680, 270), (-6, 800, 390), (0, 810, 540), (4, 730, 620), (0, 650, 600), (0, 640, 550)], 88)


# ================================================================ ORBITE : lanternes, talismans, feuilles d'érable, rubans de feu
def lantern(name, p, s):
    x, y, z = p
    F = up(z, x, y)
    ck.disc(f"{name}r0", O, F, s * 0.98, s * 1.0, s * 1.2, 6, "wood", top="wood_lt")
    ck.disc(f"{name}r1", O, F, s * 0.6, s * 1.18, s * 1.42, 6, "wood", top="wood_lt")
    mk.cbox(f"{name}h", (x, y, z + s * 1.62), (s * 0.16, s * 0.16, s * 0.5), "gold_dk", O, ch=0)
    ck.disc(f"{name}b", O, F, s * 0.86, -s * 1.1, -s * 0.92, 6, "wood", top="wood_lt")
    ck.disc(f"{name}g", O, F, s * 0.6, -s * 0.92, s, 6, "flame", glow="flame")
    ck.disc(f"{name}c", O, F, s * 0.66, -s * 0.34, s * 0.42, 6, "core", glow="core")
    for q in range(6):
        a = q / 6 * TAU
        mk.cbox(f"{name}p{q}", (x + s * 0.72 * math.cos(a), y + s * 0.72 * math.sin(a), z), (s * 0.15, s * 0.15, s * 2), "wood_lt", O, ch=0, rot=(0, 0, math.degrees(a)))
    for k in (-0.4, 0.45):
        ck.hoop(f"{name}l{k}", O, F, s * 0.7, s * 0.04, s * 0.05, 6, "wood", w=s * k)
    tassel(f"{name}t", O, (x, y, z - s * 1.1), s * 0.42, s * 0.3)


for i, (a, r, z, s) in enumerate(((222, 420, 830, 40), (322, 430, 800, 38), (118, 400, 930, 36), (52, 410, 900, 38))):
    lantern(f"Lan{i}", (r * math.cos(math.radians(a)), r * math.sin(math.radians(a)), z), s)
for i in range(7):  # talismans : papier courbé, cercle et traits rouges
    a, r, z = i / 7 * TAU + 0.35, rnd.uniform(390, 470), rnd.uniform(420, 520) if i % 2 else rnd.uniform(850, 930)
    c = Vector((r * math.cos(a), r * math.sin(a), z))
    R = Matrix.Rotation(a + math.pi / 2 + rnd.uniform(-0.4, 0.4), 3, "Z") @ Matrix.Rotation(rnd.uniform(-0.35, 0.35), 3, "Y") @ Matrix.Rotation(rnd.uniform(-0.3, 0.3), 3, "X")
    rot = tuple(math.degrees(v) for v in R.to_euler())
    for k in (-1, 0, 1):
        mk.cbox(f"Tal{i}{k}", tuple(c + R @ Vector((0, 7 * abs(k), 31 * k))), (46, 5, 33), "paper_dk" if k else "paper", O, rot=rot, ch=0, col_top="paper")
    F = ck.frame(tuple(c + R @ Vector((0, -4, 12))), tuple(R @ Vector((0, -1, 0))), up=tuple(R @ Vector((0, 0, 1))))
    ck.hoop(f"TalO{i}", O, F, 11, 3, 2, 8, "red")
    for k, (x, z, w, h) in enumerate(((0, 12, 7, 7), (0, -14, 5, 20), (8, -26, 14, 5), (-8, -36, 14, 5), (0, 32, 22, 5))):
        mk.cbox(f"TalS{i}{k}", tuple(c + R @ Vector((x, -5 + 4 * (abs(z) > 20), z))), (w, 5, h), "red", O, rot=rot, ch=0)
for i in range(12):  # feuilles
    a, r, z, s = i / 12 * TAU + rnd.uniform(-0.2, 0.2), rnd.uniform(400, 500), rnd.uniform(480, 960), rnd.uniform(20, 32)
    c, nrm = Vector((r * math.cos(a), r * math.sin(a), z)), Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-0.6, 0.6)))
    F = ck.frame(tuple(c), tuple(nrm), up=(0.2, 0.3, 1))
    for q, (b, k) in enumerate(((0.5, 1), (0.22, 0.86), (0.78, 0.86), (-0.02, 0.6), (1.02, 0.6))):
        ck.spoke(f"Leaf{i}{q}", O, F, 0, s * k, b * math.pi, s * 0.5, 5, ("red", "red_lt", "red_dk")[i % 3], taper=0.05, top="red_lt")
for i in range(2):  # rubans de feu
    b = i / 2 * TAU + 0.9
    pts = [((455 + 26 * math.sin(q * 5)) * math.cos(b + q * 2.1), (455 + 26 * math.sin(q * 5)) * math.sin(b + q * 2.1), (300 if i else 930) + 50 * math.sin(q * 4 + i)) for q in (j / 18 for j in range(19))]
    mk.tube(f"Rib{i}", pts, [1.2 + 4.5 * math.sin(math.pi * j / 18) for j in range(19)], "flame", O, sides=4, sub=1, smooth=False, glow="flame")

wk.run(OUT, "kintsu_revenant.blend", RENDER, ANIM, H, None,
       sway=(("ArmL_Grp", 6, 0, 1), ("ArmR_Grp", -6, 0, 1), ("WingL_Grp", 6, 1, 1), ("WingR_Grp", -6, 1, 1), ("LowL_Grp", 5, 1, 1), ("LowR_Grp", -5, 1, 1), ("Tail_Grp", 7, 0, 1), ("HangF_Grp", 5, 0, 1)),
       spin=(O,), glow="flame", fx="ember")
