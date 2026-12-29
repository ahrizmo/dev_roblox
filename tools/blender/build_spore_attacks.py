"""Pièces 3D des attaques de Spore-Sovereign (planches du porteur, 28/12/2026) : champignons, bombe de spores, racines, nuage,
bûches, cercle de sorcière. Mêmes règles que build_nexus_attacks.py (rayon 1, Y en haut, avant = -Z).

Lancer (racine du repo) :
  blender --background --factory-startup --python tools/blender/build_spore_attacks.py -- assets/monsters/spore_sovereign/attacks
Sorties : SporeAttacks.glb (à publier), ramp.png (palette, à publier), preview.png (contrôle), .blend.
Bandes de la palette : crystal = spores citron, gold = chapeau violet, dark = bois et racines.
"""
import math
import os
import random
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_nexus_attacks as nx  # noqa: E402

nx.BANDS.update({
    "crystal": ["1d5a34", "2f8f3c", "62c832", "a6f02e", "d6ff62", "f6ffc0"],
    "gold": ["161046", "2a1c7c", "4a2cb4", "7348e0", "a466ff", "d0a8ff"],
    "dark": ["17101f", "2a1c30", "43303f", "5e4650", "7d6262", "a08a7c"],
})
TAU = math.tau
Shape, spin_z = nx.Shape, nx.spin_z
FLAT = Matrix.Identity(3)


def ring_y(r, y, n, a0=0.0):
    return [(math.cos(a0 + i / n * TAU) * r, y, math.sin(a0 + i / n * TAU) * r) for i in range(n)]


def cap(s, center, r, h, n=10, lit=True):
    """Chapeau voxel en gradins, lamelles claires dessous, pastilles lumineuses."""
    c = Vector(center)
    steps = ((1.0, 0.0, 0.36), (0.8, 0.34, 0.64), (0.52, 0.62, 0.86), (0.24, 0.84, 1.0))
    for i, (k, y0, y1) in enumerate(steps):
        pts = [c + Vector(p) for p in ring_y(r * k, y0 * h, n, 0.3) + ring_y(r * k * 0.95, y1 * h, n, 0.3)]
        s.hull(pts, "gold", lambda p, i=i: 0.18 + 0.13 * i + random.uniform(0, 0.1))
    m = 14
    for i in range(m):  # lamelles
        a, b = i / m * TAU, (i + 1) / m * TAU
        tri = [c + Vector((0, -0.16 * h, 0)), c + Vector((math.cos(a) * r * 0.9, 0.02 * h, math.sin(a) * r * 0.9)), c + Vector((math.cos(b) * r * 0.9, 0.02 * h, math.sin(b) * r * 0.9))]
        s.face(tri, "crystal", 0.75 if i % 2 else 0.45, 0.8)
        s.face(tri[::-1], "crystal", 0.75 if i % 2 else 0.45, 0.8)
    if lit:
        for i in range(8):
            k, y0, y1 = steps[i % 3]
            f = Matrix.Rotation(i / 8 * TAU + 0.2, 3, "Y")
            s.box(c + f @ Vector((r * k * 0.93, (y0 + y1) / 2 * h, 0)), (r * 0.16, h * 0.2, r * 0.2), f, "crystal", 0.6, 0.85)


def tube(s, points, radii, band, low, high, sides=5, light=None):
    """Tube à facettes le long d'une ligne brisée."""
    pts = [Vector(p) for p in points]
    rings, ref = [], Vector((0.31, 0.2, 0.93)).normalized()
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        u = (ref - d * ref.dot(d)).normalized()
        ref, v = u, d.cross(u)
        rings.append([p + (u * math.cos(q) + v * math.sin(q)) * radii[i] for q in (k / sides * TAU for k in range(sides))])
    for i in range(len(rings) - 1):
        for k in range(sides):
            n = (k + 1) % sides
            s.face([rings[i][k], rings[i][n], rings[i + 1][n], rings[i + 1][k]], band, random.uniform(low, high), light)
    s.face(rings[0][::-1], band, high, 0.5)
    s.face(rings[-1], band, high, 0.5)


def mushroom():
    """Champignon planté : pied sur Y = -1, sommet à Y = 1."""
    s = Shape()
    tube(s, [(0, -1, 0), (0.03, -0.5, 0), (-0.02, 0.1, 0), (0, 0.4, 0)], [0.27, 0.17, 0.15, 0.2], "crystal", 0.2, 0.5, 6)
    for i in range(6):  # collerette en lambeaux
        f = Matrix.Rotation(i / 6 * TAU, 3, "Y")
        s.box(f @ Vector((0.2, 0.18, 0)), (0.08, 0.28 + 0.1 * (i % 2), 0.17), f, "dark", 0.3, 0.7)
    cap(s, (0, 0.3, 0), 0.92, 0.7)
    return s


