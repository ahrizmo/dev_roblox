"""Capture manga, étape 2 : prototype visuel (deux postures fixes, pas encore d'animation).

Lancer (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\capture\\build_prototype.py -- [--shots ready,power,plan,hero,r15] [--scale 100] [--save]
Image 1 = posture de départ, image 20 = traction puissante. Repère : joueur à l'origine, regarde +Y vers le monstre.
"""

import json
import math
import os
import random
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import decor  # noqa: E402
import manga_kit as mk  # noqa: E402
import player_rig as pr  # noqa: E402
from decor import srgb  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
OUT = os.path.join(ROOT, "assets", "capture_anim")
ARGS = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []


def arg(name, default):
    return ARGS[ARGS.index(name) + 1] if name in ARGS else default


SHOTS = arg("--shots", "ready,power,plan,hero,r15").split(",")
SCALE = int(arg("--scale", "100"))
OUT_IMG = arg("--out", OUT)

# Emplacement réel : Île de l'Arbre-mère, face à la porte lumineuse du tronc
SPOT, DIRECTION = (969, 36.2, 368), (1.0, -0.05)
DIST = 11.0  # écart joueur / monstre (studs)
FOX = 1.75  # échelle du jeu
FLIP = Matrix.Rotation(math.pi, 3, "Z")  # scène -> repère du modèle joueur (regarde -Y)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
C_DECOR, C_PLAYER, C_MONSTER, C_GEAR, C_FX, C_CAM = (
    mk.ensure(n) for n in ("DECOR_Foret", "JOUEUR", "MONSTRE_SporeFox", "GRAPPIN_CABLE", "FX_Manga", "CAMERA_LUMIERE")
)

# =================================================================== DÉCOR
HAZE = ("7fd0bd", 45, 330, 0.72)
FAST = "--nodecor" in ARGS  # vérification rapide des postures
decor.load(
    os.path.join(OUT, "source", "forest_parts.txt"), SPOT, DIRECTION, C_DECOR,
    [mk.vertex_color("Toon_Decor", HAZE), mk.vertex_glow("Glow_Decor")],
    view_range=30 if FAST else 420,
)


def grass():
    """Brins d'herbe (l'herbe animée du Terrain de Roblox) là où le sol est nu."""
    rnd = random.Random(5)
    dg = bpy.context.evaluated_depsgraph_get()
    V, F, C = [], [], []
    for _ in range(4200):
        y = rnd.uniform(-9, 60)
        x = rnd.uniform(-1, 1) * (16 + y * 0.7)
        hit, loc, *_ = scene.ray_cast(dg, Vector((x, y, 2.5)), Vector((0, 0, -1)), distance=4)
        if not hit or abs(loc.z) > 0.06:
            continue
        col = srgb(rnd.choice(("4f8a35", "6ba43c", "86bd45", "5c9838")))
        for _ in range(3):
            a, h, w = rnd.uniform(0, math.pi), rnd.uniform(0.18, 0.46), rnd.uniform(0.05, 0.09)
            q = Vector((x + rnd.uniform(-0.25, 0.25), y + rnd.uniform(-0.25, 0.25), 0))
            e = Vector((math.cos(a), math.sin(a), 0)) * w
            o = len(V)
            V += [q - e, q + e, q + Vector((rnd.uniform(-0.18, 0.18), rnd.uniform(-0.18, 0.18), h))]
            F.append((o, o + 1, o + 2))
            C += [(*col, 1)] * 3
    me = bpy.data.meshes.new("Herbe")
    me.from_pydata(V, [], F)
    at = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    at.data.foreach_set("color", [c for q in C for c in q])
    me.materials.append(mk.vertex_glow("Herbe_Aplat", 0.8))
    ob = bpy.data.objects.new("Herbe", me)
    ob.visible_shadow = False
    C_DECOR.objects.link(ob)


bpy.context.view_layer.update()
if not FAST:
    grass()

