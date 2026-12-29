"""Pièces 3D des attaques d'Aegis-Core (planches du porteur, 28/12/2026) : cube à noyau, plaque de blindage, missile, disque,
lanceur annulaire, canon, alvéole de bouclier, sphère et dôme alvéolés, mire, éclats, feu. Mêmes règles que
build_nexus_attacks.py (rayon 1, Y en haut, avant = -Z).

Lancer (racine du repo) :
  blender --background --factory-startup --python tools/blender/build_aegis_attacks.py -- assets/monsters/aegis_core/attacks
Sorties : AegisAttacks.glb (à publier), ramp.png (palette, à publier), preview.png (contrôle), .blend.
Bandes de la palette : crystal = énergie cyan, gold = orange, dark = acier noir, steel = blindage clair, burn = roche brûlée.
"""
import math
import os
import random
import sys

import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_nexus_attacks as nx  # noqa: E402

nx.BANDS.update({
    "crystal": ["0a4a78", "0c74b0", "0f9cdc", "18bcf6", "34d2ff", "7ce8ff"],
    "gold": ["7a3206", "b4520c", "e87414", "ff9430", "ffb868", "ffe0b0"],
    "dark": ["0e1016", "1a1d26", "282c38", "3a3f4e", "525868", "747b8c"],
    "steel": ["5c6170", "7c8292", "9ca2b0", "bcc1cc", "d8dbe4", "f2f4f8"],
    "burn": ["100e12", "1e1a1e", "302a2c", "463c3a", "5c4e48", "7a6a60"],
})
TAU = math.tau
Shape, spin_z = nx.Shape, nx.spin_z
ONE = Matrix.Identity(3)


def turn(axis, a):
    return Matrix.Rotation(a, 3, axis)


def slab(s, center, size, band, low, high, frame=ONE, cut=0.14):
    """Boîte chanfreinée."""
    c, h = Vector(center), [v / 2 for v in size]
    k = min(size) * cut
    pts = []
    for x in (-1, 1):
        for y in (-1, 1):
            for z in (-1, 1):
                for q in ((k, k, 0), (0, k, k), (k, 0, k)):
                    pts.append(c + frame @ Vector((x * (h[0] - q[0]), y * (h[1] - q[1]), z * (h[2] - q[2]))))
    s.hull(pts, band, lambda p: random.uniform(low, high))


def prism(s, z0, z1, r0, r1, n, band, low, high, at=(0, 0), start=0.0):
    """Tronc à n pans, axe Z."""
    s.hull([(at[0] + math.cos(start + i / n * TAU) * r, at[1] + math.sin(start + i / n * TAU) * r, z) for z, r in ((z0, r0), (z1, r1)) for i in range(n)],
           band, lambda p: random.uniform(low, high))


def cube():
    """Cube de combat : coins d'acier, croix de lumière, coins orange."""
    s = Shape()
    slab(s, (0, 0, 0), (1.36, 1.36, 1.36), "dark", 0.1, 0.35)
    for x in (-1, 1):
        for y in (-1, 1):
            for z in (-1, 1):
                slab(s, (x * 0.62, y * 0.62, z * 0.62), (0.62, 0.62, 0.62), "steel" if (x * y * z) > 0 else "dark", 0.3, 0.75)
                slab(s, (x * 0.88, y * 0.88, z * 0.88), (0.2, 0.2, 0.2), "gold", 0.35, 0.65)
    for axis in range(3):
        for q in (-1, 1):
            c = [0, 0, 0]
            c[axis] = q * 0.72
            size = [0.56, 0.56, 0.56]
            size[axis] = 0.3
            slab(s, c, size, "dark", 0.0, 0.2)
            c[axis] = q * 0.84
            size = [0.38, 0.38, 0.38]
            size[axis] = 0.14
            slab(s, c, size, "crystal", 0.7, 0.98)
    s.bounds((1, 1, 1))
    return s


