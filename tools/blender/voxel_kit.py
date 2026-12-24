"""Boîte à outils commune des monstres voxel (Blender, ligne de commande).

Utilisée par tools/blender/build_<monstre>.py. Repère : Z en haut, le monstre regarde vers -Y, point le plus bas à Z = 0.
- Blocs : boîtes biseautées, texture pixel (même taille de pixel partout), un groupe vide « <Nom>_Grp » par partie
  animée ; « {s} » dans un nom de groupe = L (côté +X, gauche du monstre) ou R (côté -X).
- Effets (spores, pétales, ondes...) : collection « <Nom>_FX », jamais exportée vers Roblox.
- Animation : 4 séquences de 48 images à la suite (Move, Idle, Hook, Attack), marqueurs sur la timeline ;
  l'image 1 est la pose de repos (lue par export_voxel_model.py).
"""

import math
import os
import random

import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

SEGMENTS = ("Move", "Idle", "Hook", "Attack")
SEG_LEN = 48

S = {}  # état du modèle en cours
GROUPS = {}
MATS = {}
KEYS = []  # (objet, seg, image, canal, valeur, interpolation)
MKEYS = []  # (matériau, seg, image, force)


def srgb(h):
    c = [int(h[i : i + 2], 16) / 255 for i in (0, 2, 4)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]


def setup(name, hexes, glows, texel, seed=7):
    random.seed(seed)
    np.random.seed(seed)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    col = bpy.data.collections.new(name)
    scene.collection.children.link(col)
    fx = bpy.data.collections.new(name + "_FX")
    scene.collection.children.link(fx)
    root = bpy.data.objects.new(name + "_Root", None)
    col.objects.link(root)
    S.update(name=name, scene=scene, col=col, fx=fx, root=root, hex=hexes, glow=glows, texel=texel)
    GROUPS.clear()
    MATS.clear()
    KEYS.clear()
    MKEYS.clear()
    return root


def pixel_image(name, hexcol):
    n = 32
    base = np.array([int(hexcol[i : i + 2], 16) / 255 for i in (0, 2, 4)])
    img = np.ones((n, n, 4))
    img[:, :, :3] = base
    for _ in range(30):
        s = random.choice([1, 2, 2, 3])
        x, y = random.randrange(n), random.randrange(n)
        f = random.choice([0.85, 0.9, 1.1, 1.16])
        for dx in range(s):
            for dy in range(s):
                img[(y + dy) % n, (x + dx) % n, :3] = np.clip(base * f, 0, 1)
    im = bpy.data.images.new(name, n, n)
    im.pixels.foreach_set(img.ravel().astype(np.float32))
    im.pack()
    return im


