"""Pièces 3D des attaques du Chrono-Kraken (planches du porteur, 27/12/2026) : cadran, rouages, aiguille, chiffres romains,
ruban denté, tentacule, pendule. Mêmes règles que build_nexus_attacks.py (rayon 1, Y en haut, avant = -Z, anneaux dans le plan XY).

Lancer (racine du repo) :
  blender --background --factory-startup --python tools/blender/build_kraken_attacks.py -- assets/monsters/chrono_kraken/attacks
Sorties : KrakenAttacks.glb (à publier), ramp.png (palette, à publier), preview.png (contrôle), .blend.
La palette garde les trois bandes d'Astral-Nexus, dans le même ordre : ses cristaux, son orbe et son dôme déjà publiés prennent
donc les couleurs du Kraken avec cette seule image (KrakenFxData).
"""
import math
import os
import random
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_nexus_attacks as nx  # noqa: E402

nx.BANDS.update({
    "crystal": ["0a3a4c", "10708c", "1fa8c4", "4fdcec", "a4f6ff", "f0ffff"],
    "gold": ["70420f", "a86a1c", "d8952c", "f4bc4a", "ffdc84", "fff4cc"],
    "dark": ["08201f", "0d3a37", "14564f", "1f7a6e", "35a08e", "6fd8c0"],
})
TAU = math.tau
Shape, spin_z = nx.Shape, nx.spin_z
FLAT = Matrix.Identity(3)
STROKES = {"I": (0.3, ((0, 0),)), "V": (0.72, ((-0.26, 0), (0.26, 0))), "X": (0.72, ((-0.26, 0.26), (0.26, -0.26)))}


def write(s, text, center, height, turn=0.0, depth=0.3, squeeze=1.0, tone=(0.55, 0.85)):
    """Chiffre romain en barres : centre, hauteur, rotation autour de Z."""
    frame = spin_z(turn)
    total = sum(STROKES[c][0] for c in text) * height * squeeze
    x = -total / 2
    for c in text:
        wide, bars = STROKES[c]
        middle = x + wide * height * squeeze / 2
        for top, low in bars:
            b = height * 0.085 * (0.6 + 0.4 * squeeze)
            pts = [Vector(center) + frame @ Vector((middle + (top if e > 0 else low) * height * squeeze + k * b, e * height / 2, d * height * depth / 2))
                   for e in (-1, 1) for k in (-1, 1) for d in (-1, 1)]
            light = random.uniform(*tone)
            s.hull(pts, "gold", lambda p: light)
        for e in (-1, 1):  # empattement
            s.box(Vector(center) + frame @ Vector((middle, e * height * 0.48, 0)), (wide * height * squeeze * 0.86, height * 0.07, height * depth), frame, "gold", *tone)
        x += wide * height * squeeze


def teeth(s, count, r0, r1, wide, depth, start=0.0, stop=TAU, low=0.4, high=0.8):
    for i in range(count):
        a = start + (stop - start) * (i + 0.5) / count
        f = spin_z(a)
        s.box(f @ Vector(((r0 + r1) / 2, 0, 0)), (r1 - r0, wide, depth), f, "gold", low, high)


def gear():
    s = Shape()
    s.arc(0, TAU, 0.6, 0.84, 0.2, 20, "gold", 0.35, 0.6)
    teeth(s, 12, 0.8, 1.0, 0.22, 0.24)
    for i in range(6):
        f = spin_z(i / 6 * TAU)
        s.box(f @ Vector((0.4, 0, 0)), (0.44, 0.09, 0.1), f, "gold", 0.15, 0.35)
    s.arc(0, TAU, 0.0, 0.2, 0.26, 8, "crystal", 0.7, 0.9)
    s.bounds((1, 1, 0.13))
    return s


def toothed():
    """Grand anneau fin cranté, bordé de sarcelle."""
    s = Shape()
    s.arc(0, TAU, 0.86, 0.94, 0.12, 40, "gold", 0.45, 0.7)
    s.arc(0, TAU, 0.8, 0.85, 0.08, 40, "dark", 0.4, 0.7)
    teeth(s, 24, 0.93, 1.0, 0.12, 0.13)
    s.bounds((1, 1, 0.07))
    return s


