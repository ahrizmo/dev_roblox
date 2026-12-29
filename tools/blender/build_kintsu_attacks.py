"""Pièces 3D des attaques de Kintsu-Revenant (planches du porteur, 28/12/2026) : pinceau, encre, talismans, lanternes, plaques de
porcelaine, sceau, queues d'encre. Mêmes règles que build_nexus_attacks.py (rayon 1, Y en haut, avant = -Z).

Lancer (racine du repo) :
  blender --background --factory-startup --python tools/blender/build_kintsu_attacks.py -- assets/monsters/kintsu_revenant/attacks
Sorties : KintsuAttacks.glb (à publier), ramp.png (palette, à publier), preview.png (contrôle), .blend.
Bandes de la palette : crystal = braise, gold = or, dark = encre, porc = porcelaine, paper = talismans et bois, red = laque.
"""
import math
import os
import random
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_nexus_attacks as nx  # noqa: E402

nx.BANDS.update({
    "crystal": ["7a0d18", "c01a22", "ff4a1c", "ff8a2a", "ffc24a", "fff0b0"],
    "gold": ["8a5716", "b87820", "d99a2b", "f0b840", "ffd873", "fff0b8"],
    "dark": ["0c0a10", "17131b", "262029", "3a323e", "554a58", "7a6c7c"],
    "porc": ["94826f", "b5a294", "d2c3b4", "e6dacd", "f4ebe0", "fffaf2"],
    "paper": ["4a2c1a", "7a4a26", "b08650", "d8b47c", "f3dcb0", "fff0d2"],
    "red": ["4c0a16", "7a0d18", "a8141e", "c81e26", "ee3a30", "ff6a50"],
})
TAU = math.tau
Shape, spin_z = nx.Shape, nx.spin_z
ONE = Matrix.Identity(3)


def turn(axis, a):
    return Matrix.Rotation(a, 3, axis)


def tube(s, points, radii, band, low, high, sides=5, light=None, flat=1.0):
    """Tube à facettes le long d'une ligne brisée ; flat < 1 = ruban."""
    pts = [Vector(p) for p in points]
    rings, ref = [], Vector((0.31, 0.2, 0.93)).normalized()
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        u = (ref - d * ref.dot(d)).normalized()
        ref, v = u, d.cross(u)
        rings.append([p + (u * math.cos(q) + v * math.sin(q) * flat) * radii[i] for q in (k / sides * TAU for k in range(sides))])
    for i in range(len(rings) - 1):
        for k in range(sides):
            n = (k + 1) % sides
            s.face([rings[i][k], rings[i][n], rings[i + 1][n], rings[i + 1][k]], band, random.uniform(low, high), light)
    s.face(rings[0][::-1], band, high, 0.5)
    s.face(rings[-1], band, high, 0.5)


def disc(s, y0, y1, r0, r1, n, band, low, high, at=(0, 0), start=0.0):
    pts = [(at[0] + math.cos(start + i / n * TAU) * r, y, at[1] + math.sin(start + i / n * TAU) * r) for y, r in ((y0, r0), (y1, r1)) for i in range(n)]
    s.hull(pts, band, lambda p: random.uniform(low, high))


def glyph(s, frame, center, size, seed):
    """Signe inventé en traits rouges, plan XY du repère."""
    c = Vector(center)
    r = random.Random(seed)
    strokes = [(0, 0.62, 0.62, 0.1), (0, 0.18, 0.1, 0.86), (0, -0.62, 0.78, 0.1)]
    for sx in (-1, 1):
        strokes += [(sx * 0.3, 0.3 * r.choice((-1, 1)), 0.3, 0.1), (sx * 0.34, -0.2, 0.1, r.uniform(0.3, 0.6))]
    for x, y, w, h in strokes:
        s.box(c + frame @ Vector((x * size, y * size, 0)), (w * size, h * size, size * 0.08), frame, "red", 0.45, 0.75)


