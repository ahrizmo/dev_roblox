"""Cactus-Pug (Peu commun) : carlin-cactus à côtes, piquants de paille, grande fleur rose sur la tête.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_cactus_pug.py -- --out assets\\monsters\\cactus_pug [--norender] [--noanim]
Coordonnées en pixels de la planche agrandie 2 fois (mesh_kit, desert_kit) ; exporté par export_monster_mesh.py.
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import desert_kit as dk  # noqa: E402
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
from desert_kit import cell, noise, prism  # noqa: E402
from mathutils import Vector  # noqa: E402
from voxel_kit import k  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/cactus_pug")

HEX = {
    "gr": "5a9a54", "gr_lt": "78b46a", "gr_dk": "3f7a45", "gr_dp": "2d5f3a", "ear": "36583a", "ear_dk": "274430", "tan": "d6a05c", "tan_dk": "b67f42", "spine": "f0d29c",
    "muz": "5c3f3a", "muz_lt": "765450", "muz_dk": "2e1e1e", "ink": "1d1a1c", "petal": "d8406a", "petal_lt": "f0708c", "petal_dk": "b02a58", "heart": "f6c23c", "heart_dk": "e09a2a",
}
GLOW = {"fx_petal": ("f0708c", 0.5)}
mk.setup("CactusPug", HEX, GLOW, px_height=470, height=2.6, texel=0.05, seed=17)
rnd = random.Random(8)
mk.group("Torso_Grp", (0, 40, 60))
mk.group("Head_Grp", (0, -20, 210))
mk.group("LegFL_Grp", (92, -58, 130))
mk.group("LegFR_Grp", (-92, -58, 130))
mk.group("LegBL_Grp", (130, 120, 80))
mk.group("LegBR_Grp", (-130, 120, 80))
mk.group("Tail_Grp", (0, 200, 125))


def ribs(rx, ry, cy, n=18, e=2.2, dep=0.09):
    """Section à côtes : sommets en alternance sur la crête et dans le creux."""
    out = []
    for j, (x, y) in enumerate(dk.ngon(1, 1, 0, n * 3, e)):
        d = 1 - dep if j % 3 == 0 else 1
        out.append((x * rx * d, cy + y * ry * d))
    return out


def ribbed(cy_at):
    def color(x, y, z, n):
        if n.z > 0.5:
            return "gr_lt"
        if n.z < -0.5:
            return "gr_dp"
        a = math.atan2(y - cy_at(z), x) / math.tau * 18
        f = (a + 0.17) % 1
        base = mk.mix("gr_dk", "gr", min(1, z / 260))
        if f < 0.3:
            return mk.mix("gr_dp", base, 0.35)
        return mk.mix(base, "gr_lt", 0.75 if 0.5 < f < 0.85 else 0.2)

    return color


# ---------------- CORPS EN CACTUS ----------------
G = "Torso_Grp"
SEC = [(8, 84, 92, 40), (40, 122, 140, 42), (100, 138, 156, 46), (160, 134, 146, 44), (215, 114, 112, 30), (262, 96, 80, 10)]


def cy_at(z):
    return 40 if z < 160 else 40 - (z - 160) * 0.25


before = dk.names()
prism("Body", G, [(z, ribs(rx, ry, cy)) for z, rx, ry, cy in SEC], ribbed(cy_at), px=11)
hit = mk.surface(dk.since(before))
rays = []
for z, n in ((62, 9), (104, 10), (146, 9), (188, 10), (226, 8)):
    for i in range(n):
        a = math.tau * (i + 0.5 * (z % 4 == 0)) / n
        o = Vector((math.cos(a), math.sin(a), 0))
        if abs(o.x) > 0.75 and z < 120:
            continue
        rays.append((Vector((0, 40, z + rnd.uniform(-8, 8))) + o * 500, -o))
dk.spines("Sp", hit, G, rays, "spine", 24, 9, "f8e4b8")


def coat(x, y, z, n):
    r = cell(12, x + 5, y, z)
    if r > 0.93:
        return "gr_dp"
    if r < 0.03:
        return "spine"
    if n.z > 0.5:
        return "gr_lt"
    return mk.mix("gr", "gr_lt", 0.15 + 0.3 * cell(26, x, y, z))


# ---------------- PATTES ----------------
def leg_color(x, y, z, n):
    if z < 26 or z < 34 + 26 * cell(13, x, y) ** 2:
        return "tan" if z > 10 else "tan_dk"
    return coat(x, y, z, n)


for key, sx in (("L", 1), ("R", -1)):
    g = f"LegF{key}_Grp"
    prism(f"FLeg{key}", g, [(0, dk.rect(39, -104, -34, 8, 94)), (40, dk.rect(37, -98, -28, 8, 94)), (110, dk.rect(36, -92, -8, 8, 98)), (176, dk.rect(28, -78, 30, 8, 104)), (200, dk.rect(14, -50, 24, 5, 98))],
          leg_color, px=9, flip=sx < 0)
    for t in (-1, 0, 1):
        mk.cbox(f"FToe{key}{t}", (sx * (94 + t * 25), -112, 17), (23, 42, 34), "tan_dk", g, ch=4, col_top="tan")
    g = f"LegB{key}_Grp"
    mk.hull(f"Haunch{key}", [(sx * x, y, z) for x, s in ((104, 1), (152, 1), (164, 0.78)) for y, z in ((108 + (a - 108) * s, 74 + (b - 74) * s) for a, b in ((58, 62), (72, 110), (100, 136), (148, 132), (176, 96), (174, 28), (150, 12), (74, 20)))],
            "gr_dk", g, col_top="gr_lt")
    for i in range(9):
        mk.cbox(f"HSp{key}{i}", (sx * 164, 74 + 12 * rnd.randrange(0, 7), 40 + 12 * rnd.randrange(0, 7)), (4, 11, 11), "spine" if i % 4 == 0 else "gr_dp" if i % 2 else "gr_lt", g, ch=0)
    mk.cbox(f"BFoot{key}", (sx * 134, 86, 17), (56, 128, 34), "tan_dk", g, ch=5, col_top="tan")
    for t in (-1, 0, 1):
        mk.cbox(f"BToe{key}{t}", (sx * 134 + t * 18, 18, 14), (17, 24, 28), "tan_dk", g, ch=4, col_top="tan")

# ---------------- TÊTE ----------------
G = "Head_Grp"
before = dk.names()
prism("Nape", G, [(150, ribs(80, 60, -4, 16)), (196, ribs(98, 72, -8, 16)), (240, ribs(114, 84, -10, 16)), (330, ribs(108, 78, -12, 16)), (376, ribs(98, 68, -14, 16)), (396, ribs(84, 56, -16, 16))], ribbed(lambda z: -12), px=11)
nape = mk.surface(dk.since(before))
rays = []
for z in (210, 254, 300, 346):
    for i, a in enumerate((25, 58, 90, 122, 155)):
        a = math.radians(a + (12 if z % 8 == 2 else 0))
        o = Vector((math.cos(a), math.sin(a), 0))
        rays.append((Vector((0, -10, z)) + o * 500, -o))
dk.spines("NSp", nape, G, rays, "spine", 26, 9, "f8e4b8")


def fr(hw, f, b=0, d=34, fx=46):
    return [(-fx, f), (fx, f), (hw, f + d), (hw, b), (-hw, b), (-hw, f + d)]


prism("Skull", G, [(168, fr(112, -146)), (184, fr(126, -158)), (246, fr(128, -160)), (252, fr(122, -156)), (338, fr(122, -154)), (362, fr(112, -140)), (376, fr(96, -120, d=24))],
      lambda x, y, z, n: "gr_dk" if n.z < -0.5 else mk.mix("gr", "gr_lt", 0.35 + 0.5 * cell(20, x, y, z)), px=10)
for sx in (1, -1):  # plis du front et des sourcils
    mk.cbox(f"Brow{sx}", (74 * sx, -144, 346), (78, 34, 26), "gr", G, ch=5, rot=(0, 6 * sx, 18 * sx), col_top="gr_lt")
    mk.cbox(f"Fold{sx}", (30 * sx, -152, 334), (18, 22, 60), "gr_dk", G, ch=4, col_top="gr_lt")
    mk.cbox(f"Jowl{sx}", (112 * sx, -128, 214), (30, 46, 60), "gr", G, ch=6, col_top="gr_lt")
mk.cbox("Mid", (0, -156, 352), (26, 22, 60), "gr", G, ch=4, col_top="gr_lt")
mk.cbox("Cap", (0, -36, 388), (170, 130, 20), "gr_dk", G, ch=5, col_top="gr")
for i, (x, y, z) in enumerate(((0, -166, 372), (-62, -140, 372), (62, -140, 372), (-122, -96, 200), (124, -90, 226))):
    mk.cbox(f"FSp{i}", (x, y, z), (10, 14, 22), "spine", G, ch=2)
W, K, B, D, L = "fbf4ea", "1b1a1d", "9a5428", "4a2412", "c47a3c"
EYE = ["..KKKKK..", ".KKWWWKK.", "KKWBBBWWK", "KWBDDDBWK", "KWBWDDBWK", "KWBDDDBWK", "KWLBDBLWK", "KKWLLLWKK", ".KKWWWKK.", "..KKKKK.."]
dk.decal("Eye", G, (46, -155), (122, -121), 244, EYE, {"W": W, "K": K, "B": B, "D": D, "L": L}, 9.0, start=1, out=4)
# museau : deux babines, truffe, pli noir
for sx in (1, -1):
    mk.hull(f"Lip{sx}", [(sx * x, y, z) for x, z in ((2, 266), (52, 266), (86, 236), (84, 204), (58, 190), (34, 196), (2, 226)) for y in (-152, -188)] +
            [(sx * x, -196, z) for x, z in ((8, 256), (46, 256), (72, 232), (66, 208), (44, 204), (10, 230))], "muz", G, col_top="muz_lt")
    mk.cbox(f"Smile{sx}", (sx * 24, -196, 218), (52, 7, 9), "muz_dk", G, ch=0, rot=(0, 42 * sx, 0))
    for i, (x, z) in enumerate(((34, 238), (58, 244), (54, 220))):
        mk.cbox(f"Dot{sx}{i}", (sx * x, -196, z), (9, 5, 9), "muz_dk", G, ch=0)
    mk.cbox(f"Wrinkle{sx}", (sx * 40, -162, 278), (60, 20, 15), "ear_dk", G, ch=3, rot=(0, 30 * sx, 0))
mk.hull("Chin", [(x, y, z) for x, z in ((-46, 172), (46, 172), (-46, 200), (46, 200), (0, 226)) for y in (-150, -186)], "muz", G, col_top="muz_dk")
mk.cbox("Nose", (0, -190, 282), (58, 30, 28), "ink", G, ch=6, col_top="34303a")
mk.cbox("NoseLow", (0, -194, 262), (24, 18, 20), "ink", G, ch=3)
# oreilles tombantes
for sx in (1, -1):
    mk.hull(f"EarTop{sx}", [(sx * x, y, z) for y in (-66, 18) for x, z in ((90, 362), (96, 392), (140, 392), (174, 352), (150, 338), (118, 352))], "ear", G, col_top="gr_dp")
    mk.hull(f"Ear{sx}", [(sx * (x + d), y, z) for d in (0, 36) for x, y, z in ((130, -70, 362), (140, 22, 362), (138, -72, 306), (138, 20, 306), (132, -48, 278), (132, 0, 278))], "ear_dk", G, col_top="ear")
    mk.cbox(f"EarLine{sx}", (sx * 172, -24, 332), (9, 12, 46), "ear_dk", G, ch=0, rot=(0, 9 * sx, 0))
# fleur
C = Vector((0, -36, 402))
for ring, (n, L, el, c0, c1) in enumerate(((10, 88, 14, "petal_dk", "petal"), (9, 74, 36, "petal", "petal_lt"), (6, 52, 60, "petal", "petal_lt"))):
    for i in range(n):
        a = math.tau * (i + 0.5 * ring) / n
        e = math.radians(el)
        d = Vector((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e)))
        q = d.to_track_quat("Y", "Z").to_euler()
        mk.hull(f"Petal{ring}{i}", [(x * w, y, z) for y, w in ((10, 9), (L * 0.55, 17), (L, 10)) for x in (-1, 1) for z in (-5, 6)], c0, G, col_top=c1, at=tuple(C + Vector((0, 0, ring * 5))),
                rot=tuple(math.degrees(v) for v in q))
for i in range(7):
    a = i * 2.4
    mk.cbox(f"Pist{i}", tuple(C + Vector((math.cos(a) * 13 * (i > 0), math.sin(a) * 13 * (i > 0), 50 - 8 * (i > 0)))), (14, 14, 30), "heart_dk", G, ch=3, col_top="heart")

# ---------------- QUEUE EN TIRE-BOUCHON ----------------
G = "Tail_Grp"
before = dk.names()
mk.tube("Tail", [(0, 186, 118), (4, 226, 106), (6, 266, 132), (6, 276, 176), (4, 244, 204), (2, 212, 190), (2, 212, 162), (2, 236, 156)], [22, 21, 19, 17, 15, 14, 12, 10], "gr_dk", G, sides=6, sub=2,
        col2="gr", smooth=False)
th = mk.surface(dk.since(before))
dk.spines("TSp", th, G, [((4, 600, 130), (0, -1, 0)), ((4, 600, 180), (0, -1, 0)), ((4, 246, 600), (0, 0, -1)), ((600, 262, 140), (-1, 0, 0)), ((600, 250, 198), (-1, 0, 0)), ((-600, 268, 170), (1, 0, 0))],
          "spine", 22, 9, "f8e4b8")

vk.ground()
# ---------------- ANIMATIONS ----------------
fx = vk.fx_burst("FX_Petals", (0, -1.0, 1.6), 16, 0.09, "fx_petal", radius=0.7, spread_z=0.3, seed=2)
dk.anim_walk({"LegFL_Grp": 0, "LegBR_Grp": 0.05, "LegFR_Grp": 0.5, "LegBL_Grp": 0.55}, amp=26)
dk.anim_sway("Head_Grp", "Idle", 10, axis=1)
dk.anim_sway("Tail_Grp", "Idle", 18, turns=4)
dk.anim_hook("Head_Grp")
dk.anim_attack("Head_Grp", fx=fx)
mk.done(OUT, "cactus_pug.blend", RENDER, ANIM)
