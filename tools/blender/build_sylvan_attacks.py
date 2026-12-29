"""Pièces 3D des attaques de Sylvan-Sovereign (planches du porteur, 28/12/2026) : tresse de racines fleurie, fleur, pétale, feuille,
lanterne, couronne de fleurs, croissant de pétales, racines pâles, arbre sacré, dôme de lumière, explosion de cerisier, mousse, bûche.
Mêmes règles que build_nexus_attacks.py (rayon 1, Y en haut, avant = -Z).

Lancer (racine du repo) :
  blender --background --factory-startup --python tools/blender/build_sylvan_attacks.py -- assets/monsters/sylvan_sovereign/attacks
Sorties : SylvanAttacks.glb (à publier), ramp.png (palette, à publier), preview.png (contrôle), .blend.
Bandes de la palette : petal = cerisier, leaf = feuillage, bark = écorce, root = racine pâle, gold = or, mint = lumière menthe.
"""
import math
import os
import random
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_nexus_attacks as nx  # noqa: E402

nx.BANDS.clear()
nx.BANDS.update({
    "petal": ["a82f4a", "cc4a62", "e2627a", "ee7d90", "f59fab", "fbc6c8"],
    "leaf": ["24452a", "35652f", "4f8a38", "74ab48", "9fca62", "cfe894"],
    "bark": ["35241b", "523829", "6f4e37", "8c6748", "a98560", "c8a880"],
    "root": ["7a5c3c", "97764f", "b39367", "cbad80", "ddc49a", "ecdcb8"],
    "gold": ["8a5414", "b8781e", "dd9a2c", "f3bd48", "ffdc80", "fff3c4"],
    "mint": ["147058", "239a76", "3fbd96", "62d6b0", "92e8cb", "c8f6e4"],
})
TAU = math.tau
Shape = nx.Shape
ONE = Matrix.Identity(3)
Y = Vector((0, 1, 0))


def turn(axis, a):
    return Matrix.Rotation(a, 3, axis)


def rnd(a, b):
    return random.uniform(a, b)


def aim(d):
    """Matrice dont l'axe Z suit d."""
    return Vector(d).normalized().to_track_quat("Z", "Y").to_matrix()


def tube(s, points, radii, band, low, high, sides=5, flat=1.0, ref=(0.31, 0.2, 0.93)):
    pts = [Vector(p) for p in points]
    rings, up = [], Vector(ref).normalized()
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        u = (up - d * up.dot(d)).normalized()
        up, v = u, d.cross(u)
        rings.append([p + (u * math.cos(q) + v * math.sin(q) * flat) * radii[i] for q in (k / sides * TAU for k in range(sides))])
    for i in range(len(rings) - 1):
        for k in range(sides):
            n = (k + 1) % sides
            s.face([rings[i][k], rings[i][n], rings[i + 1][n], rings[i + 1][k]], band, rnd(low, high))
    s.face(rings[0][::-1], band, high, 0.5)
    s.face(rings[-1], band, high, 0.5)


def flower(s, at, normal, size, petals=5, low=0.35):
    """Fleur à cinq pétales épais, cœur d'or."""
    f, at = aim(normal), Vector(at)
    spin = rnd(0, TAU)
    for i in range(petals):
        g = f @ turn("Z", spin + i / petals * TAU)
        pts = [(0.08, 0, 0), (0.55, 0.36, 0.2), (0.95, 0.24, 0.3), (0.95, -0.24, 0.3), (0.55, -0.36, 0.2), (0.6, 0, 0.02)]
        tone = rnd(low, 0.75)
        s.hull([at + g @ Vector(p) * size for p in pts], "petal", lambda p, t=tone: min(0.98, t + 0.24 * (p - at).length / size))
    s.box(at + f @ Vector((0, 0, 0.13 * size)), (0.34 * size, 0.34 * size, 0.24 * size), f @ turn("Z", spin), "gold", 0.55, 0.95)


def leaf_at(s, at, d, size, band="leaf"):
    f, at = aim(d), Vector(at)
    pts = [(0, 0, 0), (0.3, 0.05, 0.45), (-0.3, 0.05, 0.45), (0, 0.1, 1), (0, -0.09, 0.45)]
    tone = rnd(0.3, 0.75)
    s.hull([at + f @ Vector(p) * size for p in pts], band, lambda p: min(0.98, tone + rnd(-0.06, 0.12)))


