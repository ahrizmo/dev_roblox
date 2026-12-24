"""Aides communes des familiers (tools/blender/pets/build_<familier>.py), au-dessus de mesh_kit / voxel_kit.

Coordonnées en pixels de la planche agrandie 2 fois ; X = gauche du familier, -Y = devant, Z = haut.
Chaque partie mobile a son groupe (pivot) : prêt pour une animation, aucune n'est faite ici.
"""

import math
import os
import random
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
from mathutils import Vector  # noqa: E402


def noise(*q):
    return random.Random(hash(tuple(round(v) for v in q))).random()


def pick(r, *cs):
    return cs[min(len(cs) - 1, int(r * len(cs)))]


def inside(pts):
    """Test « dans le polygone » vectorisé."""

    def f(A, B):
        A, B = np.asarray(A, float), np.asarray(B, float)
        m = np.zeros(np.broadcast(A, B).shape, bool)
        for (x0, y0), (x1, y1) in zip(pts, pts[1:] + pts[:1]):
            if y0 != y1:
                m ^= ((y0 > B) != (y1 > B)) & (A < (x1 - x0) * (B - y0) / (y1 - y0) + x0)
        return m

    return f


def near(pts):
    """Distance à une ligne brisée, vectorisée."""

    def f(A, B):
        A, B = np.asarray(A, float), np.asarray(B, float)
        best = np.full(np.broadcast(A, B).shape, 1e9)
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            dx, dy = x1 - x0, y1 - y0
            t = np.clip(((A - x0) * dx + (B - y0) * dy) / (dx * dx + dy * dy), 0, 1)
            best = np.minimum(best, np.hypot(A - x0 - t * dx, B - y0 - t * dy))
        return best

    return f


def cube(name, p, s, col, grp, **kw):
    s = s if isinstance(s, tuple) else (s, s, s)
    return mk.cbox(name, p, s, col, grp, ch=kw.pop("ch", min(s) * 0.09), **kw)


def pixel_flower(name, p, normal, s, petal, heart, grp, sym=False):
    """Fleur en croix : quatre pétales carrés et un cœur, dans le plan perpendiculaire à `normal`."""
    n = Vector(normal).normalized()
    _, a, b = mk._frame(n, (0, 0, 1) if abs(n.z) < 0.9 else (0, 1, 0))
    R = [a, b, n]
    for i, (u, v, c, h) in enumerate(((0, 0, heart, 1.0), (1, 0, petal, 0.7), (-1, 0, petal, 0.7), (0, 1, petal, 0.7), (0, -1, petal, 0.7))):
        o = Vector(p) + a * u * s + b * v * s
        pts = [tuple(o + R[0] * x * s * 0.52 + R[1] * y * s * 0.52 + R[2] * z * s * 0.6)
               for x in (-1, 1) for y in (-1, 1) for z in (-0.6, h)]
        mk.hull(f"{name}_{i}", pts, c, grp, sym=sym)


def gem_material(rough=0.25, glow=0.12):
    """Couleur par sommet, brillante et sans grain : cristaux et bulles."""
    if "gem" not in vk.MATS:
        m = bpy.data.materials.new("gem")
        nt = m.node_tree
        b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        b.inputs["Roughness"].default_value = rough
        at = nt.nodes.new("ShaderNodeAttribute")
        at.attribute_name = "Col"
        nt.links.new(at.outputs["Color"], b.inputs["Base Color"])
        nt.links.new(at.outputs["Color"], b.inputs["Emission Color"])
        b.inputs["Emission Strength"].default_value = glow
        vk.MATS["gem"] = m
    return vk.MATS["gem"]


def gem(name, p, d, length, width, pal, grp, sides=6, spin=0.0, prof=((0, 0.4), (0.3, 1.0), (0.62, 0.86)), sym=False, flat=1.0):
    """Cristal à facettes : anneaux du profil (part de la longueur, part de la largeur) puis pointe ; teinte par facette."""
    d, s, t = mk._frame(d)
    p = Vector(p)
    v = [tuple(p + d * length * h + (s * math.cos(a) + t * math.sin(a) * flat) * width / 2 * w)
         for h, w in prof for a in (spin + j / sides * math.tau for j in range(sides))]
    v.append(tuple(p + d * length))
    f, c = [list(range(sides))[::-1]], [[pal[0]] * sides]
    n = len(prof)
    for i in range(n):
        for j in range(sides):
            k = (j + 1) % sides
            lo, hi = pal[(j + i) % len(pal)], pal[(j + i + 1) % len(pal)]
            if i < n - 1:
                f.append([i * sides + j, i * sides + k, (i + 1) * sides + k, (i + 1) * sides + j])
                c.append([lo, lo, hi, hi])
            else:
                f.append([i * sides + j, i * sides + k, n * sides])
                c.append([lo, lo, mk.mix(hi, "ffffff", 0.35)])
    if mk.volume(v, f) < 0:
        f, c = [q[::-1] for q in f], [q[::-1] for q in c]
    return mk.add(name, v, f, grp, cols=c, mats=[gem_material()] * len(f), sym=sym)


def finish(name):
    """Rendus et sauvegarde ; brouillon rapide avec DRAFT=<dossier> (voir mesh_kit.done)."""
    out, render, _ = vk.parse_out(f"assets/pets/{name}")
    im = bpy.data.images.get("px_noise")
    if im:  # grain des couleurs par sommet deux fois plus léger que sur les monstres : surfaces plus propres
        a = np.array(im.pixels[:], dtype=np.float32).reshape(-1, 4)
        a[:, :3] = 0.5 + (a[:, :3] - 0.5) * 0.4
        im.pixels.foreach_set(a.ravel())
        im.pack()
    mk.studio = _studio
    aim = vk.aim
    vk.aim = lambda az, el, pad=1.0: (aim(az, el, pad * 0.74), _follow())
    mk.done(out, f"{name}.blend", render, False)


_base_studio = mk.studio


def _studio():
    """Studio clair, sans mur du fond, avec une lumière douce qui suit la caméra : les quatre vues sont comparables."""
    _base_studio()
    bpy.data.objects.remove(bpy.data.objects["Studio_Backdrop"])
    bg = next(n for n in vk.S["scene"].world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (*vk.srgb("dfe6e0"), 1)  # presque neutre : ne teinte pas le modèle en vert
    for o in bpy.data.objects:
        if o.type == "LIGHT":
            o.data.energy *= 0.55
    ld = bpy.data.lights.new("CameraSun", "SUN")
    ld.energy, ld.angle = 1.5, 0.5
    o = bpy.data.objects.new("CameraSun", ld)
    vk.S["scene"].collection.objects.link(o)


def _follow():
    e = vk.S["cam"].rotation_euler.copy()
    e.x -= math.radians(28)
    e.z -= math.radians(24)
    bpy.data.objects["CameraSun"].rotation_euler = e
