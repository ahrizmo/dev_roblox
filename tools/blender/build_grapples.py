# Grappins de Hook Hunters (style arrondi low-poly) : une silhouette propre à chacun des 7 grappins.
# Re-exécutable : efface la collection "Grapples" puis reconstruit les grappins côte à côte.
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
SPACING = 2.1  # écart entre les grappins (rendu)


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

    def __init__(self, name, material, role="Body", hinge=None, bevel=0.0, outline=False, jitter=0.012):
        self.name, self.material, self.role = name, material, role
        self.hinge = Vector(hinge) if hinge else None
        self.bevel, self.outline, self.jitter = bevel, outline, jitter
        self.yaw, self.opens = 0.0, 1  # griffes seulement (claw_part)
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
        ob["yaw"], ob["opens"] = float(self.yaw), int(self.opens)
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


# ---------------------------------------------------------------- griffes orientables et lames
def polar(r, z, yaw, side=0.0):
    """Point à `r` du centre dans la direction `yaw` (degrés, -90 = face avant), décalé de `side` sur le côté."""
    a = math.radians(yaw)
    return (r * math.cos(a) - side * math.sin(a), r * math.sin(a) + side * math.cos(a), z)


def tangent(yaw):
    a = math.radians(yaw)
    return (-math.sin(a), math.cos(a), 0)


def claw_part(name, material, yaw, hinge, opens=1, **kw):
    """Pièce articulée : tourne autour de `hinge` (r, z), dans le plan vertical de direction `yaw`.
    opens = 1 : la griffe pend sous sa charnière ; -1 : elle remonte (barbe de harpon, bras d'ancre)."""
    p = Part(name, material, role="Claw", hinge=polar(hinge[0], hinge[1], yaw), **kw)
    p.yaw, p.opens = yaw, opens
    return p


def claw_tube(p, path, radii, seg=7, flat=1.0, side=0.0):
    """Tube dessiné en (r, z) dans le plan de la griffe. flat > 1 = large de côté, < 1 = lame fine."""
    p.tube([polar(r, z, p.yaw, side) for r, z in path], radii, seg=seg, flat=flat, side=tangent(p.yaw))


def cone(p, base, tip, radius, seg=5):
    """Épine, dent ou éclat de `base` à `tip`."""
    p.tube([base, tip], [radius, 0.006], seg=seg)


# ---------------------------------------------------------------- Grappin d'apprenti : bois, corde, trois crochets de fer
def build_starter(root):
    wood = mat("Starter_Wood", "#8A5A33", rough=0.85, rbx="Wood")
    rope = mat("Starter_Rope", "#D8BE8A", rough=0.95, rbx="Fabric")
    iron = mat("Starter_Iron", "#7C848F", rough=0.45, metal=0.5, rbx="Metal")
    glow = mat("Starter_Glow", "#78C8FF", emit=2.0)

    p = Part("Starter_Shaft", wood, bevel=0.015)
    p.cyl(0.15, 1.2, (0, 0, 1.6), seg=8, r2=0.18)
    p.cyl(0.21, 0.12, (0, 0, 2.22), seg=8)
    p.done(root)

    p = Part("Starter_Rope", rope, jitter=0.004)
    p.torus(0.15, 0.05, (0, 0, 2.42), rot=(90, 0, 0), seg=12)
    for i in range(5):  # poignée ficelée
        p.torus(0.185, 0.042, (0, 0, 1.72 + i * 0.078), seg=12, seg2=5)
    for i, (tilt, z) in enumerate(((13, 1.42), (6, 1.36), (17, 1.31))):  # rouleau de corde passé autour du manche
        p.torus(0.30 + 0.02 * i, 0.055, (0.015 * i, 0, z), rot=(tilt, 8 - 7 * i, 0), seg=16, seg2=6)
    p.done(root)

    p = Part("Starter_Iron", iron, bevel=0.012, jitter=0.004)
    p.cyl(0.25, 0.2, (0, 0, 1.02), seg=8)
    p.cyl(0.19, 0.12, (0, 0, 0.88), seg=8, r2=0.24)
    p.ball(0.11, (0, 0, 0.8), sub=1)
    for yaw in (-30, 90, 210):  # rivets entre les crochets
        p.ball(0.045, polar(0.25, 1.02, yaw), sub=1)
    p.done(root)

    p = Part("Starter_Bead", glow, jitter=0)
    p.ball(0.07, (0, -0.25, 1.03), sub=1)
    p.done(root)

    for i, yaw in enumerate((-90, 30, 150)):
        c = claw_part("Starter_Claw%d" % (i + 1), iron, yaw, (0.16, 0.9), jitter=0.004)
        claw_tube(
            c,
            [(0.16, 0.95), (0.17, 0.6), (0.2, 0.3), (0.32, 0.1), (0.5, 0.06), (0.65, 0.17), (0.71, 0.36), (0.7, 0.52)],
            [0.075, 0.07, 0.07, 0.07, 0.066, 0.06, 0.045, 0.008],
        )
        # barbillon à l'intérieur de la pointe
        c.tube([polar(0.69, 0.36, yaw), polar(0.58, 0.29, yaw)], [0.042, 0.006], seg=5)
        c.done(root)