def cubes(s, center, radius, count, size, mix):
    """Touffe de cubes (feuillage du cerf, fleurs de cerisier)."""
    for i, d in enumerate(nx.sphere_points(count)):
        e = size * rnd(0.7, 1.3)
        band = mix[i % len(mix)]
        s.box(Vector(center) + d * radius * rnd(0.72, 1), (e, e, e), turn("Y", rnd(0, 1.5)) @ turn("X", rnd(-0.5, 0.5)), band, 0.3 + 0.25 * d.y, 0.62 + 0.3 * max(0, d.y))


def shift(s, dy):
    for f in s.faces:
        f[0][:] = [Vector((p.x, p.y + dy, p.z)) for p in f[0]]


def braid():
    """Tresse de racines pâles, liane et fleurs le long de Z (longueur 2, un tour, raccordable)."""
    s = Shape()
    n = 12
    for a0, off, thick, band, low, high, sides in ((0, 0.52, 0.34, "root", 0.3, 0.8, 5), (2.1, 0.55, 0.27, "root", 0.45, 0.95, 5), (4.2, 0.56, 0.22, "bark", 0.4, 0.9, 5), (3.1, 0.86, 0.08, "leaf", 0.35, 0.7, 4)):
        rings = []
        for i in range(n + 1):
            a = a0 + i / n * TAU
            c, out = Vector((math.cos(a) * off, math.sin(a) * off, 1 - 2 * i / n)), Vector((math.cos(a), math.sin(a), 0))
            fat = thick * (1 if i in (0, n) else 0.88 + 0.24 * (i % 2))
            rings.append([c + (out * math.cos(q) + Vector((0, 0, 1)) * math.sin(q)) * fat for q in (k / sides * TAU for k in range(sides))])
        for i in range(n):
            for k in range(sides):
                m = (k + 1) % sides
                s.face([rings[i][k], rings[i][m], rings[i + 1][m], rings[i + 1][k]], band, rnd(low, high))
    for i in range(6):
        a = 3.1 + (i + 0.5) / 6 * TAU
        out = Vector((math.cos(a), math.sin(a), 0))
        z = 1 - 2 * (i + 0.5) / 6
        if i % 2 == 0:
            flower(s, out * 0.88 + Vector((0, 0, z)), out, 0.28)
        for w in (-1, 1):
            leaf_at(s, out * 0.88 + Vector((0, 0, z + 0.12 * w)), out * 0.6 + Vector((-out.y, out.x, 0)) * w, 0.26)
    return s


def blossom():
    s = Shape()
    flower(s, (0, 0, -0.1), (0, 0, 1), 1, 5, 0.3)
    s.bounds((1, 1, 0.22))
    return s


def petal():
    """Pétale creusé, plan XZ."""
    s = Shape()
    pts = [(0, 0.1, 1), (0.5, 0.12, 0.3), (-0.5, 0.12, 0.3), (0.42, 0.18, -0.6), (-0.42, 0.18, -0.6), (0.14, 0.24, -1), (-0.14, 0.24, -1), (0, -0.08, 0.1), (0, 0, -0.6)]
    s.hull(pts, "petal", lambda p: 0.55 - 0.35 * p.z)
    s.bounds((0.5, 0.2, 1))
    return s


def leaf():
    s = Shape()
    for sx in (-1, 1):
        s.hull([(0, 0, 1), (0, 0, -1), (0.42 * sx, 0.13, 0.15), (0.3 * sx, 0.1, -0.45), (0, -0.07, 0.1)], "leaf", lambda p: 0.45 + 0.4 * abs(p.x) + rnd(-0.05, 0.1))
    s.bounds((0.42, 0.12, 1))
    return s


