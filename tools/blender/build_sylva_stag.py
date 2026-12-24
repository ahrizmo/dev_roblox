"""Sylva-Stag (Rare) : jeune cerf sylvestre, grands bois fleuris à lanternes, collier de feuillage à clochettes, selle de
mousse, queue de fougères ; au plus près de la planche.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_sylva_stag.py -- --out assets\\monsters\\sylva_stag [--norender] [--noanim]
Coordonnées en pixels de la planche agrandie 2 fois (mesh_kit) ; exporté en maillages par export_monster_mesh.py.
Animations (48 images chacune) : Move (trot souple), Idle (tête qui se tourne, bois qui oscillent, lueurs en orbite),
Hook (recule, tire puis cède), Attack (baisse la tête, relève les bois : pluie de pétales).
"""

import math
import os
import random
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
from mathutils import Vector  # noqa: E402
from voxel_kit import k, km  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/sylva_stag")

HEX = {
    "fur": "80503e", "fur_lt": "8f5c46", "fur_dk": "663e31", "crack": "3b2523", "face": "a0694a", "face_dk": "8a5840",
    "tan": "d0b7a2", "tan_lt": "dccabb", "tan_dk": "b9a493", "ink": "33201f", "rim": "2a1d4a",
    "moss": "76852c", "moss_lt": "93a038", "moss_dk": "576a26", "spot": "ecc9c0",
    "teal": "3f8f7c", "teal_lt": "62b49c", "teal_dk": "2a6a62", "teal_deep": "1f4f50",
    "fern": "347f6a", "fern_lt": "86ab58", "fern_dk": "1f5a58", "leaf": "2f8a5c", "leaf_lt": "4fae74",
    "wood": "6e4435", "wood_lt": "8e5f45", "hoof": "2e222b", "petal": "b46cf0", "petal_in": "f78fd2", "bell": "58c9b0", "bell_lt": "bdf7e4",
}
GLOW = {
    "tip": ("f7a4e8", 1.3), "heart": ("ffe6fb", 2.0), "lamp": ("a6ffe6", 2.2), "mote": ("eafff6", 2.4), "shine": ("e8e4ff", 1.6),
    "fx_petal": ("f4b0ec", 0.9),
}
mk.setup("SylvaStag", HEX, GLOW, px_height=535, height=4.0, texel=0.035, seed=37)
rnd = random.Random(5)

mk.group("Torso_Grp", (0, 0, 170))
mk.group("Head_Grp", (0, -98, 205))
mk.group("Motes_Grp", (0, -80, 330), "Head_Grp")
mk.group("LegFL_Grp", (42, -62, 160))
mk.group("LegFR_Grp", (-42, -62, 160))
mk.group("LegBL_Grp", (42, 66, 170))
mk.group("LegBR_Grp", (-42, 66, 170))
mk.group("Tail_Grp", (0, 100, 200))
C = 4


def noise(*q):
    return random.Random(hash(tuple(round(float(v)) for v in q))).random()


def seg_dist(y, z, a, b):
    ax, ay, bx, by = *a, *b
    t = max(0, min(1, ((y - ax) * (bx - ax) + (z - ay) * (by - ay)) / ((bx - ax) ** 2 + (by - ay) ** 2)))
    return math.hypot(y - ax - t * (bx - ax), z - ay - t * (by - ay))


