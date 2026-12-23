"""Aides communes aux monstres du Volcan et des Îles célestes, en complément de desert_kit et mesh_kit.

- Plates : pavage de Voronoï, pour des plaques de roche en relief séparées par des fissures ;
- flame : flamme en voxels (cœur lumineux, bords peints) ; toes, eye : détails répétés ; run : animations et fin communes.
"""

import math
import random

import desert_kit as dk
import mesh_kit as mk
import numpy as np
import voxel_kit as vk
from desert_kit import cell, noise


class Plates:
    """Graines de Voronoï ; gap(p) = écart entre les deux graines les plus proches (0 = sur une fissure)."""

    def __init__(self, seeds, squash=(1, 1, 1)):
        self.s, self.k = np.array(seeds, float), np.array(squash, float)

    def gap(self, X, Y, Z):
        d = np.stack([np.sqrt(((X - a) * self.k[0]) ** 2 + ((Y - b) * self.k[1]) ** 2 + ((Z - c) * self.k[2]) ** 2) for a, b, c in self.s])
        d.sort(axis=0)
        return d[1] - d[0]

    def at(self, x, y, z):
        d = np.sqrt((((self.s - (x, y, z)) * self.k) ** 2).sum(1))
        i = int(d.argmin())
        q = np.partition(d, 1)
        return float(q[1] - q[0]), i


def shell(cx, cy, cz, rx, ry, rz, n, seed=1, low=-0.3):
    """n graines réparties sur un ellipsoïde (spirale de Fibonacci), au-dessus de la hauteur relative low."""
    rnd, out = random.Random(seed), []
    for i in range(n):
        z = 1 - (1 - low) * (i + 0.5) / n
        r, a = math.sqrt(max(0, 1 - z * z)), math.pi * (1 + 5**0.5) * i + rnd.uniform(-0.2, 0.2)
        out.append((cx + rx * r * math.cos(a), cy + ry * r * math.sin(a), cz + rz * z))
    return out


def seeds(lo, hi, n, seed=1):
    """n graines au hasard dans une boîte."""
    rnd = random.Random(seed)
    return [tuple(rnd.uniform(a, b) for a, b in zip(lo, hi)) for _ in range(n)]


class Path:
    """Tube de voxels le long d'une courbe (cou, queue, corps de dragon) ; at(p) = (avancement 0..1, écart à l'axe)."""

    def __init__(self, pts, radii, sub=4, e=2.6):
        self.P = np.array([tuple(p) for p in mk.spline(pts, sub)])
        self.R = np.interp(np.linspace(0, 1, len(self.P)), np.linspace(0, 1, len(radii)), radii)
        self.e = e

    def fill(self, X, Y, Z):
        m = np.zeros(X.shape, bool)
        for i in range(len(self.P) - 1):
            m |= dk.capsule(self.P[i], self.P[i + 1], self.R[i], self.R[i + 1], self.e)(X, Y, Z)
        return m

    def at(self, x, y, z):
        q = np.array((x, y, z))
        d = ((self.P - q) ** 2).sum(1)
        i = int(d.argmin())
        j = min(max(i, 1), len(self.P) - 2)
        t = self.P[j + 1] - self.P[j - 1]
        L = float(t @ t)
        f = float((q - self.P[i]) @ t) / L
        return (i + 2 * f) / (len(self.P) - 1), q - self.P[i]

    def box(self, c):
        r = self.R[:, None] + c * 2
        return tuple((self.P - r).min(0)), tuple((self.P + r).max(0))

    def vox(self, name, grp, c, color, **kw):
        lo, hi = self.box(c)
        dk.vox(name, grp, c, lo, hi, self.fill, color, **kw)


def plated(plates, shape, inner, crack):
    """Volume : plaques (shape) creusées le long des fissures jusqu'à inner."""
    return lambda X, Y, Z: inner(X, Y, Z) | (shape(X, Y, Z) & (plates.gap(X, Y, Z) > crack))