# =================================================================== JOUEUR
PLAYER = pr.armature(C_PLAYER)
PLAYER.rotation_euler.z = math.pi
HERO = pr.hero(PLAYER, C_PLAYER)
BLOCKS = pr.blocky(PLAYER, C_PLAYER)
BLOCKS.hide_render = True
BLOCKS.hide_set(True)


# =================================================================== MONSTRE
def monster():
    """Maillages exacts du jeu ; un os par articulation (Motor6D) de MonsterMeshBuilder, tous enfants de Root."""
    info = json.load(open(os.path.join(ROOT, "assets/monsters/spore_fox/mesh/SporeFox_mesh.json"), encoding="utf8"))
    pivots = {e["group"]: Vector((-e["pivot"][0], e["pivot"][2], e["pivot"][1])) for e in info["meshes"]}
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets/monsters/spore_fox/mesh/SporeFox.glb"))
    objs = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]
    data = bpy.data.armatures.new("RIG_Monster_Quadruped")
    arm = bpy.data.objects.new("RIG_Monster_Quadruped", data)
    C_MONSTER.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    r = data.edit_bones.new("Root")
    r.head, r.tail = (0, 0, 0), (0, 0.8, 0)
    for g, p in pivots.items():
        b = data.edit_bones.new(g)
        b.head, b.tail, b.parent = p, p + Vector((0, 0, -0.9 if g.startswith("Leg") else 0.9)), r
    bpy.ops.object.mode_set(mode="OBJECT")
    data.display_type = "STICK"
    arm.show_in_front = True
    atlas = None
    for o in objs:
        g = next(e["group"] for e in info["meshes"] if e["name"] == o.name)
        me = o.data
        me.transform(Matrix.Scale(FOX, 4) @ o.matrix_world)
        for c in list(o.users_collection):
            c.objects.unlink(o)
        C_MONSTER.objects.link(o)
        o.matrix_world = Matrix()
        o.parent = arm
        o.vertex_groups.new(name=g).add(range(len(me.vertices)), 1.0, "REPLACE")
        o.modifiers.new("Rig", "ARMATURE").object = arm
        mat = me.materials[0]
        img = next((n.image for n in mat.node_tree.nodes if n.type == "TEX_IMAGE"), None)
        me.materials.clear()
        if img:
            atlas = atlas or mk.textured("Toon_SporeFox", img)
            me.materials.append(atlas)
            # contour : soudure des sommets, puis coque inversée
            w = o.modifiers.new("Weld", "WELD")
            w.merge_threshold = 0.004
            mk.outline(o, 0.03)
        else:
            col = next(e["color"] for e in info["meshes"] if e["name"] == o.name)
            me.materials.append(mk.glow(col, 1.7))
    return arm, pivots


FOX_ARM, PIVOTS = monster()
HOOK_LOCAL = Vector((0.30, -1.62, 1.62))  # point d'accroche sur le collier de mousse (os Torso)


def pose_monster(at, yaw, root, parts):
    """root : (décalage, pitch, roll) du corps entier ; parts : os -> (pitch, roll, yaw, décalage)."""
    FOX_ARM.location = (*at, 0)
    FOX_ARM.rotation_euler.z = math.radians(yaw)
    RR = pr.euler(root[1], root[2], 0)
    piv0 = Vector((0, 0, 1.7))
    for n in ["Root", *PIVOTS]:
        rest = FOX_ARM.data.bones[n].matrix_local
        p = PIVOTS.get(n, Vector())
        pitch, roll, yw, off = parts.get(n, (0, 0, 0, (0, 0, 0)))
        leg = n.startswith("Leg")
        body = piv0 + RR @ (p - piv0) + Vector(root[0])
        # Les pattes restent d'aplomb : elles suivent la hanche mais pas l'inclinaison du corps
        M = ((pr.euler(pitch, roll, yw) if leg else RR @ pr.euler(pitch, roll, yw)) @ rest.to_3x3()).to_4x4()
        M.translation = body + Vector(off) if n != "Root" else Vector()
        FOX_ARM.pose.bones[n].rotation_mode = "QUATERNION"
        FOX_ARM.pose.bones[n].matrix = M
        bpy.context.view_layer.update()


