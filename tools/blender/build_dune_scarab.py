"""Dune-Scarab (Commun) : scarabée de grès, carapace en vagues de dunes pailletées d'or, yeux turquoise.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_dune_scarab.py -- --out assets\\monsters\\dune_scarab [--norender] [--noanim]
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

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/dune_scarab")

HEX = {
    "sand": "d9a65c", "sand_lt": "ebc07a", "sand_dk": "b3793c", "sand_dp": "865229", "leg": "9a5f3a", "leg_dk": "7c4a2e", "glit": "f6dc7a", "glit_dk": "c4922c",
    "belly": "8a5a30", "mouth": "4a2c1c", "teal": "2f8a72", "teal_dk": "24594c",
}
GLOW = {"eye": ("22cf92", 1.3), "eye_hot": ("8cf5cf", 1.5), "fx_sand": ("f0d08a", 0.5)}
mk.setup("DuneScarab", HEX, GLOW, px_height=400, height=2.2, texel=0.05, seed=13)
rnd = random.Random(6)
mk.group("Torso_Grp", (0, 60, 110))
mk.group("Head_Grp", (0, -140, 150))
LEGS = {"FL": (1, -128), "FR": (-1, -128), "ML": (1, 0), "MR": (-1, 0), "BL": (1, 140), "BR": (-1, 140)}
for key, (sx, y) in LEGS.items():
    mk.group(f"Leg{key}_Grp", (130 * sx, y, 110))
G = "Torso_Grp"

# ---------------- CARAPACE : étages de dunes ondulées ----------------


def layer(name, z0, lip, z1, r0, r1, cy, amp, ph, waves=5):
    """Étage : tranche verticale puis pente jusqu'à l'étage suivant ; le bord ondule."""
    c = Vector((0, cy, 0))

    def xf(p):
        a = math.atan2(p[0], -(p[1] - c.y))
        t = max(0, 1 - max(0, p[2] - z0 - lip) / max(1, z1 - z0 - lip) * 0.35)
        return (p[0], p[1], p[2] + amp * t * (math.sin(waves * a + ph) + 0.35 * math.sin(2 * a + ph * 2)))

    def color(x, y, z, n):
        if n.z < -0.5:
            return "sand_dp"
        if z < z0 + lip:
            return "sand_dk" if z < z0 + lip * 0.5 else mk.mix("sand_dk", "sand", 0.6)
        a = math.atan2(x, -(y - c.y))
        t = (z - z0 - lip) / max(1, z1 - z0 - lip)
        if 0.1 < t < 0.95 and math.sin(waves * a + ph + 1.2) + 0.5 * math.sin(3 * a + ph) > 0.15:  # paillettes dans les creux
            r = noise(x * 1.7, y * 1.7, z * 1.7)
            if r > 0.72:
                return "glit"
            if r > 0.55:
                return "glit_dk"
        return mk.mix("sand", "sand_lt", 0.25 + 0.7 * t)

    prism(name, G, [(z0, dk.ngon(*r0, cy, 22, 2.3)), (z0 + lip, dk.ngon(r0[0] * 1.015, r0[1] * 1.015, cy, 22, 2.3)), (z1, dk.ngon(*r1, cy, 22, 2.3))], color, px=6.5, xf=xf)


layer("Shell0", 142, 32, 218, (222, 196), (196, 172), 76, 17, 0.4)
layer("Shell1", 206, 30, 278, (200, 180), (166, 150), 76, 16, 1.9)
layer("Shell2", 262, 30, 330, (170, 154), (124, 116), 70, 14, 3.3)
layer("Shell3", 316, 26, 372, (126, 120), (62, 62), 62, 8, 4.6, 4)
layer("Shell4", 360, 14, 388, (60, 60), (26, 28), 56, 0, 0.8, 3)
# plastron voxel entre tête et carapace
for i, (hw, y0, y1, z0, z1) in enumerate(((168, -112, -66, 150, 262), (138, -112, -70, 256, 306), (96, -108, -70, 300, 338), (150, -134, -104, 158, 240), (118, -134, -104, 236, 282),
                                          (74, -132, -104, 278, 312), (184, -92, -56, 160, 226))):
    mk.cbox(f"Collar{i}", (0, (y0 + y1) / 2, (z0 + z1) / 2), (hw * 2, y1 - y0, z1 - z0), "sand_dp", G, ch=5, col_top="sand" if i % 3 else "sand_dk")
prism("Belly", G, [(62, dk.rect(96, -110, 170, 24)), (84, dk.rect(140, -120, 200, 24)), (160, dk.rect(158, -120, 220, 24))],
      lambda x, y, z, n: "belly" if cell(24, x, y, z) > 0.4 else "sand_dp", px=12)
# ---------------- sable qui coule à l'arrière ----------------
mk.cbox("Vent", (0, 238, 108), (128, 52, 48), "sand_dk", G, ch=5, col_top="sand_lt")


def flow(x, y, z, n):
    r = noise(x, y, z)
    return "glit" if r > 0.86 else "glit_dk" if r > 0.76 else "sand_lt" if r > 0.3 else "sand"


prism("Flow", G, [(0, dk.ngon(88, 74, 292, 10, 2)), (7, dk.ngon(74, 62, 288, 10, 2)), (26, dk.ngon(46, 36, 276, 10, 2)), (92, dk.ngon(32, 18, 256, 10, 2))], flow, px=7)

# ---------------- TÊTE ----------------
G = "Head_Grp"


def hr(hw, f, fx=0.52, b=-128, d=54):
    return [(-hw * fx, f), (hw * fx, f), (hw, f + d), (hw, b), (-hw, b), (-hw, f + d)]


def skin(x, y, z, n):
    r = noise(x * 1.5, y * 1.5, z * 1.5)
    if n.z > 0.5:
        return "sand_lt"
    blot = math.sin(x / 26) + math.sin(z / 17 + abs(x) / 30)
    if z > 158 and blot > 0.5 and r > 0.5:
        return "glit" if r > 0.8 else "glit_dk"
    if z < 112 and cell(16, x, y, z) > 0.55:
        return "sand_dk"
    return mk.mix("sand", "sand_lt", min(1, max(0, (z - 90) / 190)) + 0.2 * (cell(17, x, y, z) - 0.5))


prism("Skull", G, [(74, hr(112, -236)), (92, hr(136, -254)), (112, hr(146, -262)), (170, hr(146, -262)), (182, hr(140, -256)), (226, hr(124, -234)), (262, hr(100, -196, d=36))],
      skin, px=8.5)
mk.cbox("Brow", (0, -262, 190), (128, 18, 24), "sand", G, ch=4, col_top="sand_lt")
for sx in (1, -1):
    mk.cbox(f"BrowS{sx}", (92 * sx, -246, 178), (62, 26, 18), "sand_dk", G, ch=4, rot=(0, 14 * sx, 26 * sx), col_top="sand")
    mk.cbox(f"Cheek{sx}", (142 * sx, -190, 128), (18, 44, 86), "sand_dk", G, ch=4, col_top="sand")
    mk.cbox(f"Mand{sx}", (80 * sx, -254, 74), (40, 36, 40), "sand_dk", G, ch=6, col_top="sand")
    mk.cbox(f"MandT{sx}", (62 * sx, -266, 56), (34, 28, 26), "sand", G, ch=6, col_top="sand_lt")
EYE = ["TTTTTT", "TGGGGT", "TGHHGT", "TGHHGT", "TGGGGT", "ttTTtt"]
KEY = {"T": "teal", "t": "teal_dk", "G": "eye", "H": "eye_hot"}
dk.decal("Eye", G, (76, -262), (146, -208), 108, EYE, KEY, 9.6, start=-12, out=5, cz=9.5)
mk.cbox("Mouth", (0, -262, 88), (110, 10, 18), "mouth", G, ch=0)
for x in (-24, 24):
    mk.cbox(f"Nostril{x}", (x, -264, 106), (12, 6, 14), "leg_dk", G, ch=0)
mk.cbox("Jaw", (0, -250, 66), (84, 50, 40), "sand_dk", G, ch=6, col_top="sand")
# corne en marches
for i, (y, z, w, h, r) in enumerate(((-226, 262, 62, 56, 8), (-230, 304, 50, 46, 4), (-236, 342, 36, 38, -6), (-246, 372, 22, 28, -16))):
    mk.cbox(f"Horn{i}", (0, y, z), (w, w * 1.1, h), "sand_dk" if i < 1 else "sand_lt", G, rot=(r, 0, 0), ch=2, col_top="sand_lt", taper=(0.86, 0.8))
mk.cbox("HornB", (0, -178, 296), (26, 30, 26), "sand", G, rot=(-24, 0, 0), ch=4, col_top="sand_lt")

# ---------------- PATTES ----------------
for key, (sx, y0) in LEGS.items():
    g = f"Leg{key}_Grp"
    out = 1 if key[0] == "M" else 0.92
    fy = {"F": -22, "M": 0, "B": 22}[key[0]]
    x = 178 * sx * out
    mk.cbox(f"Hip{key}", (134 * sx * out, y0 + fy * 0.3, 112), (72, 56, 46), "sand_dp", g, ch=8, col_top="sand_dk")
    mk.hull(f"Thigh{key}", [(x + a * w * sx, y0 + fy + b * d, z) for a in (-1, 1) for b in (-1, 1) for w, d, z in ((36, 32, 48), (34, 30, 84), (24, 24, 128))], "sand_dk", g, col_top="sand_lt")
    for i in range(9):
        mk.cbox(f"Gl{key}{i}", (x + sx * 33, y0 + fy + rnd.uniform(-20, 20), rnd.uniform(60, 90)), (6, 6, 6), "glit" if i % 2 else "glit_dk", g, ch=0)
    mk.cbox(f"Shin{key}", (x + 4 * sx, y0 + fy, 34), (44, 42, 40), "leg_dk", g, ch=5, col_top="leg")
    for t in (-1, 0, 1):
        mk.hull(f"Toe{key}{t}", [(x + 4 * sx + t * 22 + a * 11, y0 + fy + b, z) for a in (-1, 1) for b, z in ((-42 + abs(t) * 8, 0), (-34 + abs(t) * 8, 12), (-12, 24), (18, 20), (20, 0))], "sand_dk", g,
                col_top="sand_lt")

vk.ground()
# ---------------- ANIMATIONS ----------------
fx = vk.fx_burst("FX_Sand", (0, -1.7, 0.3), 18, 0.1, "fx_sand", radius=0.8, spread_z=0.2, seed=2)
dk.anim_walk({"LegFL_Grp": 0, "LegMR_Grp": 0.05, "LegBL_Grp": 0.1, "LegFR_Grp": 0.5, "LegML_Grp": 0.55, "LegBR_Grp": 0.6}, amp=20, bob=0.04)
dk.anim_sway("Head_Grp", "Idle", 8)
dk.anim_hook("Head_Grp", 0.6)
dk.anim_attack("Head_Grp", fx=fx, glow="eye", dip=20)
mk.done(OUT, "dune_scarab.blend", RENDER, ANIM)
