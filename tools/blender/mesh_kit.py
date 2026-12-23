"""Formes « maillage » des monstres, en complément de voxel_kit (modèles exportés par export_monster_mesh.py).

Les boîtes de voxel_kit suffisent pour des Parts ; en maillages, on peut aller au plus près des planches :
- vgrid : volume en petits voxels peints un par un (faces cachées retirées, faces coplanaires fusionnées) ;
- hull / cbox : volume à facettes (enveloppe convexe de points, boîte chanfreinée) ;
- tube, spike, leaf, ball, loft : liane, épine, plume-feuille, baie, tissu.

Unités : les coordonnées sont en PIXELS DE LA PLANCHE (vue agrandie, hauteur mesurée depuis le sol), converties par
S["u"] ; on relève donc les proportions directement sur l'image. X = gauche du monstre, -Y = devant, Z = haut.
"""

import math
import os
import random

import bmesh
import bpy
import numpy as np
import voxel_kit as vk
from mathutils import Euler, Vector
from mathutils.bvhtree import BVHTree

S = vk.S
PAINT = 1024  # image de peinture des vgrid : un pixel par face de voxel


def setup(name, hexes, glows, px_height, height, texel, seed=7, grain=1.0):
    """px_height = hauteur du monstre sur la planche (pixels) ; height = hauteur dans le .blend ; grain = force du grain."""
    root = vk.setup(name, hexes, glows, texel, seed)
    S["u"] = height / px_height
    S["grain"] = grain
    S["paint"] = np.zeros((PAINT, PAINT, 3), dtype=np.float32)
    S["shelf"] = [0, 0, 0]
    S["rnd"] = random.Random(seed)
    return root


def group(name, px=(0, 0, 0), parent=None):
    return vk.group(name, tuple(c * S["u"] for c in px), parent)


def hexof(c):
    """Clé de palette, code hexadécimal ou triplet sRGB (0..1) -> triplet sRGB."""
    if not isinstance(c, str):
        return tuple(c)
    h = S["glow"][c][0] if c in S["glow"] else S["hex"].get(c, c)
    return tuple(int(h[i : i + 2], 16) / 255 for i in (0, 2, 4))


def mix(a, b, t):
    a, b = hexof(a), hexof(b)
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def shade(c, f):
    return tuple(min(1, max(0, x * f)) for x in hexof(c))


def _lin(x):
    return x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4


# =================================================================== MATÉRIAUX
def _vcol():
    """Couleur par sommet × grain de pixels (même taille de pixel que les autres pièces)."""
    if "_vcol" in vk.MATS:
        return vk.MATS["_vcol"]
    m = bpy.data.materials.new("vcol")
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = 0.8
    n = 32
    g = np.full((n, n), 0.5)
    r = np.random.RandomState(3)
    for _ in range(60):
        s = r.choice([1, 2, 2, 3])
        x, y = r.randint(n), r.randint(n)
        for dx in range(s):
            for dy in range(s):
                g[(y + dy) % n, (x + dx) % n] = 0.5 * (1 + S["grain"] * (r.choice([0.8, 0.88, 1.12, 1.22]) - 1))
    px = np.ones((n, n, 4), dtype=np.float32)
    px[:, :, :3] = g[:, :, None]
    im = bpy.data.images.new("px_noise", n, n)
    im.colorspace_settings.name = "Non-Color"
    im.pixels.foreach_set(px.ravel())
    im.pack()
    tc = nt.nodes.new("ShaderNodeTexCoord")
    tc.object = S["root"]
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (1 / (S["texel"] * 32),) * 3
    ti = nt.nodes.new("ShaderNodeTexImage")
    ti.image, ti.interpolation, ti.projection = im, "Closest", "BOX"
    ti.projection_blend = 0.02  # à 0, une facette orientée pile à 45° des trois axes sort noire
    at = nt.nodes.new("ShaderNodeAttribute")
    at.attribute_name = "Col"
    mu = nt.nodes.new("ShaderNodeVectorMath")
    mu.operation = "MULTIPLY"
    sc = nt.nodes.new("ShaderNodeVectorMath")
    sc.operation = "SCALE"
    sc.inputs["Scale"].default_value = 2.0
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
    nt.links.new(mp.outputs["Vector"], ti.inputs["Vector"])
    nt.links.new(at.outputs["Color"], mu.inputs[0])
    nt.links.new(ti.outputs["Color"], mu.inputs[1])
    nt.links.new(mu.outputs[0], sc.inputs[0])
    nt.links.new(sc.outputs[0], bsdf.inputs["Base Color"])
    vk.MATS["_vcol"] = m
    return m