def prism(name, grp, rings, color, caps=(True, True), cell=C, flip=False):
    """Volume lisse peint en pixels : rings = [(z, [points (x, y) dans le sens inverse des aiguilles vu de dessus])] de
    bas en haut ; color(x, y, z, n) -> couleur, n = normale approchée de la face."""
    if flip:
        rings = [(z, [(-x, y) for x, y in reversed(r)]) for z, r in rings]
    m = len(rings[0][1])
    for j in range(m):
        q = (j + 1) % m
        rows = [((*r[j], z), (*r[q], z)) for z, r in rings]
        wide = max((Vector(b) - Vector(a)).length for a, b in rows)
        nvs = [max(1, round((Vector(rows[i + 1][0]) - Vector(rows[i][0])).length / cell)) for i in range(len(rows) - 1)]
        d = Vector(rows[len(rows) // 2][1]) - Vector(rows[len(rows) // 2][0])
        nrm = Vector((d.y, -d.x, 0)).normalized()
        mk.panel(f"{name}_{j}", grp, rows, max(1, round(wide / cell)), nvs, lambda u, v, p, nrm=nrm: color(p.x, p.y, p.z, nrm), jitter=0.02)
    for on, (z, r), up in ((caps[0], rings[0], False), (caps[1], rings[-1], True)):
        if on:
            pts = [(x, y, z) for x, y in r]
            cx, cy = sum(p[0] for p in pts) / m, sum(p[1] for p in pts) / m
            c = color(cx, cy, z, Vector((0, 0, 1 if up else -1)))
            mk.add(f"{name}_cap{int(up)}", pts, [list(range(m)) if up else list(range(m))[::-1]], grp, cols=[[c] * m])[0]["open"] = True


def rect(cx, hw, y0, y1, ch=8):
    return [(cx - hw + ch, y0), (cx + hw - ch, y0), (cx + hw, y0 + ch), (cx + hw, y1 - ch), (cx + hw - ch, y1), (cx - hw + ch, y1),
            (cx - hw, y1 - ch), (cx - hw, y0 + ch)]


# ---------------- ROBE : taches, écorce, mousse (mêmes règles pour le corps et les pattes) ----------------
SPOTS = ((0, 206, 11, 5), (12, 190, 10, 6), (30, 203, 8, 4), (60, 190, 8, 6), (84, 184, 8, 7), (44, 176, 4, 7), (51, 158, 6, 10),
         (97, 164, 4, 9), (-74, 143, 6, 9), (70, 206, 6, 4), (-12, 160, 0, 0))
CRACKS = (((-70, 184), (-58, 176), (-54, 150), (-50, 128)), ((-46, 172), (-42, 140), (-46, 112)), ((-62, 140), (-58, 116), (-60, 90)),
          ((-26, 184), (-8, 178), (14, 184)), ((-22, 174), (-10, 170), (4, 171)), ((70, 172), (72, 144), (82, 130)), ((62, 150), (66, 128)),
          ((88, 156), (92, 134)), ((60, 110), (74, 92), (76, 70)), ((-50, 84), (-52, 58)))
MY = (-112, -98, -90, -84, -74, -62, -54, -44, -32, -22, -14, 0, 18, 30, 44, 60, 74, 90, 98, 108)
ML = (156, 148, 152, 174, 164, 190, 204, 182, 174, 196, 212, 217, 214, 218, 212, 217, 214, 204, 196, 190)


def coat(x, y, z, n):
    r = noise(x * 2, y // 5, z // 5)
    if abs(n.x) > 0.6:
        if z > np.interp(y, MY, ML):
            return "moss_lt" if noise(y // 9, z // 9) > 0.7 else "moss" if z > np.interp(y, MY, ML) + 5 else "moss_dk"
        for sy, sz, ry, rz in SPOTS:
            if ry and ((y - sy) / ry) ** 2 + ((z - sz) / rz) ** 2 < 1:
                return "spot"
        for line in CRACKS:
            if any(seg_dist(y, z, a, b) < 2.4 for a, b in zip(line, line[1:])):
                return "crack"
        if 50 < y < 96 and 120 < z < 176 and any(seg_dist(y, z, a, b) < 4 for a, b in (((66, 176), (72, 160)), ((72, 160), (92, 140)), ((-46, 150), (-48, 128)))):
            return "moss"
    return mk.mix("fur", "fur_lt" if z > 150 else "fur_dk", 0.35 * r + (0.25 if z > 150 else 0.1))


def torso_color(x, y, z, n):
    if n.z > 0.5:
        return "moss_lt" if noise(x // 9, y // 9) > 0.65 else "moss"
    if n.z < -0.5:
        return "tan"
    if n.y < -0.4:
        return "tan" if abs(x) < 50 else "fur"
    if n.y > 0.4:
        return "tan_lt" if abs(x) < 40 and z < 160 else "fur"
    step = 141 if y > -8 else 128 if y > -30 else 134  # ventre clair au bord en marches
    if z < step - (6 if y > 14 else 0):
        return "tan" if noise(y, z) > 0.12 else "tan_dk"
    if z < step + 12 and -34 < y < 4:
        return "fur_lt"
    return coat(x, y, z, n)


G = "Torso_Grp"
prism("Body", G, [(108, rect(0, 48, -100, 84, 12)), (120, rect(0, 60, -118, 96, 12)), (150, rect(0, 62, -124, 104, 12)), (185, rect(0, 63, -126, 106, 12)),
                  (212, rect(0, 60, -116, 104, 12)), (224, rect(0, 47, -100, 92, 10))], torso_color)

# selle de mousse en relief : lobes pointus qui retombent sur les épaules
for i, (y, z, dy, ln, w) in enumerate(((-88, 204, -0.35, 58, 30), (-66, 210, -0.1, 50, 28), (-44, 214, 0.25, 48, 26), (-26, 216, 0.45, 40, 22), (-6, 220, 0.7, 26, 18),
                                       (34, 222, 0.5, 18, 16), (62, 222, 0.6, 20, 18), (88, 218, 0.4, 30, 20))):
    for sx in (1, -1):
        mk.leaf(f"Drape{i}{sx}", (sx * 58, y, z), (sx * 0.12, dy, -0.95), (sx, 0, 0.15), ln, w, "moss_lt", "moss_dk", G, thick=0.16, wide=0.35, col_mid="moss")
for i in range(34):
    x, y = rnd.uniform(-44, 44), rnd.uniform(-60, 90)
    mk.cbox(f"BackMoss{i}", (x, y, 224), (rnd.uniform(14, 26), rnd.uniform(16, 28), 9), rnd.choice(("moss", "moss_lt", "moss", "moss_dk")), G,
            rot=(rnd.uniform(-6, 6), rnd.uniform(-6, 6), rnd.uniform(0, 90)), ch=2)

# ---------------- PATTES ----------------


def leg(key, sx, back):
    g = f"Leg{key}_Grp"
    if back:
        prof = [(26, 41, 21, 74, 112), (60, 41, 20, 76, 112), (88, 41, 21, 74, 119), (100, 42, 22, 64, 117), (128, 43, 24, 38, 108), (160, 44, 24, 30, 106),
                (205, 42, 25, 34, 104), (216, 40, 20, 42, 98)]
    else:
        prof = [(26, 41, 21, -84, -44), (70, 40, 20, -82, -44), (120, 42, 23, -86, -40), (160, 45, 26, -92, -36), (190, 44, 23, -88, -38), (200, 42, 16, -80, -46)]

    def color(x, y, z, n):
        if n.y < -0.4 and not back and z > 128:
            return "fur_lt"
        return coat(x, y, z, n)

    prism(f"Leg{key}", g, [(z, rect(cx, hw, y0, y1, 6)) for z, cx, hw, y0, y1 in prof], color, flip=sx < 0)
    y0, y1 = (66, 112) if back else (-94, -44)
    # sabot fendu
    for s in (-1, 1):
        x = sx * 41 + s * 11.5
        mk.hull(f"Hoof{key}{s}", [(x + a * 10.5, b, c) for a in (-1, 1) for b, c in ((y0 - 4, 0), (y0 + 8, 27), (y1, 27), (y1, 0))], "hoof", g)
    mk.cbox(f"HoofGem{key}", (sx * 41, y0 + 1, 13), (11, 8, 13), "lamp", g, ch=0, glow="lamp", rot=(-22, 0, 0))
    # bracelet de feuillage
    cy = (prof[0][3] + prof[0][4]) / 2
    for i in range(20):
        a = i / 20 * math.tau + rnd.uniform(-0.1, 0.1)
        c, s = math.cos(a), math.sin(a)
        m = max(abs(c), abs(s))
        z = 24 + 20 * (i % 3) / 2 + rnd.uniform(-3, 4)
        p = (sx * 41 + c / m * 20, cy + s / m * 20, z)
        col = ("teal", "teal_dk", "teal_lt", "moss", "teal")[i % 5]
        mk.oval(f"Cuff{key}{i}", p, (c * 0.8, s * 0.8, rnd.choice((1.6, 0.9, -1.4))), (c, s, 0.6), rnd.uniform(14, 19), rnd.uniform(14, 18), mk.shade(col, 0.85), mk.shade(col, 1.15), g, thick=3)
    # liane qui grimpe
    for i in range(5):
        z = 50 + i * 13
        mk.oval(f"Vine{key}{i}", (sx * 61, cy + (8 if i % 2 else -6) + (0 if not back else -2), z), (0.2 * sx, 0.6 if i % 2 else -0.6, 0.8), (sx, 0, 0.2), 15, 11,
                "teal_dk" if i % 2 else "moss_dk", "teal_lt" if i % 2 else "moss_lt", g, thick=2.5)


for key_, sx_, bk in (("FL", 1, False), ("FR", -1, False), ("BL", 1, True), ("BR", -1, True)):
    leg(key_, sx_, bk)
for sx in (1, -1):  # touffes de mousse de la cuisse et de l'épaule
    for i, (y, z, d) in enumerate(((66, 184, (0, 0.15, -1)), (72, 172, (0, 0.75, -1)), (62, 170, (0, -0.3, -1)), (70, 178, (0, 0.2, 1)))):
        mk.leaf(f"Thigh{i}{sx}", (sx * 68, y, z), d, (sx, 0, 0), 36 if i < 3 else 18, 13, "moss_lt", "moss_dk", f"LegB{'L' if sx > 0 else 'R'}_Grp", thick=0.2)

# ---------------- COLLIER DE FEUILLAGE ----------------
G = "Torso_Grp"


def ring(a, r=1.0):
    """a = 0 devant (bas), pi derrière (haut)."""
    return Vector((60 * r * math.sin(a), -94 - 50 * r * math.cos(a), 206 - 38 * math.cos(a)))


mk.tube("CollarCore", [tuple(ring(i / 12 * math.tau)) for i in range(13)], 13, "teal_dk", G, sides=6, sub=1, col2="teal_deep")
n_leaf = 0
for row, (r, dz, m) in enumerate(((1.12, 10, 24), (1.24, -5, 24), (1.1, -18, 16), (0.9, 19, 20))):
    for i in range(m):
        a = (i + 0.5 * (row % 2)) / m * math.tau
        p = ring(a, r) + Vector((0, 0, dz + rnd.uniform(-4, 4)))
        o = Vector((math.sin(a), -math.cos(a), 0))
        d = o * 0.55 + Vector((rnd.uniform(-0.35, 0.35), 0, (-0.5, -0.8, -1, 0.15)[row]))
        c = rnd.choice(("teal", "teal_lt", "teal", "teal_dk"))
        mk.oval(f"Collar{n_leaf}", tuple(p), d, o + Vector((0, 0, 0.35 if row != 3 else 2)), rnd.uniform(23, 29), rnd.uniform(22, 28), mk.shade(c, 0.82), mk.shade(c, 1.16), G, thick=4, fold=0.2)
        n_leaf += 1
for i, a in enumerate((0.12, 0.62, -0.75, 1.15, -1.3, 1.9, -1.95, 2.7, -2.6, 3.14)):
    p = ring(a, 1.3) + Vector((0, 0, 2))
    mk.ball(f"CollarGem{i}", tuple(p), 4.5 if i % 3 else 6.5, "bell_lt", G, sub=1)
for o in list(vk.mesh_objects()):  # perles lumineuses
    if o.name.startswith("CollarGem"):
        o.data.materials.clear()
        o.data.materials.append(vk.mat("lamp"))


def bell(name, p, s, g, string=0.0, cage=False):
    """Clochette à six pans évasée ; cage = lanterne des bois. Coeur lumineux visible dessous et devant."""
    x, y, z = p
    prof = ((0.0, 0.62), (0.12, 0.56), (0.55, 0.46), (0.88, 0.3), (1.0, 0.12)) if not cage else ((0.0, 0.34), (0.1, 0.48), (0.42, 0.42), (0.78, 0.3), (1.0, 0.16))
    rings = [[(x + math.cos((j + 0.5) / 8 * math.tau) * s * r * (1.08 if j % 2 and i == 0 and not cage else 1), y + math.sin((j + 0.5) / 8 * math.tau) * s * r, z + s * h)
              for j in range(8)] for i, (h, r) in enumerate(prof)]
    mk.loft(name, rings, lambda i, j: ("bell_lt", "bell_lt", mk.mix("bell", "bell_lt", 0.55), "bell", "teal")[i], g, smooth=True)
    mk.cbox(name + "Core", (x, y, z + s * (0.38 if cage else 0.02)), (s * (0.62 if cage else 0.5),) * 2 + (s * (0.5 if cage else 0.2),), "lamp", g, ch=0, glow="lamp", rot=(0, 0, 45))
    if string:
        mk.cbox(name + "Str", (x, y, z + s + string / 2), (4, 4, string), "wood", g, ch=0)


for nm_, p_, s_ in (("BellL", (44, -168, 128), 27), ("BellR", (-44, -168, 128), 27), ("BellC", (0, -180, 104), 31)):
    bell(nm_, p_, s_, G, 14)

# ---------------- COU ET TÊTE ----------------
G = "Head_Grp"


def neck_color(x, y, z, n):
    if n.y < -0.4 or (n.x and abs(n.x) > 0.6 and y < -118 + 6 * (noise(z // 10, 3) > 0.5)):
        return "tan" if noise(x // 6, z // 6) > 0.15 else "tan_dk"
    u = x if n.y > 0.4 else y
    if z > 318 - 22 * noise(u // 10, 4) and n.y > 0.4:
        return "moss" if noise(x // 6, z // 6) > 0.4 else "moss_lt"
    if abs((u + 100) % 16 - 8) < 2.2 and noise(u // 16, z // 26, 9) > 0.25:
        return "crack"
    return mk.mix("fur", "fur_dk", noise(u // 16, 2) * 0.8)


prism("Neck", G, [(168, rect(0, 44, -138, -52, 8)), (215, rect(0, 43, -138, -56, 8)), (262, rect(0, 45, -136, -62, 8)), (345, rect(0, 46, -120, -64, 8))], neck_color)


def head_ring(f, s=1.0, b=-88):
    """Plan du crâne : face avant étroite, grandes joues obliques (les yeux y sont posés)."""
    return [(-32 * s, f), (32 * s, f), (58 * s, f + 36), (58 * s, b - 8), (50 * s, b), (-50 * s, b), (-58 * s, b - 8), (-58 * s, f + 36)]


def head_color(x, y, z, n):
    ax = abs(x)
    if n.z > 0.5:
        return "face"
    if n.z < -0.5:
        return "tan_dk"
    if n.y > 0.4:
        return "fur"
    if abs(n.x) > 0.9:  # joue vue de côté
        if z < 268 or (z < 276 and y < -106):
            return "tan" if z > 256 or y < -100 else "moss"
        return "face" if z > 292 else "face_dk"
    if ax < 30:  # front
        return "face" if z > 296 - (30 - ax) * 0.1 else "tan"
    # joue oblique : masque clair autour de l'oeil, touche brune en bas
    if 262 < z < 280 and ax > 48 + (z - 262) * 0.3:
        return "face_dk"
    if z < 324 and ax < 56:
        return "tan_lt" if z > 280 else "tan"
    return "face"


prism("Skull", G, [(254, head_ring(-160, 0.93, -92)), (262, head_ring(-166)), (300, head_ring(-168)), (328, head_ring(-158)), (344, head_ring(-144, 0.97)),
                   (352, head_ring(-132, 0.86, -96))], head_color)


def snout_color(x, y, z, n):
    if n.z > 0.5 or (n.y > -0.9 and z > 288):
        return "face"
    if z < 262:
        return "tan_dk"
    return "tan" if abs(x) > 12 or z < 270 or n.y > -0.9 else "tan_lt"


prism("Snout", G, [(251, [(-24, -198), (24, -198), (32, -150), (-32, -150)]), (262, [(-25, -203), (25, -203), (33, -150), (-33, -150)]),
                   (280, [(-21, -204), (21, -204), (32, -150), (-32, -150)])], snout_color, caps=(True, False))
mk.hull("Bridge", [(-21, -204, 280), (21, -204, 280), (32, -150, 280), (-32, -150, 280), (-15, -200, 291), (15, -200, 291), (-24, -158, 312), (24, -158, 312)], "face", G,
        col_top="face")
mk.cbox("Nose", (0, -202, 281), (34, 14, 20), "ink", G, ch=3)
mk.cbox("NoseLow", (0, -204, 267), (12, 5, 12), "ink", G, ch=0)
mk.cbox("Mouth", (0, -204, 260), (42, 5, 4.5), "ink", G, ch=0)
mk.cbox("MouthSide", (25, -186, 260), (5, 34, 4.5), "ink", G, ch=0, sym=True, rot=(0, 0, -9))

# yeux peints sur les joues obliques
EYE = ("RRRRRRRRRR",
       "RRRRRRRRRR",
       "RDDDDDDDDR",
       "RDDWWVVVDR",
       "RDDWWVVVDR",
       "RDVVVVVVVR",
       "RDVVVLLVVR",
       "RDVLLLLLVR",
       "RVLLHHLLVR",
       "RVLLLLLLVR",
       ".RVVVVVVR.",
       ".RRRRRRRR.")
KEY = {"R": "rim", "D": "3a2f9e", "V": "6a5ce6", "L": "9b92fa", "H": "c4beff", "W": "shine"}
a_, b_ = Vector((32, -168, 0)), Vector((58, -132, 0))
U = (b_ - a_).normalized()
N = Vector((U.y, -U.x, 0))
for sx in (1, -1):
    def eye(u, v, p, sx=sx):
        ch = EYE[len(EYE) - 1 - v][u]
        return None if ch == "." else KEY[ch]

    o = a_ + U * 3 + N * 1.6
    e = o + U * 40
    L, R = ((o.x, o.y), (e.x, e.y)) if sx > 0 else ((-e.x, e.y), (-o.x, o.y))
    dl, dr = (0, 7) if sx > 0 else (7, 0)  # coin externe plus bas : regard doux
    mk.panel(f"Eye{sx}", G, [((*L, 281 - dl), (*R, 281 - dr)), ((*L, 319 - dl), (*R, 319 - dr))], 10, [12], eye, jitter=0)
    ps = [a_ + U * t + N * h for t in (0, 44) for h in (0, 5)]
    mk.hull(f"Lash{sx}", [(sx * q.x, q.y, 317 + dz - (7 if t > 1 else 0)) for t, q in enumerate(ps) for dz in (0, 4.5)], "ink", G)

# oreilles à bord en marches
EAR = [(50, 312), (94, 312), (94, 320), (104, 320), (104, 331), (112, 331), (112, 343), (120, 343), (120, 367), (78, 367), (62, 358), (50, 348)]
EIN = [(62, 318), (90, 318), (90, 326), (99, 326), (99, 336), (107, 336), (107, 346), (113, 346), (113, 360), (82, 360), (66, 350)]
tilt = (Vector((0, -86, 0)), Vector((0.94, 0.34, 0)), Vector((0, 0, 1)), Vector((0.34, -0.94, 0)))
for nm_, sh, off, th, c_ in (("Ear", EAR, 0, 14, "fur"), ("EarIn", EIN, 7.6, 2, "tan"), ("EarDeep", [(66, 326), (84, 326), (100, 348), (96, 354), (80, 352)], 9, 1.4, "tan_dk")):
    sh = [(60 + (u - 60) * 1.14, 338 + (v - 338) * 1.12) for u, v in sh]
    mk.plate(nm_, sh, th, c_, G, (tilt[0] + tilt[3] * off, tilt[1], tilt[2], tilt[3]), sym=True)

# mousse du front, pousse turquoise
for i in range(46):
    x = rnd.uniform(-46, 46)
    low = np.interp(abs(x), (0, 8, 22, 46), (326, 336, 348, 352))
    if i < 26:
        p = (x, rnd.uniform(-150, -88), 354 + rnd.uniform(-2, 5))
    else:
        x *= 0.6
        z = rnd.uniform(low, 352)
        p = (x, -164 + max(0, z - 330) * 1.1 + max(0, abs(x) - 24) * 1.2, z)
    s = rnd.uniform(10, 17)
    mk.cbox(f"Crown{i}", p, (s, s, s * 0.8), rnd.choice(("moss", "moss_lt", "moss", "teal", "moss_dk")), G, ch=1.5, rot=(0, 0, rnd.uniform(-15, 15)))
for i, (p, d, c_) in enumerate((((0, -146, 354), (0, -0.5, 1), "teal_lt"), ((-6, -146, 354), (-0.8, -0.4, 0.8), "leaf_lt"), ((6, -146, 354), (0.8, -0.4, 0.8), "leaf"),
                                ((0, -140, 356), (0, 0.6, 1), "teal"), ((14, -140, 354), (1, 0, 0.5), "moss_lt"), ((-14, -140, 354), (-1, 0, 0.5), "moss_lt"))):
    mk.oval(f"Sprig{i}", p, d, (d[0] * 0.4, -1, 0.5), 27, 20, mk.shade(c_, 0.85), mk.shade(c_, 1.15), G, thick=4)

# ---------------- BOIS ----------------
BEFORE = set(o.name for o in vk.mesh_objects())
for nm_, pts, r in (
    ("Beam", [(34, -100, 340), (46, -102, 366), (68, -100, 390), (98, -94, 410), (130, -86, 430), (145, -78, 460), (134, -72, 490), (106, -70, 510), (98, -70, 535)],
     [17, 16, 15, 14, 13, 13, 12, 10, 8]),
    ("TineIn", [(26, -112, 346), (26, -120, 384), (30, -124, 408), (49, -126, 434)], [12, 10, 9, 8]),
    ("TineMid", [(84, -98, 402), (89, -108, 428), (84, -112, 456)], [10, 9, 8]),
    ("TineCup", [(143, -80, 450), (160, -72, 466), (162, -70, 488)], [9, 8, 8]),
    ("TineOut", [(118, -90, 420), (150, -74, 416), (178, -60, 422), (199, -52, 440)], [11, 10, 9, 7]),
    ("TineLamp", [(100, -92, 408), (134, -66, 394), (162, -46, 386), (189, -38, 378)], [11, 9, 8, 7]),
    ("TineBack", [(140, -80, 446), (134, -46, 458), (120, -26, 478)], [8, 7, 5]),
):
    mk.tube(nm_, pts, r, "wood", G, sides=7, sub=3, col2="wood_lt", sym=True)
for nm_, p_, s_ in (("TipIn", (50, -127, 440), 9), ("TipMid", (83, -113, 463), 9)):
    mk.cbox(nm_, p_, (s_ * 1.9, s_ * 1.9, s_ * 1.6), "tip", G, ch=4, sym=True, glow="tip")
bell("LampA", (176, -42, 334), 24, G, 18, cage=True)
bell("LampA2", (-176, -42, 334), 24, G, 18, cage=True)
bell("LampB", (-203, -54, 385), 14, G, 6, cage=True)
bell("LampB2", (196, -46, 390), 13, G, 6, cage=True)


def bloom(name, p, n, r, cup=0.55, petals=5, spin=0.0):
    """Fleur en coupe : dessous lavande, dessus rose, coeur lumineux."""
    n = Vector(n).normalized()
    _, s, t = mk._frame(n, (0, 0, 1) if abs(n.z) < 0.9 else (0, 1, 0))
    p = Vector(p)
    for i in range(petals):
        a = spin + i / petals * math.tau
        d = s * math.cos(a) + t * math.sin(a)
        for lay, (off, c0, c1) in enumerate(((-2.2, "petal", "cc8cf8"), (0, "petal_in", "f9b4ea"))):
            mk.oval(f"{name}_{i}{lay}", p + d * r * 0.08 + n * off, d + n * cup, n - d * cup, r, r * (0.98 if lay == 0 else 0.9), c0, c1, G, thick=2.4, fold=-0.12)
    q = p + n * r * 0.24
    mk.cbox(f"{name}_H", tuple(q), (r * 0.42,) * 3, "heart", G, ch=r * 0.1, glow="heart")


bloom("CupL", (163, -70, 492), (0.12, -0.35, 1), 31)
bloom("CupR", (-163, -70, 490), (-0.12, -0.35, 1), 30, spin=0.5)
bloom("OutL", (203, -54, 442), (0.8, -0.65, 0.35), 27, cup=0.35)
bloom("OutR", (-203, -52, 442), (-0.9, 0.1, 0.4), 20, cup=0.6)
bloom("Fr1", (66, -118, 392), (0.05, -1, 0.15), 22, cup=0.2)
bloom("Fr2", (125, -104, 412), (0.15, -1, 0.1), 25, cup=0.2, spin=0.4)
bloom("Fr3", (164, -84, 432), (0, -0.7, 0.7), 16, cup=0.5)
bloom("Fr4", (-186, -66, 430), (-0.2, -0.7, 0.7), 13, cup=0.5)
for i, (x, y, z, d, s_, c_) in enumerate((
    (108, -72, 462, (-1, -0.2, 0.35), 32, "leaf"), (112, -72, 456, (-0.8, -0.2, -0.5), 24, "leaf"), (186, -52, 408, (1, 0, -0.1), 26, "leaf"),
    (152, -52, 384, (0, 0, -1), 26, "leaf"), (118, -72, 503, (0.5, -0.4, 0.7), 20, "moss"), (128, -98, 424, (0.4, -0.5, 1), 22, "moss"),
    (100, -84, 398, (-0.3, 0.3, -1), 24, "leaf_lt"), (206, -50, 446, (0.8, 0.5, 0.6), 30, "leaf"), (74, -96, 384, (0.3, 0.2, -1), 20, "leaf"),
    (146, -66, 470, (0.7, 0.6, 0.3), 24, "leaf_lt"), (92, -110, 418, (0.8, -0.2, 0.5), 20, "leaf_lt"), (136, -40, 460, (0.5, 1, 0), 24, "leaf"))):
    for sx in (1, -1):
        if sx < 0 and i in (6, 11):
            continue
        q = 1 if sx > 0 else rnd.uniform(0.9, 1.15)
        mk.oval(f"ALeaf{i}{sx}", (x * sx, y, z), (d[0] * sx, d[1], d[2]), (0.2 * sx, -1, 0.5), s_ * q * 1.15, s_ * 0.62, mk.shade(c_, 0.85), mk.shade(c_, 1.2), G, thick=3)
for i, (x, y, z, s_) in enumerate(((60, -112, 372, 14), (112, -100, 420, 12), (142, -90, 440, 11), (122, -80, 500, 12), (44, -112, 356, 16), (150, -78, 414, 11), (56, -90, 384, 12))):
    mk.cbox(f"AMoss{i}", (x, y, z), (s_ * 1.3, s_, s_), "moss_lt" if i % 2 else "moss", G, ch=3, sym=True, rot=(0, -30, 0))

for o in vk.mesh_objects():  # bois et fleurs penchés vers l'arrière, comme sur la vue de côté
    if o.name not in BEFORE:
        z0 = 345 * mk.S["u"] - o.parent["world"][2]
        for v in o.data.vertices:
            v.co.y += 0.3 * (v.co.z - z0)

# ---------------- DOS : pousses ; QUEUE : fougères ----------------


def fern(name, pts, g, n=6, size=26, c0="fern_dk", c1="fern", c2="fern_lt", up=(0, -0.6, 1)):
    P = mk.spline(pts, 4)
    mk.tube(name + "S", pts, [3.2, 2.4, 1.4], "moss_dk", g, sides=4, sub=2)
    for i in range(n):
        t = (i + 0.8) / (n + 0.3)
        q = t * (len(P) - 1)
        a = int(q)
        p = P[a].lerp(P[min(a + 1, len(P) - 1)], q - a)
        d = (P[min(a + 1, len(P) - 1)] - P[a] if a < len(P) - 1 else P[a] - P[a - 1]).normalized()
        nn = Vector(up)
        nn = (nn - d * nn.dot(d)).normalized()
        s = d.cross(nn).normalized()
        ln = size * (1.05 - 0.6 * t)
        for sd in (1, -1):
            mk.oval(f"{name}{i}{sd}", tuple(p), s * sd + d * 0.55, nn, ln, ln * 0.5, mk.mix(c0, c1, t), mk.mix(c1, c2, t), g, thick=2.4)
    mk.oval(f"{name}T", tuple(P[-2]), P[-1] - P[-2], up, size * 0.7, size * 0.34, c1, c2, g, thick=2.4)


G = "Torso_Grp"
fern("SpA", [(-10, -4, 224), (-12, 0, 238), (-16, 6, 252)], G, 2, 17, up=(0, -1, 0.2))
fern("SpB", [(16, 36, 224), (18, 40, 242), (20, 46, 262)], G, 3, 19, up=(0.6, -1, 0.2))
fern("SpC", [(-22, 62, 224), (-26, 66, 236), (-30, 72, 250)], G, 2, 17, up=(-0.6, -1, 0.2))
G = "Tail_Grp"
mk.hull("Puff", [(0, 132, 226), (-16, 108, 206), (16, 106, 206), (-27, 108, 186), (27, 108, 186), (0, 152, 194), (-17, 146, 178), (17, 146, 178), (0, 112, 168), (-9, 142, 212),
                 (9, 142, 212)], "tan", G, col_top="tan_lt")
for i in range(18):  # rosace autour de la queue claire
    a = i / 18 * math.tau
    c_, s_ = math.cos(a), math.sin(a)
    r = 34 if i % 2 else 26
    mk.leaf(f"Ros{i}", (c_ * 16, 107 + (i % 2) * 4, 188 + s_ * 16), (c_, 0.28 + 0.2 * (i % 2), s_), (0, 1, 0.1), r + 20, 21, "fern_dk", "fern_lt" if s_ > -0.2 else "teal", G,
            thick=0.14, col_mid="fern")
for i, pts in enumerate(([(14, 106, 212), (28, 134, 238), (38, 164, 250)], [(-14, 106, 204), (-34, 138, 210), (-46, 168, 206)], [(6, 104, 212), (8, 114, 246), (10, 118, 280)],
                         [(10, 108, 194), (20, 134, 184), (28, 152, 164)], [(-6, 106, 210), (-22, 132, 238), (-30, 158, 256)], [(-10, 108, 192), (-22, 130, 178), (-30, 146, 160)])):
    fern(f"Fern{i}", pts, G, 5, 28, up=(0.5 if i % 2 == 0 else -0.5, -0.5, 1) if i != 2 else (0, 1, 0.2))
mk.tube("BudStem", [(-4, 108, 212), (-4, 114, 240), (-2, 120, 264)], [6, 5, 5], "wood", G, sides=6, sub=2, col2="wood_lt")
mk.cbox("BudCup", (-2, 120, 267), (20, 20, 8), "petal", G, ch=3, col_top="petal_in")
mk.cbox("Bud", (-2, 120, 274), (15, 15, 9), "tip", G, ch=3, glow="tip")

# lueurs qui tournent autour des bois
for i in range(6):
    a = i / 6 * math.tau
    r = 150 + 50 * (i % 3) / 2
    s_ = 5 if i % 3 else 7
    mk.cbox(f"Mote{i}", (math.cos(a) * r, -80 + math.sin(a) * r * 0.8, 330 + 66 * math.sin(i * 2.3)), (s_, s_, s_), "mote", "Motes_Grp", ch=0, glow="mote", rot=(45, 0, 45))

vk.ground()

# =================================================================== ANIMATIONS
root = vk.S["root"]
LEGS = {"LegFL_Grp": 0.0, "LegBR_Grp": 0.05, "LegFR_Grp": 0.5, "LegBL_Grp": 0.55}
petals = vk.fx_burst("FX_Petals", (0, -0.7, 3.0), 26, 0.08, "fx_petal", radius=1.2, spread_z=0.6, seed=4)
for f in range(0, 47, 2):
    for g, ph in LEGS.items():
        k(g, "Move", f, rot=(28 * math.sin(math.tau * (f / 23.5 + ph)), 0, 0))
    k("Torso_Grp", "Move", f, loc=(0, 0, 0.07 * abs(math.sin(math.tau * f / 23.5))))
    k("Head_Grp", "Move", f, rot=(4 * math.sin(math.tau * f / 23.5 + 1), 0, 0))
    k("Tail_Grp", "Move", f, rot=(5 * math.sin(math.tau * f / 23.5), 0, 7 * math.sin(math.tau * f / 47)))
for f, x, y, z in ((0, 0, 0, 0), (8, -4, 3, 16), (18, -4, 2, 18), (28, 5, -3, -14), (38, 5, -2, -14), (47, 0, 0, 0)):
    k("Head_Grp", "Idle", f, rot=(x, y, z))
for f, a in ((0, 0), (12, 10), (24, 0), (36, -10), (47, 0)):
    k("Tail_Grp", "Idle", f, rot=(a * 0.4, 0, a))
for seg in ("Move", "Idle"):
    for f in range(0, 48, 4):
        k("Motes_Grp", seg, min(f, 47), rot=(0, 0, min(f, 47) * 7.5), interp="LINEAR")
for f, s in ((0, 2.2), (12, 3.6), (24, 2.2), (36, 3.6), (47, 2.2)):
    km("lamp", "Idle", f, s)
for f, y, p in ((0, 0, 0), (5, 0.25, -9), (12, 0.08, -12), (18, 0.22, -9), (26, -0.1, -12), (32, -0.7, 9), (38, -1.0, -5), (47, 0, 0)):
    k(root, "Hook", f, loc=(0, y, 0), rot=(p, 0, 0))
for f, a in ((0, 0), (5, -26), (28, -28), (34, 22), (40, -14), (47, 0)):
    for g in ("LegFL_Grp", "LegFR_Grp"):
        k(g, "Hook", f, rot=(a, 0, 0))
for f in range(4, 30, 4):
    k("Head_Grp", "Hook", f, rot=(6, 12 if (f // 4) % 2 else -12, 0))
k("Head_Grp", "Hook", 36, rot=(0, 0, 0))
for f, x in ((0, 0), (8, 26), (14, 30), (19, -26), (28, -20), (40, 0), (47, 0)):
    k("Head_Grp", "Attack", f, rot=(x, 0, 0))
for f, a in ((0, 0), (8, 18), (14, 20), (19, -34), (26, -20), (34, 0)):
    k("LegFL_Grp", "Attack", f, rot=(a, 0, 0))
    k("LegFR_Grp", "Attack", f, rot=(a * 0.6, 0, 0))
for f, z, p in ((0, 0, 0), (10, -0.05, 4), (19, 0.25, -8), (28, 0, 0), (47, 0, 0)):
    k(root, "Attack", f, loc=(0, 0, z), rot=(p, 0, 0))
for f, s in ((0, 2.2), (14, 2.2), (19, 8), (32, 2.2)):
    km("lamp", "Attack", f, s)
vk.fx_pop(petals, "Attack", 18, 42, grow=2.3, rise=(0, -0.8, 0.4), spin=(0, 0, 60))

mk.done(OUT, "sylva_stag.blend", RENDER, ANIM)