def mat(key):
    if key in MATS:
        return MATS[key]
    m = bpy.data.materials.new(key)
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    glow = S["glow"]
    h = glow[key][0] if key in glow else S["hex"][key]
    m.diffuse_color = (*srgb(h), 1)  # lu par export_voxel_model.py
    if key in glow:
        bsdf.inputs["Base Color"].default_value = (*srgb(h), 1)
        bsdf.inputs["Emission Color"].default_value = (*srgb(h), 1)
        bsdf.inputs["Emission Strength"].default_value = glow[key][1]
    else:
        tc = nt.nodes.new("ShaderNodeTexCoord")
        tc.object = S["root"]
        mp = nt.nodes.new("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = (1 / (S["texel"] * 32),) * 3
        ti = nt.nodes.new("ShaderNodeTexImage")
        ti.image = pixel_image("px_" + key, h)
        ti.interpolation = "Closest"
        ti.projection = "BOX"
        nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
        nt.links.new(mp.outputs["Vector"], ti.inputs["Vector"])
        nt.links.new(ti.outputs["Color"], bsdf.inputs["Base Color"])
        metal = key.startswith("iron") or key.startswith("gold")
        bsdf.inputs["Metallic"].default_value = 0.5 if metal else 0.0
        bsdf.inputs["Roughness"].default_value = 0.5 if metal else 0.78
    MATS[key] = m
    return m


def group(name, world=(0, 0, 0), parent=None, fx=False):
    """Groupe vide dont l'origine (monde) est le pivot de l'animation."""
    e = bpy.data.objects.new(name, None)
    (S["fx"] if fx else S["col"]).objects.link(e)
    e.parent = GROUPS[parent] if parent else S["root"]
    pw = Vector(GROUPS[parent]["world"]) if parent else Vector((0, 0, 0))
    e.location = Vector(world) - pw
    e["world"] = list(world)
    e.empty_display_size = 0.2
    GROUPS[name] = e
    return e


def _mesh_box(nm):
    me = bpy.data.meshes.new(nm)
    v = [(x * 0.5, y * 0.5, z * 0.5) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
    f = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    me.from_pydata(v, [], f)
    me.update()
    for p in me.polygons:
        p.use_smooth = False
    return me


def box(name, c, s, material, grp, rot=(0, 0, 0), sym=False, bevel=0.07):
    """Boîte : centre c (monde), taille s, rotation en degrés (XYZ). sym = copie miroir sur X (suffixes _L / _R)."""
    out = []
    sides = [(1, "L")] + ([(-1, "R")] if sym else [])
    for sx, side in sides:
        gname = grp.replace("{s}", side)
        g = GROUPS[gname]
        nm = name + (("_" + side) if sym else "")
        ob = bpy.data.objects.new(nm, _mesh_box(nm))
        (S["fx"] if g.users_collection[0] == S["fx"] else S["col"]).objects.link(ob)
        ob.parent = g
        ob.location = Vector((c[0] * sx, c[1], c[2])) - Vector(g["world"])
        ob.scale = s
        ob.rotation_euler = Euler((math.radians(rot[0]), math.radians(rot[1] * sx), math.radians(rot[2] * sx)))
        ob.data.materials.append(mat(material))
        if bevel > 0:
            bm = ob.modifiers.new("Bevel", "BEVEL")
            bm.width = bevel * min(s)
            bm.segments = 1
            bm.limit_method = "NONE"
        out.append(ob)
    return out


def chain(name, pts, thick, material, grp, sym=False, bevel=0.07):
    """Suite de boîtes reliant les points (branches, racines, bois, lianes) : un bloc par segment."""
    out = []
    for i in range(len(pts) - 1):
        a, b = Vector(pts[i]), Vector(pts[i + 1])
        d = b - a
        L = d.length
        q = d.to_track_quat("Z", "Y")
        e = q.to_euler()
        t = thick[i] if isinstance(thick, (list, tuple)) else thick
        out += box(
            f"{name}{i}",
            tuple((a + b) / 2),
            (t, t, L + t * 0.6),
            material,
            grp,
            rot=tuple(math.degrees(x) for x in e),
            sym=sym,
            bevel=bevel,
        )
    return out


def mesh_objects(fx=False):
    return [o for o in (S["fx"] if fx else S["col"]).all_objects if o.type == "MESH"]


def ground():
    """Point le plus bas du modèle (hors effets) à Z = 0."""
    bpy.context.view_layer.update()
    minz = min((o.matrix_world @ Vector(c)).z for o in mesh_objects() for c in o.bound_box)
    S["root"].location.z -= minz
    bpy.context.view_layer.update()
    print("ground offset:", -minz, "blocks:", len(mesh_objects()), "fx blocks:", len(mesh_objects(True)))


def bounds():
    bpy.context.view_layer.update()
    pts = [o.matrix_world @ Vector(c) for o in mesh_objects() for c in o.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return lo, hi


# =================================================================== ANIMATION
def seg_frame(seg, f):
    # image 1 = pose de repos (exportée) ; les séquences commencent à l'image 2
    return SEGMENTS.index(seg) * SEG_LEN + 2 + f


def k(obj, seg, f, loc=None, rot=None, scl=None, interp="BEZIER"):
    """Clé relative au repos : loc = décalage, rot = degrés ajoutés, scl = facteur (nombre ou triplet).
    obj = objet ou nom de groupe. f = image dans la séquence (0..48)."""
    ob = GROUPS[obj] if isinstance(obj, str) else obj
    if loc is not None:
        KEYS.append((ob, seg, f, "location", tuple(loc), interp))
    if rot is not None:
        KEYS.append((ob, seg, f, "rotation_euler", tuple(rot), interp))
    if scl is not None:
        sv = (scl,) * 3 if isinstance(scl, (int, float)) else tuple(scl)
        KEYS.append((ob, seg, f, "scale", sv, interp))


def km(material, seg, f, strength):
    MKEYS.append((material, seg, f, strength))


def pivot_offset(rot_deg, pivot, rest_loc=(0, 0, 0)):
    """Décalage de position pour tourner la racine de rot_deg autour d'un point fixe pivot (monde)."""
    R = Euler(tuple(math.radians(a) for a in rot_deg)).to_matrix()
    p = Vector(pivot) - Vector(rest_loc)
    return tuple(p - R @ p)


def _value(ob, ch, rest, v):
    if ch == "location":
        return tuple(r + d for r, d in zip(rest, v))
    if ch == "rotation_euler":
        return tuple(r + math.radians(d) for r, d in zip(rest, v))
    base = Vector(ob.get("base_scale", rest))
    return tuple(b * d for b, d in zip(base, v))


def finalize_anim():
    scene = S["scene"]
    prefs = bpy.context.preferences.edit
    scene.render.fps = 24
    scene.frame_start, scene.frame_end = 1, SEG_LEN * len(SEGMENTS) + 1
    scene.timeline_markers.new("Rest", frame=1)
    for i, seg in enumerate(SEGMENTS):
        scene.timeline_markers.new(seg, frame=seg_frame(seg, 0))
    by_obj = {}
    for ob, seg, f, ch, v, it in KEYS:
        by_obj.setdefault(ob.name, (ob, {}))[1].setdefault(ch, []).append((seg, f, v, it))
    for _, (ob, chans) in by_obj.items():
        rests = {
            "location": tuple(ob.location),
            "rotation_euler": tuple(ob.rotation_euler),
            "scale": tuple(ob.scale) if not ob.get("hidden") else (0.0, 0.0, 0.0),
        }
        for ch, items in chans.items():
            rest = rests[ch]
            prefs.keyframe_new_interpolation_type = "CONSTANT"
            setattr(ob, ch, rest)
            ob.keyframe_insert(ch, frame=1)
            for seg in SEGMENTS:
                mine = {f: (v, it) for s, f, v, it in items if s == seg}
                for edge in (0, SEG_LEN - 1):
                    if edge not in mine:
                        mine[edge] = (None, "BEZIER")
                for f in sorted(mine):
                    v, it = mine[f]
                    val = rest if v is None else _value(ob, ch, rest, v)
                    prefs.keyframe_new_interpolation_type = it
                    setattr(ob, ch, val)
                    ob.keyframe_insert(ch, frame=seg_frame(seg, f))
            setattr(ob, ch, rest)
    for mkey in {m for m, *_ in MKEYS}:
        m = MATS[mkey]
        sock = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Emission Strength"]
        rest = S["glow"][mkey][1]
        sock.default_value = rest
        sock.keyframe_insert("default_value", frame=1)
        for seg in SEGMENTS:
            mine = {f: st for mm, s, f, st in MKEYS if mm == mkey and s == seg}
            for edge in (0, SEG_LEN - 1):
                mine.setdefault(edge, rest)
            for f in sorted(mine):
                prefs.keyframe_new_interpolation_type = "BEZIER"
                sock.default_value = mine[f]
                sock.keyframe_insert("default_value", frame=seg_frame(seg, f))
        sock.default_value = rest
    prefs.keyframe_new_interpolation_type = "BEZIER"
    scene.frame_set(1)


def fx_burst(name, center, n, size, material, radius=1.0, spread_z=0.5, parent=None, seed=0):
    """Groupe d'effets caché au repos : n petits cubes répartis autour du centre (agrandir le groupe = éclatement)."""
    g = group(name, center, parent, fx=True)
    g["hidden"] = True
    g["base_scale"] = [1.0, 1.0, 1.0]
    rnd = random.Random(seed)
    for i in range(n):
        a = rnd.uniform(0, math.tau)
        r = rnd.uniform(0.3, 1.0) * radius
        p = Vector(center) + Vector((math.cos(a) * r, math.sin(a) * r, rnd.uniform(-spread_z, spread_z)))
        s = size * rnd.uniform(0.6, 1.2)
        box(f"{name}_{i}", tuple(p), (s, s, s), material, name, rot=(rnd.uniform(0, 90),) * 3, bevel=0.0)
    g.scale = (0, 0, 0)
    return g


def fx_pop(g, seg, f0, f1, grow=1.6, rise=(0, 0, 0), spin=(0, 0, 0)):
    """Fait apparaître le groupe d'effets entre f0 et f1 : il grandit, monte et disparaît."""
    mid = f0 + (f1 - f0) * 0.35
    k(g, seg, f0 - 1, scl=0.0, loc=(0, 0, 0), rot=(0, 0, 0), interp="CONSTANT")
    k(g, seg, f0, scl=0.3, loc=(0, 0, 0), rot=(0, 0, 0))
    k(g, seg, int(mid), scl=1.0, loc=tuple(x * 0.4 for x in rise), rot=tuple(x * 0.4 for x in spin))
    k(g, seg, f1, scl=grow, loc=rise, rot=spin, interp="CONSTANT")
    k(g, seg, f1 + 1, scl=0.0, loc=rise, rot=spin)


# =================================================================== STUDIO, RENDUS
def studio():
    scene = S["scene"]
    lo, hi = bounds()
    size = max(hi - lo)
    S["size"] = size
    world = bpy.data.worlds.new("Studio")
    scene.world = world
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (*srgb("2c2c31"), 1)
    bg.inputs["Strength"].default_value = 0.6
    bpy.ops.mesh.primitive_plane_add(size=size * 16, location=(0, 0, 0))
    floor = bpy.context.object
    floor.name = "Studio_Floor"
    fm = bpy.data.materials.new("FloorGrid")
    nt = fm.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bt = nt.nodes.new("ShaderNodeTexBrick")
    bt.inputs["Color1"].default_value = (*srgb("6c6c70"), 1)
    bt.inputs["Color2"].default_value = (*srgb("6c6c70"), 1)
    bt.inputs["Mortar"].default_value = (*srgb("5e5e62"), 1)
    bt.inputs["Scale"].default_value = 1.0
    bt.inputs["Mortar Size"].default_value = 0.008
    bt.offset = 0.0
    bt.squash = 1.0
    nt.links.new(bt.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.85
    floor.data.materials.append(fm)
    bpy.ops.mesh.primitive_plane_add(
        size=size * 16, location=(0, size * 4.5, size * 4), rotation=(math.radians(90), 0, 0)
    )
    wall = bpy.context.object
    wall.name = "Studio_Backdrop"
    wm = bpy.data.materials.new("Backdrop")
    next(n for n in wm.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (
        *srgb("2e2e33"),
        1,
    )
    wall.data.materials.append(wm)
    u = size / 2.0  # lumières à l'échelle du modèle (réglées sur Falotin, ~2 unités)
    e = u * u

    def light(name, loc, rot, energy, color, sz):
        ld = bpy.data.lights.new(name, "AREA")
        ld.energy = energy * e
        ld.color = srgb(color)
        ld.size = sz * u
        o = bpy.data.objects.new(name, ld)
        scene.collection.objects.link(o)
        o.location = tuple(x * u for x in loc)
        o.rotation_euler = [math.radians(r) for r in rot]

    light("Key", (-2, -4, 6), (35, 0, -25), 420, "fff4e8", 4)
    light("Fill", (4, -3, 2.5), (70, 0, 55), 160, "e8eeff", 4)
    light("Rim", (1.5, 5, 4), (-55, 0, 165), 380, "a8c4ff", 3)
    light("BackFill", (-4, 5, 3), (-70, 0, 210), 160, "fff0e0", 4)
    light("Top", (0, 0, 7), (0, 0, 0), 140, "ffffff", 4)

    try:
        scene.render.engine = "BLENDER_EEVEE"
    except TypeError as err:
        print("EEVEE indisponible:", err)
        scene.render.engine = "CYCLES"
        scene.cycles.samples = 24
    scene.render.resolution_x = scene.render.resolution_y = 640
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    try:
        scene.eevee.use_shadows = True
        scene.eevee.taa_render_samples = 32
    except Exception:
        pass
    try:
        scene.render.use_compositing = True
        ng = bpy.data.node_groups.new("Glow", "CompositorNodeTree")
        scene.compositing_node_group = ng
        i = ng.nodes.new("CompositorNodeRLayers")
        g = ng.nodes.new("CompositorNodeGlare")
        o = ng.nodes.new("NodeGroupOutput")
        ng.interface.new_socket("Image", in_out="OUTPUT", socket_type="NodeSocketColor")
        for kk, v in (("Type", "Fog Glow"), ("Threshold", 1.5), ("Size", 0.3), ("Strength", 0.5)):
            if kk in g.inputs:
                try:
                    g.inputs[kk].default_value = v
                except Exception:
                    pass
        ng.links.new(i.outputs["Image"], g.inputs["Image"])
        ng.links.new(g.outputs["Image"], o.inputs[0])
    except Exception as err:
        print("glare skipped:", err)
    cam_d = bpy.data.cameras.new("Cam")
    cam_d.lens = 70
    cam = bpy.data.objects.new("Camera", cam_d)
    scene.collection.objects.link(cam)
    scene.camera = cam
    S["cam"] = cam
    S["bounds"] = (lo, hi)


def aim(az, el, pad=1.0):
    """Caméra autour du modèle : az = 0 de face (depuis -Y), 90 = côté droit du spectateur (+X)."""
    lo, hi = S["bounds"]
    c = (lo + hi) / 2
    rad = (hi - lo).length / 2 * pad
    d = rad / math.tan(math.radians(14)) * 1.05
    a, e = math.radians(az), math.radians(el)
    loc = c + Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e))) * d
    cam = S["cam"]
    cam.location = loc
    cam.rotation_euler = (c - loc).to_track_quat("-Z", "Y").to_euler()


VIEWS = {"front": (0, 12), "side": (90, 12), "back": (180, 12), "front34": (35, 16), "back34": (215, 16)}


def render_views(out, views=("front", "side", "back", "front34")):
    scene = S["scene"]
    scene.frame_set(1)
    for nm in views:
        aim(*VIEWS[nm])
        scene.render.filepath = os.path.join(out, f"render_{nm}.png")
        bpy.ops.render.render(write_still=True)
        print("rendered", nm)


def anim_sheet(out, per_seg=6, cell=256, view="front34", pad=1.45):
    """Planche : une ligne par séquence (Move, Idle, Hook, Attack), per_seg images régulières par ligne."""
    scene = S["scene"]
    aim(*VIEWS[view], pad=pad)
    rx = scene.render.resolution_x
    scene.render.resolution_x = scene.render.resolution_y = cell
    tmp = os.path.join(out, "anim")
    os.makedirs(tmp, exist_ok=True)
    sheet = np.zeros((cell * len(SEGMENTS), cell * per_seg, 4), dtype=np.float32)
    for r, seg in enumerate(SEGMENTS):
        for cidx in range(per_seg):
            f = seg_frame(seg, int(cidx * SEG_LEN / per_seg) + 2)
            scene.frame_set(f)
            p = os.path.join(tmp, f"{seg}_{cidx}.png")
            scene.render.filepath = p
            bpy.ops.render.render(write_still=True)
            im = bpy.data.images.load(p)
            px = np.array(im.pixels[:], dtype=np.float32).reshape(cell, cell, 4)
            bpy.data.images.remove(im)
            row = len(SEGMENTS) - 1 - r  # les images Blender commencent en bas
            sheet[row * cell : (row + 1) * cell, cidx * cell : (cidx + 1) * cell] = px
    img = bpy.data.images.new("sheet", cell * per_seg, cell * len(SEGMENTS), alpha=True)
    img.pixels.foreach_set(sheet.ravel())
    img.filepath_raw = os.path.join(out, "anim_sheet.png")
    img.file_format = "PNG"
    img.save()
    scene.render.resolution_x = scene.render.resolution_y = rx
    scene.frame_set(1)
    print("sheet", img.filepath_raw)


def save(out, filename):
    S["scene"].frame_set(1)
    aim(*VIEWS["front34"])
    p = os.path.join(out, filename)
    bpy.ops.wm.save_as_mainfile(filepath=p)
    print("DONE", p)


def parse_out(default):
    import sys

    args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    out = args[args.index("--out") + 1] if "--out" in args else default
    out = os.path.abspath(out)
    os.makedirs(out, exist_ok=True)
    return out, "--norender" not in args, "--noanim" not in args


__all__ = ["Matrix"]
