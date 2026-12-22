"""Sandstorm-Scorpion (Légendaire) : scorpion de roche rouge à veines de lave, dard d'obsidienne, pris dans une tempête de sable.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_sandstorm_scorpion.py -- --out assets\\monsters\\sandstorm_scorpion [--norender] [--noanim]
Coordonnées en pixels de la planche agrandie 2 fois (mesh_kit, desert_kit) ; exporté par export_monster_mesh.py.
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import desert_kit as dk  # noqa: E402
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
from desert_kit import cell, noise, prism  # noqa: E402
from mathutils import Vector  # noqa: E402
from voxel_kit import k  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/sandstorm_scorpion")

HEX = {
    "red": "b0532f", "red_lt": "cb6c42", "red_dk": "8a3c24", "red_dp": "632a1c", "obs": "2f2733", "obs_lt": "473c4e", "obs_dk": "1f1a24", "sand": "e2c48a", "sand_lt": "efd9a6", "sand_dk": "c8a468", "ink": "120d10",
}
GLOW = {"lava": ("ffa21e", 1.7), "lava_dk": ("ff7a14", 1.3), "fx_sand": ("f0d08a", 0.6)}
mk.setup("SandstormScorpion", HEX, GLOW, px_height=540, height=3.8, texel=0.055, seed=41)
rnd = random.Random(22)
mk.group("Torso_Grp", (0, 40, 200))
mk.group("Head_Grp", (0, -60, 210))
TAIL = [(0, 158, 262), (0, 176, 318), (0, 178, 372), (0, 150, 426), (0, 98, 456), (0, 40, 458), (0, -14, 432)]
for i in range(6):
    mk.group(f"Tail{i}_Grp", TAIL[i], f"Tail{i - 1}_Grp" if i else None)
mk.group("Storm_Grp", (0, 70, 260))
mk.group("Dust_Grp", (0, 40, 40))
LEGS = {"FL": (1, 10), "FR": (-1, 10), "ML": (1, 74), "MR": (-1, 74), "BL": (1, 132), "BR": (-1, 132)}
for key, (sx, y) in LEGS.items():
    mk.group(f"Leg{key}_Grp", (62 * sx, y, 196))
for key, sx in (("L", 1), ("R", -1)):
    mk.group(f"Claw{key}_Grp", (78 * sx, -56, 206))


def red(i=0):
    return ("red", "red_dk", "red")[i % 3], ("red_lt", "red", "red_lt")[i % 3]


def rock(name, c, s, grp, i=0, rot=(0, 0, 0), ch=5, taper=(0.92, 0.92)):
    a, b = red(i)
    mk.cbox(name, c, s, a, grp, rot=rot, ch=ch, col_top=b, taper=taper)


# ---------------- ABDOMEN EN PLAQUES ----------------
G = "Torso_Grp"
for i in range(7):
    t = i / 6
    y, z = -36 + 32 * i, 212 + 9 * i
    w = (152, 164, 162, 150, 134, 116, 96)[i]
    mk.cbox(f"Under{i}", (0, y, z - 34), (w * 0.86, 36, 56), "obs", G, ch=4, col_top="obs_lt")
    rock(f"Plate{i}", (0, y, z + 6), (w, 27, 44), G, i, rot=(-9, 0, 0), taper=(0.78, 0.9))
    rock(f"Ridge{i}", (0, y + 2, z + 34), (w * 0.5, 23, 26), G, i + 1, rot=(-14, 0, 0), taper=(0.7, 0.7))
    if i % 2 == 0 and i < 6:
        for sx in (1, -1):
            rock(f"Spur{i}{sx}", (sx * w * 0.34, y + 4, z + 32), (22, 20, 22), G, i, rot=(-16, 16 * sx, 0), taper=(0.5, 0.5))
    for sx in (1, -1):
        mk.cbox(f"Side{i}{sx}", (sx * w * 0.47, y, z - 14), (16, 25, 30), "red_dp", G, ch=3, col_top="red_dk")
        if i in (3, 5):
            mk.cbox(f"Vein{i}{sx}", (sx * (w * 0.47 + 8), y, z - 12), (4, 9, 22), "lava", G, ch=0, glow="lava")

# ---------------- TÊTE ----------------
G = "Head_Grp"
rock("Skull", (0, -86, 206), (150, 80, 56), G, 0, taper=(0.86, 0.86))
rock("SkullT", (0, -78, 240), (112, 70, 26), G, 2, rot=(-6, 0, 0), taper=(0.8, 0.8))
rock("Crest", (0, -64, 258), (54, 44, 20), G, 1, rot=(-10, 0, 0), taper=(0.7, 0.7))
mk.cbox("Face", (0, -122, 196), (132, 22, 36), "obs", G, ch=3)
rock("Brow", (0, -128, 222), (136, 28, 18), G, 2, rot=(14, 0, 0))
mk.cbox("Maw", (0, -132, 172), (52, 18, 44), "ink", G, ch=3)
for sx in (1, -1):
    mk.cbox(f"Eye{sx}", (38 * sx, -136, 204), (30, 8, 13), "lava", G, ch=0, rot=(0, -14 * sx, 0), glow="lava")
    mk.cbox(f"Eye2{sx}", (72 * sx, -116, 206), (8, 22, 12), "lava", G, ch=0, glow="lava")
    rock(f"Cheek{sx}", (58 * sx, -128, 178), (34, 34, 30), G, 1)
    rock(f"Mand{sx}", (38 * sx, -146, 154), (26, 28, 58), G, 0, rot=(12, 6 * sx, 0), taper=(1.1, 1.1))
    rock(f"MandT{sx}", (34 * sx, -152, 124), (18, 20, 24), G, 2, rot=(12, 10 * sx, 0), taper=(1.3, 1.3))
    rock(f"Horn{sx}", (44 * sx, -84, 262), (24, 26, 28), G, 2, rot=(-20, 14 * sx, 0), taper=(0.45, 0.5))

# ---------------- PINCES ----------------
for key, sx in (("L", 1), ("R", -1)):
    g = f"Claw{key}_Grp"
    mk.cbox(f"Sho{key}", (92 * sx, -58, 200), (52, 44, 44), "obs", g, ch=6, col_top="obs_lt")
    rock(f"Arm{key}", (136 * sx, -62, 214), (66, 54, 52), g, 1, rot=(0, 14 * sx, 12 * sx), ch=7)
    mk.cbox(f"Elb{key}", (180 * sx, -76, 172), (50, 48, 60), "obs", g, ch=6)

    def P(x, y, z):  # repère de la pince : tournée vers l'avant et le bas
        r = Vector((x, y, z))
        a, b = math.radians(24), math.radians(-10 * sx)
        r = Vector((r.x, r.y * math.cos(a) - r.z * math.sin(a), r.y * math.sin(a) + r.z * math.cos(a)))
        r = Vector((r.x * math.cos(b) - r.y * math.sin(b), r.x * math.sin(b) + r.y * math.cos(b), r.z))
        return tuple(r + Vector((204 * sx, -112, 112)))

    R = (24, 0, -10 * sx)

    def piece(nm, c, s, i, taper=(0.86, 0.9), dark=False, ch=8):
        c, s = (c[0] * 1.2, c[1], c[2]), (s[0] * 1.22, s[1], s[2])
        if dark:
            mk.cbox(nm + key, P(*c), s, "obs", g, rot=R, ch=ch, col_top="obs_lt")
        else:
            rock(nm + key, P(*c), s, g, i, rot=R, ch=ch, taper=taper)

    piece("Palm", (0, 14, 0), (112, 108, 92), 0)
    piece("PalmB", (6 * sx, 52, 6), (122, 44, 84), 1)
    piece("PalmT", (0, 6, 50), (88, 92, 26), 2, taper=(0.74, 0.74))
    piece("PalmR", (0, 46, 56), (70, 26, 24), 1, taper=(0.6, 0.7))
    piece("Inner", (-6 * sx, -26, -22), (86, 70, 50), 0, dark=True)
    piece("FingO", (30 * sx, -66, -4), (52, 74, 58), 2)
    piece("FingO2", (28 * sx, -112, -12), (42, 46, 44), 0)
    piece("FingO3", (22 * sx, -142, -20), (28, 32, 30), 2, ch=6)
    piece("FingI", (-34 * sx, -58, -8), (36, 62, 44), 1)
    piece("FingI2", (-32 * sx, -96, -16), (28, 36, 34), 2, ch=6)
    for i, (x, y) in enumerate(((-26, 34), (-14, 24), (-4, 28), (8, 18), (18, 22), (28, 10), (28, -2))):  # veine de lave
        mk.cbox(f"Lava{key}{i}", P(x * sx, y - 14, 63 if y > 0 else 60), (14, 13, 6), "lava" if i % 3 else "lava_dk", g, rot=R, ch=0, glow="lava" if i % 3 else "lava_dk")
    for i, (y, z) in enumerate(((20, 14), (8, 4), (-4, 10), (-16, 0))):
        mk.cbox(f"LavaS{key}{i}", P(68 * sx, y, z), (7, 13, 12), "lava", g, rot=R, ch=0, glow="lava")

# ---------------- PATTES ----------------
for key, (sx, y0) in LEGS.items():
    g = f"Leg{key}_Grp"
    dy, out = {"F": (-14, 176), "M": (30, 206), "B": (70, 196)}[key[0]]
    pts = [Vector((66 * sx, y0, 192)), Vector((112 * sx, y0 + dy * 0.35, 226)), Vector((160 * sx, y0 + dy * 0.75, 186)), Vector(((out + 8) * sx, y0 + dy, 104)), Vector((out * sx, y0 + dy * 1.1, 0))]
    for i, (th, col) in enumerate(((36, None), (42, None), (36, None), (24, "obs"))):
        a, b = pts[i], pts[i + 1]
        q = (b - a).to_track_quat("Z", "Y").to_euler()
        r = tuple(math.degrees(v) for v in q)
        L = (b - a).length
        if col:
            mk.cbox(f"Tip{key}", tuple((a + b) / 2), (th, th, L), "obs_dk", g, rot=r, ch=4, taper=(0.45, 0.45))
            mk.cbox(f"TipT{key}", tuple(a.lerp(b, 0.12)), (th + 6, th + 6, L * 0.3), "obs", g, rot=r, ch=4, col_top="obs_lt")
        else:
            mk.cbox(f"Seg{key}{i}", tuple((a + b) / 2), (th, th, L * 0.92), "red_dk" if i == 0 else "red", g, rot=r, ch=6, col_top="red_lt" if i == 1 else "red")

# ---------------- QUEUE ET DARD ----------------
for i in range(6):
    g = f"Tail{i}_Grp"
    a, b = Vector(TAIL[i]), Vector(TAIL[i + 1])
    r = tuple(math.degrees(v) for v in (b - a).to_track_quat("Z", "Y").to_euler())
    L, w = (b - a).length, 76 - i * 3
    mk.cbox(f"TJoint{i}", tuple(a), (w * 0.72, w * 0.72, 30), "obs", g, rot=r, ch=6)
    rock(f"TSeg{i}", tuple((a + b) / 2), (w, w * 0.94, L * 0.8), g, i, rot=r, ch=7, taper=(1.04, 1.04))
    out = ((a + b) / 2 - Vector((0, 60, 340))).normalized()
    if i in (1, 2, 3):
        mk.cbox(f"TSpike{i}", tuple((a + b) / 2 + out * w * 0.58), (20, 22, 34), "obs", g, rot=tuple(math.degrees(v) for v in out.to_track_quat("Z", "Y").to_euler()), ch=3, taper=(0.3, 0.3))
    if i in (2, 3, 4):
        for sx in (1, -1):
            mk.cbox(f"TLava{i}{sx}", tuple((a + b) / 2 + Vector((sx * w * 0.51, 0, 0))), (5, 14, 20), "lava", g, rot=r, ch=0, glow="lava")
g = "Tail5_Grp"
rock("StCap", (0, -26, 446), (64, 50, 50), g, 2, rot=(20, 0, 0))
rock("StCrest", (0, -6, 478), (40, 40, 26), g, 1, rot=(-16, 0, 0), taper=(0.5, 0.6))
for i, (y, z, w, d, h, rx) in enumerate(((-52, 416, 60, 60, 60, 24), (-74, 380, 50, 50, 46, 12), (-84, 344, 34, 36, 42, 4), (-82, 310, 18, 22, 42, -8))):
    mk.cbox(f"Sting{i}", (0, y, z), (w, d, h), "obs" if i % 2 == 0 else "obs_dk", g, rot=(rx, 0, 0), ch=6 if i < 3 else 4, taper=(1.1, 1.1) if i else (0.95, 0.95), col_top="obs_lt")
for i, (y, z) in enumerate(((-34, 420), (-34, 404), (-46, 404), (-46, 388), (-58, 388), (-58, 372))):
    for sx in (1, -1):
        mk.cbox(f"StLava{i}{sx}", (sx * (31 - i * 0.6), y, z), (5, 12, 15), "lava" if i % 2 else "lava_dk", g, ch=0, glow="lava" if i % 2 else "lava_dk")

# ---------------- TEMPÊTE DE SABLE ----------------
S = ["sand_lt", "sand_lt", "sand", "sand_lt"]


def orbit(r0, r1, z0, z1, a0, a1, cy, n=12):
    out = []
    for i in range(n + 1):
        t = i / n
        a = math.radians(a0 + (a1 - a0) * t)
        r = r0 + (r1 - r0) * t
        out.append((math.sin(a) * r, cy - math.cos(a) * r, z0 + (z1 - z0) * t))
    return out


dk.ribbon("StA", "Storm_Grp", orbit(110, 168, 200, 312, -60, 200, 70), 13, 15, 20, S, crumbs=16, seed=3)
dk.ribbon("StB", "Storm_Grp", orbit(160, 120, 250, 330, 215, 330, 70, 8), 13, 13, 16, S, crumbs=8, seed=5)
dk.ribbon("DsA", "Dust_Grp", orbit(250, 262, 16, 110, 100, 215, 40), 14, 15, 18, S, crumbs=14, seed=7)
dk.ribbon("DsB", "Dust_Grp", orbit(262, 250, 90, 14, -62, 30, 40, 8), 14, 14, 18, S, crumbs=8, seed=9)
dk.ribbon("DsC", "Dust_Grp", orbit(250, 266, 14, 84, 240, 292, 40, 7), 14, 15, 18, S, crumbs=10, seed=11)

vk.ground()
# ---------------- ANIMATIONS ----------------
fx = vk.fx_burst("FX_Sand", (0, -1.9, 0.5), 22, 0.1, "fx_sand", radius=1.0, spread_z=0.4, seed=2)
dk.anim_walk({"LegFL_Grp": 0, "LegMR_Grp": 0.05, "LegBL_Grp": 0.1, "LegFR_Grp": 0.5, "LegML_Grp": 0.55, "LegBR_Grp": 0.6}, amp=16, bob=0.04)
for i in range(6):
    dk.anim_sway(f"Tail{i}_Grp", "Idle", 4, axis=0, turns=1)
    for f, a in ((0, 0), (10, -5), (17, 14), (24, 10), (40, 0)):
        k(f"Tail{i}_Grp", "Attack", f, rot=(a, 0, 0))
dk.anim_spin("Storm_Grp")
dk.anim_spin("Dust_Grp", turns=-1)
for key, sx in (("L", 1), ("R", -1)):
    dk.anim_sway(f"Claw{key}_Grp", "Idle", 8 * sx, axis=2)
dk.anim_hook("Head_Grp", 0.5)
dk.anim_attack("Head_Grp", lunge=0.4, fx=fx, glow="lava", dip=8)
mk.done(OUT, "sandstorm_scorpion.blend", RENDER, ANIM)