def hook_world():
    pb = FOX_ARM.pose.bones["Torso"]
    return FOX_ARM.matrix_world @ pb.matrix @ FOX_ARM.data.bones["Torso"].matrix_local.inverted() @ HOOK_LOCAL


# =================================================================== GRAPPIN
def grapple():
    """Crochet de liane : le corps reste dans les mains, les griffes partent au bout du câble."""
    path = os.path.join(ROOT, "assets/grapples/v1/grapples.blend")
    with bpy.data.libraries.load(path) as (src, dst):
        dst.objects = [n for n in src.objects if n.startswith("Forest_") and not n.endswith("_Grp")]
    body, head = (bpy.data.objects.new(n, None) for n in ("Grapple_Body", "Grapple_Hook"))
    for e in (body, head):
        C_GEAR.objects.link(e)
        e.rotation_mode = "QUATERNION"
        e.empty_display_size = 0.4
    for o in dst.objects:
        claw = "Claw" in o.name
        C_GEAR.objects.link(o)
        name = o.data.materials[0].name
        o.modifiers.clear()
        o.data.materials.clear()
        hexc = {"Forest_Wood": "b07a3e", "Forest_Core": "2c3646", "Forest_Vine": "5fae3a", "Forest_VineDark": "3b7f33"}.get(name)
        o.data.materials.append(mk.flat(hexc) if hexc else mk.glow("6dffb8", 2.2))
        if hexc:
            mk.outline(o, 0.022)
        o.parent = head if claw else body
        o.matrix_parent_inverse = Matrix()
        o.location = (o.location.x, 0, 0.95) if claw else (0, 0, 0)
    b = mk.Builder()
    b.loft([((0, 0, 0.86), 0.30, 0.30), ((0, 0, 1.12), 0.26, 0.26), ((0, 0, 1.30), 0.10, 0.10)], mk.flat("2c3646"), "x", up=(0, 1, 0))
    b.loft([((0.13 * math.cos(a), 0, 1.40 + 0.13 * math.sin(a)), 0.045, 0.045) for a in [i / 12 * math.tau for i in range(13)]], mk.flat("ffc83d"), "x", seg=6, up=(0, 1, 0))
    core = b.build("Hook_Core", C_GEAR)
    core.parent = head
    mk.outline(core, 0.022)
    return body, head


BODY, HOOK = grapple()
for nm, par, z in (("CableStart", BODY, 0.92), ("CableEnd", HOOK, 1.5)):
    e = bpy.data.objects.new("ATTACH_" + nm, None)
    e.empty_display_type, e.empty_display_size = "SPHERE", 0.12
    e.parent, e.location = par, (0, 0, z)
    C_GEAR.objects.link(e)


def cable(name, a, b, sag, wave=0.0):
    """Câble tressé : deux brins torsadés autour d'une âme lumineuse. Renvoie les points de l'axe."""
    n = 90
    d = b - a
    side = d.cross(Vector((0, 0, 1))).normalized()
    up = side.cross(d).normalized()
    pts = []
    for i in range(n + 1):
        t = i / n
        env = 4 * t * (1 - t)
        pts.append(a + d * t - Vector((0, 0, sag * env)) + side * (wave * env * math.sin(t * 26)) + up * (wave * 0.6 * env * math.cos(t * 21)))
    bl = mk.Builder()
    for k, mat in enumerate((mk.flat("e9f7d2"), mk.flat("6cc04a"))):
        tw = [i / n * math.tau * d.length * 0.55 + k * math.pi for i in range(n + 1)]
        bl.loft([(p + side * (0.05 * math.cos(w)) + up * (0.05 * math.sin(w)), 0.062, 0.062) for p, w in zip(pts, tw)], mat, "x", seg=6, up=tuple(up))
    ob = bl.build(name, C_GEAR)
    mk.outline(ob, 0.03)
    return ob, pts


