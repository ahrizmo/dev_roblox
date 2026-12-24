"""Galaxy-Dragon (Secret, Îles célestes) : long dragon indigo parcouru de nébuleuses, ramure d'or, galaxie flottant devant lui.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_galaxy_dragon.py -- --out assets\\monsters\\galaxy_dragon [--norender] [--noanim]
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
from mathutils import Vector  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/galaxy_dragon")
HEX = {"ind": "2c2356", "ind_lt": "3f3374", "ind_dk": "1d173c", "mag": "b04cc8", "vio": "7440b8", "cya": "4aa6dc", "blu": "3f62b8", "bel": "6f86b8", "bel_lt": "93aad2", "bel_dk": "50639a", "gold": "d6a846", "gold_lt": "f0cc6c", "gold_dk": "a37a2e", "nose": "17122e"}
GLOW = {"star": ("fff0b8", 1.6), "neb": ("d070ff", 1.2), "cyan": ("66d8ff", 1.3)}
mk.setup("GalaxyDragon", HEX, GLOW, px_height=524, height=4.0, texel=0.05, seed=25)
rnd = random.Random(12)
C = 9
mk.group("Torso_Grp", (0, 0, 110))
mk.group("Neck_Grp", (0, -110, 180))
mk.group("Head_Grp", (0, -90, 338), "Neck_Grp")
for key, x, y, z in (("FL", 74, -96, 100), ("FR", -74, -96, 100), ("BL", 78, 130, 110), ("BR", -78, 130, 110)):
    mk.group(f"Leg{key}_Grp", (x, y, z))
mk.group("Tail0_Grp", (0, 176, 100))
mk.group("Tail1_Grp", (0, 262, 54), "Tail0_Grp")
mk.group("Tail2_Grp", (0, 330, 92), "Tail1_Grp")
mk.group("Galaxy_Grp", (0, -236, 208))
mk.group("Comets_Grp", (0, 60, 240))

pts = [(0, -96, 344), (0, -56, 326), (0, -50, 270), (0, -100, 200), (0, -116, 116), (0, -50, 88), (0, 50, 116), (0, 130, 122), (0, 184, 100), (0, 262, 52), (0, 326, 84), (0, 350, 160), (0, 344, 222)]
rad = [44, 48, 50, 58, 70, 66, 66, 64, 56, 44, 34, 24, 14]
LONG = wk.Path(pts, rad, sub=5, e=2.8)


def skin(x, y, z, n):
    """Bandes de nébuleuse qui s'enroulent autour du corps ; ventre à plaques bleu-gris."""
    s, d = LONG.at(x, y, z)
    L = math.hypot(*d) or 1
    i = min(len(LONG.P) - 2, max(1, int(s * (len(LONG.P) - 1))))
    t = LONG.P[i + 1] - LONG.P[i - 1]
    t = t / (math.hypot(*t) or 1)
    up = (0, -t[2] if t[1] >= 0 else t[2], abs(t[1]))  # dos : normale à la courbe dans le plan médian
    if s < 0.42:  # cou : le ventre regarde vers l'avant
        up = (0, 1, 0.25)
    back = (d[1] * up[1] + d[2] * up[2]) / L
    if back < -0.52 and s < 0.9 and abs(d[0]) < 46:
        k = (s * len(LONG.P) * 1.1) % 1
        return "bel_dk" if k < 0.22 else "bel_lt" if k > 0.78 else "bel"
    a = math.atan2(d[0], back * L)
    w = (s * 4.6 + abs(a) * 0.34 + 0.07 * math.sin(s * 40 + a * 2)) % 1
    if w < 0.1:
        return "cya"
    if w < 0.15:
        return "cyan"
    if w < 0.26:
        return "blu"
    if 0.44 < w < 0.56:
        return "mag"
    if 0.56 < w < 0.7:
        return "vio"
    if cell(C, x, y, z, 3) > 0.995:
        return "star"
    q = cell(C, x, y, z)
    return "ind_lt" if q > 0.86 else "ind_dk" if q < 0.12 else "ind"


def seg(name, grp, a, b):
    """Tronçon du corps entre deux points de contrôle, avec un léger recouvrement."""
    i0, i1 = max(0, a * 5 - 1), min(len(LONG.P) - 1, b * 5 + 1)
    p = wk.Path.__new__(wk.Path)
    p.P, p.R, p.e = LONG.P[i0 : i1 + 1], LONG.R[i0 : i1 + 1], LONG.e
    p.vox(name, grp, C, skin)


