"""Brindillou (familier Peu commun) : renardeau d'écorce, oreilles-feuilles, manteau de mousse, queue en crosse.

  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\pets\\build_brindillou.py -- --out assets\\pets\\brindillou
"""

import math
import os
import random
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pet_kit import cube, finish, inside, mk, near, noise, pick, pixel_flower, vk  # noqa: E402

HEX = {
    "bark": "8a583e", "bark_lt": "996548", "bark_dk": "744c37", "deep": "43291f", "ink": "2a2126",
    "moss": "7c8f34", "moss_lt": "96a845", "moss_dk": "5d732c", "leaf": "8c9c3e", "leaf_lt": "a9b34e", "leaf_dk": "6c7d30",
    "petal": "ead0b4", "heart": "e0a24a", "tip": "d9b48c", "bulb": "f0c070", "red": "8c2f14",
}
GLOW = {"eye": ("ffc52e", 1.3), "eye_or": ("f58a1c", 1.1), "eye_wh": ("fff6dc", 0.9), "bulb_gl": ("ffd58a", 0.25), "bulb_am": ("f0ac4a", 0.25)}
mk.setup("Brindillou", HEX, GLOW, px_height=512, height=2.4, texel=0.05, seed=5)
rnd = random.Random(8)
mk.group("Torso_Grp", (0, 0, 130))
mk.group("Head_Grp", (0, -90, 200))
mk.group("EarL_Grp", (85, -60, 320), "Head_Grp")
mk.group("EarR_Grp", (-85, -60, 320), "Head_Grp")
mk.group("Tail_Grp", (0, 120, 140))
for s, sx in (("L", 1), ("R", -1)):
    mk.group(f"LegF{s}_Grp", (48 * sx, -70, 110))
    mk.group(f"LegB{s}_Grp", (54 * sx, 85, 120))
C = 11