# =================================================================== POSTURES
def player_pose(p):
    """Postures écrites dans le repère de la scène (joueur face à +Y) ; mains calées sur le grappin."""
    aim = (p["aim_at"] - p["grapple"]).normalized()
    q = aim.to_track_quat("-Z", "Y")
    roll = Matrix.Rotation(math.radians(p.get("roll", 0)), 3, aim)
    rot = roll @ q.to_matrix()
    GRIP = 1.55
    origin = p["grapple"] + aim * GRIP
    BODY.location, BODY.rotation_quaternion = origin, rot.to_quaternion()
    hands = {}
    for side, s, z, h, pole in p["hands"]:
        # point de contact sur le flanc du corps du grappin ; h = direction poignet -> doigts
        h = Vector(h)
        h = (h - aim * h.dot(aim)).normalized()
        f = aim
        R = pr.frame(h, f) @ pr.frame((0, 0, -1), (0, -1, 0)).transposed()
        palm = R @ Vector((-s, 0, 0))
        contact = origin - aim * z - palm * 0.42
        wrist = contact - h * 0.26
        hands[side] = (FLIP @ wrist, FLIP @ R, FLIP @ Vector(pole))
    feet = {}
    for side, (at, yaw, pitch, pole) in p["feet"].items():
        R = pr.euler(pitch, 0, yaw)  # le modèle regarde -Y : même lacet dans les deux repères
        ank = Vector((at[0], at[1], at[2] + 0.263))
        feet[side] = (FLIP @ ank, R, FLIP @ Vector(pole))
    res = pr.pose(PLAYER, {
        "pelvis": (FLIP @ Vector(p["pelvis"][0]), pr.euler(*p["pelvis"][1])),
        "chest": pr.euler(*p["chest"]), "head": pr.euler(*p["head"]), "hands": hands, "feet": feet,
    })
    print("écart mains / pieds (studs):", {k: round(v, 3) for k, v in res[2].items()})


def place_hook():
    """Griffes plantées dans le collier, dans l'axe du câble."""
    hp = hook_world()
    aim = (hp - BODY.matrix_world.translation).normalized()
    HOOK.rotation_quaternion = aim.to_track_quat("-Z", "Y")
    HOOK.location = hp - aim * 0.12
    HOOK.scale = (1.3, 1.3, 1.3)
    bpy.context.view_layer.update()


def attach(n):
    return bpy.data.objects["ATTACH_" + n].matrix_world.translation.copy()


# Bassin et buste presque de face vers le monstre : la caméra, derrière l'épaule droite, voit le dos de trois quarts
READY = dict(
    grapple=Vector((0.86, 0.12, 2.72)), roll=0,
    pelvis=((0.0, -0.42, 1.88), (-8, 0, -6)), chest=(-10, 0, -22), head=(6, 0, -4),
    hands=[("Right", -1, 1.95, (-0.35, 0, -1), (1, -0.6, -0.3)), ("Left", 1, 1.42, (0.5, 0, -1), (-1, -0.1, -0.5))],
    feet={"Left": ((-0.66, 0.70, 0), 8, 0, (-0.3, 1, 0.2)), "Right": ((0.70, -1.12, 0), -36, 0, (0.7, 0.8, 0.2))},
)
POWER = dict(
    grapple=Vector((0.80, -0.86, 2.42)), roll=0,
    pelvis=((-0.02, -0.95, 1.40), (-20, 0, -8)), chest=(-32, 3, -24), head=(-8, 0, -4),
    hands=[("Right", -1, 1.95, (-0.35, 0, -1), (1, -0.5, 0.2)), ("Left", 1, 1.42, (0.5, 0, -1), (-1, -0.1, -0.4))],
    feet={"Left": ((-0.78, 0.64, 0), 10, 0, (-0.45, 1, 0.6)), "Right": ((0.86, -0.95, 0), -34, 0, (0.8, 0.9, 0.6))},
)
z3 = (0, 0, 0)
FOX_READY = dict(at=(0.5, DIST), yaw=-30, root=((0, 0.35, -0.12), 7, 3), parts={
    "Head": (10, -4, 20, z3), "Tail": (-14, 6, 10, z3),
    "LegFL": (-30, 0, 0, (0, 0, 0.12)), "LegFR": (-20, 0, 0, (0, 0, 0.02)), "LegBL": (-18, 0, 0, (0, 0, 0)), "LegBR": (-6, 0, 0, (0, 0, 0)),
})
FOX_POWER = dict(at=(0.5, DIST - 0.6), yaw=-36, root=((0, 0.75, -0.18), 14, -8), parts={
    "Head": (-22, 10, 26, z3), "Tail": (-26, -10, -14, z3),
    "LegFL": (-42, 0, 0, (0, 0, 0.36)), "LegFR": (-32, 0, 0, (0, 0, 0.2)), "LegBL": (-32, 0, 0, (0, 0, -0.12)), "LegBR": (-18, 0, 0, (0, 0, -0.12)),
})


