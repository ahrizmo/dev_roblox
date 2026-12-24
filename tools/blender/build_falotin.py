"""Falotin (Commun) : champignon-lanterne en petits voxels, au plus près de la planche du porteur du projet.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_falotin.py -- --out assets\\monsters\\falotin [--norender] [--noanim]
Coordonnées en pixels de la planche (mesh_kit) ; exporté en maillages par export_monster_mesh.py.
Animations (48 images chacune) : Move (petits bonds, spores dorées), Idle (oscille, lanterne qui clignote), Hook (se
plaque au sol, chapeau gonflé, puis rebondit en tournant), Attack (flash du chapeau, spores).
"""

import math
import os
import random
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/falotin")

HEX = {
    "stem": "d6ccb0", "stem_dk": "b3a588", "stem_br": "8d6a4c",
    "moss": "5d8c2a", "moss_lt": "84b53a", "moss_dk": "3f6a20",
    "root": "6d4a3c", "root_dk": "523529", "bolt": "8a5a34", "bolt_dk": "553521",
    "iron": "57535f", "iron_dk": "3a363f",
}
GLOW = {
    "spot": ("7feaf5", 1.3),
    "eye": ("ffe9a8", 2.6),
    "lamp": ("ff9a2e", 5.0),
    "lamp_hot": ("ffdf7a", 6.0),
    "fx_spore": ("ffd75a", 2.0),
}
mk.setup("Falotin", HEX, GLOW, px_height=450, height=2.12, texel=0.056, seed=11)
rnd = random.Random(4)

mk.group("Legs_Grp")
mk.group("Torso_Grp")
mk.group("Head_Grp", (0, 0, 236))  # le chapeau pivote sur le haut du pied
mk.group("Eyes_Grp", (0, -92, 164), "Torso_Grp")
mk.group("Extras_Grp", (0, 128, 236))  # pivot de la lanterne = crochet sous le chapeau
C = 12  # taille d'un voxel


def noise(*k):
    return random.Random(hash(tuple(round(v) for v in k))).random()


# ---------------- PIED ----------------
def stem_fill(X, Y, Z):
    corner = (np.abs(X) > 84) & ((Y < -78) | (Y > 54))
    return ~corner


