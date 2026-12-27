"""Pièces 3D des attaques d'Astral-Nexus (planches du porteur, 26/12/2026) : cristaux, anneaux, hélice, orbe, dôme...

Lancer (racine du repo) :
  blender --background --factory-startup --python tools/blender/build_nexus_attacks.py -- assets/monsters/astral_nexus/attacks
Sorties : NexusAttacks.glb (un objet par pièce, à publier), ramp.png (palette), preview.png (contrôle), .blend.
Chaque pièce a un rayon de 1 (échelle réglée en jeu) et est centrée. Repère écrit comme dans Roblox : Y en haut,
avant = -Z ; anneaux dans le plan XY (axe Z). GLOW = pièces lumineuses, sans texture (Neon, teintées en jeu).
"""
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

OUT = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
TAU = 2 * math.pi
random.seed(7)

# --- Palette : une bande par matière, dégradé en u, éclairage de la facette en v
BANDS = {
    "crystal": ["3a0a1c", "8c1030", "d81e3c", "ff4a2a", "ff9a2e", "ffe070"],
    "gold": ["8a4a12", "c87a1c", "f0aa2c", "ffc84a", "ffe68a", "fff4c4"],
    "dark": ["140e18", "221826", "30222e", "46303a", "6a3a3c", "b0402c"],
}
WIDTH, ROWS, CELL = 256, 6, 8


def rgb(text):
    return [int(text[i : i + 2], 16) / 255 for i in (0, 2, 4)]


def make_ramp():
    height = len(BANDS) * ROWS * CELL
    image = bpy.data.images.new("NexusRamp", WIDTH, height)
    pixels = [0.0] * (WIDTH * height * 4)
    for b, stops in enumerate(BANDS.values()):
        colors = [rgb(s) for s in stops]
        for y in range(ROWS * CELL):
            shade = 0.72 + 0.5 * (y // CELL) / (ROWS - 1)
            for x in range(WIDTH):
                t = x / (WIDTH - 1) * (len(colors) - 1)
                i = min(int(t), len(colors) - 2)
                at = ((b * ROWS * CELL + y) * WIDTH + x) * 4
                for c in range(3):
                    v = colors[i][c] + (colors[i + 1][c] - colors[i][c]) * (t - i)
                    pixels[at + c] = min(1, v * shade)
                pixels[at + 3] = 1
    image.pixels = pixels
    image.filepath_raw = os.path.join(OUT, "ramp.png")
    image.file_format = "PNG"
    image.save()
    return image


class Shape:
    """Faces (points Roblox, matière, dégradé par point)."""

    def __init__(self):
        self.faces = []

    def face(self, points, band, ramp, shade=None):
        self.faces.append((
            [Vector(p) for p in points],
            band,
            ramp if isinstance(ramp, (list, tuple)) else [ramp] * len(points),
            random.random() if shade is None else shade,
        ))

    def hull(self, points, band, ramp):
        """Enveloppe convexe ; ramp(point) -> dégradé."""
        mesh = bmesh.new()
        for p in points:
            mesh.verts.new(p)
        bmesh.ops.convex_hull(mesh, input=mesh.verts)
        bmesh.ops.dissolve_limit(mesh, angle_limit=0.02, verts=mesh.verts, edges=mesh.edges)
        mesh.normal_update()
        for f in mesh.faces:
            light = 0.5 + 0.35 * f.normal.y + random.uniform(-0.15, 0.15)
            pts = [v.co.copy() for v in f.verts]
            self.face(pts, band, [ramp(p) for p in pts], min(0.99, max(0, light)))
        mesh.free()

    def crystal(self, base, tip, width, band="crystal", sides=6, hot=True, neck=0.62):
        """Prisme pointu de base à tip ; hot = lumineux à la base, sombre à la pointe."""
        base, tip = Vector(base), Vector(tip)
        axis = tip - base
        length = axis.length
        turn = axis.normalized().to_track_quat("Z", "Y").to_matrix()
        points = [tip]
        spin = random.uniform(0, TAU)
        for i in range(sides):
            a = spin + i / sides * TAU
            flat = turn @ Vector((math.cos(a), math.sin(a), 0))
            points.append(base + flat * width * 0.55)
            points.append(base + axis * neck * random.uniform(0.85, 1.05) + flat * width)

        def ramp(p):
            t = max(0, min(1, (p - base).dot(axis) / length**2))
            return (0.92 - 0.72 * t) if hot else (0.25 + 0.3 * t)

        self.hull(points, band, ramp)

    def box(self, center, size, frame, band, low, high):
        points = [
            Vector(center) + frame @ Vector((x * size[0] / 2, y * size[1] / 2, z * size[2] / 2))
            for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)
        ]
        self.hull(points, band, lambda p: random.uniform(low, high))

    def arc(self, start, stop, r0, r1, depth, segments, band, low, high):
        """Morceau d'anneau à section carrée (plan XY), biseauté par ses facettes."""
        for i in range(segments):
            a, b = start + (stop - start) * i / segments, start + (stop - start) * (i + 1) / segments
            tone = random.uniform(low, high)
            corner = lambda ang, r, z: (math.cos(ang) * r, math.sin(ang) * r, z)
            d = depth / 2
            for quad, light in (
                ([(a, r1, -d), (b, r1, -d), (b, r1, d), (a, r1, d)], 0.75),
                ([(b, r0, -d), (a, r0, -d), (a, r0, d), (b, r0, d)], 0.2),
                ([(a, r0, d), (a, r1, d), (b, r1, d), (b, r0, d)], 0.95),
                ([(a, r1, -d), (a, r0, -d), (b, r0, -d), (b, r1, -d)], 0.95),
            ):
                self.face([corner(*q) for q in quad], band, tone, light)
            if i == 0:
                self.face([corner(a, r0, -d), corner(a, r1, -d), corner(a, r1, d), corner(a, r0, d)], band, tone, 0.4)
            if i == segments - 1:
                self.face([corner(b, r1, -d), corner(b, r0, -d), corner(b, r0, d), corner(b, r1, d)], band, tone, 0.4)

    def bounds(self, half):
        """Points minuscules aux coins : la pièce reste centrée sur son axe."""
        h = Vector(half)
        for s in (-1, 1):
            p = h * s
            e = 0.0006
            self.face([p, p - Vector((e * s, 0, 0)), p - Vector((0, e * s, 0))], "gold", 0.5, 0.5)


