"""Capture des 9 monstres aux formes particulières (creature.py) : montage, 8 animations chacun, contrôles et planches.

Lancer (racine du repo), après build_animation.py --save :
  & "...\\blender.exe" --background assets\\capture_anim\\capture_animations.blend \
      --python tools\\blender\\capture\\build_creature.py -- [--only Falotin] [--save] [--sheet Flee,Power] [--out dossier]
"""

import math
import os
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import manga_kit as mk  # noqa: E402
import creature as cr  # noqa: E402
import solver as sv  # noqa: E402
from clips import CLIPS  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
OUT = os.path.join(cr.ROOT, "assets", "capture_anim")
OUT_IMG = ARGS[ARGS.index("--out") + 1] if "--out" in ARGS else OUT
ONLY = ARGS[ARGS.index("--only") + 1].split(",") if "--only" in ARGS else list(cr.CREATURES)
D, scene = bpy.data, bpy.context.scene
FOX = {b.name: b.head_local.copy() for b in D.objects["RIG_Monster_Quadruped"].data.bones if b.name != "Root"}


def build(mon):
    """Maillages exacts du jeu, un os par articulation."""
    col = mk.ensure("MONSTRE_" + mon.id)
    before = set(D.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(mon.mesh, mon.id + ".glb"))
    objs = [o for o in D.objects if o not in before]
    data = D.armatures.new("RIG_" + mon.id)
    arm = D.objects.new("RIG_" + mon.id, data)
    col.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for g, p in mon.pivots.items():
        b = data.edit_bones.new(g)
        b.head, b.tail = p, p + Vector((0, 0, 2))
    bpy.ops.object.mode_set(mode="OBJECT")
    atlas, verts = None, {}
    for o in objs:
        if o.type != "MESH":
            D.objects.remove(o)
            continue
        m = next(m for m in mon.info["meshes"] if m["name"] == o.name)
        o.data.transform(Matrix.Scale(mon.info["scale"], 4) @ o.matrix_world)
        for c in [*o.users_collection]:
            c.objects.unlink(o)
        col.objects.link(o)
        o.matrix_world, o.parent = Matrix(), arm
        o.vertex_groups.new(name=m["group"]).add(range(len(o.data.vertices)), 1.0, "REPLACE")
        o.modifiers.new("Rig", "ARMATURE").object = arm
        co = np.empty(len(o.data.vertices) * 3)
        o.data.vertices.foreach_get("co", co)
        verts.setdefault(m["group"], []).append(co.reshape(-1, 3))
        img = next((n.image for n in o.data.materials[0].node_tree.nodes if n.type == "TEX_IMAGE"), None)
        o.data.materials.clear()
        if img:
            atlas = atlas or mk.textured("Toon_" + mon.id, img)
            o.data.materials.append(atlas)
            o.modifiers.new("Weld", "WELD").merge_threshold = 0.01
            mk.outline(o, 0.03)
        else:
            o.data.materials.append(mk.glow(m["color"], 1.7))
    arm.location = mon.at
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
    return arm, col, {b: np.concatenate(v) for b, v in verts.items()}


def curves(action, id_type, slot_name, tracks):
    """Une clé linéaire par image."""
    slot = action.slots.new(id_type=id_type, name=slot_name)
    layer = action.layers[0] if action.layers else action.layers.new("Base")
    strip = layer.strips[0] if layer.strips else layer.strips.new(type="KEYFRAME")
    bag = strip.channelbag(slot, ensure=True)
    for (path, index), values in tracks.items():
        fc = bag.fcurves.new(path, index=index)
        fc.keyframe_points.add(len(values))
        fc.keyframe_points.foreach_set("co", np.column_stack([np.arange(1, len(values) + 1), values]).ravel())
        fc.keyframe_points.foreach_set("interpolation", [1] * len(values))
        fc.update()


def split(tracks):
    return {(p, i): np.asarray(a, float)[:, i] for p, a in tracks.items() for i in range(np.asarray(a).shape[1])}


def continuous(qs):
    out = []
    for q in qs:
        q = q.copy()
        if out and q.dot(out[-1]) < 0:
            q.negate()
        out.append(q)
    return out


