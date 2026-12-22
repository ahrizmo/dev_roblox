"""Aides communes aux monstres du Désert (build_<monstre>.py), en complément de mesh_kit et voxel_kit.

- prism : volume lisse à pans, peint en pixels ; vox : volume en voxels défini par des formes (ell, box, poly_x...) ;
- art : petit dessin en caractères lu comme une texture ; slab : dessin extrudé en voxels (soleil, oreille, collerette) ;
- animations d'aperçu courantes (marche, repos, accroche, attaque) : seule l'image 1, pose de repos, est exportée.
Coordonnées en pixels de la planche agrandie 2 fois. X = gauche du monstre, -Y = devant, Z = haut.
"""

import math
import random

import mesh_kit as mk
import numpy as np
import voxel_kit as vk
from mathutils import Vector
from voxel_kit import k, km


def noise(*q):
    """Tirage stable 0..1 pour une case (les coordonnées sont arrondies à l'entier)."""
    h = 2166136261
    for v in q:
        h = ((h ^ (int(round(float(v))) & 0xFFFFFFFF)) * 16777619) & 0xFFFFFFFF
        h ^= h >> 13
    h = (h * 0x5BD1E995) & 0xFFFFFFFF
    return ((h ^ (h >> 15)) & 0xFFFFFF) / 0xFFFFFF


def cell(c, *q):
    return noise(*(math.floor(v / c) for v in q))


def pick(r, *choices):
    """choices = (part cumulée, couleur)... ; la dernière couleur sert de repli."""
    for limit, c in choices[:-1]:
        if r < limit:
            return c
    return choices[-1][1] if isinstance(choices[-1], tuple) else choices[-1]


# =================================================================== VOLUMES À PANS
def rect(hw, y0, y1, ch=8, cx=0):
    return [(cx - hw + ch, y0), (cx + hw - ch, y0), (cx + hw, y0 + ch), (cx + hw, y1 - ch), (cx + hw - ch, y1), (cx - hw + ch, y1),
            (cx - hw, y1 - ch), (cx - hw, y0 + ch)]


def ngon(rx, ry, cy=0, n=12, e=2.4, cx=0):
    out = []
    for j in range(n):
        a = (j + 0.5) / n * math.tau
        c, s = math.cos(a), math.sin(a)
        f = (abs(c) ** e + abs(s) ** e) ** (-1 / e)
        out.append((cx + c * f * rx, cy + s * f * ry))
    return out


