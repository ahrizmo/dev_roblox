"""Ambrelune (familier Épique) : renard-papillon de nuit, croissant doré, ailes de vitrail ambré, deux queues-rubans.

  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\pets\\build_ambrelune.py -- --out assets\\pets\\ambrelune
"""

import math
import os
import random
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pet_kit import cube, finish, inside, mk, near, noise, pick, vk  # noqa: E402

HEX = {
    "navy": "2d2958", "navy_lt": "3b3570", "navy_dk": "1d1a3a", "violet": "5d53a4", "lilac": "7a6cc0", "ink": "14111f",
    "cream": "dccbbd", "cream_lt": "eadccf", "cream_dk": "bda79c", "amber": "dea04a", "amber_lt": "f0c06a", "amber_dk": "b87838",
    "rim": "2c1f38", "mauve": "76568e", "mauve_dk": "553f70", "plum": "4a3a5c",
}
GLOW = {"moon": ("ffc45e", 0.35), "eye": ("ffc040", 1.2), "eye_or": ("e8871e", 1.0), "eye_wh": ("fffaf0", 1.3), "dot": ("ffbe62", 0.5),
        "tip": ("f8bc58", 0.35)}
mk.setup("Ambrelune", HEX, GLOW, px_height=460, height=2.4, texel=0.045, seed=5)
rnd = random.Random(4)
mk.group("Torso_Grp", (0, 0, 120))
mk.group("Head_Grp", (0, -70, 175))
mk.group("Moon_Grp", (0, -107, 338), "Head_Grp")
mk.group("TailA_Grp", (-5, 84, 95))
mk.group("TailB_Grp", (5, 84, 90))
for s, sx in (("L", 1), ("R", -1)):
    mk.group(f"Ear{s}_Grp", (50 * sx, -50, 280), "Head_Grp")
    mk.group(f"Wing{s}_Grp", (46 * sx, 14, 165))
    mk.group(f"LegF{s}_Grp", (34 * sx, -62, 90))
    mk.group(f"LegB{s}_Grp", (38 * sx, 46, 95))
C = 10


