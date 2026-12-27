"""Solarion (familier Divin) : lion solaire, crinière en plumes étagées, ailes irisées, auréole et soleil au bout de la queue.

  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\pets\\build_solarion.py -- --out assets\\pets\\solarion
"""

import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Matrix, Vector  # noqa: E402
from pet_kit import cube, finish, mk, noise, pick, vk  # noqa: E402

HEX = {
    "cream": "e6d8c0", "cream_lt": "f1e6d3", "cream_dk": "cdbca2", "face": "f3e8dc", "blush": "ecd2c6",
    "gold": "eeb03a", "gold_lt": "f6c654", "gold_dk": "d99329", "amber": "df8f2c", "orange": "cf6f28", "rust": "b4561f",
    "ink": "2a1712", "nose": "54282a", "in_ear": "8a4f42", "claw": "e3a92f", "warm": "fff1cf", "warm_dk": "ffdc9a",
}
GLOW = {"eye": ("ffd257", 0.9), "eye_wh": ("fff6d0", 1.0), "halo": ("f7b52c", 0.6), "spark": ("fff0a8", 1.0),
        "rim": ("fff6ea", 0.7), "sun": ("f5ab25", 0.5), "sun_lt": ("ffd65a", 0.7), "core": ("fff8d2", 1.2)}
mk.setup("Solarion", HEX, GLOW, px_height=548, height=2.75, texel=0.05, seed=5)
mk.group("Torso_Grp", (0, 0, 190))
mk.group("Head_Grp", (0, -90, 270))
mk.group("Halo_Grp", (0, -105, 508))
mk.group("Tail_Grp", (0, 160, 198))
SUN = (0, 330, 184)
mk.group("Sun_Grp", SUN)
for s, sx in (("L", 1), ("R", -1)):
    mk.group(f"LegF{s}_Grp", (55 * sx, -76, 185))
    mk.group(f"LegB{s}_Grp", (55 * sx, 145, 185))
    mk.group(f"Angel{s}_Grp", (62 * sx, 38, 240))
C = 8


