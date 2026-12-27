"""Pièces d'horlogerie communes (Chrono-Kraken) : repères de roue, arcs, engrenages, chiffres romains, aiguilles."""

import math

import mesh_kit as mk
import voxel_kit as vk
from mathutils import Vector

TAU = math.tau


def frame(o, n, up=(0, 0, 1)):
    """Repère de roue (centre, droite, haut, normale) ; vu de face, droite = droite de l'image."""
    n = Vector(n).normalized()
    v = Vector(up)
    v = (v - n * v.dot(n)).normalized()
    return Vector(o), v.cross(n), v, n


def at(F, r, a, w=0.0):
    o, u, v, n = F
    return o + (u * math.cos(a) + v * math.sin(a)) * r + n * w


def arc(name, grp, F, r0, r1, a0, a1, w0, w1, col, top=None, bevel=3.0, glow=None):
    """Bloc courbe chanfreiné entre deux rayons et deux angles (radians)."""
    pts = []
    m = 2 if a1 - a0 < 0.5 else 3
    for i in range(m):
        a = a0 + (a1 - a0) * i / (m - 1)
        for r, w in ((r0, w0), (r0, w1), (r1 - bevel, w0), (r1 - bevel, w1), (r1, w0 + bevel), (r1, w1 - bevel)):
            pts.append(tuple(at(F, r, a, w)))
    mk.hull(name, list(dict.fromkeys(pts)), col, grp, col_top=top, glow=glow)


def crown(name, grp, F, r0, r1, w0, w1, n, cols, gap=0.015, jut=0.0, start=0.0, bevel=3.0, top=None):
    """Anneau de blocs ; un bloc sur deux dépasse de `jut`."""
    for i in range(n):
        a = start + i / n * TAU
        q = jut * (i % 2)
        arc(f"{name}{i}", grp, F, r0, r1 + q, a + gap, a + TAU / n - gap, w0 - q * 0.5, w1 + q * 0.5, cols[i % len(cols)], top=top, bevel=bevel)


def hoop(name, grp, F, r, wr, wn, n, col, glow=None, w=0.0, a0=0.0, a1=TAU):
    """Cerceau à section carrée : demi-largeurs wr (rayon) et wn (épaisseur) ; ouvert si a1 - a0 < un tour."""
    full = a1 - a0 > TAU - 0.01
    m = n if full else n + 1
    v, f, c = [], [], []
    for i in range(m):
        a = a0 + (a1 - a0) * i / n
        for dr, dw in ((-wr, -wn), (wr, -wn), (wr, wn), (-wr, wn)):
            v.append(tuple(at(F, r + dr, a, w + dw)))
    for i in range(n):
        j = (i + 1) % m
        for q, lit in ((0, 0.8), (1, 1.0), (2, 1.15), (3, 0.75)):
            p = (q + 1) % 4
            f.append([i * 4 + q, i * 4 + p, j * 4 + p, j * 4 + q])
            c.append([mk.shade(col, lit)] * 4)
    if not full:
        f += [[3, 2, 1, 0], [n * 4 + q for q in range(4)]]
        c += [[mk.shade(col, 1)] * 4] * 2
    if mk.volume(v, f) < 0:
        f, c = [q[::-1] for q in f], [q[::-1] for q in c]
    mk.add(name, v, f, grp, **({"mats": [vk.mat(glow)] * len(f)} if glow else {"cols": c}))


def disc(name, grp, F, r, w0, w1, n, col, glow=None, top=None):
    mk.hull(name, [tuple(at(F, r, i / n * TAU, w)) for w in (w0, w1) for i in range(n)], col, grp, col_top=top, glow=glow)


