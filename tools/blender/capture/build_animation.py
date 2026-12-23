"""Capture manga, étapes 3 et 4 : effets et animations synchronisées joueur / monstre / grappin / câble / caméra.

Lancer (racine du repo), après build_prototype.py --save :
  & "...\\blender.exe" --background assets\\capture_anim\\capture_prototype.blend \
      --python tools\\blender\\capture\\build_animation.py -- [--save] [--sheet Flee,Power] [--demo 0/3] [--out dossier]
--sheet : planche de 12 images par clip ; --demo début:fin : vidéo de la démonstration (« : » = entière) ;
--side : vue de profil. Un seul rendu à la fois : plusieurs saturent la carte graphique ; sans option : contrôles.
"""

import math
import os
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import effects  # noqa: E402
import manga_kit as mk  # noqa: E402
import player_rig as pr  # noqa: E402
import solver as sv  # noqa: E402
from build_camera import camera  # noqa: E402
from clips import CLIPS, DEMO, FPS, FX  # noqa: E402
from mathutils import Matrix, Quaternion, Vector  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
OUT = os.path.join(ROOT, "assets", "capture_anim")
ARGS = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []


def arg(name, default=None):
    return ARGS[ARGS.index(name) + 1] if name in ARGS else default


OUT_IMG = arg("--out", OUT)
scene = bpy.context.scene
D = bpy.data
PLAYER, MONSTER, BODY, HOOK = (D.objects[n] for n in ("RIG_Player_R15", "RIG_Monster_Quadruped", "Grapple_Body", "Grapple_Hook"))

# =================================================================== NETTOYAGE DU PROTOTYPE
for c in [*D.collections["FX_Manga"].children]:
    for o in [*c.objects]:
        D.objects.remove(o, do_unlink=True)
    D.collections.remove(c)
for n in ("Cable_Depart", "Cable_Traction"):
    D.objects.remove(D.objects[n], do_unlink=True)
for o in D.objects:
    o.animation_data_clear()
for a in [*D.actions]:
    D.actions.remove(a)
scene.timeline_markers.clear()
MONSTER.location, MONSTER.rotation_euler = sv.MONSTER_AT, (0, 0, 0)
PIVOTS = {b.name: b.head_local.copy() for b in MONSTER.data.bones if b.name != "Root"}


# =================================================================== CÂBLE ANIMABLE
def cable():
    """Câble tressé d'un stud, étiré entre les deux points d'attache ; clés de forme Sag (creux) et Wave (vibration)."""
    n, L = 80, 7.0
    b = mk.Builder()
    for k, mat in enumerate((mk.flat("e9f7d2"), mk.flat("6cc04a"))):
        w = [i / n * math.tau * L * 0.55 + k * math.pi for i in range(n + 1)]
        b.loft([((0.05 * math.cos(a), i / n * L, 0.05 * math.sin(a)), 0.062, 0.062) for i, a in enumerate(w)], mat, "x", seg=6, up=(0, 0, 1))
    b.v = [(x, y / L, z) for x, y, z in b.v]
    ob = b.build("Cable", D.collections["GRAPPIN_CABLE"])
    mk.outline(ob, 0.03)
    ob.shape_key_add(name="Basis")
    for name in ("Sag", "Wave"):
        sk = ob.shape_key_add(name=name)
        sk.slider_min, sk.slider_max = -2, 2
        for i, v in enumerate(ob.data.vertices):
            t = min(1, max(0, v.co.y))
            e = 4 * t * (1 - t)
            if name == "Sag":
                sk.data[i].co = v.co - Vector((0, 0, e))
            else:
                sk.data[i].co = v.co + Vector((math.sin(t * 26), 0, 0.6 * math.cos(t * 21))) * e
    c = ob.constraints.new("COPY_LOCATION")
    c.target = D.objects["ATTACH_CableStart"]
    c = ob.constraints.new("STRETCH_TO")
    c.target, c.rest_length, c.volume, c.keep_axis = D.objects["ATTACH_CableEnd"], 1.0, "NO_VOLUME", "SWING_Y"
    ob.data.shape_keys.name = "Cable_Formes"
    return ob


CABLE = cable()
KEYS = CABLE.data.shape_keys

CAM = D.objects["CAM_Combat"].copy()
CAM.data = CAM.data.copy()
CAM.name = CAM.data.name = "CAM_Capture"
CAM.rotation_mode = "QUATERNION"
D.collections["CAMERA_LUMIERE"].objects.link(CAM)
for a in (PLAYER, MONSTER):
    for pb in a.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.matrix_basis = Matrix()


