"""Basalt-Crab (Rare, Volcan) : crabe sous un dôme de dalles de basalte, pinces incandescentes, pattes couvertes de cendre.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_basalt_crab.py -- --out assets\\monsters\\basalt_crab [--norender] [--noanim]
Coordonnées en pixels de la planche agrandie 2 fois ; exporté par export_monster_mesh.py.
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import desert_kit as dk  # noqa: E402
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
import world_kit as wk  # noqa: E402
from desert_kit import cell, noise  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/basalt_crab")
HEX = {"blk": "383033", "blk_lt": "4a4044", "blk_dk": "282124", "red": "7a2416", "ash": "c4b8ae", "ash_dk": "9c8f86", "tooth": "8e837b", "tooth_dk": "6c625d", "void": "120c0c"}
GLOW = {"lava": ("ff6420", 1.3), "eye": ("ffc23c", 1.8)}
mk.setup("BasaltCrab", HEX, GLOW, px_height=392, height=4.0, texel=0.05, seed=13)
C = 9
mk.group("Torso_Grp", (0, 10, 180))
mk.group("Head_Grp", (0, -120, 200))
for key, sx in (("L", 1), ("R", -1)):
    mk.group(f"Claw{key}_Grp", (128 * sx, -110, 185))
    for q, y in (("F", -30), ("M", 50), ("B", 125)):
        mk.group(f"Leg{q}{key}_Grp", (104 * sx, y, 165))


def rock(x, y, z):
    r = cell(C, x, y, z, 1)
    return "blk_lt" if r > 0.78 else "blk_dk" if r < 0.25 else "blk"


# carapace en dalles hexagonales
dome = (0, 10, 175)
plates = wk.Plates(wk.shell(*dome, 180, 195, 200, 19, 6, 0.05), (1, 1, 1))


def shell(x, y, z, n):
    g, i = plates.at(x, y, z)
    if g < 11:
        return "lava" if noise(i, round(z / 40), 3) > 0.15 else "red"
    f = 0.88 + 0.24 * noise(i, 8)
    return mk.shade(rock(x, y, z), f)


outer = dk.minus(dk.ell(*dome, 186, 200, 205, 3.0), dk.box(-400, 400, -400, 400, -100, 160))
inner = dk.minus(dk.ell(*dome, 164, 178, 184, 3.0), dk.box(-400, 400, -400, 400, -100, 168))
dk.vox("Shell", "Torso_Grp", C, (-198, -198, 144), (198, 216, 405), wk.plated(plates, outer, inner, 10), shell)
dk.vox("Belly", "Torso_Grp", C, (-126, -117, 90), (126, 162, 180), dk.ell(0, 20, 160, 118, 132, 62, 3), lambda x, y, z, n: "lava" if cell(C, x, y, z, 6) > 0.94 else "red" if cell(C, x, y, z, 6) > 0.86 else "blk_dk")

# face enfoncée sous la carapace
G = "Head_Grp"
dk.vox("Face", G, C, (-90, -207, 117), (90, -90, 243), dk.union(dk.box(-80, 80, -176, -90, 150, 240), dk.box(-56, 56, -186, -100, 126, 200)), lambda x, y, z, n: "red" if n[1] < -0.5 and 180 < z < 226 and cell(C, x, z) > 0.45 else rock(x, y, z))
for sx in (1, -1):
    mk.cbox(f"Eye{sx}", (44 * sx, -186, 208), (38, 12, 20), "lava", G, ch=0, glow="lava")
    mk.cbox(f"EyeC{sx}", (42 * sx, -192, 208), (15, 6, 14), "eye", G, ch=0, glow="eye")
    wk.rock(f"Brow{sx}", G, (48 * sx, -186, 238), (74, 52, 34), "blk", 1, "blk_lt")
    wk.rock(f"Cheek{sx}", G, (72 * sx, -172, 168), (44, 50, 52), "blk_dk", 2, "blk")
for i, (x, z, h) in enumerate(((-36, 150, 40), (-13, 146, 48), (13, 146, 48), (36, 150, 40), (-24, 176, 26), (0, 178, 28), (24, 176, 26))):
    mk.cbox(f"Tooth{i}", (x, -190 - (i % 2) * 4, z), (18, 22, h), "tooth_dk" if i % 2 else "tooth", G, ch=3, taper=(0.8, 0.8))

# pinces géantes
for key, sx in (("L", 1), ("R", -1)):
    G = f"Claw{key}_Grp"
    P = wk.Plates(wk.seeds((sx * 130, -330, 10) if sx > 0 else (-230, -330, 10), (230, -100, 220) if sx > 0 else (sx * 130, -100, 220), 15, 7))

    def skin(x, y, z, n, P=P):
        if P.at(x, y, z)[0] < 5.5:
            return "lava" if cell(C, x, y, z) > 0.2 else "red"
        if z < 50 and cell(C, x, y, z, 2) > z / 50:
            return "lava"
        return rock(x, y, z)

    arm = dk.union(dk.capsule((sx * 120, -110, 184), (sx * 172, -170, 196), 40, 46, 3), dk.capsule((sx * 172, -172, 190), (sx * 186, -232, 128), 50, 60, 3))
    thumb = dk.capsule((sx * 152, -262, 96), (sx * 146, -318, 34), 24, 13, 3)
    finger = dk.capsule((sx * 206, -246, 104), (sx * 186, -322, 24), 38, 15, 3)
    dk.vox(f"Claw{key}", G, C, (min(sx * 80, sx * 270), -350, 0), (max(sx * 80, sx * 270), -60, 260), dk.union(arm, thumb, finger), skin)
    for q, y0, y1 in (("F", -34, -50), ("M", 52, 60), ("B", 128, 168)):
        G = f"Leg{q}{key}_Grp"

        def limb(x, y, z, n):
            if z < 86 and cell(C, x, y, z, 4) > (z - 20) / 74:
                return "ash_dk" if cell(C, x, y, z) < 0.3 else "ash"
            return "lava" if cell(C, x, y, z, 6) > 0.955 else rock(x, y, z)

        x1 = 172 if q != "B" else 150
        dk.vox(f"Leg{q}{key}", G, C, (min(sx * 80, sx * 225), y0 - 60, 0), (max(sx * 80, sx * 225), y1 + 60, 210), dk.union(dk.capsule((sx * 104, y0, 165), (sx * x1, y1, 142), 28, 31, 3), dk.capsule((sx * x1, y1, 142), (sx * (x1 + 6), y1, 60), 28, 23, 3), dk.box(sx * (x1 + 8) - 25, sx * (x1 + 8) + 25, y1 - 25, y1 + 25, 0, 66)), limb)
wk.run(OUT, "basalt_crab.blend", RENDER, ANIM, "Head_Grp", {f"Leg{q}{s}_Grp": p for q, s, p in (("F", "L", 0), ("M", "R", 0.02), ("B", "L", 0.05), ("F", "R", 0.5), ("M", "L", 0.52), ("B", "R", 0.55))}, amp=16, sway=(("ClawL_Grp", 7, 0, 2), ("ClawR_Grp", -7, 0, 2)), glow="lava", fx="eye")