def spoke(name, grp, F, r0, r1, a, w, d, col, off=0.0, taper=1.0, glow=None, top=None):
    """Barre rayonnante ; taper = largeur du bout."""
    o, u, v, n = F
    dr = u * math.cos(a) + v * math.sin(a)
    t = n.cross(dr)
    pts = [tuple(o + dr * r + t * x * w / 2 * s + n * (off + y * d / 2)) for r, s in ((r0, 1), (r1, taper)) for x in (-1, 1) for y in (-1, 1)]
    mk.hull(name, pts, col, grp, glow=glow, col_top=top)


def gear(name, grp, F, r, teeth, cols, thick=None, spokes=4, hub="gold_dk", core=None, w=0.0):
    """Engrenage : cerceau, dents carrées, rayons, moyeu (lumineux si core)."""
    t = thick or r * 0.17
    hoop(name + "R", grp, F, r * 0.78, r * 0.12, t, max(12, teeth), cols[0], w=w)
    for i in range(teeth):
        spoke(f"{name}T{i}", grp, F, r * 0.84, r * 1.05, i / teeth * TAU, r * 0.23, t * 1.7, cols[i % len(cols)], off=w, taper=0.8)
    for i in range(spokes):
        spoke(f"{name}S{i}", grp, F, 0, r * 0.74, (i + 0.5) / spokes * TAU, r * 0.1, t * 0.9, hub, off=w)
    if core:  # bille lumineuse, plus épaisse que les rayons
        mk.hull(name + "H", [tuple(at(F, r * q, i / 8 * TAU, w + e * r)) for q, e in ((0.36, 0.1), (0.36, -0.1), (0.2, 0.28), (0.2, -0.28)) for i in range(8)], "gold_lt", grp, glow=core)
    else:
        disc(name + "H", grp, F, r * 0.2, w - t * 1.3, w + t * 1.3, 8, "gold_lt")


ROMAN = ("XII", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI")


def numeral(name, grp, F, r, hour, h, d, col, off=0.0, glow=None, upright=False):
    """Chiffre romain debout sur son rayon (pied vers le centre), en barres."""
    text = ROMAN[hour % 12]
    a = math.pi / 2 - hour / 12 * TAU  # vu de face, un angle positif tourne à l'envers des aiguilles
    o, u, v, n = F
    c = at(F, r, a, off)
    up = v if upright else u * math.cos(a) + v * math.sin(a)
    rt = up.cross(n)
    W = {"I": 0.26, "V": 0.62, "X": 0.62}
    total = sum(W[q] for q in text) * h
    sq = min(1.0, h * 1.15 / total)
    x, k = -total * sq / 2, 0
    for ch in text:
        w = W[ch] * h * sq
        m = x + w / 2
        b = h * 0.13 * (0.75 + 0.25 * sq)
        bars = {"I": ((0, 0),), "V": ((-w * 0.36, 0), (w * 0.36, 0)), "X": ((-w * 0.36, w * 0.36), (w * 0.36, -w * 0.36))}[ch]
        for top, bot in bars:
            pts = [tuple(c + rt * (m + (top if s > 0 else bot) + e * b / 2) + up * s * h / 2 + n * q * d / 2) for s in (1, -1) for e in (1, -1) for q in (1, -1)]
            mk.hull(f"{name}_{k}", pts, col, grp, glow=glow)
            k += 1
        x += w


def hand(name, grp, F, a, length, w, d, col, off=0.0, tail=0.25, top=None):
    """Aiguille en losange allongé, contrepoids à l'arrière."""
    o, u, v, n = F
    dr = u * math.cos(a) + v * math.sin(a)
    t = n.cross(dr)
    base = o + n * off
    for nm, prof in (("A", ((0, 0.35), (0.62, 0.42), (0.78, 1.0), (1.0, 0.05))), ("B", ((-tail, 0.7), (0, 0.4)))):
        for i in range(len(prof) - 1):
            pts = [tuple(base + dr * q * length + t * s * w / 2 * k + n * e * d / 2) for q, k in prof[i : i + 2] for s in (1, -1) for e in (1, -1)]
            mk.hull(f"{name}{nm}{i}", pts, col, grp, col_top=top)
