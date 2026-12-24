"""Sand-Puff (Commun) : gerboise ronde du désert, immenses oreilles roses, queue terminée par un pompon de paille.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_sand_puff.py -- --out assets\\monsters\\sand_puff [--norender] [--noanim]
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

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/sand_puff")

HEX = {
    "fur": "e2aa58", "fur_lt": "efc476", "fur_dk": "c98843", "spot": "b06a32", "cream": "ece0cc", "cream_dk": "d8c6ac", "paw": "c98650", "paw_dk": "a8683c",
    "pink": "dd9a86", "pink_dk": "c27866", "blush": "ec9a62", "nose": "d2666a", "puff": "e6cf9c", "puff_dk": "c9a66c",
}
GLOW = {"fx_sand": ("f0d08a", 0.5)}
mk.setup("SandPuff", HEX, GLOW, px_height=485, height=2.5, texel=0.05, seed=11)
rnd = random.Random(4)
mk.group("Torso_Grp", (0, 20, 60))
mk.group("Head_Grp", (0, -30, 170))
mk.group("EarL_Grp", (85, 0, 300), "Head_Grp")
mk.group("EarR_Grp", (-85, 0, 300), "Head_Grp")
mk.group("ArmL_Grp", (105, -75, 105))
mk.group("ArmR_Grp", (-105, -75, 105))
mk.group("LegL_Grp", (105, 60, 80))
mk.group("LegR_Grp", (-105, 60, 80))
mk.group("Tail_Grp", (0, 140, 110))
mk.group("Puff_Grp", (0, 290, 150), "Tail_Grp")


def fur(x, y, z, n):
    r = cell(11, x + 7, y, z)
    if n.y > -0.3 and z > 120 and cell(16, x, y + 5, z) > 0.86:
        return "spot" if r > 0.5 else "fur_dk"
    if n.y > -0.3 and 0.80 < cell(12, x, y, z + 3) < 0.84:
        return "fur_lt"
    return mk.mix("fur_dk", "fur_lt", min(1, max(0, 0.15 + z / 420)) + 0.1 * (r - 0.5))


def body(x, y, z, n):
    if n.z < -0.5:
        return "cream_dk"
    if n.y < -0.2 and abs(x) < 118 and z < 150:
        return "cream" if z > 55 else "cream_dk"
    if z < 62 + 14 * cell(22, x + y, 1) and y < 60 or (y > 60 and z < 96 + 22 * cell(24, x, 2)):
        return "cream"
    return fur(x, y, z, n)


G = "Torso_Grp"
prism("Body", G, [(32, dk.ngon(92, 78, 5)), (60, dk.ngon(134, 108, 10)), (110, dk.ngon(156, 128, 25)), (180, dk.ngon(160, 126, 32)), (240, dk.ngon(150, 108, 28)),
                  (290, dk.ngon(122, 82, 15)), (318, dk.ngon(86, 52, 5))], body, px=11)
for sx in (1, -1):  # cuisse ronde en relief
    ring = [(sx * (166 if i % 2 else 170), y, z) for i, (y, z) in enumerate(((-18, 88), (-30, 170), (2, 226), (40, 236), (104, 196), (118, 150), (92, 78), (30, 62)))]
    mk.hull(f"Haunch{sx}", [(sx * 118, y, z) for _, y, z in ring] + [(sx * 176, 10 + (y - 10) * 0.82, 145 + (z - 145) * 0.82) for _, y, z in ring] + ring, "fur_dk", G, col_top="fur_lt")
    for i in range(12):
        y, z = -6 + 11 * rnd.randrange(0, 9), 120 + 11 * rnd.randrange(0, 7)
        mk.cbox(f"HSpot{sx}{i}", (sx * 175.5, y, z), (2.4, 11, 11), ("cream", "fur_lt", "spot", "fur_dk")[0 if y < 40 and i % 3 else i % 4], G, ch=0)

# ---------------- TÊTE ----------------
G = "Head_Grp"
FX, FY, CX, CY = 36, -152, 134, -104


def hring(s=1.0, dy=0):
    return [(-FX * s, FY + dy), (FX * s, FY + dy), (CX * s, CY + dy), (CX * s, -26), (104 * s, 14), (-104 * s, 14), (-CX * s, -26), (-CX * s, CY + dy)]


def face(x, y, z, n):
    if n.z < -0.5:
        return "cream"
    if n.y < -0.3:
        if z < 150 and abs(x) < 44 - (150 - z) * 0.2:
            return "cream"
        if z < 176 and abs(x) > 88 and z > 154:
            return "blush"
        if 262 < z < 285 and abs(abs(x) - 22) < 14:
            return "fur_lt"
        return mk.mix("fur", "fur_lt", 0.25 + 0.6 * cell(22, x, z) * (z > 200))
    return fur(x, y, z, n)


prism("Skull", G, [(128, hring(0.95, 10)), (140, hring(1.07, -4)), (188, hring(1.07, -4)), (200, hring(1.0)), (292, hring(0.99)), (318, hring(0.92, 12)), (336, hring(0.78, 34))],
      face, px=11)
B, D, A, Y, W = "2a1212", "4a2118", "9a4a1c", "eb9a30", "fdf6f2"
EYE = ["..BBBBB.", ".BBDDDBB", "BDWWDDDB", "BDWWDDDB", "BDDDDDAB", "BDDDDDAB", "BAAYYAAB", "BBYYYYBB", ".BBBBBB."]
dk.decal("Eye", G, (FX, FY), (CX, CY), 178, EYE, {"B": B, "D": D, "A": A, "Y": Y, "W": W}, 10.6, start=4, out=2)
mk.cbox("Muzzle", (0, FY - 6, 168), (58, 26, 42), "cream", G, ch=5, col_top="fur_lt")
mk.cbox("Nose", (0, FY - 18, 182), (38, 10, 13), "nose", G, ch=2)
mk.cbox("NoseLow", (0, FY - 18, 171), (14, 9, 10), "nose", G, ch=0)
mk.cbox("Lip", (0, FY - 17, 158), (12, 8, 14), "paw_dk", G, ch=0)
for i, (x, y, z, s) in enumerate(((0, -96, 345, 24), (0, -118, 334, 24), (-22, -100, 338, 20), (22, -104, 338, 20), (0, -142, 322, 22), (0, -154, 308, 16), (12, -78, 342, 20),
                                  (-16, -74, 342, 18), (0, -66, 346, 22), (-26, -130, 326, 16), (28, -128, 326, 15))):
    mk.cbox(f"Tuft{i}", (x, y, z), (s, s, s), "fur_lt" if i % 2 else "fur", G, ch=2)

EAR = [".......ddddd..", ".....fffdpppd.", "....fffdppppd.", "...ffffdpppppd", "..fffffdpppppd", "..ffffdppppppd", ".fffffdppqpppd", ".ffffdpppppppd", ".ffffdpppppppd",
       "fffffdppppppd.", "fffffdpppppd..", "ffffffdppqpd..", "ffffffdpppd...", ".fffff.dppd...", ".fffff..dpd...", "..fff....d...."]
for sx in (1, -1):
    U, N = Vector((0.86 * sx, 0.5, 0)), Vector((0.5 * sx, -0.86, 0))
    V = Vector((0.1 * sx, 0.1, 1))
    dk.slab(f"Ear{sx}", f"Ear{'L' if sx > 0 else 'R'}_Grp", EAR, {"f": ("fur", 50), "p": ("pink", 22), "q": ("pink_dk", 24), "d": ("pink_dk", 40)},
            ((132 * sx, 12, 388), U, V, N), 12.4, 40, back="fur")

# ---------------- PATTES, QUEUE ----------------
for key, sx in (("L", 1), ("R", -1)):
    g = f"Arm{key}_Grp"
    mk.cbox(f"Arm{key}", (104 * sx, -108, 104), (34, 66, 34), "fur_dk", g, ch=5, col_top="paw")
    for t in (-1, 1):
        mk.cbox(f"Fing{key}{t}", (92 * sx + t * 11, -146, 102), (19, 26, 28), "paw", g, ch=4)
    g = f"Leg{key}_Grp"
    mk.cbox(f"Shin{key}", (106 * sx, 60, 52), (40, 44, 74), "paw_dk", g, ch=6, rot=(-24, 0, 0), col_top="fur_dk")
    mk.cbox(f"Foot{key}", (108 * sx, 14, 17), (54, 96, 32), "paw_dk", g, ch=6, col_top="paw")
    for t in (-1, 0, 1):
        mk.cbox(f"Toe{key}{t}", (108 * sx + t * 18.5, -44, 14), (17, 34, 27), "paw_dk", g, ch=4, col_top="paw")
mk.tube("TailA", [(0, 138, 116), (0, 180, 98), (0, 238, 88), (0, 288, 146)], [17, 14, 12, 11], "fur_dk", "Tail_Grp", sides=6, sub=2, col2="paw", smooth=False)
C0 = Vector((0, 322, 206))
mk.ball("PuffCore", tuple(C0), 46, "puff_dk", "Puff_Grp", sub=1)
for i in range(74):  # brins répartis en spirale sur la sphère
    z = 1 - 2 * (i + 0.5) / 74
    a = i * 2.39996
    d = Vector((math.sqrt(1 - z * z) * math.cos(a), math.sqrt(1 - z * z) * math.sin(a), z))
    if d.dot(Vector((0, -0.5, -0.85))) > 0.9:
        continue
    L = rnd.uniform(34, 50)
    q = d.to_track_quat("Z", "Y").to_euler()
    mk.cbox(f"Straw{i}", tuple(C0 + d * (34 + L / 2)), (16, 16, L), "puff_dk", "Puff_Grp", rot=tuple(math.degrees(v) for v in q), ch=2, col_top="puff" if i % 3 else "f5e9c6")

vk.ground()
# ---------------- ANIMATIONS ----------------
root = vk.S["root"]
fx = vk.fx_burst("FX_Sand", (0, -0.8, 0.2), 16, 0.09, "fx_sand", radius=0.7, spread_z=0.2, seed=2)
for f0 in (0, 16, 32):
    for f, z, p in ((0, 0, 0), (3, -0.02, 4), (7, 0.45, -8), (11, 0.32, 7), (15, 0, 0)):
        k(root, "Move", f0 + f, loc=(0, 0, z), rot=(p, 0, 0))
    for f, a in ((0, 0), (7, 40), (12, -18), (15, 0)):
        for g in ("LegL_Grp", "LegR_Grp"):
            k(g, "Move", f0 + f, rot=(a, 0, 0))
dk.anim_sway("Head_Grp", "Idle", 9)
dk.anim_sway("Tail_Grp", "Idle", 14, turns=2)
dk.anim_hook("Head_Grp")
dk.anim_attack("Head_Grp", fx=fx)
mk.done(OUT, "sand_puff.blend", RENDER, ANIM)
