"""Aides des monstres de la troisième vague (Glace, Ciel, Dimension) : écailles, mèches, cristaux, flocons, volutes.

Complète mesh_kit, desert_kit et world_kit. Coordonnées en pixels de la planche agrandie 2 fois.
"""

import math

import mesh_kit as mk
from desert_kit import noise
from mathutils import Vector


def plate(name, grp, p, d, n, L, w, col, edge, th=7.0, wide=0.55, base=0.8, rim=0.16, ridge=0.0, sym=False):
    """Écaille ou plume à bout pointu, bord plus clair en relief : part de p vers d, face visible du côté de n."""
    d, n, p = Vector(d).normalized(), Vector(n), Vector(p)
    n = (n - d * n.dot(d)).normalized()
    s = d.cross(n)
    out = [(-0.5 * base, 0), (-0.5, wide), (0, 1), (0.5, wide), (0.5 * base, 0)]
    at = lambda u, v, h: tuple(p + s * u * w + d * v * L + n * h)  # noqa: E731
    mid = 0.45
    inn = [(u * (1 - rim * 1.6), mid + (v - mid) * (1 - rim)) for u, v in out]
    v = [at(a, b, -th * 0.5) for a, b in out] + [at(a, b, th * 0.35) for a, b in out] + [at(a, b, th * (0.75 + ridge * (1 - abs(a) * 2))) for a, b in inn]
    k = len(out)
    f, c = [list(range(k))[::-1]], [[mk.shade(col, 0.88)] * k]
    for j in range(k):
        q = (j + 1) % k
        f += [[j, q, k + q, k + j], [k + j, k + q, 2 * k + q, 2 * k + j]]
        c += [[mk.shade(edge, 0.8)] * 4, [edge if j in (1, 2) else mk.mix(edge, col, 0.5)] * 4]
    top = [mk.shade(col, 0.9 + 0.22 * y) for _, y in out]
    f += [[2 * k, 2 * k + 1, 2 * k + 2], [2 * k, 2 * k + 2, 2 * k + 4], [2 * k + 4, 2 * k + 2, 2 * k + 3]]
    c += [[mk.shade(top[i], 1.03) for i in (0, 1, 2)], [top[0], top[2], top[4]], [mk.shade(top[i], 0.96) for i in (4, 2, 3)]]
    if mk.volume(v, f) < 0:
        f, c = [q[::-1] for q in f], [q[::-1] for q in c]
    return mk.add(name, v, f, grp, cols=c, sym=sym)


def tuft(name, grp, p, w, h, yaw, col, tip, d=34, tilt=0, point=0.1, roll=0, sym=False):
    """Mèche épaisse et arrondie du haut, pointue du bas ; p = centre du haut, yaw = direction de sa face (0 = devant)."""
    e = (noise(*p, w) - 0.5) * 0.18 * w
    pts = [(x * w * k, y * d * q, z) for x in (-1, 1) for y in (-1, 1) for k, q, z in ((0.26, 0.28, h * 0.1), (0.47, 0.5, -h * 0.14), (0.5, 0.46, -h * 0.42), (0.3, 0.3, -h * 0.78))]
    pts += [(e + x * w * point, 0, -h) for x in (-1, 1)]
    mk.hull(name, pts, tip, grp, col_top=col, at=p, rot=(tilt, roll, yaw), sym=sym)


def lump(name, grp, p, s, col, col_top, seed=0, n=12, sym=False):
    """Bloc arrondi à facettes (laine, nuage)."""
    pts = []
    for i in range(n):
        z = 1 - 2 * (i + 0.5) / n
        q, a = math.sqrt(1 - z * z), math.pi * (1 + 5**0.5) * i + seed
        k = 0.94 + 0.14 * noise(i, seed, p[1], p[2])
        v = Vector((q * math.cos(a), q * math.sin(a), z)) * k
        g = (sum(abs(x) ** 3 for x in v)) ** (-1 / 3)  # un peu carré
        v = v.lerp(v * g, 0.6)
        pts.append(tuple(p[j] + v[j] * s[j] / 2 for j in range(3)))
    mk.hull(name, pts, col, grp, col_top=col_top, sym=sym)