def fur(x, y, z, n):
    r = noise(x // 30, y // 30, z // 20, 3)
    return "navy_lt" if r > 0.88 else "navy_dk" if r < 0.2 else "navy"


def body(X, Y, Z):
    top = np.interp(Y, [-95, -50, 40, 96], [190, 180, 172, 140])
    low = np.interp(Y, [-95, -60, 60, 96], [80, 60, 58, 78])
    w = np.interp(Y, [-95, -60, 50, 96], [50, 62, 68, 46])
    zc, hz = (top + low) / 2, (top - low) / 2
    return (np.abs(X) / w) ** 4 + (np.abs(Z - zc) / hz) ** 4 < 1


mk.vgrid("Body", "Torso_Grp", C, (-70, -95, 50), (70, 105, 200), body, fur)
for s, sx in (("L", 1), ("R", -1)):
    x = 34 * sx
    f = mk.boxes((x - 21, x + 21, -86, -36, 0, 100), (x - 21, x + 21, -96, -40, 0, 20))
    mk.vgrid(f"LegF{s}", f"LegF{s}_Grp", C, (x - 20, -96, 0), (x + 20, -36, 100), f, fur)
    x = 44 * sx
    b = mk.boxes((x - 26, x + 26, 4, 84, 40, 120), (x - 26, x + 26, 20, 76, 0, 60), (x - 26, x + 26, 10, 70, 0, 20))
    mk.vgrid(f"LegB{s}", f"LegB{s}_Grp", C, (x - 25, 4, 0), (x + 25, 84, 120), b, fur)
for i in range(46):  # poils en marches sur les flancs
    y, z = rnd.uniform(-60, 88), rnd.uniform(70, 160)
    cube(f"Tuft{i}", (66 - abs(y - 10) * 0.08, y, z), (12, 22, 16), pick(rnd.random(), "navy", "navy_lt", "navy_dk", "navy"), "Torso_Grp", sym=True)

# tête
G = "Head_Grp"


def skull(X, Y, Z):
    ax = np.abs(X)
    e = (ax > 70).astype(int) + (Z > 273) + (Y < -146) + (Y > -10) + (Z < 163)
    return (ax < 80) & (e < 2)


mk.vgrid("Skull", G, C, (-80, -156, 153), (80, 4, 283), skull, fur)
eye_l = ["KKKKK.", "KOWWOK", "KYWWOK", "KYYOOK", ".YYYY."]
key = {"K": "ink", "W": "eye_wh", "O": "eye_or", "Y": "eye"}
mark = ["...LL...", "..LLLL..", "LLLLLLLL", ".LLLLLL.", "..LLLL..", "...LL..."]


def face(x, z):
    ax = abs(x)
    if ax > 70 and not 168 < z < 268 or z > 276:
        return None
    if z < 188:
        return "cream" if ax < 58 else "violet"
    if z < 205 and ax > 26:
        return "violet" if noise(x // 14, z // 7) > 0.3 else "lilac"
    if z > 262:
        return "navy_dk"
    return "navy_lt" if noise(x // 14, z // 14, 5) > 0.45 else "navy"


mk.face_panel("Face", G, -77, 77, 153, 279, -157,
              [(-70, 223, eye_l, key), (28, 223, [q[::-1] for q in eye_l], key), (-28, 270, mark, {"L": "violet"})], face, 7)
cube("EyeSide", (79, -136, 203), (4, 14, 26), "ink", G, ch=0, sym=True, glow="eye_or")
cube("EyeSideTop", (79, -136, 220), (4, 16, 10), "ink", G, ch=0, sym=True)
cube("Muzzle", (0, -168, 171), (112, 24, 34), "cream", G)
cube("MuzzleTop", (0, -168, 193), (50, 24, 14), "navy_lt", G)
cube("Nose", (0, -181, 186), (28, 10, 15), "ink", G)
cube("Mouth", (0, -181, 168), (6, 3, 14), "cream_dk", G, ch=0)
for i, (x, y, z, w) in enumerate(((84, -120, 206, 32), (94, -112, 194, 28), (104, -104, 204, 20), (88, -100, 178, 30), (98, -92, 170, 22), (84, -70, 220, 30),
                                  (94, -62, 200, 28), (86, -40, 184, 32), (84, -50, 236, 24), (84, -20, 210, 28), (80, -132, 180, 26))):
    cube(f"Cheek{i}", (x, y + 24, z), (w, 34, w * 0.8), pick(i / 11, "violet", "navy_lt", "navy", "navy_lt", "navy"), G, sym=True)

# oreilles plumeuses : fente ambrée devant, franges en marches dehors et derrière
EAR = [(34, 278), (44, 340), (70, 400), (100, 462), (134, 462), (146, 420), (150, 372), (142, 320), (122, 282), (90, 262)]
ear_in = inside(EAR)
slit = near([(66, 285), (84, 330), (112, 385)])


def ear(X, Y, Z):
    y0 = np.interp(Z, [262, 462], [-62, -8])
    return ear_in(X, Z) & (Y > y0 - 12) & (Y < y0 + np.interp(Z, [262, 380, 462], [34, 26, 12]))


def ear_col(x, y, z, n):
    if n[1] < 0:
        d = slit(x, z)
        if d < np.interp(z, [280, 390], [21, 12]):
            r = noise(x, z, 4)
            return "amber_lt" if z < 320 and r > 0.4 else "amber" if r > 0.25 else "mauve"
        if d < 26 and z < 400:
            return "plum"
    return fur(x, y, z, n)


mk.vgrid("Ear", "Ear{s}_Grp", 9, (30, -83, 260), (156, 34, 467), ear, ear_col, sym=True)
for i in range(9):
    t = i / 8
    z = 262 + t * 160
    x = np.interp(z, [262, 300, 372, 425], [100, 132, 148, 144])
    y = -44 + t * 48
    for q, (dx, dy, w) in enumerate(((2, 0, 28), (10, 12, 20), (-6, 26, 28), (-10, 42, 20))):
        cube(f"Fringe{i}{q}", (x + dx, y + dy, z - q % 2 * 6), (w, w, 17), pick(noise(i, q), "navy", "navy_dk", "navy_lt"), "Ear{s}_Grp",
             rot=(-26, -24, 0), sym=True)

# croissant
full, hole = 49, 36


def moon(X, Y, Z):
    return (np.hypot(X, Z) < full) & (np.hypot(X - 22, Z - 9) > hole)


mk.vgrid("Moon", "Moon_Grp", 7, (-49, -13, -49), (49, 13, 49), moon, lambda x, y, z, n: "moon" if n[1] else "amber_lt", at=(0, -107, 336))

# jabot en trois étages
G = "Torso_Grp"
for lay, (y, z0, w, depth) in enumerate(((-112, 166, 88, 62), (-128, 164, 72, 78), (-142, 160, 54, 86))):
    n = 9 - lay * 2
    for i in range(n):
        x = (i / (n - 1) * 2 - 1) * w
        h = depth * (1 - 0.55 * abs(x) / w) + 16
        cube(f"Bib{lay}{i}", (x, y + abs(x) * 0.26, z0 - h / 2), (w * 2.3 / n, 26, h), pick(noise(lay, i), "cream", "cream_lt", "cream", "cream_dk"), G,
             ch=2, rot=(-8, 0, 0), taper=(1, 1))
for i in range(12):
    a = i / 11 * math.pi
    cube(f"Ruff{i}", (math.cos(a) * 74, -66 - math.sin(a) * 42, 160), (34, 34, 28), "cream" if i % 3 else "cream_dk", G)

# ailes : plan vertical ouvert à 50 degrés vers l'arrière, vitrail peint en pixels
TOP = [(0, 205), (40, 228), (130, 262), (210, 295), (300, 324), (350, 324), (350, 294), (308, 258), (268, 226), (242, 192), (180, 176), (116, 158), (30, 156), (0, 168)]
LOW = [(0, 172), (36, 160), (120, 158), (186, 150), (204, 128), (196, 106), (164, 88), (150, 74), (100, 72), (70, 90), (28, 112)]
top_in, low_in = inside(TOP), inside(LOW)
top_rim, low_rim = near(TOP + TOP[:1]), near(LOW + LOW[:1])
VEINS = [near(p) for p in (
    [(8, 180), (110, 205), (170, 236), (215, 262)], [(8, 176), (90, 180), (170, 196), (232, 212)], [(110, 205), (150, 200), (175, 178)],
    [(60, 192), (110, 240), (150, 266)], [(150, 228), (190, 214), (215, 196)], [(120, 232), (160, 240), (200, 282)])]
VLOW = [near(p) for p in ([(14, 150), (110, 134), (190, 130)], [(14, 146), (90, 112), (160, 98)], [(18, 142), (60, 108), (105, 80)], [(110, 134), (150, 148)])]
DOTS = [(262, 290), (292, 300), (240, 268), (276, 262), (300, 280), (322, 306), (250, 236), (226, 284), (228, 222)]


def wing_top(x, y, z, n):
    if n[1] == 0 or top_rim(x, z) < 8:
        return "rim"
    if any(abs(x - a) < 3.5 and abs(z - b) < 4 for a, b in DOTS):
        return "dot"
    if min(v(x, z) for v in VEINS) < 3.2:
        return "rim"
    r = noise(x // 14, z // 14, 8)
    g = x - 0.35 * (z - 220) + 26 * (r - 0.5)
    if g > 215:
        return pick(r, "navy", "navy_lt", "navy") if z > 238 else pick(r, "mauve", "mauve_dk", "mauve")
    if z < 186 and x > 90:
        return pick(r, "mauve", "mauve", "amber_dk")
    return pick(r, "amber", "amber_lt", "amber", "amber_dk")


def wing_low(x, y, z, n):
    if n[1] == 0 or low_rim(x, z) < 7 or min(v(x, z) for v in VLOW) < 3.2:
        return "rim"
    r = noise(x // 14, z // 14, 9)
    if x < 80:
        return pick(r, "amber", "amber_dk", "mauve")
    return pick(r, "mauve", "mauve_dk", "mauve", "amber_dk") if x < 165 else pick(r, "mauve_dk", "mauve", "amber")


W, K = 6, 1.1  # cellule et allongement (la perspective raccourcit des ailes tournées vers l'arrière)
mk.vgrid("WingTop", "Wing{s}_Grp", W, (0, -7, 148), (390, 7, 334), lambda X, Y, Z: top_in(X / K, Z), lambda x, y, z, n: wing_top(x / K, y, z, n), at=(46, 14, 0), rot=(0, 0, 41), sym=True)
mk.vgrid("WingLow", "Wing{s}_Grp", W, (0, -7, 68), (228, 7, 182), lambda X, Y, Z: low_in(X / K, Z), lambda x, y, z, n: wing_low(x / K, y, z, n), at=(50, 2, 0), rot=(0, 0, 38), sym=True)

# queues-rubans
for nm, pts in (("A", [(-5, 80, 100), (-25, 135, 72), (-50, 187, 62), (-85, 245, 80), (-112, 292, 74)]),
                ("B", [(5, 78, 92), (14, 125, 48), (0, 200, 26), (-20, 256, 40), (-42, 296, 34)])):
    g = f"Tail{nm}_Grp"
    mk.tube(f"Ribbon{nm}", pts, [13, 11, 10, 11, 14], "navy_lt", g, sides=8, sub=5, col2="amber_dk", flat=0.7)
    x, y, z = pts[-1]
    for i, (dx, dy, dz, w) in enumerate(((0, 0, 0, 30), (-6, 18, -6, 32), (8, 28, -14, 26), (-18, 30, -12, 26), (-12, 44, -22, 24), (4, 46, -26, 18))):
        cube(f"Flame{nm}{i}", (x + dx, y + dy, max(13, z + dz)), (w, w, w * 0.8), "amber" if i < 1 else "amber_lt", g, glow="tip" if i > 1 else None)
vk.ground()
finish("ambrelune")