# =================================================================== ÉCRITURE DES ACTIONS
def write(action, target, id_type, slot_name, tracks):
    """tracks : chemin -> tableau (images, composantes) ; une clé linéaire par image (déjà lissée)."""
    slot = action.slots.new(id_type=id_type, name=slot_name)
    layer = action.layers[0] if action.layers else action.layers.new("Base")
    strip = layer.strips[0] if layer.strips else layer.strips.new(type="KEYFRAME")
    bag = strip.channelbag(slot, ensure=True)
    for path, (arr, stepped) in tracks.items():
        arr = np.asarray(arr, float).reshape(len(arr), -1)
        for i in range(arr.shape[1]):
            fc = bag.fcurves.new(path, index=i)
            fc.keyframe_points.add(len(arr))
            co = np.empty(len(arr) * 2)
            co[0::2], co[1::2] = np.arange(1, len(arr) + 1), arr[:, i]
            fc.keyframe_points.foreach_set("co", co)
            fc.keyframe_points.foreach_set("interpolation", [0 if stepped else 1] * len(arr))
            fc.update()
    return slot


def assign(idb, action, slot):
    ad = idb.animation_data or idb.animation_data_create()
    ad.action = action
    ad.action_slot = slot


def continuous(qs):
    out = [qs[0].copy()]
    for q in qs[1:]:
        q = q.copy()
        if q.dot(out[-1]) < 0:
            q.negate()
        out.append(q)
    return out


def mat4(p, R):
    M = R.to_4x4()
    M.translation = p
    return M


def rest(arm, n):
    return arm.data.bones[n].matrix_local


def scarf(F, X, loop):
    """Écharpe de démonstration : ondule et traîne derrière le buste."""
    n = len(F) - 1
    P = np.array([f["player"][0]["Head"] for f in F])
    Q = {k: [] for k in pr.DEMO}
    for i in range(n + 1):
        for j, name in enumerate(pr.DEMO):
            k = (i - 3 - 2 * j)
            k = k % n if loop else max(k, 0)
            v = np.clip((P[i % n if loop else i] - P[k]) * 38, -34, 34)
            cyc = max(1, round(n / FPS * 1.3))
            s = math.sin(math.tau * cyc * i / n - j * 1.1) * (5 + 4 * j)
            Q[name].append(Quaternion((1, 0, 0), math.radians(s * 0.7 - v[2] * 0.6)) @ Quaternion((0, 0, 1), math.radians(s * 0.5 + v[1] * 0.7)))
    return Q