def ground_monster():
    """Pose chaque patte au sol (petite translation de l'os, permise par Motor6D.Transform)."""
    for ob in [o for o in C_MONSTER.objects if o.type == "MESH" and "_Leg" in o.name]:
        e = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
        low = min((e.matrix_world @ v.co).z for v in e.data.vertices)
        pb = FOX_ARM.pose.bones[ob.name.split("_")[1]]
        M = pb.matrix.copy()
        M.translation.z -= low + 0.03
        pb.matrix = M
        bpy.context.view_layer.update()
        print("patte", pb.name, "corrigée de", round(-low, 2))


# =================================================================== EFFETS (aperçu du style, étape 4)
def fx_collection(name):
    return mk.ensure(name, C_FX)


def dust(col, at, n, size, seed, away=(0, -1)):
    """Nuage de poussière : boules serrées en éventail au ras du sol, plus petites et plus hautes en s'éloignant."""
    rnd = random.Random(seed)
    b = mk.Builder()
    d = Vector((*away, 0)).normalized()
    s = Vector((-d.y, d.x, 0))
    for i in range(n):
        t = (i + 0.5) / n
        r = size * (1 - 0.7 * t) * rnd.uniform(0.75, 1.2)
        p = Vector((*at, 0)) + d * (t * size * 3.4) + s * (rnd.uniform(-1, 1) * size * (0.5 + 1.5 * t))
        b.ball((p.x, p.y, r * 0.45 + rnd.uniform(0, 1.1) * size * t), r, mk.flat("fff3d6", 0), "x", (1.1, 1.1, 0.9), 12, 7)
    mk.outline(b.build("Poussiere", col), 0.022)


def camera_plane(cam):
    return cam.matrix_world.to_3x3()


def burst(col, cam, at, r1, r2, n, hexc, power, seed, push=0.0):
    """Éclat d'impact en étoile, face à la caméra."""
    rnd = random.Random(seed)
    M = camera_plane(cam)
    base = at + (cam.location - at).normalized() * push
    V = [base]
    for i in range(n * 2):
        a = i / (n * 2) * math.tau
        r = r1 * rnd.uniform(0.75, 1.25) if i % 2 == 0 else r2
        V.append(base + M @ Vector((math.cos(a) * r, math.sin(a) * r, 0)))
    me = bpy.data.meshes.new("Impact")
    me.from_pydata(V, [], [(0, 1 + i, 1 + (i + 1) % (n * 2)) for i in range(n * 2)])
    me.materials.append(mk.glow(hexc, power))
    ob = bpy.data.objects.new("Impact", me)
    ob.visible_shadow = False
    col.objects.link(ob)


