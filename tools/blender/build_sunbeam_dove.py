"""Sunbeam-Dove (Peu commun, Îles célestes) : colombe blanche aux longues plumes de soleil, une auréole au-dessus de la tête.
Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_sunbeam_dove.py -- --out assets\\monsters\\sunbeam_dove [--norender] [--noanim]
Coordonnées en pixels de la planche ; exporté par export_monster_mesh.py.
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
import world_kit as wk  # noqa: E402
from mathutils import Vector  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/sunbeam_dove")
HEX = {"wh": "f7f3ef", "wh_lt": "fffdfa", "wh_dk": "dfdad8", "px": "d3cfcd", "cream": "fbe9c4", "g0": "f8c866", "g1": "eda63c", "g2": "fbd680", "tip": "ffeba6",
       "beak": "eeb04a", "beak_dk": "c98730", "leg": "b9793a", "leg_lt": "cf9148", "leg_dk": "8f5a2a", "brow": "5a3420", "brow_dk": "3a2116"}
GLOW = {"eye": ("ff9a1e", 1.3), "halo": ("ffe48a", 1.1), "sun": ("ffd070", 0.9)}
mk.setup("SunbeamDove", HEX, GLOW, px_height=222, height=3.2, texel=0.045, seed=44, grain=0.25)
mk.group("Torso_Grp", (0, 0, 84))
mk.group("Head_Grp", (0, -44, 128))
mk.group("WingL_Grp", (36, -10, 112))
mk.group("WingR_Grp", (-36, -10, 112))
mk.group("Legs_Grp", (0, -4, 40))
mk.group("Tail_Grp", (0, 56, 62))
mk.group("Motes_Grp", (0, 20, 110))
rnd = random.Random(8)


def ring(z, y0, y1, w, tilt=0.0):
    """Anneau octogonal (coins coupés) ; tilt = l'arrière plus bas que l'avant."""
    cx, cy = w * 0.42, (y1 - y0) * 0.24
    pts = [(-w + cx, y0), (w - cx, y0), (w, y0 + cy), (w, y1 - cy), (w - cx, y1), (-w + cx, y1), (-w, y1 - cy), (-w, y0 + cy)]
    return [(x, y, z - tilt * (y - y0) / (y1 - y0)) for x, y in pts]


# ---------------- CORPS ----------------
G = "Torso_Grp"
BODY = [(34, -34, 46, 24, -8), (44, -52, 62, 34, -4), (64, -62, 74, 40, 0), (84, -64, 66, 40, 6), (104, -62, 48, 38, 12), (124, -56, 16, 33, 10), (140, -50, -2, 27, 4)]
mk.loft("Body", [ring(*r) for r in BODY], lambda i, j: "wh_dk" if i == 0 else "wh_lt" if i > 4 else "wh", G, facet=0.025)
for r in range(6):  # petits pixels gris du poitrail
    for i in range(7):
        x, z = (i - 3) * 9.5 + (r % 2) * 4.7, 118 - r * 9
        if abs(x) < 24 - abs(r - 2.2) * 2.4 and (i + r) % 2 == 0 or (abs(x) < 24 and rnd.random() > 0.72):
            front = -60.5 if z > 104 else -62.8 if z > 84 else -63
            mk.cbox(f"Px{r}{i}", (x, front + (z > 112) * 2.4, z), (6.4, 3.4, 6.4), "wh_dk" if rnd.random() > 0.35 else "px", G, ch=0)
for sx in (1, -1):
    for i in range(4):  # quelques pixels sur les flancs
        mk.cbox(f"Fl{sx}{i}", (39.6 * sx, -30 + i * 13, 58 + (i % 2) * 9), (2.4, 7, 7), "px", G, ch=0)

# ---------------- TÊTE ----------------
G = "Head_Grp"
HEAD = [(120, -66, -14, 24), (134, -76, -18, 28), (150, -82, -22, 30), (168, -82, -24, 30), (180, -72, -32, 22)]
mk.loft("Skull", [ring(*r) for r in HEAD], lambda i, j: "wh_lt" if i > 2 else "wh", G, facet=0.02)
mk.hull("BeakT", [(-9, -80, 154), (9, -80, 154), (-11, -80, 143), (11, -80, 143), (-4, -98, 147), (4, -98, 147), (-2.5, -102, 137), (2.5, -102, 137), (0, -92, 137)], "beak_dk", G, col_top="beak")
mk.hull("BeakB", [(-8, -78, 143), (8, -78, 143), (-6, -78, 135), (6, -78, 135), (0, -93, 138)], "beak_dk", G)
for sx in (1, -1):  # œil d'ambre dans un cadre brun, à cheval sur l'angle du visage
    mk.cbox(f"Fr{sx}", (24.5 * sx, -71.5, 157), (14, 20, 20), "brow_dk", G, ch=1.2, rot=(0, 0, 42 * sx))
    mk.cbox(f"Eye{sx}", (26.8 * sx, -74.2, 153.5), (13, 15.5, 12), "eye", G, ch=0.8, glow="eye", rot=(0, 0, 42 * sx))
    mk.cbox(f"Pup{sx}", (28.3 * sx, -76.2, 157), (12, 5, 9), "brow", G, ch=0.6, rot=(0, 0, 42 * sx))
    mk.cbox(f"Brow{sx}", (25 * sx, -71, 169), (19, 26, 5), "wh_lt", G, ch=1.4, rot=(0, 0, 42 * sx))
for i in range(12):  # auréole
    a = (i + 0.5) / 12 * math.tau
    mk.cbox(f"Halo{i}", (29 * math.cos(a), -46 + 25 * math.sin(a), 196), (15.6, 7, 7), "halo", G, ch=0.6, glow="halo", rot=(0, 0, math.degrees(math.atan2(25 * math.cos(a), -29 * math.sin(a)))))

# ---------------- PATTES ----------------
G = "Legs_Grp"
for sx in (1, -1):
    mk.cbox(f"Th{sx}", (17 * sx, -2, 38), (24, 30, 18), "wh", G, ch=3)
    mk.cbox(f"Shin{sx}", (17 * sx, -2, 19), (10, 11, 32), "leg", G, ch=1.4, col_top="leg_lt")
    for i in range(3):
        mk.cbox(f"Toe{sx}{i}", (17 * sx + (i - 1) * 8.4, -16, 5), (7.4, 28, 10), "leg", G, ch=1.4, col_top="leg_lt", rot=(0, 0, (i - 1) * 9))
        mk.cbox(f"Cl{sx}{i}", (17 * sx + (i - 1) * 10.6, -31, 3.4), (5, 6, 6.4), "leg_dk", G, ch=1, rot=(0, 0, (i - 1) * 9))
    mk.cbox(f"Heel{sx}", (17 * sx, 11, 4.5), (8, 16, 9), "leg", G, ch=1.4)


# ---------------- PLUMES ----------------
def feather(name, grp, o, d, n, L, w, cols, thick=6.0, r0=0.0):
    """Planchette arrondie en segments : du blanc à l'or, bout biseauté. o = racine, d = direction, n = face visible."""
    d, n = Vector(d).normalized(), Vector(n).normalized()
    s = d.cross(n).normalized()
    n = s.cross(d)
    k = len(cols)
    for i, c in enumerate(cols):
        t0, t1 = r0 + (1 - r0) * i / k, r0 + (1 - r0) * (i + 1) / k
        last = i == k - 1
        wid = lambda t: w / 2 * (0.62 + 0.38 * min(1, t / 0.6))  # noqa: E731
        pts = []
        for t, f in ((t0, 1), (t0 + (t1 - t0) * (0.6 if last else 1), 1)) + (((t1, 0.62),) if last else ()):
            for a in (-1, 1):
                for e, q in ((1, 0.5), (0.7, 1)):
                    for b in (-1, 1):
                        pts.append(tuple(Vector(o) + d * L * t + s * a * wid(t) * e * f + n * b * thick / 2 * q))
        g = c if c in GLOW else None
        mk.hull(f"{name}_{i}", pts, c, grp, glow=g)


