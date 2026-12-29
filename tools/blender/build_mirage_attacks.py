"""Pièces 3D des attaques de Mirage-Seraph (planches du porteur, 28/12/2026) : cristaux irisés, rubans de sable, anneaux d'or à
pointes, roue des portes, tresse, dôme de verre, fleur de cristal, lame, plume, cubes de pierre. Mêmes règles que
build_nexus_attacks.py (rayon 1, Y en haut, avant = -Z).

Lancer (racine du repo) :
  blender --background --factory-startup --python tools/blender/build_mirage_attacks.py -- assets/monsters/mirage_seraph/attacks
Sorties : MirageAttacks.glb (à publier), ramp.png (palette, à publier), preview.png (contrôle), .blend.
Bandes de la palette : crystal = turquoise, iris = verre irisé, gold = or, sand = sable, stone = pierre claire.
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
    "crystal": ["1d6d72", "2fa3a6", "58cfcd", "8fe8e2", "c4f7f0", "f2fffb"],
    "iris": ["7fd8dc", "a9e4ee", "c9d4fa", "ecc9f2", "fbe6d0", "f4fffb"],
    "gold": ["8a5414", "b8781e", "dd9a2c", "f3bd48", "ffdc80", "fff3c4"],
    "sand": ["9a7440", "bd935a", "d8b078", "e8c890", "f4dcaa", "fff0cc"],
    "stone": ["8c7a66", "a8947e", "c4b19a", "d9c8b2", "ebdcc8", "f8eede"],
})
TAU = math.tau
Shape = nx.Shape
ONE = Matrix.Identity(3)


def turn(axis, a):
    return Matrix.Rotation(a, 3, axis)


def tube(s, points, radii, band, low, high, sides=5, flat=1.0, ref=(0.31, 0.2, 0.93)):
    """Tube à facettes le long d'une ligne brisée ; flat < 1 = ruban."""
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
            s.face([rings[i][k], rings[i][n], rings[i + 1][n], rings[i + 1][k]], band, random.uniform(low, high))
    s.face(rings[0][::-1], band, high, 0.5)
    s.face(rings[-1], band, high, 0.5)


def shard():
    """Grand cristal irisé, pointe vers -Z."""
    s = Shape()
    ring = [Vector((math.cos(a) * r, math.sin(a) * r * 0.8, 0)) for a, r in ((i / 6 * TAU, 0.34 if i % 2 else 0.27) for i in range(6))]
    pts = [Vector((0, 0, -1)), Vector((0, 0, 1))] + [p + Vector((0, 0, -0.1)) for p in ring] + [p * 0.86 + Vector((0, 0, 0.34)) for p in ring]
    s.hull(pts, "iris", lambda p: random.uniform(0.02, 0.98))
    s.bounds((0.34, 0.3, 1))
    return s


def bit():
    """Petit éclat turquoise."""
    s = Shape()
    pts = [Vector((math.cos(i / 4 * TAU) * 0.42, 0.1 * (-1) ** i, math.sin(i / 4 * TAU) * 0.34)) for i in range(4)] + [Vector((0.1, 1, 0)), Vector((-0.08, -1, 0.05))]
    s.hull(pts, "crystal", lambda p: random.uniform(0.25, 0.98))
    s.bounds((0.45, 1, 0.4))
    return s


def sand():
    """Croissant de sable : ruban de 250 degrés dans le plan XY, effilé aux deux bouts, grains autour."""
    s = Shape()
    n = 30
    for k, (r, w, z) in enumerate(((0.82, 0.17, 0), (0.93, 0.07, 0.07), (0.7, 0.06, -0.06))):
        a0, span = 0.12 * k, math.radians(250 - 26 * k)
        pts = [(math.cos(a0 + span * i / n) * (r - 0.06 * i / n), math.sin(a0 + span * i / n) * (r - 0.06 * i / n), z + 0.05 * math.sin(5 * i / n)) for i in range(n + 1)]
        tube(s, pts, [0.008 + w * math.sin(math.pi * (i / n) ** 0.75) for i in range(n + 1)], "sand", 0.25 + 0.15 * k, 0.8, 5, 0.55, (0, 0, 1))
    for i in range(26):
        a, r, e = random.uniform(0, 4.6), random.uniform(0.62, 1.0), random.uniform(0.02, 0.05)
        s.box((math.cos(a) * r, math.sin(a) * r, random.uniform(-0.13, 0.13)), (e, e, e), turn("Z", a), "sand", 0.4, 1)
    s.bounds((1, 1, 0.16))
    return s


