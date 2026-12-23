"""Meteor-Hydra (Mythique, Volcan) : hydre de basalte à trois têtes, plastron brun, météores enflammés en orbite.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_meteor_hydra.py -- --out assets\\monsters\\meteor_hydra [--norender] [--noanim]
Coordonnées en pixels de la planche agrandie 2 fois ; exporté par export_monster_mesh.py.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import desert_kit as dk  # noqa: E402
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
import world_kit as wk  # noqa: E402
from desert_kit import cell  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/meteor_hydra")
HEX = {"blk": "3a3033", "blk_lt": "4d4145", "blk_dk": "2a2225", "brown": "6a4a42", "brown_lt": "82605a", "brown_dk": "4c3530", "red": "b0301c", "red_dk": "5e2019", "horn": "5a3a38", "horn_lt": "8c4a3c", "void": "120b0c", "org": "e0561e", "dark": "7a2418"}
GLOW = {"lava": ("ff5a22", 1.2), "f_yel": ("ffc23c", 1.6), "f_org": ("ff8a26", 1.3)}
mk.setup("MeteorHydra", HEX, GLOW, px_height=494, height=4.0, texel=0.05, seed=17)
C = 10
mk.group("Torso_Grp", (0, 20, 130))
mk.group("Head_Grp", (0, -40, 384))
mk.group("HeadL_Grp", (184, -40, 346))
mk.group("HeadR_Grp", (-184, -40, 346))
for key, x, y, z in (("FL", 66, -90, 130), ("FR", -66, -90, 130), ("BL", 96, 90, 130), ("BR", -96, 90, 130)):
    mk.group(f"Leg{key}_Grp", (x, y, z))
mk.group("Tail0_Grp", (0, 160, 90))
mk.group("Tail1_Grp", (-96, 236, 50), "Tail0_Grp")
mk.group("Tail2_Grp", (-200, 160, 40), "Tail1_Grp")
mk.group("Meteors_Grp", (0, 0, 200))


def rock(x, y, z):
    r = cell(C, x, y, z, 1)
    if cell(C, x, y, z, 6) > 0.98:
        return "lava"
    return "red_dk" if r > 0.93 else "blk_lt" if r > 0.74 else "blk_dk" if r < 0.24 else "blk"


def scales(path, front=(0, -1, -0.35), wide=0.5):
    """Plastron de plaques brunes sur la face avant, écailles noires ailleurs."""

    def f(x, y, z, n):
        s, d = path.at(x, y, z)
        L = math.hypot(*d) or 1
        if (d[0] * front[0] + d[1] * front[1] + d[2] * front[2]) / L > wide:
            k = (s * len(path.P) * 0.75) % 1
            return "lava" if k < 0.12 else "brown_dk" if k < 0.3 else "brown_lt" if k > 0.8 else "brown"
        return rock(x, y, z)

    return f


G = "Torso_Grp"
dk.vox("Trunk", G, C, (-120, -130, 30), (120, 220, 230), dk.union(dk.ell(0, 60, 124, 108, 140, 80, 2.8), dk.ell(0, -30, 128, 92, 90, 84, 2.8)), lambda x, y, z, n: ("brown" if int(z / 20) % 2 else "brown_dk") if y < -70 and abs(x) < 60 else rock(x, y, z))
necks = {"": ([(0, -50, 90), (0, -66, 170), (0, 0, 250), (0, 40, 320), (0, 0, 380), (0, -50, 384)], [72, 64, 54, 50, 44, 36]), "L": ([(56, -10, 110), (104, -44, 170), (124, 0, 250), (148, 30, 316), (176, -10, 350), (186, -50, 344)], [58, 52, 46, 42, 38, 32]), "R": ([(-56, -10, 110), (-104, -44, 170), (-124, 0, 250), (-148, 30, 316), (-176, -10, 350), (-186, -50, 344)], [58, 52, 46, 42, 38, 32])}
for key, (pts, rad) in necks.items():
    p = wk.Path(pts, rad)
    p.vox(f"Neck{key}", G, C, scales(p))
for i, (y, z, h) in enumerate(((22, 410, 48), (76, 366, 50), (88, 310, 48), (56, 256, 46), (70, 204, 42), (120, 190, 38), (160, 166, 34))):
    wk.flame(f"Crest{i}", G, C, (0, y, z - 14), 24, 44, h, 50 + i, lean=(0, 30), tongues=1, cols=("f_org", "lava", "red", "dark"))


def head(key, o, s, yaw):
    """Tête de dragon : museau, gueule embrasée, cornes ; repère local pivoté de yaw autour de o."""
    G = f"Head{key}_Grp"
    a = math.radians(yaw)
    ca, sa = math.cos(a), math.sin(a)

    def T(p):
        x, y, z = (v * s for v in p)
        return (o[0] + x * ca - y * sa, o[1] + x * sa + y * ca, o[2] + z)

    def b(name, p, size, col, rot=(0, 0, 0), glow=None, ch=None, top=None, taper=(1, 1)):
        mk.cbox(name + key, T(p), tuple(v * s for v in size), col, G, rot=(rot[0], rot[1], rot[2] + yaw), glow=glow, ch=ch, col_top=top, taper=taper)

    skull = dk.union(dk.box(-46, 46, -70, 50, -20, 48), dk.box(-32, 32, -146, -60, -2, 34), dk.box(-54, 54, -40, 40, -28, 30))
    dk.vox(f"Skull{key}", G, C * s, (-60, -150, -50) if s == 1 else tuple(v * s for v in (-60, -150, -50)), (60, 60, 60) if s == 1 else tuple(v * s for v in (60, 60, 60)), lambda X, Y, Z: skull(X / s, Y / s, Z / s), lambda x, y, z, n: "f_org" if n[2] < -0.5 and y < -40 * s else rock(x, y, z), at=o, rot=(0, 0, yaw))
    b("JawA", (0, -84, -42), (62, 100, 18), "blk_dk", rot=(14, 0, 0), ch=3)
    b("JawG", (0, -78, -30), (44, 84, 10), "f_org", rot=(14, 0, 0), glow="f_org", ch=0)
    b("Throat", (0, -46, -18), (72, 18, 46), "lava", glow="lava", ch=0)
    b("Snt", (0, -140, 36), (48, 22, 18), "blk_lt", ch=2)
    for sx in (1, -1):
        b(f"Eye{sx}", (40 * sx, -66, 26), (24, 14, 14), "f_yel", glow="f_yel", rot=(0, 14 * sx, 0), ch=0)
        b(f"Brow{sx}", (38 * sx, -62, 42), (40, 40, 16), "blk_lt", rot=(-8, 16 * sx, 0), ch=2)
        for i, y in enumerate((-138, -112, -88)):
            b(f"TT{sx}{i}", (26 * sx, y, -8), (9, 10, 20), "brown_lt", ch=1, taper=(0.5, 0.5))
            b(f"TB{sx}{i}", (24 * sx, y + 10, -34 + i * 4), (8, 9, 18), "brown_lt", ch=1, taper=(0.5, 0.5))
        mk.tube(f"Horn{key}{sx}", [T(p) for p in ((32 * sx, 20, 44), (50 * sx, 44, 74), (54 * sx, 40, 108), (44 * sx, 22, 134))], [15 * s, 14 * s, 10 * s, 2], "horn", G, sides=5, col2="horn_lt", smooth=False)
        mk.spike(f"HornB{key}{sx}", T((50 * sx, 30, 16)), (sx * ca - 0.5 * sa * 1, 0.6, 0.35), 52 * s, 24 * s, "horn", "horn_lt", G)
        mk.spike(f"HornC{key}{sx}", T((50 * sx, 26, -10)), (sx * ca, 0.7, 0), 40 * s, 20 * s, "horn", "horn_lt", G)


head("", (0, -84, 384), 1, 0)
head("L", (190, -84, 340), 0.88, 14)
head("R", (-190, -84, 340), 0.88, -14)
wk.flame("HeadFire", "Head_Grp", C, (0, -56, 424), 56, 60, 86, 60, lean=(0, 26), cols=("f_yel", "f_org", "org", "dark"))
for s in (1, -1):
    wk.flame(f"SideFire{s}", f"Head{'L' if s > 0 else 'R'}_Grp", C, (188 * s, -50, 374), 30, 36, 44, 61 + s, lean=(6 * s, 16), tongues=1, cols=("f_org", "lava", "red", "dark"))

for key, sx in (("L", 1), ("R", -1)):
    for bk, x, y0, y1, h, w in (("F", 72, -150, -60, 150, 34), ("B", 104, 50, 160, 160, 40)):
        f = dk.union(dk.prof([(0, y0, y1), (50, y0 + 14, y1), (100, y0 + 6, y1 + 10), (h, y0 + 24, y1)], [(0, w), (60, w - 4), (110, w + 8), (h, w - 4)], x * sx), dk.box(x * sx - w, x * sx + w, y0 - 16, y1 - 20, 0, 32))
        dk.vox(f"{bk}Leg{key}", f"Leg{bk}{key}_Grp", C, (x * sx - 60, y0 - 30, 0), (x * sx + 60, y1 + 30, 170), f, lambda x, y, z, n: rock(x, y, z))
        wk.toes(f"Toe{bk}{key}", f"Leg{bk}{key}_Grp", x * sx, y0 - 28, 4, (18, 32, 26), 20, "brown", "brown_lt")

# ---------------- QUEUE ENROULÉE AU SOL ----------------
tail = [[(0, 150, 96), (-30, 210, 68), (-96, 236, 50)], [(-96, 236, 50), (-160, 226, 44), (-200, 160, 40)], [(-200, 160, 40), (-214, 80, 34), (-190, 0, 24), (-172, -44, 16)]]


def tailskin(x, y, z, n):
    if n[2] > 0.5 and cell(C, x, y, 3) > 0.62:
        return "lava"
    return "brown" if cell(20, x, y, 7) > 0.6 else rock(x, y, z)


for i, (pts, r) in enumerate(zip(tail, ([64, 52, 48], [48, 44, 40], [40, 34, 25, 12]))):
    wk.Path(pts, r).vox(f"Tail{i}", f"Tail{i}_Grp", C, tailskin)
for i, (g, x, y, z) in enumerate(((0, -20, 196, 116), (0, -70, 228, 96), (1, -130, 236, 88), (1, -180, 200, 82), (2, -206, 140, 74), (2, -212, 90, 66), (2, -204, 44, 56))):
    mk.spike(f"TSpk{i}", (x, y, z - 6), (0, 0.2, 1), 40, 30, "red_dk", "red", f"Tail{g}_Grp")

# ---------------- MÉTÉORES ----------------
G = "Meteors_Grp"
for i, (x, y, z, r, fl) in enumerate(((262, 20, 200, 30, 1), (232, -30, 126, 26, 1), (-250, 30, 138, 30, 1), (-272, -20, 226, 28, 1), (284, -10, 250, 12, 0), (270, 40, 276, 13, 0), (-296, 24, 180, 11, 0), (-268, 60, 278, 13, 0))):
    sx = 1 if x > 0 else -1
    wk.rock(f"Met{i}", G, (x, y, z), (r * 2, r * 2, r * 2), "blk_dk", 70 + i, "blk_lt")
    if fl:
        for q in range(5):
            e = r * (1.5 - q * 0.24)
            mk.cbox(f"MetF{i}_{q}", (x - sx * (12 + q * 11), y, z - 14 - q * 12), (e, e * 0.8, e), ("f_yel", "f_org", "f_org", "org", "dark")[q], G, ch=0, glow=("f_yel", "f_org", "f_org", None, None)[q])
wk.run(OUT, "meteor_hydra.blend", RENDER, ANIM, "Head_Grp", {"LegFL_Grp": 0, "LegBR_Grp": 0.05, "LegFR_Grp": 0.5, "LegBL_Grp": 0.55}, ("Tail0_Grp", "Tail1_Grp", "Tail2_Grp"), amp=14, sway=(("HeadL_Grp", 8, 2, 1), ("HeadR_Grp", -8, 2, 1)), spin=("Meteors_Grp",), glow="f_org", fx="f_yel")