GOLD = [("g1", "g1", "g0", "g2", "tip"), ("g1", "g0", "g1", "g2", "tip"), ("g1", "g1", "g2", "g0", "tip")]
# rémiges d'or de haut en bas : (avancée le long du bras, angle, longueur)
LONG = [(48, 47, 142), (48, 36, 142), (46, 25, 134), (42, 13, 124), (36, 0, 112), (29, -14, 100), (21, -29, 88), (12, -45, 74)]
for key, sx in (("L", 1), ("R", -1)):
    G = f"Wing{key}_Grp"
    U, N = Vector((0.68 * sx, 0.73, 0)), Vector((0.64 * sx, -0.74, 0.2)).normalized()
    root = Vector((38 * sx, -14, 104))

    def at(u, v, w=0.0, U=U, N=N, root=root):
        return root + U * u + Vector((0, 0, 1)) * v + N * w

    def way(a, U=U):
        return U * math.cos(math.radians(a)) + Vector((0, 0, 1)) * math.sin(math.radians(a))

    for i, (s, a, L) in enumerate(LONG):  # rang du fond : longues plumes d'or
        feather(f"Lg{key}{i}", G, at(s * 0.75, s * 0.8 + 4, -(i % 2) * 5), way(a), N, L * 1.1, 21, GOLD[i % 3], thick=7)
    for i in range(8):  # rang du milieu : plumes blanches bordées de crème
        a = 46 - i * 13
        feather(f"Md{key}{i}", G, at(34 - i * 3.6, 40 - i * 5, 6 + (i % 2) * 2.4), way(a), N, 74 - i * 3.6, 17.5, ("wh", "wh_lt", "cream"), thick=6)
    for i in range(6):  # couvertures blanches du dos de l'aile
        a = 44 - i * 16
        feather(f"Bk{key}{i}", G, at(30 - i * 4, 36 - i * 6, -9 - (i % 2) * 2), way(a), N, 60 - i * 4, 18, ("wh_lt", "wh"), thick=5)
    for i in range(6):  # petites couvertures
        a = 44 - i * 16
        feather(f"Sm{key}{i}", G, at(24 - i * 3.4, 30 - i * 5.4, 12 + (i % 2) * 2), way(a), N, 42 - i * 2, 16, ("wh_lt", "wh"), thick=6)
    # bras : du corps jusqu'au poignet, arrondi
    arm = [(-10, -10), (-8, 12), (10, 32), (30, 56), (42, 60), (44, 48), (30, 26), (16, 2), (4, -14)]
    mk.hull(f"Arm{key}", [tuple(at(u, v, w)) for u, v in arm for w in (8, 17)] + [tuple(at(u * 0.8 + 3, v * 0.8 + 4, 20)) for u, v in arm], "wh", G, col_top="wh_lt")

