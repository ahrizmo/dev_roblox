"""Gale-Gryph (Peu commun, Îles célestes) : jeune griffon doré aux plumes bleues, le vent tourne à ses pattes.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_gale_gryph.py -- --out assets\\monsters\\gale_gryph [--norender] [--noanim]
Coordonnées en pixels de la planche agrandie 2 fois ; exporté par export_monster_mesh.py.
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import desert_kit as dk  # noqa: E402
import fauna_kit as fk  # noqa: E402
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
import world_kit as wk  # noqa: E402
from desert_kit import cell, noise  # noqa: E402
from mathutils import Vector  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/gale_gryph")
HEX = {"w": "f5f3f8", "w_lt": "fcfbff", "w_dk": "dcdae6", "w_dd": "c4c3d3", "b": "cbe4f0", "b_lt": "dceef6", "b_dk": "a9d2e2", "teal": "93c8d2", "ice": "bfe3f2", "ice_lt": "dff4fb", "ice_dk": "95cbe3", "blk": "1b1c2e", "navy": "343863", "nose": "20202c", "brow": "b3adc4",
       "cheek": "8f8ba6", "pink": "f0dbe4", "claw": "9f9cb2", "dot": "8c889c", "whisk": "cfe6f2"}
GLOW = {"glint": ("ffffff", 0.9), "snow": ("dff4ff", 1.0)}
HEX = {"g": "e9c572", "g_lt": "f6dc96", "g_dk": "d6a548", "g_dd": "b98434", "w": "f1eeec", "w_lt": "fdfcfb", "w_dk": "d4d0d2", "b": "6cc0de", "b_lt": "a4dcec", "b_dk": "3f93bd", "beak": "d99a3c", "beak_lt": "f0bb5c", "beak_dk": "93522e", "blk": "1d1714", "claw": "3c2a24", "foot": "c2743a", "foot_lt": "dc9350", "mouth": "b0423c"}
GLOW = {"eye": ("ffb01e", 1.4), "wind": ("f6fbff", 0.8)}
mk.setup("GaleGryph", HEX, GLOW, px_height=445, height=3.6, texel=0.05, seed=72, grain=0.15)
C = 11
mk.group("Torso_Grp", (0, 0, 140))
mk.group("Head_Grp", (0, -118, 210))
FEET = (("FL", 58, -88), ("FR", -58, -88), ("BL", 56, 62), ("BR", -56, 62))
for key, x, y in FEET:
    mk.group(f"Leg{key}_Grp", (x, y, 120))
mk.group("WingL_Grp", (72, -56, 188))
mk.group("WingR_Grp", (-72, -56, 188))
mk.group("Tail_Grp", (0, 92, 158))
mk.group("Wind_Grp", (0, 0, 40))


def coat(x, y, z, n):
    r = cell(C, x, y, z)
    if y < -112 and abs(x) < 62:
        return "w" if r > 0.12 else "g"
    if z < 112 and cell(C * 2, x, y, z) > 0.45 and y > -100:
        return "w_dk" if r > 0.5 else "b"
    if cell(C * 3, x, y, z, 2) > 0.86 and r > 0.4 and abs(x) > 50:
        return "g_dk"
    return "g_lt" if n[2] > 0.5 else "g"


G = "Torso_Grp"
dk.vox("Body", G, C, (-88, -160, 77), (88, 110, 209), dk.union(dk.box(-70, 70, -120, 98, 92, 184), dk.box(-58, 58, -140, 100, 84, 190), dk.box(-78, 78, -112, -24, 100, 188), dk.box(-52, 52, -154, -60, 96, 206)), coat, jitter=0.02)
for r, (z, y, m, h) in enumerate(((118, -152, 5, 50), (146, -162, 5, 52), (176, -170, 5, 54), (206, -172, 5, 56), (232, -168, 5, 56))):  # poitrail en plumes
    for i in range(m):
        u = i - (m - 1) / 2 + (r % 2) * 0.35 - 0.17
        c = "g_lt" if (i + r * 2) % 5 == 0 and r > 1 else "b" if r == 0 and i % 2 == 0 else "w_lt" if (i + r) % 2 else "w"
        fk.plate(f"Bib{r}{i}", G, (u * 27, y + abs(u) * 9, z), (u * 0.08, -0.12, -1), (u * 0.35, -1, 0), h, 33, c, mk.mix(c, "ffffff", 0.35), th=9, wide=0.66)
for r in range(3):  # plumes bleues de la croupe
    for i in range(3 - r % 2):
        u = i - (2 - r % 2) / 2
        fk.plate(f"Rump{r}{i}", G, (u * 28, 50 + r * 20, 188 - r * 3), (u * 0.1, 1, -0.3), (0, 0.2, 1), 40, 30, "b", "b_lt", th=8)

# ---------------- TÊTE ----------------
G = "Head_Grp"


def face(x, y, z, n):
    if y > -108 or z > 318:
        return "g_lt" if n[2] > 0.5 else "g" if cell(C, x, y, z) > 0.2 else "g_dk"
    if abs(x) < 30:
        return "g_lt" if n[2] > 0.5 else "g"
    return "w_lt" if n[2] > 0.5 else "w"


dk.vox("Skull", G, C, (-88, -209, 209), (88, -44, 352), dk.union(dk.box(-72, 72, -190, -62, 220, 318), dk.box(-56, 56, -198, -60, 228, 340), dk.box(-79, 79, -164, -74, 232, 300), dk.box(-50, 50, -150, -50, 200, 240)), face, jitter=0.02)
# bec crochu
B = [(-186, 230, 312, 34), (-226, 228, 308, 32), (-262, 222, 290, 27), (-282, 214, 258, 20), (-284, 200, 224, 10)]
mk.loft("Beak", [[(-w, y, z0), (w, y, z0), (w * 1.02, y, z0 + (z1 - z0) * 0.62), (w * 0.55, y, z1), (-w * 0.55, y, z1), (-w * 1.02, y, z0 + (z1 - z0) * 0.62)] for y, z0, z1, w in B], lambda i, j: ("beak", "beak", "beak", "beak", "beak_dk")[i] if j not in (3, 4) else ("beak_lt", "beak_lt", "beak_lt", "beak", "beak_dk")[i], G, facet=0.05)
mk.hull("Jaw", [(x * w, y, z) for x in (-1, 1) for w, y, z in ((28, -180, 226), (28, -180, 204), (20, -238, 214), (18, -238, 200), (8, -254, 210))], "beak_dk", G, col_top="beak")
mk.cbox("Mouth", (0, -214, 224), (50, 60, 8), "mouth", G, ch=0)
for sx in (1, -1):
    mk.cbox(f"Nos{sx}", (24 * sx, -232, 286), (14, 16, 11), "blk", G, ch=3)
    mk.cbox(f"Sock{sx}", (62 * sx, -178, 274), (44, 46, 50), "blk", G, ch=0)
    mk.cbox(f"Eye{sx}", (65 * sx, -183, 271), (42, 40, 34), "eye", G, ch=0, glow="eye")
    mk.cbox(f"PupA{sx}", (74 * sx, -204, 273), (17, 5, 23), "blk", G, ch=0)
    mk.cbox(f"PupB{sx}", (87 * sx, -193, 273), (5, 18, 23), "blk", G, ch=0)
    mk.hull(f"Brow{sx}", [(x * sx, y, z + h) for x, y, z in ((30, -210, 290), (94, -200, 306), (94, -126, 326), (30, -196, 292), (80, -126, 326)) for h in (-6, 11)], "w", G, col_top="w_lt")
    for i, (y, z, w) in enumerate(((-140, 236, 34), (-116, 262, 36), (-128, 212, 32), (-100, 232, 34))):
        fk.plate(f"Chk{sx}{i}", G, (76 * sx, y, z + 10), (0.12 * sx, 0.7, -0.6), (sx, 0, 0.1), 44, w, "w_lt" if i % 2 else "w", "w_dk", th=9)
    # aigrette : longue plume bleue à base dorée
    E = Vector((0.03 * sx, 0.62, 1)).normalized()
    p = Vector((48 * sx, -118, 322))
    mk.hull(f"EarA{sx}", [tuple(p + E * t + Vector((x * w, y * d, 0))) for t, w, d in ((0, 20, 16), (58, 21, 15)) for x in (-1, 1) for y in (-1, 1)], "g_lt", G, col_top="w")
    mk.hull(f"EarB{sx}", [tuple(p + E * t + Vector((x * w, y * d, 0))) for t, w, d in ((52, 23, 16), (112, 22, 13), (136, 13, 8)) for x in (-1, 1) for y in (-1, 1)], "b", G, col_top="b_dk")
    for i, (t, L) in enumerate(((30, 62), (58, 54))):
        fk.plate(f"EarC{sx}{i}", G, p + E * t + Vector((16 * sx, 14, 0)), E + Vector((0.32 * sx, 0.3, 0)), (sx, 0.5, 0), L, 28, "b", "b_lt", th=10)
for r, (y, z, m) in enumerate(((-106, 342, 3), (-74, 326, 3), (-52, 298, 3), (-42, 268, 3), (-38, 238, 4))):  # crinière dorée
    for i in range(m):
        u = i - (m - 1) / 2
        for k in ((0,) if abs(u) < 0.8 else (0, 1)):
            fk.plate(f"Man{r}{i}{k}", G, (u * 44, y - 26 * k, z - abs(u) * 6 - 14 * k), (u * 0.35, 0.8, -0.55 if r > 1 else 0.05), (u * 0.5, 0.5, 1), 56, 42, "g_lt" if (r + i) % 2 else "g", "f9e6b4" if (r + i) % 2 else "g_lt", th=11)

# ---------------- PATTES ----------------
for key, x, y in FEET:
    G = f"Leg{key}_Grp"
    sx = 1 if x > 0 else -1
    dk.vox(f"Leg{key}", G, C, (x - 33, y - 44, 22), (x + 33, y + 44, 187), dk.union(dk.box(x - 28, x + 28, y - 36, y + 34, 84, 180), dk.box(x - 24, x + 24, y - 24, y + 26, 22, 100)), lambda a, b, z, n, x=x: "b" if z < 56 and cell(C, a, b, z) > 0.25 else "g_dd" if cell(C * 2, a, b, z, 5) > 0.88 else "g_lt" if n[2] > 0.5 else "g", jitter=0.02)
    mk.cbox(f"Paw{key}", (x, y - 12, 17), (62, 66, 34), "foot", G, ch=4, col_top="foot_lt")
    for i in range(3):
        mk.cbox(f"Fin{key}{i}", (x + (i - 1) * 21, y - 48, 13), (18, 34, 26), "foot", G, ch=3, col_top="foot_lt")
        mk.cbox(f"Cl{key}{i}", (x + (i - 1) * 21, y - 66, 9), (14, 14, 18), "claw", G, ch=3)
    for i, (a, L) in enumerate(((1.1, 58), (0.5, 44), (1.8, 40))):
        fk.plate(f"Tf{key}{i}", G, (x + 14 * sx, y + 22, 34 + i * 6), (0.35 * sx, 1, a), (sx, -0.3, 0.2), L, 22, "b", "b_lt", th=8)

# ---------------- AILES ----------------
for key, sx in (("L", 1), ("R", -1)):
    G = f"Wing{key}_Grp"
    R, E1, T = Vector((70 * sx, -60, 186)), Vector((150 * sx, -20, 312)), Vector((290 * sx, 120, 428))
    N = (E1 - R).cross(T - R)
    N = N if N.y < 0 else -N  # face avant
    N.normalize()
    W = [R, R.lerp(E1, 0.5) + Vector((10 * sx, 0, -6)), E1, E1.lerp(T, 0.45)]
    for i, (a, b, w0, w1) in enumerate(((W[0], W[1], 24, 26), (W[1], W[2], 26, 26), (W[2], W[3], 26, 23))):
        d = (b - a).normalized()
        s = d.cross(N)
        mk.hull(f"Arm{key}{i}", [tuple(p + s * x * w + N * q * 13) for p, w in ((a, w0), (b, w1)) for x in (-1, 1) for q in (-1, 1)], "g_dk", G, col_top="g_lt")
    down = Vector((0.25 * sx, 0.45, -1)).normalized()
    out = (T - E1).normalized()
    for i, (t, L, w) in enumerate(((0.9, 150, 32), (0.78, 142, 32))):  # rémiges blanches du bout
        fk.plate(f"Tip{key}{i}", G, E1.lerp(T, 0.36 - i * 0.02) - Vector((0, 0, 24 * i)), out + down * 0.16 * i, N, L, w, "w", "w_lt", th=9, wide=0.8)
    for i in range(9):  # grandes plumes bleues à bout blanc
        t = i / 8
        p = E1.lerp(T, 0.42 * (1 - t * 2)) if t < 0.5 else E1.lerp(R, (t - 0.5) * 1.8)
        d = out.lerp(down, 0.18 + 0.82 * t)
        L = 158 - 72 * t
        q = p - N * (4 + (i % 2) * 4)
        fk.plate(f"Bl{key}{i}", G, q, d, N, L, 32, "w", "w_lt", th=6, wide=0.8)
        fk.plate(f"Bm{key}{i}", G, q + N * 3, d, N, L * 0.84, 31, "b", "b_lt", th=6, wide=0.84)
        fk.plate(f"Bw{key}{i}", G, p + N * 6, d, N, L * 0.5, 30, "w" if i % 2 else "w_lt", "w_dk", th=7, wide=0.75)

# ---------------- QUEUE ----------------
G = "Tail_Grp"
mk.tube("TailA", [(0, 84, 164), (0, 122, 142), (0, 160, 96), (0, 206, 74), (0, 236, 78)], [15, 13, 11, 10, 9], "g", G, sides=6, sub=2, col2="g_dk", smooth=False)
for i, (a, b, L, c) in enumerate(((0, 0.05, 104, "g_dk"), (0.42, 0.1, 86, "b"), (-0.42, 0.1, 86, "b"), (0.8, 0.25, 66, "g"), (-0.8, 0.25, 66, "g"), (0, 0.75, 72, "g"), (0.25, 0.5, 74, "b"), (-0.25, 0.5, 74, "b"), (0, -0.4, 60, "b"))):
    fk.plate(f"Tl{i}", G, (0, 218, 80), (a, 1, b), (0, -b, 1), L, 32, c, "g_lt" if c != "b" else "b_lt", th=11)
for sx in (1, -1):  # croissants de vent
    P = [Vector(((148 + 40 * math.cos(a)) * sx, -70 + 20 * math.sin(a), 48 + 36 * math.sin(a))) for a in [math.radians(q) for q in (100, 65, 30, -5, -40, -75, -105)]]
    mk.tube(f"Wind{sx}", [tuple(p) for p in P], [1.5, 6, 10, 12, 10, 6, 1.5], "w", "Wind_Grp", sides=5, sub=2, glow="wind")
wk.run(OUT, "gale_gryph.blend", RENDER, ANIM, "Head_Grp", fk.LEGS, ("Tail_Grp",), amp=18, wings=(("WingL_Grp", -10), ("WingR_Grp", 10)), glow="eye", fx="wind")
