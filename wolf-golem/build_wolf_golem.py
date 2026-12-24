"""Armored Wolf Golem - VOXEL style build script for Blender (tested on 5.3).

Run inside Blender's Scripting tab, or headless:
    blender -b -P build_wolf_golem.py -- --out /path/to/folder
It wipes the scene, builds the model, studio, lights and cameras,
renders front / side / back-3/4 views and saves wolf_golem.blend.
"""
import bpy, math, random, sys, os
import numpy as np
from mathutils import Vector, Euler

OUT = os.path.dirname(os.path.abspath(__file__)) if "__file__" in dir() else "/tmp"
if "--" in sys.argv:
    a = sys.argv[sys.argv.index("--") + 1:]
    if "--out" in a:
        OUT = a[a.index("--out") + 1]
os.makedirs(OUT, exist_ok=True)
RENDER = "--norender" not in sys.argv
SAMPLES = 48
RES = 640

random.seed(7)
np.random.seed(7)

# ---------------------------------------------------------------- reset
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
col = bpy.data.collections.new("WolfGolem")
scene.collection.children.link(col)

# ---------------------------------------------------------------- palette
HEX = {
    "fur_dark":  "262038",
    "fur":       "3b315c",
    "fur_light": "55497e",
    "face":      "7f78a0",
    "face_lt":   "9a93b8",
    "gold":      "a07a3c",
    "gold_dk":   "6e5128",
    "gold_lt":   "c49c55",
    "metal":     "2b2830",
    "pipe":      "45414c",
    "claw":      "8e86a2",
    "ear_in":    "a8303a",
    "mouth":     "5a1420",
    "tongue":    "c0404a",
    "tooth":     "e8e2d6",
}
GLOW = {
    "core":     ("ffb02a", 6.0),
    "core_rim": ("ff5a10", 4.0),
    "eye":      ("ff2a1a", 6.0),
}


def srgb(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]


root = bpy.data.objects.new("WolfGolem_Root", None)
col.objects.link(root)
tex_scale = 1 / (0.0625 * 32)   # 1 texel = 0.0625 units on every part


def pixel_image(name, hexcol):
    """32x32 blocky pixel texture: base colour + lighter/darker patches."""
    n = 32
    base = np.array([int(hexcol[i:i + 2], 16) / 255 for i in (0, 2, 4)])
    img = np.ones((n, n, 4))
    img[:, :, :3] = base
    for _ in range(26):
        s = random.choice([1, 2, 2, 3])
        x, y = random.randrange(n), random.randrange(n)
        f = random.choice([0.82, 0.88, 1.12, 1.2])
        for dx in range(s):
            for dy in range(s):
                img[(y + dy) % n, (x + dx) % n, :3] = np.clip(base * f, 0, 1)
    im = bpy.data.images.new(name, n, n)
    im.pixels.foreach_set(img.ravel().astype(np.float32))
    im.pack()
    return im


MATS = {}


