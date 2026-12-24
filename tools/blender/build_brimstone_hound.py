"""Brimstone-Hound (Rare, Volcan) : molosse d'ombre violette, crinière et queue de flammes, runes rouges en pointillés.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_brimstone_hound.py -- --out assets\\monsters\\brimstone_hound [--norender] [--noanim]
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
from desert_kit import cell, noise  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/brimstone_hound")
HEX = {"blk": "35283f", "blk_lt": "463652", "blk_dk": "261c2e", "rune": "d0301f", "rune_lt": "f04a26", "red": "c2371f", "plum": "5e1f30", "dark": "3c1a2c", "void": "0e090f", "tooth": "ff8c2a", "org": "e8641f"}
GLOW = {"f_yel": ("ffc440", 1.5), "f_org": ("ff7f22", 1.2)}
mk.setup("BrimstoneHound", HEX, GLOW, px_height=460, height=4.0, texel=0.05, seed=14)
rnd = random.Random(4)
C = 10
mk.group("Torso_Grp", (0, 0, 190))
mk.group("Head_Grp", (0, -130, 280))
for key, x, y, z in (("FL", 74, -90, 200), ("FR", -74, -90, 200), ("BL", 72, 120, 200), ("BR", -72, 120, 200)):
    mk.group(f"Leg{key}_Grp", (x, y, z))
mk.group("Tail0_Grp", (0, 168, 200))
mk.group("Tail1_Grp", (0, 230, 190), "Tail0_Grp")


def fur(x, y, z, n):
    r = cell(C, x, y, z, 1)
    return "blk_lt" if r > 0.78 else "blk_dk" if r < 0.22 else "blk"


def runes(x, y, z, n):
    """Pointillés de runes en zigzag sur les flancs et les pattes."""
    if abs(n[0]) > 0.5 and z > 36:
        d = (z + abs(((y + 400) % 120) - 60) * 1.2) % 90
        if d < 10 and (math.floor(y / C) + math.floor(z / C)) % 2 == 0:
            return "rune_lt" if cell(C, y, z) > 0.5 else "rune"
    if cell(C, x, y, z, 9) > 0.975 and z > 30:
        return "rune"
    return fur(x, y, z, n)


G = "Torso_Grp"
trunk = dk.union(dk.capsule((0, -90, 196), (0, 40, 190), 78, 66, 4), dk.capsule((0, 40, 190), (0, 140, 188), 64, 62, 4), dk.box(-86, 86, -132, -20, 140, 262))
dk.vox("Trunk", G, C, (-100, -170, 100), (100, 210, 290), trunk, runes)
for i in range(8):
    mk.cbox(f"Ridge{i}", (0, 20 + i * 20, 258 - i * 2), (30, 16, 18 + 6 * (i % 2)), "blk_lt" if i % 2 else "blk", G, ch=0)

for key, sx in (("L", 1), ("R", -1)):
    f = dk.union(dk.prof([(0, -146, -50), (50, -142, -56), (120, -140, -48), (220, -140, -36)], [(0, 36), (120, 38), (180, 42), (220, 34)], 78 * sx), dk.box(78 * sx - 38, 78 * sx + 38, -158, -50, 0, 32))
    dk.vox(f"FLeg{key}", f"LegF{key}_Grp", C, (78 * sx - 50, -170, 0), (78 * sx + 50, -30, 230), f, runes)
    f = dk.union(dk.prof([(0, 92, 168), (60, 100, 176), (100, 108, 192), (150, 76, 196), (230, 70, 180)], [(0, 33), (100, 34), (160, 42), (230, 34)], 76 * sx), dk.box(76 * sx - 35, 76 * sx + 35, 74, 164, 0, 32))
    dk.vox(f"BLeg{key}", f"LegB{key}_Grp", C, (76 * sx - 50, 60, 0), (76 * sx + 50, 210, 240), f, runes)
    for bk, x, y in (("F", 78, -164), ("B", 76, 68)):
        for i in range(4):
            mk.cbox(f"Toe{bk}{key}{i}", (x * sx + (i - 1.5) * 18, y, 11), (15, 18, 22), "f_org", f"Leg{bk}{key}_Grp", ch=0, glow="f_org")
            mk.cbox(f"ToeT{bk}{key}{i}", (x * sx + (i - 1.5) * 18, y, 26), (15, 16, 9), "rune", f"Leg{bk}{key}_Grp", ch=0)

# ---------------- TÊTE ----------------
G = "Head_Grp"
skull = dk.union(dk.box(-60, 60, -214, -120, 252, 340), dk.box(-50, 50, -196, -120, 330, 358), dk.box(-68, 68, -180, -120, 262, 318), dk.box(-34, 34, -280, -200, 236, 284), dk.box(-28, 28, -270, -200, 208, 238))


def face(x, y, z, n):
    if y < -200 and 232 < z < 242:
        return "void"
    return fur(x, y, z, n)


dk.vox("Skull", G, C, (-80, -290, 200), (80, -110, 370), skull, face)
mk.cbox("Nose", (0, -284, 276), (40, 16, 22), "void", G, ch=3)
for sx in (1, -1):
    mk.cbox(f"Eye{sx}", (38 * sx, -217, 306), (28, 8, 14), "f_yel", G, ch=0, glow="f_yel", rot=(0, 14 * sx, 0))
    mk.cbox(f"EyeS{sx}", (62 * sx, -200, 306), (6, 20, 14), "f_org", G, ch=0, glow="f_org")
    mk.cbox(f"Brow{sx}", (38 * sx, -216, 324), (48, 14, 14), "blk_lt", G, ch=0, rot=(0, 16 * sx, 0))
    mk.cbox(f"Fang{sx}", (22 * sx, -276, 230), (10, 10, 18), "tooth", G, ch=0)
    mk.cbox(f"Fang2{sx}", (30 * sx, -240, 232), (8, 14, 12), "tooth", G, ch=0)
    dk.slab(f"Ear{sx}", G, ["..#..", "..##.", ".###.", ".#d#.", ".#d##", "##d##", "##d##", "#####", "#####"], {"#": ("blk", 24), "d": ("plum", 12)}, ((52 * sx, -146, 386), (sx, 0, 0), (0.06 * sx, 0.12, 1), (0, -1, 0.1)), 11, 24, back="blk_dk")

# ---------------- CRINIÈRE : couronnes de mèches, du cœur jaune aux pointes sombres ----------------
COL = ("f_yel", "f_org", "org", "red", "plum", "dark")


def mane(name, grp, layers):
    for li, (y, rx, rz, cz, n, length, first) in enumerate(layers):
        for i in range(n):
            a = (i + 0.5 * (li % 2)) / n * math.tau
            c, s = math.cos(a), math.sin(a)
            if s < -0.9 and li > 1:
                continue
            L = length * (0.75 + 0.5 * noise(li, i)) * (1.25 if s > 0.2 else 0.85)
            steps = max(3, round(L / 13))
            for q in range(steps):
                t = q / steps
                w = 27 * (1 - t * 0.62)
                p = (c * (rx + L * t * 0.75), y + L * t * 0.75, cz + s * rz + L * t * (0.55 + 0.35 * s))
                ci = min(5, int(first + t * 5.2 + noise(li, i, q) * 0.8))
                key = COL[ci]
                glow = key if key in GLOW else None
                mk.cbox(f"{name}{li}_{i}_{q}", tuple(round(v / 5) * 5 for v in p), (w, w * 0.9, w), key, grp, ch=0, glow=glow)


mane("Mane", "Torso_Grp", ((-150, 62, 74, 256, 16, 54, 0), (-120, 76, 88, 262, 17, 74, 0.6), (-84, 78, 90, 264, 16, 86, 1.4), (-46, 66, 72, 262, 12, 84, 2.4)))
wk.flame("ManeTop", "Torso_Grp", C, (0, -112, 330), 100, 60, 116, 6, lean=(0, 34), cols=("f_yel", "f_org", "red", "plum"))
# plastron en V
V = ["y.......y", "yy.....yy", "oyy...yyo", "royy.yyor", ".royyyor.", "..royor..", "...ror...", "....r...."]
dk.slab("Bib", "Torso_Grp", V, {"y": ("f_yel", 26), "o": ("f_org", 22), "r": ("red", 18)}, ((0, -168, 188), (1, 0, 0), (0, 0.12, 1), (0, -1, 0.1)), 19, 24, back="blk_dk")

# ---------------- QUEUE DE FEU ----------------
wk.Path([(0, 164, 206), (0, 200, 196), (0, 232, 186)], [22, 20]).vox("TailA", "Tail0_Grp", C, fur)


def fire(x, y, z, n):
    v = (z - 150) / 170 + (y - 230) / 260 + (cell(C, x, y, z) - 0.5) * 0.35 + abs(x) / 90
    return "f_yel" if v < 0.34 else "f_org" if v < 0.62 else "red" if v < 0.9 else "plum" if v < 1.1 else "dark"


wk.Path([(0, 226, 176), (0, 262, 166), (0, 296, 196), (0, 314, 240), (0, 326, 290)], [26, 36, 38, 28, 10]).vox("TailB", "Tail1_Grp", C, fire)
for i, (y, z, h) in enumerate(((250, 200, 56), (276, 226, 58), (300, 262, 52))):
    wk.flame(f"TailF{i}", "Tail1_Grp", C, (0, y, z), 36, 30, h, 30 + i, tongues=1, cols=("f_org", "red", "plum", "dark"))
wk.run(OUT, "brimstone_hound.blend", RENDER, ANIM, "Head_Grp", {"LegFL_Grp": 0, "LegBR_Grp": 0.05, "LegFR_Grp": 0.5, "LegBL_Grp": 0.55}, ("Tail0_Grp", "Tail1_Grp"), glow="f_yel", fx="f_org")
