"""Cloud-Lamb (Commun, Îles célestes) : agneau-nuage tout rond qui flotte, cornes et sabots d'or.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_cloud_lamb.py -- --out assets\\monsters\\cloud_lamb [--norender] [--noanim]
Coordonnées en pixels de la planche agrandie 2 fois ; exporté par export_monster_mesh.py.
"""

import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import desert_kit as dk  # noqa: E402
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
import world_kit as wk  # noqa: E402
from desert_kit import cell, noise  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/cloud_lamb")
HEX = {"wool": "f7f4f2", "wool_w": "fbeedd", "wool_b": "cfe2f2", "wool_bb": "aed3ea", "face": "f3dcc4", "face_lt": "fae8d4", "pink": "f0a49c", "blush": "f6bfb0", "eye": "3a2415", "iris": "7c4a1c", "gold": "e8b23c", "gold_lt": "f8d468", "gold_dk": "c08a28", "leg": "f1e2d6", "mouth": "a8604e"}
GLOW = {"star": ("fff4c8", 1.4)}
mk.setup("CloudLamb", HEX, GLOW, px_height=406, height=4.0, texel=0.05, seed=21)
C = 12
mk.group("Torso_Grp", (0, 60, 150))
mk.group("Head_Grp", (0, -60, 230))
mk.group("EarL_Grp", (96, -70, 250), "Head_Grp")
mk.group("EarR_Grp", (-96, -70, 250), "Head_Grp")
for key, x, y in (("FL", 54, -40), ("FR", -54, -40), ("BL", 54, 110), ("BR", -54, 110)):
    mk.group(f"Leg{key}_Grp", (x, y, 80))
mk.group("Tail_Grp", (0, 200, 190))
mk.group("Sparks_Grp", (0, 30, 200))


def wool(puffs):
    """Flocons de laine : chaque boule a sa nuance ; du crème en haut au bleu ciel en bas."""

    def f(x, y, z, n):
        i = min(range(len(puffs)), key=lambda k: ((x - puffs[k][0]) ** 2 + (y - puffs[k][1]) ** 2 + (z - puffs[k][2]) ** 2) / puffs[k][3] ** 2)
        t = (z - 60) / 130 + (noise(i, 5) - 0.5) * 0.35
        c = "wool_bb" if t < 0.18 else "wool_b" if t < 0.5 else "wool_w" if noise(i, 2) > 0.62 else "wool"
        return mk.shade(c, 0.975 + 0.04 * noise(i, 8) + (0.012 if n[2] > 0.5 else -0.012))

    return f


P = [(0, 60, 190, 128)]
rnd = random.Random(3)
for x, y, z, r in ((96, 0, 150, 66), (104, 90, 150, 70), (60, 170, 150, 68), (0, 200, 170, 66), (50, 130, 260, 70), (90, 50, 230, 66), (0, 90, 296, 72), (52, 10, 290, 64), (0, 180, 250, 62), (60, -30, 108, 58), (0, -50, 104, 56), (56, 60, 96, 62), (56, 140, 98, 56), (0, 100, 88, 62)):
    P += [(x, y, z, r)] + ([(-x, y, z, r)] if x else [])
body = dk.union(*[dk.ell(x, y, z, r, r, r * 0.92, 2.7) for x, y, z, r in P])
dk.vox("Body", "Torso_Grp", C, (-190, -130, 24), (190, 290, 384), body, wool(P))
dk.vox("TailPuff", "Tail_Grp", C, (-60, 200, 130), (60, 320, 250), dk.ell(0, 262, 190, 40, 36, 38, 2.8), lambda x, y, z, n: "wool" if z > 180 else "wool_b")