def spike_ring(s, r0, r1, depth, count, long, segments=24, gems=0):
    s.arc(0, TAU, r0, r1, depth, segments, "gold", 0.3, 0.75)
    for i in range(count):
        a = i / count * TAU
        d, n = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        w = 0.1 if count > 8 else 0.13
        base = [d * (r1 - 0.03) + n * x * w + Vector((0, 0, z * depth * 0.6)) for x in (-1, 1) for z in (-1, 1)]
        s.hull(base + [d * (r1 + long * (1 if i % 2 == 0 else 0.65))], "gold", lambda p: 0.45 + 0.5 * min(1, max(0, (p.length - r1) / long)))


def ring():
    """Anneau d'or à pointes, plan XY."""
    s = Shape()
    spike_ring(s, 0.6, 0.76, 0.16, 10, 0.24)
    s.bounds((1, 1, 0.1))
    return s


def gate():
    """Porte : grande roue d'or sertie de losanges turquoise, plan XY."""
    s = Shape()
    spike_ring(s, 0.72, 0.79, 0.09, 8, 0.21, 32)
    for r in (0.54, 0.4):
        s.arc(0, TAU, r - 0.022, r + 0.022, 0.07, 28, "gold", 0.4, 0.85)
    for i in range(16):
        a = i / 16 * TAU
        f = turn("Z", a)
        if i % 2 == 0:
            r, h, w = 0.76, 0.17, 0.075
            s.box(f @ Vector((0.755, 0, 0)), (0.12, 0.14, 0.13), f, "gold", 0.5, 0.8)
        else:
            r, h, w = 0.6, 0.13, 0.055
            s.box(f @ Vector((0.755, 0, 0)), (0.1, 0.05, 0.16), f, "gold", 0.6, 0.95)
        s.hull([f @ Vector(p) for p in ((r + h, 0, 0), (r - h, 0, 0), (r, w, 0), (r, -w, 0), (r, 0, 0.1), (r, 0, -0.1))], "crystal", lambda p: random.uniform(0.3, 0.98))
    s.bounds((1, 1, 0.1))
    return s


def braid():
    """Tresse de cristal et de sable le long de Z (longueur 2, un tour, raccordable)."""
    s = Shape()
    n = 12
    for a0, off, thick, band, low, high, sides, flat in ((0, 0.6, 0.36, "crystal", 0.15, 0.95, 5, 1), (math.pi, 0.6, 0.36, "iris", 0.05, 0.95, 5, 1), (math.pi / 2, 0.88, 0.2, "sand", 0.35, 0.8, 4, 0.45), (-math.pi / 2, 0.88, 0.16, "gold", 0.4, 0.85, 4, 0.45)):
        rings = []
        for i in range(n + 1):
            a = a0 + i / n * TAU
            c, out = Vector((math.cos(a) * off, math.sin(a) * off, 1 - 2 * i / n)), Vector((math.cos(a), math.sin(a), 0))
            rings.append([c + (out * math.cos(q) * (flat if flat < 1 else 1) + Vector((0, 0, 1)) * math.sin(q)) * thick for q in (k / sides * TAU for k in range(sides))])
        for i in range(n):
            for k in range(sides):
                m = (k + 1) % sides
                q = [rings[i][k], rings[i][m], rings[i + 1][m], rings[i + 1][k]]
                for tri in (q[:3], [q[0], q[2], q[3]]):
                    s.face(tri, band, random.uniform(low, high))
    return s