def strokes(col, cam, name, items, hexc, power):
    """Traits effilés dans le plan de la caméra : (point a, point b, largeur)."""
    V, F = [], []
    for a, b, w in items:
        d = (b - a).normalized()
        s = d.cross((cam.location - a).normalized()).normalized() * w
        o = len(V)
        V += [a, a.lerp(b, 0.35) + s, b, a.lerp(b, 0.35) - s]
        F.append((o, o + 1, o + 2, o + 3))
    me = bpy.data.meshes.new(name)
    me.from_pydata(V, [], F)
    me.materials.append(mk.glow(hexc, power))
    ob = bpy.data.objects.new(name, me)
    ob.visible_shadow = False
    col.objects.link(ob)


def bolts(col, cam, pts, n, amp, seed, hexc="b8fff0"):
    """Éclairs de tension le long du câble."""
    rnd = random.Random(seed)
    b = mk.Builder()
    for _ in range(n):
        i0 = rnd.randrange(4, len(pts) - 24)
        ln = rnd.randrange(10, 20)
        a = rnd.uniform(0, math.tau)
        rings = []
        for q in range(7):
            p = pts[i0 + int(q / 6 * ln)]
            off = Vector((math.cos(a), 0, math.sin(a))) * (amp * (0.5 + 0.9 * (q % 2)))
            w = 0.045 * (1 - abs(q - 3) / 3.4)
            rings.append((p + off, w, w))
        b.loft(rings, mk.glow(hexc, 2.4), "x", seg=4, up=(0, 0, 1), smooth=False)
    b.build("Eclairs", col).visible_shadow = False


def speed_lines(col, cam, n, inner, seed, hexc="ffffff", aspect=16 / 9, center=(0, 0)):
    """Lignes de vitesse de manga : aiguilles qui partent des bords de l'écran, le centre reste libre."""
    rnd = random.Random(seed)
    hy = math.tan(cam.data.angle / 2)
    V, F = [], []
    M = cam.matrix_world
    for _ in range(n):
        a = rnd.uniform(0, math.tau)
        w = rnd.uniform(0.004, 0.016)
        r0 = inner * rnd.uniform(1.0, 1.45)
        o = len(V)
        for r, da in ((r0, 0), (2.4, w), (2.4, -w)):
            V.append(M @ Vector(((center[0] + math.cos(a + da) * r * aspect) * hy * 0.5, (center[1] + math.sin(a + da) * r) * hy * 0.5, -0.5)))
        F.append((o, o + 1, o + 2))
    me = bpy.data.meshes.new("Lignes_Vitesse")
    me.from_pydata(V, [], F)
    me.materials.append(mk.glow(hexc, 1.0))
    ob = bpy.data.objects.new("Lignes_Vitesse", me)
    ob.visible_shadow = False
    col.objects.link(ob)


# =================================================================== CAMÉRA, LUMIÈRE
def camera(name, loc, target, fov, roll=0):
    cd = bpy.data.cameras.new(name)
    cd.sensor_fit = "VERTICAL"
    cd.angle = math.radians(fov)
    cd.clip_start, cd.clip_end = 0.1, 1500
    o = bpy.data.objects.new(name, cd)
    o.location = loc
    q = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_matrix() @ Matrix.Rotation(math.radians(roll), 3, "Z")
    o.rotation_euler = q.to_euler()
    C_CAM.objects.link(o)
    bpy.context.view_layer.update()
    return o


# Derrière l'épaule droite : joueur au premier plan à gauche, monstre entier à droite, câble en travers de l'image
CAM_A = camera("CAM_Combat", (5.0, -7.4, 5.1), (0.75, 3.4, 2.35), 50)
CAM_B = camera("CAM_Traction", (4.9, -7.3, 3.7), (0.55, 3.2, 2.45), 48, roll=-4)

sun = bpy.data.lights.new("Soleil", "SUN")
sun.energy, sun.angle, sun.color = 3.4, math.radians(0.6), (1, 0.97, 0.9)
so = bpy.data.objects.new("Soleil", sun)
so.rotation_euler = Vector((0.62, 0.62, -0.95)).to_track_quat("-Z", "Y").to_euler()
C_CAM.objects.link(so)

