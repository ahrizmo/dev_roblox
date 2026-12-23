"""Void-Sovereign (Mythique) : roi du vide couronné, quatre mains, orbes, halo de supernova et robe qui se dissout.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_void_sovereign.py -- --out assets\\monsters\\void_sovereign [--norender] [--noanim]
Coordonnées en pixels de la planche agrandie 2 fois (mesh_kit, desert_kit, void_kit) ; exporté par export_monster_mesh.py.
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
from desert_kit import cell, noise  # noqa: E402
from mathutils import Vector  # noqa: E402
from voxel_kit import k  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/void_sovereign")

HEX = {"ink": "08060f", "dp": "151220", "base": "211d2e", "mid": "302c40", "lt": "47435a", "ind": "2c1a60", "vio": "4c2a92", "pur": "7440bc", "lil": "a468d8", "pinkm": "c67cda"}
GLOW = {"eye": ("ff8cf4", 1.7), "core": ("fff0ff", 1.7), "nova": ("f6b4fa", 1.4), "nova_dk": ("c868dc", 1.1), "ray": ("e48cee", 1.2), "trim": ("8c3ce0", 1.0), "fx_void": ("e48cee", 1.0)}
mk.setup("VoidSovereign", HEX, GLOW, px_height=555, height=5.0, texel=0.06, seed=56)
rnd = random.Random(11)
mk.group("Torso_Grp", (0, 0, 180))
mk.group("Head_Grp", (0, -14, 296))
HALO = (0, 74, 388)
mk.group("Halo_Grp", HALO)
SIDES = {"L": 1, "R": -1}
for key, sx in SIDES.items():
    mk.group(f"Arm{key}_Grp", (96 * sx, 0, 262))
    mk.group(f"Hand{key}_Grp", (178 * sx, 60, 262))
    mk.group(f"OrbA{key}_Grp", (208 * sx, -62, 212))
    mk.group(f"OrbB{key}_Grp", (214 * sx, 66, 326))
mk.group("Swirl_Grp", (0, 0, 60))
mk.group("Motes_Grp", (0, 0, 200))
C = 11


def cloth(x, y, z, n):
    r = cell(22, x, y, z)
    if n[2] > 0:
        return "lt" if r > 0.45 else "mid"
    if cell(11, x, y, z) > 0.94:
        return "lt"
    return "mid" if r > 0.72 else "dp" if r < 0.25 else "base"


# ---------------- ROBE ET BUSTE ----------------
ROBE = [(0, 16, 54, -46, 46), (16, 34, 66, -58, 58), (34, 56, 62, -54, 56), (56, 78, 70, -62, 62), (78, 100, 64, -58, 60), (100, 122, 74, -66, 66), (122, 150, 80, -72, 70), (150, 178, 76, -70, 68), (178, 206, 72, -68, 64),
        (206, 236, 80, -74, 66), (236, 262, 92, -76, 68), (262, 288, 104, -72, 66), (288, 306, 84, -62, 58)]
CAPE = dk.union(dk.box(-34, 34, -92, -60, 128, 256), dk.box(-58, 58, -86, -60, 166, 268), dk.box(-22, 22, -92, -60, 106, 140), dk.mirror(dk.box(66, 88, -52, 44, 104, 150)))
CHEV = {(0, 17), (0, 16), (1, 17), (1, 18), (2, 18), (2, 19), (3, 19), (3, 20), (4, 20), (4, 21), (5, 21), (5, 22), (6, 22), (6, 23)}


def robe(x, y, z, n):
    a, b = math.floor(abs(x) / C), math.floor(z / C)
    if z < 118:  # le bas se dissout : violet constellé
        r, q = cell(11, x, y, z), cell(33, x, y, z)
        if r > 0.972:
            return "ray"
        t = (z - 96) / 22 + (r - 0.5) * 2.4
        if t < 0:
            return "vio" if q > 0.55 else "ind" if q > 0.15 else "pur" if r > 0.5 else "vio"
    if n[1] < 0:
        if (a, b) in CHEV:
            return "trim"
        if (a, b) in {(0, 13), (0, 14), (0, 12), (1, 14)}:
            return "trim"
    if z < 210 and cell(11, x, y, z + 3) > 0.965:
        return "pinkm"
    return cloth(x, y, z, n)


dk.vox("Robe", "Torso_Grp", C, (-110, -99, 0), (110, 77, 308), dk.union(vo.layers(ROBE, 18), CAPE), robe)
for sx in (1, -1):  # col et épaulières en écailles de pierre
    for i, (x, y, z, w, d, h, r) in enumerate(((106, -6, 294, 66, 96, 30, 14), (122, -4, 276, 50, 84, 26, 22), (92, -10, 316, 52, 80, 26, 8), (112, 6, 330, 30, 46, 30, 24), (134, -2, 300, 24, 40, 34, 30), (70, -52, 288, 56, 40, 26, 10))):
        mk.cbox(f"Paul{sx}{i}", (x * sx, y, z), (w, d, h), "mid" if i % 2 else "base", "Torso_Grp", rot=(0, r * sx, 0), ch=4, col_top="lt")
    for i, (x, z, s) in enumerate(((84, 330, 13), (120, 316, 11), (98, 300, 11))):
        mk.cbox(f"Gem{sx}{i}", (x * sx, -56 + i * 4, z), (s, s, s), "trim", "Torso_Grp", ch=0, glow="trim")
    for i in range(5):  # col en V
        mk.cbox(f"Collar{sx}{i}", ((10 + 15 * i) * sx, -86 + i * 3, 232 + 13 * i), (24, 22, 24), "lt" if i % 2 else "mid", "Torso_Grp", ch=3)

# ---------------- TÊTE COURONNÉE ----------------
G = "Head_Grp"
HEAD = dk.union(vo.layers([(288, 308, 40, -68, 30), (308, 372, 58, -76, 44), (372, 388, 66, -86, 48), (388, 404, 54, -74, 40), (404, 416, 40, -56, 30)], 14), dk.box(-32, 32, -92, -60, 286, 316), dk.box(-58, 58, -92, -64, 352, 374),
                dk.mirror(dk.box(18, 34, -98, -70, 292, 328)))


def head(x, y, z, n):
    a = abs(x)
    if n[1] < 0:
        if 296 < z < 318 and a < 18:
            return "ink"
        if 328 < z < 352 and a < 48:
            return "ink"
    if 374 < z < 386 and n[2] <= 0:
        return "lt" if cell(11, x, y) > 0.5 else "mid"
    return cloth(x, y, z, n)


dk.vox("Skull", G, C, (-77, -110, 286), (77, 55, 418), HEAD, head)
for sx in (1, -1):
    mk.cbox(f"Eye{sx}", (29 * sx, -80, 340), (32, 8, 15), "eye", G, ch=0, glow="eye", rot=(0, -6 * sx, 0))
    mk.cbox(f"Fang{sx}", (25 * sx, -98, 306), (15, 14, 32), "mid", G, ch=2, col_top="lt")
    # cornes latérales de la couronne
    for i, (x, y, z, w, h, c, r) in enumerate(((62, -34, 392, 30, 34, "ind", 24), (74, -36, 418, 25, 38, "vio", 16), (80, -36, 448, 20, 38, "pur", 4), (76, -36, 478, 14, 34, "lil", -10))):
        mk.cbox(f"Horn{sx}{i}", (x * sx, y, z), (w, w * 1.1, h), c, G, rot=(0, r * sx, 0), ch=3, taper=(0.85, 0.85), col_top="lil" if i > 1 else "pur")
for i, (y, z, w, h, c) in enumerate(((-88, 392, 22, 40, "vio"), (-88, 424, 17, 40, "pur"), (-86, 456, 12, 34, "lil"))):
    mk.cbox(f"Mid{i}", (0, y, z), (w, w, h), c, G, ch=3, col_top="lil", taper=(0.85, 0.85))
mk.cbox("Jewel", (0, -100, 376), (15, 8, 16), "eye", G, ch=0, glow="eye")

# ---------------- HALO DE SUPERNOVA ----------------
def nova(r, a, i, j):
    q = r + 26 * (noise(i // 2, j // 2, 3) - 0.5) + 16 * math.sin(a * 6) * (r / 150)
    if q < 50:
        return ("core", 12)
    if q < 76:
        return ("nova", 14)
    if q < 96:
        return ("nova_dk", 16)
    if q < 112:
        return ("pur", 18)
    if q < 126:
        return ("vio", 20)
    if q < 140:
        return ("ind", 22)
    return ("dp" if noise(i, j) > 0.35 else "base", 30)


vo.disc("Halo", "Halo_Grp", HALO, 34, 158, 11, nova, ragged=20, seed=7)
for i in range(12):
    a = math.radians(90 + i * 30)
    d = Vector((math.cos(a), 0, math.sin(a)))
    L = (186, 158, 176, 188, 150, 164)[i % 6]
    o = Vector(HALO)
    for side, y in ((0, -13), (1, 13)):
        vo.seg(f"Ray{i}{side}", tuple(o + d * 58 + Vector((0, y, 0))), tuple(o + d * L + Vector((0, y, 0))), 9 if i % 3 else 13, "ray", "Halo_Grp", ch=0, glow="ray", deep=8)
    if i % 3 != 0:
        e = o + d * (L + 14)
        for s in ((20, 6, 6), (6, 6, 20)):
            mk.cbox(f"Star{i}{s[0]}", tuple(e), s, "ray", "Halo_Grp", ch=0, glow="ray")

# ---------------- BRAS, MAINS, ORBES ----------------


def orb(cx, cy, cz):
    """Sphère sombre qui laisse voir une croix de lumière au milieu de chaque face."""
    def f(x, y, z, n):
        u, v = [abs(q) for q, m in zip((x - cx, y - cy, z - cz), n) if abs(m) < 0.5]
        r = math.hypot(u, v)
        if min(u, v) < 4 and max(u, v) < 11:
            return "nova" if max(u, v) < 4 else "ray"
        return "trim" if r < 14 else "vio" if r < 17 else "ind" if r < 23 else "dp" if cell(7, x, y, z) > 0.3 else "base"

    return f


for key, sx in SIDES.items():
    g = f"Arm{key}_Grp"
    vo.seg(f"Upper{key}", (100 * sx, 2, 268), (128 * sx, -6, 196), 54, "base", g, over=10, ch=6, col_top="mid")
    vo.seg(f"Fore{key}", (128 * sx, -6, 200), (158 * sx, -44, 146), 48, "dp", g, over=10, ch=6, col_top="base")
    mk.cbox(f"Cuff{key}", (150 * sx, -34, 156), (72, 66, 52), "mid", g, ch=6, rot=(0, 30 * sx, 0), col_top="lt")
    mk.cbox(f"CuffT{key}", (150 * sx, -36, 184), (56, 52, 22), "lt", g, ch=4, rot=(0, 30 * sx, 0))
    mk.cbox(f"Palm{key}", (178 * sx, -60, 150), (56, 52, 26), "mid", g, ch=5, rot=(0, -12 * sx, 0), col_top="lt")
    for i, (x, y, z, w, d, h) in enumerate(((214, -84, 158, 44, 12, 14), (218, -66, 156, 48, 12, 14), (214, -48, 154, 44, 12, 14), (186, -92, 160, 14, 34, 14))):
        mk.cbox(f"Fing{key}{i}", (x * sx, y, z), (w, d, h), "lt" if i % 2 else "mid", g, ch=2, rot=(0, -10 * sx, 0))
    vo.bolt(f"ArmV{key}", g, [(152 * sx, -68, 190), (152 * sx, -68, 172), (164 * sx, -68, 172), (164 * sx, -68, 158)], 6, "trim")
    g = f"Hand{key}_Grp"  # deuxième paire : avant-bras détachés, derrière lui
    for i, (x, z, w, h) in enumerate(((146, 240, 36, 40), (166, 254, 38, 40), (186, 268, 38, 34), (206, 282, 40, 24), (224, 288, 34, 16))):
        mk.cbox(f"Low{key}{i}", (x * sx, 62, z), (w, 44 - i * 3, h), "dp" if i < 2 else "base" if i < 4 else "mid", g, ch=4, col_top="mid" if i < 3 else "lt")
    for nm, p in ((f"OrbA{key}", (208 * sx, -62, 212)), (f"OrbB{key}", (214 * sx, 66, 326))):
        x, y, z = (round(v / 7) * 7 for v in p)
        dk.vox(nm, nm + "_Grp", 7, (x - 35, y - 35, z - 35), (x + 35, y + 35, z + 35), dk.ell(x, y, z, 31, 31, 31, 2.3), orb(x, y, z))

# ---------------- TOURBILLON ET DÉBRIS ----------------
def orbit(r0, r1, z0, z1, a0, a1, n=12):
    return [(math.sin(math.radians(a0 + (a1 - a0) * i / n)) * (r0 + (r1 - r0) * i / n), -math.cos(math.radians(a0 + (a1 - a0) * i / n)) * (r0 + (r1 - r0) * i / n), z0 + (z1 - z0) * i / n) for i in range(n + 1)]


dk.ribbon("SwA", "Swirl_Grp", orbit(84, 112, 122, 82, -70, 150), 13, 16, 13, ["lil", "pur", "lil"], crumbs=8, seed=3)
dk.ribbon("SwB", "Swirl_Grp", orbit(82, 122, 66, 34, 120, 330), 13, 18, 13, ["pur", "lil", "pur"], crumbs=8, seed=5)
dk.ribbon("SwC", "Swirl_Grp", orbit(76, 104, 38, 16, -60, 90, 8), 13, 15, 12, ["lil", "pur"], crumbs=6, seed=8)
vo.motes("Mote", "Motes_Grp", vo.halo_spots(26, 112, 176, 40, 190, 13, 26, seed=12) + vo.halo_spots(12, 170, 220, 330, 470, 14, 26, cy=50, seed=14, flat=0.4), ["base", "dp", "mid", "vio", "base", "ray", "dp"], spin=False)

vk.ground()
# ---------------- ANIMATIONS ----------------
fx = vk.fx_burst("FX_Nova", (0, -2.2, 2.4), 30, 0.16, "fx_void", radius=1.6, spread_z=1.2, seed=2)
vo.anim_hover(0.16, 5)
vo.anim_roll("Halo_Grp")
dk.anim_spin("Swirl_Grp", ("Move", "Idle", "Hook", "Attack"))
dk.anim_spin("Motes_Grp", turns=-1)
for key, sx in SIDES.items():
    for i, nm in enumerate(("Hand", "OrbA", "OrbB")):
        for sg in ("Move", "Idle"):
            for f in range(0, 48, 4):
                f = min(f, 47)
                k(f"{nm}{key}_Grp", sg, f, loc=(0, 0, 0.12 * (math.sin(math.tau * (f / 47 + i * 0.3)) - math.sin(math.tau * i * 0.3))))
        for f, y, z in ((0, 0, 0), (10, 0.25, 0.4), (17, -1.6, 0.1), (24, -1.4, 0), (41, 0, 0)):  # les orbes frappent devant
            k(f"{nm}{key}_Grp", "Attack", f, loc=(-0.4 * sx if y < 0 else 0, y * (0.4 if nm == "Hand" else 1), z))
    g = f"Arm{key}_Grp"
    dk.anim_sway(g, "Idle", 5, axis=1, phase=0)
    for f, a, b in ((0, 0, 0), (10, 30, 24), (17, -44, -6), (26, -30, 0), (41, 0, 0)):
        k(g, "Attack", f, rot=(a, -b * sx, 0))
    for f in range(4, 33, 4):
        k(g, "Hook", f, rot=(-16 if (f // 4) % 2 else 10, -sx * (24 if (f // 4) % 2 else 0), 0))
dk.anim_hook("Head_Grp", 0.5)
dk.anim_attack("Head_Grp", lunge=0.4, fx=fx, glow="nova", dip=8)
mk.done(OUT, "void_sovereign.blend", RENDER, ANIM)