def dome():
    """Demi-sphère de verre taillé, facettes turquoise et irisées."""
    s = Shape()
    for tri in nx.ico(3)[0]:
        if min(p.y for p in tri) > -0.2:
            band = "iris" if random.random() < 0.35 else "crystal"
            s.face([Vector((p.x, max(0, p.y), p.z)) for p in tri], band, random.uniform(0.3, 0.9))
    s.bounds((1, 0, 1))
    return s


def web():
    """Joints lumineux du dôme : mailles larges posées sur la demi-sphère."""
    s = Shape()
    for a, b in nx.ico(2)[1]:
        if a.y > -0.05 and b.y > -0.05:
            m = (a + b) / 2
            for p, q in ((a, m.normalized()), (m.normalized(), b)):
                nx.strut(s, p * 1.015, q * 1.015, 0.018)
    s.bounds((1.04, 0, 1.04))
    return s


def bloom():
    """Fleur de cristal : prismes dans tous les sens, quelques-uns de pierre."""
    s = Shape()
    for i, d in enumerate(nx.sphere_points(34)):
        far = 1.0 if i % 4 == 0 else random.uniform(0.55, 0.82)
        s.crystal(d * 0.1, d * far, 0.15 if i % 4 == 0 else random.uniform(0.08, 0.12), band="stone" if i % 6 == 3 else "iris" if i % 3 == 0 else "crystal", sides=6, hot=True, neck=0.72)
    s.bounds((1, 1, 1))
    return s


def spire():
    """Gerbe de cristaux sortie du sol, pied en Y = 0, une grande lame au milieu."""
    s = Shape()
    s.crystal((0, 0, 0), (0.12, 2, -0.1), 0.26, band="iris", sides=6, hot=False, neck=0.55)
    for i in range(11):
        a = i / 11 * TAU + random.uniform(-0.2, 0.2)
        out = Vector((math.cos(a), 0, math.sin(a)))
        tall = random.uniform(0.5, 1.25) if i % 2 else random.uniform(0.3, 0.6)
        s.crystal(out * 0.2, out * (0.5 + 0.35 * (i % 2 == 0)) + Vector((0, tall, 0)), 0.12, band="stone" if i % 4 == 0 else "crystal", sides=5, hot=True)
    for p in s.faces:
        p[0][:] = [Vector((q.x, q.y - 1, q.z)) for q in p[0]]
    s.bounds((0.9, 1, 0.9))
    return s


def blade():
    """Lame courbe de cristal à garde d'or : pointe vers -Z, tranchant vers +Y."""
    s = Shape()
    n = 9
    rows = []
    for i in range(n + 1):
        t = i / n
        z = 0.5 - 1.5 * t
        w = 0.2 * (0.75 + 0.6 * math.sin(math.pi * min(1, t * 1.15) ** 1.2)) * (1 - t ** 5)
        y = 0.34 * t * t - 0.05
        rows.append([Vector((0, y + w, z)), Vector((0.05 * (1 - t), y, z)), Vector((0, y - w * 0.8, z)), Vector((-0.05 * (1 - t), y, z))])
    for i in range(n):
        for k in range(4):
            m = (k + 1) % 4
            q = [rows[i][k], rows[i][m], rows[i + 1][m], rows[i + 1][k]]
            for tri in ((q[0], q[1], q[2]), (q[0], q[2], q[3])):
                s.face(list(tri), "iris" if k in (0, 3) and i > 3 else "crystal", random.uniform(0.35, 0.95))
    s.box((0, 0, 0.54), (0.12, 0.62, 0.1), ONE, "gold", 0.4, 0.85)
    for y in (-0.32, 0.32):
        s.hull([(x, y + e, 0.54 + z) for x in (-0.05, 0.05) for e in (-0.05, 0.05) for z in (-0.05, 0.05)] + [(0, y * 1.25, 0.4)], "gold", lambda p: random.uniform(0.6, 0.95))
    s.box((0, 0, 0.54), (0.18, 0.16, 0.18), turn("X", math.pi / 4), "crystal", 0.4, 0.8)
    s.box((0, 0, 0.75), (0.08, 0.1, 0.34), ONE, "stone", 0.1, 0.4)
    s.box((0, 0, 0.95), (0.13, 0.13, 0.1), turn("X", math.pi / 4), "gold", 0.5, 0.9)
    s.bounds((0.1, 0.55, 1))
    return s


