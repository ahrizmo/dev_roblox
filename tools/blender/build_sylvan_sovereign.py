"""Sylvan-Sovereign (monstre payant) : grand cerf d'os blanc, ramure de cerisier en fleurs à quatre lanternes, manteau de
feuilles fleuri, losange d'or au poitrail, sabots et queue de lumière menthe.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_sylvan_sovereign.py -- --out assets\\monsters\\sylvan_sovereign [--norender] [--noanim]
Coordonnées en pixels des vues de face et de côté de la planche agrandies 2 fois (sol à 0) ; exporté par export_monster_mesh.py (échelle 2.5).
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
import world_kit as wk  # noqa: E402
from mathutils import Vector  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/sylvan_sovereign")
HEX = {"fur": "cdbfae", "fur_lt": "f0e8da", "fur_dk": "9c8c7c", "fur_sh": "7a6b60", "ink": "3a2c2a",
       "leaf": "2f6b38", "leaf_lt": "56994a", "leaf_dk": "17402c", "leaf_mid": "24573a", "vine": "4a7d34", "vine_dk": "2e5a2c",
       "wood": "5a382c", "wood_lt": "825440", "wood_dk": "3a231f",
       "pink": "f29ab8", "pink_lt": "ffd0dc", "pink_dk": "d8708f", "white": "fff0f0",
       "gold": "d8952a", "gold_lt": "ffd46a", "gold_dk": "8f5618", "iron": "5b3a1e", "iron_lt": "94622a", "sash": "cdbd6a", "sash_lt": "eee3a0"}
GLOW = {"mint": ("5cf0bc", 1.4), "pale": ("d4ffee", 1.6), "lamp": ("ffc247", 1.8)}
mk.setup("SylvanSovereign", HEX, GLOW, px_height=545, height=4.2, texel=0.05, seed=61, grain=0.4)
rnd = random.Random(12)
TAU = math.tau
T, H, O = "Torso_Grp", "Head_Grp", "Orbit_Grp"
mk.group(T, (0, 0, 190))
mk.group(H, (0, -150, 252), T)
mk.group(O, (0, 0, 200))
LEGS = {"FL": (60, -112, 168), "FR": (-60, -112, 168), "BL": (62, 122, 178), "BR": (-62, 122, 178)}
for key, p in LEGS.items():
    mk.group(f"Leg{key}_Grp", p, T)
TAIL = [(0, 160, 196), (0, 236, 142), (0, 330, 92)]
for i, p in enumerate(TAIL):
    mk.group(f"Tail{i}_Grp", p, T if i == 0 else f"Tail{i - 1}_Grp")
LAMPS = {"AL": (206, -128, 372), "AR": (-206, -128, 372), "BL": (292, -104, 412), "BR": (-292, -104, 412)}
for key, p in LAMPS.items():
    mk.group(f"Lamp{key}_Grp", p, H)


def box(name, grp, c, s, col, top=None, rot=(0, 0, 0), ch=None, glow=None, taper=(1, 1)):
    mk.cbox(name, c, s, col, grp, rot=rot, ch=min(s) * 0.1 if ch is None else ch, col_top=top, glow=glow, taper=taper)


def beam(name, grp, p, q, w, h, col, top=None, over=1.1, glow=None):
    p, q = Vector(p), Vector(q)
    rot = tuple(math.degrees(v) for v in (q - p).to_track_quat("X", "Z").to_euler())
    box(name, grp, tuple((p + q) / 2), ((q - p).length * over, w, h), col, top, rot, glow=glow)


def flower(name, grp, p, n, r, petals=5):
    """Fleur en blocs : pétales carrés, cœur d'or."""
    n = Vector(n).normalized()
    _, s, t = mk._frame(n, (0, 0, 1) if abs(n.z) < 0.9 else (0, 1, 0))
    p, a0 = Vector(p), rnd.uniform(0, TAU)
    for i in range(petals):
        a = a0 + i / petals * TAU
        d, w = s * math.cos(a) + t * math.sin(a), s * math.sin(a) - t * math.cos(a)
        pts = [p + d * r * u + w * r * v + n * r * z for u, v, z in ((0.1, 0.12, 0), (0.1, -0.12, 0), (0.55, 0.36, 0.12), (0.55, -0.36, 0.12), (0.98, 0.22, 0.24), (0.98, -0.22, 0.24))]
        c = rnd.choice(("pink", "pink", "pink_lt"))
        mk.add(f"{name}P{i}", [tuple(q) for q in pts] + [tuple(p + d * r * 0.5 - n * r * 0.1)],
               [[0, 1, 3, 2], [2, 3, 5, 4], [1, 0, 6], [0, 2, 6], [3, 1, 6], [2, 4, 6], [5, 3, 6], [4, 5, 6]], grp,
               cols=[[mk.mix(c, "pink_dk", 0.35)] * 2 + [c] * 2, [c, c, mk.mix(c, "white", 0.5), mk.mix(c, "white", 0.5)]] + [["pink_dk"] * 3] * 6)
    q = p + n * r * 0.14
    box(f"{name}H", grp, tuple(q), (r * 0.36,) * 3, "gold", "gold_lt", rot=tuple(math.degrees(v) for v in n.to_track_quat("Z", "Y").to_euler()), ch=0)