def prism(name, grp, rings, color, caps=(True, True), px=8, flip=False, xf=None, jitter=0.03):
    """rings = [(z, [points (x, y), sens inverse des aiguilles vu de dessus])] de bas en haut ; color(x, y, z, n) -> couleur.
    xf(point) : déformation finale (penché, courbé)."""
    if flip:
        rings = [(z, [(-x, y) for x, y in reversed(r)]) for z, r in rings]
    f = xf or (lambda p: p)
    m = len(rings[0][1])
    for j in range(m):
        q = (j + 1) % m
        rows = [((*r[j], z), (*r[q], z)) for z, r in rings]
        wide = max((Vector(b) - Vector(a)).length for a, b in rows)
        if wide < 0.01:
            continue
        nvs = [max(1, round((Vector(rows[i + 1][0]).lerp(Vector(rows[i + 1][1]), 0.5) - Vector(rows[i][0]).lerp(Vector(rows[i][1]), 0.5)).length / px))
               for i in range(len(rows) - 1)]
        d = Vector(rows[len(rows) // 2][1]) - Vector(rows[len(rows) // 2][0])
        nrm = Vector((d.y, -d.x, 0)).normalized()
        out = mk.panel(f"{name}_{j}", grp, rows, max(1, round(wide / px)), nvs, lambda u, v, p, nrm=nrm: color(p.x, p.y, p.z, nrm), jitter=jitter)
        if xf:
            bend(out, f)
    for on, (z, r), up in ((caps[0], rings[0], False), (caps[1], rings[-1], True)):
        if on:
            pts = [f((x, y, z)) for x, y in r]
            cx, cy = sum(p[0] for p in r) / m, sum(p[1] for p in r) / m
            c = color(cx, cy, z, Vector((0, 0, 1 if up else -1)))
            mk.add(f"{name}_cap{int(up)}", pts, [list(range(m)) if up else list(range(m))[::-1]], grp, cols=[[c] * m])[0]["open"] = True


def bend(objs, f):
    """Applique f (point en pixels -> point) aux sommets de pièces déjà posées."""
    u = mk.S["u"]
    for o in objs:
        gw = Vector(o.parent["world"])
        for v in o.data.vertices:
            v.co = Vector(f(tuple((v.co + gw) / u))) * u - gw


def since(names):
    """Pièces ajoutées depuis l'ensemble de noms `names`."""
    return [o for o in vk.mesh_objects() if o.name not in names]


def names():
    return {o.name for o in vk.mesh_objects()}


# =================================================================== VOLUMES EN VOXELS
def ell(cx, cy, cz, rx, ry, rz, e=2.0):
    return lambda X, Y, Z: np.abs((X - cx) / rx) ** e + np.abs((Y - cy) / ry) ** e + np.abs((Z - cz) / rz) ** e < 1


def box(x0, x1, y0, y1, z0, z1):
    return lambda X, Y, Z: (X > x0) & (X < x1) & (Y > y0) & (Y < y1) & (Z > z0) & (Z < z1)


def prof(points, hw, cx=0):
    """Silhouette de côté : points = [(z, y0, y1)] (interpolés) ; hw = demi-largeur, ou [(z, demi-largeur)]."""
    zs = [p[0] for p in points]

    def f(X, Y, Z):
        a, b = np.interp(Z, zs, [p[1] for p in points]), np.interp(Z, zs, [p[2] for p in points])
        w = hw if isinstance(hw, (int, float)) else np.interp(Z, [p[0] for p in hw], [p[1] for p in hw])
        return (Z >= zs[0]) & (Z <= zs[-1]) & (Y > a) & (Y < b) & (np.abs(X - cx) < w)

    return f


def capsule(a, b, ra, rb=None, e=2.0):
    """Segment a -> b, rayon ra -> rb ; e > 2 : section plus carrée."""
    a, b = np.array(a, float), np.array(b, float)
    d = b - a
    rb = ra if rb is None else rb

    def f(X, Y, Z):
        t = np.clip(((X - a[0]) * d[0] + (Y - a[1]) * d[1] + (Z - a[2]) * d[2]) / max(1e-9, d @ d), 0, 1)
        r = ra + (rb - ra) * t
        q = (np.abs(X - a[0] - t * d[0]) ** e + np.abs(Y - a[1] - t * d[1]) ** e + np.abs(Z - a[2] - t * d[2]) ** e) ** (1 / e)
        return q < r

    return f


def union(*fs):
    def f(X, Y, Z):
        m = fs[0](X, Y, Z)
        for g in fs[1:]:
            m = m | g(X, Y, Z)
        return m

    return f


def minus(a, *bs):
    return lambda X, Y, Z: a(X, Y, Z) & ~union(*bs)(X, Y, Z)


def mirror(f):
    return lambda X, Y, Z: f(np.abs(X), Y, Z)


def vox(name, grp, c, lo, hi, fill, color, **kw):
    """vgrid dont les bornes tombent sur des multiples de la taille de voxel (grilles voisines alignées)."""
    lo = [math.floor(v / c) * c for v in lo]
    hi = [math.ceil(v / c) * c for v in hi]
    return mk.vgrid(name, grp, c, lo, hi, fill, color, **kw)


def slab(name, grp, rows, key, frame, c, thick, back=None, side=None, sym=False):
    """Dessin extrudé : rows = lignes de caractères (haut -> bas), « . » = vide ; key = {signe: couleur ou (couleur, épaisseur)}.
    frame = (centre, axe u, axe v, normale), en pixels ; c = taille d'une case."""
    H, W = len(rows), max(len(r) for r in rows)
    cells = {}
    for j, r in enumerate(rows):
        for i, ch in enumerate(r):
            if ch != ".":
                v = key[ch]
                cells[(i, H - 1 - j)] = (v, thick) if not isinstance(v, tuple) or len(v) == 3 else v
    return slab_cells(name, grp, cells, W, H, frame, c, back, side, sym)


def slab_cells(name, grp, cells, W, H, frame, c, back=None, side=None, sym=False, xf=None):
    """cells = {(colonne, rangée depuis le bas): (couleur, épaisseur)} ; back = couleur ou dictionnaire {case: couleur} du dos ;
    xf(point) = déformation finale (collerette creuse)."""
    o, U, V, N = (Vector(x) for x in frame)
    U, V, N = U.normalized(), V.normalized(), N.normalized()
    verts, faces, cols, mats = [], [], [], []

    def quad(ps, colr, nrm):
        a, b, d = (Vector(p) for p in ps[:3])
        if (b - a).cross(d - a).dot(nrm) < 0:
            ps = ps[::-1]
        n = len(verts)
        verts.extend(tuple(p) for p in ps)
        faces.append([n, n + 1, n + 2, n + 3])
        glow = isinstance(colr, str) and colr in mk.S["glow"]
        cols.append(["ffffff" if glow else colr] * 4)
        mats.append(vk.mat(colr) if glow else mk._vcol())

    def P(i, j, w):
        return o + U * (i - W / 2) * c + V * (j - H / 2) * c + N * w

    for (i, j), (colr, th) in cells.items():
        h = th / 2
        glow = isinstance(colr, str) and colr in mk.S["glow"]
        tint = colr if glow else mk.shade(colr, 0.95 + 0.1 * noise(i, j, 5))
        quad([P(i, j, h), P(i + 1, j, h), P(i + 1, j + 1, h), P(i, j + 1, h)], tint, N)
        rear = back.get((i, j)) if isinstance(back, dict) else back
        quad([P(i, j, -h), P(i + 1, j, -h), P(i + 1, j + 1, -h), P(i, j + 1, -h)], rear or tint, -N)
        edge = mk.shade(side or (rear if glow and rear and rear not in mk.S["glow"] else colr), 0.85)
        for di, dj, a, b, nrm in ((1, 0, (1, 0), (1, 1), U), (-1, 0, (0, 0), (0, 1), -U), (0, 1, (0, 1), (1, 1), V), (0, -1, (0, 0), (1, 0), -V)):
            other = cells.get((i + di, j + dj))
            lo_ = other[1] / 2 if other else None
            spans = [(-h, h)] if lo_ is None else ([(lo_, h), (-h, -lo_)] if lo_ < h else [])
            for w0, w1 in spans:
                quad([P(i + a[0], j + a[1], w0), P(i + b[0], j + b[1], w0), P(i + b[0], j + b[1], w1), P(i + a[0], j + a[1], w1)], edge, nrm)
    out = mk.add(name, [xf(v) for v in verts] if xf else verts, faces, grp, cols=cols, mats=mats, sym=sym)
    for ob in out:
        ob["open"] = True
    return out


def pipe(name, grp, pts, size, color, sides=8, px=9, sub=3, caps=(True, True), up=(0, 0, 1), e=2.6, jitter=0.03):
    """Tuyau peint en pixels le long d'une courbe. size = [(demi-largeur, demi-hauteur)] par point ; color(s, a, p, n) ->
    couleur : s = distance depuis le début, a = angle (0 = côté, pi/2 = dessus), n = normale."""
    P = mk.spline(pts, sub)
    n = len(P)
    _, s0, _ = mk._frame(P[1] - P[0], up)
    rings, dist = [], [0.0]
    for i, p in enumerate(P):
        d = (P[min(i + 1, n - 1)] - P[max(i - 1, 0)]).normalized()
        s0 = (s0 - d * s0.dot(d)).normalized()
        t0 = s0.cross(d)
        f = i / (n - 1) * (len(size) - 1)
        q = min(int(f), len(size) - 2)
        w, h = (size[q][z] + (size[q + 1][z] - size[q][z]) * (f - q) for z in (0, 1))
        ring = []
        for j in range(sides):
            a = (j + 0.5) / sides * math.tau
            c, s = math.cos(a), math.sin(a)
            g = (abs(c) ** e + abs(s) ** e) ** (-1 / e)
            ring.append(p + s0 * c * g * w + t0 * s * g * h)
        rings.append(ring)
        if i:
            dist.append(dist[-1] + (p - P[i - 1]).length)
    for j in range(sides):
        q = (j + 1) % sides
        a = (j + 1) / sides * math.tau
        rows = [(r[j], r[q]) for r in rings]
        m = n // 2
        nrm = (rows[m][0] + rows[m][1]) / 2 - P[m]
        if (rows[m][1] - rows[m][0]).cross(rows[m + 1][0] - rows[m][0]).dot(nrm) < 0:
            rows = [(b, a_) for a_, b in rows]
        nvs = [max(1, round((P[i + 1] - P[i]).length / px)) for i in range(n - 1)]
        wide = max((b - a_).length for a_, b in rows)
        tot = sum(nvs)

        def col(u, v, p, a=a, nrm=nrm.normalized(), tot=tot):
            return color((v + 0.5) / tot * dist[-1], a, p, nrm)

        mk.panel(f"{name}_{j}", grp, rows, max(1, round(wide / px)), nvs, col, jitter=jitter)
    for on, r, d, s in ((caps[0], rings[0], P[0] - P[1], 0), (caps[1], rings[-1], P[-1] - P[-2], dist[-1])):
        if on:
            f = list(range(sides))
            if (r[1] - r[0]).cross(r[2] - r[0]).dot(d) < 0:
                f = f[::-1]
            c = color(s, 0, sum(r, Vector()) / sides, d.normalized())
            mk.add(f"{name}_cap{int(s > 0)}", [tuple(v) for v in r], [f], grp, cols=[[c] * sides])[0]["open"] = True
    return dist[-1]


GLYPHS = (("####", "#..#", "#.##", "#..."), ("#.##", "#..#", "####", "...#"), ("##..", ".#.#", ".###", ".#.."), ("####", "...#", ".###", ".#.."), ("#..#", "##.#", ".#.#", ".###"),
          (".##.", "#..#", "#.##", "#..."), ("#...", "####", "..#.", ".##."), ("###.", "#.#.", "#.##", "...#"))


def glyph(name, grp, p, U, V, N, c, colr, i, thick=2.5, under=None):
    """Hiéroglyphe inventé, posé sur une face de normale N ; under = couleur d'une plaque creusée derrière."""
    N = Vector(N).normalized()
    p = Vector(p)
    if under:
        q = [p + Vector(U).normalized() * x * c * 2.7 + Vector(V).normalized() * y * c * 2.7 + N * z for x in (-1, 1) for y in (-1, 1) for z in (-2, 0.8)]
        mk.hull(name + "U", [tuple(v) for v in q], under, grp)
    slab(name, grp, GLYPHS[i % len(GLYPHS)], {"#": colr}, (p + N * (thick / 2 + 0.6), U, V, N), c, thick)


def ribbon(name, grp, pts, c, w, h, cols, sub=6, crumbs=0, seed=1, ends=True):
    """Ruban de sable en voxels : blocs alignés sur une grille le long d'une courbe, plus fins aux bouts ; crumbs = grains autour."""
    P = mk.spline(pts, sub)
    done, rnd = set(), random.Random(seed)
    total = len(P) - 1
    for i in range(total):
        a, b = P[i], P[i + 1]
        n = max(1, math.ceil((b - a).length / (c * 0.8)))
        for q in range(n):
            t = (i + q / n) / total
            p = a.lerp(b, q / n)
            g = tuple(round(v / c) for v in p)
            if g in done:
                continue
            done.add(g)
            f = min(1, 0.35 + 4 * min(t, 1 - t)) if ends else 1
            mk.cbox(f"{name}{len(done)}", tuple(v * c for v in g), (w * f + c * 0.35, w * f + c * 0.35, h * f + c * 0.3), cols[len(done) * 7 % len(cols)], grp, ch=0)
    for i in range(crumbs):
        p = P[rnd.randrange(len(P))] + Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-0.6, 1))) * c * 3.4
        e = c * rnd.uniform(0.5, 0.95)
        mk.cbox(f"{name}C{i}", tuple(p), (e, e, e), cols[i % len(cols)], grp, ch=0)


