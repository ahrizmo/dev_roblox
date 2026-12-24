# Grappins de Hook Hunters (style arrondi low-poly), d'après la planche « Grappling hooks by zone ».
# Re-exécutable : efface la collection "Grapples" puis reconstruit les trois grappins côte à côte.
#
# Dans Blender (onglet Scripting ou MCP) : exec(open(r"<repo>/tools/blender/build_grapples.py").read())
# En ligne de commande (rendus + export FBX/JSON pour Roblox) :
#   blender --background --factory-startup --python tools/blender/build_grapples.py -- <dossier_sortie> [render] [export]
#
# Unités : 1 unité Blender = 1 stud. Z = haut, avant = -Y. Les griffes ont leur origine sur leur charnière
# (point de rotation de l'animation d'ouverture côté Roblox).

import json
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

RNG = random.Random(7)
COLLECTION = "Grapples"
SPACING = 2.6  # écart entre les grappins (rendu)


# ---------------------------------------------------------------- matériaux
def hex_lin(h):
    h = h.lstrip("#")
    c = [int(h[i : i + 2], 16) / 255 for i in (0, 2, 4)]
    return [(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4) for x in c] + [1.0]


def mat(name, hexc, rough=0.75, metal=0.0, emit=0.0, rbx="SmoothPlastic"):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    col = hex_lin(hexc)
    bsdf.inputs["Base Color"].default_value = col
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if emit > 0:
        bsdf.inputs["Emission Color"].default_value = col
        bsdf.inputs["Emission Strength"].default_value = emit
    else:
        bsdf.inputs["Emission Strength"].default_value = 0.0
    m.diffuse_color = col
    m["hex"] = hexc
    m["rbx"] = "Neon" if emit > 0 else rbx
    return m


def outline_mat():
    m = mat("Outline", "#24160C", rough=1.0)
    m.use_backface_culling = True
    return m