seg("Neck", "Neck_Grp", 0, 3)
seg("Body", "Torso_Grp", 3, 8)
seg("TailA", "Tail0_Grp", 8, 9)
seg("TailB", "Tail1_Grp", 9, 10)
seg("TailC", "Tail2_Grp", 10, 12)
GR = ((0.04, 0.27, "Neck_Grp"), (0.29, 0.66, "Torso_Grp"), (0.68, 0.76, "Tail0_Grp"), (0.77, 0.84, "Tail1_Grp"), (0.85, 0.96, "Tail2_Grp"))
k = 0
for s0, s1, g in GR:  # épines dorées le long du dos
    n = max(2, round((s1 - s0) * 34))
    for i in range(n):
        s = s0 + (s1 - s0) * (i + 0.5) / n
        f = s * (len(LONG.P) - 1)
        j = min(int(f), len(LONG.P) - 2)
        p = LONG.P[j] + (LONG.P[j + 1] - LONG.P[j]) * (f - j)
        t = LONG.P[min(j + 2, len(LONG.P) - 1)] - LONG.P[max(j - 1, 0)]
        t = t / math.hypot(*t)
        nrm = Vector((0, -t[2], t[1]))
        if s < 0.42 and nrm.y < 0:
            nrm = -nrm
        elif s >= 0.42 and s < 0.8 and nrm.z < 0:
            nrm = -nrm
        elif s >= 0.8 and nrm.y > 0 and False:
            nrm = -nrm
        r = LONG.R[j]
        h = 30 + 16 * (k % 2)
        c = Vector(p) + nrm * (r + h * 0.3)
        mk.cbox(f"Fin{k}", tuple(c), (13, 20, h), "gold_dk" if k % 3 == 0 else "gold", g, ch=0, col_top="gold_lt", rot=(math.degrees(math.atan2(-nrm.y, nrm.z)) - 18, 0, 0), taper=(1, 0.5))
        k += 1

# ---------------- TÊTE ----------------
G = "Head_Grp"


def indigo(x, y, z, n):
    q = cell(C, x, y, z)
    return "ind_lt" if q > 0.84 else "ind_dk" if q < 0.12 else "ind"


dk.vox("Skull", G, C, (-81, -270, 270), (81, -30, 414), dk.union(dk.box(-54, 54, -170, -60, 310, 390), dk.box(-40, 40, -246, -160, 318, 356), dk.box(-46, 46, -250, -214, 322, 350), dk.box(-62, 62, -140, -70, 300, 350)), indigo)
dk.vox("Jaw", G, C, (-54, -243, 270), (54, -90, 324), dk.box(-36, 36, -226, -100, 286, 306), lambda x, y, z, n: "neb" if n[2] > 0.5 and abs(x) < 26 else "bel" if n[2] < -0.5 else indigo(x, y, z, n))
for sx in (1, -1):
    mk.cbox(f"Eye{sx}", (38 * sx, -174, 370), (26, 8, 12), "star", G, ch=0, glow="star", rot=(0, 14 * sx, 0))
    mk.cbox(f"EyeS{sx}", (57 * sx, -152, 368), (6, 24, 12), "star", G, ch=0, glow="star")
    mk.cbox(f"Brow{sx}", (40 * sx, -166, 386), (52, 40, 13), "ind_lt", G, ch=0, rot=(0, 14 * sx, 0))
    mk.cbox(f"Nos{sx}", (20 * sx, -254, 344), (16, 14, 14), "nose", G, ch=2)
    for i, (y, h) in enumerate(((-236, 22), (-210, 14), (-186, 16))):
        mk.cbox(f"Fang{sx}{i}", (34 * sx, y, 314 - h / 2), (8, 9, h), "gold_lt", G, ch=1, taper=(0.6, 0.6))
    for i, (z, L) in enumerate(((392, 60), (366, 72), (336, 66), (310, 48))):  # collerette de piquants
        mk.spike(f"Ruff{sx}{i}", (52 * sx, -72, z), (0.9 * sx, 0.75, 0.35 - i * 0.18), L, 34, "ind", "vio" if i % 2 else "ind_lt", G)
    for i, (z, y) in enumerate(((352, -110), (330, -104))):
        mk.cbox(f"Gill{sx}{i}", (66 * sx, y, z), (10, 40, 9), "gold", G, ch=0, rot=(20, 0, 0))
    # ramure en marches
    A = [(26, -92, 396), (34, -84, 424), (46, -74, 448), (44, -66, 476), (56, -58, 500)]
    for i in range(4):
        a, b = Vector(A[i]), Vector(A[i + 1])
        m, d = (a + b) / 2, b - a
        mk.cbox(f"Ant{sx}{i}", (m.x * sx, m.y, m.z), (20 - 2 * i, 20 - 2 * i, d.length + 10), "gold", G, ch=0, col_top="gold_lt", rot=(-math.degrees(math.atan2(d.y, d.z)), math.degrees(math.atan2(d.x, d.z)) * sx, 0))
    for i, (p, d) in enumerate((((42, -78, 440), (26, -14, 24)), ((46, -70, 470), (-20, 0, 26)), ((36, -84, 420), (20, 10, 20)))):
        mk.cbox(f"Tine{sx}{i}", ((p[0] + d[0] * 0.6) * sx, p[1] + d[1] * 0.6, p[2] + d[2] * 0.6), (13, 13, 38), "gold_lt" if i == 1 else "gold", G, ch=0, rot=(0, math.degrees(math.atan2(d[0], d[2])) * sx, 0))
    # moustaches lumineuses
    W = [(42, -244, 330), (78, -240, 312), (124, -226, 312), (164, -204, 336), (176, -186, 380), (150, -176, 418), (116, -180, 424)]
    dk.ribbon(f"Whisk{sx}", G, [(x * sx, y, z) for x, y, z in W], 8, 9, 9, ("star",), sub=5, ends=False)