def make_mat(key):
    if key in MATS:
        return MATS[key]
    m = bpy.data.materials.new(key)
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    if key in GLOW:
        h, s = GLOW[key]
        bsdf.inputs["Base Color"].default_value = (*srgb(h), 1)
        bsdf.inputs["Emission Color"].default_value = (*srgb(h), 1)
        bsdf.inputs["Emission Strength"].default_value = s
    else:
        h = HEX[key]
        tc = nt.nodes.new("ShaderNodeTexCoord")
        tc.object = root
        mp = nt.nodes.new("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = (tex_scale,) * 3
        ti = nt.nodes.new("ShaderNodeTexImage")
        ti.image = pixel_image("px_" + key, h)
        ti.interpolation = "Closest"
        ti.projection = "BOX"
        ti.projection_blend = 0.0
        nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
        nt.links.new(mp.outputs["Vector"], ti.inputs["Vector"])
        nt.links.new(ti.outputs["Color"], bsdf.inputs["Base Color"])
        metal = key.startswith("gold")
        bsdf.inputs["Metallic"].default_value = 0.55 if metal else 0.0
        bsdf.inputs["Roughness"].default_value = 0.45 if metal else 0.78
    MATS[key] = m
    return m


GROUPS = {}


def grp(name):
    if name not in GROUPS:
        e = bpy.data.objects.new(name, None)
        col.objects.link(e)
        e.parent = root
        GROUPS[name] = e
    return GROUPS[name]


_cube_mesh_cache = {}


def box(name, c, s, mat, group, rot=(0, 0, 0), sym=False, bevel=0.06):
    """Bevelled box: centre c, full size s, rotation degrees. sym mirrors on X."""
    out = []
    sides = [(1, "")] + ([(-1, "_R")] if sym else [])
    for sx, suf in sides:
        nm = name + ("_L" if sym and sx == 1 else suf)
        me = bpy.data.meshes.new(nm)
        v = [(x * .5, y * .5, z * .5) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
        f = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
        me.from_pydata(v, [], f)
        me.update()
        ob = bpy.data.objects.new(nm, me)
        col.objects.link(ob)
        ob.location = (c[0] * sx, c[1], c[2])
        ob.scale = s
        r = rot
        ob.rotation_euler = Euler((math.radians(r[0]), math.radians(r[1] * sx), math.radians(r[2] * sx)))
        ob.data.materials.append(make_mat(mat))
        bm = ob.modifiers.new("Bevel", "BEVEL")
        bm.width = bevel * min(s)
        bm.segments = 1
        bm.limit_method = "NONE"
        ob.parent = grp(group)
        out.append(ob)
    return out


# =================================================================== BUILD
# units: 1.0 = one head length. Facing -Y. Feet on Z=0.

# ---------------- LEGS ----------------
G = "Legs_Grp"
box("Foot", (0.72, -0.12, 0.17), (0.82, 1.05, 0.34), "metal", G, sym=True)
for i, dx in enumerate((-0.26, 0.0, 0.26)):
    box(f"Toe{i}", (0.72 + dx, -0.72, 0.13), (0.22, 0.3, 0.26), "claw", G, sym=True)
box("Shin", (0.72, 0.0, 0.62), (0.7, 0.75, 0.6), "fur_dark", G, sym=True)
box("ShinGuard", (0.72, -0.36, 0.6), (0.6, 0.12, 0.44), "fur", G, sym=True)
box("Thigh", (0.7, 0.05, 1.12), (0.82, 0.85, 0.6), "fur", G, sym=True)
box("KneePlate", (0.72, -0.44, 0.98), (0.56, 0.14, 0.34), "gold_lt", G, sym=True)

# ---------------- TORSO ----------------
G = "Torso_Grp"
box("Pelvis", (0, 0.05, 1.5), (1.9, 1.3, 0.6), "fur_dark", G)
box("Belt", (0, -0.62, 1.48), (1.7, 0.18, 0.42), "gold_dk", G)
for i, x in enumerate((-0.55, 0, 0.55)):
    box(f"BeltPlate{i}", (x, -0.72, 1.48), (0.44, 0.1, 0.34), "gold", G)
box("Torso", (0, 0.1, 2.35), (2.2, 1.65, 1.5), "fur", G)
box("Belly", (0, -0.62, 1.95), (1.4, 0.3, 0.5), "fur_dark", G)
# chest armour
box("ChestPlate", (0, -0.78, 2.45), (1.7, 0.22, 1.0), "gold", G)
box("ChestTrim", (0, -0.86, 2.98), (1.5, 0.16, 0.18), "gold_lt", G)
box("ChestLow", (0, -0.82, 1.98), (1.2, 0.16, 0.3), "gold_dk", G)
box("CoreFrame", (0, -0.93, 2.35), (0.66, 0.14, 0.54), "gold_dk", G)
box("CoreRim", (0, -0.98, 2.35), (0.5, 0.1, 0.4), "core_rim", G, bevel=0.03)
box("Core", (0, -1.02, 2.35), (0.32, 0.08, 0.24), "core", G, bevel=0.03)
box("ChestVent", (0.62, -0.92, 2.1), (0.22, 0.06, 0.1), "core_rim", G, sym=True, bevel=0.03)
box("ChestRivet", (0.66, -0.9, 2.75), (0.14, 0.08, 0.14), "gold_lt", G, sym=True)
# back pack
box("BackPack", (0, 1.05, 2.55), (1.7, 0.5, 1.5), "gold", G)
box("BackPlateHi", (0, 1.34, 2.95), (1.0, 0.14, 0.5), "gold_lt", G)
box("BackPlateLo", (0, 1.34, 2.3), (1.3, 0.14, 0.55), "gold_dk", G)
box("BackStrap", (0.42, 1.42, 2.3), (0.16, 0.08, 0.5), "gold_lt", G, sym=True)
box("BackLatch", (0, 1.44, 2.28), (0.34, 0.1, 0.3), "gold_lt", G)
box("BackSide", (0.98, 0.95, 2.45), (0.22, 0.6, 1.1), "gold_dk", G, sym=True)
# exhaust posts
box("Post", (0.5, 0.95, 4.0), (0.26, 0.26, 2.1), "pipe", G, sym=True, bevel=0.1)
box("PostBand", (0.5, 0.95, 3.95), (0.36, 0.36, 0.16), "gold", G, sym=True)
box("PostCap", (0.5, 0.95, 4.95), (0.44, 0.44, 0.24), "gold_lt", G, sym=True)
box("PostTop", (0.5, 0.95, 5.12), (0.3, 0.3, 0.12), "metal", G, sym=True)
box("PostBase", (0.5, 0.95, 3.05), (0.5, 0.5, 0.22), "gold_dk", G, sym=True)

# ---------------- MANE (stepped fur around neck / shoulders / back) -------
G = "Torso_Grp"
mane = [
    # (x, y, z, sx, sy, sz, rx, ry, rz, mat)
    (0.0, 0.25, 3.35, 1.5, 1.0, 0.5, 0, 0, 0, "fur"),
    (0.55, 0.0, 3.45, 0.55, 0.7, 0.55, 0, 20, 0, "fur_light"),
    (0.75, -0.25, 3.25, 0.5, 0.5, 0.5, 10, 35, 0, "fur"),
    (0.3, 0.45, 3.75, 0.45, 0.55, 0.55, -20, 15, 0, "fur_light"),
    (0.0, 0.55, 3.85, 0.45, 0.55, 0.5, -25, 0, 0, "fur"),
    (0.55, 0.6, 3.55, 0.4, 0.5, 0.45, -30, 25, 0, "fur_dark"),
    (0.95, 0.3, 3.2, 0.4, 0.6, 0.45, 0, 40, 0, "fur_light"),
    (0.25, 0.8, 3.45, 0.4, 0.4, 0.4, -45, 10, 0, "fur"),
]
for i, (x, y, z, a, b, c_, rx, ry, rz, m) in enumerate(mane):
    box(f"Mane{i}", (x, y, z), (a, b, c_), m, G, rot=(rx, ry, rz), sym=x > 0.01)
# small tufts pointing up between the posts
for i, (x, z) in enumerate(((0.18, 4.05), (0.0, 4.15))):
    box(f"ManeSpike{i}", (x, 0.5, z), (0.22, 0.3, 0.42), "fur_light", G, rot=(-15, 10, 0), sym=x > 0.01)

# ---------------- HEAD ----------------
G = "Head_Grp"
HZ, HY = 3.3, -0.62
box("Skull", (0, HY, HZ), (1.05, 0.95, 0.85), "face", G)
box("Brow", (0, HY - 0.44, HZ + 0.17), (0.3, 0.12, 0.14), "face", G)
box("BrowL", (0.26, HY - 0.5, HZ + 0.16), (0.4, 0.12, 0.12), "fur_dark", G, rot=(0, -18, 0), sym=True)
box("Forehead", (0, HY - 0.3, HZ + 0.42), (0.6, 0.5, 0.18), "face_lt", G)
box("Cheek", (0.5, HY - 0.18, HZ - 0.18), (0.32, 0.6, 0.5), "fur_light", G, sym=True)
box("CheekTuft", (0.64, HY - 0.05, HZ - 0.38), (0.28, 0.4, 0.32), "fur_light", G, rot=(0, 25, 0), sym=True)
# eyes
box("EyeSocket", (0.25, HY - 0.475, HZ + 0.0), (0.32, 0.06, 0.2), "metal", G, sym=True, bevel=0.03)
box("Eye", (0.25, HY - 0.5, HZ + 0.0), (0.27, 0.05, 0.14), "eye", G, rot=(0, -10, 0), sym=True, bevel=0.03)
# muzzle + open jaw
box("Muzzle", (0, HY - 0.72, HZ - 0.12), (0.56, 0.58, 0.32), "face_lt", G)
box("Nose", (0, HY - 1.03, HZ - 0.02), (0.24, 0.1, 0.14), "metal", G)
box("Mouth", (0, HY - 0.7, HZ - 0.34), (0.48, 0.5, 0.18), "mouth", G)
box("Tongue", (0, HY - 0.78, HZ - 0.4), (0.28, 0.32, 0.08), "tongue", G)
box("Jaw", (0, HY - 0.66, HZ - 0.48), (0.5, 0.52, 0.14), "face", G)
box("Chin", (0, HY - 0.5, HZ - 0.58), (0.44, 0.3, 0.14), "fur_light", G)
box("FangTop", (0.17, HY - 0.92, HZ - 0.33), (0.07, 0.07, 0.15), "tooth", G, sym=True, bevel=0.02)
box("FangBot", (0.17, HY - 0.88, HZ - 0.38), (0.06, 0.06, 0.11), "tooth", G, sym=True, bevel=0.02)
box("ToothMid", (0.06, HY - 0.97, HZ - 0.3), (0.05, 0.04, 0.07), "tooth", G, sym=True, bevel=0.02)
# ears (stepped)
box("EarBase", (0.36, HY + 0.05, HZ + 0.55), (0.32, 0.22, 0.3), "fur", G, rot=(0, 15, 0), sym=True)
box("EarMid", (0.4, HY + 0.05, HZ + 0.75), (0.22, 0.18, 0.22), "fur", G, rot=(0, 15, 0), sym=True)
box("EarTip", (0.44, HY + 0.05, HZ + 0.9), (0.12, 0.14, 0.14), "fur_dark", G, rot=(0, 15, 0), sym=True)
box("EarInner", (0.37, HY - 0.07, HZ + 0.62), (0.16, 0.04, 0.26), "ear_in", G, rot=(0, 15, 0), sym=True, bevel=0.02)
# head fur spikes
box("HeadTuft", (0.0, HY + 0.2, HZ + 0.52), (0.3, 0.5, 0.3), "fur_light", G, rot=(-10, 0, 0))
box("HeadTuft2", (0.18, HY + 0.4, HZ + 0.6), (0.26, 0.4, 0.3), "fur", G, rot=(-25, 0, 10), sym=True)

# ---------------- ARMS ----------------
G = "Arms_Grp"
AX = 1.42
box("ShoulderFur", (AX - 0.15, 0.1, 3.0), (0.75, 0.9, 0.65), "fur", G, sym=True)
box("ShoulderFurTuft", (AX + 0.05, 0.25, 3.3), (0.5, 0.6, 0.4), "fur_light", G, rot=(0, 30, 0), sym=True)
box("Pauldron", (AX + 0.08, 0.05, 2.78), (0.62, 0.95, 0.7), "gold", G, rot=(0, -12, 0), sym=True)
box("PauldronDisc", (AX + 0.42, 0.05, 2.78), (0.12, 0.72, 0.6), "gold_lt", G, rot=(0, -12, 0), sym=True)
box("EmblemFace", (AX + 0.5, 0.03, 2.8), (0.08, 0.4, 0.34), "fur", G, rot=(0, -12, 0), sym=True)
box("EmblemEye", (AX + 0.545, -0.06, 2.85), (0.03, 0.1, 0.05), "eye", G, rot=(0, -12, 0), sym=True, bevel=0.02)
box("EmblemEye2", (AX + 0.545, 0.12, 2.85), (0.03, 0.1, 0.05), "eye", G, rot=(0, -12, 0), sym=True, bevel=0.02)
box("EmblemEar", (AX + 0.53, 0.03, 3.02), (0.06, 0.34, 0.1), "fur_dark", G, rot=(0, -12, 0), sym=True)
box("UpperArm", (AX + 0.12, 0.0, 2.05), (0.62, 0.68, 0.95), "fur_dark", G, sym=True)
box("ElbowFur", (AX + 0.22, 0.28, 1.85), (0.4, 0.45, 0.35), "fur_light", G, rot=(25, 0, 0), sym=True)
box("Gauntlet", (AX + 0.24, -0.05, 1.3), (0.98, 1.05, 0.85), "gold", G, sym=True)
box("GauntletPlate", (AX + 0.24, -0.6, 1.33), (0.66, 0.08, 0.56), "gold_lt", G, sym=True)
box("GauntletSide", (AX + 0.75, -0.05, 1.33), (0.06, 0.7, 0.56), "gold_lt", G, sym=True)
box("GauntletRivet", (AX + 0.8, -0.05, 1.33), (0.06, 0.2, 0.2), "gold_dk", G, sym=True)
box("GauntletCuff", (AX + 0.24, -0.05, 0.84), (1.02, 1.1, 0.16), "gold_dk", G, sym=True)
box("Hand", (AX + 0.24, -0.12, 0.6), (0.76, 0.84, 0.4), "metal", G, sym=True)
for i, dx in enumerate((-0.22, 0.0, 0.22)):
    box(f"Finger{i}", (AX + 0.24 + dx, -0.4, 0.3), (0.21, 0.28, 0.32), "metal", G, rot=(-10, 0, 0), sym=True)
    box(f"Claw{i}", (AX + 0.24 + dx, -0.52, 0.12), (0.15, 0.18, 0.14), "claw", G, sym=True)
box("Thumb", (AX - 0.12, -0.52, 0.58), (0.18, 0.24, 0.28), "metal", G, rot=(0, 0, -15), sym=True)

for ob in list(col.objects):
    if ob.parent == GROUPS["Arms_Grp"] and ob.location.z < 1.6:
        ob.location.y -= 0.3

# ---------------- TAIL (staircase of boxes, bushy) ----------------
G = "Tail_Grp"
tail = [
    (0.0, 0.85, 1.7, 0.5, 0.5, 0.5, 10),
    (0.0, 1.25, 1.62, 0.62, 0.6, 0.62, 15),
    (0.0, 1.65, 1.6, 0.66, 0.6, 0.62, 10),
    (0.0, 2.02, 1.65, 0.56, 0.5, 0.52, 0),
    (0.0, 2.34, 1.75, 0.42, 0.42, 0.4, -10),
    (0.0, 2.58, 1.86, 0.26, 0.3, 0.26, -20),
]
for i, (x, y, z, a, b, c_, rx) in enumerate(tail):
    box(f"Tail{i}", (x, y, z), (a, b, c_), "fur" if i % 2 else "fur_light", G, rot=(rx, 0, 0))
for i, (y, z, rx) in enumerate(((1.45, 1.95, -30), (1.9, 1.95, -40), (1.6, 1.28, 35), (2.05, 1.35, 40))):
    box(f"TailSpike{i}", (0.0, y, z), (0.36, 0.38, 0.22), "fur_dark", G, rot=(rx, 0, 0))
for i, x in enumerate((0.22,)):
    box(f"TailSide{i}", (x, 1.7, 1.6), (0.22, 0.4, 0.3), "fur_dark", G, rot=(0, 0, 20), sym=True)

# back crest: spikes pointing up and back along the spine
for i, (y, z) in enumerate(((0.75, 3.55), (0.95, 3.25), (1.1, 2.0))):
    box(f"Crest{i}", (0.0, y, z), (0.3, 0.45, 0.3), "fur_dark", "Torso_Grp", rot=(-40, 0, 0))

# ---------------- head proportion pass: scale head group about the neck
HEAD_SCALE, HEAD_PIVOT, HEAD_SHIFT = 1.28, Vector((0, -0.62, 3.0)), Vector((0, -0.08, 0.12))
for ob in list(col.objects):
    if ob.parent == GROUPS["Head_Grp"]:
        ob.location = HEAD_PIVOT + (ob.location - HEAD_PIVOT) * HEAD_SCALE + HEAD_SHIFT
        ob.scale = ob.scale * HEAD_SCALE
        ob.modifiers["Bevel"].width *= HEAD_SCALE

# ---------------- flat shading everywhere ----------------
for ob in col.objects:
    if ob.type == "MESH":
        for p in ob.data.polygons:
            p.use_smooth = False

# ---------------- ground check: lowest point on Z = 0 ----------------
bpy.context.view_layer.update()
dg = bpy.context.evaluated_depsgraph_get()
minz = min((ob.matrix_world @ Vector(c)).z for ob in col.objects if ob.type == "MESH"
           for c in ob.bound_box)
root.location.z -= minz
bpy.context.view_layer.update()
print("ground offset applied:", -minz)

# =================================================================== STUDIO
world = bpy.data.worlds.new("Studio")
scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (*srgb("2a2a2e"), 1)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.6

bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, 0))
floor = bpy.context.object
floor.name = "Studio_Floor"
fm = bpy.data.materials.new("FloorGrid")
nt = fm.node_tree
b = nt.nodes["Principled BSDF"]
bt = nt.nodes.new("ShaderNodeTexBrick")
bt.inputs["Color1"].default_value = (*srgb("6c6c70"), 1)
bt.inputs["Color2"].default_value = (*srgb("6c6c70"), 1)
bt.inputs["Mortar"].default_value = (*srgb("5e5e62"), 1)
bt.inputs["Scale"].default_value = 0.6
bt.inputs["Mortar Size"].default_value = 0.008
bt.offset = 0.0
bt.squash = 1.0
nt.links.new(bt.outputs["Color"], b.inputs["Base Color"])
b.inputs["Roughness"].default_value = 0.85
floor.data.materials.append(fm)

bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 14, 10), rotation=(math.radians(90), 0, 0))
wall = bpy.context.object
wall.name = "Studio_Backdrop"
wm = bpy.data.materials.new("Backdrop")
wm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*srgb("2e2e33"), 1)
wall.data.materials.append(wm)


def light(name, kind, loc, rot, energy, color="ffffff", size=4):
    ld = bpy.data.lights.new(name, kind)
    ld.energy = energy
    ld.color = srgb(color)
    if kind == "AREA":
        ld.size = size
    o = bpy.data.objects.new(name, ld)
    scene.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = [math.radians(r) for r in rot]
    return o


light("Key", "AREA", (-3, -5, 8), (35, 0, -30), 1000, "fff4e8", 5)
light("Fill", "AREA", (6, -4, 3), (70, 0, 55), 320, "e8eeff", 6)
light("Rim", "AREA", (2, 7, 6), (-55, 0, 165), 900, "a8c4ff", 4)
light("BackFill", "AREA", (-5, 8, 4), (-70, 0, 210), 300, "fff0e0", 6)
light("Top", "AREA", (0, 0, 10), (0, 0, 0), 220, "ffffff", 6)

# ------------------------------------------------------------------ render
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = SAMPLES
scene.cycles.use_denoising = True
scene.render.resolution_x = RES
scene.render.resolution_y = RES
scene.view_settings.view_transform = "Standard"
scene.view_settings.look = "None"