# ---------------------------------------------------------------- Crochet de liane : racines tressées, graine, tentacules
def build_vine(root):
    bark = mat("Vine_Bark", "#76502C", rough=0.9, rbx="Wood")
    green = mat("Vine_Green", "#5C9A34", rough=0.8)
    leaf = mat("Vine_Leaf", "#8CCB45", rough=0.8)
    petal = mat("Vine_Petal", "#FF9CCB", rough=0.7)
    glow = mat("Vine_Glow", "#2EE86A", emit=2.0)

    p = Part("Vine_Bark", bark, jitter=0.01)
    for k in range(3):  # tresse de racines, évasée en haut, qui s'ouvre en cage autour de la graine
        pts, radii = [], []
        for i in range(17):
            t = i / 16
            a = math.radians(k * 120 + 30 + t * 430)
            z = 2.35 - t * 1.4
            r = 0.13 if t < 0.55 else 0.13 + 0.2 * math.sin(min(1, (t - 0.55) / 0.4) * math.pi * 0.62)
            if t < 0.1:
                r = 0.27 - t * 1.4
            pts.append((math.cos(a) * r, math.sin(a) * r, z))
            radii.append(0.125 if t < 0.55 else 0.125 - 0.1 * (t - 0.55))
        radii[0] = 0.05
        p.tube(pts, radii, seg=6)
    p.cyl(0.27, 0.13, (0, 0, 0.93), seg=9, r2=0.32)
    p.done(root)

    p = Part("Vine_Seed", glow, jitter=0)
    p.ball(0.215, (0, 0, 1.2), sub=2, scale=(1, 1, 1.15))
    p.ball(0.06, (0, -0.37, 1.82), sub=1)  # coeur de la fleur
    p.done(root)

    p = Part("Vine_Flower", petal, jitter=0.003)
    for k in range(5):
        a = math.radians(90 + 72 * k)
        d = Vector((math.cos(a), 0, math.sin(a)))
        c = Vector((0, -0.3, 1.82))
        p.tube(
            [tuple(c), tuple(c + d * 0.13 + Vector((0, -0.05, 0))), tuple(c + d * 0.24 + Vector((0, -0.03, 0)))],
            [0.03, 0.085, 0.02],
            seg=6,
            flat=0.35,
            side=(0, 1, 0),
        )
    p.done(root)

    p = Part("Vine_Leaves", leaf, jitter=0.005)
    for k in range(5):  # collerette de feuilles
        yaw = -54 + 72 * k
        a = math.radians(yaw)
        path = [(0.12, 1.6), (0.32, 1.72), (0.52, 1.64), (0.68, 1.42)]
        p.tube([polar(r, z, yaw) for r, z in path], [0.03, 0.13, 0.11, 0.008], seg=6, flat=0.22, side=(math.cos(a) * 0.4, math.sin(a) * 0.4, 1))
    p.done(root)

    for i, yaw in enumerate((-45, 45, 135, 225)):
        c = claw_part("Vine_Claw%d" % (i + 1), green, yaw, (0.26, 0.94), jitter=0.006)
        claw_tube(
            c,
            [(0.22, 0.95), (0.42, 0.93), (0.6, 0.78), (0.64, 0.55), (0.55, 0.33), (0.42, 0.16), (0.27, 0.08), (0.15, 0.14), (0.16, 0.26), (0.24, 0.27)],
            [0.1, 0.12, 0.115, 0.1, 0.09, 0.075, 0.06, 0.046, 0.034, 0.012],
        )
        for r, z, tr, tz in ((0.55, 0.88, 0.72, 1.03), (0.7, 0.62, 0.88, 0.66), (0.6, 0.36, 0.76, 0.27)):  # épines
            cone(c, polar(r, z, yaw), polar(tr, tz, yaw), 0.05)
        c.done(root)