def fur(x, y, z, n):
    r = noise(x // 24, y // 24, z // 24, 4)
    if n[2] < 0:
        return "cream_dk"
    return mk.mix("cream", "cream_lt", 0.4) if r > 0.8 else mk.mix("cream", "cream_dk", 0.18) if r < 0.2 else "cream"


# ------------------------------------------------------------------ corps et pattes
mk.vgrid("Barrel", "Torso_Grp", C, (-64, -128, 104), (64, 176, 240), mk.boxes(
    (-60, 60, -124, 40, 112, 236), (-64, 64, -110, 30, 128, 228), (-56, 56, 40, 80, 128, 228), (-56, 56, 72, 172, 144, 220),
    (-48, 48, -100, 20, 104, 120)), fur)


def leg_f(X, Y, Z):
    ax = np.abs(X - 55)
    shank = (Y > -106) & (Y < -50) & (Z < 176) & (ax < 28)
    shoulder = (Y > -116) & (Y < -30 - np.floor(np.clip(150 - Z, 0, 60) / 16) * 8) & (Z > 88) & (Z < 212) & (ax < 32)
    return shank | shoulder | ((Y > -146) & (Y < -50) & (Z < 38) & (ax < 36))


def leg_b(X, Y, Z):
    ax = np.abs(X - 55)
    step = np.floor(np.clip(150 - Z, 0, 80) / 12) * 9
    thigh = (Y > 76 + step) & (Y < 180 + np.clip(step - 30, 0, 24)) & (Z > 60) & (Z < 212) & (ax < 32)
    return thigh | ((Y > 150) & (Y < 206) & (Z < 80) & (ax < 28)) | ((Y > 108) & (Y < 204) & (Z < 36) & (ax < 36))


mk.vgrid("LegFront", "LegF{s}_Grp", C, (15, -152, 0), (95, -24, 216), leg_f, fur, sym=True)
mk.vgrid("LegBack", "LegB{s}_Grp", C, (15, 72, 0), (95, 216, 216), leg_b, fur, sym=True)
for g, y in (("LegF{s}_Grp", -152.6), ("LegB{s}_Grp", 103.4)):
    for i, x in enumerate((36, 56, 76)):
        cube(f"Claw{int(y)}{i}", (x + 1, y, 16), (10, 4, 22), "claw", g, ch=0, sym=True)
        cube(f"ClawT{int(y)}{i}", (x + 1, y + 6, 36.6), (10, 12, 3), "claw", g, ch=0, sym=True)
# taches dorées des épaules et des cuisses
for i, (y, z) in enumerate(((-80, 120), (-64, 110), (-78, 96), (-54, 120), (-68, 134), (-54, 146), (-42, 134), (-42, 162), (-30, 172))):
    cube(f"DotF{i}", (87.4, y, z), (3, 10, 10), "claw", "LegF{s}_Grp" if z < 165 else "LegF{s}_Grp", ch=0, sym=True)
for i, (y, z) in enumerate(((158, 138), (168, 124), (176, 112), (184, 100), (194, 92), (176, 134), (186, 86))):
    cube(f"DotB{i}", (87.4, y, z), (3, 10, 10), "claw", "LegB{s}_Grp", ch=0, sym=True)

# ------------------------------------------------------------------ tête
G = "Head_Grp"


def head(X, Y, Z):
    ax = np.abs(X)
    return ((ax < 72) & (Y > -216) & (Y < -110) & (Z > 256) & (Z < 372)) | ((ax < 56) & (Y > -208) & (Y < -110) & (Z > 248) & (Z < 388))


def face(x, y, z, n):
    if n[1] < 0 and z > 340 and abs(x) < 26:
        return "gold_lt" if noise(x // 8, z // 8, 2) > 0.5 else "gold"
    if n[1] < 0 and abs(x) < 26 and z > 300:
        return "blush" if z < 322 else "face"
    return "face"


mk.vgrid("Skull", G, C, (-72, -216, 248), (72, -104, 392), head, face)
mk.vgrid("Muzzle", G, C, (-48, -256, 248), (48, -208, 304), mk.boxes((-44, 44, -248, -208, 248, 296), (-24, 24, -256, -208, 256, 304)), lambda x, y, z, n: "face")
mk.vgrid("Chin", G, C, (-32, -244, 226), (32, -204, 250), lambda X, Y, Z: X < 99, lambda x, y, z, n: "cream_lt")
for i, (x, y, z, w, d, h, c) in enumerate(((0, -258, 299, 44, 16, 18, "nose"), (0, -258, 285, 26, 14, 14, "nose"), (0, -257, 272, 12, 10, 16, "ink"))):
    cube(f"Nose{i}", (x, y, z), (w, d, h), c, G, ch=0)
cube("MouthLine", (0, -254, 262), (44, 8, 5), "ink", G, ch=0)
cube("MouthEnd", (24, -250, 256), (12, 8, 12), "ink", G, ch=0, sym=True)
Y = -217
for i, (x, z, w, h, c) in enumerate(((47, 338, 42, 10, "ink"), (62, 328, 10, 14, "in_ear"), (44, 310, 18, 8, "ink"), (29, 326, 6, 18, "ink"))):
    cube(f"Lid{i}", (x, Y, z), (w, 6, h), c, G, ch=0, sym=True)
cube("Iris", (45, Y - 0.5, 323), (26, 6, 20), "ink", G, ch=0, sym=True, glow="eye")
cube("Shine", (42, Y - 1.5, 324), (14, 6, 13), "ink", G, ch=0, sym=True, glow="eye_wh")
# oreilles
mk.vgrid("Ear", G, C, (48, -176, 364), (104, -144, 412), mk.boxes((48, 104, -176, -144, 364, 404), (56, 96, -176, -144, 364, 412)), lambda x, y, z, n: "face", sym=True)
cube("EarIn", (76, -177, 386), (32, 5, 28), "in_ear", G, ch=0, sym=True)


# ------------------------------------------------------------------ crinière : plumes-écus à pointe en marches
def euler(d, n):
    """Rotation (degrés) qui amène -Z local sur d et -Y local sur la normale n."""
    z = -Vector(d).normalized()
    y = -Vector(n)
    y = (y - z * y.dot(z)).normalized()
    return tuple(math.degrees(a) for a in Matrix((y.cross(z), y, z)).transposed().to_euler())


def plume(name, p, d, n, L, w, pal, grp, sym=False, th=16):
    """Écu voxel : large au départ, pointe en escalier ; dégradé pal[0] (racine) -> pal[1] (pointe)."""
    c = 7
    h = max(2, round(w / 2 / c)) * c
    nz = max(4, round(L / c))

    def fill(X, Y, Z):
        t = (-Z / c).astype(int)  # rang depuis la racine
        width = np.minimum(h, np.maximum(0, nz - t - 1) * c * 0.8 + c)
        thick = np.where((np.abs(X) > width - c) | (t >= nz - 2), Y > -th / 2 + c * 0.9, True)
        return (np.abs(X) < width) & thick

    def col(x, y, z, nn):
        k = -z / L
        base = mk.mix(pal[0], pal[1], min(1, k * 1.1))
        return mk.shade(base, 0.9 if nn[1] > 0 else 1.0 if nn[1] < 0 else 0.8)  # tranches plus sombres : chaque mèche se détache

    mk.vgrid(name, grp, c, (-h, -th / 2, -nz * c), (h, th / 2, 0), fill, col, at=p, rot=euler(d, n), sym=sym, jitter=0.03)


mk.vgrid("ManeCore", G, 12, (-108, -168, 200), (108, 12, 432),
         lambda X, Y, Z: (np.abs(X) / 92) ** 2.6 + (np.abs(Y + 90) / 82) ** 2.6 + (np.abs(Z - 318) / 104) ** 2.6 < 1,
         lambda x, y, z, n: mk.mix("orange", "rust", 0.5 if noise(x // 24, y // 24, z // 24, 1) > 0.5 else 0.1))

PALS = {"A": ("gold_lt", "gold"), "B": ("gold", "amber"), "C": ("amber", "orange"), "D": ("orange", "rust")}
#        rang, y, rayon, part vers l'arrière, longueur, largeur, angles depuis le haut
RINGS = (("A", -160, 78, 0.35, 80, 74, (62, 104, 146)),
         ("B", -118, 88, 0.75, 96, 84, (38, 80, 122, 160)),
         ("C", -76, 88, 1.15, 102, 88, (18, 60, 102, 142)),
         ("D", -34, 70, 1.7, 88, 80, (36, 82, 126)))
for k, y, r, back, L, w, angles in RINGS:
    for i, a in enumerate(angles):
        t = math.radians(a)
        rad = Vector((math.sin(t), 0, math.cos(t)))
        d = (rad + Vector((0, back, -0.12))).normalized()
        n = rad * back - Vector((0, 1, 0))
        plume(f"Mane{k}{i}", (rad.x * r, y + (i % 2) * 8, 318 + rad.z * r * 1.08), d, n, L * (1 + 0.08 * (i % 2)), w, PALS[k], G, sym=True)
# vue de dos : écus tournés vers l'arrière, en deux couronnes, et un au centre
for k, y, r, L, w, angles in (("E", -6, 44, 92, 84, (0, 45, 90, 135, 180)), ("F", 14, 8, 74, 72, (0, 60, 120, 180))):
    for i, a in enumerate(angles):
        t = math.radians(a)
        rad = Vector((math.sin(t), 0, math.cos(t)))
        plume(f"Mane{k}{i}", (rad.x * r, y, 322 + rad.z * r), rad + Vector((0, 0.42, 0)), rad * -0.42 + Vector((0, 1, 0)), L, w,
              PALS["C" if k == "E" else "B"], G, sym=0 < a < 180)
plume("ManeF", (0, 22, 340), (0, 0.2, -1), (0, 1, 0.2), 70, 60, PALS["B"], G)
# couronne : grande mèche claire, deux touffes, crête derrière
plume("Crest", (0, -194, 354), (0, 0.16, 1), (0, -1, 0.16), 118, 62, ("gold", "gold_lt"), G, th=22)
plume("Tuft", (66, -134, 390), (0.12, 0.12, 1), (0.1, -1, 0), 74, 46, PALS["A"], G, sym=True)
plume("Crest2", (0, -118, 400), (0, 0.35, 1), (0, -1, 0.3), 84, 66, PALS["B"], G)
plume("Crest3", (0, -72, 400), (0, 0.8, 1), (0, -1, 0.8), 88, 66, PALS["C"], G)
# plastron
T = "Torso_Grp"
plume("BibLow", (0, -156, 214), (0, 0.10, -1), (0, -1, -0.1), 128, 76, PALS["D"], T, th=20)
plume("BibSide", (52, -146, 236), (0.10, 0.10, -1), (0.35, -1, 0), 112, 64, PALS["C"], T, sym=True)
plume("BibTop", (0, -178, 250), (0, 0.10, -1), (0, -1, -0.1), 104, 84, ("gold_lt", "gold_dk"), T, th=20)
plume("BibEdge", (66, -168, 266), (0.12, 0.12, -1), (0.3, -1, 0), 100, 58, PALS["A"], T, sym=True)


# ------------------------------------------------------------------ ailes : plumes à liseré lumineux et cœur irisé
W = "Angel{s}_Grp"
ROOT = Vector((66, 40, 236))
NORMAL = Vector((1, -1, 0.15)).normalized()
PROFILE = ((0.0, 0.45), (0.18, 0.78), (0.4, 1.0), (0.62, 0.98), (0.8, 0.76), (0.92, 0.44), (1.0, 0.1))
IRIS = ((0.0, "ffe3b8"), (0.42, "ffdcb4"), (0.55, "f6d9a8"), (0.66, "a8e8c0"), (0.76, "a9cdf6"), (0.86, "bb98f2"), (1.0, "cda6f6"))


def ramp(t):
    for (a, ca), (b, cb) in zip(IRIS, IRIS[1:]):
        if t <= b:
            return mk.mix(ca, cb, (t - a) / (b - a))
    return mk.hexof(IRIS[-1][1])


def quill(name, p, d, L, w, th, col=None, glow=None, grow=0.0, bend=0.12, lift=0.0):
    """Plume plate courbée vers le haut ; col(t) = couleur le long de la plume."""
    d = Vector(d).normalized()
    up = NORMAL.cross(d).normalized()
    if up.z < 0:
        up = -up
    p = Vector(p) - d * grow + NORMAL * lift
    L += grow * 2
    rings = []
    for t, k in PROFILE:
        c = p + d * L * t + up * bend * L * t * t
        h = w / 2 * k + grow
        rings.append([c + up * h + NORMAL * th / 2, c - up * h + NORMAL * th / 2, c - up * h - NORMAL * th / 2, c + up * h - NORMAL * th / 2])
    v = [tuple(q) for r in rings for q in r]
    f, cs = [[0, 1, 2, 3]], [[0] * 4]
    for i in range(len(rings) - 1):
        for j in range(4):
            q = (j + 1) % 4
            f.append([i * 4 + j, (i + 1) * 4 + j, (i + 1) * 4 + q, i * 4 + q])
            cs.append([i, i + 1, i + 1, i])
    m = (len(rings) - 1) * 4
    f.append([m + 3, m + 2, m + 1, m])
    cs.append([len(rings) - 1] * 4)
    if mk.volume(v, f) < 0:
        f, cs = [q[::-1] for q in f], [q[::-1] for q in cs]
    if glow:
        return mk.add(name, v, f, W, mats=[vk.mat(glow)] * len(f), sym=True)
    return mk.add(name, v, f, W, cols=[[col(PROFILE[i][0]) for i in q] for q in cs], sym=True)


TIPS = ((262, 214, 440), (274, 228, 378), (258, 212, 312), (226, 178, 258), (186, 142, 216))
for i, tip in enumerate(TIPS):
    base = ROOT + Vector((14, 12, 56 - i * 16))
    v = Vector(tip) - base
    L, w, lift = v.length * 0.98, 50 - i * 3, (i % 2) * 5 - 2
    start = base + v * 0.1
    quill(f"Prim{i}", start, v, L * 0.9, w, 9, col=ramp, lift=lift, bend=0.06)
    quill(f"PrimRim{i}", start, v, L * 0.9, w, 5, glow="rim", grow=4.5, lift=lift, bend=0.06)


def warm(t):
    return mk.mix("warm_dk", "warm", min(1, t * 1.6))


for i in range(5):  # couvertures crème, par-dessus la racine des grandes plumes
    v = Vector(TIPS[i]) - ROOT
    quill(f"Cov{i}", ROOT + Vector((4, 4, 58 - i * 18)), v + Vector((0, 0, 14)), v.length * (0.56 - i * 0.012), 42 - i * 2, 20, col=warm, lift=(i % 2) * 3, bend=0.05)
for i in range(4):
    v = Vector(TIPS[i]) - ROOT
    quill(f"CovS{i}", ROOT + Vector((0, 0, 50 - i * 20)), v + Vector((0, 0, 8)), v.length * (0.36 - i * 0.01), 38, 28, col=lambda t: mk.mix("warm", "ffffff", 0.25 * t), lift=(i % 2) * 3, bend=0.04)
cube("WingRoot", (60, 38, 240), (26, 40, 52), "warm", W, sym=True)

# ------------------------------------------------------------------ auréole
H = Vector((0, -105, 508))
N = 28


def ring_pts(r, z):
    return [tuple(H + Vector((math.sin(i / N * math.tau) * r, -math.cos(i / N * math.tau) * r, z))) for i in range(N)]


rs = [ring_pts(88, -7), ring_pts(88, 7), ring_pts(76, 7), ring_pts(76, -7)]
verts = [p for r in rs for p in r]
faces = [[a * N + i, a * N + (i + 1) % N, ((a + 1) % 4) * N + (i + 1) % N, ((a + 1) % 4) * N + i] for a in range(4) for i in range(N)]
if mk.volume(verts, faces) < 0:
    faces = [q[::-1] for q in faces]
mk.add("HaloRing", verts, faces, "Halo_Grp", mats=[vk.mat("halo")] * len(faces))
for i in range(8):
    a = i / 8 * math.tau
    p = H + Vector((math.sin(a) * 86, -math.cos(a) * 86, 0))
    h, w = (30, 7) if i % 2 == 0 else (20, 5)
    mk.hull(f"HaloSpike{i}", [tuple(p + Vector(q)) for q in ((0, 0, h), (0, 0, -h * 0.7), (w, 0, 0), (-w, 0, 0), (0, w, 0), (0, -w, 0))], "gold", "Halo_Grp",
            glow="spark" if i % 2 == 0 else "halo")

# ------------------------------------------------------------------ queue et soleil
TAIL = ((166, 200), (180, 188), (194, 172), (206, 156), (220, 140), (234, 126), (250, 116), (268, 114), (284, 122), (298, 138), (308, 152))
for i, (y, z) in enumerate(TAIL):
    s = 27 - i * 0.7
    cube(f"Tail{i}", (0, y, z), (s, s, s), "cream" if i % 2 else "cream_dk", "Tail_Grp", ch=1.5)
S = Vector(SUN)
G = "Sun_Grp"
cube("SunBox", SUN, 62, "gold", G, ch=9, glow="sun")
for ax in range(3):
    for sg in (-1, 1):
        o = Vector((0, 0, 0))
        o[ax] = sg
        size = [44, 44, 44]
        size[ax] = 8
        cube(f"SunPlate{ax}{sg}", tuple(S + o * 31), tuple(size), "gold", G, ch=0, glow="sun_lt")
        size = [26, 26, 26]
        size[ax] = 8
        cube(f"SunCore{ax}{sg}", tuple(S + o * 33), tuple(size), "gold", G, ch=0, glow="core")
        mk.spike(f"SunRay{ax}{sg}", tuple(S + o * 34), tuple(o), 38, 22, "gold", "gold_lt", G)
for i, (x, y, z) in enumerate([(0, a, b) for a in (-1, 1) for b in (-1, 1)] + [(a, 0, b) for a in (-1, 1) for b in (-1, 1)] + [(a, b, 0) for a in (-1, 1) for b in (-1, 1)]):
    d = Vector((x, y, z)).normalized()
    mk.spike(f"SunDiag{i}", tuple(S + d * 36), tuple(d), 30, 18, "gold", "gold_lt", G)
vk.ground()
finish("solarion")
