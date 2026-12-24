"""Glacier-Ram (Peu commun, Montagnes glacées) : bélier à la toison de neige taillée, grandes cornes de glace enroulées).

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_glacier_ram.py -- --out assets\\monsters\\glacier_ram [--norender] [--noanim]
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

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/glacier_ram")
HEX = {"w": "e6e3e8", "w_lt": "f6f4f6", "w_dk": "c3c0cc", "w_dd": "a9a7b6", "w_b": "cfe2e8", "sl": "5a617c", "sl_lt": "737b96", "sl_dk": "3b4159", "hoof": "323850", "hoof_lt": "4a516e", "blk": "14151d", "ice": "8fd2e4", "ice_lt": "bdeaf2", "ice_dk": "5fb0cc", "band": "3f86a4", "cry": "a9d8e2", "cry_lt": "d6f2f6"}
GLOW = {"eye": ("38d6f6", 1.6), "glint": ("e8fdff", 1.2), "frost": ("bff0ff", 1.0)}
mk.setup("GlacierRam", HEX, GLOW, px_height=490, height=3.6, texel=0.05, seed=63, grain=0.12)
mk.group("Torso_Grp", (0, 30, 230))
mk.group("Head_Grp", (0, -130, 320))
for key, x, y in (("FL", 78, -76), ("FR", -78, -76), ("BL", 78, 150), ("BR", -78, 150)):
    mk.group(f"Leg{key}_Grp", (x, y, 150))
mk.group("Tail_Grp", (0, 226, 250))
G = "Torso_Grp"
mk.hull("Core", [(x * a, y, z) for x in (-1, 1) for a, y, z in ((90, -170, 130), (90, 210, 130), (128, -140, 200), (128, 200, 200), (128, -130, 330), (124, 190, 310), (70, -110, 390), (70, 170, 360))], "w_dd", G, col_top="w")


def wool(name, p, w, h, yaw, r, tilt=-8, d=44):
    t = min(1, max(0, (p[2] - 150) / 220))
    top = mk.mix("w", "w_lt", t)
    fk.tuft(name, G, p, w, h, yaw, mk.shade(top, 0.97 + 0.06 * noise(*p)), mk.mix("w_dk", "w", t), d=d, tilt=tilt, point=0.16)


# rangs de flocons de laine sur les flancs, le poitrail et la croupe (du bas vers le haut)
for r, (z, out, h) in enumerate(((214, 116, 104), (274, 126, 108), (334, 122, 104), (386, 96, 92))):
    for i in range(6):
        y = -140 + i * 66 + (r % 2) * 30
        if y > 214:
            continue
        for sx in (1, -1):
            wool(f"Fl{r}{i}{sx}", ((out + 6 * ((i + r) % 2)) * sx, y, z - (26 if y > 120 else 0) * (r > 1) + 10 * noise(i, r)), 80, h * (0.92 + 0.3 * noise(i, r, sx)), 90 * sx, r)
    for i in range(3 + (r % 2)):
        u = i - (2 + (r % 2)) / 2
        wool(f"Rp{r}{i}", (u * 74, 206 - abs(u) * 14, z - (24 if r > 1 else 0)), 84, h * (0.95 + 0.2 * noise(i, r, 8)), 180 + u * 14, r)
for r, (z, y, h) in enumerate(((180, -172, 90), (226, -186, 112), (268, -190, 112))):  # poitrail
    for i in range(5):
        u = i - 2
        wool(f"Ch{r}{i}", (u * 56 + (r % 2) * 16 - 8, y + abs(u) * 20, z + abs(u) * 8), 66, h * (1.12 if u == 0 else 0.95), u * 24, r)
for r, z in ((0, 396), (1, 414)):  # dessus du dos, en gros blocs
    for i in range(5):
        for j in range(2 if r == 0 else 1):
            x = (j - 0.5) * 104 if r == 0 else 0
            y = -96 + i * 68
            fk.lump(f"Top{r}{i}{j}", G, (x, y, z - max(0, y - 40) * 0.22), (112, 92, 60), "w", "w_lt", seed=i + r * 3)
for i, (x, y, z, s) in enumerate(((150, 0, 330, 44), (146, -40, 262, 40), (144, 164, 262, 46), (150, 84, 300, 30))):  # éclats de glace pris dans la laine
    fk.icicle(f"Cr{i}", G, (x - 8, y, z), (0.8, 0.2, 0.5), s, s * 0.42, ("cry", "cry", "cry_lt"), sides=4, sym=True)
mk.hull("ChestIce", [(x, -222, z) for x, z in ((-26, 196), (26, 196), (0, 168), (0, 184))] + [(0, -204, 190)], "cry", G, col_top="cry_lt")

# ---------------- PATTES ----------------
for key, sx in (("L", 1), ("R", -1)):
    for bk, y in (("F", -84), ("B", 150)):
        G = f"Leg{bk}{key}_Grp"
        cx = 78 * sx
        mk.cbox(f"Shin{bk}{key}", (cx, y, 74), (66, 72, 120), "w_dk", G, ch=10, col_top="w")
        mk.hull(f"Hoof{bk}{key}", [(cx + x * w, y + q, z) for x in (-1, 1) for w, q, z in ((44, -60, 0), (44, 34, 0), (36, -40, 44), (36, 30, 46))], "hoof", G, col_top="hoof_lt")
        mk.cbox(f"Cleft{bk}{key}", (cx, y - 48, 18), (8, 24, 40), "blk", G, ch=0, rot=(-22, 0, 0))
        for r, (z, w, h, out) in enumerate(((92, 44, 52, 0), (146, 52, 72, 10))):
            for i in range(8):
                a = (i + r * 0.5) / 8 * math.tau
                fk.tuft(f"Cuf{bk}{key}{r}{i}", G, (cx + math.sin(a) * (36 + out), y - math.cos(a) * (38 + out), z), w * 0.92, h, math.degrees(a), "w", "w_dk", d=22, tilt=-10, point=0.12)

# ---------------- TÊTE ----------------
G = "Head_Grp"
mk.cbox("Skull", (0, -170, 316), (150, 104, 130), "sl", G, ch=12, col_top="sl_lt")
mk.cbox("Muzzle", (0, -232, 276), (76, 72, 66), "sl", G, ch=8, col_top="sl_lt")
mk.cbox("Jaw", (0, -228, 236), (62, 60, 26), "sl_dk", G, ch=6)
mk.hull("Nose", [(x, y, z) for x, z in ((-24, 302), (24, 302), (-22, 292), (22, 292), (0, 276)) for y in (-271, -262)], "blk", G)
mk.cbox("Phil", (0, -269, 268), (5, 4, 28), "blk", G, ch=0)
mk.cbox("Lip", (0, -266, 252), (66, 6, 4), "blk", G, ch=0)
for sx in (1, -1):
    mk.cbox(f"Sock{sx}", (54 * sx, -223, 314), (54, 12, 46), "blk", G, ch=4, rot=(0, 10 * sx, 0))
    mk.cbox(f"Eye{sx}", (52 * sx, -229, 314), (40, 10, 34), "eye", G, ch=6, glow="eye", rot=(0, 10 * sx, 0))
    mk.cbox(f"Gl{sx}", (45 * sx, -235, 321), (10, 4, 13), "glint", G, ch=2, glow="glint")
    fk.tuft(f"Brow{sx}", G, (100 * sx, -222, 362), 36, 92, 0, "w_lt", "w", d=50, roll=70 * sx, point=0.2)
    mk.hull(f"Ear{sx}", [(x * sx, y, z) for x, y, z in ((70, -130, 366), (70, -126, 334), (150, -118, 374), (164, -112, 346), (150, -110, 324), (70, -108, 350), (150, -98, 350))], "sl_dk", G, col_top="sl")
    for i, (x, y, z, w, h) in enumerate(((96, -186, 296, 66, 74), (92, -160, 356, 64, 72), (104, -140, 312, 62, 90), (84, -200, 254, 60, 74), (58, -206, 366, 58, 60))):
        fk.lump(f"Ck{sx}{i}", G, (x * sx, y, z), (w, w * 0.8, h), "w", "w_lt", seed=i)
for i, (x, y, z, w, h) in enumerate(((0, -208, 386, 72, 82), (40, -196, 398, 62, 70), (-40, -196, 398, 62, 70), (0, -176, 432, 78, 70), (52, -150, 420, 70, 66), (-52, -150, 420, 70, 66), (0, -124, 440, 92, 66), (0, -90, 416, 110, 70))):
    fk.lump(f"Crown{i}", G, (x, y, z), (w, w * 0.85, h), "w", "w_lt", seed=i)
fk.tuft("Fore", G, (0, -220, 402), 58, 78, 0, "w_lt", "w", d=34, tilt=-10, point=0.1)
for sx in (1, -1):  # cornes : segments de glace taillés, joints sombres
    P = []
    for i in range(10):
        t = i / 9
        a = math.radians(158 - 312 * t)
        q = 78 - 8 * t
        x = 54 + 92 * min(1, t * 2.6) + 36 * t + (34 * max(0, t - 0.86) / 0.14)
        P.append(Vector((x * sx, -88 - math.cos(a) * q * -1, 372 + math.sin(a) * q)))
    P[-1] += Vector((10 * sx, -14, 26))
    rad = [39, 42, 43, 43, 41, 39, 36, 31, 24, 6]
    mk.tube(f"Core{sx}", [tuple(p) for p in P], [r * 0.86 for r in rad], "band", G, sides=6, sub=1, smooth=False)
    for i in range(9):
        a, b = P[i].lerp(P[i + 1], 0.06), P[i].lerp(P[i + 1], 0.9)
        d = (P[min(i + 2, 9)] - P[max(i - 1, 0)]).normalized()
        s = Vector((1, 0, 0))
        s = (s - d * s.dot(d)).normalized()
        u = s.cross(d)
        pts = []
        for p, r in ((a, rad[i]), (b, rad[i + 1])):
            for j in range(8):
                g = (j + 0.5) / 8 * math.tau
                pts.append(tuple(p + s * math.cos(g) * r * 1.04 + u * math.sin(g) * r * 1.04))
        mk.hull(f"Seg{sx}{i}", pts, mk.shade("ice" if i % 2 else "ice_dk", 1.04), G, col_top="ice_lt")
        if i in (1, 2, 4, 6):
            o = (a + b) / 2 - Vector((0, -88, 372))
            o = Vector((0.5 * sx, o.y + 88 * 0, o.z)).normalized()
            q = ((a + b) / 2 - Vector((a.x, -88, 372))).normalized()
            fk.icicle(f"Sp{sx}{i}", G, (a + b) / 2 + q * rad[i] * 0.8 + Vector((8 * sx, 0, 0)), q + Vector((0.4 * sx, 0, 0)), 30, 11, ("ice", "ice", "ice_lt"), sides=4)

G = "Tail_Grp"
for i, (x, y, z, s) in enumerate(((0, 238, 276, 58), (26, 254, 250, 50), (-26, 254, 250, 50), (0, 268, 230, 54), (0, 272, 262, 46), (18, 256, 222, 40), (-18, 256, 222, 40))):
    fk.lump(f"Tl{i}", G, (x, y, z), (s, s, s), "w", "w_lt", seed=i)
wk.run(OUT, "glacier_ram.blend", RENDER, ANIM, "Head_Grp", fk.LEGS, ("Tail_Grp",), amp=16, glow="eye", fx="frost")
