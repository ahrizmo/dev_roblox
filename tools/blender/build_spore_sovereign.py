"""Spore-Sovereign (monstre payant) : méduse-champignon voxel, chapeau d'obsidienne violette aux lamelles lumineuses, cœur de
spores, robe en lambeaux, tentacules citron et violets, longue queue enroulée, petits champignons-lanternes en orbite.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_spore_sovereign.py -- --out assets\\monsters\\spore_sovereign [--norender] [--noanim]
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
from mathutils import Matrix, Vector  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/spore_sovereign")
HEX = {"ink": "0d0a26", "night": "161046", "indigo": "23176c", "violet": "4126a4", "violet_lt": "7348e0", "pur": "6a34d6", "pur_lt": "a466ff",
       "teal": "17505e", "teal_lt": "2f8f96", "aqua": "58cfd8", "aqua_lt": "a4fff0", "green": "2f8f3c", "leaf": "62c832", "lime": "a6f02e", "lime_lt": "e0ff6e"}
GLOW = {"core": ("f2ffae", 1.6), "spore": ("9cf028", 1.3), "mint": ("5ff0c0", 1.2)}
mk.setup("SporeSovereign", HEX, GLOW, px_height=874, height=4.0, texel=0.05, seed=53, grain=0.4)
rnd = random.Random(12)
TAU = math.tau
SIDES = (("L", 1), ("R", -1))
T, H, O = "Torso_Grp", "Head_Grp", "Orbit_Grp"
mk.group(T, (0, 0, 330))
mk.group(H, (0, 0, 430))
mk.group(O, (0, 0, 560))


def up(z, x=0, y=0):
    """Roue couchée : axe vertical."""
    return ck.frame((x, y, z), (0, 0, 1), up=(0, 1, 0))


def crystal(name, grp, p, h, r, col, top, lean=(0, 0), sides=5, glow=None):
    a0 = rnd.uniform(0, TAU)
    pts = [(math.cos(a0 + i / sides * TAU) * r * k + lean[0] * q, math.sin(a0 + i / sides * TAU) * r * k + lean[1] * q, z)
           for i in range(sides) for z, k, q in ((-h * 0.15, 0.8, 0), (h * 0.42, 1, 0.42))]
    mk.hull(name, pts + [(lean[0], lean[1], h)], col, grp, col_top=top, at=p, glow=glow)


# ================================================================ CHAPEAU : sept gradins de blocs, lamelles dessous
TIERS = ((428, 300, 498, 552, 30), (404, 280, 548, 602, 28), (356, 220, 598, 648, 24), (294, 160, 644, 692, 20), (226, 90, 688, 734, 16), (156, 40, 730, 772, 12), (92, 0, 768, 800, 8))
SKIN = ("night", "indigo", "ink", "indigo", "night", "violet")
for i, (r1, r0, z0, z1, n) in enumerate(TIERS):
    F = up(0)
    shift = SKIN[i % 3:] + SKIN[: i % 3]
    if r0 > 0:
        ck.crown(f"Cap{i}_", H, F, r0, r1, z0, z1, n, shift, jut=9, start=0.11 * i, bevel=5, gap=0.008, top="violet" if i % 2 else "indigo")
    else:
        ck.disc(f"Cap{i}", H, F, r1, z0, z1, n, "indigo", top="violet")
ck.disc("CapIn", H, up(0), 300, 520, 600, 16, "ink")
for i in range(34):  # blocs usés en relief, posés sur les marches
    k = rnd.randrange(0, 6)
    r = (TIERS[k][0] + TIERS[k + 1][0]) / 2 if k else 414
    a, s = rnd.uniform(0, TAU), rnd.uniform(24, 44)
    mk.cbox(f"Bump{i}", (r * math.cos(a), r * math.sin(a), TIERS[k][3] + s * 0.12), (s, s * 1.2, s * 0.8), rnd.choice(("violet", "indigo", "violet_lt", "night")), H,
            rot=(0, 0, math.degrees(a)), ch=4, col_top="violet_lt")
for k, n, s in ((0, 9, 22), (1, 8, 24), (2, 7, 22), (3, 5, 20)):  # pastilles lumineuses dans la tranche des gradins
    r1, _, z0, z1, _ = TIERS[k]
    for i in range(n):
        a = (i + rnd.uniform(0.2, 0.8)) / n * TAU
        ck.arc(f"Spot{k}_{i}", H, up(0), r1 - 10, r1 + 13, a - s / r1 / 2, a + s / r1 / 2, (z0 + z1) / 2 - s * 0.4, (z0 + z1) / 2 + s * 0.4, "mint", bevel=0, glow="mint" if i % 3 else "spore")
# emblème : croix de spores au front du chapeau
for w, h in ((74, 24), (30, 62)):
    mk.cbox(f"Mark{w}", (0, -366, 618), (w, 60, h), "spore", H, ch=0, glow="spore")
mk.cbox("MarkC", (0, -372, 618), (24, 60, 24), "core", H, ch=0, glow="core")

# lamelles : plus basses au centre, visibles de face ; une sur quatre brille
n = 56
for i in range(n):
    a = (i + 0.5) / n * TAU
    d, t = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
    deep = (0, 16, 6, 22)[i % 4]
    glow = {1: "spore"}.get(i % 4)
    col = ("leaf", "lime", "lime", "green")[i % 4]
    w0, w1 = 6.5, 24
    pts = [tuple(d * r + t * s * w + Vector((0, 0, z))) for r, w, zs in ((112, w0, (392 - deep, 440)), (250, w1 * 0.62, (446 - deep, 506)), (398 - deep, w1 * (0.92 if i % 2 else 0.8), (492, 512))) for s in (-1, 1) for z in zs]
    mk.hull(f"Gill{i}", pts, col, H, col_top="lime_lt" if i % 4 == 2 else col, glow=glow)
ck.disc("GillIn", H, up(0), 380, 502, 516, 28, "green")
ck.hoop("GillRing", H, up(0), 408, 14, 10, 40, "ink", w=500)

# faîte de cristal
crystal("Crown", H, (0, 0, 792), 100, 54, "violet", "pur_lt", sides=6)
for i in range(6):
    a = i / 6 * TAU + 0.3
    crystal(f"Crown{i}", H, (70 * math.cos(a), 70 * math.sin(a), 776), 62, 22, "violet", "pur_lt", (22 * math.cos(a), 22 * math.sin(a)))
for i in range(13):
    a = (i + rnd.uniform(-0.2, 0.2)) / 13 * TAU - math.pi / 2 + 0.24
    k = (3, 2, 4)[i % 3]
    r = (TIERS[k][0] + TIERS[k + 1][0]) / 2
    aqua = i % 4 != 3
    crystal(f"Gem{i}", H, (r * math.cos(a), r * math.sin(a), TIERS[k][3]), rnd.uniform(62, 96), rnd.uniform(18, 27), "teal_lt" if aqua else "violet", "aqua_lt" if aqua else "pur_lt",
            (26 * math.cos(a), 26 * math.sin(a)))

# le chapeau penche en arrière (planche, vue de côté) : ses lamelles se voient de face
TILT = Matrix.Rotation(math.radians(-11), 3, "X")
for o in vk.mesh_objects():
    if o.parent.name == H:
        for v in o.data.vertices:
            v.co = TILT @ v.co + Vector((0, 0, 30 * vk.S["u"]))
        o.data.update()

# ================================================================ COU, VISAGE, ROBE EN LAMBEAUX
ck.crown("Neck1_", T, up(0), 40, 138, 384, 420, 12, ("night", "ink", "indigo"), jut=16, bevel=5, gap=0.01, top="violet")
ck.crown("Neck2_", T, up(0), 40, 118, 350, 388, 12, ("ink", "night"), jut=12, start=0.2, bevel=5, gap=0.01, top="indigo")
mk.hull("Mask", [(0, -166, 336), (-74, -120, 424), (74, -120, 424), (-60, -110, 372), (60, -110, 372), (0, -168, 420), (0, -100, 330), (-70, -60, 420), (70, -60, 420)], "ink", T, col_top="indigo")
for _, sx in SIDES:
    mk.hull(f"Brow{sx}", [(x * sx, y, z) for x, y, z in ((6, -172, 398), (78, -132, 432), (74, -124, 414), (8, -170, 414), (40, -110, 430))], "violet", T, col_top="violet_lt")
    mk.hull(f"Eye{sx}", [(x * sx, y, z) for x, y, z in ((16, -170, 384), (60, -142, 408), (58, -140, 390), (22, -164, 372), (36, -120, 390))], "mint", T, glow="mint")
mk.cbox("Brow3", (0, -166, 412), (18, 16, 18), "spore", T, ch=0, glow="spore", rot=(0, 45, 0))
mk.hull("Body", [(r * math.cos(i / 10 * TAU), r * 0.86 * math.sin(i / 10 * TAU), z) for z, r in ((390, 92), (270, 112), (150, 92), (60, 46)) for i in range(10)], "ink", T, col_top="night")


def strip(name, grp, a, r0, r1, z0, z1, w, cols, parts=5):
    """Lambeau de robe : blocs en escalier du haut vers le bas."""
    for j in range(parts):
        f = j / (parts - 1)
        h = (z0 - z1) / parts
        r = r0 + (r1 - r0) * f + 14 * math.sin(math.pi * f) + (4 if j % 2 else -3)
        ww = w * (1 - 0.45 * f)
        mk.cbox(f"{name}_{j}", (r * math.cos(a), r * 0.9 * math.sin(a), z0 - h * (j + 0.5)), (ww * 0.8, ww, h * 1.12), cols[j % len(cols)], grp, rot=(0, 0, math.degrees(a)), ch=4, col_top=cols[(j + 1) % len(cols)])


for i in range(18):
    a = (i + 0.5) / 18 * TAU
    front = math.sin(a) < -0.8
    strip(f"Robe{i}", T, a, 100, 66 if i % 2 else 84, 372, (4, 46, 22)[i % 3] if not front else 40 * (i % 2), 38, (("ink", "night", "ink"), ("night", "teal", "ink"), ("ink", "indigo", "night"))[i % 3], 6)
# cœur de spores : amande de pixels en quatre couches
CELL = 17
for k, (w, h, y, col, glow) in enumerate(((84, 136, -128, "green", None), (68, 114, -138, "leaf", None), (52, 90, -148, "spore", "spore"), (31, 56, -157, "core", "core"))):
    m = int(w // CELL)
    for i in range(-m, m + 1):
        q = i * CELL / w
        hh = h * (1 - abs(q) ** 1.7)
        hi, lo = round(hh * 0.8 / CELL) * CELL, round(hh * 1.1 / CELL) * CELL
        if hi + lo > 0:
            mk.cbox(f"Heart{k}_{i}", (i * CELL, y + abs(i) * 5, 262 + (hi - lo) / 2), (CELL, 26, hi + lo + CELL), col, T, ch=0, glow=glow, col_top="lime" if k == 1 else None)


# ================================================================ TENTACULES EN BLOCS
def tendril(name, grps, pts, w0, w1, n, body, top, belly, spark=(), flat=0.8, thin=1.4):
    """Blocs le long d'une courbe : corps, crête claire, ventre. grps = [(groupe, premier bloc)] (articulations)."""
    P = [Vector(p) for p in mk.spline(pts, 8)]
    L = [0.0]
    for a, b in zip(P, P[1:]):
        L.append(L[-1] + (b - a).length)

    def point(s):
        for i in range(1, len(L)):
            if s <= L[i] or i == len(L) - 1:
                return P[i - 1].lerp(P[i], min(1, (s - L[i - 1]) / max(1e-6, L[i] - L[i - 1])))

    K = [point(L[-1] * i / n) for i in range(n + 1)]
    if isinstance(grps, str):
        grps = [(grps, 0)]
    side = None
    for i in range(n):
        grp = [g for g, first in grps if i >= first][-1]
        p, q = K[i], K[i + 1]
        d = (q - p).normalized()
        if side is None:
            side = d.cross(Vector((0, 0, 1)))
            if side.length < 0.1:
                side = Vector((1, 0, 0))
        side = (side - d * side.dot(d)).normalized()
        u = side.cross(d)
        w = w0 + (w1 - w0) * (i / (n - 1)) ** thin
        rot = tuple(math.degrees(v) for v in Matrix((d, u.cross(d), u)).transposed().to_euler())
        m, ln, odd = (p + q) / 2, (q - p).length, i % 2
        mk.cbox(f"{name}a{i}", tuple(m), (ln * 1.16, w * (0.92 + 0.12 * odd), w * flat), body[i % len(body)], grp, rot=rot, ch=w * 0.1, col_top=body[(i + 1) % len(body)])
        c = top[i * len(top) // n]
        mk.cbox(f"{name}b{i}", tuple(m + u * w * (0.4 + 0.05 * odd)), (ln * 1.04, w * 0.58, w * 0.3), c, grp, rot=rot, ch=0, glow=c if c in GLOW else ("spore" if i in spark else None))
        if belly:
            mk.cbox(f"{name}c{i}", tuple(m - u * w * 0.42), (ln * 0.96, w * 0.6, w * 0.22), belly[i % len(belly)], grp, rot=rot, ch=0)
    return K


for key, sx in SIDES:
    G = f"Arm{key}_Grp"  # grands tentacules citron, devant
    mk.group(G, (70 * sx, -70, 372), T)
    tendril(f"Arm{key}", G, [(x * sx, y, z) for x, y, z in ((58, -70, 384), (112, -128, 318), (160, -160, 226), (196, -170, 132), (214, -186, 58), (262, -204, 16))], 46, 28, 14,
            ("teal_lt", "leaf", "green"), ("lime", "spore", "lime_lt", "spore", "lime"), ("aqua", "teal_lt"))
    G = f"LegF{key}_Grp"  # violets, arqués vers les côtés
    mk.group(G, (90 * sx, -30, 372), T)
    tendril(f"LegF{key}", G, [(x * sx, y, z) for x, y, z in ((70, -34, 382), (166, -64, 342), (262, -92, 280), (330, -106, 196), (352, -112, 104), (318, -116, 44))], 44, 20, 14,
            ("violet", "pur", "teal"), ("pur", "pur_lt", "violet_lt", "pur_lt"), ("aqua", "teal"))
    tendril(f"LegFb{key}", G, [(x * sx, y, z) for x, y, z in ((70, -56, 376), (140, -112, 300), (214, -138, 206), (262, -140, 110), (292, -148, 40))], 34, 16, 12,
            ("teal", "teal_lt"), ("aqua", "aqua_lt", "pur_lt"), None)
    G = f"LegB{key}_Grp"
    mk.group(G, (80 * sx, 50, 372), T)
    tendril(f"LegB{key}", G, [(x * sx, y, z) for x, y, z in ((66, 48, 382), (176, 90, 350), (290, 126, 300), (380, 140, 222), (404, 146, 132), (372, 150, 66))], 42, 18, 14,
            ("violet", "teal", "pur"), ("pur", "pur_lt", "pur_lt"), ("violet",))
    tendril(f"LegBb{key}", G, [(x * sx, y, z) for x, y, z in ((60, 66, 376), (130, 130, 290), (196, 170, 180), (222, 184, 74), (262, 196, 22))], 36, 18, 12,
            ("teal", "ink"), ("teal_lt", "aqua", "spore"), None)
mk.group("HangB_Grp", (0, 76, 350), T)
for i, x in enumerate((-70, 0, 70)):
    tendril(f"HangB{i}", "HangB_Grp", [(x * 0.7, 74, 372), (x, 116, 270), (x * 1.2, 136, 150), (x * 1.5, 150, 30 + 20 * (i % 2))], 36, 20, 10, ("ink", "teal", "night"), ("teal_lt", "leaf") if i == 1 else ("teal", "aqua"), None)

# queue : trois torons qui se rejoignent, puis une volute
PATH = [(0, 70, 330), (0, 190, 236), (8, 330, 176), (20, 470, 186), (30, 590, 256), (34, 676, 360), (30, 660, 474), (24, 560, 520), (18, 474, 470), (16, 480, 392), (18, 546, 372)]
K = [Vector(p) for p in mk.spline(PATH, 8)]
total = 27
starts = (0, 7, 13, 19)
L = [0.0]
for a, b in zip(K, K[1:]):
    L.append(L[-1] + (b - a).length)


def along(f):
    s = f * L[-1]
    for i in range(1, len(L)):
        if s <= L[i] or i == len(L) - 1:
            return K[i - 1].lerp(K[i], min(1, (s - L[i - 1]) / max(1e-6, L[i] - L[i - 1])))


TAIL = []
for j, first in enumerate(starts):
    TAIL.append((f"Tail{j}_Grp", first))
    mk.group(f"Tail{j}_Grp", tuple(along(first / total)), T if j == 0 else f"Tail{j - 1}_Grp")
tendril("Tail", TAIL, PATH, 96, 26, total, ("ink", "teal", "night"), ("teal_lt", "aqua", "aqua", "lime", "spore", "spore"), ("ink", "violet"), thin=1.2)
for sx in (1, -1):  # torons latéraux
    side = [(p[0] + sx * (34 + 16 * math.sin(i * 1.3)), p[1] - 8, p[2] + 14 * math.cos(i * 1.7)) for i, p in enumerate(PATH[:8])]
    tendril(f"TailS{sx}", [(g, round(f * 20 / 20.5)) for g, f in TAIL], side, 40, 16, 20, ("teal", "violet") if sx > 0 else ("violet", "pur"), ("aqua", "aqua", "lime") if sx > 0 else ("pur_lt", "pur", "pur_lt"), None)
for i, f in enumerate((0.3, 0.42, 0.55)):  # filaments violets qui s'en détachent
    p, sx = along(f), 1 if i % 2 else -1
    g = [q for q, first in TAIL if f * total >= first][-1]
    tendril(f"TailF{i}", g, [tuple(p + Vector(v)) for v in ((sx * 20, 0, 0), (sx * 70, 40, -30), (sx * 104, 100, -10), (sx * 128, 150, 30))], 24, 10, 7, ("violet", "pur"), ("pur_lt",), None)


# ================================================================ ORBITE : champignons-lanternes, roches, rubans de spores
def lantern(name, grp, p, s):
    x, y, z = p
    for i, (r, z0, z1, n) in enumerate(((1.0, 0, 0.42, 10), (0.74, 0.38, 0.72, 8), (0.42, 0.68, 0.96, 6))):
        ck.disc(f"{name}c{i}", grp, up(z, x, y), r * s, z0 * s, z1 * s, n, ("night", "indigo", "violet")[i], top=("indigo", "violet", "violet_lt")[i])
    ck.disc(f"{name}g", grp, up(z, x, y), s * 0.8, -0.1 * s, 0.05 * s, 10, "leaf", top="lime")
    mk.cbox(f"{name}s", (x, y, z - s * 0.62), (s * 0.44, s * 0.44, s * 1.1), "spore", grp, ch=0, glow="spore")
    mk.cbox(f"{name}t", (x, y, z - s * 1.28), (s * 0.24, s * 0.24, s * 0.34), "core", grp, ch=0, glow="core")
    for q in range(4):
        a = q * TAU / 4 + 0.4
        mk.cbox(f"{name}d{q}", (x + s * 0.8 * math.cos(a), y + s * 0.8 * math.sin(a), z + 0.44 * s), (s * 0.2,) * 3, "aqua", grp, ch=0)


for i, (a, r, z, s) in enumerate(((215, 480, 740, 62), (322, 486, 760, 54), (75, 470, 800, 58), (150, 500, 690, 44), (20, 505, 680, 48))):
    lantern(f"Lan{i}", O, (r * math.cos(math.radians(a)), r * math.sin(math.radians(a)), z), s)
for i, sx in enumerate((1, -1)):
    lantern(f"Low{i}", T, (sx * 446, -40, 330 + 24 * i), 50)
for i in range(16):
    a, r, s = i / 16 * TAU + rnd.uniform(-0.15, 0.15), rnd.uniform(470, 540), rnd.uniform(22, 48)
    wk.rock(f"Rock{i}", O, (r * math.cos(a), r * math.sin(a), rnd.uniform(590, 800)), (s, s * 0.9, s), "night" if i % 3 else "leaf", seed=i, col_top="violet" if i % 3 else "lime_lt")
for i in range(3):
    b = i / 3 * TAU + 0.5
    pts = [((478 + 34 * math.sin(q * 5)) * math.cos(b + q * 1.5), (478 + 34 * math.sin(q * 5)) * math.sin(b + q * 1.5), 610 + 70 * i * 0.4 + 60 * math.sin(q * 4 + i)) for q in (j / 14 for j in range(15))]
    mk.tube(f"Rib{i}", pts, [1, 9, 10, 9, 1], "spore", O, sides=4, sub=1, smooth=False, glow="spore")

wk.run(OUT, "spore_sovereign.blend", RENDER, ANIM, H, None,
       sway=(("ArmL_Grp", 6, 0, 1), ("ArmR_Grp", -6, 0, 1), ("LegFL_Grp", 6, 1, 1), ("LegFR_Grp", -6, 1, 1), ("LegBL_Grp", 5, 1, 1), ("LegBR_Grp", -5, 1, 1), ("HangB_Grp", 7, 0, 1),
             ("Tail0_Grp", 4, 0, 1), ("Tail1_Grp", 6, 0, 1), ("Tail2_Grp", 8, 0, 1), ("Tail3_Grp", 10, 0, 1)),
       spin=(O,), glow="spore", fx="spore")