# ---------------------------------------------------------------- Harpon d'ambre : fer de lance en cristal, barbes, bandes bleues
def build_amber(root):
    bronze = mat("Amber_Bronze", "#8E5C2E", rough=0.6, metal=0.2)
    gold = mat("Amber_Gold", "#E2AE5C", rough=0.45, metal=0.4, rbx="Metal")
    amber = mat("Amber_Crystal", "#F08A1C", rough=0.15, rbx="Glass")
    vein = mat("Amber_Vein", "#FFC23A", emit=1.8)
    glow = mat("Amber_Bands", "#3FD2FF", emit=2.0)

    p = Part("Amber_Shaft", bronze, bevel=0.02, jitter=0.004)
    p.cyl(0.27, 1.05, (0, 0, 1.72), rot=(0, 0, 45), seg=4, r2=0.2)  # obélisque
    p.cyl(0.2, 0.16, (0, 0, 2.32), rot=(0, 0, 45), seg=4, r2=0.02)
    p.cyl(0.2, 0.2, (0, 0, 1.12), rot=(0, 0, 45), seg=4, r2=0.36)
    p.done(root)

    p = Part("Amber_Gold", gold, bevel=0.012, jitter=0.003)
    p.box((0.56, 0.56, 0.1), (0, 0, 1.25))
    p.box((0.36, 0.36, 0.07), (0, 0, 2.23))
    for yaw in (-90, 0, 90, 180):  # quatre serres qui tiennent le cristal
        p.tube([polar(r, z, yaw) for r, z in ((0.2, 1.24), (0.27, 1.05), (0.24, 0.84), (0.16, 0.7))], [0.07, 0.065, 0.05, 0.01], seg=5)
    for sx in (-1, 1):  # ailerons
        p.tube([(0.14 * sx, 0, 1.4), (0.38 * sx, 0, 1.56), (0.5 * sx, 0, 1.86)], [0.13, 0.11, 0.01], seg=4, flat=0.3, side=(0, 1, 0))
    p.done(root)

    p = Part("Amber_Crystal", amber, jitter=0)
    p.tube([(0, 0, 1.2), (0, 0, 0.86), (0, 0, 0.62), (0, 0, 0.0)], [0.12, 0.2, 0.23, 0.008], seg=6)
    p.done(root)

    p = Part("Amber_Vein", vein, jitter=0)
    for sy in (-1, 1):  # éclats pris dans l'ambre
        p.tube([(0.02, 0.17 * sy, 0.84), (-0.02, 0.215 * sy, 0.62), (0.0, 0.12 * sy, 0.3)], [0.01, 0.045, 0.008], seg=4)
    p.done(root)

    p = Part("Amber_Bands", glow, jitter=0)
    for z, r in ((1.95, 0.265), (1.6, 0.295)):
        p.torus(r, 0.04, (0, 0, z), rot=(0, 0, 45), seg=4, seg2=4)
    p.done(root)

    for i, yaw in enumerate((0, 180)):
        c = claw_part("Amber_Claw%d" % (i + 1), gold, yaw, (0.12, 0.42), opens=-1, jitter=0.003)
        claw_tube(c, [(0.08, 0.3), (0.26, 0.42), (0.47, 0.64), (0.58, 0.88), (0.6, 1.14)], [0.05, 0.11, 0.105, 0.075, 0.006], seg=4, flat=0.55)
        c.done(root)