def leaf(name, grp, p, d, n, ln, w, tone=None):
    c = tone or rnd.choice((("leaf_mid", "leaf"), ("leaf", "leaf_lt"), ("leaf_dk", "leaf"), ("leaf_dk", "leaf_mid"), ("leaf", "leaf_lt")))
    mk.leaf(name, p, d, n, ln, w, c[0], c[1], grp, thick=0.16, wide=0.4, bend=rnd.uniform(0, 0.12))


# ================================================================ CORPS : blocs d'os
for i, (y0, y1, z0, z1, w) in enumerate(((-178, -96, 118, 262, 104), (-110, 0, 126, 244, 112), (-14, 84, 134, 232, 104), (66, 168, 128, 238, 118))):
    box(f"Body{i}", T, (0, (y0 + y1) / 2, (z0 + z1) / 2), (w, y1 - y0, z1 - z0), "fur_dk", "fur", ch=14)
for sx in (1, -1):
    for i, (y, z, d, h) in enumerate(((-88, 142, 40, 34), (-50, 136, 36, 30), (-14, 140, 34, 26), (24, 146, 34, 26))):  # côtes en marches
        box(f"Rib{i}{sx}", T, (54 * sx, y, z), (18, d, h), "fur", "fur_lt", ch=3)
    for i, (y, z, s) in enumerate(((112, 206, 74), (146, 186, 54))):  # croupe
        box(f"Hip{i}{sx}", T, (46 * sx, y, z), (52, s, s * 0.9), "fur", "fur_lt", rot=(8, 0, 0), ch=8)

# ================================================================ PATTES : cuisse, canon, sabot de lumière, runes


def leg(key):
    x, y, z = LEGS[key]
    sx, back, g = (1 if x > 0 else -1), key[0] == "B", f"Leg{key}_Grp"
    if back:
        top, knee, hock, foot = (x + 8 * sx, y + 6, 182), (x + 14 * sx, y - 18, 128), (x + 14 * sx, y + 26, 84), (x + 14 * sx, y + 12, 30)
        w = (54, 74), (42, 44), (36, 38)
    else:
        top, knee, hock, foot = (x + 4 * sx, y - 4, 178), (x + 5 * sx, y - 6, 122), (x + 4 * sx, y + 2, 78), (x + 4 * sx, y - 10, 30)
        w = (50, 60), (42, 46), (36, 38)
    for i, (p, q) in enumerate(((top, knee), (knee, hock), (hock, foot))):
        p, q = Vector(p), Vector(q)
        m, d = (p + q) / 2, q - p
        box(f"Lg{key}{i}", g, tuple(m), (w[i][0], w[i][1], d.length * 1.2), "fur_dk" if i else "fur", "fur_lt" if i < 2 else "fur", rot=(math.degrees(math.atan2(d.y, -d.z)), 0, 0), ch=5)
    box(f"Kn{key}", g, (knee[0] + 2 * sx, knee[1] - 6, knee[2]), (46, 42, 32), "fur", "fur_lt", ch=5)
    # sabot de lumière, éclats qui montent sur le canon
    fx, fy = foot[0], foot[1] - 4
    for s in (-1, 1):
        mk.hull(f"Hf{key}{s}", [(fx + s * 14 + a * 12.5, b, c) for a in (-1, 1) for b, c in ((fy - 36, 0), (fy - 34, 14), (fy - 18, 32), (fy + 26, 32), (fy + 28, 0))], "mint", g, glow="mint" if s * sx > 0 else "pale")
    for i in range(9):
        a = i / 9 * TAU + 0.2
        c, s = math.cos(a), math.sin(a)
        m = max(abs(c), abs(s))
        h = rnd.uniform(22, 58)
        px, py = fx + c / m * 21, fy + 4 + s / m * 24
        mk.hull(f"Sh{key}{i}", [(px - 8 * abs(s) - 2, py - 8 * abs(c) - 2, 24), (px + 8 * abs(s) + 2, py + 8 * abs(c) + 2, 24), (px + c * 5, py + s * 5, 36), (px, py + rnd.uniform(-6, 10), 30 + h), (px + 7 * abs(s), py + 7 * abs(c), 40)], "mint", g, glow="mint" if i % 3 else "pale")
    # rune en spirale carrée sur la cuisse, trait brisé sur le canon
    rx, ry, rz = (x + (35 if back else 29.5) * sx + (0.5 if back else 0) * sx, y + (0 if back else -4), 174 if back else 158)
    s = 17 if back else 13
    path = [(0, 1), (0.85, 0.35), (0.85, -0.6), (0, -1.1), (-0.85, -0.5), (-0.8, 0.45), (0, 0.42), (0.3, 0), (0, -0.4)]
    for i, (p, q) in enumerate(zip(path, path[1:])):
        beam(f"Ru{key}{i}", g, (rx, ry + p[0] * s, rz + p[1] * s), (rx, ry + q[0] * s, rz + q[1] * s), 5, 4.5, "pale", glow="pale")
    cx = hock[0] + 19 * sx
    zig = [(knee[1] - 8, 124), (knee[1] + 6, 108), (hock[1] - 6, 96), (hock[1] + 4, 82), (foot[1] + 4, 64), (foot[1] + 10, 48)]
    for i, (p, q) in enumerate(zip(zig, zig[1:])):
        beam(f"Zg{key}{i}", g, (cx + (3 * sx if i < 2 else 0), *p), (cx + (3 * sx if i < 2 else 0), *q), 5, 4.5, "mint", glow="mint")
    for i in range(3):  # feuilles au talon
        leaf(f"Hl{key}{i}", g, (fx + (i - 1) * 14, fy + 26, 40 + 6 * i), (0.2 * (i - 1), 0.5, 1), (0, 1, 0), 34, 16)