def _paint():
    if "_paint" in vk.MATS:
        return vk.MATS["_paint"]
    m = bpy.data.materials.new("paint")
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = 0.8
    uv = nt.nodes.new("ShaderNodeUVMap")
    uv.uv_map = "paint"
    ti = nt.nodes.new("ShaderNodeTexImage")
    ti.image = bpy.data.images.new(S["name"] + "_paint", PAINT, PAINT)
    ti.interpolation = "Closest"
    S["paint_image"] = ti.image
    nt.links.new(uv.outputs["UV"], ti.inputs["Vector"])
    nt.links.new(ti.outputs["Color"], bsdf.inputs["Base Color"])
    vk.MATS["_paint"] = m
    return m


def finish_paint():
    """À appeler une fois toutes les pièces posées (avant les rendus et la sauvegarde)."""
    if "paint_image" not in S:
        return
    a = np.ones((PAINT, PAINT, 4), dtype=np.float32)
    a[:, :, :3] = S["paint"]
    S["paint_image"].pixels.foreach_set(a.ravel())
    S["paint_image"].pack()


def _alloc(w, h):
    x, y, row = S["shelf"]
    if x + w > PAINT:
        x, y, row = 0, y + row, 0
    if y + h > PAINT:
        raise RuntimeError("image de peinture pleine : agrandir PAINT ou les voxels")
    S["shelf"] = [x + w, y, max(row, h)]
    return x, y


# =================================================================== MAILLAGE GÉNÉRIQUE
def volume(verts, faces):
    """Volume signé : négatif = faces tournées vers l'intérieur (invisibles dans Roblox)."""
    o = sum((Vector(v) for v in verts), Vector()) / len(verts)
    t = 0.0
    for f in faces:
        a = Vector(verts[f[0]]) - o
        for i in range(1, len(f) - 1):
            t += a.dot((Vector(verts[f[i]]) - o).cross(Vector(verts[f[i + 1]]) - o))
    return t / 6


def add(name, verts, faces, grp, cols=None, mats=None, uvs=None, smooth=False, sym=False):
    """verts en pixels (monde). cols : couleur par coin de face ; mats : matériau par face (sinon couleur par sommet)."""
    out = []
    u = S["u"]
    for sx, side in [(1, "L")] + ([(-1, "R")] if sym else []):
        g = vk.GROUPS[grp.replace("{s}", side)]
        gw = Vector(g["world"])
        nm = name + (("_" + side) if sym else "")
        me = bpy.data.meshes.new(nm)
        vs = [Vector((v[0] * sx * u, v[1] * u, v[2] * u)) - gw for v in verts]
        order = (lambda q: list(q)) if sx > 0 else (lambda q: list(reversed(q)))
        me.from_pydata(vs, [], [order(f) for f in faces])
        used = []
        for m in mats or [_vcol()]:
            if m not in used:
                used.append(m)
                me.materials.append(m)
        if mats:
            me.polygons.foreach_set("material_index", [used.index(m) for m in mats])
        if cols:
            at = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
            flat = []
            for q in cols:
                for c in order(q):
                    flat += [_lin(x) for x in hexof(c)] + [1.0]
            at.data.foreach_set("color", flat)
        if uvs:
            lay = me.uv_layers.new(name="paint")
            lay.data.foreach_set("uv", [x for q in uvs for p in order(q) for x in p])
        me.polygons.foreach_set("use_smooth", [smooth] * len(faces))
        me.update()
        ob = bpy.data.objects.new(nm, me)
        S["col"].objects.link(ob)
        ob.parent = g
        out.append(ob)
    return out


def _xf(points, at, rot):
    R = Euler(tuple(math.radians(a) for a in rot)).to_matrix()
    o = Vector(at)
    return [tuple(o + R @ Vector(p)) for p in points]