def assign(idb, action, slot):
    ad = idb.animation_data or idb.animation_data_create()
    ad.action = action
    ad.action_slot = next(s for s in action.slots if s.name_display == slot)


for c in [D.collections["MONSTRE_SporeFox"], *D.collections["FX_Manga"].children]:
    c.hide_render = c.hide_viewport = True
D.objects["Cable"].hide_render = D.objects["Cable"].hide_viewport = True
bpy.ops.mesh.primitive_cylinder_add(radius=0.07, depth=1)
ROPE = bpy.context.object
ROPE.name, ROPE.rotation_mode = "Cable_Creature", "QUATERNION"
ROPE.data.materials.append(mk.glow("5ff5ff", 1.6))
CAM = D.objects["CAM_Capture"]
CAM.rotation_mode = "QUATERNION"
BASE = {n: [sv.frame(x, FOX) for x in sv.expand(c[0])] for n, c in CLIPS.items()}  # joueur : le même pour tous
BUILT = {i: build(cr.CREATURES[i]) for i in ONLY}

print("monstre / clip            plus bas (corps | reste)  haut  câble      rotation max/img   boucle  visage à l'écran")
for i in ONLY:
    mon, (arm, col, verts) = cr.CREATURES[i], BUILT[i]
    for name, (clip, *_) in CLIPS.items():
        F = cr.frames(mon, name, BASE[name])
        a, g = D.actions.new(cr.action(mon, name)), D.actions.new(f"Gear_{name}_{i}")
        for act in (a, g):
            act.use_fake_user, act.use_cyclic, act.use_frame_range, act.frame_start, act.frame_end = True, clip["loop"], True, 1, len(F)
        tracks, low, rest_low, top, fast = {}, 99, 99, 0, (0, "", 0)
        for b, p in mon.pivots.items():
            rest = arm.data.bones[b].matrix_local
            poses = []
            for f in F:
                o, R = f["monster"][b]
                M = (R @ rest.to_3x3()).to_4x4()
                M.translation = o
                poses.append(rest.inverted() @ M)
                z = (verts[b] - np.array(p)) @ np.array(R)[2] + o.z
                top = max(top, z.max())
                if b in mon.solid:
                    low = min(low, z.min())
                elif b not in mon.ground + mon.around:
                    rest_low = min(rest_low, z.min())
            qs = continuous([m.to_quaternion() for m in poses])
            for k, (q0, q1) in enumerate(zip(qs, qs[1:])):
                fast = max(fast, (math.degrees(q0.rotation_difference(q1).angle), b, k))
            tracks[f'pose.bones["{b}"].rotation_quaternion'] = qs
            tracks[f'pose.bones["{b}"].location'] = [m.translation[:] for m in poses]
        curves(a, "OBJECT", "Monster", split(tracks))
        curves(g, "OBJECT", "Grapple_Hook", split({"location": [f["hook"][0][:] for f in F], "rotation_quaternion": continuous([f["hook"][1] for f in F]), "scale": [(f["hook"][2],) * 3 for f in F]}))
        ropes = [(f["start"], f["end"]) for f in F]
        curves(g, "OBJECT", "Cable", split({"location": [((s + e) / 2)[:] for s, e in ropes], "rotation_quaternion": continuous([(e - s).to_track_quat("Z", "Y") for s, e in ropes]),
                                            "scale": [(1, 1, max(0.01, (e - s).length)) for s, e in ropes]}))
        curves(g, "OBJECT", "Camera", split({"location": [f["camera"][0][:] for f in F], "rotation_quaternion": continuous([f["camera"][1].to_quaternion() for f in F])}))
        CAM.data.sensor_fit = "VERTICAL"
        half = CAM.data.sensor_height / 2
        curves(g, "CAMERA", "Objectif", {("lens", 0): np.array([half / math.tan(math.radians(f["fov"]) / 2) for f in F])})
        end = max((F[0]["monster"][b][0] - F[-1]["monster"][b][0]).length for b in mon.bones) if clip["loop"] else 0
        L = [(f["end"] - f["start"]).length for f in F if f["fly"] > 0.9]
        ys = []
        for f in F[21 if name == "Launch" else 0 :]:
            o, R = f["monster"]["Head"]
            v = f["camera"][1].transposed() @ (mon.at + o + R @ (mon.face - mon.pivots["Head"]) - f["camera"][0])
            t = math.tan(math.radians(f["fov"]) / 2)
            ys.append((v.x / -v.z / t / 1.78, v.y / -v.z / t))
        ys = np.array(ys)
        print(f"{i[:8]} {name:<10} {low:6.1f} | {rest_low:6.1f}  {top:5.1f}  {min(L):.0f}-{max(L):.0f}   {fast[0]:.0f}° {fast[1]}@{fast[2]}   {end:.3f}   x {ys[:, 0].min():.2f}..{ys[:, 0].max():.2f}  y {ys[:, 1].min():.2f}..{ys[:, 1].max():.2f}")


