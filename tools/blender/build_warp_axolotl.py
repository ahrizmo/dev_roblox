"""Warp-Axolotl (Peu commun, Dimension mystérieuse) : axolotl du vide aux branchies roses, queue ourlée de lumière.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_warp_axolotl.py -- --out assets\\monsters\\warp_axolotl [--norender] [--noanim]
Coordonnées en pixels de la planche agrandie 2 fois ; exporté par export_monster_mesh.py.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import desert_kit as dk  # noqa: E402
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
from desert_kit import cell  # noqa: E402
from mathutils import Vector  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/warp_axolotl")
HEX = {"w": "f5f3f8", "w_lt": "fcfbff", "w_dk": "dcdae6", "w_dd": "c4c3d3", "b": "cbe4f0", "b_lt": "dceef6", "b_dk": "a9d2e2", "teal": "93c8d2", "ice": "bfe3f2", "ice_lt": "dff4fb", "ice_dk": "95cbe3", "blk": "1b1c2e", "navy": "343863", "nose": "20202c", "brow": "b3adc4",
       "cheek": "8f8ba6", "pink": "f0dbe4", "claw": "9f9cb2", "dot": "8c889c", "whisk": "cfe6f2"}
GLOW = {"glint": ("ffffff", 0.9), "snow": ("dff4ff", 1.0)}
import numpy as np  # noqa: E402
import void_kit as vo  # noqa: E402

HEX = {"ink": "1f1b3d", "dk": "2b2653", "base": "332d62", "lt": "453d80", "lil": "7a6ab4", "lil_lt": "a597d6", "bel": "8f82c4", "pur": "8a4fc8", "mag": "b24fd0", "pk": "e07be0", "pk_lt": "f5b4f0", "pk_dk": "b758c4", "vein": "6a3f9c", "blush": "7a3f9c", "blk": "0f0d1e", "fin": "b9a6ea"}
GLOW = {"eye": ("bdf4ff", 1.4), "glint": ("ffffff", 1.4), "edge": ("a5f4ff", 1.1), "mote": ("ffc4ff", 1.2)}
mk.setup("WarpAxolotl", HEX, GLOW, px_height=410, height=3.0, texel=0.05, seed=82, grain=0.15)
C = 11
mk.group("Torso_Grp", (0, -20, 150))
mk.group("Head_Grp", (0, -138, 165))
mk.group("EarL_Grp", (104, -146, 220), "Head_Grp")
mk.group("EarR_Grp", (-104, -146, 220), "Head_Grp")
FEET = (("FL", 104, -96), ("FR", -104, -96), ("BL", 70, 78), ("BR", -70, 78))
for key, x, y in FEET:
    mk.group(f"Leg{key}_Grp", (x, y, 96 if key[0] == "F" else 92))
mk.group("Tail0_Grp", (0, 96, 142))
mk.group("Tail1_Grp", (0, 214, 110), "Tail0_Grp")
mk.group("Motes_Grp", (0, 60, 150))


def skin(x, y, z, n):
    r = cell(C, x, y, z)
    belly = 118 + (cell(C * 2, x, y, 1) - 0.5) * 40
    if z < belly:
        return "lil_lt" if r > 0.8 else "bel" if z < belly - 24 else "lil"
    if r > 0.975 and y > -120:
        return "mote" if cell(C, x, y, z, 4) > 0.5 else "mag"
    if n[2] > 0.5:
        return "base"
    return "ink" if z > 200 and r > 0.15 else "base" if r > 0.94 else "dk"


def loaf(y0, y1, hw, z0, z1, cut=30):
    """Pain de voxels le long de l'axe avant-arrière, arêtes longitudinales coupées."""
    zc, hz = (z0 + z1) / 2, (z1 - z0) / 2

    def f(X, Y, Z):
        ax, az = np.abs(X) - hw, np.abs(Z - zc) - hz
        return (Y > y0) & (Y < y1) & (ax < 0) & (az < 0) & (ax + az < -cut)

    return f



dk.vox("Body", "Torso_Grp", C, (-121, -154, 33), (121, 121, 275), dk.union(loaf(-150, -40, 104, 48, 254), loaf(-110, 40, 112, 44, 266, 40), loaf(20, 84, 98, 50, 250, 36), loaf(60, 112, 78, 58, 226, 30)), skin, jitter=0.03)
G = "Head_Grp"


