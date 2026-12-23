"""Nocturnin (familier Mythique) : hibou de nuit, sourcils et yeux violets, anneau d'étoiles, plumes qui se dissolvent.

  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\pets\\build_nocturnin.py -- --out assets\\pets\\nocturnin
"""

import math
import os
import random
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pet_kit import cube, finish, mk, noise, pick, vk  # noqa: E402

HEX = {
    "night": "262340", "night_lt": "2f2a4e", "night_dk": "1f1c31", "indigo": "473c80", "ink": "100f18", "beak": "24222d",
    "plum": "5a3a8c", "purple": "ac58da", "rim": "3a1d5c",
}
GLOW = {"brow": ("9a4cd4", 0.5), "iris": ("8433b4", 0.35), "iris_lt": ("b452e0", 0.4), "pupil": ("3c1464", 0.15), "white": ("ffffff", 1.4),
        "star": ("f58cf0", 1.0), "spark": ("b85fe0", 0.8), "mist": ("d07fe8", 0.5)}
mk.setup("Nocturnin", HEX, GLOW, px_height=465, height=2.4, texel=0.05, seed=5)
rnd = random.Random(6)
mk.group("Torso_Grp", (0, 0, 120))
mk.group("Head_Grp", (0, 0, 245))
mk.group("Tail_Grp", (0, 110, 130))
mk.group("Halo_Grp", (0, 0, 232))
for s, sx in (("L", 1), ("R", -1)):
    mk.group(f"Wing{s}_Grp", (122 * sx, -10, 225))
    mk.group(f"Leg{s}_Grp", (52 * sx, 0, 50))
C = 12


