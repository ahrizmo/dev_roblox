"""Echo-Jelly (Commun, Dimension mystérieuse) : méduse de nuit en voxels, une étoile menthe sur chaque face.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_echo_jelly.py -- --out assets\\monsters\\echo_jelly [--norender] [--noanim]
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
from desert_kit import cell  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/echo_jelly")
HEX = {"w": "f5f3f8", "w_lt": "fcfbff", "w_dk": "dcdae6", "w_dd": "c4c3d3", "b": "cbe4f0", "b_lt": "dceef6", "b_dk": "a9d2e2", "teal": "93c8d2", "ice": "bfe3f2", "ice_lt": "dff4fb", "ice_dk": "95cbe3", "blk": "1b1c2e", "navy": "343863", "nose": "20202c", "brow": "b3adc4",
       "cheek": "8f8ba6", "pink": "f0dbe4", "claw": "9f9cb2", "dot": "8c889c", "whisk": "cfe6f2"}
GLOW = {"glint": ("ffffff", 0.9), "snow": ("dff4ff", 1.0)}
import void_kit as vo  # noqa: E402

HEX = {"ink": "17122b", "dk": "241b42", "dk2": "33275a", "mid": "5b4893", "pur": "7a5cc4", "lil": "a491d6", "lil_lt": "c9bbec", "top": "e2d8f6", "mote": "8d7cc0", "ten": "3a2f66", "tip": "c79bf0", "mouth": "7d68b8"}
GLOW = {"star": ("8dfbe2", 1.6), "star_lt": ("dffff6", 1.6), "eye": ("ee9cff", 1.6), "eye_lt": ("ffd8ff", 1.6), "fx_echo": ("9dfbe6", 1.0)}
mk.setup("EchoJelly", HEX, GLOW, px_height=462, height=3.4, texel=0.05, seed=81, grain=0.15)
C = 14
mk.group("Torso_Grp", (0, 0, 180))
mk.group("Head_Grp", (0, 0, 190))
TEN = ("TentFL", "TentFR", "TentBL", "TentBR")
for key, x, y in zip(TEN, (86, -86, 86, -86), (-70, -70, 70, 70)):
    mk.group(f"{key}_Grp", (x, y, 182))

# ---------------- CLOCHE ----------------
G = "Head_Grp"
ROWS = [(210, 252, 175, -175, 175), (252, 378, 160, -160, 160), (378, 406, 146, -146, 146), (406, 434, 118, -118, 118), (434, 448, 90, -90, 90), (448, 462, 58, -58, 58)]
LOBE = [(196, 266, 118, -184, 184), (266, 364, 118, -170, 170), (364, 392, 118, -154, 154)]
bell = dk.union(vo.layers(ROWS, 42), vo.layers(LOBE, 20), lambda X, Y, Z: vo.layers(LOBE, 20)(Y, X, Z))
STAR = ["..s..", ".sWs.", "sWWWs", ".sWs.", ".s.s."]
EYE_L, EYE_R = ["ee", "Ee", "ee"], ["ee", "eE", "ee"]
MOUTH = ["m.m.m", ".m.m."]
KEY = {"s": "star", "W": "star_lt", "e": "eye", "E": "eye_lt", "m": "mouth"}
star = dk.art(STAR, KEY, -35, 378, 14)
eyel, eyer = dk.art(EYE_L, KEY, -84, 280, 14), dk.art(EYE_R, KEY, 56, 280, 14)
mouth = dk.art(MOUTH, KEY, -35, 266, 14)


def skin(x, y, z, n):
    if n[2] < -0.5:
        return "ink"
    r = cell(C, x, y, z)
    if n[2] == 0:
        u, front = (x, n[1] < 0) if n[1] else (y, False)
        deep = max(abs(x), abs(y)) > 156
        if deep and abs(u) < 100:
            c = star(u, z)
            if c:
                return c
            if front:
                c = eyel(x, z) or eyer(x, z) or mouth(x, z)
                if c:
                    return c
        if z < 210:
            return "pur" if r > 0.5 else "mid"
        if z < 226:
            return "pur"
        if z > 252 and abs(u) > 98 and abs(u) < 118 and r > 0.35:
            return "mid" if z < 330 else "lil"  # arêtes translucides
        if r > 0.965 and z < 350:
            return "lil_lt"
    t = (z - (330 if n[2] == 0 and max(abs(x), abs(y)) > 145 and min(abs(x), abs(y)) < 100 else 300)) / 140 + (cell(C * 2, x, y, z) - 0.5) * 0.12
    if n[2] > 0.5:
        t += 0.12
    return "ink" if t < 0.02 else "dk" if t < 0.16 else "dk2" if t < 0.3 else "mid" if t < 0.42 else "lil" if t < 0.66 else "lil_lt" if t < 0.9 else "top"


dk.vox("Bell", G, C, (-196, -196, 196), (196, 196, 462), bell, skin, jitter=0.03)
dk.vox("Under", "Torso_Grp", C, (-154, -154, 168), (154, 154, 196), vo.layers([(168, 182, 112, -112, 112), (182, 196, 146, -146, 146)], 40), lambda x, y, z, n: "ink" if cell(C, x, y, z) > 0.3 else "dk", jitter=0.03)

# ---------------- TENTACULES ----------------
rnd = random.Random(4)
for q, key in enumerate(TEN):
    sx, sy = (1 if q % 2 == 0 else -1), (-1 if q < 2 else 1)
    for i, (x, y, L, a) in enumerate(((112, 62, 150, 1.0), (40, 112, 168, 0.75))):
        w = 26 * a
        P = [(x, y, 178), (x + 4, y + 3, 140), (x + w * 1.3 * (1 if i == 0 else 0.7), y + 12, 100), (x + w * 0.9, y + 18, 62), (x - w * 0.3, y + 10, 178 - L + 22), (x + w * 0.4, y + 14, 178 - L)]
        if i:  # les tentacules du milieu ondulent dans l'autre sens
            P = [(x + (x - p[0]) * 0.9, p[1], p[2]) for p in P]
        pts = [(p[0] * sx, p[1] * sy, p[2]) for p in P]
        R = [17, 18, 17, 15, 12, 7]
        mk.tube(f"T{key}{i}", pts, R, "ink", f"{key}_Grp", sides=6, sub=3, col2="tip", smooth=False)
        S = mk.spline(pts, 3)
        for j in range(3, 15, 2):  # petites lueurs en pixels
            s = S[min(j, len(S) - 1)]
            r = 15.5 * (1 - j / 26)
            mk.cbox(f"Td{key}{i}{j}", (s.x + rnd.uniform(-6, 6), s.y + r * sy, s.z), (6, 5, 6), "lil_lt", f"{key}_Grp", ch=0)
fxg = vk.fx_burst("FX_Echo", (0, -1.6, 1.4), 18, 0.1, "fx_echo", radius=0.9, spread_z=0.5, seed=2)
vo.anim_hover(0.1, 7)
for q, key in enumerate(TEN):
    for sg in ("Move", "Idle"):
        dk.anim_sway(f"{key}_Grp", sg, 9, axis=0, turns=2 if sg == "Move" else 1, phase=q * 0.2)
dk.anim_hook("Head_Grp", 0.6)
dk.anim_attack("Head_Grp", lunge=0.7, fx=fxg, glow="star")
mk.done(OUT, "echo_jelly.blend", RENDER, ANIM)