def jelly():
    """Champignon-méduse volant : chapeau et racines qui pendent."""
    s = Shape()
    cap(s, (0, 0.2, 0), 0.85, 0.75)
    tube(s, [(0, 0.24, 0), (0, -0.15, 0)], [0.3, 0.2], "crystal", 0.55, 0.85, 6)
    for i in range(7):
        a = i / 7 * TAU
        d = Vector((math.cos(a), 0, math.sin(a)))
        low = random.uniform(0.7, 1.0)
        tube(s, [d * 0.12 + Vector((0, 0, 0)), d * 0.26 + Vector((0, -0.3 * low, 0)), d * 0.18 + Vector((0, -0.65 * low, 0.05)), d * 0.34 + Vector((0, -low, 0))],
             [0.08, 0.06, 0.045, 0.01], "dark" if i % 3 else "crystal", 0.35, 0.8, 4)
    s.bounds((0.86, 1, 0.86))
    return s


def flying_cap():
    """Chapeau seul, projeté par l'explosion."""
    s = Shape()
    cap(s, (0, -0.35, 0), 1.0, 0.85, 12)
    s.bounds((1, 0.52, 1))
    return s


def bomb():
    """Bombe : sphère de spores prise dans un filet de racines, petits champignons dessus."""
    s = Shape()
    faces, edges = nx.ico(2)
    for tri in faces:
        s.face([p * 0.72 for p in tri], "crystal", 0.42 + 0.5 * random.random())
    random.seed(5)
    coarse = nx.ico(1)[1]
    for a, b in coarse:
        if random.random() < 0.72:
            m = ((a + b) / 2 + Vector([random.uniform(-0.16, 0.16) for _ in range(3)])).normalized()
            tube(s, [a * 0.76, m * 0.8, b * 0.76], [0.075, 0.055, 0.07], "dark", 0.25, 0.65, 4)
    for i, d in enumerate(nx.sphere_points(7)):
        f = d.to_track_quat("Y", "X").to_matrix()
        sub = Shape()
        cap(sub, (0, 0.09, 0), 0.17, 0.15, 6, False)
        for pts, band, ramp, shade in sub.faces:
            s.face([f @ p + d * 0.78 for p in pts], band, ramp, shade)
        tube(s, [d * 0.7, d * 0.9], [0.05, 0.05], "crystal", 0.6, 0.8, 4)
    s.bounds((1, 1, 1))
    return s


def pod():
    """Grappe de sacs à spores : huit boules lumineuses serrées, bois sombre entre elles."""
    s = Shape()
    for tri in nx.ico(1)[0]:
        s.face([p * 0.5 for p in tri], "dark", random.uniform(0.2, 0.5))
    for i, d in enumerate(nx.sphere_points(9)):
        r = 0.36 if i % 2 else 0.29
        for tri in nx.ico(1)[0]:
            m = sum(tri, Vector()) / 3
            s.face([p * r + d * 0.62 for p in tri], "crystal", 0.35 + 0.45 * max(0, m.dot(d)) + random.uniform(0, 0.14))
    s.bounds((1, 1, 1))
    return s


def braid():
    """Un tour de tresse de racines le long de Z (longueur 2, raccordable) : trois torons, veine lumineuse, pousses."""
    s = Shape()
    n = 14
    for k in range(3):
        pts = []
        for i in range(n + 1):
            t = i / n
            a = k / 3 * TAU + t * TAU
            pts.append((math.cos(a) * 0.6, math.sin(a) * 0.6, 1 - 2 * t))
        tube(s, pts, [0.25 if i in (0, n) else 0.21 + 0.07 * (i % 2) for i in range(n + 1)], "dark", 0.15, 0.6, 5)
        vein = [Vector(p) * 1.0 + Vector((p[0], p[1], 0)).normalized() * 0.22 for p in pts]
        tube(s, vein, [0.055] * (n + 1), "crystal", 0.6, 0.9, 3)
    for i in range(3):
        a = (i + 0.5) / 3 * TAU
        d = Vector((math.cos(a), math.sin(a), 0))
        z = 0.6 - 0.6 * i
        f = d.to_track_quat("Y", "X").to_matrix()
        sub = Shape()
        cap(sub, (0, 0.2, 0), 0.24, 0.2, 7, False)
        tube(sub, [(0, -0.1, 0), (0, 0.24, 0)], [0.06, 0.06], "crystal", 0.6, 0.8, 4)
        for pts, band, ramp, shade in sub.faces:
            s.face([f @ p + d * 0.82 + Vector((0, 0, z)) for p in pts], band, ramp, shade)
    return s