def plate():
    """Plaque de blindage effilée, nez vers -Z : capot clair, liseré orange, lampe, dessous sombre."""
    s = Shape()
    body = [(x * w, y, z) for z, w in ((1, 0.3), (0.3, 0.42), (-0.55, 0.36), (-1, 0.14)) for x in (-1, 1) for y in (-0.16, 0.02)]
    s.hull(body, "dark", lambda p: random.uniform(0.1, 0.45))
    s.hull([(x * w, y, z) for z, w, y in ((0.92, 0.24, 0.12), (0.3, 0.32, 0.2), (-0.1, 0.32, 0.2), (0.92, 0.28, 0), (-0.1, 0.38, 0)) for x in (-1, 1)], "steel", lambda p: random.uniform(0.4, 0.85))
    s.hull([(x * w, y, z) for z, w, y in ((-0.14, 0.31, 0.19), (-0.5, 0.28, 0.17), (-0.14, 0.39, 0), (-0.55, 0.36, 0)) for x in (-1, 1)], "gold", lambda p: random.uniform(0.35, 0.65))
    s.hull([(x * w, y, z) for z, w, y in ((-0.54, 0.27, 0.16), (-0.94, 0.1, 0.06), (-0.58, 0.35, 0), (-0.99, 0.13, 0)) for x in (-1, 1)], "steel", lambda p: random.uniform(0.5, 0.9))
    slab(s, (0, 0.2, 0.05), (0.2, 0.08, 0.44), "crystal", 0.75, 0.98)
    slab(s, (0, 0.21, 0.62), (0.26, 0.08, 0.16), "dark", 0.1, 0.4)
    s.bounds((0.42, 0.24, 1))
    return s


def missile():
    """Missile, ogive orange vers -Z."""
    s = Shape()
    prism(s, -0.45, 0.62, 0.2, 0.2, 8, "dark", 0.15, 0.5)
    prism(s, -0.62, -0.42, 0.18, 0.24, 8, "steel", 0.4, 0.8)
    prism(s, -1, -0.6, 0.02, 0.19, 8, "gold", 0.35, 0.7)
    prism(s, 0.0, 0.14, 0.225, 0.225, 8, "crystal", 0.7, 0.95)
    prism(s, 0.6, 0.8, 0.24, 0.16, 8, "steel", 0.2, 0.5)
    prism(s, 0.78, 0.86, 0.12, 0.12, 8, "crystal", 0.8, 0.98)
    for i in range(4):
        f = spin_z(i / 4 * TAU + TAU / 8)
        s.hull([f @ Vector(p) for p in ((0.16, -0.03, 0.2), (0.16, 0.03, 0.2), (0.52, -0.03, 0.66), (0.52, 0.03, 0.66), (0.52, -0.03, 0.96), (0.52, 0.03, 0.96), (0.16, -0.03, 0.74), (0.16, 0.03, 0.74))],
               "gold" if i % 2 else "steel", lambda p: random.uniform(0.35, 0.65))
    s.bounds((0.4, 0.4, 1))
    return s


def disc():
    """Disque d'énergie à gradins, à plat (plan XZ)."""
    s = Shape()

    def ring(r0, r1, y, band, low, high, n=20):
        s.hull([(math.cos(i / n * TAU) * r, h, math.sin(i / n * TAU) * r) for i in range(n) for r, h in ((r0, -y), (r1, 0), (r0, y))], band, lambda p: random.uniform(low, high))

    ring(0.9, 1.0, 0.08, "crystal", 0.35, 0.55)
    ring(0.68, 0.74, 0.12, "crystal", 0.6, 0.75)
    ring(0.4, 0.46, 0.16, "crystal", 0.2, 0.4)
    ring(0.24, 0.28, 0.2, "crystal", 0.9, 0.99, 8)
    s.bounds((1, 0.2, 1))
    return s


def launcher():
    """Lanceur annulaire à plat (plan XZ) : segments d'acier, rail de lumière, six mors orange."""
    s = Shape()
    n = 12
    for i in range(n):
        a, b = (i + 0.06) / n * TAU, (i + 0.94) / n * TAU
        s.hull([(math.cos(q) * r, y, math.sin(q) * r) for q in (a, (a + b) / 2, b) for r, y in ((0.7, -0.09), (0.7, 0.09), (0.76, 0.15), (0.94, 0.15), (0.97, 0.08), (0.97, -0.08), (0.94, -0.15), (0.76, -0.15))],
               "dark", lambda p: random.uniform(0.15, 0.55))
        s.hull([(math.cos(q) * r, y, math.sin(q) * r) for q in (a, b) for r in (0.66, 0.74) for y in (-0.04, 0.04)], "crystal", lambda p: random.uniform(0.7, 0.98))
    for i in range(6):
        f = turn("Y", i / 6 * TAU)
        slab(s, f @ Vector((0.84, 0, 0)), (0.34, 0.42, 0.24), "gold", 0.3, 0.6, f)
        slab(s, f @ Vector((1.0, 0, 0)), (0.06, 0.2, 0.12), "crystal", 0.8, 0.98, f)
        slab(s, f @ Vector((0.84, 0.21, 0)), (0.16, 0.06, 0.12), "steel", 0.5, 0.8, f)
    s.bounds((1.03, 0.24, 1.03))
    return s


