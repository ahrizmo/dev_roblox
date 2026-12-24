"""Void-Larva (Commun) : larve du vide en voxels sombres, yeux et fissures magenta, petite flamme de vide sur la tête.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_void_larva.py -- --out assets\\monsters\\void_larva [--norender] [--noanim]
Coordonnées en pixels de la planche agrandie 2 fois (mesh_kit, desert_kit, void_kit) ; exporté par export_monster_mesh.py.
Elle flotte : le bas du corps est au-dessus de Z = 0 (pas de vk.ground()).
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import desert_kit as dk  # noqa: E402
import mesh_kit as mk  # noqa: E402
import void_kit as vo  # noqa: E402
import voxel_kit as vk  # noqa: E402
from desert_kit import cell  # noqa: E402
from voxel_kit import k  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/void_larva")

HEX = {"ink": "150c28", "dp": "25163f", "base": "352158", "mid": "472d70", "lt": "633f94", "top": "8055b0", "mote": "52337c"}
GLOW = {"eye": ("fbd0ff", 1.8), "eye_dk": ("e05cf0", 1.5), "crack": ("d24ae0", 1.3), "flame": ("d865ec", 1.4), "flame_dk": ("9640c4", 1.0), "fx_void": ("d24ae0", 1.0)}
mk.setup("VoidLarva", HEX, GLOW, px_height=455, height=2.2, texel=0.05, seed=51)
mk.group("Torso_Grp", (0, 40, 180))
mk.group("Head_Grp", (0, 20, 170))
mk.group("Flame_Grp", (0, -88, 330), "Head_Grp")
SEGS = [(30, 88, 104, 84, 292), (80, 138, 90, 78, 264), (130, 184, 76, 72, 234), (176, 226, 60, 66, 202), (218, 266, 42, 60, 168)]  # y0, y1, demi-largeur, bas, haut
for i in range(1, 5):
    mk.group(f"Tail{i - 1}_Grp", (0, SEGS[i][0] + 6, (SEGS[i][3] + SEGS[i][4]) / 2), f"Tail{i - 2}_Grp" if i > 1 else None)
mk.group("Motes_Grp", (0, 60, 180))
C = 10


def skin(x, y, z, n, top):
    r = cell(20, x, y, z)
    if n[2] > 0:
        return "top" if r > 0.75 else "lt" if r > 0.3 else "mid"
    if n[2] < 0:
        return "ink"
    if cell(10, x, y, z) > 0.94:
        return "lt"
    return mk.mix("dp", "mid", min(1, max(0, (z - 70) / max(1, top - 70))) * 0.75 + 0.25 * r)


# ---------------- TÊTE ----------------
EYE = ["..#..", ".OW..", "OWWO.", "OWWWO", ".OWWO", "..OO."]
KEY = {"#": "eye_dk", "O": "eye_dk", "W": "eye"}
left = dk.art([r[::-1] for r in EYE], KEY, -90, 236, 11)
right = dk.art(EYE, KEY, 35, 236, 11)
LINE = {(0, 0): 1}
CRACK = [(300, -8), (290, -8), (280, -8), (280, 2), (270, 2), (260, 12), (250, 12), (240, 12), (230, 12), (220, 12), (210, 12), (200, 12), (190, 12), (180, 12), (170, 12), (160, 12), (160, 2), (150, 2), (140, -8),
         (212, -28), (212, -38), (212, -48), (202, -48), (202, -58), (192, -68), (192, -78), (192, -58)]
CRACK = {(math.floor(z / C), math.floor(y / C)) for z, y in CRACK} | {(math.floor(z / C), math.floor(y / C) + 1) for z, y in CRACK[4:16]}


def head_col(x, y, z, n):
    if n[1] < 0 and y < -120:
        c = left(x, z) or right(x, z)
        if c:
            return c
        if z < 108:
            return "ink"
        if z > 252 and abs(x) < 34 - (286 - z) * 0.5 and cell(10, x, z) > 0.35:
            return "lt"
        return mk.mix("dp", "base", 0.3 + 0.7 * cell(20, x, z, 3))
    if n[0] and abs(x) > 60 and (math.floor(z / C), math.floor(y / C)) in CRACK:
        return "crack"
    if n[2] > 0 and z > 326:
        return "flame_dk" if abs(x) < 24 and abs(y + 88) < 24 else "top"
    return skin(x, y, z, n, 330)


head = dk.minus(
    dk.union(
        dk.ell(0, -70, 205, 134, 104, 124, 5), dk.ell(0, -100, 205, 106, 88, 108, 6), dk.box(-76, 76, -150, 0, 300, 338), dk.box(-64, 64, -150, -10, 66, 100),
        dk.mirror(dk.union(dk.box(96, 124, -150, -120, 64, 110), dk.box(108, 136, -154, -130, 52, 82), dk.box(84, 116, -40, 0, 46, 100), dk.box(40, 70, -20, 10, 40, 90))),
    ),
    dk.box(-44, 44, -300, -148, 78, 92),
)
dk.vox("Head", "Head_Grp", C, (-140, -190, 40), (140, 40, 340), head, head_col)

# ---------------- FLAMME DE VIDE ----------------
FL = ["......#", ".....#.", "...##..", "..###..", ".#OOO#.", "#OWWOO#", "#OWWWO.", ".#OWO#.", "..OOO..", "...#..."]
dk.slab("Flame", "Flame_Grp", FL, {"#": ("flame_dk", 16), "O": ("flame", 28), "W": ("eye", 40)}, ((0, -88, 392), (1, 0, 0), (0, 0, 1), (0, -1, 0)), 11, 28)
vo.motes("Spark", "Flame_Grp", [(30, -88, 452, 12), (-32, -92, 380, 9), (26, -70, 372, 8)], ["top", "flame_dk", "flame"], spin=False)

# ---------------- ANNEAUX DU CORPS ----------------
for i, (y0, y1, hw, z0, z1) in enumerate(SEGS):
    grp = "Torso_Grp" if i == 0 else f"Tail{i - 1}_Grp"
    cy, cz = (y0 + y1) / 2, (z0 + z1) / 2
    f = dk.union(dk.ell(0, cy, cz, hw, (y1 - y0) / 2 + 2, (z1 - z0) / 2, 5), dk.mirror(dk.box(hw * 0.35, hw * 0.35 + 18, cy - 10, cy + 8, z0 - 20, z0 + 20)))

    def col(x, y, z, n, i=i, hw=hw, z1=z1, cz=cz, y1=y1):
        if n[0]:
            a, b = math.floor((y - SEGS[i][0]) / C), math.floor((z - cz) / C)
            if (a, b) in ((1, -1), (2, -1), (2, 0), (3, 1), (3, 0)) and i < 4:
                return "crack"
        if i == 4 and n[1] > 0 and abs(x) < 20 and z < 92:
            return "crack"
        if n[1] > 0 and z < z1 - 26 and i < 4:
            return "ink"
        if n[2] > 0 and cell(10, x, y, i) > 0.985:
            return "crack"
        return skin(x, y, z, n, z1)

    dk.vox(f"Seg{i}", grp, C, (-hw - 10, y0 - 10, z0 - 24), (hw + 10, y1 + 10, z1 + 10), f, col)

# ---------------- DÉBRIS DU VIDE ----------------
SPOTS = [(-122, -90, 328, 17), (72, -10, 352, 18), (160, 20, 312, 24), (-160, 40, 254, 15), (-142, 90, 238, 15), (188, 70, 206, 17), (162, 120, 254, 15), (-182, 150, 186, 14), (-154, 60, 144, 26), (170, 60, 150, 26), (146, 190, 178, 14),
         (40, 120, 312, 22), (-30, 170, 290, 20), (30, 230, 236, 20), (-40, 280, 190, 17), (30, 310, 110, 13), (-20, 300, 84, 11), (56, 250, 60, 11)]
vo.motes("Mote", "Motes_Grp", SPOTS, ["mote", "lt", "mid"], spin=False)
vo.motes("Fall", "Motes_Grp", [(-62, -60, 52, 11), (30, -40, 50, 11), (68, 10, 48, 11), (10, 60, 28, 12), (-28, 130, 40, 12), (40, 200, 34, 11), (-10, 260, 44, 10)], ["crack", "flame_dk", "flame"], spin=False)

# ---------------- ANIMATIONS ----------------
fx = vk.fx_burst("FX_Void", (0, -1.3, 0.9), 18, 0.1, "fx_void", radius=0.8, spread_z=0.4, seed=2)
vo.anim_hover(0.08, 6)
for i in range(4):
    for sg, amp in (("Move", 7), ("Idle", 3)):
        dk.anim_sway(f"Tail{i}_Grp", sg, amp, axis=0, turns=2 if sg == "Move" else 1, phase=-0.12 * i)
        dk.anim_sway(f"Tail{i}_Grp", sg, amp, axis=2, phase=-0.12 * i)
    for f, a in ((0, 0), (10, 10), (17, -12), (28, 6), (40, 0)):
        k(f"Tail{i}_Grp", "Attack", f, rot=(a, 0, 0))
dk.anim_spin("Motes_Grp")
for sg in ("Move", "Idle"):
    for f in range(0, 48, 4):
        k("Flame_Grp", sg, min(f, 47), scl=1 + 0.12 * math.sin(math.tau * 3 * min(f, 47) / 47))
dk.anim_hook("Head_Grp", 0.6)
dk.anim_attack("Head_Grp", lunge=0.7, fx=fx, glow="crack")
mk.done(OUT, "void_larva.blend", RENDER, ANIM)