def root():
    """Racine griffue : base large en Y = -1, pointe recourbée vers -Z en Y = 1."""
    s = Shape()
    tube(s, [(0, -1, 0.3), (0.05, -0.5, 0.36), (-0.04, 0, 0.26), (0.04, 0.45, 0.02), (0, 0.8, -0.3), (0, 0.98, -0.66)], [0.34, 0.26, 0.2, 0.15, 0.09, 0.01], "dark", 0.2, 0.6, 6)
    tube(s, [(0, -0.95, 0.03), (0.05, -0.5, 0.1), (-0.04, 0, 0.07), (0.04, 0.4, -0.12), (0, 0.72, -0.36)], [0.05, 0.05, 0.045, 0.04, 0.01], "crystal", 0.7, 0.95, 3)
    for i, (y, z, sx) in enumerate(((-0.55, 0.36, 1), (-0.2, 0.3, -1), (0.2, 0.16, 1), (0.42, 0.04, -1))):
        tube(s, [(0, y, z), (sx * 0.28, y + 0.14, z + 0.08), (sx * 0.44, y + 0.4, z - 0.02)], [0.1, 0.06, 0.008], "dark", 0.3, 0.7, 4)
    s.bounds((0.45, 1, 0.7))
    return s


def crackle():
    """Réseau de racines rampantes au sol (plan XZ, rayon 1), veines lumineuses."""
    s = Shape()
    for i in range(11):
        a = i / 11 * TAU + random.uniform(-0.12, 0.12)
        p, pts, far = Vector((0, 0.02, 0)), [Vector((0, 0.03, 0))], 0.98 if i % 2 else 0.78
        for j in range(1, 5):
            b = a + random.uniform(-0.22, 0.22)
            pts.append(Vector((math.cos(b), 0, math.sin(b))) * far * j / 4 + Vector((0, 0.03, 0)))
        tube(s, pts, [0.075, 0.055, 0.04, 0.028, 0.006], "dark", 0.1, 0.5, 4)
        tube(s, [q + Vector((0, 0.045 - 0.008 * j, 0)) for j, q in enumerate(pts[:4])], [0.022, 0.02, 0.016, 0.004], "crystal", 0.75, 0.95, 3)
        for j in (2, 3):
            b = a + (0.55 if (i + j) % 2 else -0.55)
            end = pts[j] + Vector((math.cos(b), 0, math.sin(b))) * 0.24
            tube(s, [pts[j], end], [0.032, 0.005], "dark", 0.2, 0.5, 3)
    s.bounds((1, 0.1, 1))
    return s


def puff(band, low, high):
    """Bouffée : grappe de boules à facettes."""
    def make():
        s = Shape()
        balls = [(Vector((0, 0, 0)), 0.62)] + [(d * 0.55, random.uniform(0.32, 0.46)) for d in nx.sphere_points(9)]
        for c, r in balls:
            for tri in nx.ico(1)[0]:
                m = sum(tri, Vector()) / 3
                s.face([p * r + c for p in tri], band, low + (high - low) * (0.5 + 0.5 * m.y) + random.uniform(-0.05, 0.05), min(0.99, max(0, 0.55 + 0.4 * m.y)))
        s.bounds((1, 1, 1))
        return s
    return make


def log():
    """Bûche fendue, axe Z."""
    s = Shape()
    for x, y, w, h in ((-0.2, 0.14, 0.5, 0.4), (0.24, 0.1, 0.42, 0.46), (-0.18, -0.22, 0.46, 0.38), (0.2, -0.24, 0.5, 0.32)):
        z = random.uniform(-0.14, 0.14)
        s.box((x, y, z), (w, h, random.uniform(1.5, 1.9)), FLAT, "dark", 0.15, 0.7)
    for i in range(3):
        s.box((random.uniform(-0.3, 0.3), 0.33, -0.5 + 0.5 * i), (0.1, 0.08, 0.5), spin_z(0.2), "crystal", 0.6, 0.9)
    s.bounds((0.5, 0.45, 1))
    return s


def seed():
    """Spore : bille à picots."""
    s = Shape()
    for tri in nx.ico(1)[0]:
        s.face([p * 0.66 for p in tri], "crystal", random.uniform(0.5, 0.95))
    for d in nx.sphere_points(14):
        f = d.to_track_quat("Y", "X").to_matrix()
        s.box(d * 0.78, (0.16, 0.36, 0.16), f, "crystal", 0.2, 0.5)
    return s


def veins():
    """Veines lumineuses d'une sphère (gonflement avant l'explosion)."""
    s = Shape()
    for a, b in nx.ico(2)[1]:
        if random.random() < 0.42:
            nx.strut(s, a, b, random.uniform(0.018, 0.036))
    s.bounds((1.04, 1.04, 1.04))
    return s


nx.GLOW.clear()
nx.GLOW.add("Veins")
nx.PIECES.clear()
nx.PIECES.update({
    "Mushroom": mushroom, "Jelly": jelly, "Cap": flying_cap, "Bomb": bomb, "Pod": pod, "Braid": braid, "Root": root, "Crackle": crackle,
    "Puff": puff("crystal", 0.3, 0.85), "Haze": puff("gold", 0.4, 0.9), "Log": log, "Seed": seed, "Veins": veins,
})
nx.NAMES = ("SporeAttacks", "spore_attacks")
os.makedirs(nx.OUT, exist_ok=True)
nx.main()