# =================================================================== VOXELS PEINTS
def vgrid(name, grp, cell, lo, hi, fill, color, at=(0, 0, 0), rot=(0, 0, 0), sym=False, jitter=0.05):
    """fill(X, Y, Z) -> booléens (tableaux numpy des centres) ; color(x, y, z, n) -> couleur de la face de normale n
    (clé d'une matière lumineuse = face Neon). Coordonnées locales, posées en `at` avec la rotation `rot`."""
    n = [max(1, round((h - l) / cell)) for l, h in zip(lo, hi)]
    ax = [lo[i] + (np.arange(n[i]) + 0.5) * cell for i in range(3)]
    X, Y, Z = np.meshgrid(*ax, indexing="ij")
    F = np.asarray(fill(X, Y, Z), dtype=bool)
    P = np.pad(F, 1)
    verts, faces, uvs, mats, index = [], [], [], [], {}
    rnd = S["rnd"]

    def vid(p):
        key = tuple(round(c, 4) for c in p)
        if key not in index:
            index[key] = len(verts)
            verts.append(p)
        return index[key]

    for axn in range(3):
        a, b = (axn + 1) % 3, (axn + 2) % 3
        for sgn in (1, -1):
            E = F & ~np.roll(P, -sgn, axn)[1:-1, 1:-1, 1:-1]
            nrm = tuple(sgn if i == axn else 0 for i in range(3))
            for s in range(n[axn]):
                sl = np.take(E, s, axn)  # axes restants dans l'ordre croissant
                if not sl.any():
                    continue
                if a > b:
                    sl = sl.T
                lab, colr = {}, {}
                for i, j in zip(*np.nonzero(sl)):
                    c = [0, 0, 0]
                    c[axn], c[a], c[b] = ax[axn][s], ax[a][i], ax[b][j]
                    v = color(c[0], c[1], c[2], nrm)
                    if isinstance(v, str) and v in S["glow"]:
                        lab[(i, j)] = v
                    else:
                        lab[(i, j)] = ""
                        f = 1 + rnd.uniform(-jitter, jitter)
                        colr[(i, j)] = shade(v, f)
                for i, j, w, h, L in _greedy(lab):
                    pc = lo[axn] + (s + (sgn > 0)) * cell
                    quad, uv = [], []
                    if not L:
                        px, py = _alloc(w, h)
                        for k in range(w):
                            for q in range(h):
                                S["paint"][py + q, px + k] = colr[(i + k, j + q)]
                    for da, db in ((0, 0), (w, 0), (w, h), (0, h)):
                        p = [0, 0, 0]
                        p[axn], p[a], p[b] = pc, lo[a] + (i + da) * cell, lo[b] + (j + db) * cell
                        quad.append(vid(tuple(p)))
                        uv.append(((px + da) / PAINT, (py + db) / PAINT) if not L else (0, 0))
                    if sgn < 0:
                        quad.reverse()
                        uv.reverse()
                    faces.append(quad)
                    uvs.append(uv)
                    mats.append(vk.mat(L) if L else _paint())
    return add(name, _xf(verts, at, rot), faces, grp, mats=mats, uvs=uvs, sym=sym)


def _greedy(lab):
    """Rectangles (i, j, w, h, étiquette) qui couvrent les cases d'un dictionnaire {(i, j): étiquette}."""
    todo = dict(lab)
    for i, j in sorted(lab):
        if (i, j) not in todo:
            continue
        L = todo[(i, j)]
        w = 1
        while todo.get((i + w, j)) == L:
            w += 1
        h = 1
        while all(todo.get((i + k, j + h)) == L for k in range(w)):
            h += 1
        for k in range(w):
            for q in range(h):
                del todo[(i + k, j + q)]
        yield i, j, w, h, L


def panel(name, grp, rows, nu, nvs, color, sym=False, jitter=0.05):
    """Pan lisse peint en pixels : rows = [(gauche, droite), ...] de bas en haut (points 3D, gauche vue de l'extérieur) ;
    nu cases en largeur, nvs[i] en hauteur entre deux rangées. color(u, v, point) avec u, v entiers (None = trou)."""
    verts, faces, uvs, mats, v0 = [], [], [], [], 0
    for r in range(len(rows) - 1):
        a, b = (Vector(p) for p in rows[r])
        c, d = (Vector(p) for p in rows[r + 1])
        nv = nvs[r]

        def pt(s, t):
            lo, hi = a.lerp(b, s), c.lerp(d, s)
            return lo.lerp(hi, t)

        lab, col = {}, {}
        for i in range(nu):
            for j in range(nv):
                v = color(i, v0 + j, pt((i + 0.5) / nu, (j + 0.5) / nv))
                if v is None:
                    continue
                if isinstance(v, str) and v in S["glow"]:
                    lab[(i, j)] = v
                else:
                    lab[(i, j)] = ""
                    col[(i, j)] = shade(v, 1 + S["rnd"].uniform(-jitter, jitter))
        for i, j, w, h, L in _greedy(lab):
            if not L:
                px, py = _alloc(w, h)
                for k in range(w):
                    for q in range(h):
                        S["paint"][py + q, px + k] = col[(i + k, j + q)]
            n = len(verts)
            uv = []
            for di, dj in ((0, 0), (w, 0), (w, h), (0, h)):
                verts.append(tuple(pt((i + di) / nu, (j + dj) / nv)))
                uv.append(((px + di) / PAINT, (py + dj) / PAINT) if not L else (0, 0))
            faces.append([n, n + 1, n + 2, n + 3])
            uvs.append(uv)
            mats.append(vk.mat(L) if L else _paint())
        v0 += nv
    out = add(name, verts, faces, grp, mats=mats, uvs=uvs, sym=sym)
    for o in out:
        o["open"] = True
    return out


