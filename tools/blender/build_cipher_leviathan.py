"""Cipher-Leviathan (Légendaire) : serpent du vide au visage-monolithe fendu, ailes de tablettes gravées, chaînes de glyphes.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_cipher_leviathan.py -- --out assets\\monsters\\cipher_leviathan [--norender] [--noanim]
Coordonnées en pixels de la planche agrandie 2 fois (mesh_kit, desert_kit, void_kit) ; exporté par export_monster_mesh.py.
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import desert_kit as dk  # noqa: E402
import mesh_kit as mk  # noqa: E402
import void_kit as vo  # noqa: E402
import voxel_kit as vk  # noqa: E402
from desert_kit import cell, noise  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Vector  # noqa: E402
from voxel_kit import k  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/cipher_leviathan")

HEX = {
    "ink": "0c0a1c", "dp": "1f1a3e", "base": "2f2858", "mid": "463d78", "lt": "6656a0", "belly": "7b69ac", "belly_dk": "54488a", "wisp": "8a74c8", "wisp_lt": "ab92dc", "slate": "57697e", "slate_lt": "74879a", "slate_dk": "3c4a60",
    "fea": "c4a2d0", "fea_lt": "dcc0e4", "fea_dk": "9c7cb2", "bone": "c0a6c8",
}
GLOW = {"slit": ("ec78f4", 1.5), "slit_lt": ("ffc4ff", 1.8), "rune": ("e45ce8", 1.2), "chain": ("f08cec", 1.0), "fx_rune": ("ec78f4", 1.0)}
mk.setup("CipherLeviathan", HEX, GLOW, px_height=495, height=4.6, texel=0.06, seed=55)
mk.group("Torso_Grp", (0, -170, 260))
mk.group("Head_Grp", (0, -170, 372))
P = [(0, -178, 372), (0, -198, 300), (0, -200, 220), (0, -176, 138), (0, -112, 80), (0, -26, 66), (0, 60, 92), (0, 132, 144), (0, 200, 190), (0, 262, 202)]
RAD = [56, 62, 62, 62, 64, 60, 52, 44, 34, 24]
SPLIT = [("Torso", 0.34, None), ("Tail0", 0.52, (0, -150, 108)), ("Tail1", 0.68, (0, -36, 68)), ("Tail2", 0.84, (0, 78, 104)), ("Tail3", 1.0, (0, 166, 168))]
for i in range(4):
    mk.group(f"Tail{i}_Grp", SPLIT[i + 1][2], f"Tail{i - 1}_Grp" if i else None)
mk.group("Tail4_Grp", (0, 262, 202), "Tail3_Grp")
SIDES = {"L": 1, "R": -1}
for key, sx in SIDES.items():
    mk.group(f"Wing{key}_Grp", (84 * sx, -150, 326))
mk.group("Chain_Grp", (0, -176, 230))
C = 13


def scale(x, y, z, n, t, up):
    r = cell(26, x, y, z)
    front = n[1] < 0 and t < 0.42 and abs(x) < 46  # ventre à plaques, plus clair
    under = n[2] < 0 and t > 0.3
    if front or under:
        if (int(z / 13) if front else int(y / 13)) % 4 == 0:
            return "belly_dk"
        return "belly" if r > 0.3 else "lt"
    if t > 0.86:
        return mk.mix("mid", "wisp", (t - 0.86) / 0.14)
    if n[2] > 0:
        return "mid" if r > 0.55 else "base"
    return "lt" if cell(13, x, y, z) > 0.93 else "base" if r > 0.35 else "dp"


vo.spine("Body", P, RAD, [(n, e) for n, e, _ in SPLIT], scale, C, e=3.2)
for i, (z, y, w) in enumerate(((330, -252, 66), (286, -262, 76), (236, -264, 78), (188, -258, 74), (140, -236, 66))):  # plaques ventrales en relief
    mk.cbox(f"Bib{i}", (0, y, z), (w, 18, 34), "belly" if i % 2 else "belly_dk", "Torso_Grp" if i < 4 else "Tail0_Grp", ch=3, rot=(-6 + i * -4, 0, 0), col_top="lt")

for i in range(26):  # écailles en blocs sur les flancs et le dos
    t = i / 26 * 8.2
    a, b = Vector(P[int(t)]), Vector(P[int(t) + 1])
    c, r = a.lerp(b, t % 1), RAD[int(t)] * (1 - t % 1) + RAD[int(t) + 1] * (t % 1)
    f = (t + 0.05) / 9
    g = next(n for n, e, _ in SPLIT if f <= e) + "_Grp"
    for sx in (1, -1):
        mk.cbox(f"Plate{i}{sx}", (c.x + (r - 3) * sx, c.y + (i % 3 - 1) * 12, c.z + (i % 2) * 12), (22, 36 - i * 0.5, 34 - i * 0.5), ("mid", "base", "lt")[(i * 2 + (sx > 0)) % 3], g, ch=3, col_top="lt")

# ---------------- TÊTE : MONOLITHE FENDU ----------------
G = "Head_Grp"


def mask(X, Y, Z):
    e = (np.abs(X) / 74) ** 2.6 + (np.abs(Z - 402) / 95) ** 2.6
    t = np.where(e < 0.62, -266, -254)
    return (e < 1) & (Y > t) & (Y < -222) & ~((np.abs(X) < 9) & (Z > 440))


def mask_col(x, y, z, n):
    if n[1] < 0:
        a = abs(x)
        if a < 6:
            return "ink"
        if a < 18 and 345 < z < 452:
            return "slit_lt" if a < 12 and 360 < z < 436 else "slit"
        if a < 24 and 338 < z < 460:
            return "dp"
        r = cell(12, x, z)
        return "slate_lt" if r > 0.7 else "slate_dk" if r < 0.16 else "slate"
    return "slate_dk" if n[2] <= 0 else "slate"


dk.vox("Mask", G, 6, (-78, -270, 304), (78, -222, 498), mask, mask_col)
SKULL = vo.layers([(330, 356, 46, -224, -110), (356, 440, 60, -224, -96), (440, 466, 52, -222, -112), (466, 482, 38, -220, -132)], 12)
dk.vox("Skull", G, 12, (-66, -228, 324), (66, -90, 492), SKULL, lambda x, y, z, n: "dp" if abs(x) < 8 and n[1] >= 0 and z > 440 else "mid" if n[2] > 0 else "base" if cell(24, x, y, z) > 0.4 else "dp")
for i, (z, y) in enumerate(((448, -88), (412, -80), (376, -84))):  # écailles de la nuque
    mk.cbox(f"Nape{i}", (0, y, z), (84 - i * 8, 26, 34), "base" if i % 2 else "mid", G, ch=3, rot=(12, 0, 0))

# ---------------- ÉPAULES ET AILES ----------------
for key, sx in SIDES.items():
    G = "Torso_Grp"
    mk.cbox(f"Pad{key}", (82 * sx, -196, 312), (34, 62, 72), "dp", G, ch=6, col_top="base")
    mk.cbox(f"PadF{key}", (88 * sx, -230, 312), (17, 8, 54), "rune", G, ch=0, glow="rune")
    dk.slab(f"PadS{key}", G, dk.GLYPHS[1 if sx > 0 else 5], {"#": "slit"}, ((101 * sx, -196, 312), (0, sx, 0), (0, 0, 1), (sx, 0, 0)), 11, 6)
    g = f"Wing{key}_Grp"
    U, V, N = Vector((0.84 * sx, 0.54, 0)), Vector((0, 0, 1)), Vector((0.54 * sx, -0.84, 0))
    O = Vector((78 * sx, -160, 330))

    def W(u, v, w=0.0):
        return O + U * u + V * v + N * w

    for i, (u, v, s) in enumerate(((10, 4, 44), (34, 26, 42), (56, 46, 42), (78, 66, 40), (100, 86, 36), (122, 100, 28))):  # bras en blocs
        mk.cbox(f"WArm{key}{i}", tuple(W(u, v)), (s, s * 0.9, s), "dp" if i % 2 else "base", g, ch=4, rot=(0, 0, 32 * sx), col_top="mid")
    # plumes-tablettes : planche gravée puis glyphe en crochet
    for i, (u, v, a, L, w) in enumerate(((112, 92, 14, 92, 30), (104, 74, -6, 128, 40), (90, 56, -26, 126, 42), (74, 40, -46, 122, 40), (54, 22, -64, 116, 38), (34, 6, -80, 92, 32))):
        ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
        d, q = U * ca + V * sa, V * ca - U * sa  # le long, en travers
        h, up = w * 0.62, 1 if i % 2 == 0 else -1
        out = [(0, -h * 0.7), (L * 0.68, -h), (L * 0.68, -h * 0.45), (L, -h * 0.45), (L, h * 0.3), (L * 0.84, h * 0.3), (L * 0.84, h), (L * 0.5, h), (0, h * 0.7)]
        hook = [(L * 0.96, -h * 0.45), (L * 1.24, -h * 0.45), (L * 1.24, h * 0.35), (L * 0.96, h * 0.35)]
        if up < 0:
            out, hook = [(x, -y) for x, y in reversed(out)], [(x, -y) for x, y in reversed(hook)]
        o = W(u, v, 5 - i * 3.2)
        mk.plate(f"Fea{key}{i}", out, 13, "fea" if i % 2 else "fea_lt", g, (tuple(o), tuple(d), tuple(q), tuple(N)), col_back="fea_dk")
        mk.plate(f"Tip{key}{i}", hook, 11, "fea_lt", g, (tuple(o + N * 1.5 + q * h * 0.5 * up), tuple(d), tuple(q), tuple(N)), col_back="fea_dk")
        for m, s in ((0.3, 4.6), (0.58, 4.6)):
            for side in (1, -1):
                dk.slab(f"Gl{key}{i}{m}{side}", g, dk.GLYPHS[(i * 2 + int(m * 10)) % 8], {"#": "rune"}, (tuple(o + d * L * m + N * side * 7.4), tuple(d), tuple(q), tuple(N * side)), s, 3)

# ---------------- CHAÎNES DE GLYPHES ----------------
for key, sx in SIDES.items():  # deux chaînes qui pendent des épaules
    Z = [(88, 276), (88, 262), (104, 262), (104, 236), (92, 236), (92, 214), (108, 214), (108, 190), (94, 190), (94, 172), (78, 172), (78, 152)]
    vo.bolt(f"Chain{key}", "Chain_Grp", [(x * sx, -206, z) for x, z in Z], 10, "chain")
    for i, (x, y, z) in enumerate(((118, -206, 226), (80, -206, 204), (116, -200, 176))):
        mk.cbox(f"Link{key}{i}", (x * sx, y, z), (12, 12, 12), "chain", "Chain_Grp", ch=0, glow="chain")
    mk.cbox(f"Tab{key}", (70 * sx, -212, 164), (26, 14, 44), "fea", "Torso_Grp", ch=2, col_top="fea_lt")
    dk.slab(f"TabG{key}", "Torso_Grp", dk.GLYPHS[3], {"#": "rune"}, ((70 * sx, -221, 164), (1, 0, 0), (0, 0, 1), (0, -1, 0)), 5, 3)
for i, (g, y, z, r, a) in enumerate((("Tail0", -96, 74, 74, 48), ("Tail1", 4, 72, 68, 92), ("Tail1", 46, 88, 62, 114), ("Tail2", 112, 132, 55, 126))):  # anneaux gravés autour du corps
    ax = Vector((0, math.sin(math.radians(a)), -math.cos(math.radians(a))))
    s, t = Vector((1, 0, 0)), ax.cross(Vector((1, 0, 0)))
    for j in range(16):
        b = j / 16 * math.tau
        p = Vector((0, y, z)) + (s * math.cos(b) + t * math.sin(b)) * r * (1.0 + 0.07 * (j % 2))
        mk.cbox(f"Ring{i}{j}", tuple(p), (11, 11, 22 if j % 3 else 32), "chain" if j % 4 else "fea_lt", g + "_Grp", ch=0, rot=tuple(math.degrees(v) for v in (t * math.cos(b) - s * math.sin(b)).to_track_quat("Z", "Y").to_euler()), glow="chain" if j % 4 else None)
for i, (g, x, y, z, d) in enumerate((("Tail0", 58, -160, 104, (0.7, -0.5, -0.8)), ("Tail0", 62, -110, 74, (0.8, 0.4, -0.6)), ("Tail1", 56, -10, 62, (0.8, 0.5, -0.5)), ("Tail2", 46, 84, 100, (0.8, 0.6, -0.3)), ("Torso", 58, -196, 170, (0.8, -0.3, -0.7)))):  # griffes d'os
    for sx in (1, -1):
        a = Vector((x * sx, y, z))
        b = a + Vector((d[0] * sx, d[1], d[2])).normalized() * 34
        c = b + Vector((0.95 * sx, d[1] * 0.4, 0.15)).normalized() * 24
        vo.seg(f"Claw{i}{sx}", tuple(a), tuple(b), 18, "bone", g + "_Grp", over=4, ch=3, col_top="fea_lt")
        vo.seg(f"ClawT{i}{sx}", tuple(b), tuple(c), 14, "fea_lt", g + "_Grp", over=4, ch=3, taper=(0.7, 0.7))

# ---------------- QUEUE QUI SE DISSOUT ----------------
def curl(name, pts, w, cols):
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        lo, hi = [min(a[q], b[q]) for q in range(3)], [max(a[q], b[q]) for q in range(3)]
        s = w * (1 - 0.4 * i / len(pts))
        mk.cbox(f"{name}{i}", tuple((x + y) / 2 for x, y in zip(lo, hi)), tuple(y - x + s for x, y in zip(lo, hi)), cols[i % len(cols)], "Tail4_Grp", ch=0, col_top="wisp_lt")


curl("CurlA", [(0, 254, 204), (0, 290, 204), (0, 290, 182), (0, 322, 182), (0, 322, 146), (0, 346, 146), (0, 346, 100), (0, 326, 100), (0, 326, 62), (0, 288, 62), (0, 288, 44), (0, 246, 44), (0, 246, 70), (0, 268, 70), (0, 268, 88)], 30, ["wisp", "lt", "wisp"])
curl("CurlB", [(8, 270, 224), (8, 316, 224), (8, 316, 206), (8, 350, 206), (8, 350, 184), (8, 376, 184)], 18, ["lt", "wisp"])
curl("CurlC", [(-10, 336, 128), (-10, 374, 128), (-10, 374, 104), (-10, 396, 104)], 17, ["wisp", "wisp_lt"])
curl("CurlD", [(-10, 250, 226), (-10, 226, 226), (-10, 226, 246), (-10, 262, 246)], 14, ["lt", "wisp"])

# ---------------- ANIMATIONS ----------------
fx = vk.fx_burst("FX_Rune", (0, -3.4, 2.4), 26, 0.14, "fx_rune", radius=1.3, spread_z=0.9, seed=2)
vo.anim_hover(0.16, 5)
for i in range(5):
    for sg, amp in (("Move", 6), ("Idle", 3.5)):
        dk.anim_sway(f"Tail{i}_Grp", sg, amp, axis=2, turns=1, phase=-0.14 * i)
        dk.anim_sway(f"Tail{i}_Grp", sg, amp * 0.6, axis=0, turns=1, phase=0.3 - 0.14 * i)
    for f, a in ((0, 0), (10, 5), (17, -8), (28, 4), (41, 0)):
        k(f"Tail{i}_Grp", "Attack", f, rot=(0, 0, a))
for key, sx in SIDES.items():
    g = f"Wing{key}_Grp"
    for f in range(0, 48, 4):
        f = min(f, 47)
        k(g, "Move", f, rot=(0, -sx * (4 + 20 * math.sin(math.tau * 2 * f / 47)) * min(1, f / 4, (47 - f) / 4), 0))
        k(g, "Idle", f, rot=(0, -sx * 6 * math.sin(math.tau * f / 47), 0))
    for f in range(4, 33, 4):
        k(g, "Hook", f, rot=(0, -sx * (26 if (f // 4) % 2 else -8), 0))
    for f, a in ((0, 0), (10, 34), (17, -16), (28, 8), (41, 0)):
        k(g, "Attack", f, rot=(0, -sx * a, 0))
dk.anim_hook("Head_Grp", 0.6)
dk.anim_attack("Head_Grp", lunge=0.7, fx=fx, glow="slit", dip=10)
mk.done(OUT, "cipher_leviathan.blend", RENDER, ANIM)
