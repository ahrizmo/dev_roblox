"""Capture manga d'un volant (Rune-Owl) : monte l'oiseau dans la scène, écrit ses 8 animations, contrôle et rend les planches.

Lancer (racine du repo), après build_animation.py --save :
  & "...\\blender.exe" --background assets\\capture_anim\\capture_animations.blend \
      --python tools\\blender\\capture\\build_flyer.py -- [--save] [--sheet Flee,Power] [--out dossier]
"""

import math
import os
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import flyer as fl  # noqa: E402
import manga_kit as mk  # noqa: E402
import solver as sv  # noqa: E402
from clips import CLIPS  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
OUT = os.path.join(fl.ROOT, "assets", "capture_anim")
OUT_IMG = ARGS[ARGS.index("--out") + 1] if "--out" in ARGS else OUT
D, scene = bpy.data, bpy.context.scene
FOX = {b.name: b.head_local.copy() for b in D.objects["RIG_Monster_Quadruped"].data.bones if b.name != "Root"}


def build():
    """Maillages exacts du jeu, un os par articulation."""
    col = mk.ensure("MONSTRE_RuneOwl")
    before = set(D.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(fl.MESH, "RuneOwl.glb"))
    objs = [o for o in D.objects if o not in before]
    data = D.armatures.new("RIG_Monster_Flyer")
    arm = D.objects.new("RIG_Monster_Flyer", data)
    col.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for g, p in fl.PIVOTS.items():
        b = data.edit_bones.new(g)
        b.head, b.tail = p, p + Vector((0, 0, 0.9))
    bpy.ops.object.mode_set(mode="OBJECT")
    atlas = None
    for o in objs:
        if o.type != "MESH":
            D.objects.remove(o)
            continue
        m = next(m for m in fl.INFO["meshes"] if m["name"] == o.name)
        o.data.transform(Matrix.Scale(fl.SCALE, 4) @ o.matrix_world)
        for c in [*o.users_collection]:
            c.objects.unlink(o)
        col.objects.link(o)
        o.matrix_world, o.parent = Matrix(), arm
        o.vertex_groups.new(name=fl.ALIAS.get(m["group"], m["group"])).add(range(len(o.data.vertices)), 1.0, "REPLACE")
        o.modifiers.new("Rig", "ARMATURE").object = arm
        img = next((n.image for n in o.data.materials[0].node_tree.nodes if n.type == "TEX_IMAGE"), None)
        o.data.materials.clear()
        if img:
            atlas = atlas or mk.textured("Toon_RuneOwl", img)
            o.data.materials.append(atlas)
            o.modifiers.new("Weld", "WELD").merge_threshold = 0.004
            mk.outline(o, 0.03)
        else:
            o.data.materials.append(mk.glow(m["color"], 1.7))
    arm.location = sv.MONSTER_AT
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
    return arm, col


def curves(action, target, slot_name, tracks):
    """Une clé linéaire par image."""
    slot = action.slots.new(id_type="OBJECT", name=slot_name)
    layer = action.layers[0] if action.layers else action.layers.new("Base")
    strip = layer.strips[0] if layer.strips else layer.strips.new(type="KEYFRAME")
    bag = strip.channelbag(slot, ensure=True)
    for path, arr in tracks.items():
        arr = np.asarray(arr, float)
        for i in range(arr.shape[1]):
            fc = bag.fcurves.new(path, index=i)
            fc.keyframe_points.add(len(arr))
            fc.keyframe_points.foreach_set("co", np.column_stack([np.arange(1, len(arr) + 1), arr[:, i]]).ravel())
            fc.keyframe_points.foreach_set("interpolation", [1] * len(arr))
            fc.update()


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


OWL, COL = build()
D.collections["MONSTRE_SporeFox"].hide_render = D.collections["MONSTRE_SporeFox"].hide_viewport = True
for c in D.collections["FX_Manga"].children:
    c.hide_render = c.hide_viewport = True
VERTS = {}
for m in COL.objects:
    if m.type == "MESH":
        co = np.empty(len(m.data.vertices) * 3)
        m.data.vertices.foreach_get("co", co)
        VERTS.setdefault(m.vertex_groups[0].name, []).append(co.reshape(-1, 3))
VERTS = {b: np.concatenate(v) for b, v in VERTS.items()}