def bake(X, names, loop):
    """Résout toutes les images et crée les quatre actions du clip. Renvoie (actions, images résolues)."""
    F = [sv.frame(x, PIVOTS) for x in X]
    pa, ma, ga, ca = (D.actions.new(n) for n in names)
    for a in (pa, ma, ga, ca):
        a.use_fake_user = True
        a.use_cyclic = loop
        a.use_frame_range = True
        a.frame_start, a.frame_end = 1, len(X)
    tracks = {}
    I4 = Matrix()
    for n, (par, *_) in pr.J.items():
        Bs = []
        for f in F:
            pos, R = f["player"]
            M = mat4(pos[n], R[n] @ rest(PLAYER, n).to_3x3())
            if par:
                Bs.append(sv.basis(rest(PLAYER, n), rest(PLAYER, par), M, mat4(pos[par], R[par] @ rest(PLAYER, par).to_3x3())))
            else:
                Bs.append(sv.basis(rest(PLAYER, n), I4, M, I4))
        tracks[f'pose.bones["{n}"].rotation_quaternion'] = (continuous([b.to_quaternion() for b in Bs]), False)
        if not par:
            tracks[f'pose.bones["{n}"].location'] = ([b.translation[:] for b in Bs], False)
        else:
            off = max(b.translation.length for b in Bs)
            assert off < 1e-3, f"{n} se décolle de son articulation ({off:.4f})"
    for n, q in scarf(F, X, loop).items():
        tracks[f'pose.bones["{n}"].rotation_quaternion'] = (continuous(q), False)
    assign(PLAYER, pa, write(pa, PLAYER, "OBJECT", "Player", tracks))
    tracks = {}
    for n in PIVOTS:
        Bs = [sv.basis(rest(MONSTER, n), I4, mat4(f["monster"][n][0], f["monster"][n][1] @ rest(MONSTER, n).to_3x3()), I4) for f in F]
        tracks[f'pose.bones["{n}"].rotation_quaternion'] = (continuous([b.to_quaternion() for b in Bs]), False)
        tracks[f'pose.bones["{n}"].location'] = ([b.translation[:] for b in Bs], False)
    assign(MONSTER, ma, write(ma, MONSTER, "OBJECT", "Monster", tracks))
    assign(BODY, ga, write(ga, BODY, "OBJECT", "Grapple_Body", {
        "location": ([f["body"][0][:] for f in F], False), "rotation_quaternion": (continuous([f["body"][1] for f in F]), False)}))
    assign(HOOK, ga, write(ga, HOOK, "OBJECT", "Grapple_Hook", {
        "location": ([f["hook"][0][:] for f in F], False), "rotation_quaternion": (continuous([f["hook"][1] for f in F]), False),
        "scale": ([(f["hook"][2],) * 3 for f in F], False)}))
    hide = [float(f["fly"] < 0.10) for f in F]
    assign(CABLE, ga, write(ga, CABLE, "OBJECT", "Cable", {"hide_render": (hide, True), "hide_viewport": (hide, True)}))
    assign(KEYS, ga, write(ga, KEYS, "KEY", "Cable_Formes", {
        'key_blocks["Sag"].value': ([f["sag"] for f in F], False), 'key_blocks["Wave"].value': ([f["wave"] for f in F], False)}))
    views = [camera(f) for f in F]
    loc, rot = [p for p, _ in views], [R.to_quaternion() for _, R in views]
    assign(CAM, ca, write(ca, CAM, "OBJECT", "Camera", {"location": ([p[:] for p in loc], False), "rotation_quaternion": (continuous(rot), False)}))
    assign(CAM.data, ca, write(ca, CAM.data, "CAMERA", "Objectif", {"lens": ([12 / math.tan(math.radians(f["fov"]) / 2) for f in F], False)}))
    return (pa, ma, ga, ca), F


CAM.data.sensor_height = 24

# =================================================================== CLIPS, CONTRÔLES
SOLVED, ACTIONS, XS = {}, {}, {}
bad = 0
print(f"{'clip':<10} img  main  pied  jointure  boucle  vit.max(°/img joueur, monstre)")


def fastest(F, get):
    """Rotation la plus rapide : degrés par image, os, image."""
    best = (0, "", 0)
    for i, (a, b) in enumerate(zip(map(get, F), map(get, F[1:]))):
        for n in a:
            t = math.degrees(a[n].to_quaternion().rotation_difference(b[n].to_quaternion()).angle)
            best = max(best, (min(t, 360 - t), n, i))
    return "%.0f %s@%d" % best


def speeds(F):
    return fastest(F, lambda f: f["player"][1]) + " | " + fastest(F, lambda f: {k: v[1] for k, v in f["monster"].items()})


for name, (clip, pn, mn) in CLIPS.items():
    XS[name] = X = sv.expand(clip)
    acts, F = bake(X, (pn, mn, "Gear_" + name, "Camera_" + name), clip["loop"])
    ACTIONS[name], SOLVED[name] = acts, F
    end = max((F[0]["player"][0][n] - F[-1]["player"][0][n]).length for n in pr.J) if clip["loop"] else 0
    g, fg, s = (max(f[k] for f in F) for k in ("gap", "fgap", "seam"))
    bad += g > 0.05 or fg > 0.05 or s > 0.40 or end > 1e-4
    w = max(range(len(F)), key=lambda i: F[i]["seam"])
    print(f"{name:<10} {len(F):>3}  {g:.3f} {fg:.3f} {s:.2f}@{w:<3}  {end:.4f}  {speeds(F)}")
print("CONTROLE", "ECHEC" if bad else "OK")


# =================================================================== DÉMONSTRATION : une capture complète
def demo():
    seq, marks = None, []
    for name in DEMO:
        X = XS[name]
        if name in ("Pull_1", "Pull_2", "Pull_3"):
            X = np.concatenate([X[:-1], X])
        k = 0 if seq is None else (16 if name == "Exhausted" else 6)
        marks.append((name, 1 if seq is None else len(seq) - k + 1))
        if seq is None:
            seq = X
            continue
        t = np.linspace(0, 1, k)[:, None]
        t = t * t * (3 - 2 * t)
        seq = np.concatenate([seq[:-k], seq[-k:] * (1 - t) + X[:k] * t, X[k:]])
    return seq, marks


