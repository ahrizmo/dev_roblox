"""Ember-Salamander (Commun, Volcan) : salamandre de charbon, braises en diagonale, crête et bout de queue en flammes.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_ember_salamander.py -- --out assets\\monsters\\ember_salamander [--norender] [--noanim]
Coordonnées en pixels de la planche agrandie 2 fois ; exporté par export_monster_mesh.py.
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import desert_kit as dk  # noqa: E402
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
import world_kit as wk  # noqa: E402
from desert_kit import cell  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/ember_salamander")
HEX = {"blk": "33292b", "blk_lt": "443638", "blk_dk": "241c1f", "brown": "6b5148", "brown_lt": "8a6e60", "brown_dk": "4f3b36", "red": "d8451c", "dark": "a82c14", "void": "120c0d", "emb": "e2582a"}
GLOW = {"f_yel": ("ffc83c", 1.6), "f_org": ("ff8a26", 1.2), "ember": ("f0602a", 1.0)}
mk.setup("EmberSalamander", HEX, GLOW, px_height=356, height=4.0, texel=0.05, seed=11)
C = 9
mk.group("Torso_Grp", (0, 0, 130))
mk.group("Head_Grp", (0, -92, 190))
for key, x, y, z in (("FL", 74, -62, 130), ("FR", -74, -62, 130), ("BL", 74, 112, 110), ("BR", -74, 112, 110)):
    mk.group(f"Leg{key}_Grp", (x, y, z))
mk.group("Tail0_Grp", (0, 158, 112))
mk.group("Tail1_Grp", (0, 246, 74), "Tail0_Grp")
mk.group("Tail2_Grp", (0, 318, 84), "Tail1_Grp")


def skin(x, y, z, n):
    """Peau noire, rayures diagonales de braises."""
    if (abs(n[0]) > 0.5 or n[2] > 0.5) and z > 40:
        d = (y * 0.8 + z + abs(x) * 0.5) % 62
        if d < 9 and cell(C, x, y, z) > 0.28:
            return "ember" if cell(C, x, y, z, 2) > 0.72 else "emb"
        if cell(C, x, y, z, 7) > 0.965:
            return "emb"
    r = cell(C, x, y, z, 1)
    return "blk_lt" if r > 0.78 else "blk_dk" if r < 0.25 else "blk"


def torso(x, y, z, n):
    if (n[2] < -0.5 or (n[1] < -0.5 and abs(x) < 50) or (abs(x) < 54 and z < 100)) and z < 150:
        return "brown_dk" if cell(C, x, y, z) < 0.35 else "brown"
    return skin(x, y, z, n)


G = "Torso_Grp"
body = dk.union(dk.capsule((0, -84, 158), (0, 40, 140), 72, 74, 3), dk.capsule((0, 40, 140), (0, 158, 112), 74, 50, 3))
dk.vox("Trunk", G, C, (-81, -162, 54), (81, 216, 243), body, torso)
for key, sx in (("L", 1), ("R", -1)):
    f = dk.union(dk.prof([(0, -104, -30), (40, -96, -22), (90, -108, -16), (142, -100, -24)], [(0, 25), (60, 25), (110, 30), (142, 24)], 82 * sx), dk.box(82 * sx - 27, 82 * sx + 27, -126, -40, 0, 27))
    dk.vox(f"FLeg{key}", f"LegF{key}_Grp", C, (82 * sx - 36, -135, 0), (82 * sx + 36, 0, 153), f, skin)
    f = dk.union(dk.prof([(0, 78, 150), (36, 82, 156), (70, 66, 170), (128, 76, 158)], [(0, 25), (50, 27), (90, 33), (128, 25)], 86 * sx), dk.box(86 * sx - 27, 86 * sx + 27, 52, 140, 0, 27))
    dk.vox(f"BLeg{key}", f"LegB{key}_Grp", C, (86 * sx - 36, 45, 0), (86 * sx + 36, 180, 135), f, skin)
    wk.toes(f"ToeF{key}", f"LegF{key}_Grp", 84 * sx, -133, 4, (17, 34, 26), 18, "brown", "brown_lt")
    wk.toes(f"ToeB{key}", f"LegB{key}_Grp", 90 * sx, 48, 4, (17, 34, 24), 18, "brown", "brown_lt")

G = "Head_Grp"


def face(x, y, z, n):
    if z < 171:
        return "brown_lt" if cell(C, x, y, z) > 0.75 else "brown"
    if z < 180 and n[2] < 0.5:
        return "void"
    r = cell(C, x, y, z, 1)
    if z > 230 and r > 0.9:
        return "emb"
    return "blk_lt" if r > 0.72 else "blk_dk" if r < 0.2 else "blk"


skull = dk.union(dk.prof([(150, -222, -70), (180, -240, -66), (234, -238, -64), (252, -190, -64), (288, -176, -72)], [(150, 74), (180, 84), (240, 84), (288, 66)]), dk.box(-97, 97, -178, -84, 160, 261), dk.box(-60, 60, -252, -100, 170, 225))
dk.vox("Skull", G, C, (-108, -261, 144), (108, -54, 297), skull, face)
for sx in (1, -1):
    mk.cbox(f"EyeS{sx}", (97 * sx, -170, 214), (10, 40, 40), "f_yel", G, ch=0, glow="f_yel")
    mk.cbox(f"EyeF{sx}", (80 * sx, -236, 214), (24, 10, 36), "f_yel", G, ch=0, glow="f_yel")
    mk.cbox(f"EyeR{sx}", (99 * sx, -146, 214), (10, 10, 40), "f_org", G, ch=0, glow="f_org")
    mk.cbox(f"Brow{sx}", (84 * sx, -196, 243), (40, 96, 14), "blk_dk", G, ch=0)
    mk.cbox(f"Nos{sx}", (24 * sx, -252, 214), (10, 5, 10), "void", G, ch=0)
wk.flame("Crest", G, C, (0, -128, 270), 84, 80, 104, 3, lean=(0, 26))
wk.flame("CrestF", G, C, (0, -190, 252), 40, 34, 34, 4, cols=("f_org", "f_org", "red", "dark"), tongues=1)
G = "Torso_Grp"
for i, (y, z, w, h) in enumerate(((-58, 222, 60, 80), (-10, 210, 45, 62), (40, 202, 45, 58), (88, 188, 45, 54), (134, 160, 36, 46))):
    wk.flame(f"Spine{i}", G, C, (0, y, z - 6), w, 48, h + 8, 5 + i, lean=(0, 14), tongues=1)

for i, (a, b, ra, rb, lo, hi) in enumerate((((0, 150, 112), (0, 246, 74), 48, 36, (-54, 108, 27), (54, 297, 171)), ((0, 246, 74), (0, 318, 78), 36, 29, (-45, 207, 27), (45, 360, 126)), ((0, 318, 78), (0, 340, 134), 29, 22, (-36, 288, 36), (36, 378, 162)))):
    dk.vox(f"Tail{i}", f"Tail{i}_Grp", C, lo, hi, dk.capsule(a, b, ra, rb, 3), skin)
wk.flame("SpineT0", "Tail0_Grp", C, (0, 184, 134), 34, 36, 42, 21, tongues=1)
wk.flame("SpineT1", "Tail0_Grp", C, (0, 226, 112), 28, 32, 36, 22, tongues=1)
wk.flame("SpineT2", "Tail1_Grp", C, (0, 272, 104), 28, 30, 32, 23, tongues=1)
wk.flame("TailFire", "Tail2_Grp", C, (0, 336, 142), 66, 66, 104, 9)
for i, (x, y, z, s) in enumerate(((10, 300, 268, 14), (-14, 330, 286, 11), (16, 356, 262, 12))):
    mk.cbox(f"Spark{i}", (x, y, z), (s, s, s), "ember", "Tail2_Grp", ch=0, glow="ember")
wk.run(OUT, "ember_salamander.blend", RENDER, ANIM, "Head_Grp", {"LegFL_Grp": 0, "LegBR_Grp": 0.05, "LegFR_Grp": 0.5, "LegBL_Grp": 0.55}, ("Tail0_Grp", "Tail1_Grp", "Tail2_Grp"), glow="f_yel", fx="f_org")