def spin_z(a):
    return Matrix.Rotation(a, 3, "Z")


def sphere_points(count):
    for i in range(count):
        y = 1 - 2 * (i + 0.5) / count
        a = i * 2.39996
        r = math.sqrt(1 - y * y)
        yield Vector((math.cos(a) * r, y, math.sin(a) * r))


def ico(level):
    mesh = bmesh.new()
    bmesh.ops.create_icosphere(mesh, subdivisions=level, radius=1)
    faces = [[v.co.copy() for v in f.verts] for f in mesh.faces]
    edges = [(e.verts[0].co.copy(), e.verts[1].co.copy()) for e in mesh.edges]
    mesh.free()
    return faces, edges


def strut(shape, a, b, width):
    """Trait à section triangulaire, posé sur une sphère."""
    a, b = Vector(a), Vector(b)
    axis = (b - a).normalized()
    up = ((a + b) / 2).normalized()
    side = axis.cross(up).normalized()
    ring = [side * width, -side * width, up * width * 1.3]
    for i in range(3):
        j = (i + 1) % 3
        shape.face([a + ring[i], a + ring[j], b + ring[j], b + ring[i]], "gold", 0.9)


def shard():
    s = Shape()
    s.crystal((0, 0, 0.55), (0, 0, -1), 0.34, neck=0.45)
    s.crystal((0, 0, 0.5), (0, 0, 1), 0.3, neck=0.12)
    return s


def cluster():
    s = Shape()
    for i in range(14):
        a = i / 14 * TAU + random.uniform(-0.15, 0.15)
        out = Vector((math.cos(a), 0, math.sin(a)))
        inner = i % 2 == 0
        r, tall = (0.38, random.uniform(0.85, 1.25)) if inner else (0.62, random.uniform(0.45, 0.8))
        s.crystal(out * r * 0.8, out * (r + tall * (0.3 if inner else 0.5)) + Vector((0, tall, 0)), 0.13 if inner else 0.1, sides=5)
    for i in range(12):
        a = i / 12 * TAU
        size = random.uniform(0.14, 0.24)
        s.box((math.cos(a) * 0.86, size * 0.35, math.sin(a) * 0.86), (size, size, size),
              Matrix.Rotation(random.uniform(0, 3), 3, (random.random(), 1, random.random())), "dark", 0.1, 0.5)
    return s


def burst():
    s = Shape()
    for i, d in enumerate(sphere_points(30)):
        far = 1.0 if i % 3 == 0 else random.uniform(0.62, 0.85)
        s.crystal(d * 0.12, d * far, random.uniform(0.075, 0.12), sides=5, band="dark" if i % 7 == 3 else "crystal")
    s.bounds((1, 1, 1))
    return s


