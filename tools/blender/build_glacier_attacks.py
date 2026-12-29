"""Pièces 3D des attaques du Glacier-Wyrm (planches du porteur, 28/12/2026) : tornade, tresse de ronces d'obsidienne, cadran de
pointes, glacier, dôme alvéolé, croissants, couronne, cube fissuré. Mêmes règles que build_nexus_attacks.py (rayon 1, Y en haut, avant = -Z).

Lancer (racine du repo) :
  blender --background --factory-startup --python tools/blender/build_glacier_attacks.py -- assets/monsters/glacier_wyrm/attacks
Sorties : GlacierAttacks.glb (à publier), ramp.png (palette, à publier), preview.png (contrôle), .blend.
Bandes de la palette : crystal = glace, gold = aurore (violet, turquoise, blanc), dark = obsidienne, mist = brume.
"""
import math
import os
import random
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_nexus_attacks as nx  # noqa: E402

nx.BANDS.update({
    "crystal": ["0a2a78", "1456c4", "2a96ea", "62ccf6", "b4effc", "f6feff"],
    "gold": ["33268a", "6a4cc8", "7a7ae6", "46c0d6", "86f0e0", "f0fffb"],
    "dark": ["080a16", "12142a", "1c2042", "2c3260", "465088", "7080bc"],
    "mist": ["6a8ac0", "8fb4dc", "b0d4ee", "cfe9f8", "e6f6fd", "ffffff"],
})
TAU = math.tau
Shape = nx.Shape
ONE = Matrix.Identity(3)


def turn(axis, a):
    return Matrix.Rotation(a, 3, axis)


def tube(s, points, radii, band, low, high, sides=5, light=None, flat=1.0, ref=(0.31, 0.2, 0.93)):
    """Tube à facettes ; flat < 1 = ruban, large dans la direction `ref`. radii : nombres."""
    pts = [Vector(p) for p in points]
    rings, ref = [], Vector(ref).normalized()
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        u = (ref - d * ref.dot(d)).normalized()
        ref, v = u, d.cross(u)
        rings.append([p + (u * math.cos(q) + v * math.sin(q) * flat) * radii[i] for q in (k / sides * TAU for k in range(sides))])
    n = len(rings) - 1
    for i in range(n):
        for k in range(sides):
            m = (k + 1) % sides
            tone = random.uniform(low, high) if not callable(high) else high(i / n, k)
            s.face([rings[i][k], rings[i][m], rings[i + 1][m], rings[i + 1][k]], band, tone, light)
    e = high if not callable(high) else high(0, 0)
    s.face(rings[0][::-1], band, e, 0.5)
    s.face(rings[-1], band, e, 0.5)


def ice(s, base, tip, width, band="crystal", neck=0.45, sides=6):
    """Cristal : bleu à la base, givre à la pointe."""
    base, tip = Vector(base), Vector(tip)
    axis = tip - base
    q = axis.normalized().to_track_quat("Z", "Y").to_matrix()
    a0 = random.uniform(0, TAU)
    pts = [tip]
    for i in range(sides):
        a = a0 + i / sides * TAU
        f = q @ Vector((math.cos(a), math.sin(a), 0))
        pts += [base + f * width * 0.6, base + axis * neck * random.uniform(0.85, 1.12) + f * width * random.uniform(0.88, 1.08)]
    lo, hi = (0.2, 0.92) if band == "crystal" else (0.05, 0.72)
    s.hull(pts, band, lambda p: lo + (hi - lo) * max(0, min(1, (p - base).dot(axis) / axis.length_squared)))


def shard():
    """Lance de glace, pointe vers -Z."""
    s = Shape()
    ice(s, (0, 0, 0.45), (0, 0, -1), 0.24, neck=0.3)
    ice(s, (0, 0, 0.5), (0, 0, 1), 0.22, neck=0.1)
    for i in range(3):
        a = i / 3 * TAU + 0.4
        o = Vector((math.cos(a), math.sin(a), 0))
        ice(s, o * 0.12 + Vector((0, 0, 0.3)), o * 0.4 + Vector((0, 0, -0.35)), 0.09, "dark" if i == 1 else "crystal", sides=5)
    s.bounds((0.42, 0.42, 1))
    return s