# ---------------------------------------------------------------- Grappin de givre : cristal, flocon, stalactites
def build_frost(root):
    ice = mat("Frost_Ice", "#A9E2FA", rough=0.15, rbx="Ice")
    deep = mat("Frost_Deep", "#4E86C6", rough=0.25, rbx="Glass")
    silver = mat("Frost_Silver", "#E6EEF7", rough=0.35, metal=0.4, rbx="Metal")
    glow = mat("Frost_Glow", "#6EDCFF", emit=2.0)

    p = Part("Frost_Core", deep, jitter=0)
    p.cyl(0.2, 0.5, (0, 0, 1.98), seg=6, r2=0.15)
    p.tube([(0, 0, 1.75), (0, 0, 1.55), (0, 0, 1.2), (0, 0, 0.98), (0, 0, 0.55)], [0.17, 0.27, 0.27, 0.2, 0.008], seg=6)
    p.done(root)

    p = Part("Frost_Shards", ice, jitter=0.004)
    for k in range(6):  # gerbe d'éclats
        yaw = 60 * k + 30
        long = k % 2 == 0
        p.tube(
            [polar(r, z, yaw) for r, z in (((0.18, 1.3), (0.35, 1.56), (0.52, 1.98)) if long else ((0.18, 1.28), (0.34, 1.45), (0.46, 1.7)))],
            [0.05, 0.1 if long else 0.085, 0.006],
            seg=5,
        )
    for a, h in ((0, 0.3), (120, 0.22), (240, 0.18)):
        cone(p, polar(0.07, 2.2, a), polar(0.13, 2.2 + h, a), 0.08)
    p.done(root)

    p = Part("Frost_Snowflake", silver, jitter=0)
    p.cyl(0.31, 0.1, (0, 0, 1.08), seg=6)
    p.cyl(0.22, 0.07, (0, 0, 1.78), seg=6)
    for k in range(6):  # flocon à plat autour du cristal
        yaw = 60 * k
        p.box((0.36, 0.075, 0.06), polar(0.46, 1.08, yaw), rot=(0, 0, yaw))
        for s in (-1, 1):
            p.box((0.2, 0.055, 0.05), polar(0.53, 1.08, yaw, 0.065 * s), rot=(0, 0, yaw + 50 * s))
    p.done(root)

    p = Part("Frost_Glow", glow, jitter=0)
    p.torus(0.285, 0.032, (0, 0, 1.38), seg=6, seg2=4)
    for yaw in (-90, 30, 150):
        p.ball(0.06, polar(0.36, 1.08, yaw), sub=1)
    p.done(root)

    for i, yaw in enumerate((-90, 30, 150)):
        c = claw_part("Frost_Claw%d" % (i + 1), ice, yaw, (0.28, 1.0), jitter=0)
        claw_tube(c, [(0.24, 1.02), (0.62, 0.86), (0.66, 0.62), (0.42, 0.28), (0.2, 0.0)], [0.08, 0.13, 0.13, 0.09, 0.006], seg=5)
        cone(c, polar(0.63, 0.78, yaw), polar(0.86, 0.98, yaw), 0.085)  # pointes au coude
        cone(c, polar(0.63, 0.66, yaw), polar(0.84, 0.6, yaw), 0.06)
        c.done(root)


