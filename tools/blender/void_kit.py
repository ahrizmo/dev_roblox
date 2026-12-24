"""Aides communes aux monstres de la Dimension mystérieuse (build_<monstre>.py), en complément de desert_kit.

- layers : volume en voxels empilé par étages chanfreinés ; spine : corps de serpent en voxels, découpé en articulations ;
- along : volume à pans peint, le long de l'axe avant-arrière ; limb : membre à pans peint ; seg : bloc orienté ;
- disc : anneau ou disque en pixels ; motes : débris qui flottent ; bolt : éclair en escalier ;
- animations d'aperçu des monstres qui flottent. Coordonnées en pixels de la planche agrandie 2 fois.
"""

import math
import random

import desert_kit as dk
import mesh_kit as mk
import numpy as np
import voxel_kit as vk
from mathutils import Vector
from voxel_kit import k


def tones(name, *stops):
    """Couleur tirée case par case : stops = (part cumulée, clé)."""
    return lambda c, *q: dk.pick(dk.cell(c, *q), *stops)


# =================================================================== VOXELS
def layers(rows, cut=14):
    """rows = [(z0, z1, demi-largeur, y0, y1)] : étages aux coins coupés."""

    def f(X, Y, Z):
        m = np.zeros(X.shape, bool)
        for z0, z1, hw, y0, y1 in rows:
            ax, ay = np.abs(X) - hw, np.abs(Y - (y0 + y1) / 2) - (y1 - y0) / 2
            m |= (Z > z0) & (Z < z1) & (ax < 0) & (ay < 0) & (ax + ay < -cut)
        return m

    return f


def path(points, radii, sub=6):
    """Courbe échantillonnée : (positions, rayons, part 0..1 de la longueur)."""
    P = mk.spline(points, sub)
    n = len(P)
    R = [np.interp(i / (n - 1) * (len(radii) - 1), range(len(radii)), radii) for i in range(n)]
    L = [0.0]
    for a, b in zip(P, P[1:]):
        L.append(L[-1] + (b - a).length)
    return np.array([tuple(p) for p in P]), np.array(R), np.array(L) / L[-1]


def spine(name, points, radii, groups, color, c, e=3.0, flat=1.0):
    """Corps en voxels le long d'une courbe ; groups = [(articulation, fin 0..1)] ; color(x, y, z, n, t, haut) -> couleur.
    Chaque voxel appartient à une seule articulation : aucune face superposée."""
    P, R, T = path(points, radii)

    def near(X, Y, Z):
        best, at = np.full(np.shape(X), 9e9), np.zeros(np.shape(X))
        for (x, y, z), r, t in zip(P, R, T):
            d = (np.abs((X - x) / flat) ** e + np.abs(Y - y) ** e + np.abs(Z - z) ** e) ** (1 / e) / r
            hit = d < best
            best, at = np.where(hit, d, best), np.where(hit, t, at)
        return best, at

    start = -1.0
    for grp, end in groups:
        ok = (T > start - 0.08) & (T <= end + 0.08)
        m = R[ok].max() * max(1, flat) + c
        lo, hi = P[ok].min(0) - m, P[ok].max(0) + m

        def fill(X, Y, Z, start=start, end=end):
            d, t = near(X, Y, Z)
            return (d < 1) & (t > start) & (t <= end)

        def paint(x, y, z, n):
            _, t = near(np.array(x), np.array(y), np.array(z))
            i = int(np.abs(T - float(t)).argmin())
            return color(x, y, z, n, float(t), z - P[i][2])

        dk.vox(f"{name}_{grp}", grp + "_Grp", c, lo, hi, fill, paint)
        start = end


def ring_color(center, stops):
    """Couleur selon la distance au centre d'une face (orbes) : stops = (rayon, clé)."""
    c = Vector(center)

    def f(x, y, z, n):
        d = Vector((x, y, z)) - c
        r = (d - Vector(n) * d.dot(Vector(n))).length
        for limit, key in stops[:-1]:
            if r < limit:
                return key
        return stops[-1][1]

    return f


# =================================================================== PANS PEINTS
def along(name, grp, rings, color, px=10, caps=(True, True), jitter=0.03):
    """rings = [(y, [(x, z)] sens inverse des aiguilles vu de face)] de l'arrière vers l'avant ; color(x, y, z) -> couleur."""
    dk.prism(name, grp, [(-y, r) for y, r in rings], lambda x, z, d, n: color(x, -d, z), caps=caps, px=px, xf=lambda p: (p[0], -p[2], p[1]), jitter=jitter)