def broken():
    """Tiers d'anneau cranté ; garde le centre de l'anneau entier."""
    s = Shape()
    a, b = math.radians(8), math.radians(98)
    s.arc(a, b, 0.84, 0.94, 0.13, 9, "gold", 0.4, 0.7)
    teeth(s, 7, 0.92, 1.0, 0.13, 0.14, a, b)
    s.bounds((1, 1, 0.07))
    return s


def dial():
    """Cadran ajouré : deux cercles, douze chiffres, graduations. XII en haut, lu depuis +Z."""
    s = Shape()
    s.arc(0, TAU, 0.93, 1.0, 0.1, 40, "gold", 0.4, 0.65)
    s.arc(0, TAU, 0.55, 0.6, 0.07, 30, "gold", 0.6, 0.85)
    names = ("XII", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI")
    for i, text in enumerate(names):
        a = math.pi / 2 - i / 12 * TAU
        wide = sum(STROKES[c][0] for c in text)
        write(s, text, (math.cos(a) * 0.765, math.sin(a) * 0.765, 0), 0.24, a - math.pi / 2, 0.24, min(1, 1.35 / wide))
    for i in range(12):
        f = spin_z((i + 0.5) / 12 * TAU)
        s.box(f @ Vector((0.89, 0, 0)), (0.07, 0.03, 0.06), f, "crystal", 0.7, 0.9)
    s.bounds((1, 1, 0.05))
    return s


def hand():
    """Aiguille vers +Y, axe au centre de la pièce."""
    s = Shape()

    def slab(profile, depth, band, low, high):
        for (y0, w0), (y1, w1) in zip(profile, profile[1:]):
            tone = random.uniform(low, high)
            s.hull([(e * w, y, d * depth / 2) for y, w in ((y0, w0), (y1, w1)) for e in (-1, 1) for d in (-1, 1)], band, lambda p: tone)

    slab(((-0.24, 0.07), (-0.1, 0.035), (0.5, 0.035), (0.64, 0.12), (0.76, 0.05), (1.0, 0.004)), 0.09, "gold", 0.45, 0.8)
    slab(((0.54, 0.02), (0.64, 0.07), (0.72, 0.02)), 0.12, "crystal", 0.7, 0.9)
    s.arc(0, TAU, 0.0, 0.1, 0.14, 8, "gold", 0.6, 0.8)
    s.bounds((0.13, 1, 0.07))
    return s


def number(text):
    def make():
        s = Shape()
        write(s, text, (0, 0, 0), 2.0, 0, 0.2, min(1.0, 1.7 / sum(STROKES[c][0] for c in text)))
        return s
    return make


def ribbon():
    """Un tour de ruban d'or cranté le long de Z (longueur 2, raccordable)."""
    s = Shape()
    n = 24
    rows = []
    for i in range(n + 1):
        a, z = i / n * TAU, 1 - 2 * i / n
        d = Vector((math.cos(a), math.sin(a), 0))
        rows.append([d * r + Vector((0, 0, z + w)) for r, w in ((0.84, -0.17), (0.92, -0.17), (0.92, 0.17), (0.84, 0.17))])
    for i in range(n):
        tone = random.uniform(0.4, 0.72)
        for k in range(4):
            m = (k + 1) % 4
            s.face([rows[i][k], rows[i][m], rows[i + 1][m], rows[i + 1][k]], "gold", tone, (0.5, 0.95, 0.5, 0.2)[k])
    for i in range(12):
        a, z = (i + 0.5) / 12 * TAU, 1 - 2 * (i + 0.5) / 12
        f = spin_z(a)
        s.box(f @ Vector((0.97, 0, 0)) + Vector((0, 0, z + 0.12)), (0.12, 0.2, 0.16), f, "gold", 0.6, 0.9)
    return s


def energy():
    """Un tour de filet lumineux, opposé au ruban."""
    s = Shape()
    n = 20
    rows = []
    for i in range(n + 1):
        a, z = math.pi + i / n * TAU, 1 - 2 * i / n
        d = Vector((math.cos(a), math.sin(a), 0))
        rows.append([d * (0.62 + 0.09 * math.cos(q)) + Vector((0, 0, z + 0.13 * math.sin(q))) for q in (0, math.pi / 2, math.pi, 1.5 * math.pi)])
    for i in range(n):
        for k in range(4):
            m = (k + 1) % 4
            s.face([rows[i][k], rows[i][m], rows[i + 1][m], rows[i + 1][k]], "gold", 0.9)
    return s


def segment():
    """Anneau de tentacule : axe Z, dos vers +Y, or et ventouse vers -Y."""
    s = Shape()

    def block(center, size, band, low, high, cut):
        pts = []
        for x in (-1, 1):
            for y in (-1, 1):
                for z in (-1, 1):
                    for axis in range(3):
                        c = [x * size[0] / 2, y * size[1] / 2, z * size[2] / 2]
                        c[axis] -= math.copysign(cut, c[axis])
                        pts.append(Vector(center) + Vector(c))
        s.hull(pts, band, lambda p: low + (high - low) * max(0, min(1, p.y + 0.5)))

    block((0, 0.02, 0), (1.0, 0.76, 1.08), "dark", 0.15, 0.55, 0.12)
    block((0, 0.42, 0), (0.62, 0.18, 0.98), "dark", 0.5, 0.85, 0.05)
    block((0, -0.42, 0), (0.78, 0.26, 0.94), "gold", 0.3, 0.6, 0.05)
    block((0, -0.58, 0), (0.44, 0.16, 0.44), "gold", 0.55, 0.85, 0.05)
    block((0, -0.63, 0), (0.24, 0.14, 0.24), "crystal", 0.75, 0.95, 0.02)
    return s


def tip():
    """Bout de tentacule : dard d'or, pointe vers -Z."""
    s = Shape()
    for (z0, r0), (z1, r1), band in (((1, 0.42), (0.5, 0.5), "dark"), ((0.5, 0.56), (0.3, 0.5), "gold"), ((0.3, 0.42), (-1, 0.01), "gold")):
        s.hull([(math.cos(i / 6 * TAU) * r, math.sin(i / 6 * TAU) * r, z) for z, r in ((z0, r0), (z1, r1)) for i in range(6)], band, lambda p: 0.5 + 0.2 * p.y)
    return s


def pendulum():
    """Balancier : rouage à cœur ouvert et pointe ; centre = axe du rouage."""
    s = Shape()
    s.arc(0, TAU, 0.42, 0.6, 0.22, 20, "gold", 0.35, 0.65)
    teeth(s, 10, 0.58, 0.72, 0.18, 0.26)
    for i in range(4):
        f = spin_z((i + 0.5) / 4 * TAU)
        s.box(f @ Vector((0.34, 0, 0)), (0.2, 0.07, 0.1), f, "dark", 0.4, 0.7)
    for q in nx.ico(1)[0]:
        s.face([p * 0.25 for p in q], "crystal", random.uniform(0.55, 0.95))
    s.box((0, 0.8, 0), (0.12, 0.28, 0.12), FLAT, "gold", 0.3, 0.6)
    s.hull([(x, -0.7, z) for x in (-0.16, 0.16) for z in (-0.12, 0.12)] + [(x, -0.62, z) for x in (-0.1, 0.1) for z in (-0.08, 0.08)] + [(0, -1.15, 0)], "gold", lambda p: 0.7)
    s.bounds((0.75, 1.15, 0.13))
    return s


nx.GLOW.clear()
nx.GLOW.add("Energy")
PIECES = {
    "Gear": gear, "Toothed": toothed, "Broken": broken, "Dial": dial, "Hand": hand, "Ribbon": ribbon, "Energy": energy,
    "Segment": segment, "Tip": tip, "Pendulum": pendulum, "NumI": number("I"), "NumV": number("V"), "NumX": number("X"),
    "NumIII": number("III"), "NumVII": number("VII"), "NumXII": number("XII"),
}
nx.PIECES.clear()
nx.PIECES.update(PIECES)
nx.NAMES = ("KrakenAttacks", "kraken_attacks")
nx.main()
