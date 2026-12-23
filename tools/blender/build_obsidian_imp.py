"""Obsidian-Imp (Peu commun, Volcan) : diablotin d'obsidienne, grosse tête cubique, cornes, petites ailes de braise.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_obsidian_imp.py -- --out assets\\monsters\\obsidian_imp [--norender] [--noanim]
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

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/obsidian_imp")
HEX = {"blk": "35294a", "blk_lt": "49395f", "blk_dk": "261d36", "rune": "a8281f", "horn": "7a2220", "horn_lt": "b03a2a", "horn_dk": "4e1a1e", "ear": "8e2a20", "mem": "e0521e", "mem_lt": "ff9a3a", "mem_dk": "a83218", "void": "0d0910"}
GLOW = {"eye": ("ff7a1e", 1.8), "eye_y": ("ffc23c", 1.8), "gem": ("f0402a", 1.2)}
mk.setup("ObsidianImp", HEX, GLOW, px_height=450, height=4.0, texel=0.05, seed=15)
C = 9
mk.group("Torso_Grp", (0, 0, 110))
mk.group("Head_Grp", (0, -20, 190))
for key, sx in (("L", 1), ("R", -1)):
    mk.group(f"Arm{key}_Grp", (96 * sx, 0, 172))
    mk.group(f"Leg{key}_Grp", (42 * sx, 0, 84))
    mk.group(f"Wing{key}_Grp", (60 * sx, 72, 190))
mk.group("Tail_Grp", (0, 70, 90))
mk.group("Tip_Grp", (0, 206, 96), "Tail_Grp")


def obs(x, y, z, n):
    if cell(18, x, y, z, 5) > 0.965:
        return "rune"
    r = cell(C, x, y, z, 1)
    return "blk_lt" if r > 0.75 else "blk_dk" if r < 0.22 else "blk"


G = "Torso_Grp"
dk.vox("Trunk", G, C, (-99, -90, 54), (99, 99, 207), dk.union(dk.box(-76, 76, -62, 62, 72, 200), dk.box(-58, 58, -76, 80, 90, 190)), obs)
EMB = ["#.......#", "##..#..##", ".##o#o##.", "..#oyo#..", "...#o#...", "....#...."]
dk.slab("Emblem", G, EMB, {"#": ("rune", 14), "o": ("gem", 18), "y": ("eye", 20)}, ((0, -78, 134), (1, 0, 0), (0, 0, 1), (0, -1, 0)), 11, 14, back="blk")
DIA = ["..#..", ".###.", "##o##", ".###.", "..#.."]
for i, z in enumerate((176, 134, 98)):
    dk.slab(f"Dia{i}", G, DIA, {"#": ("rune", 10), "o": ("gem", 16)}, ((0, 92, z), (-1, 0, 0), (0, 0, 1), (0, 1, 0)), 8 - i, 10, back="blk")
for i in range(4):
    mk.spike(f"Spk{i}", (0, 74, 196 - i * 34), (0, 1, 0.5), 30, 26, "blk_lt", "horn", G)

# ---------------- TÊTE ----------------
G = "Head_Grp"
MOUTH = ["#.........#", "##.#...#.##", ".##.###.##."]
mouth = dk.art(MOUTH, {"#": "void"}, -49.5, 231, C)


def face(x, y, z, n):
    if n[1] < -0.5 and y < -100:
        m = mouth(x, z)
        if m:
            return m
    return obs(x, y, z, n)


head = dk.union(dk.box(-108, 108, -130, 54, 176, 324), dk.box(-99, 99, -120, 63, 185, 342), dk.box(-72, 72, -100, 40, 320, 352))
dk.vox("Skull", G, C, (-117, -144, 171), (117, 72, 360), head, face)
for sx in (1, -1):
    dk.slab(f"Eye{sx}", G, ["#...", "###.", "#y##", "#yy#"] if sx > 0 else ["...#", ".###", "##y#", "#yy#"], {"#": ("eye", 14), "y": ("eye_y", 18)}, ((58 * sx, -134, 262), (1, 0, 0), (0, 0, 1), (0, -1, 0)), 13, 14, back="blk_dk")
    mk.cbox(f"Brow{sx}", (60 * sx, -134, 300), (92, 22, 24), "blk_lt", G, ch=2, rot=(0, -17 * sx, 0))
    mk.cbox(f"Fang{sx}", (34 * sx, -136, 214), (10, 10, 20), "blk_lt", G, ch=0, taper=(1, 1))
    pts = [(66 * sx, -56, 336), (92 * sx, -60, 372), (92 * sx, -56, 412), (70 * sx, -48, 450)]
    mk.tube(f"Horn{sx}", pts, [27, 25, 17, 3], "horn_dk", G, sides=6, col2="horn_lt", smooth=False)
    for i, (t, r) in enumerate(((0.2, 30), (0.45, 27))):
        a = [pts[0][j] + (pts[2][j] - pts[0][j]) * t for j in range(3)]
        mk.cbox(f"HornR{sx}{i}", (a[0] + 8 * sx * (1 - t), a[1], a[2]), (r * 2 - 4, r * 2 - 6, 9), "horn", G, ch=2, rot=(0, 22 * sx, 0))
    dk.slab(f"Ear{sx}", G, ["#....", "##...", "###..", "#e##.", "#eoe#", "#ee#.", "###..", "#...."], {"#": ("blk", 18), "e": ("ear", 10), "o": ("gem", 10)}, ((132 * sx, 4, 256), (sx, 0.35, 0.18), (0, 0, 1), (0.3 * sx, -1, 0)), 11, 18, back="blk_dk")
dk.slab("Gem", G, ["..#..", ".#o#.", "#ooo#", "#ooo#", ".#o#.", "..#.."], {"#": ("horn_dk", 12), "o": ("gem", 20)}, ((0, -136, 304), (1, 0, 0), (0, 0, 1), (0, -1, 0)), 9.5, 12, back="blk")
for i, (x, y) in enumerate(((0, -84), (-30, -60), (30, -60), (0, -36), (-24, -10), (24, -10), (0, 20))):
    mk.spike(f"Tuft{i}", (x, y, 344), (x * 0.01, 0.25, 1), 40 - (i % 3) * 6, 30, "blk", "blk_lt", G)

# ---------------- MEMBRES ----------------
for key, sx in (("L", 1), ("R", -1)):
    dk.vox(f"Arm{key}", f"Arm{key}_Grp", C, (min(sx * 81, sx * 144), -45, 45), (max(sx * 81, sx * 144), 45, 189), dk.union(dk.box(sx * 116 - 25, sx * 116 + 25, -38, 32, 62, 182), dk.box(sx * 112 - 20, sx * 112 + 20, -40, 30, 48, 80)), obs)
    dk.vox(f"Leg{key}", f"Leg{key}_Grp", C, (min(sx * 9, sx * 81), -63, 0), (max(sx * 9, sx * 81), 54, 99), dk.union(dk.box(sx * 45 - 33, sx * 45 + 33, -44, 46, 0, 96), dk.box(sx * 45 - 33, sx * 45 + 33, -58, 46, 0, 27)), obs)
    for i in range(3):
        mk.cbox(f"Toe{key}{i}", (sx * 45 + (i - 1) * 21, -62, 9), (15, 14, 18), "horn", f"Leg{key}_Grp", ch=0)
    # aile : membrane en braises, doigts sombres
    W = ["......#.......", ".....###......", "....##.###....", "...##yo..###..", "..##yyoo...##.", ".##yyyoooom.##", "##yyyoooommm.#", "#.oyooooommmm#", "...ooo.ommm.m#", "...oo...mm..m.", "....o...m...m.", "........m....."]
    rows = [r.replace(".", ".") for r in W]
    dk.slab(f"Wing{key}", f"Wing{key}_Grp", rows, {"#": ("blk", 14), "y": ("mem_lt", 6), "o": ("mem", 6), "m": ("mem_dk", 6)}, ((sx * 146, 124, 246), (sx, 0.62, 0), (0, 0, 1), (0.5 * sx, -1, 0)), 12.5, 14)

# ---------------- QUEUE ----------------
wk.Path([(0, 66, 92), (0, 120, 56), (0, 170, 54), (0, 212, 96)], [24, 18, 14, 12]).vox("Tail", "Tail_Grp", C, obs)
for i, (y, z) in enumerate(((104, 88), (140, 74), (176, 80))):
    mk.spike(f"TSpk{i}", (0, y, z), (0, 0.2, 1), 24, 18, "blk_lt", "horn", "Tail_Grp")
wk.Path([(0, 208, 92), (0, 236, 128), (0, 246, 166)], [12, 10]).vox("Tip", "Tip_Grp", C, obs)
dk.slab("Arrow", "Tip_Grp", ["...#...", "..#o#..", "..#o#..", ".#oyo#.", ".#oyo#.", "#oyyyo#", "##.#.##"], {"#": ("horn", 14), "o": ("gem", 12), "y": ("eye", 12)}, ((0, 250, 200), (0.5, 0.86, 0), (0, 0.15, 1), (-0.86, 0.5, 0)), 11, 14)
wk.run(OUT, "obsidian_imp.blend", RENDER, ANIM, "Head_Grp", {"LegL_Grp": 0, "LegR_Grp": 0.5, "ArmR_Grp": 0.05, "ArmL_Grp": 0.55}, ("Tail_Grp", "Tip_Grp"), amp=20, sway=(("WingL_Grp", 14, 2, 3), ("WingR_Grp", -14, 2, 3)), glow="eye", fx="eye")