for key in LEGS:
    leg(key)

# ================================================================ MANTEAU DE FEUILLES : rangs de tuiles, du bas vers le haut
n_leaf = 0


def coat(y, half, z0, z1, rows, per, ln, w, lean=0.35, a_max=1.45, flare=0.42):
    """Un tronçon du manteau, à l'abscisse y : rangs de feuilles qui pendent des deux flancs."""
    global n_leaf
    for r in range(rows):
        t = r / max(1, rows - 1)
        z, x = z0 + (z1 - z0) * t, half * math.cos(t * a_max)
        for sx in (1, -1):
            for i in range(per):
                yy = y + (i + 0.5 * (r % 2)) / per * 62 - 31 + rnd.uniform(-5, 5)
                n = Vector((sx * math.cos(t * a_max), 0.08, 0.35 + math.sin(t * a_max)))
                leaf(f"Co{n_leaf}", T, (x * sx, yy, z + rnd.uniform(-4, 4)), (flare * sx * (1 - 0.4 * t) + rnd.uniform(-0.12, 0.12), lean + rnd.uniform(-0.15, 0.2), -1 + 0.75 * t), n, ln * rnd.uniform(0.88, 1.15), w * rnd.uniform(0.9, 1.1))
                n_leaf += 1


# sous-couche sombre, pour ne jamais voir le vide entre deux feuilles
mk.hull("Under", [(x * k, y, z) for k in (-1, 1) for x, y, z in ((40, -176, 300), (74, -190, 240), (104, -150, 196), (100, -80, 190), (84, -20, 200), (30, -30, 262), (34, -110, 306), (96, -110, 230), (70, -186, 176))], "leaf_dk", T, col_top="leaf_mid")
mk.hull("Under2", [(x * k, y, z) for k in (-1, 1) for x, y, z in ((66, -40, 200), (62, 60, 198), (54, 160, 200), (22, -40, 260), (22, 60, 250), (18, 176, 232))], "leaf_dk", T, col_top="leaf_mid")
coat(-146, 124, 192, 300, 6, 3, 84, 42, 0.2, flare=0.85)
coat(-92, 132, 194, 292, 6, 3, 84, 42, 0.4, flare=0.85)
coat(-36, 106, 200, 272, 4, 3, 74, 38, 0.6, flare=0.6)
coat(24, 76, 204, 258, 3, 3, 60, 32, 0.8)
coat(84, 72, 206, 254, 3, 3, 58, 30, 0.9)
coat(142, 62, 200, 246, 3, 3, 56, 30, 1.1)
for r, (z, ry, ln) in enumerate(((176, -186, 70), (194, -196, 72), (222, -198, 70), (256, -192, 62), (284, -180, 50))):  # poitrail en éventail
    for i in range(9):
        a = (i - 4) / 4 * 1.25
        if abs(a) < 0.25 and r in (1, 2, 3, 4):
            continue
        k = (1.0, 1.05, 0.98, 0.86, 0.7)[r]
        x = 106 * k * math.sin(a)
        leaf(f"Ch{r}{i}", T, (x, ry + 66 * (1 - math.cos(a)), z), (0.55 * math.sin(a), -0.28 * math.cos(a), -1), (math.sin(a), -math.cos(a), 0.3), ln * rnd.uniform(0.9, 1.1), 36)
