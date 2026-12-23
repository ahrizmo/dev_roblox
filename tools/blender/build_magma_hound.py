"""Magma-Hound (Épique, Volcan) : molosse de roche noire fissuré de lave, gueule ouverte, cheminées volcaniques sur les épaules.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_magma_hound.py -- --out assets\\monsters\\magma_hound [--norender] [--noanim]
Coordonnées en pixels de la planche agrandie 2 fois ; exporté par export_monster_mesh.py.
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import desert_kit as dk  # noqa: E402
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
import world_kit as wk  # noqa: E402
from desert_kit import cell  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/magma_hound")
HEX = {"blk": "3a3134", "blk_lt": "4e4347", "blk_dk": "2a2326", "red": "8a2a18", "red_dk": "5c1f18", "tooth": "ece0c4", "tooth_dk": "c9b994", "gum": "7e2420", "tongue": "c2483a", "void": "150c0d", "smk": "3c3437", "smk_lt": "57494a", "smk_red": "7a3a30", "org": "d8501e", "dark": "5a2a24"}
GLOW = {"lava": ("ff6a1e", 1.3), "f_yel": ("ffc63c", 1.6), "f_org": ("ff8a26", 1.2)}
mk.setup("MagmaHound", HEX, GLOW, px_height=442, height=4.0, texel=0.05, seed=16)
rnd = random.Random(8)
C = 10
mk.group("Torso_Grp", (0, 0, 180))
mk.group("Head_Grp", (0, -140, 236))
for key, x, y, z in (("FL", 104, -90, 200), ("FR", -104, -90, 200), ("BL", 92, 120, 180), ("BR", -92, 120, 180)):
    mk.group(f"Leg{key}_Grp", (x, y, z))
mk.group("Tail0_Grp", (0, 176, 160))
mk.group("Tail1_Grp", (0, 250, 110), "Tail0_Grp")


def rock(x, y, z):
    r = cell(C, x, y, z, 1)
    return "blk_lt" if r > 0.76 else "blk_dk" if r < 0.24 else "blk"


def cracked(plates, w, low=20):
    def f(x, y, z, n):
        g = plates.at(x, y, z)[0]
        if g < w and z > low:
            return "lava" if cell(C, x, y, z, 2) > 0.12 else "red"
        if g < w + 7 and z > low and cell(C, x, y, z, 5) > 0.72:
            return "red_dk"
        return rock(x, y, z)

    return f


G = "Torso_Grp"
P = wk.Plates(wk.seeds((-120, -170, 90), (120, 190, 290), 34, 3))
body = dk.union(dk.box(-104, 104, -130, 0, 140, 262), dk.capsule((0, -110, 204), (0, 40, 196), 98, 84, 4), dk.capsule((0, 40, 196), (0, 140, 180), 84, 74, 4), dk.capsule((0, -120, 220), (0, -160, 236), 80, 66, 4))
dk.vox("Trunk", G, C, (-130, -230, 90), (130, 230, 310), body, cracked(P, 4.6, 60))
for i, (x, y, z, s) in enumerate(((0, -60, 286, 70), (-52, -10, 282, 60), (50, 0, 284, 64), (0, 50, 278, 66), (-40, 90, 262, 52), (42, 96, 262, 54), (0, 130, 252, 56), (-96, -80, 250, 56), (98, -76, 250, 58))):
    wk.rock(f"Rock{i}", G, (x, y, z), (s, s * 1.1, s * 0.62), "blk", i, "blk_lt")
# cheminées : flamme puis fumée en cubes
for i, (x, y, z, h, s, lx) in enumerate(((0, -36, 288, 78, 1.25, 4), (-78, 34, 276, 64, 1.0, -26), (80, 30, 276, 64, 1.0, 26))):
    wk.rock(f"Vent{i}", G, (x, y, z - 4), (72 * s, 72 * s, 50), "blk_dk", 20 + i, "blk_lt")
    wk.flame(f"VFire{i}", G, C, (x, y, z + 14), 46 * s, 46 * s, h, 40 + i, lean=(lx, 24), tongues=2, cols=("f_yel", "f_org", "org", "dark"))
    for q in range(9 if i == 0 else 6):
        a, r = q * 2.4, (30 if q < 5 else 16) * s
        e = rnd.choice((24, 30, 36)) * s * (1.15 if q < 4 else 0.7)
        mk.cbox(f"Smoke{i}_{q}", (x + lx * 1.3 + r * math.cos(a), y + 36 + r * math.sin(a), z + h + 6 + q * 9 * s), (e, e, e), ("smk", "smk_lt", "smk_red", "smk")[q % 4], G, ch=0)

for key, sx in (("L", 1), ("R", -1)):
    PF = wk.Plates(wk.seeds((sx * 108 - 60, -190, 0), (sx * 108 + 60, -20, 240), 13, 6))
    f = dk.union(dk.prof([(0, -196, -96), (40, -192, -100), (110, -160, -58), (170, -156, -36), (236, -140, -40)], [(0, 36), (70, 36), (150, 46), (236, 38)], 108 * sx), dk.box(108 * sx - 38, 108 * sx + 38, -206, -96, 0, 30))
    dk.vox(f"FLeg{key}", f"LegF{key}_Grp", C, (108 * sx - 60, -220, 0), (108 * sx + 60, -20, 250), f, cracked(PF, 3.8))
    PB = wk.Plates(wk.seeds((sx * 98 - 60, 30, 0), (sx * 98 + 60, 200, 220), 13, 7))
    f = dk.union(dk.prof([(0, 72, 156), (44, 78, 162), (90, 104, 196), (140, 70, 196), (214, 74, 176)], [(0, 34), (90, 34), (150, 44), (214, 34)], 96 * sx), dk.box(96 * sx - 37, 96 * sx + 37, 58, 156, 0, 30))
    dk.vox(f"BLeg{key}", f"LegB{key}_Grp", C, (96 * sx - 60, 40, 0), (96 * sx + 60, 210, 230), f, cracked(PB, 3.8))
    for bk, x, y in (("F", 108, -216), ("B", 96, 48)):
        wk.toes(f"Toe{bk}{key}", f"Leg{bk}{key}_Grp", x * sx, y, 4, (18, 34, 32), 20, "blk_dk", "blk_lt")

# ---------------- TÊTE : gueule grande ouverte ----------------
G = "Head_Grp"


def face(x, y, z, n):
    if n[2] > 0.5 and y > -250 and abs(abs(x) - 25) < 12 and cell(C, x, y) > 0.3:
        return "lava"
    if n[2] < -0.5 and z < 240:
        return "gum"
    return rock(x, y, z)


skull = dk.union(dk.box(-70, 70, -230, -130, 226, 306), dk.box(-56, 56, -220, -120, 296, 326), dk.box(-46, 46, -314, -220, 230, 276), dk.box(-82, 82, -200, -120, 190, 286))
dk.vox("Skull", G, C, (-90, -330, 180), (90, -110, 340), skull, face)
dk.vox("Jaw", G, C, (-70, -310, 120), (70, -150, 210), dk.minus(dk.union(dk.box(-50, 50, -290, -170, 132, 166), dk.box(-66, 66, -220, -150, 140, 206)), dk.box(-34, 34, -276, -160, 152, 400)), lambda x, y, z, n: "gum" if abs(x) < 36 and n[2] > 0.5 and y > -276 else rock(x, y, z))
mk.cbox("Throat", (0, -176, 194), (96, 30, 80), "gum", G, ch=0)
mk.cbox("Tongue", (0, -226, 162), (44, 100, 16), "tongue", G, ch=4, rot=(-8, 0, 0))
mk.cbox("Nose", (0, -318, 264), (44, 16, 26), "void", G, ch=3)
for sx in (1, -1):
    mk.cbox(f"Eye{sx}", (44 * sx, -233, 280), (34, 10, 16), "f_org", G, ch=0, glow="f_org", rot=(0, 16 * sx, 0))
    mk.cbox(f"EyeS{sx}", (72 * sx, -212, 280), (6, 24, 16), "f_org", G, ch=0, glow="f_org")
    mk.cbox(f"Brow{sx}", (44 * sx, -234, 300), (58, 22, 18), "blk_lt", G, ch=0, rot=(0, 20 * sx, 0))
    for i, (y, h) in enumerate(((-300, 44), (-272, 26), (-246, 30))):
        mk.cbox(f"TopT{sx}{i}", (36 * sx, y, 232 - h / 2), (18, 18, h), "tooth", G, ch=2)
    for i, (y, h) in enumerate(((-280, 38), (-254, 24), (-228, 28))):
        mk.cbox(f"LowT{sx}{i}", (40 * sx, y, 164 + h / 2), (16, 16, h), "tooth_dk" if i else "tooth", G, ch=2)
    dk.slab(f"Ear{sx}", G, [".#..", ".##.", "###.", "#d##", "#d##", "####"], {"#": ("blk", 26), "d": ("red_dk", 14)}, ((50 * sx, -146, 342), (sx, 0, 0), (0.05 * sx, 0.1, 1), (0, -1, 0.1)), 11, 26, back="blk_dk")
for x in (-14, 14):
    mk.cbox(f"FrontT{x}", (x, -306, 220), (14, 12, 22), "tooth_dk", G, ch=2)

# ---------------- QUEUE DE FEU ----------------
wk.Path([(0, 170, 170), (0, 214, 130), (0, 252, 106)], [30, 24]).vox("TailA", "Tail0_Grp", C, lambda x, y, z, n: "red" if cell(C, x, y, z, 6) > 0.86 else rock(x, y, z))


def fire(x, y, z, n):
    v = (z - 90) / 200 + abs(x) / 80 + (cell(C, x, y, z) - 0.5) * 0.3
    return "f_yel" if v < 0.22 else "f_org" if v < 0.62 else "org" if v < 0.9 else "dark"


wk.Path([(0, 246, 106), (0, 286, 106), (0, 308, 150), (0, 312, 200)], [28, 30, 26, 14]).vox("TailB", "Tail1_Grp", C, fire)
for i in range(8):
    e = rnd.choice((14, 18, 22))
    mk.cbox(f"Ash{i}", (rnd.uniform(-22, 22), 300 + rnd.uniform(-34, 26), 206 + i * 9), (e, e, e), ("smk_red", "org", "smk")[i % 3], "Tail1_Grp", ch=0)
wk.run(OUT, "magma_hound.blend", RENDER, ANIM, "Head_Grp", {"LegFL_Grp": 0, "LegBR_Grp": 0.05, "LegFR_Grp": 0.5, "LegBL_Grp": 0.55}, ("Tail0_Grp", "Tail1_Grp"), glow="lava", fx="f_org")