def flame(name, grp, c, at, w, d, h, seed=1, lean=(0, 0), cols=("f_yel", "f_org", "red", "dark"), power=1.7, tongues=3):
    """Flamme : plusieurs langues en escalier ; couleurs du cœur (bas) vers les pointes. at = centre de la base."""
    rnd = random.Random(seed)
    T = []
    for i in range(tongues):
        a = i / tongues * math.tau + rnd.uniform(-0.5, 0.5)
        r = 0 if i == 0 else rnd.uniform(0.35, 0.6)
        T.append((math.cos(a) * r * w / 2, math.sin(a) * r * d / 2, 1 if i == 0 else rnd.uniform(0.5, 0.82), 1 if i == 0 else rnd.uniform(0.45, 0.7)))

    def fill(X, Y, Z):
        t = (Z - at[2]) / h
        m = np.zeros(X.shape, bool)
        for ox, oy, th, s in T:
            u = np.clip(t / th, 0, 1)
            k = np.where(u < 0.2, 0.85 + 0.75 * u, 1 - ((u - 0.2) / 0.8) ** power) * s
            x0, y0 = at[0] + ox + lean[0] * t, at[1] + oy + lean[1] * t
            m |= (t >= 0) & (t < th) & (np.abs(X - x0) < np.maximum(w / 2 * k, c * 0.9)) & (np.abs(Y - y0) < np.maximum(d / 2 * k, c * 0.9))
        return m

    def color(x, y, z, n):
        t = (z - at[2]) / h
        e = math.hypot((x - at[0] - lean[0] * t) / (w / 2), (y - at[1] - lean[1] * t) / (d / 2)) * 0.28
        v = t + e + (cell(c, x, y, z) - 0.5) * 0.3
        return cols[0] if v < 0.42 else cols[1] if v < 0.72 else cols[2] if v < 1.02 else cols[3]

    pad = c * 2
    lo = (at[0] - w * 0.8 + min(0, lean[0]) - pad, at[1] - d * 0.8 + min(0, lean[1]) - pad, at[2])
    hi = (at[0] + w * 0.8 + max(0, lean[0]) + pad, at[1] + d * 0.8 + max(0, lean[1]) + pad, at[2] + h + pad)
    dk.vox(name, grp, c, lo, hi, fill, color)


def toes(name, grp, x, y, n, size, gap, col, col_top=None, ch=None, glow=None, z=None):
    """n orteils ou griffes devant un pied, centrés en x ; size = (largeur, longueur, hauteur)."""
    for i in range(n):
        mk.cbox(f"{name}{i}", (x + (i - (n - 1) / 2) * gap, y, z if z is not None else size[2] / 2), size, col, grp, ch=ch, col_top=col_top, glow=glow, taper=(0.8, 0.8))


def rock(name, grp, p, s, col, seed=0, col_top=None, sym=False):
    """Bloc de roche irrégulier (enveloppe d'une boîte aux coins déplacés)."""
    r = random.Random(f"{name}{seed}")
    pts = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                q = [sx * s[0] / 2, sy * s[1] / 2, sz * s[2] / 2]
                for i in range(3):
                    v = list(q)
                    v[i] *= r.uniform(0.62, 0.8)
                    pts.append(tuple(p[j] + v[j] * r.uniform(0.94, 1.04) for j in range(3)))
    mk.hull(name, pts, col, grp, col_top=col_top, sym=sym)


def run(out, file, render, anim, head, legs=None, tails=(), sway=(), spin=(), glow=None, fx=None, amp=24, wings=(), float_=False):
    """Sol, animations d'aperçu (Move, Idle, Hook, Attack) et fin commune des scripts."""
    vk.ground()
    fxg = vk.fx_burst("FX_Burst", (0, -2.0, 1.4), 20, 0.12, fx, radius=1.0, spread_z=0.6, seed=2) if fx else None
    if legs:
        dk.anim_walk(legs, amp=amp)
    if head:
        dk.anim_sway(head, "Idle", 10)
    for i, g in enumerate(tails):
        dk.anim_sway(g, "Idle", 9, turns=2, phase=i * 0.15)
        dk.anim_sway(g, "Move", 8, turns=2, phase=i * 0.15)
    for g, a, axis, turns in sway:
        dk.anim_sway(g, "Idle", a, axis=axis, turns=turns)
        dk.anim_sway(g, "Move", a * 1.3, axis=axis, turns=turns)
    for g, a in wings:
        for seg, turns in (("Move", 4), ("Idle", 2), ("Hook", 6)):
            dk.anim_sway(g, seg, a, axis=1, turns=turns)
    for g in spin:
        dk.anim_spin(g)
    dk.anim_hook(head)
    dk.anim_attack(head, fx=fxg, glow=glow)
    mk.done(out, file, render, anim)


__all__ = ["noise"]