print("clip        img  point le plus bas (corps+serres | ailes+queue)  haut max  câble  rotation max/img  boucle")
for name, (clip, pn, _) in CLIPS.items():
    F = fl.frames(name, [sv.frame(x, FOX) for x in sv.expand(clip)])
    a, g = D.actions.new(fl.ACTION[name]), D.actions.new("Gear_" + name + "_Flyer")
    for act in (a, g):
        act.use_fake_user, act.use_cyclic, act.use_frame_range, act.frame_start, act.frame_end = True, clip["loop"], True, 1, len(F)
    tracks, low, wing_low, top, fast = {}, 9, 9, 0, (0, "", 0)
    for b, p in fl.PIVOTS.items():
        rest = OWL.data.bones[b].matrix_local
        poses = []
        for f in F:
            o, R = f["monster"][b]
            M = (R @ rest.to_3x3()).to_4x4()
            M.translation = o
            poses.append(rest.inverted() @ M)
            z = (VERTS[b] - np.array(p)) @ np.array(R)[2] + o.z
            top = max(top, z.max())
            if b in ("Torso", "Head", "Legs"):
                low = min(low, z.min())
            else:
                wing_low = min(wing_low, z.min())
        qs = continuous([m.to_quaternion() for m in poses])
        for i, (q0, q1) in enumerate(zip(qs, qs[1:])):
            fast = max(fast, (math.degrees(q0.rotation_difference(q1).angle), b, i))
        tracks[f'pose.bones["{b}"].rotation_quaternion'] = qs
        tracks[f'pose.bones["{b}"].location'] = [m.translation[:] for m in poses]
    curves(a, OWL, "Monster", tracks)
    curves(g, D.objects["Grapple_Hook"], "Grapple_Hook", {
        "location": [f["hook"][0][:] for f in F], "rotation_quaternion": continuous([f["hook"][1] for f in F]), "scale": [(f["hook"][2],) * 3 for f in F]})
    end = max((F[0]["monster"][b][0] - F[-1]["monster"][b][0]).length for b in fl.BONES) if clip["loop"] else 0
    L = [(f["end"] - f["start"]).length for f in F if f["fly"] > 0.9]
    print(f"{name:<10} {len(F):>4}  {low:6.2f} | {wing_low:6.2f}   {top:5.1f}   {min(L):.1f}-{max(L):.1f}   {fast[0]:.0f}° {fast[1]}@{fast[2]}   {end:.4f}")


def use(name):
    clip, pn, _ = CLIPS[name]
    assign(D.objects["RIG_Player_R15"], D.actions[pn], "Player")
    assign(OWL, D.actions[fl.ACTION[name]], "Monster")
    base = D.actions["Gear_" + name]
    assign(D.objects["Grapple_Body"], base, "Grapple_Body")
    assign(D.objects["Cable"], base, "Cable")
    assign(D.objects["Cable"].data.shape_keys, base, "Cable_Formes")
    assign(D.objects["Grapple_Hook"], D.actions["Gear_" + name + "_Flyer"], "Grapple_Hook")
    cam = D.objects["CAM_Capture"]
    assign(cam, D.actions["Camera_" + name], "Camera")
    assign(cam.data, D.actions["Camera_" + name], "Objectif")
    scene.camera, scene.frame_start, scene.frame_end = cam, 1, clip["length"] + 1


def sheet(name, cols=4, rows=3, cell=(480, 270)):
    use(name)
    r, n = scene.render, CLIPS[name][0]["length"]
    r.resolution_x, r.resolution_y, r.resolution_percentage = *cell, 100
    scene.eevee.taa_render_samples = 8
    r.image_settings.file_format = "PNG"
    S = np.zeros((rows * cell[1], cols * cell[0], 4), np.float32)
    first = 20 if name == "Launch" else 0
    for i in range(cols * rows):
        scene.frame_set(1 + round(first + i * (n - first) / (cols * rows)))
        r.filepath = os.path.join(OUT_IMG, "_owl.png")
        bpy.ops.render.render(write_still=True)
        im = D.images.load(r.filepath)
        y, x = rows - 1 - i // cols, i % cols
        S[y * cell[1] : (y + 1) * cell[1], x * cell[0] : (x + 1) * cell[0]] = np.array(im.pixels[:], np.float32).reshape(cell[1], cell[0], 4)
        D.images.remove(im)
    os.remove(r.filepath)
    im = D.images.new("s", cols * cell[0], rows * cell[1])
    im.pixels.foreach_set(S.ravel())
    im.filepath_raw, im.file_format = os.path.join(OUT_IMG, f"planche_owl_{name}.png"), "PNG"
    im.save()


if "--save" in ARGS:
    use("Pull_2")
    scene.frame_set(1)
    D.orphans_purge(do_recursive=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "capture_flyer.blend"), compress=True, copy=True)
    print("SAUVE")
if "--sheet" in ARGS:
    for n in ARGS[ARGS.index("--sheet") + 1].split(","):
        sheet(n)