def limb(name, grp, pts, size, color, sides=6, px=10, sub=1, e=2.6):
    dk.pipe(name, grp, pts, size, lambda s, a, p, n: color(p.x, p.y, p.z), sides=sides, px=px, sub=sub, e=e)


def angles(a, b):
    return tuple(math.degrees(v) for v in (Vector(b) - Vector(a)).to_track_quat("Z", "Y").to_euler())


def seg(name, a, b, w, col, grp, col_top=None, taper=(1, 1), over=0.0, ch=3, deep=None, glow=None):
    """Bloc orienté de a vers b, dépassant de `over` à chaque bout."""
    a, b = Vector(a), Vector(b)
    mk.cbox(name, tuple((a + b) / 2), (w, deep or w, (b - a).length + 2 * over), col, grp, rot=angles(a, b), ch=ch, col_top=col_top, taper=taper, glow=glow)


# =================================================================== DÉCOR FLOTTANT
def disc(name, grp, center, r0, r1, c, color, thick=16, ragged=0.0, seed=1):
    """Anneau de face : color(rayon, angle, colonne, rangée) -> couleur, (couleur, épaisseur) ou None."""
    n = math.ceil(r1 / c) + 1
    cells = {}
    for i in range(-n, n):
        for j in range(-n, n):
            x, z = (i + 0.5) * c, (j + 0.5) * c
            r, a = math.hypot(x, z), math.atan2(z, x)
            if r0 <= r < r1 - ragged * dk.noise(i, j, seed):
                v = color(r, a, i, j)
                if v is not None:
                    cells[(i + n, j + n)] = v if isinstance(v, tuple) else (v, thick)
    dk.slab_cells(name, grp, cells, 2 * n, 2 * n, (center, (1, 0, 0), (0, 0, 1), (0, -1, 0)), c)


def motes(name, grp, spots, cols, seed=3, spin=True):
    """Cubes flottants : spots = [(x, y, z, taille)] ; une clé lumineuse donne un cube Neon."""
    rnd = random.Random(seed)
    for i, (x, y, z, s) in enumerate(spots):
        c = cols[i % len(cols)]
        rot = tuple(rnd.uniform(-35, 35) for _ in range(3)) if spin else (0, 0, 0)
        mk.cbox(f"{name}{i}", (x, y, z), (s, s, s), c, grp, rot=rot, ch=0 if s < 13 else s * 0.12, glow=c if c in mk.S["glow"] else None)


def halo_spots(n, r0, r1, z0, z1, s0, s1, cy=0.0, seed=5, flat=1.0):
    rnd, out = random.Random(seed), []
    for i in range(n):
        a = (i + rnd.uniform(0.1, 0.9)) / n * math.tau
        r = rnd.uniform(r0, r1)
        out.append((math.cos(a) * r, cy + math.sin(a) * r * flat, rnd.uniform(z0, z1), rnd.uniform(s0, s1)))
    return out


def bolt(name, grp, pts, w, glow):
    """Éclair en escalier : petits blocs droits le long d'une ligne brisée."""
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        a, b = Vector(a), Vector(b)
        lo, hi = [min(a[q], b[q]) for q in range(3)], [max(a[q], b[q]) for q in range(3)]
        mk.cbox(f"{name}{i}", tuple((x + y) / 2 for x, y in zip(lo, hi)), tuple(y - x + w for x, y in zip(lo, hi)), glow, grp, ch=0, glow=glow)


# =================================================================== ANIMATIONS D'APERÇU
def anim_hover(amp=0.12, lean=7):
    """Flotte au repos ; se penche et ondule en avançant."""
    root = vk.S["root"]
    for f in range(0, 48, 4):
        f = min(f, 47)
        s = math.sin(math.tau * f / 47)
        k(root, "Idle", f, loc=(0, 0, amp * s))
        k(root, "Move", f, loc=(0, 0, amp * (1 + math.sin(math.tau * 2 * f / 47))), rot=(lean * min(1, f / 8, (47 - f) / 8), 0, 2 * s))


def anim_roll(grp, segs=("Move", "Idle"), turns=1):
    """Tourne face au spectateur (halo, faille)."""
    dk.anim_spin(grp, segs, turns, axis=1)