# ---------------------------------------------------------------- Croc de braise : crâne d'obsidienne, mâchoires à crocs
def build_ember(root):
    rock = mat("Ember_Rock", "#3A2F33", rough=0.8, rbx="Slate")
    iron = mat("Ember_Iron", "#6B4A3A", rough=0.5, metal=0.4, rbx="Metal")
    bone = mat("Ember_Bone", "#F0DDB8", rough=0.7)
    glow = mat("Ember_Lava", "#FF6A1A", emit=2.2)

    p = Part("Ember_Iron", iron, bevel=0.012, jitter=0.004)
    p.cyl(0.16, 0.65, (0, 0, 1.92), seg=8)
    p.torus(0.17, 0.06, (0, 0, 2.38), rot=(90, 0, 0), seg=10)
    for z in (1.7, 1.86, 2.02, 2.18):
        p.torus(0.17, 0.045, (0, 0, z), rot=(9, 0, 0), seg=10, seg2=5)
    p.done(root)

    p = Part("Ember_Skull", rock, jitter=0.012)
    p.ball(0.4, (0, 0, 1.3), sub=2, scale=(1.05, 0.88, 0.85))
    p.box((0.62, 0.52, 0.2), (0, 0, 1.04))
    for sy in (-1, 1):  # arcades au-dessus des yeux, des deux côtés
        for sx in (-1, 1):
            p.box((0.3, 0.14, 0.1), (0.17 * sx, 0.33 * sy, 1.45), rot=(0, -24 * sx, 0))
        p.box((0.13, 0.12, 0.3), (0, 0.33 * sy, 1.22))
    p.done(root)

    p = Part("Ember_Horns", bone, jitter=0.004)
    for sx in (-1, 1):
        p.tube([(0.28 * sx, 0, 1.42), (0.52 * sx, 0, 1.5), (0.68 * sx, 0, 1.7), (0.66 * sx, 0, 1.94), (0.56 * sx, 0, 2.1)], [0.12, 0.11, 0.085, 0.055, 0.006], seg=7)
    p.done(root)

    p = Part("Ember_Eyes", glow, jitter=0)
    for sy in (-1, 1):
        for sx in (-1, 1):
            p.tube([(0.07 * sx, 0.355 * sy, 1.29), (0.16 * sx, 0.35 * sy, 1.335), (0.26 * sx, 0.31 * sy, 1.38)], [0.03, 0.062, 0.01], seg=5)
    p.ball(0.15, (0, 0, 0.92), sub=1)  # braise au fond de la gueule
    p.done(root)

    for i, yaw in enumerate((0, 180)):
        path = [(0.24, 1.04), (0.46, 0.96), (0.63, 0.74), (0.65, 0.48), (0.53, 0.24), (0.34, 0.08)]
        c = claw_part("Ember_Jaw%d" % (i + 1), rock, yaw, (0.24, 1.02), jitter=0.008)
        claw_tube(c, path, [0.11, 0.14, 0.13, 0.115, 0.09, 0.03], seg=8, flat=2.0)
        c.done(root)
        c = claw_part("Ember_Teeth%d" % (i + 1), bone, yaw, (0.24, 1.02), jitter=0)
        for r, z, tr, tz, w, rad in (
            (0.55, 0.7, 0.34, 0.6, 0.16, 0.05),
            (0.57, 0.5, 0.33, 0.4, 0.15, 0.055),
            (0.48, 0.28, 0.24, 0.24, 0.11, 0.05),
        ):
            for s in (-1, 1):
                cone(c, polar(r, z, yaw, w * s), polar(tr, tz, yaw, w * s), rad)
        cone(c, polar(0.38, 0.14, yaw), polar(0.14, 0.0, yaw), 0.085, seg=6)  # croc du bout
        c.done(root)
        c = claw_part("Ember_Crack%d" % (i + 1), glow, yaw, (0.24, 1.02), jitter=0)  # fissure de lave sur le dos
        claw_tube(c, [(0.5, 1.07), (0.71, 0.86), (0.76, 0.66), (0.765, 0.46), (0.66, 0.24)], [0.012, 0.035, 0.024, 0.036, 0.008], seg=5, flat=1.6)
        for r, z, tr, tz, w in ((0.745, 0.72, 0.68, 0.84, 0.17), (0.755, 0.5, 0.67, 0.38, -0.17)):
            c.tube([polar(r, z, yaw), polar(tr, tz, yaw, w)], [0.026, 0.008], seg=4)
        c.done(root)