DX, MARKS = demo()
D_ACTS, DF = bake(DX, ("DEMO_Player", "DEMO_Monster", "DEMO_Gear", "DEMO_Camera"), False)
for n, f in MARKS:
    scene.timeline_markers.new(n, frame=f)
scene.frame_start, scene.frame_end, scene.render.fps = 1, len(DX), FPS
scene.camera = CAM
print("DEMO images", len(DX), MARKS)
print("DEMO écarts mains %.3f pieds %.3f étirement %.2f vitesses %s" % (*(max(f[k] for f in DF) for k in ("gap", "fgap", "seam")), speeds(DF)))


# =================================================================== EFFETS
def lens(F):
    """Position / orientation et champ de la caméra à chaque image, comme dans bake()."""
    return [(mat4(*camera(f)), f["fov"]) for f in F]


FX_COL = {}
ONLY = arg("--sheet", "").split(",") if "--save" not in ARGS else [*CLIPS]


def make_fx(name, F, events, n0, loop):
    c = mk.ensure("FX_" + name, D.collections["FX_Manga"])
    n = effects.objects(name, effects.draw(F, lens(F), events, n0, loop), c, loop, "--save" in ARGS)
    c.hide_render = c.hide_viewport = True
    FX_COL[name] = c
    print("EFFETS", name, n, "dessins")


if "--nofx" not in ARGS:
    for name in CLIPS:
        if name in ONLY:
            clip = CLIPS[name][0]
            make_fx(name, SOLVED[name], [(*e, i) for i, e in enumerate(FX[name])], clip["length"], clip["loop"])
    if "--save" in ARGS or arg("--demo"):
        ev = []
        for name, start in MARKS:
            for c in range(2 if name.startswith("Pull") else 1):
                o = start - 1 + c * CLIPS[name][0]["length"]
                ev += [(k, a + o, b if b is None else b + o, w, f, i + 50 * c + start) for i, (k, a, b, w, f) in enumerate(FX[name])]
        make_fx("DEMO", DF, ev, len(DX), False)


def use(acts, name=None):
    """Branche les actions d'un clip sur la scène et n'affiche que ses effets."""
    for k, col in FX_COL.items():
        col.hide_render = col.hide_viewport = k != name
    p, m, g, c = acts
    by = {s.name_display: s for s in g.slots}
    assign(PLAYER, p, p.slots[0])
    assign(MONSTER, m, m.slots[0])
    for idb, n in ((BODY, "Grapple_Body"), (HOOK, "Grapple_Hook"), (CABLE, "Cable"), (KEYS, "Cable_Formes")):
        assign(idb, g, by[n])
    by = {s.name_display: s for s in c.slots}
    assign(CAM, c, by["Camera"])
    assign(CAM.data, c, by["Objectif"])


def probe(acts, F, frames):
    """Contrôle dans la scène évaluée : bouts du câble sur les attaches, rien sous le sol."""
    use(acts)
    worst, low = 0, 9
    for f in frames:
        scene.frame_set(f)
        dg = bpy.context.evaluated_depsgraph_get()
        if F[f - 1]["fly"] > 0.1:
            M = CABLE.evaluated_get(dg).matrix_world
            a, b = (D.objects["ATTACH_" + n].evaluated_get(dg).matrix_world.translation for n in ("CableStart", "CableEnd"))
            worst = max(worst, (M @ Vector((0, 0, 0)) - a).length, (M @ Vector((0, 1, 0)) - b).length)
        for o in D.collections["MONSTRE_SporeFox"].objects:
            if o.type == "MESH":
                e = o.evaluated_get(dg)
                co = np.empty(len(e.data.vertices) * 3)
                e.data.vertices.foreach_get("co", co)
                low = min(low, (co.reshape(-1, 3) @ np.array(e.matrix_world)[2, :3] + e.matrix_world[2][3]).min())
    return worst, low


if "--check" in ARGS:
    for name in CLIPS:
        n = len(SOLVED[name])
        w, low = probe(ACTIONS[name], SOLVED[name], range(1, n + 1, 6))
        print(f"SCENE {name:<10} câble {w:.4f}  point le plus bas du monstre {low:.2f}")


