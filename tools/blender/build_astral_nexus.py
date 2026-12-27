"""Astral-Nexus (monstre de la Boutique) : titan de roche sombre et d'or, ailes de cristal ardent, noyau de lumière, halo et grand anneau.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_astral_nexus.py -- --out assets\\monsters\\astral_nexus [--norender] [--noanim]
Coordonnées en pixels de la planche agrandie 2 fois (vue de face, sol à 885) ; exporté par export_monster_mesh.py.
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

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/astral_nexus")
HEX = {"rock": "4a1a24", "rock_lt": "86343c", "rock_dk": "260a12", "red": "d3182a", "red_lt": "ff4a45", "red_dk": "7c0f22", "pink": "f0245a", "org": "ff7a1e", "yel": "ffbe34",
       "gold": "ec9420", "gold_lt": "ffc84a", "gold_dk": "a4500f"}
GLOW = {"star": ("fff2c4", 1.6), "core": ("ff5fa8", 1.4), "ember": ("ff5a48", 1.2)}
mk.setup("AstralNexus", HEX, GLOW, px_height=860, height=4.0, texel=0.05, seed=31, grain=0.4)
rnd = random.Random(12)

mk.group("Torso_Grp", (0, 0, 330))
mk.group("Head_Grp", (0, -50, 480))
mk.group("Tail_Grp", (0, 0, 230))
mk.group("Halo_Grp", (0, -20, 765), "Head_Grp")
mk.group("Orbit_Grp", (0, 20, 300))
for key, sx in (("L", 1), ("R", -1)):
    mk.group(f"Arm{key}_Grp", (170 * sx, -10, 430), "Torso_Grp")
    mk.group(f"Wing{key}_Grp", (150 * sx, 70, 460))
    mk.group(f"Low{key}_Grp", (110 * sx, 80, 300), f"Wing{key}_Grp")


def rock(name, p, s, grp, col="rock", top="rock_lt"):
    wk.rock(name, grp, p, s, col, col_top=top)


def star4(name, grp, p, r, w):
    x, y, z = p
    mk.hull(name + "V", [(x, y, z + r), (x, y, z - r * 1.1), (x - w, y, z), (x + w, y, z), (x, y - w * 0.8, z), (x, y + w * 0.8, z)], "star", grp, glow="star")
    mk.hull(name + "H", [(x - r * 0.62, y, z), (x + r * 0.62, y, z), (x, y, z + w), (x, y, z - w), (x, y - w * 0.7, z), (x, y + w * 0.7, z)], "star", grp, glow="star")


def gem(name, grp, p, r, h, col="red_dk", top="red_lt", glow=None):
    """Cristal à six pans, incliné au hasard."""
    pts = [(math.cos(i / 6 * math.tau) * r, math.sin(i / 6 * math.tau) * r, z) for i in range(6) for z in (-h * 0.22, h * 0.22)] + [(0, 0, h / 2), (0, 0, -h / 2)]
    mk.hull(name, pts, col, grp, col_top=top, at=p, rot=(rnd.uniform(-30, 30), rnd.uniform(-30, 30), rnd.uniform(0, 90)), glow=glow)


# ---------------- PLUME DE CRISTAL : lame à facettes, une teinte par facette ----------------
PROFILE = ((0.0, 0.30), (0.16, 0.72), (0.36, 1.0), (0.56, 0.94), (0.76, 0.62), (0.9, 0.27))


def crystal(name, grp, a, b, width, normal, stops, fire=0.0, thick=0.2, droop=0.0, rim=False):
    """Lame de a vers b. stops = [(part, couleur)] ; fire = part de feu (orange, jaune) sur le bord du bas."""
    a, b = Vector(a), Vector(b)
    d, L = (b - a).normalized(), (b - a).length
    n = Vector(normal)
    n = (n - d * n.dot(d)).normalized()
    s = d.cross(n)
    if s.z > 0:
        s = -s  # s = côté du bas
    verts, faces, cols = [], [], []

    def tint(t, low):
        t += rnd.uniform(-0.07, 0.07)
        c = stops[-1][1]
        for (t0, c0), (t1, c1) in zip(stops, stops[1:]):
            if t < t1:
                c = mk.mix(c0, c1, max(0, (t - t0) / (t1 - t0)))
                break
        if low and fire and t > 0.3:
            c = mk.mix(c, "yel" if rnd.random() < 0.45 else "org", min(1, fire * (0.5 + 0.7 * math.sin(min(1, (t - 0.3) / 0.6) * math.pi))))
        return mk.shade(c, rnd.uniform(0.84, 1.2))

    def curve(t):
        return a + d * L * t - Vector((0, 0, 1)) * droop * L * math.sin(t * math.pi)

    for t, w in PROFILE:
        c = curve(t)
        h = width / 2 * w
        for v in (s * h * rnd.uniform(0.92, 1.08), n * h * 2 * thick, -s * h * rnd.uniform(0.86, 1.0), -n * h * 2 * thick):
            verts.append(tuple(c + v))
    verts.append(tuple(b))
    m = len(PROFILE)
    for i in range(m - 1):
        t = (PROFILE[i][0] + PROFILE[i + 1][0]) / 2
        for j in range(4):
            q = (j + 1) % 4
            low = j in (0, 3)
            p = (i * 4 + j, i * 4 + q, i * 4 + 4 + q, i * 4 + 4 + j)
            for tri in (((p[0], p[1], p[2]), (p[0], p[2], p[3])) if (i + j) % 2 else ((p[0], p[1], p[3]), (p[1], p[2], p[3]))):
                faces.append(list(tri))
                cols.append([tint(t, low)] * 3)
    for j in range(4):
        faces.append([(m - 1) * 4 + j, (m - 1) * 4 + (j + 1) % 4, m * 4])
        cols.append([tint(0.97, j in (0, 3))] * 3)
    faces.append([3, 2, 1, 0])
    cols.append([mk.hexof("rock_dk")] * 4)
    if mk.volume(verts, faces) < 0:
        faces, cols = [f[::-1] for f in faces], [c[::-1] for c in cols]
    mk.add(name, verts, faces, grp, cols=cols)
    if rim:
        for side, k in (("a", 0), ("b", 2)):
            pts = [verts[i * 4 + k] for i in range(1, m)] + [tuple(b)]
            mk.tube(f"{name}_rim{side}", pts, [2.2] * (len(pts) - 1) + [0.8], "ember", grp, sides=3, sub=1, smooth=False, glow="ember")


# ---------------- ANNEAU D'OR SEGMENTÉ ----------------
def band(name, grp, pt, a0, a1, n, w, h, dark=5):
    """Anneau en segments : pt(angle) -> (x, y, z) ; un segment de roche tous les `dark`."""
    for i in range(n):
        p, q = (Vector(pt(a0 + (a1 - a0) * (i + k) / n)) for k in (0, 1))
        d = q - p
        stone = dark and i % dark == dark - 1
        c = "rock" if stone else ("gold", "gold_lt", "gold")[i % 3]
        g = 1.25 if stone else 1
        rot = tuple(math.degrees(v) for v in d.to_track_quat("X", "Z").to_euler())
        mk.cbox(f"{name}{i}", tuple((p + q) / 2), (d.length * 1.06, w * g, h * g), "rock_dk" if stone else "gold_dk", grp, rot=rot, ch=min(w, h) * 0.18, col_top=c)


# ================================================================ CORPS
T = "Torso_Grp"
mk.hull("Chest", [(x * k, y, z) for k in (-1, 1) for x, y, z in ((150, -20, 455), (165, 30, 420), (120, -110, 420), (100, -125, 330), (70, -95, 265), (60, 80, 460), (110, 95, 400), (80, 85, 290), (55, 45, 235), (50, -70, 230), (40, -60, 485))], "rock_dk", T, col_top="rock")
for i, (x, y, z, a, b, c) in enumerate(((95, -70, 445, 90, 80, 56), (140, 5, 455, 80, 90, 70), (108, -88, 385, 66, 60, 56), (92, -84, 318, 60, 56, 58), (72, -74, 268, 54, 56, 46), (100, 78, 430, 84, 60, 76), (92, 82, 350, 76, 54, 72), (62, 62, 278, 66, 60, 56), (132, 40, 372, 44, 84, 76), (106, 10, 296, 48, 90, 66), (48, -60, 488, 60, 60, 40))):
    for sx in (1, -1):
        rock(f"Ch{i}{sx}", (x * sx, y, z), (a, b, c), T, "rock" if i % 2 else "rock_dk")
for i in range(4):  # épine dorsale
    crystal(f"Spine{i}", T, (0, 88, 470 - 58 * i), (0, 170 - 12 * i, 510 - 58 * i), 46, (1, 0, 0), ((0, "rock_dk"), (0.5, "rock_lt"), (1, "red")), thick=0.35)

# noyau : rose taillé, étoile blanche, monture d'or (devant et, plus petite, dans le dos)
for key, y, sg, r in (("F", -128, -1, 62), ("B", 104, 1, 46)):
    zc = 362 if sg < 0 else 392
    ring = [(math.cos((i + 0.5) / 8 * math.tau), math.sin((i + 0.5) / 8 * math.tau)) for i in range(8)]
    mk.hull(f"Core{key}", [(x * r, y, zc + z * r) for x, z in ring] + [(x * r * 0.55, y + sg * 26, zc + z * r * 0.55) for x, z in ring], "pink", T, glow="core")
    star4(f"CoreS{key}", T, (0, y + sg * 28, zc), r * 0.78, r * 0.2)
    for i in range(8):
        a, b = ring[i], ring[(i + 1) % 8]
        pts = [(q[0] * r * k, y + sg * e, zc + q[1] * r * k) for q in (a, b) for k, e in ((0.98, 14), (1.34, 4), (0.98, -12), (1.34, -12))]
        mk.hull(f"Set{key}{i}", pts, "gold_dk" if i % 2 else "gold", T, col_top="gold_lt" if i % 2 else "gold")
    mk.hull(f"SetT{key}", [(-26, y, zc + r * 1.2), (26, y, zc + r * 1.2), (0, y + sg * 20, zc + r * 1.2), (0, y, zc + r * 1.85)], "gold", T, col_top="gold_lt")
    mk.hull(f"SetD{key}", [(-34, y, zc - r * 1.15), (34, y, zc - r * 1.15), (0, y + sg * 22, zc - r * 1.1), (0, y + 4, zc - r * 2.2)], "gold_dk", T, col_top="gold_lt")
for sx in (1, -1):  # plastron : deux lames d'or qui descendent des épaules
    for i, (p, q, w) in enumerate((((150, -100, 462), (84, -136, 400), 34), ((160, -74, 420), (106, -124, 350), 30), ((96, -112, 326), (30, -128, 262), 26))):
        a, b = Vector((p[0] * sx, p[1], p[2])), Vector((q[0] * sx, q[1], q[2]))
        crystal(f"Plas{i}{sx}", T, a, b, w * 1.5, (0, -1, 0.1), ((0, "gold_dk"), (0.4, "gold"), (1, "gold_lt")), thick=0.3)

# ---------------- QUEUE : pointe de cristal, flammes sur les côtés ----------------
Q = "Tail_Grp"
rows = ((262, 66, 58, "rock_dk", "rock"), (214, 58, 52, "rock", "red_dk"), (166, 50, 44, "red_dk", "red"), (118, 40, 34, "red", "red_lt"))
for i, (z, w, d, c0, c1) in enumerate(rows):
    mk.hull(f"Seg{i}", [(-w, 0, z), (w, 0, z), (0, -d, z + 14), (0, d, z + 14), (-w * 0.6, -d * 0.6, z + 26), (w * 0.6, -d * 0.6, z + 26), (w * 0.6, d * 0.6, z + 26), (-w * 0.6, d * 0.6, z + 26), (0, -d * 0.4, z - 52), (0, d * 0.4, z - 52)], c1, Q, col_top=c0)
crystal("Point", Q, (0, 0, 132), (0, 0, 0), 104, (0, -1, 0), ((0, "red_dk"), (0.35, "red"), (0.7, "red_lt"), (1, "pink")), fire=0.6, thick=0.4, rim=True)
for sx in (1, -1):
    for i, (z, r, up, y) in enumerate(((232, 104, 34, -22), (188, 112, 22, 18), (146, 108, 44, -16), (104, 92, 58, 12))):
        crystal(f"Fl{i}{sx}", Q, (34 * sx, y, z - 34), (r * sx, y * 2.4, z + up), 44, (0, -1, 0), ((0, "red_dk"), (0.5, "red"), (1, "red_lt")), fire=0.7, thick=0.3, droop=0.12)

# ---------------- TÊTE : masque d'or, cornes en segments, crête d'épines ----------------
H = "Head_Grp"
mk.hull("Neck", [(x, y, z) for x in (-44, 44) for y, z in ((-60, 470), (40, 470), (-70, 540), (30, 540))], "rock_dk", H, col_top="rock")
mk.hull("Skull", [(x * k, y, z) for k in (-1, 1) for x, y, z in ((62, -30, 590), (66, -40, 545), (50, -128, 556), (40, -140, 520), (24, -158, 500), (20, -140, 474), (50, -70, 490), (36, 40, 600), (40, 40, 530), (30, -96, 628), (20, 10, 636))], "rock_dk", H, col_top="rock_lt")
mk.hull("Jaw", [(x * k, y, z) for k in (-1, 1) for x, y, z in ((26, -146, 482), (14, -152, 462), (42, -76, 494), (30, -80, 466))], "rock", H)
for sx in (1, -1):
    mk.hull(f"Mask{sx}", [(0, -168, 506), (0, -156, 556), (22 * sx, -152, 536), (62 * sx, -122, 598), (44 * sx, -124, 606), (74 * sx, -92, 606), (100 * sx, -74, 668), (30 * sx, -130, 560)], "gold_dk", H, col_top="gold_lt")
    mk.hull(f"Eye{sx}", [(18 * sx, -152, 520), (50 * sx, -132, 538), (46 * sx, -132, 522), (24 * sx, -146, 512), (34 * sx, -148, 526)], "core", H, glow="core")
    crystal(f"Ear{sx}", H, (56 * sx, -70, 520), (104 * sx, -40, 556), 34, (0, -1, 0), ((0, "red_dk"), (1, "red")), thick=0.3)
    horn = mk.spline([(54 * sx, -20, 570), (110 * sx, -10, 556), (170 * sx, 0, 580), (208 * sx, 6, 625), (200 * sx, 4, 668), (160 * sx, 0, 690)], 2)
    for i, (p, q) in enumerate(zip(horn, horn[1:])):
        w = 58 - 4.0 * i
        rot = tuple(math.degrees(v) for v in (q - p).to_track_quat("X", "Z").to_euler())
        mk.cbox(f"Horn{sx}{i}", tuple((p + q) / 2), ((q - p).length * 1.1, w, w), "rock_dk", H, rot=rot, ch=w * 0.2, col_top="rock_lt" if i % 2 else "rock")
crystal("Crest", H, (0, -120, 590), (0, -70, 672), 40, (1, 0, 0), ((0, "red_dk"), (0.5, "red"), (1, "red_lt")), thick=0.4)
for i, (x, y, z, L) in enumerate(((0, -30, 630, 96), (0, 20, 610, 110), (0, 50, 570, 104), (0, 56, 526, 90), (34, -10, 612, 84), (38, 36, 584, 96), (40, 46, 536, 84))):
    for sx in (1, -1) if x else (1,):
        crystal(f"Mane{i}{sx}", H, (x * sx, y - 16, z - 14), ((x * 1.5) * sx, y + L * 0.86, z + L * 0.5), 42, (1, 0, 0), ((0, "rock_dk"), (0.6, "rock_lt"), (1, "red_dk")), thick=0.4)

# ---------------- HALO ----------------
A = "Halo_Grp"
band("Halo", A, lambda a: (200 * math.cos(a), -20 + 200 * math.sin(a), 765 + 34 * math.sin(a)), 0, math.tau, 20, 34, 20, dark=0)
star4("HaloStar", A, (0, -226, 752), 100, 20)

# ---------------- BRAS, ÉPAULES ET GRAND ANNEAU ----------------
CY, RX, RY, ZC, TILT = 60, 735, 300, 320, 74


def orbit(a):
    return (RX * math.cos(a), CY + RY * math.sin(a), ZC + TILT * math.sin(a))


gap = math.acos(262 / RX)  # l'anneau s'ouvre entre les deux mains
band("Ring", T, orbit, -gap, math.pi + gap, 40, 30, 30, dark=7)
for key, sx in (("L", 1), ("R", -1)):
    G = f"Arm{key}_Grp"
    rock(f"Sh{key}0", (190 * sx, -14, 470), (120, 120, 92), G)
    rock(f"Sh{key}1", (226 * sx, -10, 430), (90, 104, 84), G, "rock_dk")
    crystal(f"ShS{key}", G, (190 * sx, 30, 490), (232 * sx, 90, 600), 60, (1, 0, 0), ((0, "rock_dk"), (0.6, "rock_lt"), (1, "red_dk")), thick=0.35)
    hx, hy, hz = orbit(-gap)
    pts = [Vector(p) for p in ((226 * sx, -14, 416), (292 * sx, -40, 350), (318 * sx, -80, 296), (hx * sx + 22 * sx, hy + 20, hz + 6))]
    for i, (p, w) in enumerate(((pts[0].lerp(pts[1], 0.35), 84), (pts[0].lerp(pts[1], 0.85), 76), (pts[1].lerp(pts[2], 0.9), 88), (pts[2].lerp(pts[3], 0.5), 78))):
        rock(f"Up{key}{i}", tuple(p), (w, w, w * 0.92), G, "rock" if i % 2 else "rock_dk")
    crystal(f"Elb{key}", G, (324 * sx, -66, 300), (392 * sx, -10, 366), 50, (0, -1, 0), ((0, "gold_dk"), (0.5, "gold"), (1, "gold_lt")), thick=0.35)
    crystal(f"Elc{key}", G, (300 * sx, -112, 330), (334 * sx, -124, 232), 56, (0, -1, 0), ((0, "gold_dk"), (0.5, "gold_lt"), (1, "gold")), thick=0.35)
    # bracelet d'or qui ferme l'anneau
    mk.cbox(f"Cuff{key}", (hx * sx, hy, hz), (74, 66, 66), "gold_dk", G, rot=(0, 0, 14 * sx), ch=18, col_top="gold_lt")
    crystal(f"CuS{key}", G, (hx * sx - 20 * sx, hy - 6, hz + 4), (hx * sx - 86 * sx, hy - 26, hz + 26), 44, (0, -1, 0), ((0, "gold"), (1, "gold_lt")), thick=0.4)
    rock(f"Fist{key}", (hx * sx + 24 * sx, hy + 18, hz - 66), (92, 80, 76), G)
    for i in range(4):
        x = hx * sx + (24 + (i - 1.5) * 25) * sx
        crystal(f"Claw{key}{i}", G, (x, hy - 14, hz - 84), (x - 16 * sx, hy - 62, hz - 124), 26, (1, 0, 0), ((0, "rock"), (0.5, "red_dk"), (1, "red_lt")), thick=0.45)
    # pauldrons : deux arcs d'or, puis un cercle de lumière
    for j, (cy, cz, r) in enumerate(((-30, 446, 84), (34, 482, 74))):
        band(f"Pau{key}{j}", G, lambda a, cy=cy, cz=cz, r=r: (252 * sx - 26 * j * sx, cy + r * math.cos(a), cz + r * math.sin(a)), -0.3, math.pi + 0.3, 7, 36, 26, dark=0)
    mk.tube(f"ShR{key}", [(196 * sx + 108 * math.cos(i / 20 * math.tau), -16 + 96 * math.sin(i / 20 * math.tau), 474 + 16 * math.sin(i / 20 * math.tau)) for i in range(21)], 4.5, "ember", G, sides=4, sub=1, smooth=False, glow="ember")

# ================================================================ AILES
RED = ((0, "rock_dk"), (0.3, "red_dk"), (0.62, "red"), (0.85, "red_lt"), (1, "pink"))
DEEP = ((0, "rock_dk"), (0.45, "rock"), (0.75, "red_dk"), (1, "red"))
GOLD = ((0, "gold_dk"), (0.35, "gold"), (0.8, "gold_lt"), (1, "gold_lt"))
# (départ, pointe, largeur, teinte, feu, bord lumineux)
FEATHERS = (
    ((235, 110, 520), (795, 350, 860), 150, RED, 0.15, True),
    ((225, 120, 500), (715, 420, 700), 140, RED, 0.75, True),
    ((225, 100, 480), (800, 330, 650), 138, RED, 0.8, True),
    ((215, 120, 455), (668, 440, 540), 132, RED, 0.5, True),
    ((205, 100, 435), (648, 360, 415), 130, RED, 1.0, True),
    ((195, 120, 415), (538, 460, 335), 124, RED, 0.85, True),
    ((180, 100, 400), (408, 380, 300), 112, RED, 0.2, True),
    ((225, 90, 520), (548, 200, 768), 96, DEEP, 0, False),
    ((215, 100, 530), (436, 230, 760), 84, RED, 0.3, False),
    ((235, 74, 490), (590, 190, 668), 104, DEEP, 0, False),
    ((230, 70, 462), (560, 180, 560), 100, DEEP, 0, False),
    ((215, 70, 435), (500, 190, 455), 96, DEEP, 0, False),
    ((200, 70, 415), (430, 200, 372), 90, DEEP, 0, False),
    ((200, 60, 500), (315, 90, 748), 62, GOLD, 0, False),
    ((225, 50, 490), (452, 110, 722), 72, GOLD, 0, False),
    ((225, 44, 470), (410, 96, 606), 58, GOLD, 0, False),
    ((215, 44, 450), (372, 90, 512), 50, GOLD, 0, False),
)
for key, sx in (("L", 1), ("R", -1)):
    G = f"Wing{key}_Grp"
    rock(f"WR{key}0", (196 * sx, 76, 470), (110, 90, 110), G, "rock_dk")
    rock(f"WR{key}1", (150 * sx, 76, 450), (90, 80, 90), G)
    for i, (p, q, w, stops, fire, rim) in enumerate(FEATHERS):
        crystal(f"F{key}{i:02d}", G, (p[0] * sx, p[1], p[2]), (q[0] * sx, q[1], q[2]), w, (0.25 * sx, -1, 0.1), stops, fire=fire, thick=0.14 if w > 80 else 0.24, droop=-0.03, rim=rim)
    G = f"Low{key}_Grp"
    for i, (p, q, w, stops, fire) in enumerate((((110, 90, 320), (394, 300, 40), 116, RED, 1.0), ((95, 96, 310), (270, 360, 62), 100, RED, 0.3), ((120, 84, 330), (440, 300, 170), 90, DEEP, 0), ((90, 100, 330), (180, 470, 150), 96, RED, 0.7))):
        crystal(f"L{key}{i}", G, (p[0] * sx, p[1], p[2]), (q[0] * sx, q[1], q[2]), w, (0.25 * sx, -1, 0.1), stops, fire=fire, thick=0.15, rim=i < 2)

# ================================================================ DÉBRIS EN ORBITE, CERCLES DE LUMIÈRE
O = "Orbit_Grp"
for i in range(26):
    a = (i + rnd.uniform(0.1, 0.9)) / 26 * math.tau
    r = rnd.uniform(0.94, 1.12)
    p = (r * 730 * math.cos(a), 20 + r * 420 * math.sin(a), 300 + 60 * math.sin(a) + rnd.uniform(-190, 210))
    if i % 3 == 0:
        s = rnd.uniform(44, 74)
        mk.cbox(f"Cube{i}", p, (s, s, s), "rock_dk", O, rot=tuple(rnd.uniform(-40, 40) for _ in range(3)), ch=s * 0.12, col_top="rock_lt")
    else:
        h = rnd.uniform(64, 128)
        gem(f"Gem{i}", O, p, h * 0.32, h, "red_dk", "red_lt" if i % 2 else "pink")
for j, (r, z, w) in enumerate(((150, 176, 5), (118, 128, 4))):
    mk.tube(f"Swirl{j}", [(r * (1 - 0.18 * i / 20) * math.cos(i / 20 * 5.4 + j * 2), 20 + r * (1 - 0.18 * i / 20) * math.sin(i / 20 * 5.4 + j * 2), z + 26 * math.sin(i / 20 * 5.4) + 10 * i / 20) for i in range(21)], w, "ember", O, sides=4, sub=1, smooth=False, glow="ember")
wk.run(OUT, "astral_nexus.blend", RENDER, ANIM, "Head_Grp", None, wings=(("WingL_Grp", -12), ("WingR_Grp", 12)), sway=(("Tail_Grp", 6, 0, 1), ("LowL_Grp", 5, 0, 1), ("LowR_Grp", 5, 0, 1)), spin=("Orbit_Grp",), glow="star", fx="ember")