for i, (x, y, z) in enumerate(((0, -196, 160), (24, -190, 168), (-24, -190, 168))):  # pointe basse
    leaf(f"Pt{i}", T, (x, y, z), (0, 0.1, -1), (0, -1, 0.1), 66, 36)
for i in range(16):  # échine
    y = -120 + i * 19
    leaf(f"Sp{i}", T, (rnd.uniform(-16, 16), y, 298 - 0.2 * (y + 120) - (10 if y > 0 else 0)), (rnd.uniform(-0.5, 0.5), 1, 0.25), (0, -0.2, 1), 58, 32, ("leaf", "leaf_lt"))
for i, (x, y, z, n, r) in enumerate((
    (-116, -178, 236, (-0.6, -1, 0.3), 27), (-82, -196, 200, (-0.3, -1, 0.2), 20), (112, -178, 240, (0.6, -1, 0.3), 27), (82, -196, 204, (0.3, -1, 0.2), 21), (-54, -206, 168, (-0.1, -1, 0.1), 23), (56, -206, 168, (0.1, -1, 0.1), 22),
    (150, -128, 232, (1, -0.3, 0.4), 28), (154, -80, 206, (1, 0, 0.3), 25), (-150, -124, 230, (-1, -0.3, 0.4), 28), (-156, -76, 204, (-1, 0, 0.3), 25), (140, -30, 182, (1, 0.1, 0.2), 26), (-140, -30, 184, (-1, 0.1, 0.2), 26),
    (104, -66, 268, (0.8, 0, 0.8), 25), (-104, -70, 268, (-0.8, 0, 0.8), 25), (98, 14, 244, (0.9, 0, 0.7), 26), (-98, 14, 244, (-0.9, 0, 0.7), 26), (52, 30, 268, (0.4, 0, 1), 29), (-40, 48, 268, (-0.4, 0, 1), 27), (10, 6, 276, (0, 0, 1), 24),
    (92, 88, 232, (1, 0, 0.6), 23), (-92, 92, 232, (-1, 0, 0.6), 23), (30, 112, 258, (0.2, 0.2, 1), 25), (-24, 146, 250, (-0.2, 0.3, 1), 22), (62, 156, 234, (0.6, 0.4, 0.8), 22))):
    flower(f"Fl{i}", T, (x * (1.12 if abs(x) > 100 else 1), y, z), n, r * 1.2)

# ================================================================ LOSANGE D'OR
def rhomb(name, y, r, d, col, top=None, glow=None, k=0.86):
    mk.hull(name, [(0, y, 188 + r), (0, y, 188 - r), (r * k, y, 188), (-r * k, y, 188), (0, y - d * 0.4, 188), *[(a * r * 0.4, y - d, 188 + b * r * 0.46) for a in (-1, 1) for b in (-1, 1)], (0, y + 16, 188 + r * 0.8), (0, y + 16, 188 - r * 0.8), (r * k * 0.8, y + 16, 188), (-r * k * 0.8, y + 16, 188)], col, T, col_top=top, glow=glow)


rhomb("GemA", -212, 58, 12, "gold_dk", "gold")
rhomb("GemB", -222, 45, 10, "gold", "gold_lt")
rhomb("GemC", -232, 32, 10, "mint", glow="mint")
mk.hull("GemStar", [(0, -248, 212), (0, -248, 164), (-18, -246, 188), (18, -246, 188), (-4, -249, 192), (4, -249, 184), (0, -240, 188)], "pale", T, glow="pale")
for sx in (1, -1):
    for i, (x, z, s) in enumerate(((44, 206, 26), (58, 188, 22), (44, 170, 24))):  # maillons des côtés
        box(f"GemS{i}{sx}", T, (x * sx, -212, z), (s, 16, s * 0.8), "gold_dk" if i % 2 else "gold", "gold_lt", rot=(0, 45, 0), ch=3)