def ring():
    s = Shape()
    s.arc(0, TAU, 0.8, 0.92, 0.12, 28, "gold", 0.35, 0.6)
    for i in range(8):
        a = i / 8 * TAU
        dark = i % 4 == 1
        s.box((math.cos(a) * 0.86, math.sin(a) * 0.86, 0), (0.24, 0.2, 0.26) if dark else (0.2, 0.13, 0.21),
              spin_z(a), "dark" if dark else "gold", 0.15 if dark else 0.55, 0.5 if dark else 0.85)
    s.bounds((1, 1, 0.13))
    return s


def segments():
    s = Shape()
    for i in range(8):
        a = i / 8 * TAU
        s.arc(a + 0.07, a + TAU / 8 - 0.07, 0.78, 0.98, 0.16, 3, "crystal", 0.25, 0.5)
        s.arc(a + 0.1, a + TAU / 8 - 0.1, 0.74, 0.78, 0.19, 3, "gold", 0.5, 0.75)
    s.bounds((1, 1, 0.1))
    return s


def cog():
    s = Shape()
    steps = 40
    for i in range(steps):  # cran voxel : rayon en escalier
        a = i / steps * TAU
        r = 0.8 + 0.02 * (i % 2)
        s.arc(a, a + TAU / steps, r - 0.07, r + 0.05, 0.13, 1, "gold", 0.35, 0.65)
    for i in range(8):
        a = i / 8 * TAU
        frame = spin_z(a)
        s.box(frame @ Vector((0.87, 0, 0)), (0.1, 0.2, 0.17), frame, "gold", 0.5, 0.7)
        s.box(frame @ Vector((0.94, 0, 0)), (0.12, 0.09, 0.11), frame, "gold", 0.75, 0.95)
    s.bounds((1, 1, 0.1))
    return s


def helix():
    """Un tour de double hélice le long de Z (longueur 2, raccordable)."""
    s = Shape()
    steps = 22
    for strand, (phase, wide, low, high) in enumerate(((0, 0.27, 0.22, 0.62), (math.pi, 0.17, 0.5, 0.85))):
        rings = []
        for i in range(steps + 1):
            t = i / steps
            a = phase + t * TAU
            center = Vector((math.cos(a) * 0.78, math.sin(a) * 0.78, 1 - 2 * t))
            out = Vector((math.cos(a), math.sin(a), 0))
            fat = wide * (1 if i in (0, steps) else 0.82 + 0.36 * (i % 2))
            twist = i * 0.5 if i not in (0, steps) else 0
            rings.append([
                center + (out * math.cos(q) + Vector((0, 0, 1)) * math.sin(q)) * fat * (0.75 if k % 2 else 1)
                for k, q in ((k, k / 5 * TAU + twist) for k in range(5))
            ])
        for i in range(steps):
            for k in range(5):
                n = (k + 1) % 5
                tone = random.uniform(low, high)
                s.face([rings[i][k], rings[i][n], rings[i + 1][n], rings[i + 1][k]], "crystal", tone)
    for i in range(7):  # obsidienne qui suit l'hélice fine
        a = math.pi / 2 + i / 7 * TAU
        size = random.uniform(0.12, 0.2)
        s.box((math.cos(a) * 0.95, math.sin(a) * 0.95, 1 - 2 * (i + 0.5) / 7), (size,) * 3,
              Matrix.Rotation(a, 3, (1, 1, 0)), "dark", 0.1, 0.5)
    return s


def orb():
    s = Shape()
    for tri in ico(2)[0]:
        middle = sum(tri, Vector()) / 3
        s.face(tri, "crystal", 0.24 + 0.34 * random.random(), min(0.99, max(0, 0.5 + 0.4 * middle.y + random.uniform(-0.2, 0.2))))
    return s


def cracks():
    s = Shape()
    for a, b in ico(2)[1]:
        if random.random() < 0.5:
            strut(s, a * 1.0, b * 1.0, random.uniform(0.012, 0.03))
    s.bounds((1.04, 1.04, 1.04))
    return s


