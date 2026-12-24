"""Aurora-Phoenix (Secret, Montagnes glacées) : phénix de glace aux ailes et à la traîne d'aurore boréale.
Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_aurora_phoenix.py -- --out assets\\monsters\\aurora_phoenix [--norender] [--noanim]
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
import world_kit as wk  # noqa: E402
from desert_kit import cell, noise  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/aurora_phoenix")
HEX = {"fur": "dfe3ee", "fur_lt": "eaedf6", "fur_dk": "d0d6e4", "b": "a9cbe6", "b_lt": "c4def0", "b_dk": "86aed0", "shade": "8f9db8", "blk": "1c1d28", "ear": "6f86a8", "ear_dk": "546a8c", "cry": "8ad2f0", "cry_lt": "e2f8ff", "cry_dk": "56aedd"}
from mathutils import Vector  # noqa: E402

HEX = {"ic": "c3dbe8", "ic_lt": "e6f3fa", "ic_dk": "98bcd2", "ic_b": "7fb4d4", "beak": "565d72", "beak_dk": "3e4458", "leg": "5c6378", "leg_lt": "7a8298", "white": "f6fbff",
       "g0": "1f8a6c", "g1": "2fb380", "g2": "4fce8c", "g3": "86e8a8", "teal": "35a6b0", "blue": "4f8ad8", "vio": "7b56c8", "vio_lt": "a87be0", "sky": "8fd0ea"}
GLOW = {"eye": ("48f4f0", 1.8), "aur": ("5cf0a4", 0.9), "auv": ("a26cf0", 0.9)}
mk.setup("AuroraPhoenix", HEX, GLOW, px_height=520, height=4.0, texel=0.045, seed=35, grain=0.5)
C = 9
mk.group("Torso_Grp", (0, 20, 210))
mk.group("Head_Grp", (0, -34, 306))
mk.group("WingL_Grp", (58, 14, 262))
mk.group("WingR_Grp", (-58, 14, 262))
mk.group("Legs_Grp", (0, 0, 120))
mk.group("Tail0_Grp", (0, 104, 150))
mk.group("Tail1_Grp", (0, 250, 96), "Tail0_Grp")
mk.group("Motes_Grp", (0, 60, 260))


def ice(x, y, z, n):
    """Plumage de glace : damier de bleus pâles, plus sombre dessous."""
    r = cell(C * 2, x, y, z) * 0.8 + cell(C, x, y, z) * 0.2
    q = cell(27, x, y, z, 2)
    if n[2] < -0.5 or r < 0.07:
        return "ic_dk"
    return "ic_lt" if r > 0.68 or n[2] > 0.5 else "ic_b" if q > 0.86 and r < 0.4 else "ic"


# ---------------- CORPS ----------------
G = "Torso_Grp"
body = wk.Path([(0, -40, 330), (0, -46, 282), (0, -42, 226), (0, -4, 172), (0, 62, 138), (0, 112, 136)], [38, 48, 68, 74, 58, 30], e=3.2)
body.vox("Body", G, C, ice)
for r, (z, y, w) in enumerate(((292, -94, 40), (262, -106, 54), (230, -112, 62), (198, -104, 62), (166, -84, 54))):  # chevrons du poitrail
    for sx in (1, -1):
        for i in range(4):
            t = i / 3
            mk.cbox(f"Chv{r}{sx}{i}", (sx * (6 + w * t), y + 30 * t * t, z + 26 * t - 8), (w / 3 + 5, 18, 17), "white" if r % 2 == 0 else "ic_lt", G, ch=0, rot=(0, 0, 18 * sx * t))
for i in range(7):  # dos en écailles
    mk.cbox(f"Bk{i}", (0, 18 + i * 13, 262 - i * 15), (74 - i * 6, 22, 24), "ic_lt" if i % 2 else "ic_b", G, ch=0, rot=(-46, 0, 0))

# ---------------- TÊTE ----------------
G = "Head_Grp"
dk.vox("Skull", G, C, (-60, -120, 290), (60, 50, 410), dk.union(dk.ell(0, -44, 348, 44, 50, 46, 2.8), dk.box(-32, 32, -92, -40, 320, 366)), ice)
mk.hull("BeakT", [(x * sx, y, z) for sx in (1, -1) for x, y, z in ((19, -86, 354), (20, -86, 334), (13, -110, 351), (13, -110, 332), (5, -132, 338), (3, -140, 314), (5, -126, 324))], "beak_dk", G, col_top="beak")
mk.hull("BeakB", [(x * sx, y, z) for sx in (1, -1) for x, y, z in ((14, -86, 332), (12, -86, 320), (6, -114, 326), (5, -110, 320))], "beak_dk", G)
for sx in (1, -1):
    mk.cbox(f"Eye{sx}", (38 * sx, -86, 358), (30, 22, 15), "eye", G, ch=2, glow="eye", rot=(0, 0, 36 * sx))
    mk.cbox(f"Brow{sx}", (38 * sx, -80, 376), (44, 26, 12), "white", G, ch=2, rot=(8, -18 * sx, 34 * sx))
    mk.cbox(f"Chk{sx}", (42 * sx, -54, 330), (16, 44, 20), "ic_lt", G, ch=2)


def quill(name, grp, p, d, L, w, bendy=0.2):
    """Plume de glace effilée, recourbée au bout."""
    d = Vector(d).normalized()
    p = Vector(p)
    q = [p, p + d * L * 0.45 + Vector((0, 0, L * 0.02)), p + d * L * 0.8 + Vector((0, -bendy * L * 0.1, bendy * L * 0.25)), p + d * L + Vector((0, -bendy * L * 0.15, bendy * L * 0.6))]
    mk.tube(name, [tuple(v) for v in q], [w, w * 1.15, w * 0.8, w * 0.35], "ic_lt", grp, sides=4, sub=2, col2="ic_b", smooth=False, flat=0.7)


for i, (y, z, d, L) in enumerate(((-66, 386, (0, 0.12, 1), 96), (-46, 390, (0, 0.5, 1), 128), (-24, 384, (0, 0.95, 1), 128), (-8, 366, (0, 1.4, 0.9), 112), (0, 344, (0, 1.4, 0.4), 84))):
    quill(f"Cr{i}", G, (0, y, z), d, L, 15)
    if i:
        for sx in (1, -1):
            quill(f"Cs{i}{sx}", G, (26 * sx, y + 4, z - 14), (0.5 * sx + 0.1 * i * sx, d[1], d[2] * 0.9), L * 0.84, 14)

# ---------------- PATTES ----------------
G = "Legs_Grp"
for sx in (1, -1):
    dk.vox(f"Thigh{sx}", G, C, (min(8 * sx, 80 * sx), -50, 66), (max(8 * sx, 80 * sx), 50, 170), dk.union(dk.box(min(15 * sx, 68 * sx), max(15 * sx, 68 * sx), -38, 34, 112, 164), dk.box(min(20 * sx, 60 * sx), max(20 * sx, 60 * sx), -28, 24, 78, 120)), ice)
    mk.cbox(f"Shin{sx}", (40 * sx, -4, 50), (22, 24, 76), "leg", G, ch=2, col_top="leg_lt")
    for i in range(3):
        x = 40 * sx + (i - 1) * 20
        mk.cbox(f"ToeA{sx}{i}", (x, -30, 15), (16, 46, 24), "leg", G, ch=2, col_top="leg_lt", rot=(0, 0, (i - 1) * 8))
        mk.hull(f"Claw{sx}{i}", [(x + a * 7, y, z) for a in (-1, 1) for y, z in ((-50, 26), (-50, 4), (-62, 18))] + [(x + (i - 1) * 3, -76, 1)], "beak_dk", G, col_top="beak")
    mk.cbox(f"Heel{sx}", (40 * sx, 26, 11), (14, 34, 18), "leg", G, ch=2, col_top="leg_lt")

# ---------------- AILES : bras de glace en marches, rémiges d'aurore ----------------
W, H, CW = 46, 50, 8.6
SHOULDER, ELBOW = (3, 14), (18, 22)
# plumes de haut en bas : (origine sur le bras 0..1, angle, longueur, demi-largeur)
FE = [(1, 64, 28, 3), (1, 50, 28, 3.6), (0.98, 36, 27, 3.6), (0.92, 22, 25, 3.6), (0.84, 8, 22, 3.6), (0.72, -6, 20, 3.4), (0.56, -20, 17, 3.2), (0.38, -34, 14, 3), (0.2, -48, 12, 2.8)]


def feather(t, o, k, i, j):
    """Couleur d'aurore : verts rayés de lumière, puis bleu et violet aux pointes ; un trait sombre sépare les plumes."""
    v = t + (noise(i // 2, k) - 0.5) * 0.16
    streak = noise(i // 2, k, 3)
    if o <= -3 and t < 0.8:
        return "g0" if v < 0.7 else "blue"
    if v > 0.93:
        return "auv" if streak > 0.8 else "vio_lt" if o > 0 else "vio"
    if v > 0.8:
        return "vio" if streak > 0.6 else "blue"
    if v > 0.7:
        return "teal"
    return "aur" if streak > 0.95 else "g3" if streak > 0.55 else "g2" if streak > 0.2 else "g1"


def wing_cells():
    cells = {}
    arm = lambda s: (SHOULDER[0] + (ELBOW[0] - SHOULDER[0]) * s, SHOULDER[1] + (ELBOW[1] - SHOULDER[1]) * s)  # noqa: E731
    for k in range(len(FE) - 1, -1, -1):
        s, a, L, half = FE[k]
        x0, y0 = arm(s)
        x, y = x0, y0
        for step in range(int(L * 3)):
            t = step / 3 / L
            th = math.radians(a - 10 * math.sin(t * 3) + 62 * max(0, t - 0.8) / 0.2 * (k > 0))  # creux, puis pointe relevée en crochet
            x, y = x + math.cos(th) / 3, y + math.sin(th) / 3
            w = half * (1 if t < 0.6 else 1 - (t - 0.6) / 0.4 * 0.72)
            for q in range(-6, 7):
                o = q / 2
                if abs(o) > w:
                    continue
                i, j = round(x - o * math.sin(th)), round(y + o * math.cos(th))
                if 0 <= i < W and 0 <= j < H:
                    cells[(i, j)] = (feather(t, o, k, i, j), 12 + 2.6 * (len(FE) - k) + (3 if o > 0 else 0))
    # bras de glace en marches : de l'épaule au coude, puis le long de la première rémige
    x, y, L = *ELBOW, FE[0][2]
    path = [arm(q / 40) for q in range(41)]
    for q in range(int(L * 3 * 0.72)):
        th = math.radians(FE[0][1] - 10 * math.sin(q / L))
        x, y = x + math.cos(th) / 3, y + math.sin(th) / 3
        path.append((x - 1.5 * math.sin(th), y + 1.5 * math.cos(th)))
    for step, (x, y) in enumerate(path):
        t = step / len(path)
        x, y = math.floor(x / 2) * 2, math.floor(y / 2) * 2
        for dx in range(-2, 2):
            for dy in range(-round(5 - 4 * t), 5 - round(2 * t)):
                i, j = int(x + dx), int(y + dy)
                if 0 <= i < W and 0 <= j < H:
                    r = noise(i // 2, j // 2, 9)
                    cells[(i, j)] = ("white" if r > 0.5 or dy > 1 else "ic_lt" if r > 0.2 else "ic", 48 - 10 * t - (8 if dy < -2 else 0))
    return cells


CELLS = wing_cells()
for key, sx in (("L", 1), ("R", -1)):
    U, V = Vector((0.74 * sx, 0.67, 0)).normalized(), Vector((0, 0.10, 1)).normalized()
    N = Vector((0.67 * sx, -0.74, 0.08)).normalized()
    root = Vector((54 * sx, 16, 262))
    o = root + U * (W / 2 - SHOULDER[0]) * CW + V * (H / 2 - SHOULDER[1] - 2) * CW

    def cup(p, sx=sx, root=root, U=U, N=N):
        """Aile creuse : le bout revient vers l'avant."""
        q = Vector(p)
        d = max(0, (q - root).dot(U)) / 300
        return tuple(q + N * (26 * math.sin(d * 3.1)))

    dk.slab_cells(f"Wing{key}", f"Wing{key}_Grp", CELLS, W, H, (tuple(o), tuple(U), tuple(V), tuple(N)), CW, back={k: v[0] for k, v in CELLS.items()}, xf=cup)
    # couvertures de l'épaule, en relief sur le corps
    for i in range(5):
        mk.cbox(f"Cov{key}{i}", ((52 + i * 9) * sx, 0 + i * 9, 262 - i * 13), (44, 40, 20), "white" if i % 2 == 0 else "ic", f"Wing{key}_Grp", ch=0, rot=(0, 0, 38 * sx))


# ---------------- TRAÎNE : rubans d'aurore ----------------
def ribbon(name, pts, w, tone):
    """Ruban plat coupé en deux moitiés (articulation au milieu)."""
    P = mk.spline(pts, 6)
    m = next(i for i, p in enumerate(P) if p.y > 250)

    def half(suffix, grp, seg, t0, t1, caps):
        size = [(w * (1 - 0.72 * max(0, (t0 + (t1 - t0) * i / 5) - 0.25) ** 1.3), 9) for i in range(6)]
        total = sum((b - a).length for a, b in zip(seg, seg[1:]))

        def col(s, a, p, n):
            t = t0 + (t1 - t0) * s / total + (noise(p.y // 14, tone) - 0.5) * 0.1
            edge = abs(math.cos(a)) > 0.9
            if edge:
                return "sky" if t < 0.55 else "vio_lt"
            ramp = ("ic_lt", "g3", "g2", "g1", "teal", "blue", "vio", "vio_lt") if tone % 2 else ("ic", "sky", "teal", "g2", "g3", "teal", "blue", "vio_lt")
            c = ramp[max(0, min(7, int(t * 8)))]
            return "aur" if c == "g2" and noise(s // 9, tone, 4) > 0.7 else "auv" if c == "vio" and noise(s // 9, tone, 4) > 0.6 else c

        dk.pipe(name + suffix, grp, [tuple(p) for p in seg], size, col, sides=8, px=9, sub=1, up=(0, 0, 1), caps=caps)

    half("A", "Tail0_Grp", P[: m + 2], 0, m / len(P), (True, True))
    half("B", "Tail1_Grp", P[m:], m / len(P), 1, (True, True))


for i, (pts, w) in enumerate((
        ([(0, 92, 150), (0, 150, 122), (0, 220, 82), (0, 290, 70), (0, 360, 96), (0, 424, 78)], 30),
        ([(20, 92, 146), (44, 150, 108), (72, 220, 62), (92, 290, 42), (118, 360, 58), (152, 430, 34)], 28),
        ([(-20, 92, 146), (-44, 150, 108), (-72, 220, 62), (-92, 290, 42), (-118, 360, 58), (-152, 430, 34)], 28),
        ([(14, 100, 156), (30, 170, 138), (40, 240, 118), (58, 300, 138), (80, 360, 176), (96, 420, 168)], 24),
        ([(-14, 100, 156), (-30, 170, 138), (-40, 240, 118), (-58, 300, 138), (-80, 360, 176), (-96, 420, 168)], 24),
        ([(34, 88, 140), (80, 140, 92), (112, 200, 46), (128, 262, 26), (160, 320, 40), (196, 372, 66)], 23),
        ([(-34, 88, 140), (-80, 140, 92), (-112, 200, 46), (-128, 262, 26), (-160, 320, 40), (-196, 372, 66)], 23))):
    ribbon(f"Rib{i}", pts, w, i // 2 + (i > 2))
for i in range(5):
    mk.cbox(f"Rump{i}", ((i - 2) * 22, 104 + 6 * (i % 2), 156 - abs(i - 2) * 9), (26, 44, 22), "ic_lt" if i % 2 else "ic", "Tail0_Grp", ch=0, rot=(-24, 0, 0))

rnd = random.Random(12)
for i in range(14):  # éclats d'aurore en suspension
    a = i / 14 * math.tau
    r = rnd.uniform(200, 270)
    e = rnd.uniform(8, 15)
    mk.cbox(f"Mote{i}", (r * math.cos(a), 60 + r * math.sin(a), rnd.uniform(90, 420)), (e, e, e), ("aur", "auv", "eye")[i % 3], "Motes_Grp", ch=0, glow=("aur", "auv", "eye")[i % 3], rot=(35, 20, 45))
wk.run(OUT, "aurora_phoenix.blend", RENDER, ANIM, "Head_Grp", None, ("Tail0_Grp", "Tail1_Grp"), wings=(("WingL_Grp", -18), ("WingR_Grp", 18)), spin=("Motes_Grp",), glow="eye", fx="aur")