def lantern():
    """Lanterne d'or à vitres lumineuses ajoutées en jeu : cage, chapeau, anneau."""
    s = Shape()
    for x in (-1, 1):
        for z in (-1, 1):
            s.box((x * 0.47, -0.12, z * 0.47), (0.12, 1.1, 0.12), ONE, "gold", 0.3, 0.7)
    for y, w, h in ((-0.72, 1.24, 0.14), (-0.88, 0.8, 0.16), (0.46, 1.24, 0.12)):
        s.box((0, y, 0), (w, h, w), ONE, "gold", 0.35, 0.8)
    s.hull([(x * 0.66, 0.52, z * 0.66) for x in (-1, 1) for z in (-1, 1)] + [(x * 0.18, 0.84, z * 0.18) for x in (-1, 1) for z in (-1, 1)], "leaf", lambda p: 0.3 + 0.4 * p.y)
    s.arc(0, TAU, 0.08, 0.15, 0.07, 8, "gold", 0.5, 0.9)
    for f in s.faces[-34:]:
        f[0][:] = [p + Vector((0, 0.94, 0)) if abs(p.y) < 0.2 and abs(p.x) < 0.2 else p for p in f[0]]
    for a in (0.6, 2.7, 4.6):
        flower(s, (math.cos(a) * 0.5, 0.66, math.sin(a) * 0.5), (math.cos(a), 0.9, math.sin(a)), 0.3)
    s.bounds((0.7, 1.08, 0.7))
    return s


def wreath():
    """Couronne : cercle d'or, feuillage et fleurs, plan XY."""
    s = Shape()
    s.arc(0, TAU, 0.66, 0.73, 0.1, 30, "gold", 0.4, 0.85)
    for i in range(30):
        a = i / 30 * TAU
        out, side = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        leaf_at(s, out * 0.7, side + out * rnd(-0.5, 0.75) + Vector((0, 0, rnd(-0.5, 0.5))), rnd(0.2, 0.28))
    for i in range(12):
        a = i / 12 * TAU
        out = Vector((math.cos(a), math.sin(a), 0))
        flower(s, out * (0.74 if i % 2 else 0.7) + Vector((0, 0, 0.06 * (-1) ** i)), out + Vector((0, 0, (-1) ** i * 1.1)), 0.2 if i % 2 else 0.15)
    s.bounds((1, 1, 0.24))
    return s


def crescent():
    """Croissant : traînée de pétales et de feuilles de 250 degrés, plan XY, effilée."""
    s = Shape()
    n = 28
    for k, (r, w, z, band) in enumerate(((0.82, 0.18, 0, "petal"), (0.95, 0.06, 0.06, "mint"), (0.68, 0.07, -0.05, "leaf"))):
        a0, span = 0.12 * k, math.radians(250 - 24 * k)
        pts = [(math.cos(a0 + span * i / n) * (r - 0.05 * i / n), math.sin(a0 + span * i / n) * (r - 0.05 * i / n), z) for i in range(n + 1)]
        tube(s, pts, [0.008 + w * math.sin(math.pi * (i / n) ** 0.75) for i in range(n + 1)], band, 0.4, 0.9, 4, 0.5, (0, 0, 1))
    for i in range(34):
        t = rnd(0.05, 0.97)
        a, r = t * math.radians(250), rnd(0.62, 1.0)
        d = Vector((-math.sin(a), math.cos(a), rnd(-0.4, 0.4)))
        leaf_at(s, (math.cos(a) * r, math.sin(a) * r, rnd(-0.12, 0.12)), d, rnd(0.08, 0.17), "petal" if i % 3 else "leaf")
    s.bounds((1, 1, 0.16))
    return s


def spike_root(s, base, tip, thick, bend, band="root"):
    """Racine torse, épaisse au pied, pointue."""
    base, tip = Vector(base), Vector(tip)
    n, side = 6, Vector(bend)
    pts = [base.lerp(tip, i / n) + side * math.sin(math.pi * i / n) + Vector((math.sin(i * 2.1), 0, math.cos(i * 1.7))) * 0.035 for i in range(n + 1)]
    tube(s, pts, [thick * (1 - i / n) ** 0.8 + 0.008 for i in range(n + 1)], band, 0.25, 0.85)