def dome():
    """Demi-sphère en gradins de blocs."""
    s = Shape()
    layers, sides = 8, 24
    for k in range(layers):
        y0, y1 = k / layers, (k + 1) / layers
        r = math.sqrt(max(0.02, 1 - (y0 + 0.02) ** 2))
        r_up = math.sqrt(max(0.0, 1 - (y1 + 0.02) ** 2)) if k < layers - 1 else 0
        for i in range(sides):
            a, b = i / sides * TAU, (i + 1) / sides * TAU
            bump = 1 + (0.025 if (i + k) % 2 else 0)
            tone = 0.22 + 0.3 * random.random() + 0.18 * y0
            p = lambda ang, rad, y: (math.cos(ang) * rad, y, math.sin(ang) * rad)
            s.face([p(b, r * bump, y0), p(a, r * bump, y0), p(a, r * bump, y1), p(b, r * bump, y1)], "crystal", tone, 0.25 + 0.5 * random.random())
            s.face([p(b, r * bump, y1), p(a, r * bump, y1), p(a, r_up, y1), p(b, r_up, y1)][: 4 if r_up > 0 else 3], "crystal", tone + 0.12, 0.9)
    return s


def dome_cracks():
    s = Shape()
    for a, b in ico(3)[1]:
        if a.y > 0.02 and b.y > 0.02 and random.random() < 0.36:
            strut(s, a * 1.03, b * 1.03, random.uniform(0.01, 0.024))
    s.bounds((1.05, 0, 1.05))
    return s


def cube():
    """Obsidienne éclatée en 8 blocs : le jour entre eux laisse voir un cœur lumineux ajouté en jeu."""
    s = Shape()
    for x in (-1, 1):
        for y in (-1, 1):
            for z in (-1, 1):
                size = 0.9 + random.uniform(-0.04, 0.05)
                points = []
                for cx in (-1, 1):
                    for cy in (-1, 1):
                        for cz in (-1, 1):
                            for axis in range(3):  # coins biseautés
                                corner = [cx, cy, cz]
                                corner[axis] *= 0.86
                                points.append(Vector((x, y, z)) * 0.53 + Vector(corner) * size / 2)
                s.hull(points, "dark", lambda p: 0.1 + 0.5 * max(0, 1 - p.length / 1.3) + random.uniform(0, 0.12))
    return s


def star():
    s = Shape()
    for i in range(8):
        long = 1 if i % 2 == 0 else 0.55
        a = i / 8 * TAU
        tip = Vector((math.cos(a) * long, math.sin(a) * long, 0))
        for side in (-1, 1):
            b = a + side * TAU / 16
            notch = Vector((math.cos(b) * 0.17, math.sin(b) * 0.17, 0))
            for z in (-0.13, 0.13):
                tri = [tip, notch, Vector((0, 0, z))]
                s.face(tri, "gold", 0.9)
                s.face(tri[::-1], "gold", 0.9)
    s.bounds((1, 1, 0.13))
    return s


def flame():
    """Croissant de flammes : 220 degrés, épais à l'avant, effilé et déchiqueté à l'arrière."""
    s = Shape()
    steps = 26
    rows = []
    for i in range(steps + 1):
        t = i / steps
        a = t * math.radians(220)
        fat = math.sin(math.pi * min(1, t * 1.02) ** 0.62) * 0.3 + 0.004
        jag = (0.1 * fat / 0.3 if i % 3 == 1 else 0)
        d = Vector((math.cos(a), math.sin(a), 0))
        middle = 0.8 - 0.05 * t
        rows.append([d * (middle + fat * 0.62 + jag), d * middle + Vector((0, 0, fat * 0.36)),
                     d * (middle - fat * 0.55), d * middle - Vector((0, 0, fat * 0.36))])
    for i in range(steps):
        for k in range(4):
            n = (k + 1) % 4
            s.face([rows[i][k], rows[i][n], rows[i + 1][n], rows[i + 1][k]], "gold", 0.9)
    s.bounds((1.05, 1.05, 0.1))
    return s


def halo():
    s = Shape()
    s.arc(0, TAU, 0.955, 1.0, 0.045, 40, "gold", 0.9, 0.9)
    return s


def sun_ring():
    """Anneau au sol bordé de rayons (planche 3)."""
    s = Shape()
    s.arc(0, TAU, 0.7, 0.74, 0.03, 36, "gold", 0.9, 0.9)
    s.arc(0, TAU, 0.6, 0.615, 0.03, 36, "gold", 0.9, 0.9)
    for i in range(16):
        a = i / 16 * TAU
        long = 1 if i % 2 == 0 else 0.86
        d, n = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        for z in (-0.02, 0.02):
            tri = [d * 0.73 + n * 0.045, d * long, d * 0.73 - n * 0.045]
            tri = [p + Vector((0, 0, z)) for p in tri]
            s.face(tri, "gold", 0.9)
            s.face(tri[::-1], "gold", 0.9)
    s.bounds((1, 1, 0.03))
    return s


