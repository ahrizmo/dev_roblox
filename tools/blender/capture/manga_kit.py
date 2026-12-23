"""Rendu manga : matériaux en aplats (3 tons), contour encré (coque inversée), volumes par anneaux."""

import math

import bpy
import numpy as np
from decor import srgb
from mathutils import Matrix, Vector

MATS = {}


def _toon(nt, color_socket, shadow="8b83c4", mid="d6d2ee", rim=0.0, haze=None):
    """Couleur × palier d'ombre (diffus -> RGB -> rampe constante) + liseré, en émission."""
    n, ln = nt.nodes, nt.links
    n.remove(next(x for x in n if x.type == "BSDF_PRINCIPLED"))
    out = next(x for x in n if x.type == "OUTPUT_MATERIAL")
    dif = n.new("ShaderNodeBsdfDiffuse")
    dif.inputs["Color"].default_value = (1, 1, 1, 1)
    s2r = n.new("ShaderNodeShaderToRGB")
    ramp = n.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    e = ramp.color_ramp.elements
    e[0].position, e[0].color = 0.0, (*srgb(shadow), 1)
    e[1].position, e[1].color = 0.66, (1, 1, 1, 1)
    m = e.new(0.42)
    m.color = (*srgb(mid), 1)
    mul = n.new("ShaderNodeMix")
    mul.data_type, mul.blend_type = "RGBA", "MULTIPLY"
    mul.inputs[0].default_value = 1.0
    ln.new(dif.outputs[0], s2r.inputs[0])
    ln.new(s2r.outputs[0], ramp.inputs[0])
    ln.new(ramp.outputs[0], mul.inputs[6])
    if isinstance(color_socket, tuple):
        mul.inputs[7].default_value = color_socket
    else:
        ln.new(color_socket, mul.inputs[7])
    res = mul.outputs[2]
    if rim > 0:
        lw = n.new("ShaderNodeLayerWeight")
        lw.inputs["Blend"].default_value = 0.32
        st = n.new("ShaderNodeMath")
        st.operation = "GREATER_THAN"
        st.inputs[1].default_value = 0.62
        k = n.new("ShaderNodeMath")
        k.operation = "MULTIPLY"
        k.inputs[1].default_value = rim
        ad = n.new("ShaderNodeMix")
        ad.data_type, ad.blend_type = "RGBA", "ADD"
        ad.inputs[7].default_value = (*srgb("a8fff0"), 1)
        ln.new(lw.outputs["Facing"], st.inputs[0])
        ln.new(st.outputs[0], k.inputs[0])
        ln.new(k.outputs[0], ad.inputs[0])
        ln.new(res, ad.inputs[6])
        res = ad.outputs[2]
    if haze:
        color, near, far, most = haze
        cd = n.new("ShaderNodeCameraData")
        mr = n.new("ShaderNodeMapRange")
        mr.inputs["From Min"].default_value, mr.inputs["From Max"].default_value = near, far
        mr.inputs["To Max"].default_value = most
        mx = n.new("ShaderNodeMix")
        mx.data_type = "RGBA"
        mx.inputs[7].default_value = (*srgb(color), 1)
        ln.new(cd.outputs["View Distance"], mr.inputs["Value"])
        ln.new(mr.outputs[0], mx.inputs[0])
        ln.new(res, mx.inputs[6])
        res = mx.outputs[2]
    em = n.new("ShaderNodeEmission")
    ln.new(res, em.inputs["Color"])
    ln.new(em.outputs[0], out.inputs[0])


def flat(hexc, rim=0.25):
    key = ("flat", hexc, rim)
    if key not in MATS:
        m = bpy.data.materials.new("Toon_" + hexc)
        m.use_nodes = True
        m.diffuse_color = (*srgb(hexc), 1)
        _toon(m.node_tree, (*srgb(hexc), 1), rim=rim)
        MATS[key] = m
    return MATS[key]