for i, (x, ln, c) in enumerate(((-13, 64, "sash"), (0, 88, "sash_lt"), (13, 70, "sash"))):
    box(f"Sash{i}", T, (x, -210 - i % 2 * 3, 144 - ln / 2), (13, 8, ln), "sash", c, ch=2)

# ================================================================ COU ET TÊTE
for i, (y, z, w, d, h) in enumerate(((-150, 262, 62, 70, 70), (-172, 296, 56, 62, 60), (-184, 326, 58, 60, 50))):
    box(f"Neck{i}", H, (0, y, z), (w, d, h), "fur_dk", "fur", rot=(14, 0, 0), ch=8)
for i in range(11):  # barbe en éclats sous la gorge
    x = (i - 5) * 9.5
    mk.spike(f"Beard{i}", (x, -204 + abs(x) * 0.45, 288 - (i % 3) * 14), (x * 0.006, -0.12, -1), 72 - abs(x) * 0.7 + (i % 2) * 14, 22, "fur_lt", "fur", H)
mk.hull("Skull", [(x * k, y, z) for k in (-1, 1) for x, y, z in ((42, -178, 372), (50, -176, 336), (40, -170, 306), (46, -236, 346), (34, -236, 366), (40, -238, 318), (26, -232, 300), (22, -196, 384), (20, -232, 376))], "fur", H, col_top="fur_lt")
mk.hull("Snout", [(x * k, y, z) for k in (-1, 1) for x, y, z in ((36, -226, 330), (30, -226, 298), (17, -300, 292), (19, -302, 270), (25, -230, 286), (15, -286, 262), (18, -240, 356), (12, -292, 300))], "fur", H, col_top="fur_lt")
mk.hull("Nose", [(x * k, y, z) for k in (-1, 1) for x, y, z in ((16, -306, 290), (8, -308, 274), (14, -292, 294), (6, -294, 272))], "ink", H)
box("Mouth", H, (0, -294, 264), (26, 14, 4), "ink", ch=0)
mk.hull("Leafmark", [(0, -243, 378), (0, -274, 326), (-12, -246, 356), (12, -246, 356), (0, -262, 350)], "leaf", H, col_top="leaf_lt")
for sx in (1, -1):
    mk.hull(f"Socket{sx}", [(x * sx, y, z) for x, y, z in ((14, -259, 330), (48, -226, 350), (49, -224, 330), (24, -254, 314), (36, -236, 316), (30, -238, 346))], "ink", H)
    mk.hull(f"Eye{sx}", [(x * sx, y, z) for x, y, z in ((18, -262, 328), (48, -232, 346), (48, -232, 334), (28, -256, 318), (34, -246, 340))], "mint", H, glow="mint")
    mk.hull(f"EyeS{sx}", [(x * sx, y, z) for x, y, z in ((27, -258.5, 331), (37, -249, 335), (37, -249, 326), (29, -257, 323), (32, -256, 329))], "pale", H, glow="pale")
    mk.hull(f"Brow{sx}", [(x * sx, y, z) for x, y, z in ((6, -262, 344), (10, -268, 334), (56, -226, 358), (56, -222, 350), (44, -224, 370), (12, -250, 366), (30, -252, 346))], "fur", H, col_top="fur_lt")
    for i, (x, y, z, dz) in enumerate(((48, -212, 316, -30), (50, -196, 322, -34), (42, -226, 304, -24))):  # joues en éclats
        mk.spike(f"Chk{i}{sx}", (x * sx, y, z), (0.45 * sx, 0.3, -1), 40, 20, "fur_lt", "fur", H)
    # oreille : cornet à trois plans, intérieur sombre
    mk.hull(f"Ear{sx}", [(x * sx, y, z) for x, y, z in ((42, -186, 362), (40, -178, 334), (72, -196, 376), (118, -176, 378), (90, -186, 340), (70, -168, 352), (96, -172, 368))], "fur", H, col_top="fur_lt")
    mk.hull(f"EarI{sx}", [(x * sx, y, z) for x, y, z in ((52, -196, 356), (54, -194, 344), (74, -201, 370), (106, -184, 373), (86, -194, 347), (74, -188, 356))], "fur_sh", H, col_top="wood_lt")

# ================================================================ RAMURE : blocs de bois, fleurs de cerisier en cubes
n_b = 0


def branch(sx, pts, w0, w1):
    global n_b
    P = [Vector((x * sx, y, z)) for x, y, z in pts]
    for i, (p, q) in enumerate(zip(P, P[1:])):
        w = w0 + (w1 - w0) * i / max(1, len(P) - 2)
        beam(f"Br{n_b}", H, p, q, w, w, "wood_dk" if i % 2 else "wood", "wood_lt", over=1.22)
        n_b += 1