GLOW = {"Cracks", "DomeCracks", "Star", "Flame", "Halo", "SunRing"}
PIECES = {
    "Shard": shard, "Cluster": cluster, "Burst": burst, "Ring": ring, "Segments": segments, "Cog": cog,
    "Helix": helix, "Orb": orb, "Cracks": cracks, "Dome": dome, "DomeCracks": dome_cracks, "Cube": cube,
    "Star": star, "Flame": flame, "Halo": halo, "SunRing": sun_ring,
}


NAMES = ("NexusAttacks", "nexus_attacks")  # fichiers écrits


def to_blender(p):
    return Vector((p.x, -p.z, p.y))


def build(name, shape, material):
    mesh = bpy.data.meshes.new(name)
    points, faces, uvs = [], [], []
    names = list(BANDS)
    for pts, band, ramp, shade in shape.faces:
        faces.append(list(range(len(points), len(points) + len(pts))))
        points += [to_blender(p) for p in pts]
        row = (names.index(band) * ROWS + min(ROWS - 1, int(shade * ROWS)) + 0.5) / (len(names) * ROWS)
        uvs += [(min(0.99, max(0.01, u)), row) for u in ramp]
    mesh.from_pydata(points, [], faces)
    layer = mesh.uv_layers.new(name="UV")
    for i, uv in enumerate(uvs):
        layer.data[i].uv = uv
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if name not in ("Star", "SunRing", "Helix", "Flame"):  # faces doubles ou tubes : sens déjà géré plus bas
        fix_normals(mesh)
    elif name in ("Helix", "Flame"):
        fix_normals(mesh)
    return obj


def fix_normals(mesh):
    """Sommets soudés puis normales vers l'extérieur (les UV par coin sont gardées)."""
    b = bmesh.new()
    b.from_mesh(mesh)
    bmesh.ops.remove_doubles(b, verts=b.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(b, faces=b.faces)
    b.to_mesh(mesh)
    b.free()
    for polygon in mesh.polygons:
        polygon.use_smooth = False


def make_material(name, image):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = 0.6
    if image:
        texture = nodes.new("ShaderNodeTexImage")
        texture.image = image
        texture.interpolation = "Closest"
        links.new(texture.outputs["Color"], bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = (1, 0.35, 0.1, 1)
        bsdf.inputs["Emission Color"].default_value = (1, 0.35, 0.1, 1)
        bsdf.inputs["Emission Strength"].default_value = 1
    return material


def main():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)
    image = make_ramp()
    solid, glow = make_material("Solid", image), make_material("Glow", None)
    objects = {}
    for name, make in PIECES.items():
        random.seed(name)
        objects[name] = build(name, make(), glow if name in GLOW else solid)
        mesh = objects[name].data
        mesh.calc_loop_triangles()
        print(f"{name}: {len(mesh.loop_triangles)} triangles, {[round(d, 3) for d in objects[name].dimensions]}")
    for obj in objects.values():
        obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, NAMES[0] + ".glb"), export_format="GLB",
                              use_selection=True, export_apply=True, export_yup=True)
    # Planche de contrôle
    for i, obj in enumerate(objects.values()):
        obj.location = ((i % 6) * 2.5, 0, -(i // 6) * 2.6)
        if obj.name in ("Helix", "Shard", "Ring", "Segments", "Cog", "Flame", "SunRing"):
            obj.rotation_euler = (0.35, 0, 0.6)
        else:
            obj.rotation_euler = (0.3, 0, 0.3)
    scene = bpy.context.scene
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = 15.5
    camera.location, camera.rotation_euler = (6.25, -20, -2.6), (math.pi / 2, 0, 0)
    scene.collection.objects.link(camera)
    scene.camera = camera
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy, sun.rotation_euler = 3, (0.7, 0.3, 0.4)
    scene.collection.objects.link(sun)
    scene.world = bpy.data.worlds.new("World")
    scene.world.use_nodes = True
    background = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
    background.inputs[0].default_value, background.inputs[1].default_value = (0.55, 0.75, 0.65, 1), 0.7
    scene.view_settings.view_transform = "Standard"
    scene.render.resolution_x, scene.render.resolution_y = 1500, 800
    scene.render.filepath = os.path.join(OUT, "preview.png")
    bpy.ops.render.render(write_still=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, NAMES[1] + ".blend"))


if __name__ == "__main__":  # build_kraken_attacks.py réutilise ses outils
    main()