def vertex_color(name, haze=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    a = m.node_tree.nodes.new("ShaderNodeVertexColor")
    a.layer_name = "Col"
    _toon(m.node_tree, a.outputs[0], shadow="7d86b8", haze=haze)
    return m


def vertex_glow(name, strength=1.6):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n = m.node_tree.nodes
    a = n.new("ShaderNodeVertexColor")
    a.layer_name = "Col"
    b = next(x for x in n if x.type == "BSDF_PRINCIPLED")
    out = next(x for x in n if x.type == "OUTPUT_MATERIAL")
    n.remove(b)
    e = n.new("ShaderNodeEmission")
    e.inputs[1].default_value = strength
    m.node_tree.links.new(a.outputs[0], e.inputs[0])
    m.node_tree.links.new(e.outputs[0], out.inputs[0])
    return m


def textured(name, image, rim=0.2):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    t = m.node_tree.nodes.new("ShaderNodeTexImage")
    t.image = image
    t.interpolation = "Closest"
    _toon(m.node_tree, t.outputs[0], rim=rim)
    return m


def glow(hexc, strength=2.0):
    key = ("glow", hexc, strength)
    if key not in MATS:
        m = bpy.data.materials.new("Glow_" + hexc)
        m.use_nodes = True
        n = m.node_tree.nodes
        out = next(x for x in n if x.type == "OUTPUT_MATERIAL")
        n.remove(next(x for x in n if x.type == "BSDF_PRINCIPLED"))
        e = n.new("ShaderNodeEmission")
        e.inputs[0].default_value = (*srgb(hexc), 1)
        e.inputs[1].default_value = strength
        m.node_tree.links.new(e.outputs[0], out.inputs[0])
        m.diffuse_color = (*srgb(hexc), 1)
        MATS[key] = m
    return MATS[key]


def ink():
    if "ink" not in MATS:
        m = glow("15101f", 1.0).copy()
        m.name = "Ink"
        m.use_backface_culling = True
        m.use_backface_culling_shadow = True
        MATS["ink"] = m
    return MATS["ink"]


def outline(ob, width=0.035):
    """Contour encré : coque inversée (se refait dans Roblox avec un maillage doublé ou un Highlight)."""
    ob.data.materials.append(ink())
    s = ob.modifiers.new("Ink", "SOLIDIFY")
    s.thickness = width
    s.offset = 1
    s.use_flip_normals = True
    s.use_rim = False
    s.material_offset = len(ob.data.materials) - 1
    return s


class Builder:
    """Assemble un maillage à poids rigides : chaque volume appartient à un os."""

    def __init__(self):
        self.v, self.f, self.m, self.w, self.s = [], [], [], [], []
        self.mats = []

    def add(self, verts, faces, mat, bone, smooth=True):
        if mat not in self.mats:
            self.mats.append(mat)
        i, o = self.mats.index(mat), len(self.v)
        # Orientation : normales vers l'extérieur (volume signé positif)
        vs = [Vector(p) for p in verts]
        c = sum(vs, Vector()) / len(vs)
        vol = 0
        for f in faces:
            for a in range(1, len(f) - 1):
                vol += (vs[f[0]] - c).dot((vs[f[a]] - c).cross(vs[f[a + 1]] - c))
        if vol < 0:
            faces = [tuple(reversed(f)) for f in faces]
        self.v += [tuple(p) for p in vs]
        self.f += [tuple(o + k for k in f) for f in faces]
        self.m += [i] * len(faces)
        self.s += [smooth] * len(faces)
        self.w += [bone] * len(vs)

    def loft(self, rings, mat, bone, seg=14, power=2.0, up=(0, -1, 0), smooth=True):
        """rings : (centre, demi-largeur, demi-profondeur). La profondeur suit `up` ; power > 2 = plus carré."""
        pts = [Vector(r[0]) for r in rings]
        V, F = [], []
        for i, r in enumerate(rings):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            u = Vector(up)
            u = (u - d * u.dot(d)).normalized()
            s = d.cross(u)
            for k in range(seg):
                a = k / seg * math.tau
                ca, sa = math.cos(a), math.sin(a)
                q = (abs(ca) ** power + abs(sa) ** power) ** (-1 / power)
                V.append(pts[i] + s * (ca * q * r[1]) + u * (sa * q * r[2]))
        for i in range(len(rings) - 1):
            for k in range(seg):
                a, b = i * seg + k, i * seg + (k + 1) % seg
                F.append((a, b, b + seg, a + seg))
        F += [tuple(range(seg))[::-1], tuple(range(len(V) - seg, len(V)))]
        self.add(V, F, mat, bone, smooth)

    def ball(self, c, r, mat, bone, scale=(1, 1, 1), seg=14, ring=8):
        c = Vector(c)
        V, F = [c + Vector((0, 0, r * scale[2]))], []
        for i in range(1, ring):
            t = i / ring * math.pi
            for k in range(seg):
                a = k / seg * math.tau
                V.append(c + Vector((math.sin(t) * math.cos(a) * r * scale[0], math.sin(t) * math.sin(a) * r * scale[1], math.cos(t) * r * scale[2])))
        V.append(c - Vector((0, 0, r * scale[2])))
        for k in range(seg):
            F.append((0, 1 + k, 1 + (k + 1) % seg))
            F.append((len(V) - 1, 1 + (ring - 2) * seg + (k + 1) % seg, 1 + (ring - 2) * seg + k))
        for i in range(ring - 2):
            for k in range(seg):
                a, b = 1 + i * seg + k, 1 + i * seg + (k + 1) % seg
                F.append((a, a + seg, b + seg, b))
        self.add(V, F, mat, bone)

    def spike(self, base, tip, r, mat, bone, bend=(0, 0, 0), flat_=0.55, up=(0, -1, 0), seg=8):
        """Mèche : pointe courbe."""
        a, b, k = Vector(base), Vector(tip), Vector(bend)
        rs = []
        for i, w in enumerate((0.75, 1.0, 0.85, 0.55, 0.02)):
            t = i / 4
            rs.append((a.lerp(b, t) + k * (4 * t * (1 - t)), r * w, r * w * flat_))
        self.loft(rs, mat, bone, seg=seg, up=up, power=1.6)

    def box(self, c, s, mat, bone, rot=None):
        R = rot or Matrix.Identity(3)
        V = [Vector(c) + R @ Vector((x * s[0] / 2, y * s[1] / 2, z * s[2] / 2)) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
        self.add(V, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], mat, bone, False)

    def build(self, name, collection, armature=None):
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.v, [], self.f)
        for m in self.mats:
            me.materials.append(m)
        me.polygons.foreach_set("material_index", self.m)
        me.polygons.foreach_set("use_smooth", self.s)
        me.update()
        ob = bpy.data.objects.new(name, me)
        collection.objects.link(ob)
        if armature:
            groups = {}
            for i, w in enumerate(self.w):
                for n, k in ((w, 1.0),) if isinstance(w, str) else w:
                    groups.setdefault(n, []).append((i, k))
            for n in sorted(groups):
                g = ob.vertex_groups.new(name=n)
                for i, k in groups[n]:
                    g.add([i], k, "REPLACE")
            ob.parent = armature
            ob.modifiers.new("Rig", "ARMATURE").object = armature
        return ob


def ensure(name, parent=None):
    c = bpy.data.collections.get(name) or bpy.data.collections.new(name)
    p = parent or bpy.context.scene.collection
    if c.name not in p.children:
        p.children.link(c)
    return c


__all__ = ["np"]