def barrel():
    """Canon : culasse à l'arrière (+Z), trois bobines, deux rails, bouche vers -Z."""
    s = Shape()
    prism(s, 0.5, 1.0, 0.46, 0.34, 8, "dark", 0.15, 0.5, start=TAU / 16)
    prism(s, 0.42, 0.56, 0.54, 0.54, 8, "gold", 0.35, 0.65, start=TAU / 16)
    prism(s, 0.98, 1.02, 0.2, 0.2, 8, "crystal", 0.8, 0.98)
    prism(s, -0.9, 0.5, 0.17, 0.17, 8, "crystal", 0.6, 0.95)
    for i, z in enumerate((0.22, -0.12, -0.46)):
        prism(s, z - 0.08, z + 0.08, 0.42 - 0.03 * i, 0.42 - 0.03 * i, 8, "steel" if i % 2 else "dark", 0.35, 0.7, start=TAU / 16)
        prism(s, z - 0.11, z + 0.11, 0.3, 0.3, 8, "crystal", 0.5, 0.8, start=TAU / 16)
    for q in (-1, 1):
        s.hull([(x, q * y, z) for z, w, y0, y1 in ((0.5, 0.2, 0.34, 0.5), (-0.7, 0.17, 0.26, 0.46), (-1, 0.12, 0.22, 0.32)) for x in (-w, w) for y in (y0, y1)], "steel", lambda p: random.uniform(0.35, 0.8))
        slab(s, (0, q * 0.47, -0.42), (0.18, 0.1, 0.5), "gold", 0.35, 0.6)
        slab(s, (q * 0.42, 0, 0.0), (0.12, 0.2, 0.8), "dark", 0.2, 0.5)
    s.bounds((0.55, 0.55, 1))
    return s


def hexcell():
    """Alvéole de bouclier (plan XZ, dehors = +Y) : cadre d'acier, vitre cyan à facettes."""
    s = Shape()
    for i in range(6):
        a, b = i / 6 * TAU, (i + 1) / 6 * TAU
        s.hull([(math.cos(q) * r, y, math.sin(q) * r) for q in (a, b) for r, y in ((0.82, -0.08), (1.0, -0.08), (0.96, 0.1), (0.84, 0.1))], "steel" if i % 2 else "dark", lambda p: random.uniform(0.35, 0.7))
        tri = [Vector((0, 0.09, 0)), Vector((math.cos(b) * 0.84, 0.03, math.sin(b) * 0.84)), Vector((math.cos(a) * 0.84, 0.03, math.sin(a) * 0.84))]
        s.face(tri, "crystal", 0.35 + 0.1 * (i % 3), 0.5 + 0.12 * (i % 4))
        s.face([Vector((p.x, -0.05, p.z)) for p in tri[::-1]], "crystal", 0.3, 0.3)
    s.bounds((1, 0.1, 1))
    return s


def cells(level=2):
    """Arêtes d'une sphère alvéolée : dual de l'icosphère (42 cellules)."""
    mesh = bmesh.new()
    bmesh.ops.create_icosphere(mesh, subdivisions=level, radius=1)
    out = [tuple(f.calc_center_median().normalized() for f in e.link_faces) for e in mesh.edges]
    mesh.free()
    return out


def net():
    """Sphère alvéolée, arêtes lumineuses."""
    s = Shape()
    for a, b in cells():
        nx.strut(s, a, b, 0.02)
    s.bounds((1.03, 1.03, 1.03))
    return s