# ---------------------------------------------------------------- primitives (bmesh)
def M(loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    t = Matrix.Translation(Vector(loc))
    r = (
        Matrix.Rotation(math.radians(rot[2]), 4, "Z")
        @ Matrix.Rotation(math.radians(rot[1]), 4, "Y")
        @ Matrix.Rotation(math.radians(rot[0]), 4, "X")
    )
    s = Matrix.Diagonal(Vector((*scale, 1)))
    return t @ r @ s


class Part:
    """Une pièce = un objet = un seul matériau (règle de Roblox : un matériau par MeshPart)."""

    def __init__(self, name, material, role="Body", hinge=None, bevel=0.0, outline=True, jitter=0.012):
        self.name, self.material, self.role = name, material, role
        self.hinge = Vector(hinge) if hinge else None
        self.bevel, self.outline, self.jitter = bevel, outline, jitter
        self.bm = bmesh.new()

    def _new(self, geom_fn):
        before = set(self.bm.verts)
        geom_fn()
        verts = [v for v in self.bm.verts if v not in before]
        if self.jitter > 0:
            for v in verts:
                v.co += Vector((RNG.uniform(-1, 1), RNG.uniform(-1, 1), RNG.uniform(-1, 1))) * self.jitter
        return verts

    def box(self, size, loc=(0, 0, 0), rot=(0, 0, 0)):
        return self._new(lambda: bmesh.ops.create_cube(self.bm, size=1.0, matrix=M(loc, rot, size)))

    def cyl(self, r1, depth, loc=(0, 0, 0), rot=(0, 0, 0), seg=10, r2=None, sx=1.0, sy=1.0):
        return self._new(
            lambda: bmesh.ops.create_cone(
                self.bm,
                cap_ends=True,
                segments=seg,
                radius1=r1,
                radius2=r1 if r2 is None else r2,
                depth=depth,
                matrix=M(loc, rot, (sx, sy, 1)),
            )
        )

    def ball(self, r, loc=(0, 0, 0), sub=1, scale=(1, 1, 1), rot=(0, 0, 0)):
        return self._new(lambda: bmesh.ops.create_icosphere(self.bm, subdivisions=sub, radius=r, matrix=M(loc, rot, scale)))

    def torus(self, R, r, loc=(0, 0, 0), rot=(0, 0, 0), seg=14, seg2=6):
        def build():
            mtx = M(loc, rot)
            rings = []
            for i in range(seg):
                a = 2 * math.pi * i / seg
                ring = []
                for j in range(seg2):
                    b = 2 * math.pi * j / seg2
                    p = Vector(((R + r * math.cos(b)) * math.cos(a), (R + r * math.cos(b)) * math.sin(a), r * math.sin(b)))
                    ring.append(self.bm.verts.new(mtx @ p))
                rings.append(ring)
            for i in range(seg):
                for j in range(seg2):
                    a, b = rings[i], rings[(i + 1) % seg]
                    self.bm.faces.new((a[j], b[j], b[(j + 1) % seg2], a[(j + 1) % seg2]))

        return self._new(build)

    def tube(self, pts, radii, seg=8, flat=1.0, side=None, caps=True):
        """Tube le long d'une polyligne, rayon variable. flat < 1 aplatit la section selon `side` (lame)."""

        def build():
            P = [Vector(p) for p in pts]
            rings = []
            for i, p in enumerate(P):
                t = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
                if side is not None:
                    n = Vector(side).normalized()
                    n = (n - t * n.dot(t)).normalized()
                else:
                    ref = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
                    n = t.cross(ref).normalized()
                b = t.cross(n).normalized()
                ring = []
                for j in range(seg):
                    a = 2 * math.pi * j / seg
                    off = n * math.cos(a) * radii[i] * flat + b * math.sin(a) * radii[i]
                    ring.append(self.bm.verts.new(p + off))
                rings.append(ring)
            for i in range(len(rings) - 1):
                for j in range(seg):
                    a, b2 = rings[i], rings[i + 1]
                    self.bm.faces.new((a[j], a[(j + 1) % seg], b2[(j + 1) % seg], b2[j]))
            if caps:
                self.bm.faces.new(list(reversed(rings[0])))
                self.bm.faces.new(rings[-1])

        return self._new(build)

    def done(self, parent):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        for p in me.polygons:
            p.use_smooth = False
        ob = bpy.data.objects.new(self.name, me)
        bpy.data.collections[COLLECTION].objects.link(ob)
        me.materials.append(self.material)
        if self.hinge is not None:
            # Origine de l'objet sur la charnière : la géométrie est décalée d'autant
            me.transform(Matrix.Translation(-self.hinge))
            ob.location = self.hinge
        ob.parent = parent
        ob["role"] = self.role
        if self.bevel > 0:
            mod = ob.modifiers.new("Bevel", "BEVEL")
            mod.width = self.bevel
            mod.segments = 1
            mod.limit_method = "ANGLE"
        if self.outline:
            me.materials.append(outline_mat())
            sol = ob.modifiers.new("Outline", "SOLIDIFY")
            sol.thickness = 0.022
            sol.offset = 1.0
            sol.use_flip_normals = True
            sol.use_rim = False
            sol.material_offset = 1
        return ob


def empty(name, parent=None, loc=(0, 0, 0)):
    e = bpy.data.objects.new(name, None)
    e.empty_display_size = 0.3
    e.location = loc
    e.parent = parent
    bpy.data.collections[COLLECTION].objects.link(e)
    return e


def mirror_x(pts):
    return [(-x, y, z) for (x, y, z) in pts]


# ---------------------------------------------------------------- grappin du désert (bronze, bandes bleues)
def build_desert(root):
    body_g = empty("Desert_Body_Grp", root)
    claw_g = empty("Desert_Claws_Grp", root)
    glow_g = empty("Desert_Glow_Grp", root)

    bronze = mat("Desert_Bronze", "#8E5C2E", rough=0.7)
    sand = mat("Desert_Sand", "#C8914B", rough=0.7)
    dark = mat("Desert_Dark", "#6B4420", rough=0.8)
    claw = mat("Desert_Claw", "#B5834A", rough=0.75, rbx="Wood")
    glow = mat("Desert_Glow", "#3FD2FF", emit=2.2)

    p = Part("Desert_Body", bronze, bevel=0.025)
    p.box((0.32, 0.26, 0.24), (0, 0, 2.30))
    p.box((0.52, 0.38, 0.2), (0, 0, 2.10))
    p.cyl(0.30, 0.82, (0, 0, 1.62), seg=10)
    p.box((0.62, 0.42, 0.22), (0, 0, 1.12))
    p.done(body_g)

    p = Part("Desert_Plate", sand, bevel=0.02)
    p.box((0.2, 0.18, 0.08), (0, 0, 2.45))  # crête de la tête
    p.box((0.42, 0.08, 0.74), (0, -0.29, 1.64))  # plaque avant
    p.box((0.12, 0.40, 0.5), (0.31, 0, 1.64))  # plaques latérales
    p.box((0.12, 0.40, 0.5), (-0.31, 0, 1.64))
    p.done(body_g)

    p = Part("Desert_Medal", dark, jitter=0.006)
    for z in (1.83, 1.45):
        p.cyl(0.17, 0.07, (0, -0.34, z), rot=(90, 0, 0), seg=6)
    p.cyl(0.17, 0.2, (0, 0, 1.0), rot=(90, 0, 0), seg=8)  # moyeu des griffes
    p.done(body_g)

    gold = mat("Desert_Gold", "#E2AE5C", rough=0.5, metal=0.3, rbx="Metal")
    p = Part("Desert_MedalInner", gold, jitter=0.004, outline=False)
    for z in (1.83, 1.45):
        p.cyl(0.11, 0.05, (0, -0.385, z), rot=(90, 0, 0), seg=6)
    p.done(body_g)

    p = Part("Desert_Bands", glow, outline=False, jitter=0.0)
    p.torus(0.395, 0.065, (0, 0, 1.86), rot=(7, 0, 0), seg=16)
    p.torus(0.395, 0.065, (0, 0, 1.42), rot=(-7, 0, 0), seg=16)
    p.done(glow_g)

    for side, sx in (("L", -1), ("R", 1)):
        hinge = (0.2 * sx, 0, 1.06)
        pts = [(0.2, 0, 1.06), (0.42, 0, 0.96), (0.56, 0, 0.72), (0.57, 0, 0.44), (0.47, 0, 0.2), (0.3, 0, 0.06)]
        if sx < 0:
            pts = mirror_x(pts)
        p = Part("Desert_Claw" + side, claw, role="Claw" + side, hinge=hinge)
        p.tube(pts, [0.12, 0.135, 0.125, 0.105, 0.075, 0.025], seg=8, flat=0.72, side=(0, 1, 0))
        tooth = [(0.52 * sx, 0, 0.5), (0.4 * sx, 0, 0.47), (0.32 * sx, 0, 0.42)]
        p.tube(tooth, [0.06, 0.04, 0.012], seg=6, flat=0.8, side=(0, 1, 0))
        p.done(claw_g)


# ---------------------------------------------------------------- grappin de la forêt (lianes, gemme verte)
def build_forest(root):
    body_g = empty("Forest_Body_Grp", root)
    claw_g = empty("Forest_Claws_Grp", root)
    glow_g = empty("Forest_Glow_Grp", root)

    core = mat("Forest_Core", "#3B3E38", rough=0.8)
    vine = mat("Forest_Vine", "#5E7E2C", rough=0.8, rbx="Grass")
    vine_d = mat("Forest_VineDark", "#42601E", rough=0.8, rbx="Grass")
    wood = mat("Forest_Wood", "#8C6A3B", rough=0.8, rbx="Wood")
    glow = mat("Forest_Glow", "#2EE86A", emit=2.2)

    p = Part("Forest_Core", core, bevel=0.02)
    p.cyl(0.24, 1.05, (0, 0, 1.58), seg=10)
    p.cyl(0.31, 0.26, (0, 0, 0.98), seg=10, r2=0.27)
    p.cyl(0.15, 0.2, (0, 0, 0.86), rot=(90, 0, 0), seg=8)
    p.torus(0.14, 0.045, (0, -0.25, 1.6), rot=(90, 0, 0), seg=10)  # monture de la gemme
    p.done(body_g)

    p = Part("Forest_Vines", vine, jitter=0.01)
    p_d = Part("Forest_VinesDark", vine_d, jitter=0.01)
    for k in range(3):
        target = p if k % 2 == 0 else p_d
        phase = k * 2 * math.pi / 3
        pts, radii = [], []
        steps = 14
        for i in range(steps + 1):
            t = i / steps
            a = phase + t * 2.4 * math.pi
            z = 1.08 + t * 1.1
            rr = 0.275 + 0.02 * math.sin(t * 9)
            pts.append((math.cos(a) * rr, math.sin(a) * rr, z))
            radii.append(0.062 - 0.018 * t)
        # pointe qui s'enroule vers l'extérieur
        a_end = phase + 2.4 * math.pi
        out = Vector((math.cos(a_end), math.sin(a_end), 0))
        last = Vector(pts[-1])
        for i, (d, h) in enumerate(((0.12, 0.08), (0.2, 0.06), (0.22, -0.03))):
            q = last + out * d + Vector((0, 0, h))
            pts.append(tuple(q))
            radii.append(0.045 - 0.012 * i)
        target.tube(pts, radii, seg=6)
    p.torus(0.15, 0.06, (0, 0, 2.3), rot=(90, 0, 0), seg=12)  # boucle de liane au sommet
    p.done(body_g)
    p_d.done(body_g)

    p = Part("Forest_Leaves", vine, jitter=0.006)
    for sx in (-1, 1):
        for z, ang, ln in ((2.05, 35, 0.42), (1.35, -10, 0.34)):
            base = Vector((0.27 * sx, 0, z))
            d = Vector((math.cos(math.radians(ang)) * sx, 0, math.sin(math.radians(ang))))
            pts = [base, base + d * ln * 0.35, base + d * ln * 0.75, base + d * ln]
            p.tube([tuple(v) for v in pts], [0.03, 0.11, 0.08, 0.01], seg=6, flat=0.22, side=(0, 1, 0))
    p.done(body_g)

    p = Part("Forest_Gem", glow, outline=False, jitter=0.0)
    p.cyl(0.11, 0.17, (0, -0.29, 1.68), seg=6, r2=0.0)
    p.cyl(0.0, 0.17, (0, -0.29, 1.515), seg=6, r2=0.11)
    for z in (1.3, 1.5, 1.7):  # points lumineux sur les flancs
        p.ball(0.035, (0.28, 0.08, z), sub=1)
        p.ball(0.035, (-0.28, 0.08, z), sub=1)
    p.done(glow_g)

    for side, sx in (("L", -1), ("R", 1)):
        pts = [(0.22, 0, 0.98), (0.46, 0, 0.88), (0.6, 0, 0.64), (0.58, 0, 0.36), (0.46, 0, 0.14), (0.32, 0, 0.05)]
        p = Part("Forest_Claw" + side, wood, role="Claw" + side, hinge=(0.22 * sx, 0, 0.98))
        p.tube(pts if sx > 0 else mirror_x(pts), [0.12, 0.13, 0.12, 0.1, 0.07, 0.02], seg=8, flat=0.7, side=(0, 1, 0))
        inner = [(0.1, 0, 0.86), (0.15, 0, 0.62), (0.13, 0, 0.38), (0.06, 0, 0.2)]
        p.tube(inner if sx > 0 else mirror_x(inner), [0.08, 0.075, 0.05, 0.015], seg=7, flat=0.75, side=(0, 1, 0))
        p.done(claw_g)


# ---------------------------------------------------------------- grappin industriel (fer, lampe orange)
def build_industrial(root):
    body_g = empty("Industrial_Body_Grp", root)
    claw_g = empty("Industrial_Claws_Grp", root)
    glow_g = empty("Industrial_Glow_Grp", root)

    iron = mat("Industrial_Iron", "#4A4038", rough=0.6, metal=0.3, rbx="Metal")
    brass = mat("Industrial_Brass", "#B07A3C", rough=0.5, metal=0.5, rbx="Metal")
    rope = mat("Industrial_Rope", "#C8B086", rough=0.9, rbx="Fabric")
    loop = mat("Industrial_Loop", "#5A4330", rough=0.6, metal=0.3, rbx="Metal")
    glow = mat("Industrial_Glow", "#FF7A1A", emit=2.2)
    glow2 = mat("Industrial_GlowGreen", "#4FE08A", emit=2.0)

    p = Part("Industrial_Loop", loop)
    p.torus(0.19, 0.075, (0, 0, 2.36), rot=(90, 0, 0), seg=14)
    p.done(body_g)

    p = Part("Industrial_Rope", rope, jitter=0.008)
    p.cyl(0.13, 0.32, (0, 0, 2.06), seg=10)
    for z in (1.96, 2.06, 2.16):
        p.torus(0.135, 0.025, (0, 0, z), seg=12, seg2=5)
    p.done(body_g)

    p = Part("Industrial_Iron", iron, bevel=0.02)
    p.cyl(0.34, 0.76, (0, 0, 1.48), seg=10)
    p.cyl(0.16, 0.22, (0, 0, 0.92), rot=(90, 0, 0), seg=8)
    p.done(body_g)

    p = Part("Industrial_Brass", brass, bevel=0.02, jitter=0.008)
    p.cyl(0.29, 0.14, (0, 0, 1.92), seg=10, r2=0.2)  # épaule
    p.cyl(0.36, 0.07, (0, 0, 1.8), seg=10)  # bague haute
    p.box((0.76, 0.5, 0.22), (0, 0, 1.03))  # collier
    p.torus(0.145, 0.045, (0, -0.34, 1.5), rot=(90, 0, 0), seg=12)  # monture de la lampe
    for sx in (-1, 1):
        p.box((0.07, 0.1, 0.62), (0.33 * sx, -0.08, 1.48))  # renforts verticaux
    for a in range(0, 360, 45):  # rivets
        r = math.radians(a + 22.5)
        p.box((0.05, 0.05, 0.05), (math.cos(r) * 0.36, math.sin(r) * 0.36, 1.8))
    p.done(body_g)

    p = Part("Industrial_Lamp", glow, outline=False, jitter=0.0)
    p.ball(0.12, (0, -0.33, 1.5), sub=1)
    for sx in (-1, 1):
        p.ball(0.06, (0.35 * sx, 0.06, 1.62), sub=1)
    p.done(glow_g)

    p = Part("Industrial_Lights", glow2, outline=False, jitter=0.0)
    for sx in (-1, 1):
        for z in (1.28, 1.4):
            p.ball(0.03, (0.35 * sx, 0.06, z), sub=1)
    p.done(glow_g)

    for side, sx in (("L", -1), ("R", 1)):
        pts = [(0.26, 0, 0.98), (0.52, 0, 0.86), (0.63, 0, 0.6), (0.58, 0, 0.3), (0.42, 0, 0.09), (0.22, 0, 0.03)]
        p = Part("Industrial_Claw" + side, iron, role="Claw" + side, hinge=(0.26 * sx, 0, 0.98))
        p.tube(pts if sx > 0 else mirror_x(pts), [0.14, 0.15, 0.14, 0.11, 0.08, 0.03], seg=8, flat=0.75, side=(0, 1, 0))
        p.done(claw_g)
        p = Part("Industrial_ClawCap" + side, brass, role="Claw" + side, hinge=(0.26 * sx, 0, 0.98), jitter=0.006)
        p.cyl(0.11, 0.26, (0.36 * sx, 0, 0.93), rot=(90, 0, 0), seg=8)  # articulation en laiton
        p.done(claw_g)
    p = Part("Industrial_ClawM", iron, role="ClawM", hinge=(0, 0, 0.9))
    p.tube([(0, 0, 0.92), (0.0, 0, 0.62), (0.03, 0, 0.36), (0.0, 0, 0.14)], [0.1, 0.095, 0.07, 0.02], seg=8, flat=0.75, side=(0, 1, 0))
    p.done(claw_g)


HOOKS = (
    ("Amber", "Desert", build_desert),
    ("Vine", "Forest", build_forest),
    ("Ember", "Industrial", build_industrial),
)


# ---------------------------------------------------------------- scène
def reset():
    col = bpy.data.collections.get(COLLECTION)
    if col:
        for ob in list(col.objects):
            bpy.data.objects.remove(ob, do_unlink=True)
    else:
        col = bpy.data.collections.new(COLLECTION)
        bpy.context.scene.collection.children.link(col)
    for me in list(bpy.data.meshes):
        if me.users == 0:
            bpy.data.meshes.remove(me)
    for name in ("Cube",):
        ob = bpy.data.objects.get(name)
        if ob:
            bpy.data.objects.remove(ob, do_unlink=True)


def ground(root):
    """Pose le grappin au sol (point le plus bas à Z = 0)."""
    bpy.context.view_layer.update()
    low = min(
        (ob.matrix_world @ v.co).z
        for ob in root.children_recursive
        if ob.type == "MESH"
        for v in ob.data.vertices
    )
    root.location.z -= low


def build_all():
    reset()
    roots = {}
    for i, (gid, zone, fn) in enumerate(HOOKS):
        root = empty("Grapple_" + zone, None, ((i - 1) * SPACING, 0, 0))
        root["grapple_id"] = gid
        fn(root)
        ground(root)
        roots[gid] = root
    return roots


def setup_studio():
    sc = bpy.context.scene
    try:
        sc.render.engine = "BLENDER_EEVEE"
    except TypeError:
        pass
    sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x, sc.render.resolution_y = 1600, 900
    world = sc.world or bpy.data.worlds.new("World")
    sc.world = world
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = hex_lin("#2B2D31")
    bg.inputs[1].default_value = 0.6

    for name in ("Studio_Floor", "Studio_Key", "Studio_Rim", "Studio_Fill", "Light"):
        ob = bpy.data.objects.get(name)
        if ob:
            bpy.data.objects.remove(ob, do_unlink=True)
    bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, 0))
    floor = bpy.context.active_object
    floor.name = "Studio_Floor"
    fm = mat("Studio_FloorMat", "#6E7076", rough=0.9)
    floor.data.materials.append(fm)

    def light(name, kind, loc, energy, color="#FFFFFF", size=3.0, rot=(0, 0, 0)):
        ld = bpy.data.lights.new(name, kind)
        ld.energy = energy
        ld.color = hex_lin(color)[:3]
        if kind == "AREA":
            ld.size = size
        ob = bpy.data.objects.new(name, ld)
        ob.location = loc
        ob.rotation_euler = [math.radians(a) for a in rot]
        sc.collection.objects.link(ob)
        return ob

    light("Studio_Key", "AREA", (0, -3, 7), 900, size=6, rot=(25, 0, 0))
    light("Studio_Rim", "AREA", (0, 5, 4), 500, "#9CC4FF", size=5, rot=(-120, 0, 0))
    light("Studio_Fill", "AREA", (-6, -5, 2), 250, size=6, rot=(75, 0, -50))

    cam = bpy.data.objects.get("Camera")
    if cam is None:
        cam = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
        sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.lens = 60
    return cam