def boxes(*bs):
    """Remplissage de vgrid : réunion de boîtes (x0, x1, y0, y1, z0, z1)."""

    def f(X, Y, Z):
        m = np.zeros(X.shape, bool)
        for x0, x1, y0, y1, z0, z1 in bs:
            m |= (X > x0) & (X < x1) & (Y > y0) & (Y < y1) & (Z > z0) & (Z < z1)
        return m

    return f


# =================================================================== VOLUMES À FACETTES
def hull(name, pts, col, grp, col_top=None, sym=False, at=(0, 0, 0), rot=(0, 0, 0), smooth=False, glow=None):
    """Enveloppe convexe de points. col -> col_top : dégradé du bas vers le haut (repère local)."""
    bm = bmesh.new()
    for p in pts:
        bm.verts.new(p)
    r = bmesh.ops.convex_hull(bm, input=bm.verts)
    bmesh.ops.delete(bm, geom=[v for v in r["geom_interior"] if isinstance(v, bmesh.types.BMVert)], context="VERTS")
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bmesh.ops.dissolve_limit(bm, angle_limit=0.02, verts=bm.verts, edges=bm.edges)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.verts.index_update()
    vs = [tuple(v.co) for v in bm.verts]
    fs = [[v.index for v in f.verts] for f in bm.faces]
    bm.free()
    z0, z1 = min(v[2] for v in vs), max(v[2] for v in vs)
    ct = col_top or col
    vc = [mix(col, ct, (v[2] - z0) / max(1e-6, z1 - z0)) for v in vs]
    if glow:
        return add(name, _xf(vs, at, rot), fs, grp, mats=[vk.mat(glow)] * len(fs), sym=sym)
    return add(name, _xf(vs, at, rot), fs, grp, cols=[[vc[i] for i in f] for f in fs], sym=sym, smooth=smooth)


def cbox(name, c, s, col, grp, rot=(0, 0, 0), ch=None, taper=(1, 1), col_top=None, sym=False, glow=None):
    """Boîte chanfreinée centrée en c ; taper = échelle (x, y) de la face du dessus."""
    hx, hy, hz = (v / 2 for v in s)
    ch = min(s) * 0.16 if ch is None else ch
    pts = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                tx, ty = taper if sz > 0 else (1, 1)
                for k in ((0, ch, ch), (ch, 0, ch), (ch, ch, 0)) if ch > 0 else ((0, 0, 0),):
                    pts.append((sx * (hx * tx - k[0]), sy * (hy * ty - k[1]), sz * (hz - k[2])))
    return hull(name, pts, col, grp, col_top=col_top, sym=sym, at=c, rot=rot, glow=glow)


def _frame(d, up=(0, 0, 1)):
    d = Vector(d).normalized()
    up = Vector(up)
    s = d.cross(up)
    if s.length < 1e-3:
        s = d.cross(Vector((0, 1, 0)))
    s.normalize()
    return d, s, s.cross(d).normalized()


def spline(pts, sub):
    P = [Vector(p) for p in pts]
    if sub <= 1 or len(P) < 3:
        return P
    P = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]
    out = []
    for i in range(1, len(P) - 2):
        for k in range(sub):
            t = k / sub
            a, b, c, d = P[i - 1 : i + 3]
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t**3))
    return out + [P[-2]]


