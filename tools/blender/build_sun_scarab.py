"""Sun-Scarab (Peu commun) : scarabée d'émail turquoise cerclé d'or, grande corne, petit soleil qui flotte devant lui.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_sun_scarab.py -- --out assets\\monsters\\sun_scarab [--norender] [--noanim]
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

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/sun_scarab")

HEX = {
    "teal": "1f7f74", "teal_lt": "3fae96", "teal_dk": "155a58", "blue": "207a94", "cyan": "42b8c0", "gold": "c79a4a", "gold_lt": "eccf86", "gold_dk": "93692e",
    "leg": "9c7050", "leg_lt": "c69e72", "leg_dk": "75503a", "green": "7f9a58", "amber": "f08a1c", "amber_lt": "ffd46a", "amber_dk": "c4500e", "ink": "17120f", "shine": "f2ecc0",
}
GLOW = {"spark": ("ffe9a8", 2.0), "orb": ("ffb03a", 1.8), "fx_sun": ("ffc24a", 0.8)}
mk.setup("SunScarab", HEX, GLOW, px_height=415, height=2.3, texel=0.05, seed=19)
rnd = random.Random(12)
mk.group("Torso_Grp", (0, 60, 130))
mk.group("Head_Grp", (0, -80, 200))
mk.group("Orb_Grp", (0, -236, 66))
LEGS = {"FL": (1, -100), "FR": (-1, -100), "ML": (1, 24), "MR": (-1, 24), "BL": (1, 140), "BR": (-1, 140)}
for key, (sx, y) in LEGS.items():
    mk.group(f"Leg{key}_Grp", (104 * sx, y, 140))


def enamel(x, y, z, n, hot=None):
    """Émail en pixels : turquoise, bleu, reflets dorés près de `hot`."""
    r, q = cell(13, x, y, z), cell(34, x + 9, y, z)
    c = "blue" if q > 0.86 else "cyan" if q > 0.78 and r > 0.4 else "teal_lt" if q > 0.5 else "teal" if q > 0.16 else "teal_dk"
    c = mk.mix(c, "teal", 0.25 + 0.3 * r)
    if hot:
        d = math.sqrt(sum(((a - b) / s) ** 2 for a, b, s in zip((abs(x), y, z), hot[0], hot[1])))
        if d + 0.35 * r < 0.62:
            return "shine" if r > 0.55 else "gold_lt"
        if d + 0.5 * r < 1:
            return mk.mix(c, "gold_lt", 0.45)
    return c


# ---------------- ÉLYTRES : dôme lisse cerclé d'or ----------------
G = "Torso_Grp"
DOME = [(178, 184, 176, 66), (206, 190, 180, 66), (250, 182, 172, 62), (296, 158, 150, 54), (336, 120, 116, 44), (362, 74, 76, 36), (374, 30, 36, 32)]


def dome(x, y, z, n):
    return enamel(x, y, z, n, ((84, 180, 300), (60, 60, 50)))


before = dk.names()
prism("Dome", G, [(z, dk.ngon(rx, ry, cy, 20, 2.1)) for z, rx, ry, cy in DOME], dome, px=9)
hit = mk.surface(dk.since(before))


def trim(name, pts, r=11, col="gold"):
    mk.tube(name, pts, r, col, G, sides=5, sub=1, col2="gold_lt" if col == "gold" else None, smooth=False)


for sx in (1, -1):  # couture centrale double et arceau avant
    line = mk.on(hit, [(15 * sx, -104, 0), (15 * sx, -40, 0), (15 * sx, 60, 0), (15 * sx, 160, 0), (15 * sx, 232, 0)], "z+", 2, steps=4) + mk.on(hit, [(15 * sx, 600, z) for z in (300, 260, 210, 180, 152)], "y+", 2, steps=1)
    trim(f"Seam{sx}", line, 11)
mk.tube("SeamMid", [(0, y, z + 2) for _, y, z in mk.on(hit, [(0, -100, 0), (0, 60, 0), (0, 236, 0)], "z+", 0, steps=6) + mk.on(hit, [(0, 600, z) for z in (300, 260, 210, 180)], "y+", 0, steps=1)], 6, "ink", G, sides=4, sub=1, smooth=False)
arch = []
for i in range(15):
    a = math.pi * i / 14
    d = Vector((math.cos(a), 0, math.sin(a)))
    p, n = hit(Vector((0, -72, 190)) + d * 500, -d)
    if p is not None:
        arch.append(tuple(p + d * 3))
trim("Arch", [(190, -78, 176)] + arch + [(-190, -78, 176)], 14)
# bord bas en marches : plus haut à l'avant
RIM = [(-86, 184), (-20, 184), (-20, 172), (70, 172), (70, 160), (150, 160), (150, 148)]
for sx in (1, -1):
    pts = []
    for y, z in RIM:
        d = Vector((sx, 0, 0))
        p, n = hit((sx * 600, y, max(180, z)), -d)
        pts.append((p.x + 4 * sx, y, z))
    back = [(sx * 120, 226, 146), (sx * 66, 246, 142), (0, 254, 142)]
    trim(f"Rim{sx}", pts + back, 13)
prism("Under", G, [(92, dk.ngon(96, 130, 50, 14)), (112, dk.ngon(142, 168, 54, 14)), (182, dk.ngon(176, 182, 64, 14))], lambda x, y, z, n: "teal_dk" if cell(18, x, y, z) > 0.3 else "teal", px=12)
mk.cbox("Plate", (0, 226, 120), (56, 30, 50), "teal", G, ch=5, col_top="teal_lt")

# ---------------- TÊTE À FACETTES ----------------
G = "Head_Grp"


def hr(hw, f, fx, b=-56, d=64):
    return [(-fx, f), (fx, f), (hw, f + d), (hw, b), (-hw, b), (-hw, f + d)]


prism("Skull", G, [(112, hr(76, -186, 34)), (142, hr(122, -212, 44)), (176, hr(138, -220, 46)), (226, hr(136, -214, 44)), (278, hr(112, -168, 44, d=46)), (312, hr(80, -120, 40, d=28)), (326, hr(56, -96, 30, d=20))],
      lambda x, y, z, n: enamel(x, y, z, n, ((60, -150, 262), (46, 50, 26))), px=11)
O = {"K": "ink", "R": "amber_dk", "A": "amber", "Y": "amber_lt", "W": "fff8dc"}
EYE = [".KKKK.", "KRRRRK", "KRWWAK", "KRWWAK", "KRAAAK", "KRAYYK", ".KKKK."]
dk.decal("Eye", G, (46, -220), (138, -156), 148, EYE, O, 10.4, start=2, out=3, cz=9.6)
for sx in (1, -1):
    mk.cbox(f"Mand{sx}", (56 * sx, -214, 128), (36, 30, 26), "gold", G, ch=6, rot=(0, 40 * sx, 0), col_top="gold_lt")
    mk.cbox(f"Lid{sx}", (92 * sx, -190, 220), (70, 26, 12), "teal_dk", G, ch=3, rot=(0, 6 * sx, 34 * sx), col_top="teal")
# corne dorée courbe à section carrée
H = [(0, -150, 262), (0, -186, 292), (0, -210, 334), (0, -212, 372), (0, -196, 404), (0, -182, 418)]
R = [(30, 48), (29, 42), (27, 34), (24, 26), (18, 16), (8, 7)]
rings = []
P = [Vector(p) for p in H]
for i, p in enumerate(P):
    d = (P[min(i + 1, 5)] - P[max(i - 1, 0)]).normalized()
    s = Vector((0, d.z, -d.y))
    hw, th = R[i]
    rings.append([tuple(p + Vector((x * hw, 0, 0)) + s * y * th * 0.72) for x, y in ((-1, -0.7), (-0.7, -1), (0.7, -1), (1, -0.7), (1, 0.7), (0.7, 1), (-0.7, 1), (-1, 0.7))])
mk.loft("Horn", rings, lambda i, j: ("gold_dk", "gold", "gold", "gold_lt", "gold_lt", "gold_lt")[i], G, facet=0.08)
mk.cbox("HornBase", (0, -146, 262), (84, 74, 30), "gold_dk", G, rot=(38, 0, 0), ch=7, col_top="gold")
for i in range(9):
    t = 0.18 + i * 0.07
    p = P[0].lerp(P[3], t) if False else mk.spline(H, 8)[int(4 + i * 2.2)]
    for sx in (1, -1):
        mk.cbox(f"HornDot{i}{sx}", (sx * (29 - i * 0.6), p.y + (6 if i % 2 else -6), p.z), (3.5, 9, 9), "gold_dk", G, ch=0)

# ---------------- PATTES ----------------
for key, (sx, y0) in LEGS.items():
    g = f"Leg{key}_Grp"
    fy = {"F": -34, "M": 0, "B": 30}[key[0]]
    x = sx * (176 if key[0] != "M" else 200)
    mk.cbox(f"Hip{key}", (sx * 134, y0 + fy * 0.35, 142), (86, 54, 44), "leg_dk", g, ch=9, rot=(0, -8 * sx, -fy * 0.6 * sx), col_top="leg")
    mk.hull(f"Thigh{key}", [(x + a * w, y0 + fy + b * d, z) for a in (-1, 1) for b in (-1, 1) for w, d, z in ((25, 24, 50), (29, 28, 74), (27, 26, 118), (18, 18, 136))], "leg", g, col_top="leg_lt")
    for i in range(3):
        s = rnd.choice((-1, 1))
        mk.cbox(f"Px{key}{i}", (x + sx * 27, y0 + fy + 10 * rnd.randint(-1, 1), 60 + 10 * rnd.randint(0, 5)), (5, 10, 10), rnd.choice(("green", "leg_lt", "leg_dk", "green")), g, ch=0)
    mk.cbox(f"Foot{key}", (x + 4 * sx, y0 + fy * 1.25, 22), (56, 58, 44), "leg", g, ch=7, col_top="leg_lt")

# ---------------- PETIT SOLEIL ----------------
G = "Orb_Grp"
C = Vector((0, -236, 66))
mk.ball("Orb", tuple(C), 35, "amber", G, col_top="amber_lt", sub=2)
mk.ball("OrbCore", tuple(C + Vector((0, -16, 8))), 22, "orb", G, sub=1)
for o in vk.mesh_objects():
    if o.name == "OrbCore":
        o.data.materials.clear()
        o.data.materials.append(vk.mat("orb"))
for i, (a, r, z, s) in enumerate(((0.3, 56, 18, 6), (1.4, 60, -22, 8), (2.4, 54, 26, 5), (3.5, 62, -6, 7), (4.5, 56, -28, 5), (5.5, 60, 10, 8))):
    mk.cbox(f"Spark{i}", tuple(C + Vector((math.cos(a) * r, math.sin(a) * r, z))), (s, s, s), "spark", G, ch=0, rot=(45, 35, 0), glow="spark")

vk.ground()
# ---------------- ANIMATIONS ----------------
fx = vk.fx_burst("FX_Sun", (0, -1.7, 0.5), 18, 0.09, "fx_sun", radius=0.8, spread_z=0.3, seed=2)
dk.anim_walk({"LegFL_Grp": 0, "LegMR_Grp": 0.05, "LegBL_Grp": 0.1, "LegFR_Grp": 0.5, "LegML_Grp": 0.55, "LegBR_Grp": 0.6}, amp=20, bob=0.04)
dk.anim_sway("Head_Grp", "Idle", 8)
dk.anim_spin("Orb_Grp")
dk.anim_hook("Head_Grp", 0.6)
dk.anim_attack("Head_Grp", fx=fx, glow="orb", dip=20)
mk.done(OUT, "sun_scarab.blend", RENDER, ANIM)