# ---------------------------------------------------------------- Ancre astrale : ancre de nuit, étoile, anneau en orbite
def star(p, center, outer, inner, depth, points=4, turn=0.0):
    """Étoile à facettes, face à l'avant (pointe devant et derrière)."""

    def build():
        c = Vector(center)
        rim = []
        for i in range(points * 2):
            a = math.radians(90 + turn) + math.pi * i / points
            r = outer if i % 2 == 0 else inner
            rim.append(p.bm.verts.new(c + Vector((math.cos(a) * r, 0, math.sin(a) * r))))
        for sy in (-1, 1):
            tip = p.bm.verts.new(c + Vector((0, depth * sy, 0)))
            for i in range(len(rim)):
                p.bm.faces.new((rim[i], rim[(i + 1) % len(rim)], tip))

    p._new(build)


def build_astral(root):
    night = mat("Astral_Night", "#3A2C6B", rough=0.4, metal=0.2)
    lilac = mat("Astral_Lilac", "#C3A8FF", rough=0.35, metal=0.4, rbx="Metal")
    glow = mat("Astral_Star", "#FF8CF0", emit=1.8)
    orbit = mat("Astral_Orbit", "#9A5CFF", emit=1.8)

    p = Part("Astral_Shank", night, bevel=0.015, jitter=0)
    p.cyl(0.16, 1.85, (0, 0, 1.13), seg=8, r2=0.12)
    p.cyl(0.24, 0.24, (0, 0, 1.2), rot=(90, 0, 0), seg=8)  # logement de l'étoile
    p.tube([(0, 0, 0.42), (0, 0, 0.24), (0, 0, 0.0)], [0.15, 0.22, 0.008], seg=8)  # talon
    p.tube([(-0.56, 0, 1.72), (0, 0, 1.78), (0.56, 0, 1.72)], [0.06, 0.1, 0.06], seg=8)  # jas
    p.done(root)

    p = Part("Astral_Trim", lilac, jitter=0)
    p.torus(0.19, 0.05, (0, 0, 2.24), rot=(90, 0, 0), seg=14)  # organeau
    p.cyl(0.17, 0.09, (0, 0, 2.0), seg=8)
    p.cyl(0.19, 0.07, (0, 0, 0.62), seg=8)
    for sx in (-1, 1):
        p.ball(0.105, (0.6 * sx, 0, 1.715), sub=1)
    for sy in (-1, 1):
        p.torus(0.23, 0.035, (0, 0.125 * sy, 1.2), rot=(90, 0, 0), seg=12, seg2=5)
    p.done(root)

    p = Part("Astral_Star", glow, jitter=0)
    for sy in (-1, 1):
        star(p, (0, 0.135 * sy, 1.2), 0.34, 0.1, 0.09)
    for x, z, r in ((-0.36, 1.77, 0.09), (0.36, 1.77, 0.09)):
        star(p, (x, 0, z), r * 1.5, r * 0.5, 0.14)
    p.done(root)

    p = Part("Astral_Orbit", orbit, jitter=0)
    p.torus(0.53, 0.022, (0, 0, 1.2), rot=(18, 20, 0), seg=28, seg2=4)
    m = M((0, 0, 1.2), (18, 20, 0))
    for a, r in ((-60, 0.085), (75, 0.06), (190, 0.07)):  # petites planètes sur l'anneau
        q = m @ Vector((0.53 * math.cos(math.radians(a)), 0.53 * math.sin(math.radians(a)), 0))
        p.ball(r, tuple(q), sub=1)
    p.done(root)

    for i, yaw in enumerate((0, 180)):
        c = claw_part("Astral_Arm%d" % (i + 1), night, yaw, (0.12, 0.26), opens=-1, jitter=0)
        claw_tube(c, [(0.08, 0.28), (0.32, 0.17), (0.56, 0.24), (0.72, 0.42), (0.77, 0.64)], [0.13, 0.12, 0.1, 0.08, 0.05], seg=8)
        c.done(root)
        c = claw_part("Astral_Fluke%d" % (i + 1), lilac, yaw, (0.12, 0.26), opens=-1, jitter=0)
        claw_tube(c, [(0.62, 0.5), (0.72, 0.6), (0.76, 0.72), (0.74, 1.0)], [0.01, 0.12, 0.13, 0.006], seg=4, flat=1.5)  # patte en pointe
        cone(c, polar(0.72, 0.62, yaw), polar(0.48, 0.66, yaw), 0.07)
        c.done(root)


