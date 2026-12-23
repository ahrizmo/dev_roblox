"""Constellation-Seraph (Mythique, Îles célestes) : séraphin de nuit étoilée, quatre ailes tracées de constellations, orbites d'or.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_constellation_seraph.py -- --out assets\\monsters\\constellation_seraph [--norender] [--noanim]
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

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/constellation_seraph")
HEX = {"nav": "20264a", "nav_lt": "2e3866", "nav_dk": "161a36", "fea": "34436f", "fea_lt": "56709a", "fea_b": "7d9cba", "gold": "e8c878", "gold_dk": "b08c48", "edge": "c9a878"}
GLOW = {"star": ("fff0c0", 1.6), "line": ("ffcf6a", 1.2)}
mk.setup("ConstellationSeraph", HEX, GLOW, px_height=470, height=4.0, texel=0.05, seed=24)
rnd = random.Random(9)
C = 10
mk.group("Torso_Grp", (0, 0, 220))
mk.group("Head_Grp", (0, 0, 296))
mk.group("Legs_Grp", (0, 0, 150))
mk.group("Tail_Grp", (0, 40, 190))
for key, sx in (("L", 1), ("R", -1)):
    mk.group(f"Arm{key}_Grp", (76 * sx, 0, 286), "Torso_Grp")
    mk.group(f"Wing{key}_Grp", (40 * sx, 44, 250))
    mk.group(f"Low{key}_Grp", (36 * sx, 46, 190), f"Wing{key}_Grp")
mk.group("Halo_Grp", (0, 0, 420), "Head_Grp")
mk.group("Orbit_Grp", (0, 0, 236))


def night(x, y, z, n):
    r = cell(C, x, y, z, 2)
    if r > 0.978:
        return "star"
    q = cell(C, x, y, z, 1)
    return "nav_lt" if q > 0.72 else "nav_dk" if q < 0.3 else "nav"


G = "Torso_Grp"
dk.vox("Trunk", G, C, (-90, -60, 130), (90, 60, 310), dk.union(dk.box(-56, 56, -40, 40, 200, 300), dk.box(-72, 72, -34, 34, 262, 296), dk.box(-46, 46, -36, 36, 140, 210)), night)
dk.vox("Skirt", "Legs_Grp", C, (-70, -50, 0), (70, 50, 170), dk.union(*[dk.box(-w, w, -d, d, z0, z1) for w, d, z0, z1 in ((44, 36, 104, 160), (36, 30, 70, 116), (26, 24, 40, 80), (16, 16, 16, 50), (8, 8, 0, 24))], dk.box(-52, -30, -20, 30, 90, 150), dk.box(30, 52, -20, 30, 90, 150)), night)
dk.vox("Train", "Tail_Grp", C, (-60, 30, 40), (60, 80, 210), dk.union(dk.box(-40, 40, 36, 60, 110, 200), dk.box(-24, 24, 40, 64, 70, 120), dk.box(-10, 10, 44, 64, 44, 80)), night)
dk.vox("Head", "Head_Grp", C, (-50, -50, 290), (50, 50, 390), dk.union(dk.box(-40, 40, -40, 40, 300, 366), dk.box(-30, 30, -30, 30, 290, 378), dk.box(-22, 32, -20, 34, 366, 386)), night)
for key, sx in (("L", 1), ("R", -1)):
    dk.vox(f"Arm{key}", f"Arm{key}_Grp", C, (min(sx * 60, sx * 110), -40, 130), (max(sx * 60, sx * 110), 40, 310), dk.union(dk.box(sx * 80 - 20, sx * 80 + 20, -26, 26, 160, 300), dk.box(sx * 82 - 14, sx * 82 + 14, -20, 20, 134, 170)), night)


def star4(name, grp, p, r, w, axis="xz"):
    """Étoile à quatre branches, longue verticalement."""
    x, y, z = p
    mk.hull(name + "V", [(x, y, z + r), (x, y, z - r * 1.15), (x - w, y, z), (x + w, y, z), (x, y - w * 0.8, z), (x, y + w * 0.8, z)], "star", grp, glow="star")
    mk.hull(name + "H", [(x - r * 0.72, y, z), (x + r * 0.72, y, z), (x, y, z + w), (x, y, z - w), (x, y - w * 0.7, z), (x, y + w * 0.7, z)], "star", grp, glow="star")


star4("Heart", G, (0, -52, 226), 62, 16)
star4("Face", "Head_Grp", (0, -44, 334), 18, 5)


def line(name, grp, a, b, w=4):
    a, b = Vector(a), Vector(b)
    mk.tube(name, [tuple(a), tuple(b)], w, "line", grp, sides=4, sub=1, smooth=False, glow="line")


def dot(name, grp, p, r=8):
    mk.cbox(name, tuple(p), (r, r, r), "star", grp, ch=0, glow="star", rot=(45, 0, 45))


chest = [(-60, -40, 292), (-34, -43, 268), (0, -44, 300), (34, -43, 268), (60, -40, 292), (46, -42, 206), (0, -44, 160), (-46, -42, 206)]
for i, (a, b) in enumerate(((0, 1), (1, 2), (2, 3), (3, 4), (3, 5), (5, 6), (6, 7), (7, 1))):
    line(f"ChL{i}", G, chest[a], chest[b], 2.6)
for i, p in enumerate(chest):
    dot(f"ChD{i}", G, p, 9)


def ring(name, grp, c, r, tilt, roll, w=5.5, stars=2, seed=1):
    """Orbite d'or inclinée avec ses étoiles."""
    n = 26
    a0, b0 = math.radians(tilt), math.radians(roll)
    pts = []
    for i in range(n + 1):
        a = i / n * math.tau
        x, y, z = r * math.cos(a), r * math.sin(a) * 0.8, 0
        y, z = y * math.cos(a0) - z * math.sin(a0), y * math.sin(a0) + z * math.cos(a0)
        x, z = x * math.cos(b0) - z * math.sin(b0), x * math.sin(b0) + z * math.cos(b0)
        pts.append((c[0] + x, c[1] + y, c[2] + z))
    mk.tube(name, pts, w, "line", grp, sides=5, sub=1, smooth=False, glow="line")
    for k in range(stars):
        star4(f"{name}S{k}", grp, pts[(seed * 5 + k * 9) % n], 22 - 6 * k, 6)


