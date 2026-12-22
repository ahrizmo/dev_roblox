"""Spore-Fox (Peu commun) : renard roux en voxels, collier de mousse et de champignons, queue-champignon géante.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_spore_fox.py -- --out assets\\monsters\\spore_fox [--norender] [--noanim]
Coordonnées en pixels de la planche agrandie 2 fois (mesh_kit) ; exporté en maillages par export_monster_mesh.py.
Animations (48 images chacune) : Move (trot, queue qui balance), Idle (oreilles à l'affût, queue lente), Hook (tire en
arrière puis cède), Attack (volte et nuage de spores de la queue).
"""

import math
import os
import random
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
from mathutils import Vector  # noqa: E402
from voxel_kit import k, km  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/spore_fox")

HEX = {
    "fur": "c4602a", "fur_lt": "dc7c3a", "fur_dk": "9c4522", "brown": "5c2c24", "brown_dk": "43201d",
    "cream": "d9c9b2", "cream_dk": "b3a28c", "ink": "241a1c",
    "moss": "5b7c2a", "moss_lt": "86a53a", "moss_dk": "3d5a22", "stem": "b3a594", "stem_dk": "8a7c6e",
    "cap": "4a3796", "cap_dk": "36297a", "cap_lt": "8a5fd0", "cap_ed": "a57ae0", "teal": "4fc4ac",
    "spot": "e9e2ae", "claw": "5cc7c4", "bell": "7a62d8", "bell_lt": "a48cf0",
}
GLOW = {
    "eye": ("ffc21e", 1.7), "eye_hot": ("fff3a6", 2.2), "mote": ("7ff0d0", 2.0), "stalk": ("58d8ff", 2.2),
    "fx_spore": ("b9a0ff", 1.6),
}
mk.setup("SporeFox", HEX, GLOW, px_height=520, height=2.9, texel=0.06, seed=23)
rnd = random.Random(12)

mk.group("Torso_Grp", (0, 0, 180))
mk.group("Head_Grp", (0, -110, 250))
mk.group("Tail_Grp", (0, 160, 170))
mk.group("LegFL_Grp", (60, -70, 160))
mk.group("LegFR_Grp", (-60, -70, 160))
mk.group("LegBL_Grp", (62, 120, 170))
mk.group("LegBR_Grp", (-62, 120, 170))
C = 13


def noise(*q):
    return random.Random(hash(tuple(round(v) for v in q))).random()


def pick(r, *cs):
    return cs[min(len(cs) - 1, int(r * len(cs)))]


def fur(r, dark=0.08, light=0.08):
    """Roux presque uni, comme sur la planche : quelques cubes plus sombres ou plus clairs."""
    return "fur_dk" if r < dark else "fur_lt" if r > 1 - light else "fur"


# ---------------- CORPS ----------------
def body_fill(X, Y, Z):
    top = np.interp(Y, [-140, -100, -40, 60, 150, 180], [236, 252, 240, 226, 224, 190])
    low = np.interp(Y, [-140, -110, -50, 30, 120, 180], [150, 104, 92, 126, 132, 150])
    half = np.interp(Y, [-140, -100, 0, 100, 180], [54, 80, 74, 70, 52])
    zc, hz = (top + low) / 2, (top - low) / 2
    return (np.abs(Z - zc) < hz) & (np.abs(X) < half) & ((np.abs(X) / half) ** 3 + (np.abs(Z - zc) / hz) ** 3 < 1.45)