def tube(name, pts, r, col, grp, sides=6, sub=3, col2=None, sym=False, smooth=True, flat=1.0, up=(0, 0, 1),
         glow=None):
    """Tube le long d'une courbe passant par pts ; r = rayon ou liste (un par point) ; bouts fermés."""
    P = spline(pts, sub)
    n = len(P)
    rs = r if isinstance(r, (list, tuple)) else [r] * len(pts)
    verts, faces, cols = [], [], []
    _, s0, _ = _frame(P[1] - P[0], up)
    c2 = col2 or col
    for i, p in enumerate(P):
        d = (P[min(i + 1, n - 1)] - P[max(i - 1, 0)]).normalized()
        s0 = (s0 - d * s0.dot(d)).normalized()  # repère transporté : pas de torsion
        t0 = s0.cross(d)
        f = i / (n - 1) * (len(rs) - 1)
        k = min(int(f), len(rs) - 2) if len(rs) > 1 else 0
        rad = rs[k] + (rs[min(k + 1, len(rs) - 1)] - rs[k]) * (f - k)
        for j in range(sides):
            a = (j + 0.5) / sides * math.tau
            verts.append(tuple(p + s0 * math.cos(a) * rad + t0 * math.sin(a) * rad * flat))
    cc = [mix(col, c2, i / (n - 1)) for i in range(n)]
    for i in range(n - 1):
        for j in range(sides):
            k = (j + 1) % sides
            faces.append([i * sides + j, (i + 1) * sides + j, (i + 1) * sides + k, i * sides + k])
            cols.append([cc[i], cc[i + 1], cc[i + 1], cc[i]])
    faces.append(list(range(sides)))
    cols.append([cc[0]] * sides)
    faces.append(list(range((n - 1) * sides, n * sides))[::-1])
    cols.append([cc[-1]] * sides)
    # orientation vers l'extérieur (vérifiée sur la première face)
    a, b, c = (Vector(verts[i]) for i in faces[0][:3])
    if (b - a).cross(c - a).dot(a - P[0]) < 0:
        faces = [f[::-1] for f in faces]
        cols = [q[::-1] for q in cols]
    if glow:
        return add(name, verts, faces, grp, mats=[vk.mat(glow)] * len(faces), smooth=smooth, sym=sym)
    return add(name, verts, faces, grp, cols=cols, smooth=smooth, sym=sym)


def spike(name, p, d, length, width, col, col_tip, grp, sides=4, belly=0.22, sym=False):
    """Épine à facettes : s'évase jusqu'à `belly` puis finit en pointe."""
    d, s, t = _frame(d)
    p = Vector(p)
    tip = p + d * length
    ring = [p + d * length * belly + (s * math.cos(a) + t * math.sin(a)) * width / 2
            for a in ((j + 0.5) / sides * math.tau for j in range(sides))]
    base = [p + (q - p - d * length * belly) * 0.75 for q in ring]
    v = [tuple(q) for q in base + ring + [tip]]
    f, c = [], []
    mid = mix(col, col_tip, 0.45)
    for j in range(sides):
        k = (j + 1) % sides
        lit = 1.12 if j % 2 else 0.94  # une facette sur deux plus claire, comme sur les planches
        f.append([j, k, sides + k, sides + j])
        c.append([shade(col, lit)] * 2 + [shade(mid, lit)] * 2)
        f.append([sides + j, sides + k, 2 * sides])
        c.append([shade(mid, lit)] * 2 + [shade(col_tip, lit)])
    a, b, e = (Vector(v[i]) for i in f[1])
    if (b - a).cross(e - a).dot(a - p - d * length * belly) < 0:
        f, c = [q[::-1] for q in f], [q[::-1] for q in c]
    return add(name, v, f, grp, cols=c, sym=sym)


def leaf(name, p, d, normal, length, width, col, col_tip, grp, thick=0.12, wide=0.42, col_mid=None, sym=False, bend=0.0):
    """Feuille / plume pointue avec nervure : part de p vers d, face visible du côté de `normal`."""
    d = Vector(d).normalized()
    nn = Vector(normal)
    nn = (nn - d * nn.dot(d)).normalized()
    s = d.cross(nn).normalized()
    p = Vector(p)
    th = width * thick
    m = p + d * length * wide
    b1, b2 = p + s * width * 0.2, p - s * width * 0.2
    r1, r2 = m + s * width / 2, m - s * width / 2
    q1 = p + d * length * 0.78 + s * width * 0.27 - nn * bend * length * 0.5
    q2 = p + d * length * 0.78 - s * width * 0.27 - nn * bend * length * 0.5
    tip = p + d * length - nn * bend * length
    mid = m + nn * th * 1.3
    top = [b1, r1, q1, tip, q2, r2, b2]
    v = [tuple(x + nn * th * 0.4) for x in top] + [tuple(x - nn * th * 0.6) for x in top] + [tuple(mid)]
    cm = col_mid or mix(col, col_tip, 0.45)
    tc = [col, cm, mix(cm, col_tip, 0.75), col_tip, mix(cm, col_tip, 0.75), cm, col]
    rib = shade(cm, 0.78)
    f, c = [], []
    for j in range(7):
        k = (j + 1) % 7
        f.append([j, k, 14])
        c.append([tc[j], tc[k], rib])
        f.append([j, 7 + j, 7 + k, k])
        c.append([shade(tc[j], 0.7), shade(tc[j], 0.6), shade(tc[k], 0.6), shade(tc[k], 0.7)])
    f.append([7 + j for j in range(7)][::-1])
    c.append([shade(tc[j], 0.6) for j in range(7)][::-1])
    a, b, e = (Vector(v[i]) for i in f[0])
    if (b - a).cross(e - a).dot(nn) < 0:
        f, c = [q[::-1] for q in f], [q[::-1] for q in c]
    return add(name, v, f, grp, cols=c, sym=sym)