# ---------------------------------------------------------------- Fil du destin : aiguille d'or, bobine, soleil, plumes
def build_destiny(root):
    gold = mat("Destiny_Gold", "#E9B63A", rough=0.3, metal=0.5, rbx="Metal")
    ivory = mat("Destiny_Ivory", "#FFF6DF", rough=0.5)
    silk = mat("Destiny_Silk", "#F7D774", rough=0.7, rbx="Fabric")
    glow = mat("Destiny_Thread", "#FFE066", emit=1.8)

    p = Part("Destiny_Needle", gold, jitter=0)
    p.tube([(0, 0, 2.12), (0, 0, 1.7), (0, 0, 0.8), (0, 0, 0.3), (0, 0, -0.06)], [0.1, 0.12, 0.11, 0.075, 0.005], seg=8)
    for sx in (-1, 1):  # chas de l'aiguille
        p.tube([(0, 0, 2.08), (0.1 * sx, 0, 2.2), (0.11 * sx, 0, 2.38), (0, 0, 2.56)], [0.06, 0.05, 0.045, 0.02], seg=6)
    for z in (1.0, 1.62):  # joues de la bobine
        p.cyl(0.37, 0.08, (0, 0, z), seg=16)
    for k in range(12):  # rayons du soleil autour de la joue du haut
        yaw = 30 * k
        cone(p, polar(0.33, 1.62, yaw), polar(0.62 if k % 2 == 0 else 0.5, 1.62, yaw), 0.06 if k % 2 == 0 else 0.045, seg=4)
    p.done(root)

    p = Part("Destiny_Silk", silk, jitter=0.003)
    for i in range(6):
        p.torus(0.235 + 0.03 * math.sin((i + 0.5) / 6 * math.pi), 0.055, (0, 0, 1.085 + i * 0.09), rot=(4 if i % 2 else -4, 0, 0), seg=14, seg2=5)
    p.done(root)

    p = Part("Destiny_Thread", glow, jitter=0)
    pts = []  # fil qui descend de la bobine en spirale jusqu'à la pointe
    for i in range(37):
        t = i / 36
        a = math.radians(-90 + t * 1080)
        r = 0.27 * (1 - t) + 0.06
        pts.append((math.cos(a) * r, math.sin(a) * r, 0.93 - 0.8 * t))
    p.tube(pts, [0.02] * len(pts), seg=4)
    p.torus(0.325, 0.022, (0, 0, 1.36), rot=(9, 0, 0), seg=18, seg2=4)
    p.done(root)

    for i, yaw in enumerate((-45, 45, 135, 225)):
        path = [(0.3, 1.0), (0.52, 0.98), (0.69, 0.78), (0.67, 0.5), (0.48, 0.24), (0.22, 0.04)]
        c = claw_part("Destiny_Feather%d" % (i + 1), ivory, yaw, (0.32, 1.0), jitter=0)
        claw_tube(c, path, [0.05, 0.1, 0.12, 0.11, 0.08, 0.006], seg=6, flat=0.5)
        # barbes de plume vers l'extérieur
        for pts in (
            ((0.5, 0.94), (0.72, 1.12), (0.82, 1.5)),
            ((0.62, 0.8), (0.84, 0.94), (0.94, 1.24)),
            ((0.66, 0.6), (0.86, 0.7), (0.98, 0.96)),
        ):
            c.tube([polar(r, z, yaw) for r, z in pts], [0.07, 0.1, 0.006], seg=4, flat=0.35, side=tangent(yaw))
        c.done(root)
        c = claw_part("Destiny_Joint%d" % (i + 1), gold, yaw, (0.32, 1.0), jitter=0)  # articulation et nervure
        c.ball(0.095, polar(0.33, 1.0, yaw), sub=1)
        for s in (-1, 1):
            c.tube([polar(r, z, yaw, w * s) for r, z, w in ((0.5, 0.98, 0.05), (0.69, 0.78, 0.062), (0.67, 0.5, 0.057), (0.48, 0.24, 0.042))], [0.012, 0.024, 0.022, 0.006], seg=4)
        c.done(root)