def domenet():
    """Moitié haute, avec son cercle au sol."""
    s = Shape()
    for a, b in cells():
        if max(a.y, b.y) <= 0.01:
            continue
        if a.y < 0 or b.y < 0:  # arête coupée au ras du sol
            lo, hi = (a, b) if a.y < b.y else (b, a)
            a, b = hi, hi.lerp(lo, hi.y / (hi.y - lo.y))
        nx.strut(s, a, b, 0.02)
    n = 40
    for i in range(n):
        nx.strut(s, (math.cos(i / n * TAU), 0.012, math.sin(i / n * TAU)), (math.cos((i + 1) / n * TAU), 0.012, math.sin((i + 1) / n * TAU)), 0.02)
    s.bounds((1.03, 0, 1.03))
    return s


def flat(s, r0, r1, a0, a1, n, y=0.02):
    for i in range(n):
        a, b = a0 + (a1 - a0) * i / n, a0 + (a1 - a0) * (i + 1) / n
        s.hull([(math.cos(q) * r, h, math.sin(q) * r) for q in (a, b) for r in (r0, r1) for h in (-y, y)], "crystal", lambda p: 0.6)


def reticle():
    """Mire au sol (plan XZ), part cyan : cercles, graduations, croix."""
    s = Shape()
    flat(s, 0.8, 0.84, 0, TAU, 36)
    flat(s, 0.5, 0.525, 0, TAU, 28)
    flat(s, 0.03, 0.075, 0, TAU, 8)
    for i in range(24):
        a = i / 24 * TAU
        flat(s, 0.7 if i % 2 else 0.64, 0.78, a - 0.012, a + 0.012, 1)
    for i in range(4):
        a = i / 4 * TAU
        s.box((math.cos(a) * 0.72, 0, math.sin(a) * 0.72), (0.5, 0.04, 0.022), turn("Y", -a), "crystal", 0.6, 0.6)
    s.bounds((1, 0.02, 1))
    return s


def marks():
    """Mire au sol, part orange : arcs brisés, quatre barres en X, crochets du centre."""
    s = Shape()
    for i in range(4):
        a = i / 4 * TAU
        flat(s, 0.92, 0.975, a - 0.42, a + 0.42, 6)
        flat(s, 0.3, 0.335, a + 0.25, a + 1.3, 5)
        b = a + TAU / 8
        s.box((math.cos(b) * 0.86, 0, math.sin(b) * 0.86), (0.28, 0.05, 0.05), turn("Y", -b), "gold", 0.6, 0.6)
        s.box((math.cos(b) * 0.42, 0, math.sin(b) * 0.42), (0.1, 0.05, 0.04), turn("Y", -b), "gold", 0.6, 0.6)
    s.bounds((1, 0.025, 1))
    return s


def chunk():
    """Morceau de blindage arraché, veine de lumière."""
    s = Shape()
    pts = [Vector((random.uniform(-1, 1) * 0.9, random.uniform(-1, 1) * 0.5, random.uniform(-1, 1) * 0.8)) for _ in range(14)]
    s.hull(pts, "dark", lambda p: random.uniform(0.15, 0.6))
    s.hull([p * 0.8 + Vector((0.1, 0.22, 0)) for p in pts[:9]], "steel", lambda p: random.uniform(0.3, 0.7))
    s.hull([(x, y, z) for x in (-0.5, 0.5) for y in (0.28, 0.5) for z in (-0.06, 0.08)], "crystal", lambda p: 0.9)
    s.bounds((0.9, 0.6, 0.9))
    return s


def core():
    """Noyau de réacteur fendu : quatre coques d'acier autour d'une bille de lumière."""
    s = Shape()
    for tri in nx.ico(1)[0]:
        s.face([p * 0.56 for p in tri], "crystal", random.uniform(0.75, 0.98), 0.9)
    for i in range(6):
        for y in (-1, 1):
            a = (i + 0.5 * (y > 0)) / 6 * TAU
            pts = []
            for da, h in ((-0.4, 0.12), (0.4, 0.12), (-0.34, 0.62), (0.34, 0.62), (0, 0.92)):
                c = math.sqrt(max(0, 1 - h * h))
                d = Vector((math.cos(a + da) * c, y * h, math.sin(a + da) * c))
                pts += [d * 0.98, d * 0.72]
            s.hull(pts, ("steel", "dark", "gold")[i % 3], lambda p: random.uniform(0.3, 0.7))
    s.bounds((1, 1, 1))
    return s


