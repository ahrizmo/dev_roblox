"""Dune-Sphinx (Rare) : chat ailé assis, collier de lapis et d'or, plumes aux pointes turquoise, petit soleil au-dessus de la tête.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_dune_sphinx.py -- --out assets\\monsters\\dune_sphinx [--norender] [--noanim]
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

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/dune_sphinx")

HEX = {
    "fur": "d3a25c", "fur_lt": "e4bd7c", "fur_dk": "b5813f", "fur_dp": "8f6230", "cream": "ecd9c0", "cream_dk": "d6bb9c", "pink": "a8604c", "nose": "c87668", "ink": "2a1a14",
    "gold": "d69a2c", "gold_lt": "f0c24e", "gold_dk": "a87420", "lapis": "2c4fa8", "lapis_dk": "203a80", "turq": "3cc0cc", "turq_dk": "2a96a8", "feather": "c9b286", "feather_lt": "d8c49a",
    "tip": "6fdce0", "tip_lt": "a4f0ee",
}
GLOW = {"eye": ("3ff0ec", 1.6), "gem": ("5cf5e0", 1.6), "sun": ("ffc640", 1.3), "fx_sun": ("ffd86a", 0.7)}
mk.setup("DuneSphinx", HEX, GLOW, px_height=535, height=3.4, texel=0.05, seed=23)
C = 9
mk.group("Torso_Grp", (0, 60, 80))
mk.group("Head_Grp", (0, -20, 300))
mk.group("Halo_Grp", (0, -70, 494), "Head_Grp")
mk.group("LegFL_Grp", (38, -50, 170))
mk.group("LegFR_Grp", (-38, -50, 170))
mk.group("WingL_Grp", (56, 30, 262))
mk.group("WingR_Grp", (-56, 30, 262))
mk.group("Tail_Grp", (30, 165, 22))
mk.group("TailTip_Grp", (60, 296, 60), "Tail_Grp")


def fur(x, y, z, n):
    r, q = cell(18, x, y, z), cell(36, x, y + 9, z)
    c = mk.mix("fur", "fur_lt", 0.7 if q > 0.62 else 0.15)
    return mk.mix("fur_dk", "fur", 0.4) if r > 0.95 else c


def torso(x, y, z, n):
    half = 56 - max(0, 268 - z) * 0.42  # plastron clair en V
    if n[1] < 0 and abs(x) < half + 8 * (cell(9, z, 3) > 0.5) and z > 140 and y < -30:
        return "cream" if cell(18, x, z) > 0.3 else "cream_dk"
    if abs(x) < 16 and y < 0 and z < 150:
        return "fur_dp"
    return fur(x, y, z, n)


# ---------------- CORPS ASSIS ----------------
G = "Torso_Grp"
SIDE = [(0, 40, 168), (60, 10, 178), (110, -40, 168), (150, -86, 146), (200, -100, 108), (250, -92, 70), (300, -66, 34), (318, -52, 22)]
dk.vox("Body", G, C, (-90, -110, 0), (90, 190, 324), dk.prof(SIDE, [(0, 58), (90, 62), (190, 68), (250, 62), (318, 46)]), torso)
for sx in (1, -1):
    dk.vox(f"Haunch{sx}", G, C, (sx * 81 - 27, -10, 0), (sx * 81 + 27, 190, 171), dk.ell(sx * 84, 92, 74, 27, 92, 86, 2.8), fur)
    dk.vox(f"BPaw{sx}", G, C, (sx * 81 - 27, -36, 0), (sx * 81 + 27, 90, 36), dk.box(sx * 81 - 27, sx * 81 + 27, -36, 90, 0, 36),
           lambda x, y, z, n: "cream_dk" if n[1] < 0 and round(abs(x)) % 27 < 9 and z < 27 else "cream")

# ---------------- PATTES AVANT ----------------
for key, sx in (("L", 1), ("R", -1)):
    def leg(x, y, z, n):
        if z < 36:
            return "cream_dk" if n[1] < 0 and z < 27 and 36 < abs(x) < 45 else "cream"
        lim = 74 + 40 * cell(18, x, y, 7)
        return "cream" if z < lim and cell(18, x, y, z) > 0.25 else fur(x, y, z, n)

    f = dk.union(dk.prof([(0, -118, -36), (110, -112, -34), (190, -100, -10)], [(0, 23), (190, 27)], 40 * sx), dk.box(40 * sx - 27, 40 * sx + 27, -136, -36, 0, 35))
    dk.vox(f"FLeg{key}", f"LegF{key}_Grp", C, (40 * sx - 30, -140, 0), (40 * sx + 30, 0, 190), f, leg)

# ---------------- COLLIER, PENDENTIF ----------------


def tilt(p):
    return (p[0], p[1], p[2] + (p[1] + 30) * 0.34)


for i, (z0, z1, rx, ry, col) in enumerate(((262, 272, 80, 84, "gold"), (272, 304, 74, 76, None), (304, 316, 72, 70, "gold"))):
    prism(f"Collar{i}", G, [(z0, dk.ngon(rx, ry, -34, 16, 2.6)), (z1, dk.ngon(rx * (0.97 if col else 0.9), ry * (0.97 if col else 0.9), -34, 16, 2.6))],
          lambda x, y, z, n, col=col: (("gold_dk" if n.z < -0.5 else "gold_lt" if cell(12, x, y, z) > 0.7 else "gold") if col else
                                       ("turq" if (math.floor(math.atan2(x, -y - 34) / math.tau * 28) + math.floor(z / 11)) % 3 == 0 else "lapis" if cell(14, x, y, z) > 0.35 else "lapis_dk")), px=9, xf=tilt)
PEND = ["...gGg...", ".gGGGGGg.", ".GgggggG.", "gGgHHHgGg", "GGgHHHgGG", "GGgHHHgGG", "gGgHHHgGg", ".GgggggG.", ".gGGGGGg.", "...gGg...", "....G...."]
dk.slab("Pendant", G, PEND, {"g": ("gold_dk", 14), "G": ("gold", 20), "H": ("gem", 30)}, ((0, -122, 236), (1, 0, 0), (0, 0.1, 1), (0, -1, 0.1)), 8.6, 20)

# ---------------- TÊTE ----------------
G = "Head_Grp"
FY = -135


def face(x, y, z, n):
    ax = abs(x)
    if n[1] < 0 and y < -100:
        if z > 412 and (ax < 9 or 22 < ax < 34):
            return "cream"
        if ax < 18 and z > 372:
            return "fur_lt"
        if z < 352 + max(0, ax - 40) * 0.3:
            return "cream" if cell(9, x, z) > 0.2 else "cream_dk"
    if n[1] >= 0 and y > -60 and z < 400:
        return fur(x, y, z, n)
    return "fur_dk" if z > 390 and cell(9, x, y, z) > 0.88 else fur(x, y, z, n)


skull = dk.union(dk.box(-72, 72, -126, 0, 324, 423), dk.box(-63, 63, FY, 9, 333, 414), dk.box(-54, 54, -117, -9, 414, 441), dk.box(-81, 81, -99, -27, 342, 387),
                 dk.box(-90, 90, -81, -54, 351, 369), dk.box(-54, 54, -120, -18, 306, 330))
dk.vox("Skull", G, C, (-99, -144, 306), (99, 18, 450), skull, face)
for sx in (1, -1):
    mk.cbox(f"Whisk{sx}", (sx * 92, -72, 378), (22, 30, 10), "fur_lt", G, ch=0)
    mk.cbox(f"Whisk2{sx}", (sx * 90, -66, 344), (20, 26, 10), "fur", G, ch=0)
dk.vox("Muzzle", G, C, (-36, -171, 315), (36, -126, 360), dk.union(dk.box(-36, 36, -162, -126, 324, 351), dk.box(-27, 27, -153, -126, 315, 333)),
       lambda x, y, z, n: "cream" if n[2] >= 0 else "cream_dk")
dk.vox("Bridge", G, C, (-18, -162, 342), (18, -126, 387), dk.prof([(342, -162, -126), (351, -162, -126), (387, -140, -126)], 18), lambda x, y, z, n: "fur_lt")
mk.cbox("Nose", (0, -163, 350), (30, 12, 14), "nose", G, ch=3)
mk.cbox("NoseB", (0, -164, 340), (10, 7, 10), "nose", G, ch=0)
mk.cbox("Mouth", (0, -164, 325), (16, 6, 13), "ink", G, ch=0)
EYE = ["KKKKKK..", "FKKEEEKK", ".KEEKEEK", ".KEEKEEF", "..EEEEF."]
dk.decal("Eye", G, (0, FY), (90, FY), 362, EYE, {"K": "ink", "E": "eye", "F": "fur_dp"}, 6.4, start=16, out=2)
EAR = ["......ff", ".....fff", "....ffpf", "...fpppf", "..ffpppf", "..fppppf", ".ffppppf", ".fpppppf", "ffpppPPf", "fppPPPPf", "fPPPPPPf", "ffffffff"]
for sx in (1, -1):
    dk.slab(f"Ear{sx}", G, EAR, {"f": ("fur", 40), "p": ("pink", 16), "P": ("fur_dp", 16)}, ((62 * sx, -56, 456), (sx, 0.12, 0), (0.05 * sx, 0.06, 1), (0.12 * sx, -1, 0)), 9.2, 40, back="fur_dk")

# ---------------- SOLEIL ----------------
SUN = ["....G....", "....G....", "..GGGGG..", "..GSSSG..", "GGGSSSGGG", "..GSSSG..", "..GGGGG..", "....G....", "....G...."]
dk.slab("Sun", "Halo_Grp", SUN, {"G": ("gold_lt", 16), "S": ("sun", 34)}, ((0, -70, 494), (1, 0, 0), (0, 0, 1), (0, -1, 0)), 9, 20)

# ---------------- AILES : trois couches de plumes ----------------
W, H = 30, 24


def wing(layer):
    """layer 0 = grandes plumes (pointes turquoise), 1 = plumes moyennes, 2 = couverture dorée en marches."""
    cells = {}
    for i in range(W):
        top = min(20 - i * 0.05, 8 + i * 1.15) if i < 14 else 20.6 - (i - 14) * 0.12
        full = 3.5 + i * 0.05 if i < 5 else max(1, 0.6 + max(0, i - 7) * 0.72)
        depth = (top - full, (top - full) * 0.62, (top - full) * 0.36)[layer]
        saw = (i % 3) * (1.7, 1.2, 0.8)[layer]
        reach = (W, W - 5, W - 9)[layer]
        for j in range(H):
            if top - depth + saw < j <= top and i < reach + (j - top) * 0.6:
                t = max((top - j) / max(1, top - full), (i / W) ** 2.2)
                if layer == 0:
                    c = mk.mix("feather", "tip", min(1, max(0, (t - 0.28) * 2.6)))
                    c = "tip_lt" if t > 0.9 and noise(i, j) > 0.55 else c
                else:
                    c = ("feather_lt" if (i + j) % 3 else "feather") if layer == 1 else ("fur" if (i + j) % 4 else "fur_dk")
                cells[(i, j)] = (c, (14, 14, 26)[layer])
    return cells


for sx, key in ((1, "L"), (-1, "R")):
    U = Vector((0.85 * sx, 0.52, 0.02)).normalized()
    N = Vector((0.52 * sx, -0.85, 0)).normalized()
    o = Vector((58 * sx, 34, 176)) + U * W * 9.6 / 2 + Vector((0, 0, H * 9.6 / 2 - 24))
    for L in range(3):
        dk.slab_cells(f"Wing{key}{L}", f"Wing{key}_Grp", wing(L), W, H, (o + N * (L * 13 - 8), U, (0, 0, 1), N), 9.6)

# ---------------- QUEUE ----------------
dk.vox("Tail", "Tail_Grp", C, (-9, 150, 0), (90, 340, 130),
       dk.union(dk.capsule((22, 168, 18), (52, 262, 24), 14, 13, 5), dk.capsule((52, 262, 24), (64, 300, 50), 13, 12, 5)), fur)
dk.vox("TailUp", "TailTip_Grp", C, (18, 270, 36), (108, 400, 252),
       dk.union(dk.capsule((64, 300, 50), (66, 306, 130), 12, 12, 5), dk.capsule((66, 306, 134), (66, 316, 176), 20, 24, 4), dk.capsule((66, 316, 176), (66, 352, 226), 22, 9, 4)),
       lambda x, y, z, n: "fur_lt" if z > 150 and cell(9, x, y, z) > 0.4 else fur(x, y, z, n))

vk.ground()
# ---------------- ANIMATIONS ----------------
fx = vk.fx_burst("FX_Sun", (0, -1.6, 1.4), 18, 0.09, "fx_sun", radius=0.9, spread_z=0.5, seed=2)
root = vk.S["root"]
for f in range(0, 48, 4):
    f = min(f, 47)
    s = math.sin(math.tau * f / 11.75)
    k("WingL_Grp", "Move", f, rot=(0, -14 + 26 * s, 0))
    k("WingR_Grp", "Move", f, rot=(0, 14 - 26 * s, 0))
    k(root, "Move", f, loc=(0, 0, 0.55 - 0.12 * s if 0 < f < 47 else 0))
dk.anim_sway("Head_Grp", "Idle", 14)
dk.anim_sway("Tail_Grp", "Idle", 12, turns=2)
dk.anim_spin("Halo_Grp")
dk.anim_hook("Head_Grp")
dk.anim_attack("Head_Grp", fx=fx, glow="gem")
mk.done(OUT, "dune_sphinx.blend", RENDER, ANIM)