def roots():
    """Gerbe de racines pâles sortie du sol, pied en Y = -1, fleurs au bout."""
    s = Shape()
    spike_root(s, (0, 0, 0), (0.2, 2, -0.15), 0.24, (-0.28, 0, 0.15))
    for i in range(10):
        a = i / 10 * TAU + rnd(-0.2, 0.2)
        out = Vector((math.cos(a), 0, math.sin(a)))
        tall, far = (rnd(1.0, 1.5), 0.62) if i % 2 else (rnd(0.35, 0.7), 0.85)
        tip = out * far + Y * tall
        spike_root(s, out * 0.14, tip, 0.13 if i % 2 else 0.1, out * 0.2 - Y * 0.05, "bark" if i % 4 == 0 else "root")
        if i % 2:
            flower(s, out * (far * 0.82) + Y * tall * 0.72, out + Y * 0.5, 0.2)
        leaf_at(s, out * 0.4 + Y * tall * 0.35, out + Y * 0.7, 0.26)
    shift(s, -1)
    s.bounds((0.9, 1, 0.9))
    return s


def tree():
    """Arbre sacré : tronc pâle, ramure, houppier de cerisier en cubes, pied en Y = -1."""
    s = Shape()
    spike_root(s, (0, 0, 0), (0.06, 1.5, 0.04), 0.2, (0.12, 0, -0.08))
    for i in range(6):
        a = i / 6 * TAU
        out = Vector((math.cos(a), 0, math.sin(a)))
        spike_root(s, Y * 0.12, out * 0.6 + Y * 0.02, 0.1, Y * 0.12)
        spike_root(s, Y * 0.72, out * 0.62 + Y * rnd(1.15, 1.45), 0.08, out * 0.1)
    for c, r, n in (((0, 1.62, 0), 0.38, 22), ((0.5, 1.36, 0.1), 0.28, 14), ((-0.48, 1.34, 0.18), 0.28, 14), ((0.06, 1.34, -0.5), 0.28, 14), ((-0.1, 1.42, 0.5), 0.26, 12)):
        cubes(s, c, r, n, 0.24, ("petal", "petal", "leaf", "petal"))
    shift(s, -1)
    s.bounds((0.86, 1, 0.86))
    return s


def dome():
    """Demi-sphère de lumière menthe, quelques facettes de pétale."""
    s = Shape()
    for tri in nx.ico(3)[0]:
        if min(p.y for p in tri) > -0.2:
            band = "petal" if random.random() < 0.1 else "mint"
            s.face([Vector((p.x, max(0, p.y), p.z)) for p in tri], band, rnd(0.45, 0.95))
    s.bounds((1, 0, 1))
    return s


def vines():
    """Lianes et feuilles qui enserrent le dôme, posées sur la demi-sphère."""
    s = Shape()
    for i in range(7):
        a0, sign = i / 7 * TAU, 1 if i % 2 else -1
        pts = []
        for k in range(13):
            t = k / 12
            a, h = a0 + sign * 1.5 * t, t * 1.42
            pts.append(Vector((math.cos(a) * math.cos(h), math.sin(h), math.sin(a) * math.cos(h))) * 1.02)
        tube(s, pts, [0.042 * (1 - 0.6 * k / 12) for k in range(13)], "root" if i % 3 == 0 else "leaf", 0.3, 0.8, 4)
        for k in range(1, 12, 2):
            p = pts[k]
            leaf_at(s, p, p + (pts[k + 1] - p).normalized() * 1.5, 0.15)
        flower(s, pts[5] * 1.02, pts[5], 0.15)
        flower(s, pts[9] * 1.02, pts[9], 0.11)
    s.bounds((1.06, 0, 1.06))
    return s


def burst():
    """Explosion de cerisier : branches pâles dans tous les sens, touffes de cubes roses et vertes."""
    s = Shape()
    for i, d in enumerate(nx.sphere_points(26)):
        far = 1.0 if i % 3 == 0 else rnd(0.6, 0.85)
        side = d.cross(Vector((0.3, 0.9, 0.2))).normalized()
        if i % 3 != 1:
            spike_root(s, d * 0.08, d * far, 0.075 if i % 3 == 0 else 0.05, side * 0.1, "root" if i % 4 else "bark")
        if i % 3:
            cubes(s, d * 0.62, 0.19, 9, 0.17, ("petal", "petal", "leaf") if i % 2 else ("petal",))
        else:
            flower(s, d * 0.8, d, 0.2)
    cubes(s, (0, 0, 0), 0.36, 22, 0.24, ("petal", "petal", "root"))
    s.bounds((1, 1, 1))
    return s