mk.cbox("Crest", (0, -110, 398), (16, 60, 24), "gold", G, ch=0, col_top="gold_lt")

# ---------------- PATTES ----------------
for key, sx in (("L", 1), ("R", -1)):
    f = dk.union(dk.capsule((74 * sx, -92, 108), (84 * sx, -100, 50), 38, 28, 3), dk.box(84 * sx - 30, 84 * sx + 30, -148, -80, 0, 30))
    dk.vox(f"FLeg{key}", f"LegF{key}_Grp", C, (84 * sx - 54, -160, 0), (84 * sx + 54, -40, 153), f, indigo)
    f = dk.union(dk.capsule((74 * sx, 130, 112), (90 * sx, 110, 60), 46, 32, 3), dk.capsule((90 * sx, 110, 60), (88 * sx, 140, 24), 28, 24, 3), dk.box(88 * sx - 30, 88 * sx + 30, 84, 160, 0, 28))
    dk.vox(f"BLeg{key}", f"LegB{key}_Grp", C, (84 * sx - 54, 60, 0), (84 * sx + 54, 190, 162), f, indigo)
    dk.slab(f"Swirl{key}", f"LegF{key}_Grp", [".##.", "#..#", "#.##", ".#.."], {"#": ("gold", 10)}, ((112 * sx, -90, 106), (0, 1, 0), (0, 0, 1), (sx, 0, 0)), 10, 10)
    for bk, y in (("F", -156), ("B", 78)):
        wk.toes(f"Claw{bk}{key}", f"Leg{bk}{key}_Grp", (84 if bk == "F" else 88) * sx, y, 4, (12, 26, 18), 17, "gold", "gold_lt")
    wk.flame(f"LegF{key}", f"LegB{key}_Grp", C, (118 * sx, 150, 50), 22, 30, 76, 10 + sx, lean=(8 * sx, 30), tongues=1, cols=("star", "neb", "vio", "blu"))
wk.flame("TailFire", "Tail2_Grp", C, (0, 342, 214), 52, 44, 92, 3, lean=(0, 10), cols=("neb", "cyan", "vio", "cya"))

# ---------------- GALAXIE : disque spiral incliné ----------------
cells = {}
N = 21
for i in range(N):
    for j in range(N):
        x, y = i - 10, j - 10
        r, a = math.hypot(x, y), math.atan2(y, x)
        if r > 10.4:
            continue
        w = (a * 2 - r * 0.62) % math.tau
        if r < 1.8:
            c = "star"
        elif w < 1.5 and r < 9.6:
            c = "star" if r < 3.6 else "neb"
        elif w < 2.6:
            c = "mag"
        elif w < 4.2:
            c = "vio" if r < 8 else "blu"
        else:
            c = "ind_lt"
        if r > 9 and noise(i, j) > 0.55:
            continue
        cells[(i, j)] = (c, 16 - r)
dk.slab_cells("Galaxy", "Galaxy_Grp", cells, N, N, ((0, -236, 208), (1, 0, 0), (0, 0.8, 0.6), (0, -0.6, 0.8)), 7.5, back="ind")

# ---------------- COMÈTES ----------------
for i, (x, y, z) in enumerate(((150, -60, 300), (-160, 20, 330), (140, 150, 230), (-150, 190, 180), (130, -170, 120), (-170, -150, 240))):
    sx = 1 if x > 0 else -1
    for q in range(4):
        e = 17 - q * 4
        mk.cbox(f"Com{i}_{q}", (x + sx * q * 9, y + q * 5, z + q * 13), (e, e, e), "star" if q < 2 else "gold", "Comets_Grp", ch=0, glow="star" if q < 2 else None)
wk.run(OUT, "galaxy_dragon.blend", RENDER, ANIM, "Head_Grp", {"LegFL_Grp": 0, "LegBR_Grp": 0.05, "LegFR_Grp": 0.5, "LegBL_Grp": 0.55}, ("Tail0_Grp", "Tail1_Grp", "Tail2_Grp"), amp=16, spin=("Comets_Grp",), sway=(("Neck_Grp", 4, 0, 1),), glow="star", fx="neb")