def brush():
    """Pinceau géant, axe Z : pointe d'encre vers -Z."""
    s = Shape()
    tube(s, [(0, 0, 1), (0, 0, 0.92), (0, 0, 0.1)], [0.08, 0.13, 0.12], "paper", 0.05, 0.3, 7)
    for z, r in ((0.94, 0.16), (0.12, 0.19), (0.0, 0.2)):
        tube(s, [(0, 0, z + 0.05), (0, 0, z - 0.05)], [r, r], "gold", 0.4, 0.85, 8)
    tube(s, [(0, 0, -0.02), (0, 0, -0.3)], [0.2, 0.29], "porc", 0.5, 0.95, 8)
    tube(s, [(0, 0, -0.28), (0, 0, -0.5), (0.04, 0, -0.78), (0.1, 0.05, -1)], [0.3, 0.27, 0.15, 0.01], "dark", 0.05, 0.45, 8)
    s.bounds((0.34, 0.34, 1))
    return s


def ink():
    """Coulée d'encre le long de Z (longueur 2, raccordable) : mèches torsadées, filet rouge, veine d'or."""
    s = Shape()
    n = 12
    strands = ((0.0, 0.5, 0.42, "dark", 0.02, 0.3, 6), (2.1, 0.62, 0.3, "dark", 0.1, 0.45, 5), (4.2, 0.62, 0.3, "dark", 0.2, 0.55, 5), (1.05, 0.86, 0.12, "red", 0.4, 0.8, 4), (3.6, 0.88, 0.075, "gold", 0.5, 0.95, 4), (5.4, 0.84, 0.1, "dark", 0.4, 0.8, 4))
    for a0, off, thick, band, low, high, sides in strands:
        pts = [(math.cos(a0 + i / n * TAU) * off, math.sin(a0 + i / n * TAU) * off, 1 - 2 * i / n) for i in range(n + 1)]
        tube(s, pts, [thick] * (n + 1), band, low, high, sides)
    for i in range(5):  # gouttes projetées
        a, z = random.uniform(0, TAU), random.uniform(-0.8, 0.8)
        d = Vector((math.cos(a), math.sin(a), 0))
        s.hull([d * 1.05 + Vector((0, 0, z)) + p * 0.1 for p in (Vector((1, 0, 0)), Vector((-1, 0, 0)), Vector((0, 1, 0)), Vector((0, -1, 0)), Vector((0, 0, 1.8)), Vector((0, 0, -1)))], "dark", lambda p: 0.2)
    return s


def swirl():
    """Tourbillon d'encre, plan XY : bras de pinceau en spirale, filets rouges et or."""
    s = Shape()
    for k in range(5):
        a0 = k / 5 * TAU
        band = "dark"
        pts, rs = [], []
        for i in range(12):
            t = i / 11
            r = 0.2 + 0.74 * t
            a = a0 + 2.5 * t
            pts.append((math.cos(a) * r, math.sin(a) * r, 0.1 * math.sin(3 * t + k)))
            rs.append(0.02 + 0.13 * math.sin(math.pi * min(1, t * 1.1 + 0.05)) * (1 - 0.35 * (k % 2)))
        tube(s, pts, rs, band, 0.02, 0.5, 5)
        line = [Vector(p) + Vector((0, 0, -0.1)) for p in pts[2:]]
        tube(s, line, [0.008] + [0.026] * (len(line) - 2) + [0.004], "gold" if k % 2 else "red", 0.5, 0.9, 4)
    s.bounds((1, 1, 0.24))
    return s


def talisman():
    """Talisman : papier courbé debout (plan XY), signe rouge des deux côtés."""
    s = Shape()
    for i in range(5):
        y = -0.8 + 0.4 * i
        z = 0.12 * math.cos((i - 2) * 0.8) - 0.1
        f = turn("X", (i - 2) * -0.14)
        s.box((0, y, z), (0.86, 0.42, 0.045), f, "paper", 0.66, 0.92)
        for sx in (-1, 1):
            s.box((sx * 0.37, y, z), (0.05, 0.42, 0.06), f, "red", 0.4, 0.7)
    for side in (-1, 1):
        glyph(s, ONE, (0, 0.02, 0.02 + side * 0.055), 0.72, 4)
    s.bounds((0.45, 1, 0.16))
    return s