def glacier():
    """Glacier qui sort du sol (sol à Y = -1) : pointes de glace, dalles d'obsidienne, éclats de roche."""
    s = Shape()
    ice(s, (0, -1, 0), (0.05, 1, 0), 0.24)
    for i in range(15):
        a = i * 2.4
        k = (i + 1) / 15
        r = 0.16 + 0.55 * k
        o = Vector((math.cos(a), 0, math.sin(a)))
        tall = 1.75 * (1 - k * 0.72) * random.uniform(0.85, 1.1)
        base = o * r * 0.75 + Vector((0, -1, 0))
        ice(s, base, base + o * (0.16 + 0.3 * k) + Vector((0, tall, 0)), 0.19 - 0.06 * k, "dark" if i % 3 == 2 else "crystal", sides=5)
    for i in range(9):
        a = i / 9 * TAU + 0.2
        z = random.uniform(0.14, 0.24)
        s.box((math.cos(a) * 0.86, -1 + z * 0.35, math.sin(a) * 0.86), (z, z, z * 1.3), turn("Y", a) @ turn("X", random.uniform(0.2, 1)), "dark", 0.1, 0.6)
    s.bounds((1, 1, 1))
    return s


def vortex():
    """Tornade, axe Z : étroite en +Z (gueule), large en -Z ; lames de vent enroulées, violet et turquoise."""
    s = Shape()
    n = 26
    for k in range(7):
        a0, turns = k / 7 * TAU, 1.35 + 0.25 * (k % 3)
        band = ("mist", "gold", "crystal")[k % 3]
        pts, rs = [], []
        for i in range(n + 1):
            t = i / n
            r = (0.07 + 0.86 * t**1.25) * (1 - 0.13 * (k % 2))
            a = a0 + turns * TAU * t
            pts.append((math.cos(a) * r, math.sin(a) * r, 1 - 2 * t + 0.06 * math.sin(5 * t + k)))
            rs.append((0.03 + 0.17 * t) * min(1, 5 * t + 0.3, 6 * (1 - t) + 0.05))
        tube(s, pts, rs, band, 0.2, lambda t, j, b=band: 0.15 + 0.7 * t + random.uniform(-0.1, 0.12) if b != "mist" else 0.45 + 0.5 * random.random(), 5, flat=0.34, ref=(0, 0, 1))
    for i in range(10):  # éclats emportés
        t = random.uniform(0.35, 1)
        a = random.uniform(0, TAU)
        r = 0.1 + 0.8 * t**1.2
        c = Vector((math.cos(a) * r, math.sin(a) * r, 1 - 2 * t))
        d = Vector((-math.sin(a), math.cos(a), -0.5)).normalized()
        ice(s, c - d * 0.08, c + d * 0.2, 0.05, sides=4)
    s.bounds((1, 1, 1))
    return s


def braid():
    """Tresse le long de Z (longueur 2, raccordable) : deux ronces d'obsidienne, deux courants d'aurore, épines de glace."""
    s = Shape()
    n = 16

    def at(a0, off, t):
        a = a0 + t * TAU
        return Vector((math.cos(a) * off, math.sin(a) * off, 1 - 2 * t))

    for k, (a0, off, thick, band, low, high, sides, flat) in enumerate((
        (0, 0.56, 0.27, "dark", 0.05, 0.5, 6, 1), (math.pi, 0.56, 0.27, "dark", 0.1, 0.6, 6, 1), (0.55, 0.72, 0.2, "gold", 0.55, 0.95, 5, 0.6), (math.pi + 0.55, 0.72, 0.18, "gold", 0.05, 0.4, 5, 0.6), (2.0, 0.84, 0.07, "mist", 0.7, 1, 4, 1),
    )):
        tube(s, [at(a0, off, i / n) for i in range(n + 1)], [thick] * (n + 1), band, low, high, sides, flat=flat)
    for i in range(14):
        t, a0 = (i + 0.5) / 14, (0, math.pi)[i % 2]
        p = at(a0, 0.62, t)
        o = Vector((p.x, p.y, 0)).normalized()
        ice(s, p, p + o * random.uniform(0.38, 0.56) + Vector((0, 0, -0.28)), 0.1, "crystal" if i % 3 else "dark", sides=5)
    return s