# ---------------- QUEUE ----------------
G = "Tail_Grp"
mk.hull("Rump", [(x * sx, y, z) for sx in (1, -1) for x, y, z in ((26, 44, 78), (28, 44, 46), (20, 78, 62), (20, 78, 44), (10, 92, 52))], "wh", G, col_top="wh_lt")
for i in range(7):
    k = (i - 3) / 3
    a = math.radians(46 * k)
    feather(f"Tl{i}", G, (k * 18, 66, 54 - abs(k) * 3 + (i % 2) * 3.4), (math.sin(a), math.cos(a), -0.50 - 0.1 * abs(k)), (0, 0.45, 1), 116 - 22 * abs(k), 19, GOLD[i % 3], thick=5.6)
for i in range(5):
    k = (i - 2) / 2
    a = math.radians(34 * k)
    feather(f"Tc{i}", G, (k * 13, 62, 62 - abs(k) * 4), (math.sin(a), math.cos(a), -0.50), (0, 0.45, 1), 56 - 8 * abs(k), 17, ("wh_lt", "wh", "cream"), thick=6)

for i in range(14):  # poussière de soleil
    a = i / 14 * math.tau
    r = rnd.uniform(118, 150)
    e = rnd.uniform(3.5, 6.5)
    mk.cbox(f"Mote{i}", (r * math.cos(a), 20 + r * math.sin(a), rnd.uniform(40, 205)), (e, e, e), "sun", "Motes_Grp", ch=0, glow="sun", rot=(35, 20, 45))
wk.run(OUT, "sunbeam_dove.blend", RENDER, ANIM, "Head_Grp", None, ("Tail_Grp",), wings=(("WingL_Grp", -16), ("WingR_Grp", 16)), spin=("Motes_Grp",), glow="eye", fx="sun")