def lantern():
    """Lanterne : cage de laque, papier lumineux, pompon."""
    s = Shape()
    disc(s, 0.56, 0.66, 0.6, 0.5, 6, "paper", 0.02, 0.25)
    disc(s, 0.66, 0.8, 0.34, 0.2, 6, "paper", 0.05, 0.3)
    s.box((0, 0.9, 0), (0.08, 0.2, 0.08), ONE, "gold", 0.4, 0.8)
    disc(s, -0.4, 0.57, 0.36, 0.36, 6, "crystal", 0.8, 0.98)
    disc(s, -0.5, -0.4, 0.46, 0.54, 6, "paper", 0.02, 0.25)
    for i in range(6):
        a = i / 6 * TAU
        s.box((math.cos(a) * 0.42, 0.08, math.sin(a) * 0.42), (0.08, 1.0, 0.08), turn("Y", -a), "red", 0.3, 0.6)
        b = a + TAU / 12
        for y in (-0.12, 0.28):
            s.box((math.cos(b) * 0.365, y, math.sin(b) * 0.365), (0.05, 0.05, 0.42), turn("Y", -b), "paper", 0.05, 0.3)
    disc(s, -0.6, -0.5, 0.1, 0.12, 6, "gold", 0.5, 0.9)
    disc(s, -1, -0.6, 0.15, 0.07, 6, "red", 0.4, 0.8)
    s.bounds((0.6, 1, 0.6))
    return s


def plate():
    """Pentagone de porcelaine d'une sphère de rayon 1 (douze pièces = sphère entière) : dehors = +Y à Y = 1, milieu d'arête
    vers +X, joints d'or. Centre de la pièce = centre de la sphère."""
    s = Shape()
    # dodécaèdre : angle entre le centre d'une face et ses sommets = 37,377°
    v = math.radians(37.377)
    corner = [Vector((math.sin(v) * math.cos((i + 0.5) / 5 * TAU), math.cos(v), math.sin(v) * math.sin((i + 0.5) / 5 * TAU))) for i in range(5)]
    top = Vector((0, 1, 0))
    cracks = [top.lerp(corner[i], random.uniform(0.2, 0.4)) for i in range(5)]
    for i in range(5):
        a, b = corner[i], corner[(i + 1) % 5]
        tile = [top, a, (a + b).normalized(), b]
        m = sum(tile, Vector()) / 4
        out = [(m + (p - m) * 0.93).normalized() * random.uniform(0.98, 1.03) for p in tile]
        s.hull(out + [p * 0.86 for p in out], "porc", lambda p: random.uniform(0.5, 0.95))
        strip = [top * 0.985, cracks[i].normalized() * 0.985, a * 0.985]
        tube(s, strip, [0.03, 0.045, 0.03], "gold", 0.55, 0.95, 4)
        tube(s, [a * 0.985, (a + b).normalized() * 0.985, b * 0.985], [0.03, 0.045, 0.03], "gold", 0.55, 0.95, 4)
    s.bounds((1, 1, 1))
    return s


def chip():
    """Éclat de porcelaine : tesson anguleux, tranche dorée."""
    s = Shape()
    pts = [Vector((math.cos(a) * r, 0, math.sin(a) * r)) for a, r in ((0.1, 0.95), (1.2, 0.7), (2.2, 0.98), (3.3, 0.6), (4.3, 0.9), (5.4, 0.72))]
    s.hull([p + Vector((0, 0.2 - 0.2 * p.length, 0)) for p in pts] + [p * 0.82 + Vector((0, -0.18, 0)) for p in pts], "porc", lambda p: random.uniform(0.55, 0.95))
    edge = [p * 0.97 + Vector((0, 0.03, 0)) for p in pts[:4]]
    tube(s, edge, [0.02, 0.07, 0.07, 0.02], "gold", 0.6, 0.95, 4)
    tube(s, [pts[0] * 0.8 + Vector((0, 0.09, 0)), Vector((0.1, 0.16, 0.15)), pts[3] * 0.8 + Vector((0, 0.09, 0))], [0.03, 0.05, 0.02], "gold", 0.6, 0.95, 4)
    s.bounds((1, 0.24, 1))
    return s


def seams():
    """Fêlures d'or incandescentes d'une sphère."""
    s = Shape()
    for a, b in nx.ico(2)[1]:
        if random.random() < 0.4:
            nx.strut(s, a, b, random.uniform(0.02, 0.04))
    s.bounds((1.05, 1.05, 1.05))
    return s