def dial():
    """Cadran de pointes (plan XY) : deux anneaux d'obsidienne, rayons de glace et d'obsidienne."""
    s = Shape()
    for r0, r1, m, d in ((0.5, 0.6, 14, 0.12), (0.26, 0.34, 10, 0.1)):
        for i in range(m):
            a = i / m * TAU
            s.arc(a + 0.03, a + TAU / m - 0.03, r0, r1 + 0.02 * (i % 2), d, 2, "dark", 0.15, 0.6)
    s.arc(0, TAU, 0.42, 0.455, 0.05, 28, "crystal", 0.75, 0.98)
    for i in range(16):
        a = i / 16 * TAU
        o = Vector((math.cos(a), math.sin(a), 0))
        big = i % 2 == 0
        r0, r1 = (0.62, 1.0) if big else (0.62, 0.84)
        ice(s, o * (r0 + 0.12), o * r1, 0.075 if big else 0.045, "dark" if i % 4 == 0 else "crystal", neck=0.15, sides=4)
        ice(s, o * (r0 + 0.12), o * r0, 0.07 if big else 0.04, "dark" if i % 4 == 0 else "crystal", neck=0.15, sides=4)
    for i in range(8):
        a = (i + 0.5) / 8 * TAU
        o = Vector((math.cos(a), math.sin(a), 0))
        ice(s, o * 0.24, o * 0.12, 0.04, sides=4)
    s.bounds((1, 1, 0.12))
    return s


def whirl():
    """Moulinet de lames courbées (plan XY)."""
    s = Shape()
    for ring, (m, r, long, w) in enumerate(((8, 0.8, 0.44, 0.1), (6, 0.44, 0.34, 0.08))):
        for i in range(m):
            a = i / m * TAU + ring * 0.4
            pts = []
            for k in range(5):
                t = k / 4 - 0.5
                b = a + t * long / r * 1.3
                q = r * (1 - 0.18 * t)
                pts.append((math.cos(b) * q, math.sin(b) * q, 0))
            tube(s, pts, [0.01, w * 0.8, w, w * 0.6, 0.006], "dark" if i % 2 else "crystal", 0.2 if i % 2 else 0.5, 0.6 if i % 2 else 0.95, 4)
    for k in range(3):  # filets de vent
        a0 = k / 3 * TAU
        tube(s, [(math.cos(a0 + t * 2.4) * (0.4 + 0.55 * t), math.sin(a0 + t * 2.4) * (0.4 + 0.55 * t), 0.08) for t in (i / 12 for i in range(13))], [0.03 * math.sin(math.pi * i / 12) + 0.004 for i in range(13)], "mist", 0.7, 1, 4)
    s.bounds((1, 1, 0.12))
    return s


def cells():
    """Alvéoles d'un dôme (demi-sphère, sol à Y = 0) : dual d'une icosphère."""
    s = Shape()
    tris = nx.ico(3)[0]
    mids = {}
    for tri in tris:
        m = (sum(tri, Vector()) / 3).normalized()
        for i in range(3):
            a, b = tri[i], tri[(i + 1) % 3]
            key = tuple(sorted((tuple(round(v, 3) for v in a), tuple(round(v, 3) for v in b))))
            mids.setdefault(key, []).append(m)
    for pair in mids.values():
        if len(pair) == 2 and pair[0].y > -0.02 and pair[1].y > -0.02:
            nx.strut(s, pair[0], pair[1], 0.016)
    s.bounds((1.03, 0, 1.03))
    return s