# =================================================================== RENDUS
def render(path, size, samples=16):
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.render.resolution_percentage = 100
    scene.eevee.taa_render_samples = samples
    scene.render.image_settings.file_format = "JPEG"
    scene.render.image_settings.quality = 92
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def sheet(name, cols=4, rows=3, cell=(480, 270)):
    use(ACTIONS[name], name)
    n = len(SOLVED[name])
    S = np.zeros((rows * cell[1], cols * cell[0], 4), np.float32)
    for i in range(cols * rows):
        fr = arg("--frames")
        scene.frame_set(int(fr.split(",")[i]) if fr else 1 + round(i * (n - 1) / (cols * rows - (0 if CLIPS[name][0]["loop"] else 1))))
        p = os.path.join(OUT_IMG, f"_{name}_{i}.jpg")
        render(p, cell, 8)
        im = D.images.load(p)
        a = np.array(im.pixels[:], np.float32).reshape(cell[1], cell[0], 4)
        D.images.remove(im)
        os.remove(p)
        r, c = rows - 1 - i // cols, i % cols
        S[r * cell[1] : (r + 1) * cell[1], c * cell[0] : (c + 1) * cell[0]] = a
    im = D.images.new("s", cols * cell[0], rows * cell[1])
    im.pixels.foreach_set(S.ravel())
    im.filepath_raw = os.path.join(OUT_IMG, f"planche_{name}.png")
    im.file_format = "PNG"
    im.save()


PLAY = '''# Choisir un clip puis lancer ce script (Alt+P) : Launch, Pull_1, Pull_2, Pull_3, Flee, Struggle, Power, Exhausted, DEMO
CLIP = "DEMO"

import bpy
TABLE = %r
D, s = bpy.data, bpy.context.scene
p, m, g, c = (D.actions[n] for n in TABLE[CLIP])
def put(i, a, n):
    ad = i.animation_data or i.animation_data_create()
    ad.action = a
    ad.action_slot = next(x for x in a.slots if x.name_display == n)
put(D.objects["RIG_Player_R15"], p, "Player")
put(D.objects["RIG_Monster_Quadruped"], m, "Monster")
put(D.objects["Grapple_Body"], g, "Grapple_Body")
put(D.objects["Grapple_Hook"], g, "Grapple_Hook")
put(D.objects["Cable"], g, "Cable")
put(D.objects["Cable"].data.shape_keys, g, "Cable_Formes")
put(D.objects["CAM_Capture"], c, "Camera")
put(D.objects["CAM_Capture"].data, c, "Objectif")
for k in D.collections["FX_Manga"].children:
    k.hide_render = k.hide_viewport = k.name != "FX_" + CLIP
s.frame_start, s.frame_end = 1, int(p.frame_end)
s.frame_set(1)
'''

if "--save" in ARGS:
    use(D_ACTS, "DEMO")
    scene.frame_set(1)
    t = D.texts.new("CHOISIR_UN_CLIP.py")
    t.write(PLAY % {**{k: [a.name for a in v] for k, v in ACTIONS.items()}, "DEMO": [a.name for a in D_ACTS]})
    D.orphans_purge(do_recursive=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "capture_animations.blend"), compress=True, copy=True)
    print("SAUVE")
if "--side" in ARGS:  # caméra de contrôle, de profil (jamais utilisée en jeu)
    c = D.objects.new("CTRL", D.cameras.new("CTRL"))
    scene.collection.objects.link(c)
    c.location, c.data.lens = (17, 4.2, 3.4), 38
    c.rotation_euler = (Vector((0, 5.6, 1.9)) - c.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = c
for n in filter(None, arg("--sheet", "").split(",")):
    sheet(n)
if arg("--demo"):  # vidéo MP4 de la capture complète
    a, b = (int(v) if v else None for v in arg("--demo").split(":"))
    use(D_ACTS, "DEMO")
    r = scene.render
    r.resolution_x, r.resolution_y, r.resolution_percentage = 960, 540, 100
    scene.eevee.taa_render_samples = 10
    r.image_settings.media_type = "VIDEO"
    r.image_settings.file_format = "FFMPEG"
    r.ffmpeg.format, r.ffmpeg.codec, r.ffmpeg.constant_rate_factor = "MPEG4", "H264", "HIGH"
    r.ffmpeg.gopsize, r.use_file_extension = 15, False
    r.filepath = os.path.join(OUT_IMG, "capture_demo.mp4")
    scene.frame_start, scene.frame_end = a or 1, b or len(DX)
    bpy.ops.render.render(animation=True)