def head(x, y, z, n):
    r = cell(C, x, y, z)
    if z < 84:
        return "lil" if r > 0.4 else "bel"
    if n[2] > 0.5:
        return "lt" if r > 0.9 else "base"
    if n[1] < -0.5 and z > 190:
        return "ink" if z > 205 or cell(C * 2, x, y, z) > 0.5 else "dk"
    return "base" if z < 130 else "dk"


dk.vox("Skull", G, C, (-143, -253, 66), (143, -121, 275), dk.union(loaf(-242, -132, 128, 76, 252, 34), loaf(-226, -132, 134, 92, 240, 24), loaf(-216, -132, 112, 70, 264, 30)), head, jitter=0.03)
EYE = ["..###..", ".#wwg#.", "#wwwgg#", "#wwwww#", "#wwwww#", ".#www#.", "..###.."]
for sx in (1, -1):
    dk.slab(f"Eye{sx}", G, EYE, {"#": ("edge", 12), "w": ("eye", 16), "g": ("glint", 18)}, ((76 * sx, -248, 172), (1, 0, 0), (0, 0, 1), (0, -1, 0)), 9.6, 12)
    for i, (x, z) in enumerate(((104, 128), (88, 118), (112, 114))):
        mk.cbox(f"Bl{sx}{i}", (x * sx, -243, z), (13, 5, 12), "blush" if i else "mag", G, ch=0)
for i, (x, z) in enumerate(((-24, 138), (-20, 128), (-10, 124), (0, 132), (10, 124), (20, 128), (24, 138))):
    mk.cbox(f"Mo{i}", (x, -243, z), (9, 6, 9), "blk", G, ch=0)
# branchies : feuilles dentelées, nervure sombre
LEAF = ["...ww....", "..wpp....", "..ppppw..", ".wppvpp..", "..ppvp...", "wpppvppw.", ".pppvppp.", "..dpvpp..", ".ddpvvpp.", "..ddvvd..", "...dvv...", "...dvv..."]
KEYL = {"w": ("pk_lt", 15), "p": ("pk", 18), "d": ("pk_dk", 18), "v": ("vein", 24)}
for key, sx in (("L", 1), ("R", -1)):
    for i, (a, x, z, c, y) in enumerate(((16, 82, 252, 11.5, -146), (52, 104, 226, 10.6, -138), (88, 112, 184, 9.8, -130))):
        q = math.radians(a)
        V = Vector((math.sin(q) * sx, 0.12, math.cos(q)))
        U = Vector((math.cos(q), 0, -math.sin(q) * sx))
        o = Vector((x * sx, y, z)) + V * c * 5.4
        dk.slab(f"Gill{key}{i}", f"Ear{key}_Grp", LEAF if sx > 0 else [r[::-1] for r in LEAF], KEYL, (tuple(o), tuple(U), tuple(V), (0, -1, 0.12)), c, 18)

# ---------------- PATTES ----------------
for key, x, y in FEET:
    G = f"Leg{key}_Grp"
    sx = 1 if x > 0 else -1
    A, B = (Vector((108 * sx, y, 98)), Vector((146 * sx, y - 34, 26))) if key[0] == "F" else (Vector((72 * sx, y, 88)), Vector((104 * sx, y + 62, 50)))
    vo.seg(f"Up{key}", A, A.lerp(B, 0.62), 46, "dk", G, col_top="base", over=6, ch=6)
    vo.seg(f"Lo{key}", A.lerp(B, 0.5), B, 42, "lil", G, col_top="lt", over=4, ch=6)
    d = (B - A).normalized()
    s = d.cross(Vector((0, 1, 0)) if key[0] == "F" else Vector((0, 0, 1))).normalized()
    side = Vector((0, 1, 0)) if key[0] == "F" else s
    for i in (-1, 0, 1):
        p = B + side * i * 15 + d * 6
        vo.seg(f"To{key}{i}", p, p + d * 20 + side * i * 4, 12, "lil_lt", G, col_top="pk_lt", ch=3)