def art(rows, key, x0, z1, c):
    """Texture : renvoie f(x, z) -> couleur ou None ; (x0, z1) = coin haut gauche, x vers la droite."""

    def f(x, z):
        i, j = math.floor((x - x0) / c), math.floor((z1 - z) / c)
        if 0 <= j < len(rows) and 0 <= i < len(rows[j]) and rows[j][i] != ".":
            return key[rows[j][i]]
        return None

    return f


def crystal(name, p, d, r, length, grp, glow=None, col=None, col_top=None):
    """Cristal à six pans terminé en pointe."""
    d, s, t = mk._frame(d)
    p = Vector(p)
    pts = []
    for j in range(6):
        a = j / 6 * math.tau
        o = s * math.cos(a) + t * math.sin(a)
        pts += [tuple(p + o * r * 0.7), tuple(p + d * length * 0.62 + o * r)]
    pts.append(tuple(p + d * length))
    mk.hull(name, pts, col or "ffffff", grp, col_top=col_top, glow=glow)


def decal(name, grp, a, b, z0, rows, key, c, start=0.0, out=1.6, sides=(1, -1), mirror=False, cz=None, drop=0.0):
    """Dessin en pixels (oeil...) posé sur un pan vertical allant de a = (x, y) à b (côté +X, a = bord intérieur) ; copié en miroir
    de l'autre côté. z0 = bas du dessin ; mirror = retourne aussi le dessin ; drop = coin extérieur plus bas ou plus haut."""
    a_, b_ = Vector((*a, 0)), Vector((*b, 0))
    U = (b_ - a_).normalized()
    N = Vector((U.y, -U.x, 0))
    H, W = len(rows), len(rows[0])
    cz = cz or c
    for sx in sides:

        def color(u, v, p, sx=sx):
            i = W - 1 - u if (mirror and sx < 0) else u
            ch = rows[H - 1 - v][i]
            return None if ch == "." else key[ch]

        o = a_ + U * start + N * out
        e = o + U * W * c
        L, R = ((o.x, o.y), (e.x, e.y)) if sx > 0 else ((-e.x, e.y), (-o.x, o.y))
        dl, dr = (0, drop) if sx > 0 else (drop, 0)
        mk.panel(f"{name}{sx}", grp, [((*L, z0 - dl), (*R, z0 - dr)), ((*L, z0 + H * cz - dl), (*R, z0 + H * cz - dr))], W, [H], color, jitter=0)