def ball(name, p, r, col, grp, col_top=None, sym=False, sub=2):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
    vs = [tuple(v.co) for v in bm.verts]
    fs = [[v.index for v in f.verts] for f in bm.faces]
    bm.free()
    ct = col_top or shade(col, 1.25)
    vc = [mix(shade(col, 0.85), ct, (v[2] / r + 1) / 2) for v in vs]
    return add(name, _xf(vs, p, (0, 0, 0)), fs, grp, cols=[[vc[i] for i in f] for f in fs], smooth=True, sym=sym)


def loft(name, rings, col, grp, sym=False, smooth=False, cap=(True, True), closed=True, facet=0.0):
    """Surface entre des anneaux de même nombre de points ; col(i, j) -> couleur du point j de l'anneau i."""
    n = len(rings[0])
    v = [tuple(p) for r in rings for p in r]
    colf = col if callable(col) else (lambda i, j: col)
    f, c = [], []
    for i in range(len(rings) - 1):
        for j in range(n if closed else n - 1):
            k = (j + 1) % n
            f.append([i * n + j, i * n + k, (i + 1) * n + k, (i + 1) * n + j])
            c.append([colf(i, j), colf(i, k), colf(i + 1, k), colf(i + 1, j)])
    if cap[0]:
        f.append(list(range(n))[::-1])
        c.append([colf(0, j) for j in range(n)][::-1])
    if cap[1]:
        m = (len(rings) - 1) * n
        f.append([m + j for j in range(n)])
        c.append([colf(len(rings) - 1, j) for j in range(n)])
    if closed and cap[0] and cap[1] and volume(v, f) < 0:
        f, c = [q[::-1] for q in f], [q[::-1] for q in c]
    if facet:  # une teinte par facette
        c = [[shade(x, k) for x in q] for q, k in ((q, 1 + S["rnd"].uniform(-facet, facet)) for q in c)]
    return add(name, v, f, grp, cols=c, sym=sym, smooth=smooth)


def surface(objs):
    """Lancer de rayon sur des pièces déjà posées : renvoie hit(origine, direction) -> (point, normale) en pixels."""
    vs, fs = [], []
    for o in objs:
        gw = Vector(o.parent["world"])
        n = len(vs)
        vs += [(v.co + gw) / S["u"] for v in o.data.vertices]
        fs += [[n + i for i in p.vertices] for p in o.data.polygons]
    tree = BVHTree.FromPolygons(vs, fs)

    def hit(o, d):
        p, nrm, _, _ = tree.ray_cast(Vector(o), Vector(d).normalized())
        return (p, nrm) if p is not None else (None, None)

    return hit


def on(hit, pts, axis, out=0.0, steps=3):
    """Projette une ligne brisée sur une surface : axis = "x+", "x-", "y-", "y+" ou "z+" (côté d'où l'on regarde)."""
    i, sg = "xyz".index(axis[0]), 1 if axis[1] == "+" else -1
    P = []
    for a, b in zip(pts, pts[1:]):
        P += [Vector(a).lerp(Vector(b), t / steps) for t in range(steps)]
    P.append(Vector(pts[-1]))
    res = []
    for p in P:
        o = Vector(p)
        o[i] = 600 * sg
        d = Vector((0, 0, 0))
        d[i] = -sg
        q, n = hit(o, d)
        if q is not None:
            res.append(tuple(q + n * out))
    return res


def patch(name, p, n, w, h, col, thread, grp, spin=0.0, th=3.0):
    """Pièce de tissu cousue, posée au point p de normale n, avec ses points de couture."""
    n = Vector(n).normalized()
    s = Vector((0, 0, 1)).cross(n)
    s = s.normalized() if s.length > 1e-3 else Vector((1, 0, 0))
    t = n.cross(s)
    a = math.radians(spin)
    s, t = s * math.cos(a) + t * math.sin(a), t * math.cos(a) - s * math.sin(a)
    p = Vector(p)

    def slab(nm, c, hw, hh, k, colr):
        q = [c + s * x * hw + t * y * hh + n * z for x in (-1, 1) for y in (-1, 1) for z in (-1, k)]
        hull(nm, [tuple(v) for v in q], colr, grp)

    slab(name, p, w / 2, h / 2, th, col)
    for i, (x, y, v) in enumerate(((-0.5, -0.3, 0), (-0.5, 0.3, 0), (0.5, -0.3, 0), (0.5, 0.3, 0), (-0.25, 0.5, 1), (0.25, 0.5, 1),
                                   (-0.25, -0.5, 1), (0.25, -0.5, 1))):
        slab(f"{name}_St{i}", p + s * x * w + t * y * h, 1.3 if v else w * 0.16, h * 0.16 if v else 1.3, th + 1, thread)