def cluster(name, sx, c, r, n, size):
    """Bouquet de cubes roses, plus clairs au-dessus."""
    for i in range(n):
        z = 1 - 2 * (i + 0.5) / n
        a, q = i * 2.4, math.sqrt(1 - z * z)
        k = rnd.uniform(0.6, 1)
        s = size * rnd.uniform(0.6, 1.15)
        base = mk.mix("pink_dk", "pink", 0.5 + 0.5 * z) if z < 0 else mk.mix("pink", "pink_lt", rnd.uniform(0, 1))
        base = mk.shade(base, rnd.uniform(0.9, 1.06))
        box(f"{name}{i}", H, ((c[0] + r[0] * q * math.cos(a) * k) * sx, c[1] + r[1] * q * math.sin(a) * k, c[2] + r[2] * z * k), (s, s, s), base, mk.mix(base, "white", 0.3), rot=(0, 0, rnd.choice((0, 0, 12, -12))), ch=0)


for sx in (1, -1):
    branch(sx, ((26, -196, 366), (58, -190, 388), (96, -176, 398), (134, -160, 418), (160, -146, 446), (196, -134, 470), (214, -128, 496)), 32, 18)
    branch(sx, ((92, -176, 396), (132, -156, 390), (172, -140, 376), (214, -128, 378), (250, -118, 398), (276, -110, 430), (290, -104, 452)), 28, 17)
    branch(sx, ((134, -160, 420), (120, -166, 448), (112, -170, 478)), 18, 11)
    branch(sx, ((58, -192, 390), (52, -204, 412), (56, -208, 436)), 16, 10)
    branch(sx, ((214, -128, 380), (236, -140, 372), (262, -136, 388)), 15, 10)
    branch(sx, ((196, -134, 470), (232, -112, 470), (256, -90, 486)), 16, 11)
    cluster(f"CA{sx}", sx, (208, -122, 500), (66, 54, 38), 34, 31)
    cluster(f"CB{sx}", sx, (292, -104, 460), (44, 42, 36), 24, 27)
    cluster(f"CC{sx}", sx, (112, -170, 484), (18, 18, 24), 9, 18)
    cluster(f"CD{sx}", sx, (56, -208, 434), (18, 16, 28), 10, 16)
    cluster(f"CE{sx}", sx, (258, -86, 492), (26, 26, 20), 10, 21)
    cluster(f"CF{sx}", sx, (262, -138, 398), (18, 16, 14), 7, 17)
    for i, (x, y, z, n, r) in enumerate(((258, -152, 440, (0.2, -1, 0.1), 22), (176, -174, 478, (0, -1, 0.3), 20), (76, -208, 402, (0.2, -1, 0.3), 16), (124, -186, 446, (0.1, -1, 0.2), 15), (330, -120, 440, (0.8, -0.8, 0), 19), (236, -60, 500, (0.2, 1, 0.3), 20))):
        flower(f"AF{i}{sx}", H, (x * sx, y, z), n, r)
    for i, (x, y, z, ln) in enumerate(((152, -152, 372, 78), (164, -142, 366, 44), (138, -158, 380, 40), (232, -122, 378, 34), (186, -136, 366, 30), (104, -172, 384, 30), (272, -100, 410, 40), (246, -112, 392, 52))):  # lianes en blocs
        k, zz = 0, z
        while zz > z - ln:
            h = rnd.uniform(14, 24)
            box(f"Vi{i}{k}{sx}", H, (x * sx + rnd.uniform(-2, 2), y, zz - h / 2), (11 - k, 11 - k, h), "vine_dk" if k % 2 else "vine", "vine", ch=1.5)
            zz, k = zz - h * 0.94, k + 1
    for i, (x, y, z, d) in enumerate(((180, -148, 398, (0.4, -0.4, 1)), (232, -128, 398, (-0.2, -0.5, 1)), (96, -188, 410, (0.6, -0.6, 0.6)), (270, -120, 420, (1, -0.4, 0)), (226, -140, 470, (0.4, -1, -0.4)), (160, -160, 440, (-0.6, -0.8, 0.4)))):
        leaf(f"AL{i}{sx}", H, (x * sx, y, z), (d[0] * sx, d[1], d[2]), (0.2 * sx, -1, 0.4), 32, 17, ("leaf", "leaf_lt"))