def dark(x, y, z, n):
    r = noise(x // 24, y // 24, z // 24, 3)
    return "night_lt" if r > 0.82 else "night_dk" if r < 0.35 else "night"


# corps en œuf
def body(X, Y, Z):
    z = [40, 90, 150, 200, 250]
    w = np.interp(Z, z, [62, 98, 116, 118, 104])
    a, b = np.interp(Z, z, [-46, -88, -114, -118, -104]), np.interp(Z, z, [40, 104, 118, 108, 100])
    return (np.abs(X) / w) ** 3 + (np.abs(Y - (a + b) / 2) / ((b - a) / 2)) ** 3 < 1


mk.vgrid("Body", "Torso_Grp", C, (-120, -120, 36), (120, 120, 252), body, dark)


def feather(name, p, phi, tilt, L, w, c0, c1, grp, beta=0.0, tip=None, th=11, sym=False):
    """Plume-écu : part de p vers le bas ; phi = orientation (0 devant, 90 côté, 180 dos), tilt = décollement, beta = balayage arrière."""
    rot = (-tilt, -beta, phi)

    def part(nm, a, b, ca, cb, pointed):
        h = w / 2
        q = [(-h * 0.86, a), (h * 0.86, a), (h, a - (a - b) * 0.4), (-h, a - (a - b) * 0.4)]
        q += [(h * 0.9, b + (h * 0.8 if pointed else 0)), (-h * 0.9, b + (h * 0.8 if pointed else 0))] + ([(h * 0.2, b), (-h * 0.2, b)] if pointed else [])
        mk.hull(nm, [(x, y, z) for x, z in q for y in (-th / 2, th / 2)], cb, grp, col_top=ca, at=p, rot=rot, sym=sym)

    if tip:
        part(name, 0, -L * 0.72, c0, c1, False)
        part(name + "T", -L * 0.7, -L, c1, tip, True)
    else:
        part(name, 0, -L, c0, c1, True)


# plastron
for r, (z, n, y, rad) in enumerate(((108, 4, -94, 94), (146, 5, -110, 110), (186, 4, -120, 116), (226, 5, -120, 116))):
    for i in range(n):
        a = (i - (n - 1) / 2) * (150 / n)
        t = math.radians(a)
        feather(f"Chest{r}{i}", (math.sin(t) * rad, -math.cos(t) * -y, z), a, 14, 68, 70, "night", "indigo" if r > 1 else "night_lt", "Torso_Grp")

# dos et queue : écus de plus en plus longs, bouts violets
ROWS = ((272, 104, 5, 112, 58), (238, 128, 5, 120, 62), (202, 152, 6, 122, 66), (166, 176, 5, 114, 70), (128, 200, 5, 98, 74), (98, 222, 4, 76, 74), (74, 240, 3, 48, 72))
for r, (z, y, n, w, L) in enumerate(ROWS):
    for i in range(n):
        u = (i - (n - 1) / 2) / (n / 2)
        low = r >= 4
        feather(f"Back{r}{i}", (u * w, y - u * u * 70, z - abs(u) * 6), 180 - u * 42, 34, L, 2.25 * w / n, "night", "indigo", "Tail_Grp" if r > 2 else "Torso_Grp",
                tip="purple" if low else None)
for i, t in enumerate(np.linspace(0, 1, 5)):  # masse sous les plumes du dos
    cube(f"BackCore{i}", (0, 78 + t * 112, 214 - t * 142), (180 - t * 110, 70 - t * 36, 80), "night_dk", "Torso_Grp" if i < 3 else "Tail_Grp", rot=(34, 0, 0))

# ailes
W = "Wing{s}_Grp"
mk.hull("Arm", [(112, -78, 200), (112, 60, 200), (112, -50, 246), (112, 50, 250), (134, -60, 200), (134, 50, 196), (130, -40, 238), (130, 40, 240), (124, 0, 130), (112, 60, 120)],
        "night_dk", W, col_top="night_lt", sym=True)
for i in range(8):
    feather(f"Prim{i}", (125 + (i % 2) * 11, -48 + i * 17, 186), 90, -3, 128 + i * 18, 34, "night_dk", "indigo" if i % 2 else "night_lt", W, beta=30 + i * 2.8, tip="purple", sym=True)
for i in range(7):
    feather(f"Sec{i}", (140 + (i % 2) * 8, -62 + i * 21, 212), 90, 1, 82 + i * 11, 37, "night_dk", "indigo" if i % 2 else "3d3570", W, beta=28 + i * 3, sym=True)
for i in range(6):
    feather(f"Cov{i}", (152 + (i % 2) * 7, -62 + i * 23, 240), 90, 4, 58 + i * 5, 39, "night", "indigo" if i % 2 else "3d3570", W, beta=24 + i * 3, sym=True)

# pattes
for s, sx in (("L", 1), ("R", -1)):
    g = f"Leg{s}_Grp"
    cube(f"Shank{s}", (52 * sx, 0, 40), (46, 42, 44), "night_dk", g)
    cube(f"Foot{s}", (52 * sx, -6, 16), (52, 70, 24), "ink", g)
    for t in (-1, 0, 1):
        cube(f"Toe{s}{t}", ((52 + t * 20) * sx, -44, 14), (17, 34, 28), "night", g, ch=4)

# tête : bloc bas large, calotte en retrait
G = "Head_Grp"


def head(X, Y, Z):
    ax = np.abs(X)
    low = (ax < 120) & (Y > -108) & (Y < 100) & (Z < 362) & ~((ax > 108) & ((Y < -96) | (Y > 88) | (Z > 350) | (Z < 262)))
    mid = (ax < 108) & (Y > -96) & (Y < 88) & (Z < 398)
    top = (ax < 90) & (Y > -84) & (Y < 72) & (Z < 416)
    return low | mid | top


mk.vgrid("Skull", G, C, (-120, -108, 242), (120, 108, 422), head, dark)


def disc(x, z):
    """Masque facial : indigo, contour en marches."""
    ax = abs(x)
    if z < 254 and ax > 78 or z < 266 and ax > 96 or z > 352 and ax > 98:
        return None
    r = noise(x // 14, z // 14, 6)
    if z > 330 and ax < 40 or z < 262:
        return "night_dk" if r < 0.6 else "night"
    return pick(r, "night_lt", "indigo", "night_lt", "night")


mk.face_panel("Disc", G, -112, 112, 244, 370, -109, [], disc, 7)


def coin(name, x, z, r, y, th, glow=None, col="ink", sides=20, sz=1.0):
    pts = [(x + math.cos(a) * r, yy, z + math.sin(a) * r * sz) for a in (i / sides * math.tau for i in range(sides)) for yy in (y, y - th)]
    mk.hull(name, pts, col, G, glow=glow, sym=False)


for s, sx in (("L", 1), ("R", -1)):
    x = 52 * sx
    coin(f"EyeRim{s}", x, 316, 35, -108, 7, col="ink")
    coin(f"Iris{s}", x, 316, 30, -112, 6, glow="iris")
    coin(f"IrisLow{s}", x, 308, 20, -114, 6, glow="iris_lt")
    coin(f"Pupil{s}", x, 320, 19, -116, 6, glow="pupil")
    coin(f"Shine{s}", x - 2, 328, 8, -119, 6, glow="white", sides=12)
# sourcils en flamme : fins au centre, larges, puis cornes couchées vers l'arrière
mk.tube("Brow", [(17, -118, 330), (26, -119, 350), (52, -119, 366), (82, -116, 382), (94, -104, 402), (86, -92, 418), (74, -82, 430)], [2, 7, 8, 10, 10, 7, 1.5],
        "purple", G, sides=6, sub=4, glow="brow", smooth=False, sym=True)
mk.tube("Beak", [(0, -104, 326), (0, -126, 312), (0, -140, 290), (0, -140, 268), (0, -130, 248)], [10, 17, 17, 11, 2], "beak", G, sides=6, sub=2, col2="ink", smooth=False)
# aigrettes en marches
for i, (x, y, z, w) in enumerate(((94, -48, 402, (46, 46, 40)), (108, -40, 420, (40, 38, 32)), (116, -32, 436, (32, 30, 28)), (120, -26, 450, (28, 24, 24)), (124, -20, 462, (20, 20, 14)),
                                  (84, -20, 414, (30, 30, 30)), (100, -8, 428, (22, 26, 34)))):
    cube(f"Tuft{i}", (x, y, z), w, "night_dk" if i % 2 else "night", G, sym=True)
for i in range(9):  # joues et nuque étagées
    cube(f"Side{i}", (118, -64 + (i % 5) * 34, 266 + (i % 3) * 30), (10, 38, 34), pick(noise(i, 5), "night", "night_dk", "night_lt"), G, sym=True)

# anneau d'étoiles
G = "Halo_Grp"
HZ, R = 236, 172


def ring(a, r=R):
    return math.sin(a) * r, -math.cos(a) * r


def star(name, a, s):
    x, y = ring(a, R + 3)
    d = math.degrees(a)
    cube(name + "V", (x, y, HZ), (s * 0.3, s * 0.3, s), "star", G, ch=0, rot=(0, 0, d), glow="star")
    cube(name + "H", (x, y, HZ), (s, s * 0.3, s * 0.3), "star", G, ch=0, rot=(0, 0, d), glow="star")


for i, (d, s) in enumerate(((0, 36), (38, 28), (-38, 18), (90, 24), (-90, 24), (180, 34), (140, 18), (-140, 18))):
    star(f"Star{i}", math.radians(d), s)
for i in range(110):
    a = rnd.uniform(0, math.tau)
    x, y = ring(a, R + rnd.gauss(0, 7))
    s = rnd.choice((4, 5, 6, 8))
    cube(f"Spark{i}", (x, y, HZ + rnd.gauss(0, 6)), s, "spark", G, ch=0, glow=rnd.choice(("spark", "star", "mist")))
for i, (d, z, r) in enumerate(((78, 34, 176), (104, 12, 182), (-82, 30, 178), (-104, -8, 184), (150, 40, 150), (-160, 24, 150), (60, -14, 186))):
    x, y = ring(math.radians(d), r)
    cube(f"Bit{i}", (x, y, HZ + z), 12, "purple", G, ch=0)
# pixels qui se détachent des plumes
for i, (x, y, z, s) in enumerate(((60, 296, 84, 16), (30, 330, 44, 14), (-40, 318, 60, 14), (10, 340, 30, 15), (-70, 280, 96, 12), (110, 270, 70, 14), (-110, 276, 56, 14))):
    cube(f"Ash{i}", (x, y, z), s, "purple", "Tail_Grp", ch=0)
vk.ground()
finish("nocturnin")