def icicle(name, grp, p, d, L, r, cols, sides=5, waist=0.34, facet=0.12, sym=False):
    """Stalagmite taillée : pied, taille large, pointe ; cols = (pied, milieu, pointe)."""
    d, s, t = mk._frame(d)
    p = Vector(p)
    a0 = noise(*p) * 6
    ring = lambda k, v: [tuple(p + d * L * v + (s * math.cos(a0 + j / sides * math.tau) + t * math.sin(a0 + j / sides * math.tau)) * r * k * (0.88 + 0.24 * noise(j, *p))) for j in range(sides)]  # noqa: E731
    mk.loft(name, [ring(0.8, 0), ring(1, waist), ring(0.62, 0.72), ring(0.1, 1)], lambda i, j: cols[min(i, 2)] if i < 3 else mk.mix(cols[2], "ffffff", 0.4), grp, facet=facet, sym=sym)


def flake(name, grp, c, U, V, r, th, col, col_top=None, arms=6, glow=None, start=0.0):
    """Flocon : arms branches épaisses à bout renflé dans le plan (U, V)."""
    U, V = Vector(U).normalized(), Vector(V).normalized()
    N = U.cross(V)
    c = Vector(c)
    for i in range(arms):
        a = start + i / arms * math.tau
        d, s = U * math.cos(a) + V * math.sin(a), V * math.cos(a) - U * math.sin(a)
        for k, (r0, r1, w) in enumerate(((0, 0.8, 0.2), (0.62, 1.0, 0.36))):
            pts = [tuple(c + d * r * q + s * x * r * w * m / 2 + N * y * th / 2) for q, m in ((r0, 0.8), ((r0 + r1) / 2, 1), (r1, 0.72)) for x in (-1, 1) for y in (-1, 1)]
            mk.hull(f"{name}{i}{k}", pts, col, grp, col_top=col_top, glow=glow)


def swirl(name, grp, c, r, col, turns=1.2, th=5, w=8, start=0.0, U=(1, 0, 0), V=(0, 0, 1), glow=None, shrink=0.2):
    """Volute de vent : ruban en spirale dans le plan (U, V)."""
    U, V, c = Vector(U).normalized(), Vector(V).normalized(), Vector(c)
    P, R = [], []
    m = max(6, round(9 * turns))
    for i in range(m + 1):
        t = i / m
        a, q = start + t * turns * math.tau, r * (1 - t * (1 - shrink))
        P.append(tuple(c + U * math.cos(a) * q + V * math.sin(a) * q))
        R.append(max(0.8, w / 2 * math.sin(math.pi * min(1, 0.12 + t * 0.9)) ** 0.6))
    mk.tube(name, P, R, col, grp, sides=4, sub=2, smooth=False, glow=glow)


def spark(name, grp, p, s, glow, thick=0.24):
    """Étincelle à quatre branches."""
    for i, k in enumerate(((1, thick, 0.7), (thick, 1, 0.7))):
        mk.hull(f"{name}{i}", [(p[0] + x * s * k[0] / 2, p[1], p[2]) for x in (-1, 1)] + [(p[0], p[1], p[2] + z * s * k[1] / 2) for z in (-1, 1)] + [(p[0], p[1] + y * s * 0.12, p[2]) for y in (-1, 1)], glow, grp, glow=glow)


LEGS = {"LegFL_Grp": 0, "LegBR_Grp": 0.05, "LegFR_Grp": 0.5, "LegBL_Grp": 0.55}
__all__ = ["noise"]


def soft(name, grp, c, s, col, col_top=None, e=3.4, rot=(0, 0, 0), sides=16, rows=8, sym=False, shape=None):
    """Bloc très arrondi et lisse (nuage, ventre) : superellipsoïde ; shape(u) = facteur de largeur selon la hauteur -1..1."""
    rings = []
    for i in range(rows + 1):
        b = -math.pi / 2 + math.pi * i / rows
        cb, sb = max(0.02, math.cos(b)), math.sin(b)
        ring = []
        for j in range(sides):
            a = (j + 0.5) / sides * math.tau
            v = (cb * math.cos(a), cb * math.sin(a), sb)
            k = sum(abs(x) ** e for x in v) ** (-1 / e)
            w = shape(v[2] * k) if shape else 1
            ring.append((v[0] * k * s[0] / 2 * w, v[1] * k * s[1] / 2 * w, v[2] * k * s[2] / 2))
        rings.append(mk._xf(ring, c, rot))
    ct = col_top or col
    mk.loft(name, rings, lambda i, j: mk.mix(col, ct, i / rows), grp, smooth=True, sym=sym)


def dorsal(path, i):
    """Direction du dos au point i d'un wk.Path qui avance vers la queue."""
    P = path.P
    t = Vector(P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
    return Vector((1, 0, 0)).cross(t).normalized(), t