def lamp(key, s):
    """Lanterne hexagonale : chapeau à deux étages, vitres lumineuses, montants, pointe."""
    x, y, z = LAMPS[key]
    g = f"Lamp{key}_Grp"
    ring = lambda r, h: [(x + math.cos(i / 6 * TAU + TAU / 12) * r * s, y + math.sin(i / 6 * TAU + TAU / 12) * r * s, z - h * s) for i in range(6)]  # noqa: E731
    for i in range(3):
        box(f"Lc{key}{i}", g, (x, y, z - (0.12 + 0.17 * i) * s), (0.13 * s, 0.06 * s, 0.16 * s) if i % 2 else (0.06 * s, 0.13 * s, 0.16 * s), "vine_dk" if i == 0 else "iron", "iron_lt", ch=0)
    mk.hull(f"Lt{key}", ring(0.14, 0.52) + ring(0.3, 0.68), "iron", g, col_top="iron_lt")
    mk.hull(f"Lr{key}", ring(0.32, 0.68) + ring(0.56, 0.88) + ring(0.54, 0.95), "iron", g, col_top="gold")
    mk.hull(f"Lg{key}", ring(0.36, 0.94) + ring(0.32, 1.5), "lamp", g, glow="lamp")
    for i in range(6):
        a = i / 6 * TAU + TAU / 12
        c, q = math.cos(a), math.sin(a)
        beam(f"Lp{key}{i}", g, (x + c * 0.42 * s, y + q * 0.42 * s, z - 0.92 * s), (x + c * 0.37 * s, y + q * 0.37 * s, z - 1.52 * s), 0.09 * s, 0.09 * s, "iron", "iron_lt", over=1)
    mk.hull(f"Lb{key}", ring(0.44, 1.48) + ring(0.42, 1.6) + ring(0.2, 1.74), "iron", g, col_top="gold")
    mk.hull(f"Le{key}", ring(0.12, 1.72) + ring(0.1, 1.86), "gold_dk", g)


for key in LAMPS:
    lamp(key, 58 if key[0] == "A" else 46)

# ================================================================ QUEUE : feuillage, fleurs, flammes menthe
SP = mk.spline([(0, 150, 204), (0, 200, 176), (0, 250, 136), (0, 310, 100), (0, 380, 78), (0, 450, 90), (0, 505, 134), (0, 528, 184)], 6)


def tail_at(t):
    f = t * (len(SP) - 1)
    i = min(int(f), len(SP) - 2)
    return SP[i].lerp(SP[i + 1], f - i), (SP[i + 1] - SP[i]).normalized()


def tail_grp(p):
    return f"Tail{0 if p.y < 236 else 1 if p.y < 330 else 2}_Grp"


for i in range(12):  # âme
    p, q = tail_at(i / 12)[0], tail_at((i + 1) / 12)[0]
    w = 56 * math.sin(math.pi * (0.24 + 0.7 * i / 12)) + 6
    beam(f"Tc{i}", tail_grp((p + q) / 2), p, q, w, w * 0.8, "leaf_dk", "leaf_mid")
for i in range(96):
    t = 0.02 + 0.93 * i / 96
    p, d = tail_at(t)
    a = i * 2.4
    side = Vector((1, 0, 0))
    out = side * math.cos(a) + d.cross(side) * -math.sin(a)
    r = 30 * math.sin(math.pi * (0.24 + 0.7 * t)) + 3
    k = math.sin(math.pi * (0.2 + 0.72 * t))
    leaf(f"Tl{i}", tail_grp(p), tuple(p + out * r), d + out * (rnd.uniform(0.4, 0.65) + 0.45 * t), out, 50 + 44 * k, 26 + 17 * k)
for i, (t, sx, r) in enumerate(((0.1, 0.4, 24), (0.24, -0.6, 22), (0.3, 0.9, 24), (0.5, 0.2, 27), (0.58, -0.8, 25), (0.64, 0.9, 30), (0.72, -0.1, 26), (0.78, 0.9, 24), (0.84, -0.8, 24), (0.9, 0.3, 20))):
    p, d = tail_at(t)
    up = d.cross(Vector((1, 0, 0))) * -1
    up = up if up.z > 0 else -up
    n = (up + Vector((sx, 0, 0))).normalized()
    flower(f"Tf{i}", tail_grp(p), tuple(p + n * (34 * math.sin(math.pi * (0.24 + 0.7 * t)) + 16)), n, r)


def ribbon(name, grp, pts, w, glow, flat=0.28, up=(0, 0, 1)):
    n = len(pts)
    mk.tube(name, pts, [0.6 + w * math.sin(math.pi * (i / (n - 1)) ** 0.8) for i in range(n)], glow, grp, sides=4, sub=2, smooth=False, flat=flat, glow=glow, up=up)