def use(i, name):
    clip, pn, _ = CLIPS[name]
    g = D.actions[f"Gear_{name}_{i}"]
    assign(D.objects["RIG_Player_R15"], D.actions[pn], "Player")
    for k, (arm, col, _) in BUILT.items():
        col.hide_render = col.hide_viewport = k != i
    assign(BUILT[i][0], D.actions[cr.action(cr.CREATURES[i], name)], "Monster")
    assign(D.objects["Grapple_Body"], D.actions["Gear_" + name], "Grapple_Body")
    assign(D.objects["Grapple_Hook"], g, "Grapple_Hook")
    assign(ROPE, g, "Cable")
    assign(CAM, g, "Camera")
    assign(CAM.data, g, "Objectif")
    scene.camera, scene.frame_start, scene.frame_end = CAM, 1, clip["length"] + 1


def sheet(i, name, cols=3, rows=3, cell=(480, 270)):
    use(i, name)
    r, n = scene.render, CLIPS[name][0]["length"]
    r.resolution_x, r.resolution_y, r.resolution_percentage = *cell, 100
    scene.eevee.taa_render_samples = 4
    r.image_settings.file_format = "PNG"
    S = np.zeros((rows * cell[1], cols * cell[0], 4), np.float32)
    first = 22 if name == "Launch" else 0
    for k in range(cols * rows):
        scene.frame_set(1 + round(first + k * (n - first) / (cols * rows)))
        r.filepath = os.path.join(OUT_IMG, "_creature.png")
        bpy.ops.render.render(write_still=True)
        im = D.images.load(r.filepath)
        y, x = rows - 1 - k // cols, k % cols
        S[y * cell[1] : (y + 1) * cell[1], x * cell[0] : (x + 1) * cell[0]] = np.array(im.pixels[:], np.float32).reshape(cell[1], cell[0], 4)
        D.images.remove(im)
    os.remove(r.filepath)
    im = D.images.new("s", cols * cell[0], rows * cell[1])
    im.pixels.foreach_set(S.ravel())
    im.filepath_raw, im.file_format = os.path.join(OUT_IMG, f"planche_{i}_{name}.png"), "PNG"
    im.save()


if "--save" in ARGS:
    use(ONLY[0], "Struggle")
    scene.frame_set(1)
    D.orphans_purge(do_recursive=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "capture_creatures.blend"), compress=True, copy=True)
    print("SAUVE")
if "--overview" in ARGS:  # une ligne par clip
    for i in ONLY:
        strip = []
        for n in ARGS[ARGS.index("--overview") + 1].split(","):
            sheet(i, n, 7, 1, (320, 180))
            path = os.path.join(OUT_IMG, f"planche_{i}_{n}.png")
            im = D.images.load(path)
            strip.append(np.array(im.pixels[:], np.float32).reshape(180, 7 * 320, 4))
            D.images.remove(im)
            os.remove(path)
        im = D.images.new("o", 7 * 320, 180 * len(strip))
        im.pixels.foreach_set(np.concatenate(strip[::-1]).ravel())
        im.filepath_raw, im.file_format = os.path.join(OUT_IMG, f"apercu_{i}.png"), "PNG"
        im.save()
if "--sheet" in ARGS:
    for i in ONLY:
        for n in ARGS[ARGS.index("--sheet") + 1].split(","):
            sheet(i, n)