def body_color(x, y, z, n):
    r = noise(x, y, z, *n)
    if y < -100 and z < 215 and abs(x) < 64 or z < np.interp(y, [-100, 0, 130], [150, 152, 140]) + 14 * noise(y // 26, 5):
        return pick(r, "cream", "cream", "cream_dk")
    if noise(x // 26, y // 26, z // 26) > 0.9 and r > 0.35:
        return pick(r, "moss", "moss_dk", "moss_lt")
    return fur(r, 0.25 if z < 175 else 0.05)


mk.vgrid("Body", "Torso_Grp", C, (-78, -143, 78), (78, 182, 260), body_fill, body_color)


# ---------------- PATTES ----------------
def leg_color(x, y, z, n):
    r = noise(x, y, z, *n)
    if noise(x // 20, y // 20, z // 26, 7) > 0.89 and z < 160:
        return pick(r, "moss", "moss_lt", "moss_dk")
    lim = 74 + 22 * noise(x // 13, y // 13, 2)
    if z < 36:
        return "brown" if r < 0.8 else "brown_dk"
    if z < lim:
        return "brown" if r < 0.85 else "fur_dk"
    return fur(r) if z > lim + 26 else fur(r, 0.7, 0)


for key, sx in (("L", 1), ("R", -1)):
    x0 = 60 * sx
    front = mk.boxes((x0 - 34, x0 + 34, -112, -32, 104, 208), (x0 - 32, x0 + 32, -104, -40, 26, 110), (x0 - 38, x0 + 38, -126, -34, 0, 32))
    mk.vgrid(f"LegF{key}", f"LegF{key}_Grp", C, (x0 - 39, -130, 0), (x0 + 39, -26, 208), front, leg_color)
    back = mk.boxes((x0 - 34, x0 + 34, 62, 170, 122, 206), (x0 - 34, x0 + 34, 84, 182, 96, 128), (x0 - 30, x0 + 30, 122, 188, 26, 100),
                    (x0 - 36, x0 + 36, 88, 190, 0, 34))
    mk.vgrid(f"LegB{key}", f"LegB{key}_Grp", C, (x0 - 39, 58, 0), (x0 + 39, 201, 208), back, leg_color)
    for t in (-1, 0, 1):
        mk.cbox(f"ClawF{key}{t}", (x0 + t * 22, -131, 10), (11, 12, 20), "claw", f"LegF{key}_Grp", ch=0)
        mk.cbox(f"ClawB{key}{t}", (x0 + t * 22, 84, 10), (11, 12, 20), "claw", f"LegB{key}_Grp", ch=0)
    for i, (y, z) in enumerate(((-30, 20), (-24, 34), (-34, 44), (196, 22), (190, 40), (180, 60))):
        mk.cbox(f"Tuft{key}{i}", (x0 + 30 * sx, y, z), (13, 13, 16), "moss_lt" if i % 2 else "moss", f"LegF{key}_Grp" if i < 3 else f"LegB{key}_Grp", ch=0)

# ---------------- TÊTE ----------------
G = "Head_Grp"


def head_fill(X, Y, Z):
    ax = np.abs(X)
    skull = (ax < 98) & (Y > -196) & (Y < -76) & (Z > 254) & (Z < 366) & ~((ax > 84) & (Z > 340)) & ~((Y < -183) & (ax > 84))
    top = (ax < 78) & (Y > -183) & (Y < -90) & (Z >= 366) & (Z < 379) | (ax < 52) & (Y > -170) & (Y < -104) & (Z >= 379) & (Z < 392)
    cheek = (ax < 124) & (Y > -183) & (Y < -92) & (Z > 254) & (Z < 306) & ~((ax > 111) & ((Z < 267) | (Z > 293)))
    chin = (ax < 72) & (Y > -190) & (Y < -100) & (Z > 228) & (Z < 254) & ~((ax > 46) & (Z < 241))
    snout = (ax < 39) & (Y > -274) & (Y <= -190) & (Z > 241) & (Z < np.where(Y < -235, 280, 293)) & ~((ax > 26) & (Z > 280))
    muzzle = (ax < 65) & (Y > -222) & (Y <= -183) & (Z > 228) & (Z < 280) & ~((ax > 52) & (Z < 241))
    return skull | top | cheek | chin | snout | muzzle


def head_color(x, y, z, n):
    r = noise(x, y, z, *n)
    ax = abs(x)
    if y < -196:  # museau
        if z > 267 and ax < 39 and (n[2] or z > 280 or ax < 13):
            return "fur_lt" if r < 0.85 else "fur"
        return "cream" if z > 241 else "cream_dk"
    if z < 254 + 13 * (ax > 60) + 26 * (ax > 98):
        return "cream" if r < 0.85 else "cream_dk"
    if y < -180 and 341 < z < 354 and 33 < ax < 53:
        return "cream"
    if z < 280 and (ax > 98 or y < -170):
        return "cream" if r < 0.85 else "cream_dk"
    if z > 350 and noise(x // 13, y // 13, 4) > 0.78:
        return pick(r, "moss", "moss_lt")
    if z > 340:
        return "fur_lt" if r < 0.85 else "fur"
    return fur(r)


mk.vgrid("Skull", G, C, (-124.5, -274, 228), (124.5, -66, 397), head_fill, head_color)
mk.cbox("Nose", (0, -276, 276), (39, 22, 26), "ink", G, ch=0)
mk.cbox("NoseLow", (0, -276, 257), (14, 10, 14), "ink", G, ch=0)
mk.cbox("Mouth", (0, -262, 246), (52, 26, 6), "cream_dk", G, ch=0)
mk.cbox("EyeRim", (56, -197, 309), (48, 6, 44), "brown_dk", G, ch=0, sym=True)
mk.cbox("EyeRimB", (62, -196, 283), (40, 6, 12), "brown_dk", G, ch=0, sym=True)
mk.cbox("Eye", (54, -201, 306), (26, 6, 26), "eye", G, ch=0, sym=True, glow="eye")
mk.cbox("EyeHot", (48, -205, 311), (13, 3, 14), "eye_hot", G, ch=0, sym=True, glow="eye_hot")
mk.cbox("BrowBar", (56, -200, 335), (58, 8, 8), "fur_dk", G, ch=0, sym=True)


# oreilles
def ear_fill(X, Y, Z):
    lo = np.interp(Z, [350, 420, 470, 500], [44, 56, 74, 84])
    hi = np.interp(Z, [350, 390, 460, 500], [106, 114, 114, 108])
    th = np.interp(Z, [350, 440, 500], [-96, -106, -118])
    return (X > lo) & (X < hi) & (Y > -148) & (Y < th)


def ear_color(x, y, z, n):
    r = noise(x, y, z, *n)
    if n[1] < 0:
        c = 80 + (z - 400) * 0.12
        if abs(x - c) < 14 + 8 * noise(z // 13, 3) and z < 466:
            return pick(r, "cream", "cream", "cream_dk")
        return "brown" if r < 0.85 else "fur_dk"
    if z > 440:
        return pick(r, "brown", "brown_dk")
    return ("fur_dk" if r < 0.85 else "fur") if z < 420 else ("brown" if r < 0.5 else "fur_dk")


mk.vgrid("Ear", G, C, (40, -148, 346), (118, -83, 502), ear_fill, ear_color, sym=True)
for i, (x, y, z, s) in enumerate(((102, -132, 500, 18), (114, -132, 486, 20), (126, -132, 474, 16), (104, -118, 484, 18), (116, -146, 468, 14),
                                  (100, -146, 512, 13))):
    mk.cbox(f"EarTeal{i}", (x, y, z), (s, s, s), "teal" if i % 2 else "61d6bb", G, ch=0, sym=True)
# touffe de mousse entre les oreilles
for i in range(34):
    t = rnd.random()
    x, y = rnd.gauss(0, 24) * (1 - 0.3 * t), -168 + t * 80
    z = 388 + rnd.uniform(-6, 34) * (1 - abs(x) / 70)
    mk.cbox(f"HeadMoss{i}", (x, y, z), (14, 14, 18), pick(rnd.random(), "moss", "moss_lt", "moss_dk", "moss_lt"), G, ch=0, rot=(0, 0, 0))
for i, (x, z) in enumerate(((-6, 372), (6, 360), (-6, 348), (-18, 366), (18, 372), (30, 380), (-32, 380))):
    mk.cbox(f"FrontMoss{i}", (x, -194, z), (13, 8, 13), "moss_lt" if i % 2 else "moss", G, ch=0)

# ---------------- COLLIER ET DOS DE MOUSSE ----------------
G = "Torso_Grp"


def sprig(name, p, out, g, s=13):
    """Brin de mousse en trois cubes qui part vers l'extérieur."""
    o = Vector(out).normalized()
    side = o.cross(Vector((0, 0, 1)))
    side = side.normalized() if side.length > 0.1 else Vector((1, 0, 0))
    c = pick(rnd.random(), "moss", "moss_lt", "moss_dk", "moss")
    for q, d in enumerate((o * 0, o * s * 0.95 + side * s * rnd.choice((-0.6, 0, 0.6)), o * s * 1.7 + Vector((0, 0, s * rnd.choice((-0.6, 0.6)))))):
        mk.cbox(f"{name}_{q}", tuple(Vector(p) + d), (s, s, s), c if q < 2 else "moss_lt", g, ch=0)


COLLAR = []
for i in range(46):
    a = i / 46 * math.tau
    x, up = math.sin(a), math.cos(a)
    y = -112 + up * 42  # plus bas devant, plus haut derrière
    z = 204 + up * 62
    p = (x * 92, y + rnd.uniform(-8, 8), z + rnd.uniform(-10, 10))
    sprig(f"Collar{i}", p, (x, -0.5 if up < 0 else 0.4, up * 0.5 - 0.35), G, 15)
    sprig(f"CollarB{i}", (p[0] * 0.86, p[1] + 14, p[2] - 16), (x, -0.5 if up < 0 else 0.5, -0.4), G, 14)
for i in range(44):
    y = -90 + i * 5.6
    x = rnd.gauss(0, 32)
    z = np.interp(y, [-100, -40, 60, 150], [250, 238, 224, 222]) + 5
    sprig(f"Back{i}", (max(-70, min(70, x)), y, z - max(0, abs(x) - 50) * 0.6), (x * 0.02, rnd.uniform(-1, 1), 0.9), G, 13)


def mush(name, p, s, g):
    """Petit champignon-clochette : chapeau en deux marches, pied lumineux."""
    x, y, z = p
    mk.cbox(name + "A", (x, y, z), (s, s, s * 0.42), "bell", g, ch=0, col_top="bell_lt")
    mk.cbox(name + "B", (x, y, z + s * 0.34), (s * 0.68, s * 0.68, s * 0.34), "bell_lt", g, ch=0)
    mk.cbox(name + "C", (x, y, z - s * 0.26), (s * 0.8, s * 0.8, s * 0.14), "7fc8f4", g, ch=0)
    mk.cbox(name + "S", (x, y, z - s * 0.6), (s * 0.24, s * 0.24, s * 0.6), "stalk", g, ch=0, glow="stalk")


for i, (x, y, z) in enumerate(((-66, -172, 196), (-36, -180, 172), (70, -172, 196), (114, -140, 238), (-114, -140, 238), (124, -106, 270),
                               (-124, -106, 270), (118, -66, 300), (-118, -66, 300))):
    mush(f"Bell{i}", (x, y, z), 38, G)

# ---------------- QUEUE-CHAMPIGNON ----------------
G = "Tail_Grp"
TY = 206  # axe du champignon


def stem_fill(X, Y, Z):
    cy = np.interp(Z, [120, 160, 220, 300], [214, 200, 198, TY])
    rx = np.interp(Z, [120, 150, 190, 250, 300], [18, 44, 66, 62, 54])
    ry = np.interp(Z, [120, 150, 190, 250, 300], [22, 56, 74, 66, 56])
    return (np.abs(X) / rx) ** 2.4 + (np.abs(Y - cy) / ry) ** 2.4 < 1


def stem_color(x, y, z, n):
    r = noise(x, y, z, *n)
    if noise(x // 26, y // 26, z // 20, 3) > 0.5 and r > 0.25 and (n[1] <= 0 or abs(x) > 26):
        return pick(r, "moss_dk", "moss", "moss", "moss_lt")
    if r > 0.93:
        return "brown"
    return "stem" if r < 0.75 else "stem_dk"


mk.vgrid("Stem", G, C, (-72, 122, 116), (72, 291, 312), stem_fill, stem_color)
for i in range(30):
    a = rnd.uniform(0.15, 2.99) if i % 3 else rnd.uniform(0, math.tau)
    z = rnd.uniform(150, 290)
    sprig(f"StemMoss{i}", (math.cos(a) * 62, 202 + math.sin(a) * 66, z), (math.cos(a), math.sin(a), 0.2), G, 13)
for i, (x, y, z) in enumerate(((0, 226, 122), (-20, 240, 130), (24, 214, 126), (6, 262, 140), (-34, 210, 138), (30, 250, 142))):
    mk.cbox(f"Root{i}", (x, y, z - 8), (12, 12, 34), "stem_dk" if i % 2 else "brown", G, ch=0)

CAP = ((292, 118), (305, 138), (331, 152), (357, 146), (370, 122), (396, 104), (422, 86), (448, 66), (474, 52), (500, 32), (520, 26))


def cap_fill(X, Y, Z):
    r = np.interp(Z, [c[0] for c in CAP], [c[1] for c in CAP])
    dx, dy = np.abs(X), np.abs(Y - TY)
    lobes = 1 + 0.05 * np.sin(np.arctan2(Y - TY, X) * 6) * (Z < 366)
    return ((dx / (r * lobes)) ** 2.7 + (dy / (r * lobes * 0.98)) ** 2.7 < 1) & ~((Z < 305) & (np.maximum(dx, dy) < 50))


def cap_color(x, y, z, n):
    r = noise(x, y, z, *n)
    s = noise((x + 156) // 26, (y - 50) // 26, (z - 292) // 26, 11)
    if z < 305 or n[2] < 0:
        return pick(r, "cream_dk", "cream", "cream_dk")
    if z < 318:
        return pick(r, "cream", "cap_ed", "cream_dk", "cap_ed")
    if s > 0.93:
        return "spot" if noise(x // 26, z // 26, 5) > 0.35 else "61d6bb"
    if r > 0.985:
        return "mote"
    if z < 344:
        return "cap_lt" if r < 0.75 else "cap_ed"
    if z < 370:
        return pick(r, "cap", "cap_lt", "6a4cb4")
    if z < 383:
        return pick(r, "cap_dk", "cap")
    if z > 480:
        return pick(r, "6a4cb4", "7a56c0")
    return "cap" if r < 0.6 else "3f3b9c" if r < 0.85 else "cap_dk"


mk.vgrid("Cap", G, C, (-156, TY - 156, 292), (156, TY + 156, 526), cap_fill, cap_color)
mk.cbox("CapLight", (0, TY, 296), (40, 40, 10), "mote", G, ch=0, glow="mote")

vk.ground()

# =================================================================== ANIMATIONS
root = vk.S["root"]
LEGS = {"LegFL_Grp": 0.0, "LegBR_Grp": 0.05, "LegFR_Grp": 0.5, "LegBL_Grp": 0.55}
spores = vk.fx_burst("FX_Spores", (0, 1.1, 2.4), 24, 0.08, "fx_spore", radius=1.0, spread_z=0.6, seed=4)
for f in range(0, 47, 2):
    for g, ph in LEGS.items():
        k(g, "Move", f, rot=(30 * math.sin(math.tau * (f / 23.5 + ph)), 0, 0))
    k("Torso_Grp", "Move", f, loc=(0, 0, 0.06 * abs(math.sin(math.tau * f / 23.5))))
    k("Tail_Grp", "Move", f, rot=(4 * math.sin(math.tau * f / 23.5), 0, 8 * math.sin(math.tau * f / 47)))
    k("Head_Grp", "Move", f, rot=(4 * math.sin(math.tau * f / 23.5 + 1), 0, 0))
for f, a, b in ((0, 0, 0), (8, 24, 0), (18, 24, 4), (26, -22, 0), (36, -22, 5), (47, 0, 0)):
    k("Head_Grp", "Idle", f, rot=(b, 0, a))
for f, a in ((0, 0), (12, 10), (24, 0), (36, -10), (47, 0)):
    k("Tail_Grp", "Idle", f, rot=(0, a, a * 0.6))
for f, y, p in ((0, 0, 0), (5, 0.2, -10), (12, 0.05, -12), (18, 0.18, -9), (26, -0.1, -12), (32, -0.6, 10), (38, -0.9, -6), (47, 0, 0)):
    k(root, "Hook", f, loc=(0, y, 0), rot=(p, 0, 0))
for f, a in ((0, 0), (5, -28), (28, -30), (34, 24), (40, -16), (47, 0)):
    for g in ("LegFL_Grp", "LegFR_Grp"):
        k(g, "Hook", f, rot=(a, 0, 0))
for f in range(4, 30, 3):
    k("Tail_Grp", "Hook", f, rot=(0, 0, 8 if (f // 3) % 2 else -8))
for f, r, z in ((0, 0, 0), (6, -25, 0), (16, 180, 0.2), (26, 180, 0), (36, 360, 0.15), (47, 360, 0)):
    k(root, "Attack", f, loc=(0, 0, z), rot=(0, 0, r))
for f, a, s in ((0, 0, 1), (12, 18, 0.92), (17, -26, 1.18), (24, 0, 1)):
    k("Tail_Grp", "Attack", f, rot=(a, 0, 0), scl=s)
for f, s in ((0, 2.2), (12, 2.2), (17, 9), (28, 2.2)):
    km("stalk", "Attack", f, s)
vk.fx_pop(spores, "Attack", 16, 38, grow=2.4, rise=(0, -0.6, 0.6), spin=(0, 0, 50))

mk.done(OUT, "spore_fox.blend", RENDER, ANIM)