for j, (sx, lift, w, t0, t1) in enumerate(((1, -34, 15, 0.12, 0.98), (-1, -34, 15, 0.12, 0.98), (1, 6, 9, 0.35, 1.0), (-1, 6, 9, 0.3, 1.0), (0, -48, 13, 0.2, 0.96))):  # flammes le long du bord bas
    for seg in range(3):  # une part par articulation
        a, b = (0, 0.24, 0.5, 1.0)[seg], (0, 0.24, 0.5, 1.0)[seg + 1]
        a, b = max(a, t0), min(b, t1)
        if b - a < 0.04:
            continue
        pts = []
        for i in range(8):
            t = a + (b - a) * i / 7
            p, d = tail_at(t)
            k = math.sin(math.pi * (0.24 + 0.7 * t))
            up = Vector((0, -d.z, d.y))
            pts.append(tuple(p + Vector((sx * (30 * k + 8 + 6 * math.sin(t * 14 + j)), 0, 0)) + up * lift * (0.6 + 0.5 * k)))
        ribbon(f"Tr{j}{seg}", f"Tail{seg}_Grp", pts, w, "mint" if j % 2 == 0 else "pale", 0.45)
for i in range(16):  # langues de lumière au bout et dessous
    t = 0.42 + 0.56 * i / 16
    p, d = tail_at(t)
    up = Vector((0, -d.z, d.y))
    sx = (-1, 0, 1)[i % 3]
    mk.spike(f"Tg{i}", tuple(p - up * 26 + Vector((sx * 22, 0, 0))), d + up * -0.35 + Vector((sx * 0.3, 0, 0)), rnd.uniform(54, 92), 17, "mint", "mint", tail_grp(p))
    ob = [o for o in vk.mesh_objects() if o.name == f"Tg{i}"][0]
    ob.data.materials.clear()
    ob.data.materials.append(vk.mat("mint" if i % 3 else "pale"))
for i, sx in enumerate((-1, 0, 1)):  # lumière de la croupe, vue de dos
    mk.hull(f"Rump{i}", [(sx * 18 + a * 12, y, z) for a in (-1, 1) for y, z in ((172, 226), (184, 190), (170, 180))] + [(sx * 26, 196, 120 - 10 * abs(sx))], "mint", "Tail0_Grp", glow="pale" if sx == 0 else "mint")

# ================================================================ ORBITE : volutes de vent, fleurs, pétales, feuilles
for j, (r, z, a0, span, amp, w, g) in enumerate(((300, 96, 0.2, 2.5, 26, 6, "mint"), (330, 150, 2.4, 2.2, -30, 5, "pale"), (310, 60, 4.2, 2.3, 22, 6, "mint"), (350, 230, 5.4, 1.7, 24, 4, "pale"), (340, 260, 1.4, 1.6, -26, 4, "mint"))):
    ribbon(f"Wv{j}", O, [(r * (1 - 0.12 * i / 15) * math.cos(a0 + span * i / 15), r * (1 - 0.12 * i / 15) * math.sin(a0 + span * i / 15), z + amp * math.sin(i / 15 * 4)) for i in range(16)], w, g)
for i in range(26):
    a, r = i / 26 * TAU + rnd.uniform(-0.1, 0.1), rnd.uniform(285, 365)
    p = Vector((r * math.cos(a), r * math.sin(a), rnd.uniform(50, 330)))
    n = Vector((math.cos(a), math.sin(a), rnd.uniform(-0.3, 0.8)))
    if i % 3 == 0:
        flower(f"Of{i}", O, p, n, rnd.uniform(17, 24))
    elif i % 3 == 1:
        leaf(f"Ol{i}", O, tuple(p), (rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-0.4, 0.8)), n, 38, 21, ("leaf", "leaf_lt"))
    else:
        mk.oval(f"Op{i}", tuple(p), (rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-0.6, 0.6)), n, 25, 19, "pink", "pink_lt", O, thick=3, fold=0.2)

vk.ground()
for key, ph in (("FL", 0), ("BR", 0.05), ("FR", 0.5), ("BL", 0.55)):
    for f in range(0, 47, 2):
        vk.k(f"Leg{key}_Grp", "Move", f, rot=(24 * math.sin(TAU * (f / 23.5 + ph)), 0, 0))
wk.run(OUT, "sylvan_sovereign.blend", RENDER, ANIM, H, None, tails=("Tail0_Grp", "Tail1_Grp", "Tail2_Grp"),
       sway=tuple((f"Lamp{key}_Grp", 9, 1, 2) for key in LAMPS), spin=(O,), glow="pale", fx="mint")