def feather():
    """Plume de cristal lancée, pointe vers -Z, plan XZ."""
    s = Shape()
    prof = ((0.95, 0.04), (0.6, 0.16), (0.1, 0.27), (-0.4, 0.22), (-0.75, 0.1))
    for sx in (-1, 1):
        edge = [Vector((sx * w, 0, z)) for z, w in prof] + [Vector((0, 0, -1))]
        for y in (0.05, -0.05):
            spine = [Vector((0, y, z)) for z, _ in prof] + [Vector((0, 0, -1))]
            for i in range(len(edge) - 1):
                q = [edge[i], spine[i], spine[i + 1], edge[i + 1]] if i < len(edge) - 2 else [edge[i], spine[i], edge[i + 1]]
                s.face(q, "crystal" if i < 3 else "iris", 0.25 + 0.14 * i + random.uniform(-0.08, 0.08))
    tube(s, [(0, 0, 1), (0, 0, 0.3), (0, 0, -0.5)], [0.03, 0.055, 0.01], "gold", 0.5, 0.9, 4)
    s.bounds((0.28, 0.06, 1))
    return s


def cube():
    """Pierre claire fêlée en huit blocs (cœur lumineux ajouté en jeu)."""
    s = Shape()
    for x in (-1, 1):
        for y in (-1, 1):
            for z in (-1, 1):
                size = 0.9 + random.uniform(-0.05, 0.04)
                pts = []
                for cx in (-1, 1):
                    for cy in (-1, 1):
                        for cz in (-1, 1):
                            for ax in range(3):
                                c = [cx, cy, cz]
                                c[ax] *= 0.84
                                pts.append(Vector((x, y, z)) * 0.53 + Vector(c) * size / 2)
                s.hull(pts, "stone", lambda p: 0.35 + 0.5 * random.random())
    return s


def dust():
    """Bouffée de sable."""
    s = Shape()
    for c, r in [(Vector((0, 0, 0)), 0.6)] + [(d * 0.56, random.uniform(0.3, 0.45)) for d in nx.sphere_points(9)]:
        for tri in nx.ico(1)[0]:
            m = sum(tri, Vector()) / 3
            s.face([p * r + c for p in tri], "sand", 0.5 + 0.3 * m.y + random.uniform(-0.06, 0.06), min(0.99, max(0, 0.6 + 0.35 * m.y)))
    s.bounds((1, 1, 1))
    return s


def sigil():
    """Cadran de lumière au sol (plan XZ) : cercles, rayons, losanges."""
    s = Shape()
    for r, w, n in ((0.96, 0.02, 40), (0.72, 0.012, 32), (0.34, 0.016, 20)):
        for i in range(n):
            a, b = i / n * TAU, (i + 1) / n * TAU
            s.hull([(math.cos(q) * k, y, math.sin(q) * k) for q in (a, b) for k in (r - w, r + w) for y in (0, 0.03)], "gold", lambda p: 0.9)
    for i in range(12):
        f = turn("Y", i / 12 * TAU)
        r, h, w = (0.84, 0.1, 0.035) if i % 3 else (0.6, 0.24, 0.06)
        s.hull([f @ Vector(p) for p in ((r + h, 0, 0), (r - h, 0, 0), (r, 0, w), (r, 0, -w), (r, 0.03, 0))], "gold", lambda p: 0.9)
    s.bounds((1, 0.05, 1))
    return s


nx.GLOW.clear()
nx.GLOW.update({"Web", "Sigil"})
nx.PIECES.clear()
nx.PIECES.update({
    "Shard": shard, "Bit": bit, "Sand": sand, "Ring": ring, "Gate": gate, "Braid": braid, "Dome": dome, "Web": web, "Bloom": bloom,
    "Spire": spire, "Blade": blade, "Feather": feather, "Cube": cube, "Dust": dust, "Sigil": sigil,
})
nx.NAMES = ("MirageAttacks", "mirage_attacks")
os.makedirs(nx.OUT, exist_ok=True)
nx.main()