# glare on glowing parts (compositor; skipped silently if API differs)
try:
    scene.render.use_compositing = True
    ng = bpy.data.node_groups.new("Glow", "CompositorNodeTree")
    scene.compositing_node_group = ng
    i = ng.nodes.new("CompositorNodeRLayers")
    g = ng.nodes.new("CompositorNodeGlare")
    o = ng.nodes.new("NodeGroupOutput")
    ng.interface.new_socket("Image", in_out="OUTPUT", socket_type="NodeSocketColor")
    for k, v in (("Type", "Fog Glow"), ("Threshold", 1.5), ("Size", 0.35), ("Strength", 0.6)):
        if k in g.inputs:
            try:
                g.inputs[k].default_value = v
            except Exception:
                pass
    ng.links.new(i.outputs["Image"], g.inputs["Image"])
    ng.links.new(g.outputs["Image"], o.inputs[0])
except Exception as e:
    print("glare skipped:", e)

cam_d = bpy.data.cameras.new("Cam")
cam_d.lens = 72
cam = bpy.data.objects.new("Camera", cam_d)
scene.collection.objects.link(cam)
scene.camera = cam


def aim(loc, target=(0, 0.2, 2.2)):
    cam.location = loc
    d = Vector(target) - Vector(loc)
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()


VIEWS = {
    "front": (0.0, -13.5, 3.4),
    "side": (13.5, 0.2, 3.4),
    "front34": (8.5, -10.5, 4.0),
    "back34": (-8.5, 10.5, 4.2),
}

bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "wolf_golem.blend"))
if RENDER:
    for nm, loc in VIEWS.items():
        aim(loc)
        scene.render.filepath = os.path.join(OUT, f"render_{nm}.png")
        bpy.ops.render.render(write_still=True)
        print("rendered", nm)
aim(VIEWS["front34"])
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "wolf_golem.blend"))
print("DONE")