def fire():
    """Boule de feu en blocs, langues dans tous les sens."""
    s = Shape()
    for tri in nx.ico(1)[0]:
        s.face([p * 0.5 for p in tri], "gold", 0.9)
    for i, d in enumerate(nx.sphere_points(20)):
        far = random.uniform(0.6, 1)
        s.crystal(d * 0.2, d * far, random.uniform(0.12, 0.2), band="gold", sides=4)
    s.bounds((1, 1, 1))
    return s


def sweep():
    """Croissant d'énergie en marches (plan XZ), épais au milieu."""
    s = Shape()
    n = 14
    for i in range(n):
        k0, k1 = i / n, (i + 1) / n
        w = 0.03 + 0.2 * math.sin(math.pi * (k0 + k1) / 2) ** 1.4
        a, b = -1.15 + 2.3 * k0, -1.15 + 2.3 * k1
        jag = 0.04 * (i % 2)
        s.hull([(math.sin(q) * r, y, -math.cos(q) * r) for q in (a, b) for r, y in ((1 - w - jag, 0), (1 - w * 0.4, w * 0.3), (1 - w * 0.4, -w * 0.3), (1 - jag, 0))], "crystal", lambda p: 0.8)
    s.bounds((1, 0.07, 1))
    return s


def bolt():
    """Éclair en zigzag le long de Z."""
    s = Shape()
    pts = [Vector((random.uniform(-0.2, 0.2), random.uniform(-0.2, 0.2), 1 - 2 * i / 8)) for i in range(9)]
    pts[0], pts[-1] = Vector((0, 0, 1)), Vector((0, 0, -1))
    for i in range(8):
        w = 0.05 if i % 3 else 0.075
        ring = [Vector((w, 0, 0)), Vector((-w * 0.6, w, 0)), Vector((-w * 0.6, -w, 0))]
        for k in range(3):
            j = (k + 1) % 3
            s.face([pts[i] + ring[k], pts[i] + ring[j], pts[i + 1] + ring[j], pts[i + 1] + ring[k]], "crystal", 0.8)
    s.bounds((0.24, 0.24, 1))
    return s


def crater():
    """Cratère : couronne de roche brûlée, fissures orange, liseré cyan (plan XZ)."""
    s = Shape()
    n = 22
    for i in range(n):
        a, b = (i + 0.05) / n * TAU, (i + 0.95) / n * TAU
        r0, r1, h = random.uniform(0.46, 0.56), random.uniform(0.86, 0.98), random.uniform(0.05, 0.13)
        s.hull([(math.cos(q) * r, y, math.sin(q) * r) for q in (a, b) for r, y in ((r0, 0), (r0 + 0.06, h * 0.5), (r1 - 0.12, h), (r1, 0))], "burn", lambda p: random.uniform(0.2, 0.7))
        s.hull([(math.cos(q) * r, y, math.sin(q) * r) for q in (a - 0.02, a + 0.005) for r in (r0 + 0.02, r1 - 0.08) for y in (0, h * 0.8)], "gold", lambda p: 0.45 + 0.4 * (1 - p.length))
    for i in range(30):
        a, b = i / 30 * TAU, (i + 0.8) / 30 * TAU
        s.hull([(math.cos(q) * r, y, math.sin(q) * r) for q in (a, b) for r in (0.98, 1.0) for y in (0, 0.03)], "crystal", lambda p: 0.7)
    s.bounds((1, 0.13, 1))
    return s


nx.GLOW.clear()
nx.GLOW.update({"Net", "DomeNet", "Reticle", "Marks", "Fire", "Sweep", "Bolt"})
nx.PIECES.clear()
nx.PIECES.update({
    "Cube": cube, "Plate": plate, "Missile": missile, "Disc": disc, "Launcher": launcher, "Barrel": barrel, "Hex": hexcell, "Net": net, "DomeNet": domenet,
    "Reticle": reticle, "Marks": marks, "Chunk": chunk, "Core": core, "Fire": fire, "Sweep": sweep, "Bolt": bolt, "Crater": crater,
})
nx.NAMES = ("AegisAttacks", "aegis_attacks")
os.makedirs(nx.OUT, exist_ok=True)
nx.main()