def stem_color(x, y, z, n):
    r = noise(x, y, z, *n)
    if n[2]:
        return "stem_dk"
    u = x if n[1] else y
    if z > 222:
        return "stem_br" if r < 0.45 else "stem_dk"
    if z < 26 + 26 * noise(u // 24, n[0], n[1]) + 10 * r:
        return ("moss", "moss_lt", "moss_dk")[int(r * 3)]
    if n[1] < 0 and 36 < abs(x) < 76 and 128 < z < 142 and (x > 0) == (abs(x) > 50):
        return "b98a6c"
    if r > 0.965:
        return "moss_lt" if z < 120 else "stem_br"
    if z > 190 and r > 0.9:
        return "stem_br"
    edge = abs(u) / 96
    return mk.mix("ded5bb", "stem_dk", max(0, edge - 0.55) * 1.6 + (0.25 if z > 200 else 0) + r * 0.12)


mk.vgrid("Stem", "Torso_Grp", C, (-96, -90, 0), (96, 66, 240), stem_fill, stem_color)
mk.cbox("Eye", (54, -90, 163), (38, 8, 38), "eye", "Eyes_Grp", ch=0, sym=True, glow="eye")

# ---------------- RACINES ET MOUSSE ----------------
G = "Legs_Grp"
for i, (x, y, sx, sy, h, a) in enumerate((
    (-58, -104, 54, 40, 30, 4), (64, -106, 56, 38, 28, -5), (-122, -58, 46, 40, 34, 20), (122, -52, 46, 44, 34, -18),
    (-116, 44, 50, 46, 30, -12), (118, 50, 48, 44, 32, 14), (-50, 86, 50, 34, 26, 0), (52, 90, 48, 32, 28, 6),
    (100, -96, 34, 30, 22, 40), (-98, -92, 32, 32, 22, 30))):
    mk.cbox(f"Root{i}", (x, y, h / 2), (sx, sy, h), "root_dk", G, rot=(0, 0, a), ch=5, col_top="815a49",
            taper=(0.82, 0.82))


def moss_fill(X, Y, Z):
    F = np.zeros(X.shape, bool)
    for i, j, k in np.ndindex(X.shape):
        x, y, z = X[i, j, k], Y[i, j, k], Z[i, j, k]
        dx, dy = max(0, abs(x) - 96), max(0, -90 - y, y - 66)
        if dx + dy == 0 or dx + dy > 46:
            continue
        front = y < -90
        side = 0 if front and abs(x) < 78 else 1
        h = (16 + (125 if not front else 80) * side * noise(x // 39, y // 39, 3)) * (1 - (dx + dy) / 62)
        F[i, j, k] = z < h and noise(x, y, z) < (0.55 if side else 0.3)
    return F


mk.vgrid("Moss", G, 13, (-143, -143, 0), (143, 117, 130), moss_fill,
         lambda x, y, z, n: ("moss", "moss_lt", "moss_dk", "moss")[int(noise(x, y, z) * 4)], jitter=0.08)

# ---------------- CHAPEAU ----------------
G = "Head_Grp"
PROFILE = ((233, 180), (247, 187), (292, 181), (330, 168), (360, 151), (390, 124), (420, 84))


def radius(z):
    return np.interp(z, [p[0] for p in PROFILE], [p[1] for p in PROFILE])


# taches : (u, z) du centre, demi-tailles, force ; u = abscisse sur la face (gauche -> droite de la planche)
SPOTS = {
    (0, -1): ((87, 311, 32, 37, 1), (-112, 300, 26, 23, 0.8), (22, 286, 14, 9, 0), (44, 300, 9, 9, 0), (-60, 402, 13, 12, 2),
              (55, 402, 17, 11, 2), (-80, 326, 9, 13, 0), (130, 270, 9, 8, 0), (-10, 356, 9, 7, 3), (8, 330, 7, 7, 3)),
    (0, 1): ((82, 314, 28, 36, 1), (-128, 300, 20, 22, 0.8), (-22, 278, 22, 9, 0), (18, 292, 12, 10, 0), (55, 402, 20, 11, 2),
             (-78, 330, 12, 10, 0), (-16, 358, 9, 7, 3), (-90, 392, 9, 9, 2)),
    (1, 0): ((-66, 313, 30, 32, 1), (106, 318, 26, 26, 0.9), (-102, 272, 16, 12, 0), (-40, 392, 20, 14, 2),
             (66, 392, 20, 12, 2), (-32, 354, 9, 7, 3), (62, 330, 10, 8, 0)),
    (-1, 0): ((60, 306, 30, 30, 1), (-104, 312, 26, 28, 0.9), (4, 284, 18, 10, 0), (-46, 396, 20, 12, 2), (70, 388, 18, 14, 2),
              (24, 350, 9, 7, 3)),
}


SPOTS_ANGLE = ((40, 300, 24, 22, 1), (20, 350, 12, 14, 0), (52, 268, 12, 10, 0), (26, 396, 16, 12, 2))


def cap_color(d, u, z):
    r = noise(u, z, *d)
    r2 = noise(u // 40, z // 30, *d)
    zz = z + (r - 0.5) * 22 + (r2 - 0.5) * 44
    c = ("4e389a" if zz < 250 else "5f45ac" if zz < 292 else "7a50bd" if zz < 340 else "9458c6" if zz < 376
         else "b066d0" if zz < 402 else "c274d8")
    for su, sz, hu, hz, kind in SPOTS.get(d, SPOTS_ANGLE):
        du, dz = abs(u - su) / hu, abs(z - sz) / hz
        if du < 1 and dz < 1:
            if kind == 2:
                return "c9b6f0" if r < 0.8 else c
            if kind == 3:
                return "e79cf0"
            if kind == 0:
                return "6fb4e8" if r < 0.75 else c
            if max(du, dz) < 0.72:
                return "spot"
            return "6aa9e6" if r < 0.75 else "6f7fd6"
    return c


# huit pans : quatre larges et quatre d'angle, séparés par une rainure sombre
ZS = (233, 247, 292, 330, 360, 390, 420)
NV = (1, 4, 3, 3, 3, 3)
A, B = -0.80, 0.62  # bords d'un pan large (fraction du rayon), décentré comme sur la planche


def side_point(d, u, r, z):
    """Point de la face d (normale), à l'abscisse u vue de l'extérieur."""
    return {(0, -1): (u, -r, z), (0, 1): (-u, r, z), (1, 0): (r, u, z), (-1, 0): (-r, -u, z)}[d]


SIDES = ((0, -1), (1, 0), (0, 1), (-1, 0))
for q, d in enumerate(SIDES):
    nx = SIDES[(q + 1) % 4]
    rows, corner = [], []
    for z in ZS:
        R = radius(z)
        rows.append((side_point(d, A * R, R, z), side_point(d, B * R, R, z)))
        corner.append((side_point(d, (B + 0.035) * R, R * 0.985, z), side_point(nx, (A - 0.035) * R, R * 0.985, z)))
    mk.panel(f"CapPan{q}", G, rows, 21, NV, lambda i, j, p, d=d: cap_color(d, p.x * -d[1] + p.y * d[0], p.z), jitter=0.04)
    mk.panel(f"CapAng{q}", G, corner, 6, NV,
             lambda i, j, p, q=q: mk.shade(cap_color((9, q), i * 13, p.z), 0.95), jitter=0.04)
# dôme intérieur sombre (fond des rainures) et dessous
OCT = [(-0.79, -0.955), (0.61, -0.955), (0.955, -0.79), (0.955, 0.61), (0.79, 0.955), (-0.61, 0.955), (-0.955, 0.79),
       (-0.955, -0.61)]
mk.loft("CapIn", [[(x * radius(z), y * radius(z), z + (2 if z == 233 else -3)) for x, y in OCT] for z in ZS], "35266e", G)
mk.cbox("CapTop", (0, 0, 420), (172, 172, 12), "b26ad2", G, ch=0, col_top="c07ada")
mk.vgrid("CapKnob", G, 14, (-56, -56, 424), (56, 56, 452),
         lambda X, Y, Z: np.maximum(np.abs(X), np.abs(Y)) < np.where(Z < 438, 56, 42),
         lambda x, y, z, n: "a45fd0" if n[2] or noise(x, y, z) < 0.4 else "8a4fc0")
# marches en haut des angles
for q in range(4):
    sx, sy = ((1, -1), (1, 1), (-1, 1), (-1, -1))[q]
    for i, z in enumerate((372, 388, 404)):
        R = radius(z) * 0.86
        mk.cbox(f"CapStep{q}{i}", (sx * R, sy * R, z - 6), (26, 26, 16), ("8a52c2", "a25fcb", "b86cd4")[i], G, ch=0)

# clous de bois
for i, (az, z) in enumerate(((-18, 338), (22, 388), (-62, 344), (62, 344), (-80, 300), (82, 300), (112, 392), (128, 305),
                             (160, 385), (-160, 338), (-128, 350), (-105, 392), (180, 330))):
    a = math.radians(az)
    ca, sa = math.sin(a), -math.cos(a)
    R = radius(z) / (abs(ca) ** 2.9 + abs(sa) ** 2.9) ** (1 / 2.9) + 3
    tilt = 12 + max(0, z - 300) * 0.35
    mk.cbox(f"Bolt{i}", (ca * R, sa * R, z), (31, 16, 30), "bolt", G, rot=(-tilt, 0, az), ch=2, col_top="9c6a3e")
    mk.cbox(f"BoltIn{i}", (ca * (R + 7), sa * (R + 7), z + 1), (13, 6, 12), "bolt_dk", G, rot=(-tilt, 0, az), ch=0)
# pousse au sommet
for i, (x, y, z, s) in enumerate(((-58, -30, 426, 16), (-72, -30, 424, 14), (-86, -30, 430, 14), (-94, -28, 443, 16), (-84, -28, 456, 15),
                                  (-108, -28, 432, 13), (52, 40, 426, 14), (62, 42, 438, 12))):
    mk.cbox(f"Sprout{i}", (x, y, z), (s, s, s), "moss_lt" if i % 2 else "moss", G, ch=0)

# ---------------- LANTERNE ----------------
G = "Extras_Grp"
LY, H = 128, 62  # centre, demi-largeur
mk.cbox("LampBase", (0, LY, 50), (118, 118, 24), "iron_dk", G, ch=3, col_top="iron")
mk.cbox("LampLid", (0, LY, 158), (118, 118, 24), "iron_dk", G, ch=3, col_top="iron")
mk.cbox("LampRoof", (0, LY, 178), (84, 84, 20), "4a3535", G, ch=3, taper=(0.8, 0.8))
mk.cbox("LampRoof2", (0, LY, 194), (54, 54, 16), "iron_dk", G, ch=2)
mk.cbox("HookBar", (0, LY, 232), (84, 16, 14), "iron", G, ch=2)
for s in (1, -1):
    mk.cbox(f"HookSide{s}", (34 * s, LY, 216), (14, 14, 26), "iron_dk", G, ch=2)
mk.cbox("HookMid", (0, LY, 208), (20, 14, 16), "iron", G, ch=2)
for i, (dx, dy) in enumerate(((1, 1), (-1, 1), (1, -1), (-1, -1))):
    x, y = dx * (H - 6), LY + dy * (H - 6)
    mk.cbox(f"Post{i}", (x, y, 104), (16, 16, 96), "iron", G, ch=2)
    mk.cbox(f"CornerB{i}", (x, y, 48), (28, 28, 38), "iron", G, ch=3, col_top="6a6672")
    mk.cbox(f"CornerT{i}", (x, y, 160), (28, 28, 36), "iron", G, ch=3, col_top="6a6672")
for i, (ax, s) in enumerate((("y", 1), ("y", -1), ("x", 1), ("x", -1))):
    c = (0, LY + s * (H - 5)) if ax == "y" else (s * (H - 5), LY)
    mk.cbox(f"BarV{i}", (*c, 104), (11, 11, 90), "iron_dk", G, ch=0)
    mk.cbox(f"BarH{i}", (*c, 98), (108, 10, 11) if ax == "y" else (10, 108, 11), "iron_dk", G, ch=0)
    k2 = 47
    c2 = (0, LY + s * k2) if ax == "y" else (s * k2, LY)
    for q, (du, z, w, h) in enumerate(((-17, 122, 20, 24), (17, 124, 20, 26), (-17, 78, 20, 16), (17, 80, 20, 18))):
        pos = (c2[0] + du, c2[1], z) if ax == "y" else (c2[0], c2[1] + du, z)
        mk.cbox(f"Flame{i}{q}", pos, (w, 4, h) if ax == "y" else (4, w, h), "lamp_hot", G, ch=0, glow="lamp_hot")
mk.cbox("LampCore", (0, LY, 104), (92, 92, 88), "lamp", G, ch=0, glow="lamp")

vk.ground()

# =================================================================== ANIMATIONS
k, km = vk.k, vk.km
root = vk.S["root"]
head, lamp, eyes = (vk.GROUPS[n] for n in ("Head_Grp", "Extras_Grp", "Eyes_Grp"))
spores = vk.fx_burst("FX_Spores", (0, 0.3, 0.15), 10, 0.05, "fx_spore", radius=0.6, spread_z=0.1, seed=1)
cloud = vk.fx_burst("FX_SporeCloud", (0, -0.2, 1.2), 22, 0.07, "fx_spore", radius=1.0, spread_z=0.6, seed=2)

# Move : trois petits bonds rebondissants, spores dorées à chaque atterrissage
for h, f0 in enumerate((0, 16, 32)):
    for f, z, sq in ((0, 0, 1.0), (3, 0, 0.86), (8, 0.32, 1.08), (13, 0.0, 0.9), (15, 0, 1.0)):
        if f0 + f > 47:
            continue
        k(root, "Move", f0 + f, loc=(0, 0, z), scl=(1 + (1 - sq) * 0.5, 1 + (1 - sq) * 0.5, sq))
    for f, z in ((2, -0.04), (9, 0.05), (14, -0.06)):
        k(head, "Move", f0 + f, loc=(0, 0, z))
    for f, a in ((4, -12), (10, 10), (15, 0)):
        k(lamp, "Move", f0 + f, rot=(a, 0, 0))
    vk.fx_pop(spores, "Move", f0 + 13, f0 + 15 + 6 if f0 < 32 else 46, grow=1.6, rise=(0, 0.3, 0.15))

# Idle : oscille doucement de droite à gauche, lanterne et taches qui clignotent en alternance, clignement des yeux
for f, a in ((0, 0), (12, 6), (24, 0), (36, -6), (47, 0)):
    k(root, "Idle", f, rot=(0, a, 0))
    k(lamp, "Idle", f, rot=(0, -a * 1.5, 0))
for f, s in ((0, 6.0), (6, 9.0), (12, 3.0), (18, 9.0), (24, 3.0), (30, 9.0), (36, 3.0), (42, 9.0), (47, 6.0)):
    km("lamp", "Idle", f, s)
for f, s in ((0, 1.3), (6, 0.6), (12, 3.0), (18, 0.6), (24, 3.0), (30, 0.6), (36, 3.0), (42, 0.6), (47, 1.3)):
    km("spot", "Idle", f, s)
for f, s in ((0, 1), (36, 1), (38, 0.1), (40, 1)):
    k(eyes, "Idle", f, scl=(1, 1, s))

# Hook : se plaque au sol en gonflant son chapeau comme un coussin, puis rebondit en tournant, tiré vers -Y
for f, sq, hs in ((0, 1.0, 1.0), (5, 0.72, 1.25), (22, 0.7, 1.28), (26, 1.1, 1.0)):
    k(root, "Hook", f, scl=(1 + (1 - sq) * 0.6, 1 + (1 - sq) * 0.6, sq))
    k(head, "Hook", f, scl=(hs, hs, 1 + (hs - 1) * 0.6))
for f in range(6, 22, 3):
    k(root, "Hook", f, loc=(0.03 if (f // 3) % 2 else -0.03, 0, 0))
for f, z, y, r in ((22, 0, 0, 0), (28, 0.5, -0.5, 180), (34, 0.0, -0.9, 360), (38, 0.25, -1.2, 450),
                   (42, 0, -1.4, 540), (47, 0, 0, 0)):
    k(root, "Hook", f, loc=(0, y, z), rot=(0, 0, r))
k(root, "Hook", 34, scl=(1.12, 1.12, 0.85))
k(root, "Hook", 37, scl=1.0)
for f, a in ((24, 0), (28, 25), (32, -25), (36, 18), (42, 0)):
    k(lamp, "Hook", f, rot=(a, 0, 0))

# Attack : flash bref du chapeau pour éblouir et nuage de poussière de spores
for f, sq, hs in ((0, 1.0, 1.0), (6, 0.85, 0.95), (10, 1.12, 1.18), (14, 0.95, 1.0), (20, 1.0, 1.0)):
    k(root, "Attack", f, scl=(1 + (1 - sq) * 0.5, 1 + (1 - sq) * 0.5, sq))
    k(head, "Attack", f, scl=(hs, hs, hs))
for f, s in ((0, 1.3), (8, 1.3), (10, 14.0), (16, 10.0), (24, 1.3)):
    km("spot", "Attack", f, s)
for f, s in ((0, 6.0), (8, 6.0), (10, 16.0), (18, 6.0)):
    km("lamp", "Attack", f, s)
for f, s in ((0, 2.6), (8, 2.6), (10, 8.0), (20, 2.6)):
    km("eye", "Attack", f, s)
vk.fx_pop(cloud, "Attack", 10, 34, grow=2.2, rise=(0, -0.3, 0.6), spin=(0, 0, 60))

mk.done(OUT, "falotin.blend", RENDER, ANIM)