w = bpy.data.worlds.new("Ciel_Foret")
scene.world = w
w.use_nodes = True
nt = w.node_tree
bg = next(n for n in nt.nodes if n.type == "BACKGROUND")
wo = next(n for n in nt.nodes if n.type == "OUTPUT_WORLD")
env = nt.nodes.new("ShaderNodeTexEnvironment")
env.image = bpy.data.images.load(os.path.join(ROOT, "assets/skies/EnchantedForest/EnchantedForest_panorama.png"))
bg.inputs[1].default_value = 1.15
nt.links.new(env.outputs[0], bg.inputs[0])
amb = nt.nodes.new("ShaderNodeBackground")
amb.inputs[0].default_value, amb.inputs[1].default_value = (0.75, 0.82, 1, 1), 0.36
lp, ms = nt.nodes.new("ShaderNodeLightPath"), nt.nodes.new("ShaderNodeMixShader")
nt.links.new(lp.outputs["Is Camera Ray"], ms.inputs[0])
nt.links.new(amb.outputs[0], ms.inputs[1])
nt.links.new(bg.outputs[0], ms.inputs[2])
nt.links.new(ms.outputs[0], wo.inputs[0])

scene.render.engine = "BLENDER_EEVEE"
scene.eevee.taa_render_samples = 32
scene.eevee.use_shadows = True
scene.view_settings.view_transform = "Standard"
scene.render.fps = 30
scene.frame_start, scene.frame_end = 1, 20


# =================================================================== ÉTATS
def key(frame, shown, hidden):
    prefs = bpy.context.preferences.edit
    prefs.keyframe_new_interpolation_type = "CONSTANT"
    for ob in (BODY, HOOK):
        ob.keyframe_insert("location", frame=frame)
        ob.keyframe_insert("rotation_quaternion", frame=frame)
    FOX_ARM.keyframe_insert("location", frame=frame)
    FOX_ARM.keyframe_insert("rotation_euler", frame=frame)
    for arm in (PLAYER, FOX_ARM):
        for pb in arm.pose.bones:
            pb.keyframe_insert("location", frame=frame)
            pb.keyframe_insert("rotation_quaternion", frame=frame)
    for obs, h in ((shown, False), (hidden, True)):
        for ob in obs:
            ob.hide_render = ob.hide_viewport = h
            ob.keyframe_insert("hide_render", frame=frame)
            ob.keyframe_insert("hide_viewport", frame=frame)


def state(pp, fp, cable_name, sag, wave):
    pose_monster(**fp)
    ground_monster()
    pp = dict(pp, aim_at=hook_world())
    player_pose(pp)
    bpy.context.view_layer.update()
    place_hook()
    return cable(cable_name, attach("CableStart"), attach("CableEnd"), sag, wave)


FX1, FX2 = fx_collection("FX_Depart"), fx_collection("FX_Traction")
c1, pts1 = state(READY, FOX_READY, "Cable_Depart", 0.22, 0.0)
dust(FX1, (0.95, -1.35), 9, 0.17, 1, (0.6, -0.8))
dust(FX1, (-0.9, DIST - 1.4), 9, 0.19, 2, (-0.9, -0.3))
bolts(FX1, CAM_A, pts1, 3, 0.10, 3)
one = [c1, *FX1.objects]
key(1, one, [])