def seal():
    """Sceau peint au sol (plan XZ, rayon 1) : cercles d'encre, signes, traits d'or."""
    s = Shape()
    for r, w, band, n in ((0.95, 0.07, "dark", 30), (0.66, 0.045, "red", 24), (0.36, 0.05, "dark", 16)):
        for i in range(n):
            a, b = i / n * TAU, (i + 0.86) / n * TAU
            s.hull([(math.cos(q) * k, y, math.sin(q) * k) for q in (a, b) for k in (r - w * random.uniform(0.6, 1), r + w * random.uniform(0.3, 0.8)) for y in (0, 0.03)], band, lambda p: random.uniform(0.1, 0.5))
    for i in range(8):
        f = turn("Y", i / 8 * TAU) @ turn("X", -math.pi / 2)
        glyph(s, f, turn("Y", i / 8 * TAU) @ Vector((0, 0.03, 0.8)), 0.11, i)
    for i in range(5):
        a, b = i / 5 * TAU, (i + 2) / 5 * TAU
        p, q = Vector((math.cos(a), 0.03, math.sin(a))) * 0.64, Vector((math.cos(b), 0.03, math.sin(b))) * 0.64
        tube(s, [p, q], [0.016, 0.016], "gold", 0.6, 0.95, 4)
    s.bounds((1, 0.06, 1))
    return s


def runes():
    """Bandeau de signes d'or en anneau (plan XZ)."""
    s = Shape()
    n = 22
    for y in (-0.085, 0.085):
        for i in range(n):
            a, b = i / n * TAU, (i + 1) / n * TAU
            s.hull([(math.cos(q) * k, y + e, math.sin(q) * k) for q in (a, b) for k in (0.955, 1.0) for e in (-0.012, 0.012)], "gold", lambda p: random.uniform(0.5, 0.95))
    for i in range(n):
        f = turn("Y", i / n * TAU)
        for x, y, w, h in ((0, 0, 0.018, 0.11), (0.03 * random.choice((-1, 1)), 0.03, 0.05, 0.018), (0.02 * random.choice((-1, 1)), -0.03, 0.06, 0.018)):
            s.box(f @ Vector((x, y, 0.975)), (w, h, 0.025), f, "gold", 0.6, 0.98)
    s.bounds((1, 0.11, 1))
    return s


def tail():
    """Queue d'encre dressée : pied en Y = -1, pointe recourbée vers -Z en Y = 1, ventre de braise."""
    s = Shape()
    path = [(0, -1, 0.3), (0.05, -0.62, 0.44), (0, -0.2, 0.42), (-0.05, 0.22, 0.24), (0, 0.6, -0.04), (0.02, 0.86, -0.36), (0, 0.98, -0.68)]
    P = [Vector(p) for p in path]
    girth = [0.1, 0.24, 0.32, 0.31, 0.24, 0.14, 0.01]
    tube(s, P, girth, "dark", 0.05, 0.4, 7)
    for k, (sx, band, low, high) in enumerate(((-0.55, "red", 0.2, 0.6), (0.55, "red", 0.4, 0.8), (0, "crystal", 0.4, 0.8))):
        pts = [p + Vector((sx * g, -0.35 * g, -0.62 * g)) for p, g in zip(P, girth)]
        tube(s, pts, [0.02] + [g * (0.52 if k < 2 else 0.34) for g in girth[1:-1]] + [0.006], band, low, high, 5)
    for sx in (-1, 1):
        pts = [p + Vector((sx * g * 0.92, 0.1 * g, 0.3 * g)) for p, g in zip(P, girth)]
        tube(s, pts, [0.01, 0.035, 0.045, 0.045, 0.035, 0.02, 0.004], "gold", 0.5, 0.9, 4)
    for i, (j, sx) in enumerate(((2, 1), (3, -1), (4, 1))):  # mèches
        p = P[j]
        tube(s, [p, p + Vector((sx * 0.3, 0.2, 0.12)), p + Vector((sx * 0.42, 0.46, 0.06))], [0.14, 0.08, 0.006], ("dark", "red")[i % 2], 0.2, 0.6, 4)
    s.bounds((0.45, 1, 0.75))
    return s


