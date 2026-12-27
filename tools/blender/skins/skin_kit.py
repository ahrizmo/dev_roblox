"""Aides communes des skins de grappin (build_skins.py), au-dessus de mesh_kit / voxel_kit.

Repère de travail (en studs), celui de l'objet tenu en main : (x, f, u) = droite, AVANT (sens du tir), HAUT ; la main est à
l'origine. P() le convertit dans le repère des grappins (Blender : la tête pointe vers -Z, le haut est -Y, main à Z = 1,9),
donc GrappleModelBuilder place un skin exactement comme un grappin.
Chaque groupe <Nom>_Grp est une partie mobile (pivot) ; les mouvements sont dans src/shared/Modules/SkinMotion.luau.
"""

import math
import os
import sys

import bmesh
import bpy

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

GRIP_Z = 1.9
mix, shade = mk.mix, mk.shade


def P(x, f, u):
    return (-x, -u, GRIP_Z - f)


def D(x, f, u):
    return (-x, -u, -f)


def setup(name, hexes, glows):
    mk.setup(name, hexes, glows, px_height=1, height=1, texel=0.03, seed=11, grain=0.22)


def group(name, x=0.0, f=0.0, u=0.0):
    mk.group(name + "_Grp", P(x, f, u))


def emit(name, grp, verts, faces, cols=None, glow=None):
    """verts dans le repère de travail, une couleur par sommet ; faces retournées vers l'extérieur."""
    v = [P(*p) for p in verts]
    if mk.volume(v, faces) < 0:
        faces = [f[::-1] for f in faces]
    g = grp + "_Grp"
    if glow:
        return mk.add(name, v, faces, g, mats=[vk.mat(glow)] * len(faces))
    return mk.add(name, v, faces, g, cols=[[cols[i] for i in f] for f in faces])


def basis(d):
    d = Vector(d).normalized()
    ref = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((0, 1, 0))
    s = d.cross(ref).normalized()
    return d, s, s.cross(d).normalized()


def turn(name, grp, prof, o=(0, 0, 0), d=(0, 1, 0), seg=14, flat=(1, 1), glow=None, paint=None):
    """Pièce tournée : prof = [(distance le long de d, rayon, couleur)]. paint(i, angle, couleur) -> couleur."""
    d, s, t = basis(d)
    o = Vector(o)
    v, c = [], []
    for i, (h, r, col) in enumerate(prof):
        for j in range(seg):
            a = (j + 0.5) / seg * math.tau
            v.append(tuple(o + d * h + s * math.cos(a) * r * flat[0] + t * math.sin(a) * r * flat[1]))
            c.append(None if glow else paint(i, a, col) if paint else col)
    f = [[i * seg + j, i * seg + (j + 1) % seg, (i + 1) * seg + (j + 1) % seg, (i + 1) * seg + j]
         for i in range(len(prof) - 1) for j in range(seg)]
    f += [list(range(seg))[::-1], [(len(prof) - 1) * seg + j for j in range(seg)]]
    return emit(name, grp, v, f, c, glow)


def ring(name, grp, c, axis, R, r, col, seg=18, seg2=7, glow=None, squash=1.0):
    """Anneau ; col peut être une fonction de l'angle."""
    d, s, t = basis(axis)
    o = Vector(c)
    v, cc, f = [], [], []
    for i in range(seg):
        a = i / seg * math.tau
        e = s * math.cos(a) + t * math.sin(a) * squash
        for j in range(seg2):
            b = j / seg2 * math.tau
            v.append(tuple(o + e * (R + r * math.cos(b)) + d * r * math.sin(b)))
            cc.append(col(a) if callable(col) else col)
        for j in range(seg2):
            k, q = (i + 1) % seg, (j + 1) % seg2
            f.append([i * seg2 + j, k * seg2 + j, k * seg2 + q, i * seg2 + q])
    return emit(name, grp, v, f, cc, glow)


def egg(name, grp, c, r, col, top=None, sub=3, glow=None, paint=None, tilt=0.0):
    """Ellipsoïde de rayons r = (x, f, u), dégradé du bas (col) vers le haut (top) ; tilt = tangage (degrés)."""
    r = r if isinstance(r, tuple) else (r, r, r)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1)
    R = Matrix.Rotation(math.radians(tilt), 3, "X")
    n = [v.co.copy() for v in bm.verts]
    f = [[v.index for v in q.verts] for q in bm.faces]
    bm.free()
    v = [tuple(Vector(c) + R @ Vector((p.x * r[0], p.y * r[1], p.z * r[2]))) for p in n]
    top = top or col
    cols = None if glow else [paint(p) if paint else mix(col, top, (p.z + 1) / 2) for p in n]
    return emit(name, grp, v, f, cols, glow)


def tube(name, grp, pts, r, col, col2=None, sides=8, sub=4, flat=1.0, glow=None):
    return mk.tube(name, [P(*p) for p in pts], r, col, grp + "_Grp", sides=sides, sub=sub, col2=col2, flat=flat, glow=glow)


def spike(name, grp, p, d, length, width, col, tip, sides=5, belly=0.2):
    return mk.spike(name, P(*p), D(*d), length, width, col, tip, grp + "_Grp", sides=sides, belly=belly)


def leaf(name, grp, p, d, n, length, width, col, tip, bend=0.0, thick=0.14):
    return mk.leaf(name, P(*p), D(*d), D(*n), length, width, col, tip, grp + "_Grp", bend=bend, thick=thick)