c2, pts2 = state(POWER, FOX_POWER, "Cable_Traction", 0.0, 0.05)
hp = attach("CableEnd").lerp(hook_world(), 0.6)
dust(FX2, (1.15, -1.15), 16, 0.24, 4, (0.8, -0.6))
dust(FX2, (-1.0, 1.0), 13, 0.27, 5, (-0.9, 0.5))
dust(FX2, (-0.8, DIST - 2.2), 15, 0.36, 6, (-0.9, -0.3))
dust(FX2, (1.6, DIST - 1.2), 14, 0.34, 7, (0.9, 0.1))
bolts(FX2, CAM_B, pts2, 9, 0.20, 8)
burst(FX2, CAM_B, hp, 0.95, 0.36, 11, "ffd23f", 1.3, 9, 0.9)
burst(FX2, CAM_B, hp, 0.60, 0.22, 11, "ffffff", 1.6, 10, 1.0)
rnd = random.Random(12)
MB = camera_plane(CAM_B)
fc = Vector((0.3, DIST - 0.4, 2.7))
it = []
for i in range(16):  # traits d'impact autour du monstre
    a = i / 16 * math.tau + rnd.uniform(-0.12, 0.12)
    if math.sin(a) < -0.55:
        continue
    u = MB @ Vector((math.cos(a), math.sin(a), 0))
    r = rnd.uniform(3.5, 3.9)
    it.append((fc + u * (r + rnd.uniform(0.8, 1.7)), fc + u * r, 0.07))
strokes(FX2, CAM_B, "Traits_Impact", it, "ffffff", 1.2)
pc = Vector((0, -1.2, 2.7))
it = []
for i in range(34):  # énergie autour du joueur : flammes fines qui montent, au plus près du corps
    a = i / 34 * math.tau + rnd.uniform(-0.08, 0.08)
    if math.sin(a) < -0.6:
        continue
    u = MB @ Vector((math.cos(a) * 0.62, math.sin(a) * 0.86, 0))
    base = pc + u * rnd.uniform(2.7, 3.0) - MB @ Vector((0, 0, 1.2))
    it.append((base, base + (u * 0.55 + Vector((0, 0, 1))).normalized() * rnd.uniform(0.5, 1.6), rnd.uniform(0.022, 0.05)))
strokes(FX2, CAM_B, "Energie", it, "6dffd0", 1.7)
speed_lines(FX2, CAM_B, 110, 1.0, 13, center=(0.1, 0.05))
two = [c2, *FX2.objects]
key(20, two, one)
scene.frame_set(1)
for ob in two:
    ob.hide_render = ob.hide_viewport = True
    ob.keyframe_insert("hide_render", frame=1)
    ob.keyframe_insert("hide_viewport", frame=1)
for ob, nm in ((PLAYER, "Player_Prototype_Poses"), (FOX_ARM, "Monster_Prototype_Poses")):
    ob.animation_data.action.name = nm
scene.timeline_markers.new("Depart", frame=1)
scene.timeline_markers.new("TractionPuissante", frame=20)
scene.camera = CAM_A


# =================================================================== RENDUS
def shot(name, cam, frame, size=(1600, 900)):
    scene.frame_set(frame)
    scene.camera = cam
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.render.resolution_percentage = SCALE
    scene.render.filepath = os.path.join(OUT_IMG, name)
    bpy.ops.render.render(write_still=True)
    print("rendu", name)


os.makedirs(OUT_IMG, exist_ok=True)
if "--save" in ARGS:
    scene.frame_set(1)
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "capture_prototype.blend"), compress=True)
if "ready" in SHOTS:
    shot("01_depart.png", CAM_A, 1)
if "power" in SHOTS:
    shot("02_traction_puissante.png", CAM_B, 20)
if "hero" in SHOTS:
    shot("03_joueur_face.png", camera("CAM_Face", (-4.4, 6.2, 4.0), (0.1, 0, 2.8), 48), 1, (900, 900))
if "side" in SHOTS:
    shot("x_cote.png", camera("CAM_Cote", (15, 6.5, 4), (0, 6.5, 2.6), 42), int(arg("--frame", "1")))
if "r15" in SHOTS:
    HERO.hide_render, BLOCKS.hide_render = True, False
    shot("04_avatar_r15.png", CAM_A, 1)
    HERO.hide_render, BLOCKS.hide_render = False, True
if "plan" in SHOTS:
    cd = camera("CAM_Plan", (0, 4, 30), (0, 4.001, 0), 50)
    cd.rotation_euler = (0, 0, 0)
    cd.data.type, cd.data.ortho_scale, cd.data.clip_start = "ORTHO", 26, 22.0
    shot("05_plan.png", cd, 1)