def flame():
    """Feu follet : langues torsadées, pied en Y = -1."""
    s = Shape()
    for k, (r, h, thick, band, low, high) in enumerate(((0.0, 1.0, 0.36, "crystal", 0.75, 0.98), (0.26, 0.7, 0.3, "crystal", 0.45, 0.7), (0.3, 0.45, 0.27, "crystal", 0.3, 0.55), (0.32, 0.2, 0.25, "crystal", 0.15, 0.4), (0.3, 0.0, 0.22, "red", 0.4, 0.8))):
        a = k * 2.4
        x, z = math.cos(a) * r, math.sin(a) * r
        tube(s, [(x * 0.6, -1, z * 0.6), (x * 1.5, -0.62, z * 1.5), (x * 1.3 + 0.08, -0.1 + 0.3 * h, z), (x * 0.4 - 0.1, h * 0.6 + 0.1, z * 0.5), (x * 0.6 + 0.06, h, z * 0.6)], [thick * 0.5, thick, thick * 0.7, thick * 0.35, 0.01], band, low, high, 5)
    s.bounds((0.62, 1, 0.62))
    return s


def splat():
    """Éclaboussure d'encre à longues pointes, dans tous les sens."""
    s = Shape()
    for tri in nx.ico(1)[0]:
        s.face([p * 0.36 for p in tri], "dark", random.uniform(0, 0.35))
    for i, d in enumerate(nx.sphere_points(22)):
        far = random.uniform(0.62, 1)
        side = d.cross(Vector((0.3, 1, 0.2))).normalized() * 0.08
        band = "dark" if i % 5 else "red"
        tube(s, [d * 0.25, d * 0.5 * far + side, d * far], [0.15, 0.08, 0.006], band, 0.05, 0.6, 4)
        if i % 3 == 0:
            s.hull([d * far * 0.98 + p * 0.06 for p in (Vector((1, 0, 0)), Vector((-1, 0, 0)), Vector((0, 1, 0)), Vector((0, -1, 0)), Vector((0, 0, 1)), Vector((0, 0, -1)))], "dark", lambda p: 0.3)
    s.bounds((1, 1, 1))
    return s


def smoke():
    """Nuage d'encre."""
    s = Shape()
    for c, r in [(Vector((0, 0, 0)), 0.62)] + [(d * 0.55, random.uniform(0.32, 0.46)) for d in nx.sphere_points(9)]:
        for tri in nx.ico(1)[0]:
            m = sum(tri, Vector()) / 3
            s.face([p * r + c for p in tri], "dark", 0.3 + 0.28 * m.y + random.uniform(-0.05, 0.05), min(0.99, max(0, 0.55 + 0.4 * m.y)))
    s.bounds((1, 1, 1))
    return s


def leaf():
    """Feuille d'érable, plan XZ."""
    s = Shape()
    for i, (a, r) in enumerate(((90, 1), (38, 0.9), (142, 0.9), (-12, 0.62), (192, 0.62))):
        d = Vector((math.cos(math.radians(a)), 0, math.sin(math.radians(a))))
        n = Vector((-d.z, 0, d.x))
        s.hull([p + Vector((0, y, 0)) for p in (Vector((0, 0, -0.1)), d * r * 0.5 + n * 0.22, d * r * 0.5 - n * 0.22, d * r) for y in (-0.03, 0.05)], "red", lambda p: 0.45 + 0.4 * p.length)
    s.box((0, 0, -0.5), (0.05, 0.06, 0.8), ONE, "red", 0.2, 0.4)
    s.bounds((0.92, 0.06, 1))
    return s


def ash():
    """Bout de papier brûlé."""
    s = Shape()
    pts = [(-0.7, 0, -0.9), (0.5, 0, -0.8), (0.8, 0.1, 0.1), (0.3, 0.2, 0.7), (-0.1, 0.12, 0.35), (-0.8, 0.1, 0.8)]
    s.hull([(x * 0.9, y + e, z) for x, y, z in pts for e in (-0.03, 0.03)], "paper", lambda p: 0.8 if p.z < 0 else 0.25)
    glyph(s, turn("X", -math.pi / 2), (0, 0.12, -0.3), 0.4, 9)
    s.bounds((0.8, 0.2, 1))
    return s


nx.GLOW.clear()
nx.GLOW.add("Seams")
nx.PIECES.clear()
nx.PIECES.update({
    "Brush": brush, "Ink": ink, "Swirl": swirl, "Talisman": talisman, "Lantern": lantern, "Plate": plate, "Chip": chip, "Seams": seams, "Seal": seal,
    "Runes": runes, "Tail": tail, "Flame": flame, "Splat": splat, "Smoke": smoke, "Leaf": leaf, "Ash": ash,
})
nx.NAMES = ("KintsuAttacks", "kintsu_attacks")
os.makedirs(nx.OUT, exist_ok=True)
nx.main()