# ---------------- QUEUE : cône sombre, nageoire ondulée au bord lumineux ----------------
core = [(100, 72, 142, 76), (150, 58, 130, 62), (214, 40, 112, 44), (270, 26, 96, 28), (330, 10, 86, 12)]


def cone(name, grp, y0, y1):
    ys = [c[0] for c in core]
    f = lambda X, Y, Z: (Y > y0) & (Y < y1) & (np.abs(X) < np.interp(Y, ys, [c[1] for c in core])) & (np.abs(Z - np.interp(Y, ys, [c[2] for c in core])) < np.interp(Y, ys, [c[3] for c in core]))  # noqa: E731
    col = lambda x, y, z, n: skin(x, y, z + max(0, 60 - (y - 90) * 0.1) * 0, n) if y < 190 else ("pur" if abs(z - np.interp(y, ys, [c[2] for c in core])) > 14 or y > 300 else "mag" if y > 262 else "dk")  # noqa: E731
    dk.vox(name, grp, C, (-77, y0, 0), (77, y1, 231), f, col, jitter=0.03)


cone("ConeA", "Tail0_Grp", 88, 209)
cone("ConeB", "Tail1_Grp", 209, 330)
c = 9
for name, grp, y0, y1 in (("FinA", "Tail0_Grp", 34, 214), ("FinB", "Tail1_Grp", 214, 394)):
    cells = {}
    ni, nj = round((y1 - y0) / c), 32
    top = lambda y: np.interp(y, [30, 60, 100, 160, 214, 270, 330, 372, 392], [232, 266, 262, 234, 200, 172, 142, 116, 88]) + 9 * math.sin(y / 15.0)  # noqa: E731
    bot = lambda y: np.interp(y, [30, 130, 180, 214, 270, 330, 372, 392], [180, 130, 74, 52, 40, 44, 62, 84]) - 7 * math.sin(y / 13.0)  # noqa: E731
    for i in range(ni):
        y = y0 + (i + 0.5) * c
        for j in range(nj):
            z = (j + 0.5) * c
            if bot(y) < z < top(y):
                e = min(top(y) - z, z - bot(y) if y > 150 else 99, (392 - y) * 1.1)
                if e < 11 and y > 120:
                    cells[(i, j)] = ("edge", 12)
                elif e < 22:
                    cells[(i, j)] = ("fin" if y > 100 or cell(c, y, z) > 0.4 else "lil_lt", 14)
                else:
                    cells[(i, j)] = ("pur" if y > 170 else "lil", 16)
    o = ((0, (y0 + y0 + ni * c) / 2, nj * c / 2), (0, 1, 0), (0, 0, 1), (1, 0, 0))
    dk.slab_cells(name, grp, cells, ni, nj, o, c)
SPOTS = [(-150, 40, 260, 13), (130, 120, 240, 10), (90, 260, 190, 16), (-70, 300, 60, 10), (60, 330, 160, 9), (-110, 180, 90, 9), (150, -30, 90, 8), (-60, 380, 130, 11), (40, 240, 30, 9)]
vo.motes("Mote", "Motes_Grp", SPOTS, ["mote", "edge", "mote"], spin=False)
fxg = vk.fx_burst("FX_Warp", (0, -2.2, 1.2), 18, 0.1, "mote", radius=0.9, spread_z=0.5, seed=2)
vo.anim_hover(0.08, 5)
dk.anim_walk({"LegFL_Grp": 0, "LegBR_Grp": 0.05, "LegFR_Grp": 0.5, "LegBL_Grp": 0.55}, amp=16, bob=0)
for g, a, ph in (("Tail0_Grp", 10, 0), ("Tail1_Grp", 16, -0.15)):
    for sg in ("Move", "Idle"):
        dk.anim_sway(g, sg, a, turns=2 if sg == "Move" else 1, phase=ph)
for s_, g in ((1, "EarL_Grp"), (-1, "EarR_Grp")):
    dk.anim_sway(g, "Idle", 8 * s_, axis=1, turns=2)
dk.anim_spin("Motes_Grp")
dk.anim_hook("Head_Grp", 0.6)
dk.anim_attack("Head_Grp", lunge=0.7, fx=fxg, glow="edge")
mk.done(OUT, "warp_axolotl.blend", RENDER, ANIM)