def spines(name, hit, grp, rays, col, length=20, width=8, col_tip=None):
    """Piquants posés sur une surface : rays = [(origine, direction)]."""
    for i, (o, d) in enumerate(rays):
        p, n = hit(o, d)
        if p is not None:
            q = n.to_track_quat("Z", "Y").to_euler()
            mk.cbox(f"{name}{i}", tuple(p + n * length * 0.4), (width, width, length), col, grp, rot=tuple(math.degrees(v) for v in q), ch=1.5,
                    col_top=col_tip or col)


# =================================================================== ANIMATIONS D'APERÇU
def anim_walk(legs, amp=24, bob=0.05, period=23.5):
    """legs = {groupe: phase 0..1}"""
    root = vk.S["root"]
    for f in range(0, 47, 2):
        for g, ph in legs.items():
            k(g, "Move", f, rot=(amp * math.sin(math.tau * (f / period + ph)), 0, 0))
        k(root, "Move", f, loc=(0, 0, bob * abs(math.sin(math.tau * f / period))))


def anim_sway(grp, seg, amp, axis=2, turns=1, phase=0.0):
    for f in range(0, 48, 4):
        f = min(f, 47)
        r = [0, 0, 0]
        r[axis] = amp * (math.sin(math.tau * (f / 47 * turns + phase)) - math.sin(math.tau * phase))
        k(grp, seg, f, rot=tuple(r))