def aim(cam, loc, target):
    cam.location = loc
    d = Vector(target) - Vector(loc)
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()


def render_views(out_dir):
    cam = setup_studio()
    sc = bpy.context.scene
    views = {
        "front": ((0, -14, 1.6), (0, 0, 1.2)),
        "side": ((14, -2.5, 1.6), (0, 0, 1.2)),
        "back34": ((9, 10, 4.5), (0, 0, 1.1)),
        "top": ((0, -0.01, 14), (0, 0, 1.0)),
    }
    paths = []
    for name, (loc, tgt) in views.items():
        aim(cam, loc, tgt)
        sc.render.filepath = os.path.join(out_dir, "grapples_%s.png" % name)
        bpy.ops.render.render(write_still=True)
        paths.append(sc.render.filepath)
    return paths


# ---------------------------------------------------------------- export Roblox
def to_rbx(v):
    # Blender (x, y, z), Z haut  ->  Roblox (x, z, -y), comme l'export FBX (avant = -Z, haut = Y)
    return [round(v.x, 4), round(v.z, 4), round(-v.y, 4)]


def export_roblox(out_dir, roots):
    """Un FBX par grappin (un objet par matériau, sans contour) + un JSON de métadonnées."""
    os.makedirs(out_dir, exist_ok=True)
    deps = bpy.context.evaluated_depsgraph_get()
    meta = {}
    for gid, root in roots.items():
        meshes = [ob for ob in root.children_recursive if ob.type == "MESH"]
        for ob in meshes:  # contour : pas exporté (un seul matériau par MeshPart dans Roblox)
            mod = ob.modifiers.get("Outline")
            if mod:
                mod.show_viewport = False
                mod.show_render = False
        bpy.context.view_layer.update()
        deps = bpy.context.evaluated_depsgraph_get()
        parts = []
        origin = root.matrix_world.translation.copy()
        for ob in meshes:
            ev = ob.evaluated_get(deps)
            me = ev.to_mesh()
            pts = [ob.matrix_world @ v.co - origin for v in me.vertices]
            tris = sum(len(p.vertices) - 2 for p in me.polygons)
            ev.to_mesh_clear()
            lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
            hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
            m = ob.data.materials[0]
            parts.append(
                {
                    "name": ob.name,
                    "role": ob.get("role", "Body"),
                    "color": m["hex"],
                    "material": m["rbx"],
                    "center": to_rbx((lo + hi) / 2),
                    "size": [round(hi.x - lo.x, 4), round(hi.z - lo.z, 4), round(hi.y - lo.y, 4)],
                    "hinge": to_rbx(ob.matrix_world.translation - origin),
                    "triangles": tris,
                }
            )
        meta[gid] = {"zone": root.name.replace("Grapple_", ""), "parts": parts}

        bpy.ops.object.select_all(action="DESELECT")
        for ob in meshes:
            ob.select_set(True)
        # Exporté autour de l'origine du grappin (pied des griffes)
        saved = root.location.copy()
        root.location = (0, 0, root.location.z)
        bpy.context.view_layer.update()
        bpy.ops.export_scene.fbx(
            filepath=os.path.join(out_dir, "%s.fbx" % gid),
            use_selection=True,
            object_types={"MESH"},
            use_mesh_modifiers=True,
            apply_scale_options="FBX_SCALE_UNITS",
            axis_forward="-Z",
            axis_up="Y",
            add_leaf_bones=False,
            bake_anim=False,
            mesh_smooth_type="FACE",
        )
        root.location = saved
        for ob in meshes:
            mod = ob.modifiers.get("Outline")
            if mod:
                mod.show_viewport = True
                mod.show_render = True
    with open(os.path.join(out_dir, "grapples.json"), "w", encoding="utf-8") as f:
        json.dump(meta, f, indent=1)
    return meta


if __name__ == "__main__":
    bpy.context.scene.unit_settings.system = "NONE"
    ROOTS = build_all()
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    if argv:
        out = os.path.abspath(argv[0])
        if "render" in argv:
            print(render_views(out))
        if "export" in argv:
            export_roblox(os.path.join(out, "fbx"), ROOTS)
        if "save" in argv:
            bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, "grapples.blend"))