HOOKS = (
    ("Starter", build_starter),
    ("Vine", build_vine),
    ("Amber", build_amber),
    ("Frost", build_frost),
    ("Ember", build_ember),
    ("Astral", build_astral),
    ("Destiny", build_destiny),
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
    for i, (gid, fn) in enumerate(HOOKS):
        root = empty("Grapple_" + gid, None, ((i - (len(HOOKS) - 1) / 2) * SPACING, 0, 0))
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
    sc.render.resolution_x, sc.render.resolution_y = 2400, 620
    sc.eevee.taa_render_samples = 16  # rendu de contrôle : rapide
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

    light("Studio_Key", "AREA", (0, -6, 8), 2600, size=14, rot=(25, 0, 0))
    light("Studio_Rim", "AREA", (0, 5, 4), 900, "#9CC4FF", size=14, rot=(-120, 0, 0))
    light("Studio_Fill", "AREA", (-6, -5, 2), 250, size=6, rot=(75, 0, -50))

    cam = bpy.data.objects.get("Camera")
    if cam is None:
        cam = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
        sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.lens = 50
    return cam


def aim(cam, loc, target):
    cam.location = loc
    d = Vector(target) - Vector(loc)
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()


def open_claws(roots, degrees):
    """Pose les griffes ouvertes de `degrees` (0 = repos), comme GrappleToolAnimator en jeu."""
    for root in roots.values():
        for ob in root.children_recursive:
            if ob.get("role") == "Claw":
                a = math.radians(ob["yaw"])
                axis = Vector((math.sin(a), -math.cos(a), 0))
                ob.rotation_mode = "AXIS_ANGLE"
                ob.rotation_axis_angle = (math.radians(degrees) * ob["opens"], *axis)


def render_views(out_dir, roots):
    cam = setup_studio()
    sc = bpy.context.scene
    views = {
        "front": ((0, -22, 2.4), (0, 0, 1.25)),
        "high": ((0, -20, 13), (0, 0, 1.1)),
        "open": ((0, -22, 5), (0, 0, 1.25)),
    }
    paths = []
    for name, (loc, tgt) in views.items():
        aim(cam, loc, tgt)
        open_claws(roots, 32 if name == "open" else 0)
        sc.render.filepath = os.path.join(out_dir, "grapples_%s.png" % name)
        bpy.ops.render.render(write_still=True)
        paths.append(sc.render.filepath)
    open_claws(roots, 0)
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
                    "yaw": ob["yaw"],
                    "opens": ob["opens"],
                    "triangles": tris,
                }
            )
        meta[gid] = {"parts": parts}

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
            print(render_views(out, ROOTS))
        if "export" in argv:
            export_roblox(os.path.join(out, "fbx"), ROOTS)
        if "save" in argv:
            bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, "grapples.blend"))