def block(name, grp, c, s, col, top=None, ch=None, taper=(1, 1), glow=None, rot=(0, 0, 0)):
    """Boîte chanfreinée, s = (x, f, u) ; col = arrière, top = avant (sens du tir) ; taper = échelle (x, u) de l'avant."""
    hx, hf, hu = (q / 2 for q in s)
    ch = min(s) * 0.16 if ch is None else ch
    R = Matrix.Rotation(math.radians(rot[1]), 3, "Y") @ Matrix.Rotation(math.radians(rot[0]), 3, "X") @ Matrix.Rotation(math.radians(rot[2]), 3, "Z")
    pts = []
    for sx in (-1, 1):
        for sf in (-1, 1):
            for su in (-1, 1):
                tx, tu = taper if sf > 0 else (1, 1)
                for k in ((0, ch, ch), (ch, 0, ch), (ch, ch, 0)):
                    q = Vector((sx * (hx * tx - k[0]), sf * (hf - k[1]), su * (hu * tu - k[2])))
                    pts.append(tuple(Vector(c) + R @ q))
    bm = bmesh.new()
    for p in pts:
        bm.verts.new(p)
    bmesh.ops.convex_hull(bm, input=bm.verts)
    bmesh.ops.dissolve_limit(bm, angle_limit=0.02, verts=bm.verts, edges=bm.edges)
    bm.verts.index_update()
    v = [tuple(q.co) for q in bm.verts]
    f = [[q.index for q in w.verts] for w in bm.faces]
    bm.free()
    lo, hi = min(q[1] for q in v), max(q[1] for q in v)
    return emit(name, grp, v, f, [mix(col, top or col, (q[1] - lo) / max(1e-6, hi - lo)) for q in v], glow)


def plate(name, grp, c, U, V, outline, thick, col, edge=None, glow=None, dome=0.0):
    """Plaque découpée dans le plan (U, V) ; dome : centre bombé des deux côtés (étoile à facettes)."""
    U, V = Vector(U).normalized(), Vector(V).normalized()
    N, o, n = U.cross(V), Vector(c), len(outline)
    v = [tuple(o + U * a + V * b + N * w) for w in (-thick / 2, thick / 2) for a, b in outline]
    v += [tuple(o - N * (thick / 2 + dome)), tuple(o + N * (thick / 2 + dome))]
    f = [[j, (j + 1) % n, n + (j + 1) % n, n + j] for j in range(n)]
    f += [[(j + 1) % n, j, 2 * n] for j in range(n)] + [[n + j, n + (j + 1) % n, 2 * n + 1] for j in range(n)]
    return emit(name, grp, v, f, [edge or col] * (2 * n) + [col] * 2, glow)


def star(R, r, points=5, turn_deg=90.0):
    return [((R if i % 2 == 0 else r) * math.cos(a), (R if i % 2 == 0 else r) * math.sin(a))
            for i in range(points * 2) for a in (math.radians(turn_deg) + i * math.pi / points,)]


def radial(a, r):
    """(x, u) à la distance r, azimut a en degrés (0 = droite, 90 = haut), comme SkinMotion."""
    return r * math.cos(math.radians(a)), r * math.sin(math.radians(a))


# ------------------------------------------------------------------ rendus et sauvegarde
def finish(folder, render=True):
    """Lissage par angle, deux rendus (vus comme le joueur les voit : avant vers le haut), .blend."""
    os.makedirs(folder, exist_ok=True)
    tris = 0
    for o in vk.mesh_objects():
        o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons))
        o.data.set_sharp_from_angle(angle=math.radians(38))
        tris += sum(len(p.vertices) - 2 for p in o.data.polygons)
    print("SKIN", vk.S["name"], tris, "triangles,", len([g for g in vk.GROUPS]), "groupes")
    sc = vk.S["scene"]
    w = bpy.data.worlds.new("W")  # aussi demandé par export_monster_mesh.py (ombres de contact)
    sc.world = w
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(folder, vk.S["name"] + ".blend"), compress=True)
    if not render:
        return
    try:
        sc.render.engine = "BLENDER_EEVEE"
    except TypeError:
        pass
    sc.render.resolution_x = sc.render.resolution_y = 560
    sc.view_settings.view_transform = "Standard"
    sc.eevee.taa_render_samples = 16
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (*vk.srgb("8fa6b8"), 1)
    bg.inputs[1].default_value = 0.55
    lo, hi = vk.bounds()
    c, size = (lo + hi) / 2, (hi - lo).length
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.lens = 85
    suns = []
    for e in (3.2, 0.9):
        ld = bpy.data.lights.new("Sun", "SUN")
        ld.energy, ld.angle = e, 0.3
        s = bpy.data.objects.new("Sun", ld)
        sc.collection.objects.link(s)
        suns.append(s)

    def look(direction, up):
        z = Vector(direction).normalized()  # l'axe +Z de la caméra s'éloigne du sujet
        x = Vector(up).cross(z).normalized()
        return Matrix((x, z.cross(x), z)).transposed().to_4x4()

    for name, d in (("top", (0.55, -0.45, 1.0)), ("side", (1.0, 0.35, 0.3))):
        # avant de l'objet vers le haut à droite de l'image
        up = Vector(D(0, 1, 0)) + Vector(D(-0.5 if name == "top" else 0, 0, 0.6 if name == "side" else 0))
        cam.matrix_world = Matrix.Translation(c + Vector(D(*d)).normalized() * size * 2.75) @ look(D(*d), up)
        suns[0].matrix_world = look(D(d[0] - 0.9, d[1] + 0.5, d[2] + 0.8), up)
        suns[1].matrix_world = look(D(d[0] + 1.2, d[1] - 0.5, d[2] - 0.4), up)
        sc.render.filepath = os.path.join(folder, f"{vk.S['name']}_{name}.png")
        bpy.ops.render.render(write_still=True)