def anim_spin(grp, segs=("Move", "Idle"), turns=1, axis=2):
    for seg in segs:
        for f in range(0, 48, 4):
            r = [0, 0, 0]
            r[axis] = min(f, 47) / 47 * 360 * turns
            k(grp, seg, min(f, 47), rot=tuple(r), interp="LINEAR")


def anim_hook(head=None, pull=0.8):
    """Se cabre et résiste, puis cède vers l'avant."""
    root = vk.S["root"]
    for f, y, p in ((0, 0, 0), (5, 0.2, -8), (12, 0.06, -11), (18, 0.18, -8), (26, -0.1, -10), (33, -pull, 8), (39, -pull, -4), (47, 0, 0)):
        k(root, "Hook", f, loc=(0, y, 0), rot=(p, 0, 0))
    if head:
        for f in range(4, 32, 4):
            k(head, "Hook", f, rot=(5, 0, 12 if (f // 4) % 2 else -12))


def anim_attack(head=None, back=0.2, lunge=0.8, dip=14, fx=None, glow=None):
    """Recul, coup vers l'avant, retour ; fx = groupe d'effets montré à l'impact."""
    root = vk.S["root"]
    for f, y, z, p in ((0, 0, 0, 0), (10, back, 0.03, -7), (17, -lunge, 0.1, 7), (24, -lunge * 0.85, 0, 2), (40, 0, 0, 0)):
        k(root, "Attack", f, loc=(0, y, z), rot=(p, 0, 0))
    if head:
        for f, a in ((0, 0), (10, -dip * 0.8), (17, dip), (26, dip * 0.4), (40, 0)):
            k(head, "Attack", f, rot=(a, 0, 0))
    if glow:
        s = mk.S["glow"][glow][1]
        for f, v in ((0, s), (12, s), (17, s * 3), (32, s)):
            km(glow, "Attack", f, v)
    if fx:
        vk.fx_pop(fx, "Attack", 17, 36, grow=2, rise=(0, -0.3, 0.4), spin=(0, 0, 50))


__all__ = ["random"]