def crescent():
    """Croissant de glace (plan XY), tranchant vers +X, dentelé au dos ; course dans le sens +Y."""
    s = Shape()
    n = 14
    rows = []
    for i in range(n + 1):
        t = i / n
        a = math.radians(-105 + 210 * t)
        fat = math.sin(math.pi * t) ** 0.7
        o = Vector((math.cos(a), math.sin(a), 0))
        rows.append((o * 1.0, o * (1 - 0.2 * fat), o * (1 - (0.42 + 0.12 * (i % 2)) * fat), 0.13 * fat + 0.004))
    for i in range(n):
        (e0, m0, b0, w0), (e1, m1, b1, w1) = rows[i], rows[i + 1]
        for z in (1, -1):
            z0, z1 = Vector((0, 0, w0 * z)), Vector((0, 0, w1 * z))
            q = [e0, e1, m1 + z1, m0 + z0], [m0 + z0, m1 + z1, b1, b0]
            for f, ramp in zip(q, ([1, 1, 0.72, 0.72], [0.62, 0.62, 0.2, 0.2])):
                s.face(f if z > 0 else f[::-1], "crystal", [min(0.98, max(0.02, r + random.uniform(-0.08, 0.08))) for r in ramp] if z > 0 else [min(0.98, max(0.02, r)) for r in ramp][::-1])
    for k, r in enumerate((0.72, 0.5)):  # sillages d'aurore
        pts = [(math.cos(a) * r - 0.1, math.sin(a) * r, 0.06 * (-1) ** k) for a in (math.radians(-70 + 140 * i / 9) for i in range(10))]
        tube(s, pts, [0.05 * math.sin(math.pi * i / 9) + 0.004 for i in range(10)], ("gold", "mist")[k], 0.5, 0.95, 4)
    s.bounds((1, 1, 0.14))
    return s


def crown():
    """Couronne flottante du Glacier-Wyrm (plan XZ)."""
    s = Shape()
    f = turn("X", math.pi / 2)
    ring = Shape()
    for i in range(16):
        a = i / 16 * TAU
        ring.arc(a + 0.02, a + TAU / 16 - 0.02, 0.74, 0.88 + 0.02 * (i % 2), 0.12, 2, "dark", 0.15, 0.6)
    ring.arc(0, TAU, 0.72, 0.745, 0.05, 32, "crystal", 0.8, 0.98)
    for pts, band, ramp, light in ring.faces:
        s.faces.append(([f @ p for p in pts], band, ramp, light))
    for i in range(12):
        a = i / 12 * TAU
        o = Vector((math.cos(a), 0, math.sin(a)))
        if i % 3 == 0:
            for y in (1, -1):
                ice(s, o * 0.84, o * 0.84 + Vector((0, 0.3 * y, 0)), 0.1, "dark", neck=0.2, sides=4)
                ice(s, o * 0.93, o * 0.93 + Vector((0, 0.17 * y, 0)), 0.07, neck=0.2, sides=4)
        else:
            ice(s, o * 0.84, o * 1.0 + Vector((0, 0.08 * (-1) ** i, 0)), 0.05, "dark", sides=4)
    s.bounds((1, 0.3, 1))
    return s


def cube():
    """Bloc d'obsidienne biseauté, facettes éclatées."""
    s = Shape()
    pts = []
    for x in (-1, 1):
        for y in (-1, 1):
            for z in (-1, 1):
                for axis in range(3):
                    c = [x, y, z]
                    c[axis] *= random.uniform(0.72, 0.9)
                    pts.append(Vector(c))
    s.hull(pts, "dark", lambda p: random.uniform(0.15, 0.7))
    for i in range(4):  # givre sur les arêtes
        a = i / 4 * TAU + math.pi / 4
        p = Vector((math.cos(a) * 1.18, 0.5 * (-1) ** i, math.sin(a) * 1.18))
        ice(s, p, p + Vector((0, 0.5, 0)), 0.1, sides=4)
    s.bounds((1.06, 1.06, 1.06))
    return s


def orb():
    """Sphère de glace à facettes, moitié aurore. Relief identique pour deux facettes voisines : l'export oriente les faces soudées."""
    s = Shape()
    for tri in nx.ico(2)[0]:
        m = sum(tri, Vector()) / 3
        band = "gold" if m.y < -0.1 + 0.3 * math.sin(4 * m.x) else "crystal"
        s.face([p * (1 + 0.03 * math.sin(9 * p.x + 7 * p.y + 5 * p.z)) for p in tri], band, 0.35 + 0.35 * random.random(), min(0.99, max(0, 0.5 + 0.4 * m.y + random.uniform(-0.15, 0.15))))
    return s