# ---------------- TÊTE ----------------
G = "Head_Grp"
dk.vox("Face", G, 10, (-90, -170, 150), (90, -50, 290), dk.union(dk.box(-80, 80, -146, -60, 160, 280), dk.box(-68, 68, -154, -60, 160, 276)), lambda x, y, z, n: "face_lt" if cell(20, x, y, z) > 0.6 else "face")
W = [(0, -92, 306, 62), (56, -86, 304, 52), (-56, -86, 304, 52), (92, -80, 262, 40), (-92, -80, 262, 40), (0, -40, 340, 60), (48, -30, 322, 52), (-48, -30, 322, 52), (90, -76, 196, 38), (-90, -76, 196, 38), (0, -128, 296, 36)]
dk.vox("Fringe", G, C, (-140, -190, 140), (140, 30, 410), dk.minus(dk.union(*[dk.ell(x, y, z, r, r, r * 0.9, 2.7) for x, y, z, r in W]), dk.box(-72, 72, -300, -138, 100, 268)), wool([(x, y, z + 80, r) for x, y, z, r in W]))
for sx in (1, -1):
    dk.slab(f"Eye{sx}", G, ["####", "#w##", "####", "#ii#", ".ii."] if sx > 0 else ["####", "##w#", "####", "#ii#", ".ii."], {"#": ("eye", 10), "w": ("ffffff", 14), "i": ("iris", 11)}, ((50 * sx, -155, 222), (1, 0, 0), (0, 0, 1), (0, -1, 0)), 11.5, 10, back="face")
    mk.cbox(f"Blush{sx}", (62 * sx, -155, 182), (32, 5, 15), "blush", G, ch=0)
    mk.hull(f"HornA{sx}", [(sx * x, y, z) for x in (62, 104) for y in (-90, -48) for z in (330, 366)] + [(sx * x, y, z) for x in (76, 116) for y in (-84, -52) for z in (366,)], "gold", G, col_top="gold_lt")
    mk.cbox(f"HornB{sx}", (98 * sx, -68, 384), (32, 32, 40), "gold", G, ch=5, col_top="gold_lt", taper=(0.7, 0.7), rot=(0, 14 * sx, 0))
    mk.cbox(f"HornC{sx}", (66 * sx, -68, 374), (22, 24, 30), "gold_dk", G, ch=4, col_top="gold", taper=(0.7, 0.7))
    dk.slab(f"Ear{sx}", f"Ear{'L' if sx > 0 else 'R'}_Grp", ["#####..", "#ppp###", "#pppp##", ".#####."], {"#": ("wool_w", 30), "p": ("pink", 22)}, ((134 * sx, -84, 240), (sx, 0.1, -0.22), (0.22 * sx, 0, 1), (0, -1, 0)), 13, 28, back="wool_w")
mk.cbox("Nose", (0, -157, 198), (20, 8, 12), "pink", G, ch=2)
for x, z in ((0, 187), (-9, 181), (9, 181), (-17, 185), (17, 185)):
    mk.cbox(f"Mouth{x}", (x, -156, z), (9, 5, 6), "mouth", G, ch=0)

for key, x, y in (("FL", 54, -40), ("FR", -54, -40), ("BL", 54, 110), ("BR", -54, 110)):
    G = f"Leg{key}_Grp"
    mk.cbox(f"Shin{key}", (x, y, 46), (44, 46, 60), "leg", G, ch=5)
    mk.cbox(f"Hoof{key}", (x, y - 3, 11), (50, 54, 22), "gold", G, ch=4, col_top="gold_lt")
    mk.cbox(f"Cleft{key}", (x, y - 31, 10), (6, 4, 16), "gold_dk", G, ch=0)
for i, (x, y, z, s) in enumerate(((190, -90, 300, 1), (-196, -60, 180, 0.8), (208, 60, 200, 0.7), (-186, 90, 320, 1), (170, 220, 300, 0.9), (-150, 240, 140, 0.7))):
    mk.cbox(f"SpkA{i}", (x, y, z), (8 * s, 8 * s, 34 * s), "star", "Sparks_Grp", ch=0, glow="star", taper=(0.4, 0.4))
    mk.cbox(f"SpkB{i}", (x, y, z), (34 * s, 8 * s, 8 * s), "star", "Sparks_Grp", ch=0, glow="star")
wk.run(OUT, "cloud_lamb.blend", RENDER, ANIM, "Head_Grp", {"LegFL_Grp": 0, "LegBR_Grp": 0.05, "LegFR_Grp": 0.5, "LegBL_Grp": 0.55}, ("Tail_Grp",), sway=(("EarL_Grp", 10, 1, 2), ("EarR_Grp", -10, 1, 2)), spin=("Sparks_Grp",), glow="star", fx="star")