def plate(name, outline, thick, col, grp, frame, col_back=None, inset=0.0, col_in=None, depth=0.5, sym=False):
    """Plaque découpée : outline = [(u, v)] ; frame = (origine, axe u, axe v, normale). inset > 0 : creux devant (rebord)."""
    o, U, V, N = (Vector(x) for x in frame)
    n = len(outline)

    def pt(u, v, w):
        return tuple(o + U * u + V * v + N * w)

    cu, cv = sum(p[0] for p in outline) / n, sum(p[1] for p in outline) / n
    side = shade(col, 0.72)
    rings = [([pt(u, v, -thick / 2) for u, v in outline], col_back or col), ([pt(u, v, thick / 2) for u, v in outline], col)]
    vs = [p for r, _ in rings for p in r]
    f, c = [list(range(n))[::-1]], [[col_back or col] * n]
    for j in range(n):
        q = (j + 1) % n
        f.append([j, q, n + q, n + j])
        c.append([side] * 4)
    if inset:
        inner = [(cu + (u - cu) * (1 - inset), cv + (v - cv) * (1 - inset * 0.8)) for u, v in outline]
        vs += [pt(u, v, thick / 2) for u, v in inner] + [pt(u, v, thick / 2 - thick * depth) for u, v in inner]
        ci = col_in or col
        for a, b, x, y in ((n, 2 * n, col, col), (2 * n, 3 * n, shade(col, 0.6), shade(ci, 0.7))):
            for j in range(n):
                q = (j + 1) % n
                f.append([a + j, a + q, b + q, b + j])
                c.append([x, x, y, y])
        f.append([3 * n + j for j in range(n)])
        c.append([ci] * n)
    else:
        f.append([n + j for j in range(n)])
        c.append([col] * n)
    if volume(vs, f) < 0:
        f, c = [q[::-1] for q in f], [q[::-1] for q in c]
    return add(name, vs, f, grp, cols=c, sym=sym)


OVAL = ((0.0, 0.16), (0.28, 0.42), (0.62, 0.5), (0.88, 0.3), (1.0, 0.0))  # (longueur, demi-largeur)


def oval(name, p, d, normal, length, width, col, col_tip, grp, thick=3.0, fold=0.14, sym=False):
    """Feuille ronde épaisse, pliée sur sa nervure : part de p vers d, face visible du côté de `normal`."""
    d = Vector(d).normalized()
    nn = Vector(normal)
    nn = (nn - d * nn.dot(d)).normalized()
    s = d.cross(nn)
    p = Vector(p)
    edge = [(t, w) for t, w in OVAL] + [(t, -w) for t, w in OVAL[-2::-1]]
    n = len(edge)
    top = [p + d * length * t + s * width * w - nn * (abs(w) * width * fold) for t, w in edge]
    v = [tuple(q) for q in top] + [tuple(q - nn * thick) for q in top] + [tuple(p + d * length * 0.55 + nn * 0.4)]
    tc = [mix(col, col_tip, t) for t, _ in edge]
    f, c = [], []
    for j in range(n):
        q = (j + 1) % n
        lit = 1.0 if edge[j][1] >= 0 and edge[q][1] >= 0 else 0.9
        f.append([j, q, 2 * n])
        c.append([shade(tc[j], lit), shade(tc[q], lit), shade(mix(col, col_tip, 0.5), lit)])
        f.append([j, n + j, n + q, q])
        c.append([shade(tc[j], 0.72)] * 4)
    f.append([n + j for j in range(n)][::-1])
    c.append([shade(col, 0.6)] * n)
    a, b, e = (Vector(v[i]) for i in f[0])
    if (b - a).cross(e - a).dot(nn) < 0:
        f, c = [q[::-1] for q in f], [q[::-1] for q in c]
    return add(name, v, f, grp, cols=c, sym=sym)