def bark(x, y, z, n):
    """Écorce : longues veines verticales plus claires ou plus sombres."""
    v = noise(x // 11, y // 11, z // 48, 3)
    return "bark_dk" if v < 0.2 else "bark_lt" if v > 0.8 else "bark"


def moss(r):
    return pick(r, "moss", "moss_lt", "moss_dk", "moss", "moss_lt")


# mousse sans chanfrein (ch=0) : 4 fois moins de triangles, invisible à la taille du jeu
# corps
def body(X, Y, Z):
    top = np.interp(Y, [-120, -60, 60, 126], [205, 200, 186, 168])
    low = np.interp(Y, [-120, -80, 80, 126], [100, 76, 80, 104])
    return (Z < top) & (Z > low) & (np.abs(X) < np.interp(Y, [-120, -90, 90, 126], [66, 82, 82, 64]))


mk.vgrid("Body", "Torso_Grp", C, (-88, -121, 66), (88, 132, 209), body, bark)

# pattes
for s, sx in (("L", 1), ("R", -1)):
    x = 47 * sx
    f = mk.boxes((x - 33, x + 33, -106, -32, 26, 132), (x - 33, x + 33, -134, -40, 0, 33))
    mk.vgrid(f"LegF{s}", f"LegF{s}_Grp", C, (x - 33, -139, 0), (x + 33, -29, 132), f, bark)
    x = 58 * sx
    b = mk.boxes((x - 36, x + 36, 36, 124, 60, 146), (x - 36, x + 36, 70, 132, 22, 77), (x - 36, x + 36, 48, 126, 0, 33))
    mk.vgrid(f"LegB{s}", f"LegB{s}_Grp", C, (x - 36, 34, 0), (x + 36, 133, 143), b, bark)
    for t in (-1, 0, 1):
        cube(f"ToeF{s}{t}", (47 * sx + t * 21, -137, 10), (17, 12, 19), "bark_dk" if t else "bark", f"LegF{s}_Grp")
    for i, (px, py, pz, w) in enumerate(((82, -94, 58, 26), (84, -76, 66, 20), (70, -110, 50, 18))):
        cube(f"MossF{s}{i}", (px * sx, py, pz), w, pick(i / 3, "moss", "moss_lt", "moss_dk"), f"LegF{s}_Grp", ch=0)
    for i, (px, py, pz, w) in enumerate(((95, 66, 112, 24), (97, 84, 100, 18), (95, 100, 52, 20))):
        cube(f"MossB{s}{i}", (px * sx, py, pz), w, pick(i / 3, "moss_lt", "moss", "moss_dk"), f"LegB{s}_Grp", ch=0)

# tête
G = "Head_Grp"


def skull(X, Y, Z):
    ax = np.abs(X)
    edge = (ax > 92).astype(int) + (Z > 317) + (Z < 191) + (Y < -192) + (Y > -90)
    return (ax < 103) & (edge < 2)


mk.vgrid("Skull", G, C, (-104.5, -203, 180), (104.5, -82, 328), skull, bark)
eye = ["KKKKKKK", "KWWKKKD", "DWWRRRD", "DORRROD", "DOOROOD", "DYOOOYD", ".YYYYY."]
key = {"K": "deep", "D": "bark_dk", "W": "eye_wh", "R": "red", "O": "eye_or", "Y": "eye"}
CELL = 8


def face(x, z):
    if abs(x) > 88 and not 200 < z < 308 or abs(x) > 96 or z < 190 or z > 318:
        return None
    return "bark_dk" if noise(x // 16, z // 16, 9) < 0.12 else "bark_lt" if noise(x // 16, z // 24, 4) > 0.85 else "bark"


mk.face_panel("Face", G, -104, 104, 180, 332, -204,
              [(-84, 292, eye, key), (28, 292, [q for q in eye], key), (-8, 284, ["DD", "DD"], key)], face, CELL)
cube("EyeSide", (103, -182, 252), (5, 14, 44), "ink", G, ch=0, sym=True, glow="eye_or")
cube("EyeSideTop", (103, -182, 280), (6, 15, 16), "deep", G, ch=0, sym=True)
cube("Snout", (0, -216, 234), (68, 32, 42), "bark_lt", G)
cube("Nose", (0, -236, 243), (40, 18, 20), "ink", G)
cube("NoseLow", (0, -235, 231), (20, 14, 10), "ink", G)
cube("MouthA", (0, -233, 219), (10, 4, 12), "deep", G, ch=0)
cube("MouthB", (14, -233, 214), (22, 4, 6), "deep", G, ch=0, sym=True)
# brindilles des joues
for i, (x, y, z, w) in enumerate(((112, -76, 236, (28, 24, 24)), (130, -74, 250, (24, 22, 24)), (143, -72, 266, (20, 20, 26)), (152, -70, 282, (18, 18, 18)),
                                  (122, -78, 226, (18, 18, 18)), (113, -80, 304, (24, 24, 22)), (128, -80, 314, (18, 20, 20)))):
    cube(f"Twig{i}", (x, y, z), w, "bark_dk" if i % 2 else "bark", G, sym=True)

# oreilles-feuilles : grand limbe, bord intérieur replié vers l'avant
EDGE = [(80, 318), (66, 352), (80, 408), (104, 440), (138, 474), (170, 512), (204, 512), (219, 456), (215, 415), (200, 374), (170, 336), (126, 305)]
leaf_in, rim = inside(EDGE), near(EDGE[1:6])
rib = near([(84, 322), (150, 410), (192, 505)])


def ear(X, Y, Z):
    y0 = np.interp(Z, [305, 512], [-62, -8])
    fold = np.interp(rim(X, Z), [0, 16, 36, 56], [64, 56, 30, 0])
    return leaf_in(X, Z) & (Y > y0 - fold) & (Y < y0 + 22)


def ear_col(x, y, z, n):
    r = noise(x // 22, z // 22, 6)
    if rim(x, z) < 34:
        return "leaf_lt" if r > 0.35 else "leaf"
    if n[1] and rib(x, z) < 9:
        return "leaf_dk"
    if n[1] > 0:
        return pick(r, "leaf_dk", "moss", "leaf_dk", "leaf")
    return pick(r, "leaf", "leaf", "leaf_dk", "leaf_lt")


mk.vgrid("Ear", "Ear{s}_Grp", C, (60, -152, 301), (225, 24, 521), ear, ear_col, sym=True)

# calotte de mousse, bulbe et fleurs
for i in range(30):
    x, y = rnd.uniform(-78, 78), rnd.uniform(-196, -96)
    cube(f"Cap{i}", (x, y, 334 + rnd.uniform(-2, 10) + 16 * (1 - abs(x) / 80)), rnd.choice((24, 28, 34)), moss(rnd.random()), G, ch=0)
for i, (x, z, w, h) in enumerate(((-60, 332, 44, 30), (-20, 326, 36, 40), (4, 318, 30, 48), (30, 328, 34, 34), (68, 330, 36, 28), (-78, 322, 20, 22))):
    cube(f"Fringe{i}", (x, -204, z), (w, 18, h), pick(i / 6, "moss", "moss_lt", "moss_dk", "moss_lt"), G)
for i, (x, y) in enumerate(((-34, -130), (34, -130), (0, -166), (0, -104), (-26, -156), (28, -108))):
    cube(f"Nest{i}", (x, y, 374), (22, 22, 34), moss(i / 6), G, rot=(0, x * 0.4, 0))
for i, w in enumerate(((46, 46, 46), (60, 30, 32), (30, 60, 32), (30, 30, 62))):
    cube(f"Bulb{i}", (0, -134, 404), w, "bulb", G, ch=2, glow="bulb_gl" if i != 1 else "bulb_am")
pixel_flower("FlowerA", (55, -218, 346), (0.1, -1, 0.15), 18, "petal", "heart", G)
pixel_flower("FlowerB", (-88, -150, 346), (-0.8, -0.4, 0.5), 16, "petal", "heart", G)
pixel_flower("FlowerC", (76, -36, 300), (0.4, 1, 0.3), 16, "petal", "heart", G, sym=True)

# nuque : grosse boule de mousse, puis collier
for i in range(120):
    a, h = rnd.uniform(-1.45, 1.45), rnd.random()
    r = 92 * math.sqrt(max(0.1, 1 - (h * 0.92) ** 3))
    cube(f"Nape{i}", (math.sin(a) * r, -84 + math.cos(a) * 58 * (1.1 - 0.5 * h), 196 + h * 142), rnd.choice((26, 32, 36)),
         "petal" if rnd.random() > 0.97 else moss(rnd.random()), G, ch=0)
G = "Torso_Grp"
for i in range(110):
    a = rnd.uniform(0, math.tau)
    t = rnd.random()
    front = max(0, -math.cos(a))
    x = math.sin(a) * (122 - 34 * t)
    cube(f"Collar{i}", (x, -92 + math.cos(a) * (60 - 8 * t), 196 - t * (26 + 74 * front * (1 - abs(math.sin(a)) ** 1.5))), (rnd.choice((22, 28, 34)), 26, rnd.choice((24, 30))),
         moss(rnd.random()), G, ch=0)
for i in range(16):  # jabot en V
    t = i / 15
    cube(f"Bib{i}", ((rnd.random() - 0.5) * 70 * (1 - t), -140 + 14 * t, 184 - 92 * t), (30 - 8 * t, 20, 28), moss(rnd.random()), G, ch=0)
# dos
for i in range(130):
    y = rnd.uniform(-60, 122)
    a = rnd.uniform(-1.25, 1.25)
    top = np.interp(y, [-60, 60, 126], [204, 190, 172])
    drop = max(0, abs(a) - 0.75) * 88
    cube(f"Back{i}", (math.sin(a) * 90, y, top + 6 - drop), (rnd.choice((20, 26, 32)), rnd.choice((20, 26)), rnd.choice((18, 24, 30))), moss(rnd.random()), G, ch=0)
for i, (x, y) in enumerate(((-20, 0), (16, 30), (30, -10), (-34, 60))):
    cube(f"Blade{i}", (x, y, 212), (14, 14, 40), "moss_lt", G, rot=(-20, x, 0))
pixel_flower("FlowerD", (102, -38, 142), (1, 0, 0), 17, "petal", "heart", G, sym=True)
pixel_flower("FlowerE", (34, 74, 212), (0.3, 0.2, 1), 17, "petal", "heart", G)
pixel_flower("FlowerF", (-52, 116, 182), (-0.3, 1, 0.5), 15, "petal", "heart", G)

# queue en crosse : bois, puis tige verte et bourgeon
G = "Tail_Grp"
wood = near([(112, 132), (170, 128), (222, 140), (230, 172), (226, 214), (196, 226), (178, 212)])
stem = near([(176, 200), (154, 192), (152, 238), (180, 256), (226, 256), (244, 226), (262, 226), (272, 238)])


def tail(X, Y, Z):
    return (wood(Y, Z) < np.interp(Y, [112, 200], [17, 13])) & (np.abs(X) < 19) | (stem(Y, Z) < 13) & (np.abs(X) < 25)


def tail_col(x, y, z, n):
    if stem(y, z) < 13:
        return pick(noise(x // 22, y // 22, z // 22), "moss_lt", "moss", "leaf", "moss_lt")
    return bark(x, z, y, n)


mk.vgrid("Tail", G, C, (-27.5, 100, 100), (27.5, 287, 276), tail, tail_col)
cube("Bud", (0, 278, 258), (34, 28, 34), "tip", G)
vk.ground()
finish("brindillou")
