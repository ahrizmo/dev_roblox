"""Magma-Toad (Peu commun, Volcan) : crapaud de basalte trapu, goitre de magma, bulles de lave sur le dos.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_magma_toad.py -- --out assets\\monsters\\magma_toad [--norender] [--noanim]
Coordonnées en pixels de la planche agrandie 2 fois ; exporté par export_monster_mesh.py.
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import desert_kit as dk  # noqa: E402
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
import world_kit as wk  # noqa: E402
from desert_kit import cell  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/magma_toad")
HEX = {"blk": "44353a", "blk_lt": "574549", "blk_dk": "32272b", "claw": "332a2d", "claw_lt": "4e4145", "void": "140d0e", "pou": "f08a24", "pou_lt": "f9ab3a", "pou_dk": "dc6a1c", "lip": "8a2a18", "bub": "f58a22", "bub_lt": "ffcf6a"}
GLOW = {"lava": ("ff6a1e", 1.2), "eye": ("ffb02e", 1.6), "glob": ("ffa22e", 0.9)}
mk.setup("MagmaToad", HEX, GLOW, px_height=406, height=4.0, texel=0.05, seed=12)
C = 10
mk.group("Torso_Grp", (0, 0, 170))
mk.group("Head_Grp", (0, -100, 250))
mk.group("Pouch_Grp", (0, -130, 215), "Head_Grp")
for key, x, y, z in (("FL", 120, -60, 175), ("FR", -120, -60, 175), ("BL", 135, 140, 150), ("BR", -135, 140, 150)):
    mk.group(f"Leg{key}_Grp", (x, y, z))


def rock(x, y, z):
    r = cell(C, x, y, z, 1)
    return "blk_lt" if r > 0.75 else "blk_dk" if r < 0.22 else "blk"


# dos : plaques de basalte séparées par la lave
body = (0, 40, 215)
plates = wk.Plates(wk.shell(*body, 150, 185, 150, 30, 4, -0.75))


def back(x, y, z, n):
    g, _ = plates.at(x, y, z)
    if g < 13 and z > 95:
        return "lava"
    return rock(x, y, z)


shape = dk.ell(*body, 158, 195, 152, 2.5)
inner = dk.ell(*body, 141, 178, 135, 2.5)
dk.vox("Trunk", "Torso_Grp", C, (-170, -160, 60), (170, 240, 370), wk.plated(plates, shape, inner, 13), back)
for i, (x, y, z, r) in enumerate(((0, -40, 362, 27), (-62, -6, 352, 25), (56, 34, 356, 30), (-30, 74, 356, 26), (104, 96, 312, 26), (-108, 78, 312, 24), (36, 150, 326, 25), (118, -10, 316, 20))):
    mk.ball(f"Bub{i}", (x, y, z), r, "bub", "Torso_Grp", col_top="bub_lt", sub=2)
    mk.ball(f"BubG{i}", (x + 5, y - 5, z + 3), r * 0.93, "bub", "Torso_Grp", sub=1)
    mk.cbox(f"Shine{i}", (x - r * 0.35, y - r * 0.55, z + r * 0.72), (r * 0.5, r * 0.3, r * 0.22), "ffffff", "Torso_Grp", ch=0)

# tête large, arcades relevées, bouche en croissant
G = "Head_Grp"


def face(x, y, z, n):
    if z > 286 and abs(x) < 34 and int((x + 200) / 10 + z / 10) % 3 == 0 and cell(C, x, y, z) > 0.35:
        return "lava"
    if z < 226 and y < -150:
        return "blk_dk"
    return rock(x, y, z)


def arch(X, Y, Z):
    """Mâchoire en arc : descend sur les côtés de la bouche."""
    lo = 262 - (abs(X) / 122) ** 2 * 62
    return (abs(X) < 128) & (Z > lo) & (Z < 300) & (Y > -196 + abs(X) * 0.22) & (Y < -40)


skull = dk.union(arch, dk.box(-112, 112, -160, -40, 220, 318), dk.box(-52, 52, -200, -100, 262, 306))
dk.vox("Skull", G, C, (-140, -210, 190), (140, -30, 330), skull, face)
for sx in (1, -1):
    dk.vox(f"Brow{sx}", G, C, (sx * 90 - 50, -190, 270), (sx * 90 + 50, -60, 360), dk.union(dk.box(sx * 88 - 34, sx * 88 + 34, -176, -80, 306, 336), dk.box(sx * 100 - 22, sx * 100 + 22, -160, -90, 330, 354)), lambda x, y, z, n: rock(x, y, z))
    mk.cbox(f"Eye{sx}", (80 * sx, -172, 288), (46, 22, 34), "eye", G, ch=0, glow="eye", rot=(0, 14 * sx, 0))
    mk.cbox(f"Lid{sx}", (80 * sx, -176, 312), (64, 30, 22), "blk_lt", G, ch=2, rot=(0, 20 * sx, 14 * sx))
    mk.cbox(f"Nos{sx}", (22 * sx, -201, 280), (14, 6, 14), "void", G, ch=0)
    mk.cbox(f"EyeOut{sx}", (113 * sx, -146, 288), (8, 30, 30), "eye", G, ch=0, glow="eye")


def pouch(x, y, z, n):
    if z > 208:
        return "lip"
    r = cell(20, x, y, z, 3) * 0.7 + cell(C, x, y, z) * 0.3
    return "glob" if r > 0.8 else "pou_lt" if r > 0.5 else "pou" if r > 0.25 else "pou_dk"


dk.vox("Pouch", "Pouch_Grp", C, (-120, -250, 60), (120, -60, 260), dk.union(dk.ell(0, -140, 158, 108, 98, 84, 2.6), dk.box(-96, 96, -178, -80, 200, 240)), pouch)

# pattes massives fissurées
for key, sx in (("L", 1), ("R", -1)):
    for bk, x, y, z, w, d, tilt in (("F", 150, -58, 185, 42, 46, 0.35), ("B", 156, 158, 175, 44, 56, 0.2)):
        P = wk.Plates(wk.seeds((x * sx - 60, y - 60, 0), (x * sx + 60, y + 60, z), 11, 5 + (bk == "B")))

        def leg(X, Y, Z, x=x, y=y, z=z, w=w, d=d, tilt=tilt, sx=sx):
            cx = x * sx - sx * Z * 0.22
            cy = y + (Z - 60) * (0.1 if d < 50 else -0.05)
            k = 0.8 + 0.42 * (Z > 90) - 0.2 * (Z > z - 30)
            return (Z >= 0) & (Z < z) & (abs(X - cx) < w * k) & (abs(Y - cy) < d * k)

        def skin(a, b, c, n, P=P):
            return "lava" if P.at(a, b, c)[0] < 6 and c > 22 else rock(a, b, c)

        dk.vox(f"{bk}Leg{key}", f"Leg{bk}{key}_Grp", C, (x * sx - 90, y - 90, 0), (x * sx + 90, y + 90, z + 10), leg, skin)
        wk.toes(f"Toe{bk}{key}", f"Leg{bk}{key}_Grp", x * sx, y - d - 16, 4, (24, 46, 36), 25, "claw", "claw_lt")
wk.run(OUT, "magma_toad.blend", RENDER, ANIM, "Head_Grp", {"LegFL_Grp": 0, "LegBR_Grp": 0.05, "LegFR_Grp": 0.5, "LegBL_Grp": 0.55}, amp=16, sway=(("Pouch_Grp", 5, 0, 2),), glow="lava", fx="eye")