def flower(name, p, normal, r, petal, heart, grp, spin=0.0, petals=5, sym=False):
    """Fleur à pétales ronds, cœur en relief."""
    n = Vector(normal).normalized()
    _, s, t = _frame(n, (0, 0, 1) if abs(n.z) < 0.9 else (0, 1, 0))
    p = Vector(p)
    for i in range(petals):
        a = spin + i / petals * math.tau
        d = s * math.cos(a) + t * math.sin(a)
        oval(f"{name}_P{i}", p + d * r * 0.1, d + n * 0.25, n, r, r * 0.95, shade(petal, 0.88), mix(petal, "ffffff", 0.12), grp,
             thick=r * 0.16, fold=-0.1, sym=sym)
    ball(f"{name}_H", tuple(p + n * r * 0.18), r * 0.24, heart, grp, sub=1, sym=sym)


def face_panel(name, grp, x0, x1, z0, z1, y, art, base, cell):
    """Face avant peinte en pixels (plan y) : art = [(gauche, haut, [lignes], {signe: couleur})] posé sur base(x, z)."""
    nu, nv = round((x1 - x0) / cell), round((z1 - z0) / cell)

    def color(i, j, p):
        for ax, az, rows, key in art:
            a, b = int((p.x - ax) // cell), int((az - p.z) // cell)
            if 0 <= b < len(rows) and 0 <= a < len(rows[b]) and rows[b][a] != ".":
                return key[rows[b][a]]
        return base(p.x, p.z)

    return panel(name, grp, [((x0, y, z0), (x1, y, z0)), ((x0, y, z1), (x1, y, z1))], nu, [nv], color, jitter=0.02)


# =================================================================== STUDIO CLAIR ET PLANCHE DE COMPARAISON
def studio():
    """Studio de voxel_kit, aux couleurs de la planche (fond vert d'eau, lumière douce)."""
    finish_paint()
    vk.studio()
    bg = next(n for n in S["scene"].world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (*vk.srgb("d0e4d1"), 1)
    bg.inputs["Strength"].default_value = 0.75
    for nm in ("FloorGrid", "Backdrop"):
        nt = bpy.data.materials[nm].node_tree
        b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        for l in list(b.inputs["Base Color"].links):
            nt.links.remove(l)
        b.inputs["Base Color"].default_value = (*vk.srgb("d0e4d1"), 1)
    for o in bpy.data.objects:
        if o.type == "LIGHT":
            o.data.energy *= 0.45
            o.data.color = (1, 1, 1)


def compare(out, ref_npy, path):
    """Planche (à gauche) et rendus (à droite), mêmes quatre vues : contrôle des proportions."""
    r = np.load(ref_npy)[::-1]
    pick = np.arange(640) * r.shape[0] // 640
    r = r[pick][:, pick]
    c = np.zeros((640, 640, 4), np.float32)
    for i, v in enumerate(("front", "front34", "back", "side")):
        im = bpy.data.images.load(os.path.join(out, f"render_{v}.png"))
        w = im.size[0]
        p = np.array(im.pixels[:], dtype=np.float32).reshape(320, w // 320, 320, w // 320, 4).mean((1, 3))
        y, x = (320 if i < 2 else 0), (i % 2) * 320
        c[y : y + 320, x : x + 320] = p
    o = np.concatenate([r, c], 1)
    im = bpy.data.images.new("cmp", 1280, 640)
    im.pixels.foreach_set(o.astype(np.float32).ravel())
    im.filepath_raw = path
    im.file_format = "PNG"
    im.save()


def report():
    tris = {}
    for o in vk.mesh_objects():
        t = sum(len(p.vertices) - 2 for p in o.data.polygons)
        tris[o.parent.name] = tris.get(o.parent.name, 0) + t
    print("TRIS", sum(tris.values()), tris)
    bad = [o.name for o in vk.mesh_objects() if not o.get("open") and volume([v.co for v in o.data.vertices], [p.vertices for p in o.data.polygons]) < 0]
    print("Error: faces inversées :" if bad else "TRIS orientation ok", bad[:12], len(bad))


def done(out, filename, render, anim):
    """Fin commune des scripts build_* : animations, rendus, planche de comparaison (variable REF_NPY), sauvegarde."""
    vk.finalize_anim()
    studio()
    report()
    if os.environ.get("DRAFT"):  # contrôle rapide : petits rendus, rangés hors du projet
        out, scene = os.environ["DRAFT"], S["scene"]
        os.makedirs(out, exist_ok=True)
        scene.render.resolution_x = scene.render.resolution_y = 320
        scene.eevee.taa_render_samples = 8
    if render:
        vk.render_views(out, ("front", "front34", "back", "side"))
        if os.environ.get("REF_NPY"):
            compare(out, os.environ["REF_NPY"], os.environ["REF_OUT"])
    if anim:
        vk.anim_sheet(out)
    vk.save(out, filename)