def flake():
    """Flocon à six branches (plan XY), cœur en losange."""
    s = Shape()
    for i in range(6):
        f = turn("Z", i / 6 * TAU)
        ice(s, f @ Vector((0.08, 0, 0)), f @ Vector((1, 0, 0)), 0.09, neck=0.55, sides=4)
        for r, l in ((0.42, 0.3), (0.66, 0.2)):
            for sy in (-1, 1):
                ice(s, f @ Vector((r, 0, 0)), f @ Vector((r + l * 0.7, l * sy, 0)), 0.045, neck=0.4, sides=4)
        g = turn("Z", (i + 0.5) / 6 * TAU)
        ice(s, g @ Vector((0.05, 0, 0)), g @ Vector((0.4, 0, 0)), 0.09, "gold", neck=0.4, sides=4)
    s.bounds((1, 1, 0.14))
    return s


def burst():
    """Explosion de cristaux et de cubes d'obsidienne."""
    s = Shape()
    for i, d in enumerate(nx.sphere_points(36)):
        ice(s, d * 0.1, d * (1.0 if i % 3 == 0 else random.uniform(0.6, 0.86)), random.uniform(0.08, 0.13), "dark" if i % 6 == 4 else "crystal", sides=5)
    for d in nx.sphere_points(9):
        z = random.uniform(0.1, 0.17)
        s.box(d * 0.66, (z, z, z), turn("X", d.x * 3) @ turn("Y", d.z * 3), "dark", 0.1, 0.6)
    s.bounds((1, 1, 1))
    return s


def bolt():
    """Éclair, axe Z."""
    s = Shape()
    pts = [(0, 0, 1), (0.16, 0.05, 0.66), (-0.12, -0.04, 0.42), (0.13, 0.08, 0.06), (-0.15, 0, -0.22), (0.08, -0.06, -0.58), (0, 0, -1)]
    tube(s, pts, [0.01, 0.05, 0.055, 0.06, 0.055, 0.045, 0.006], "gold", 0.9, 0.95, 4)
    tube(s, [pts[3], (0.34, 0.12, -0.1), (0.3, 0.2, -0.36)], [0.04, 0.03, 0.004], "gold", 0.9, 0.95, 4)
    s.bounds((0.36, 0.2, 1))
    return s


def gust():
    """Anneau de vent ouvert (plan XZ) : trois rubans d'aurore décalés."""
    s = Shape()
    for k, (r, a0, span, w, band) in enumerate(((0.92, 0, 4.6, 0.12, "gold"), (0.8, 2.2, 3.8, 0.09, "mist"), (0.97, 4.2, 3.0, 0.07, "gold"))):
        n = 20
        pts = [(math.cos(a0 + span * i / n) * r, 0.07 * math.sin(i * 0.7 + k), math.sin(a0 + span * i / n) * r) for i in range(n + 1)]
        tube(s, pts, [w * math.sin(math.pi * i / n) + 0.004 for i in range(n + 1)], band, 0.1, lambda t, j, b=band: (0.05 + 0.85 * t if b == "gold" else 0.75) + random.uniform(-0.05, 0.08), 5, flat=0.35, ref=(0, 1, 0))
    s.bounds((1, 0.16, 1))
    return s


def mist():
    """Bouffée de brume givrée."""
    s = Shape()
    for c, r in [(Vector((0, 0, 0)), 0.62)] + [(d * 0.55, random.uniform(0.32, 0.46)) for d in nx.sphere_points(9)]:
        for tri in nx.ico(1)[0]:
            m = sum(tri, Vector()) / 3
            s.face([p * r + c for p in tri], "mist", 0.5 + 0.35 * m.y + random.uniform(-0.06, 0.06), min(0.99, max(0, 0.6 + 0.35 * m.y)))
    s.bounds((1, 1, 1))
    return s


nx.GLOW.clear()
nx.GLOW.update({"Cells", "Bolt"})
nx.PIECES.clear()
nx.PIECES.update({
    "Shard": shard, "Glacier": glacier, "Vortex": vortex, "Braid": braid, "Dial": dial, "Whirl": whirl, "Cells": cells, "Crescent": crescent,
    "Crown": crown, "Cube": cube, "Orb": orb, "Flake": flake, "Burst": burst, "Bolt": bolt, "Gust": gust, "Mist": mist,
})
nx.NAMES = ("GlacierAttacks", "glacier_attacks")
os.makedirs(nx.OUT, exist_ok=True)
nx.main()