ring("HaloA", "Halo_Grp", (0, 0, 420), 84, 10, 9, stars=2, seed=1)
ring("HaloB", "Halo_Grp", (6, 0, 444), 70, -14, -12, stars=1, seed=3)
ring("OrbA", "Orbit_Grp", (0, 0, 250), 128, 10, 20, stars=1, seed=2)
ring("OrbB", "Orbit_Grp", (0, 0, 226), 134, 16, -20, stars=1, seed=4)

# ---------------- AILES : plumes en lames, bord doré, constellation posée devant ----------------
FE = ["..###..", ".#####.", ".#####.", "#######", "#######", "#######", ".#####.", ".#####."]


def feather(name, grp, p, d, N, L, w, col, tip):
    d, N = Vector(d).normalized(), Vector(N).normalized()
    s = d.cross(N).normalized()
    cells, n, W = {}, max(6, round(L / C)), 2 * max(1, round(w / C / 2)) + 1
    for j in range(n):
        t = j / (n - 1)
        hw = (W / 2) * (0.62 + 0.5 * math.sin(min(1, t * 1.15) * math.pi * 0.8)) if t < 0.8 else (W / 2) * (1 - (t - 0.8) / 0.2) + 0.4
        for i in range(W):
            if abs(i - (W - 1) / 2) <= hw:
                q = t + (noise(i, j, len(name)) - 0.5) * 0.35
                cells[(i, j)] = (tip if q > 0.62 else col if q > 0.25 else "nav", 12)
    dk.slab_cells(name, grp, cells, W, n, (tuple(Vector(p) + d * L / 2), tuple(s), tuple(d), tuple(N)), C, back={k: v[0] for k, v in cells.items()}, side="edge")


for key, sx in (("L", 1), ("R", -1)):
    G = f"Wing{key}_Grp"
    N = Vector((0.12 * sx, -1, 0.05))
    root = Vector((44 * sx, 52, 262))
    U = Vector((0.80 * sx, 0.16, 0.60)).normalized()
    # bras sombre de l'aile
    for i in range(9):  # rémiges, de l'épaule à la pointe
        t = i / 8
        p = root + U * (30 + 180 * t) + Vector((0, 4 + 5 * (i % 2), 0))
        a = math.radians(-52 + 92 * t)
        d = (math.cos(a) * sx, 0.12, math.sin(a))
        feather(f"Fa{key}{i}", G, p, d, N, 104 + 40 * math.sin(t * 2.6), 44, "fea", "fea_b" if i % 2 else "fea_lt")
    for i in range(8):  # couvertures sombres devant
        t = i / 7
        p = root + U * (4 + 190 * t) + Vector((0, -12 - 3 * (i % 2), 0))
        a = math.radians(-60 + 100 * t)
        feather(f"Fb{key}{i}", G, p, (math.cos(a) * sx, 0.05, math.sin(a)), N, 74 + 20 * math.sin(t * 3), 42, "nav_lt", "nav_lt" if i % 2 else "fea")
    q = [root + U * u + Vector((0, -26, v)) for u, v in ((8, 6), (70, 34), (140, 26), (214, 40), (176, -26), (104, -34), (40, -36), (120, -84), (196, -70))]
    for i, (a, b) in enumerate(((0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (5, 6), (6, 0), (1, 5), (2, 4), (5, 7), (4, 8), (7, 8))):
        line(f"WL{key}{i}", G, q[a], q[b], 2.8)
    for i, p in enumerate(q):
        dot(f"WD{key}{i}", G, p, 12 if i in (0, 3, 5) else 9)
    G = f"Low{key}_Grp"
    for i in range(6):
        t = i / 5
        a = math.radians(-78 + 62 * t)
        p = Vector((40 * sx, 58 + 5 * (i % 2), 196)) + Vector((26 * t * sx, 0, 14 * t))
        feather(f"Fc{key}{i}", G, p, (math.cos(a) * sx, 0.18, math.sin(a)), N, 150 - 22 * abs(t - 0.6), 40, "fea", "fea_b" if i % 2 else "fea_lt")
    q = [Vector((sx * x, 40, z)) for x, z in ((60, 184), (110, 150), (96, 110), (150, 132), (160, 170))]
    for i in range(4):
        line(f"LL{key}{i}", G, q[i], q[i + 1], 2.4)
    for i, p in enumerate(q):
        dot(f"LD{key}{i}", G, p, 9)
wk.run(OUT, "constellation_seraph.blend", RENDER, ANIM, "Head_Grp", None, wings=(("WingL_Grp", -14), ("WingR_Grp", 14)), sway=(("Legs_Grp", 7, 0, 1), ("ArmL_Grp", 6, 0, 1), ("ArmR_Grp", 6, 0, 1)), spin=("Halo_Grp", "Orbit_Grp"), glow="star", fx="line")