def moss():
    """Bouffée : touffe de mousse et de pétales, en cubes."""
    s = Shape()
    cubes(s, (0, 0, 0), 0.62, 34, 0.5, ("leaf", "leaf", "petal", "leaf", "petal"))
    s.bounds((1, 1, 1))
    return s


def log():
    """Morceau de tronc brisé, axe Z, échardes aux bouts."""
    s = Shape()
    k = 7
    ring = lambda z, r: [Vector((math.cos(a) * r, math.sin(a) * r, z)) for a in (i / k * TAU for i in range(k))]
    s.hull(ring(-0.6, 0.36) + ring(0.55, 0.42), "bark", lambda p: rnd(0.15, 0.6))
    for z in (-1, 1):
        for i in range(k):
            a = i / k * TAU
            c = Vector((math.cos(a) * 0.24, math.sin(a) * 0.24, 0.5 * z))
            s.hull([c + Vector((x, y, 0)) for x in (-0.1, 0.1) for y in (-0.1, 0.1)] + [c * 1.15 + Vector((0, 0, z * rnd(0.12, 0.4)))], "root", lambda p: rnd(0.3, 0.9))
    s.box((0.36, 0.1, 0.1), (0.2, 0.26, 0.3), turn("Z", 0.3), "leaf", 0.3, 0.7)
    s.bounds((0.44, 0.44, 1))
    return s


def sigil():
    """Cercle de fées au sol (plan XZ) : anneaux et corolles de lumière."""
    s = Shape()
    for r, w, n in ((0.97, 0.016, 40), (0.62, 0.012, 30)):
        for i in range(n):
            a, b = i / n * TAU, (i + 1) / n * TAU
            s.hull([(math.cos(q) * k, y, math.sin(q) * k) for q in (a, b) for k in (r - w, r + w) for y in (0, 0.03)], "gold", lambda p: 0.9)
    for i in range(8):  # pétales
        f = turn("Y", i / 8 * TAU)
        s.hull([f @ Vector(p) for p in ((0.2, 0, 0), (0.58, 0, 0), (0.38, 0, 0.07), (0.38, 0, -0.07), (0.4, 0.03, 0))], "gold", lambda p: 0.9)
        f = turn("Y", (i + 0.5) / 8 * TAU)
        s.hull([f @ Vector(p) for p in ((0.66, 0, 0), (0.94, 0, 0), (0.78, 0, 0.1), (0.78, 0, -0.1), (0.8, 0.03, 0))], "gold", lambda p: 0.9)
    s.bounds((1, 0.05, 1))
    return s


def wisp():
    """Flamme menthe : langues de lumière, pied vers -Y."""
    s = Shape()
    for i in range(7):
        a = i / 7 * TAU
        out = Vector((math.cos(a), 0, math.sin(a))) * (0.32 if i else 0)
        tall = 1.0 if i == 0 else rnd(0.1, 0.6)
        s.hull([out + Vector((x * 0.2, -0.75, z * 0.2)) for x in (-1, 1) for z in (-1, 1)] + [out * 1.3 + Vector((x * 0.27, -0.3, z * 0.27)) for x in (-1, 1) for z in (-1, 1)] + [out * 0.7 + Y * tall, out - Y], "mint", lambda p: 0.8)
    s.bounds((0.65, 1, 0.65))
    return s


nx.GLOW.clear()
nx.GLOW.update({"Sigil", "Wisp"})
nx.PIECES.clear()
nx.PIECES.update({
    "Braid": braid, "Blossom": blossom, "Petal": petal, "Leaf": leaf, "Lantern": lantern, "Wreath": wreath, "Crescent": crescent,
    "Roots": roots, "Tree": tree, "Dome": dome, "Vines": vines, "Burst": burst, "Moss": moss, "Log": log, "Sigil": sigil, "Wisp": wisp,
})
nx.NAMES = ("SylvanAttacks", "sylvan_attacks")
os.makedirs(nx.OUT, exist_ok=True)
nx.main()
