"""Falotin (monstre Commun) : champignon-lanterne voxel, avec une animation d'attente en boucle.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_falotin.py -- --out assets\\monsters\\falotin [--norender] [--anim]

Construit le modèle (collection « Falotin »), le studio, les lumières, la caméra, 4 animations (voxel_kit),
rend les vues de contrôle et sauve falotin.blend. Repère : Z en haut, le monstre regarde vers -Y, pieds à Z = 0.
Unités : 1.0 = largeur du pied (tronc). Exporter en Luau avec export_voxel_model.py (image 1 = pose de repos).
"""

import math
import os
import random
import sys

import bpy
import numpy as np
from mathutils import Euler, Vector

OUT = "."
ARGS = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
if "--out" in ARGS:
    OUT = ARGS[ARGS.index("--out") + 1]
OUT = os.path.abspath(OUT)
os.makedirs(OUT, exist_ok=True)
RENDER = "--norender" not in ARGS
ANIM = "--anim" in ARGS
RES = 640

random.seed(11)
np.random.seed(11)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
col = bpy.data.collections.new("Falotin")
scene.collection.children.link(col)

# ---------------------------------------------------------------- palette (relevée sur l'image)
HEX = {
    "cap": "7b52c9",
    "cap_lt": "9a72e2",
    "cap_dk": "5b3c9e",
    "cap_under": "4a3282",
    "stem": "d9d3b3",
    "stem_dk": "b9b38f",
    "bolt": "6e4a2b",
    "moss": "4f8a2f",
    "moss_lt": "78b043",
    "root": "5b3b23",
    "iron": "3a3a42",
    "iron_dk": "26262c",
}
GLOW = {
    "spot": ("8eeaf4", 1.3),
    "eye": ("ffe49a", 2.6),
    "lamp": ("ffb444", 6.0),
}


def srgb(h):
    c = [int(h[i : i + 2], 16) / 255 for i in (0, 2, 4)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]


root = bpy.data.objects.new("Falotin_Root", None)
col.objects.link(root)
TEXEL = 0.055  # même taille de pixel sur toutes les pièces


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


MATS = {}


def make_mat(key):
    if key in MATS:
        return MATS[key]
    m = bpy.data.materials.new(key)
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    h = GLOW[key][0] if key in GLOW else HEX[key]
    m.diffuse_color = (*srgb(h), 1)  # lu par export_voxel_model.py
    if key in GLOW:
        bsdf.inputs["Base Color"].default_value = (*srgb(h), 1)
        bsdf.inputs["Emission Color"].default_value = (*srgb(h), 1)
        bsdf.inputs["Emission Strength"].default_value = GLOW[key][1]
    else:
        tc = nt.nodes.new("ShaderNodeTexCoord")
        tc.object = root
        mp = nt.nodes.new("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = (1 / (TEXEL * 32),) * 3
        ti = nt.nodes.new("ShaderNodeTexImage")
        ti.image = pixel_image("px_" + key, h)
        ti.interpolation = "Closest"
        ti.projection = "BOX"
        nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
        nt.links.new(mp.outputs["Vector"], ti.inputs["Vector"])
        nt.links.new(ti.outputs["Color"], bsdf.inputs["Base Color"])
        metal = key.startswith("iron")
        bsdf.inputs["Metallic"].default_value = 0.5 if metal else 0.0
        bsdf.inputs["Roughness"].default_value = 0.5 if metal else 0.78
    MATS[key] = m
    return m


GROUPS = {}


def grp(name, parent=None, loc=(0, 0, 0)):
    if name not in GROUPS:
        e = bpy.data.objects.new(name, None)
        col.objects.link(e)
        e.parent = parent or root
        e.location = loc
        GROUPS[name] = e
    return GROUPS[name]


def box(name, c, s, mat, group, rot=(0, 0, 0), sym=False, bevel=0.07):
    """Boîte biseautée : centre c (repère monde), taille s, rotation en degrés. sym = miroir sur X."""
    g = GROUPS[group]
    if group in ("Head_Grp", "Extras_Grp"):
        c = (c[0], c[1], c[2] + STEM_EXTRA)  # pied allongé : tout ce qui est au-dessus monte
    out = []
    for sx, suf in [(1, "_L" if sym else "")] + ([(-1, "_R")] if sym else []):
        nm = name + suf
        me = bpy.data.meshes.new(nm)
        v = [(x * 0.5, y * 0.5, z * 0.5) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
        f = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
        me.from_pydata(v, [], f)
        me.update()
        for p in me.polygons:
            p.use_smooth = False
        ob = bpy.data.objects.new(nm, me)
        col.objects.link(ob)
        ob.parent = g
        gw = g.matrix_world.translation if g.parent is None else Vector(g["world"])
        ob.location = Vector((c[0] * sx, c[1], c[2])) - gw
        ob.scale = s
        ob.rotation_euler = Euler((math.radians(rot[0]), math.radians(rot[1] * sx), math.radians(rot[2] * sx)))
        ob.data.materials.append(make_mat(mat))
        bm = ob.modifiers.new("Bevel", "BEVEL")
        bm.width = bevel * min(s)
        bm.segments = 1
        bm.limit_method = "NONE"
        out.append(ob)
    return out


def group(name, world=(0, 0, 0), parent=None):
    e = grp(name, GROUPS.get(parent) if parent else None)
    pw = Vector(GROUPS[parent]["world"]) if parent else Vector((0, 0, 0))
    e.location = Vector(world) - pw
    e["world"] = list(world)
    return e


# =================================================================== BUILD
STEM_EXTRA = 0.2
group("Legs_Grp")
group("Torso_Grp")
group("Head_Grp", (0, 0, 1.05 + STEM_EXTRA))  # le chapeau pivote sur le haut du pied
group("Eyes_Grp", (0, -0.47, 0.86), "Torso_Grp")
group("Extras_Grp", (0, 0.68, 1.04 + STEM_EXTRA))  # pivot de la lanterne = crochet sous le chapeau

# ---------------- PIED (tronc crème) ----------------
G = "Torso_Grp"
box("Stem", (0, 0, 0.7), (1.0, 0.9, 1.2), "stem", G)
box("StemTop", (0, 0, 1.26), (0.9, 0.8, 0.14), "stem_dk", G)
box("StemFoot", (0, 0, 0.14), (1.08, 0.98, 0.2), "stem_dk", G)
# yeux carrés lumineux
box("Eye", (0.22, -0.47, 0.86), (0.15, 0.04, 0.17), "eye", "Eyes_Grp", sym=True, bevel=0.15)

# ---------------- BASE : racines et mousse ----------------
G = "Legs_Grp"
for i, (x, y, sx, sy) in enumerate(
    ((0.48, -0.42, 0.28, 0.22), (-0.5, -0.36, 0.24, 0.26), (0.46, 0.44, 0.26, 0.24), (-0.47, 0.45, 0.3, 0.2),
     (0.05, -0.52, 0.22, 0.16), (-0.08, 0.53, 0.24, 0.14))
):
    box(f"Root{i}", (x, y, 0.07), (sx, sy, 0.14), "root", G)
MOSS = [
    # (x, y, z, sx, sy, sz, mat) : touffes au pied et lianes qui montent sur les côtés
    (0.42, -0.5, 0.2, 0.26, 0.08, 0.26, "moss"), (0.28, -0.52, 0.12, 0.2, 0.06, 0.16, "moss_lt"),
    (-0.4, -0.5, 0.22, 0.24, 0.08, 0.3, "moss"), (-0.25, -0.53, 0.14, 0.16, 0.06, 0.14, "moss_lt"),
    (0.53, -0.2, 0.3, 0.08, 0.3, 0.42, "moss"), (0.54, -0.32, 0.55, 0.06, 0.12, 0.2, "moss_lt"),
    (0.53, 0.18, 0.18, 0.08, 0.36, 0.22, "moss_lt"), (-0.53, -0.15, 0.26, 0.08, 0.34, 0.36, "moss"),
    (-0.54, 0.25, 0.4, 0.06, 0.12, 0.42, "moss_lt"), (-0.54, 0.3, 0.68, 0.06, 0.1, 0.18, "moss"),
    (0.3, 0.48, 0.2, 0.28, 0.08, 0.28, "moss"), (-0.3, 0.49, 0.16, 0.22, 0.06, 0.2, "moss_lt"),
    (0.4, 0.49, 0.48, 0.1, 0.06, 0.24, "moss_lt"), (-0.43, -0.49, 0.5, 0.08, 0.06, 0.18, "moss_lt"),
]
for i, (x, y, z, sx, sy, sz, m) in enumerate(MOSS):
    box(f"Moss{i}", (x, y, z), (sx, sy, sz), m, G, bevel=0.12)

# ---------------- CHAPEAU (dôme en paliers) ----------------
G = "Head_Grp"
box("CapUnder", (0, 0, 1.08), (1.62, 1.5, 0.08), "cap_under", G)
box("CapRim", (0, 0, 1.28), (1.74, 1.64, 0.34), "cap", G)
box("CapTier2", (0, 0, 1.54), (1.56, 1.46, 0.2), "cap", G)
box("CapTier3", (0, 0, 1.7), (1.3, 1.2, 0.14), "cap_lt", G)
box("CapCrown", (0, 0, 1.81), (0.9, 0.8, 0.1), "cap_lt", G)
# bord du chapeau qui retombe un peu aux coins
for i, (x, y) in enumerate(((0.76, -0.7), (-0.76, -0.7), (0.76, 0.7), (-0.76, 0.7))):
    box(f"CapDroop{i}", (x, y, 1.09), (0.24, 0.24, 0.1), "cap_dk", G)
# faces du chapeau : (demi-largeur X, demi-profondeur Y, dessus Z) de chaque palier
RIM, T2, T3, CROWN = (0.87, 0.82, 1.45), (0.78, 0.73, 1.64), (0.65, 0.6, 1.77), (0.45, 0.4, 1.86)


def on_face(tier, face, u, z, w, h):
    """Rectangle affleurant sur une face latérale (front / back / right / left) d'un palier."""
    hx, hy, _ = tier
    if face == "front":
        return (u, -hy - 0.005, z), (w, 0.02, h)
    if face == "back":
        return (u, hy + 0.005, z), (w, 0.02, h)
    if face == "right":
        return (hx + 0.005, u, z), (0.02, w, h)
    return (-hx - 0.005, u, z), (0.02, w, h)


def on_top(tier, x, y, w, d):
    return (x, y, tier[2] + 0.005), (w, d, 0.02)


SPOTS = [
    on_face(RIM, "front", 0.36, 1.3, 0.26, 0.18), on_face(RIM, "front", -0.48, 1.32, 0.2, 0.16),
    on_face(RIM, "front", -0.06, 1.2, 0.14, 0.1), on_face(T2, "front", 0.22, 1.55, 0.22, 0.12),
    on_face(T2, "front", -0.4, 1.56, 0.16, 0.1), on_face(RIM, "right", -0.22, 1.3, 0.24, 0.16),
    on_face(RIM, "right", 0.4, 1.24, 0.16, 0.12), on_face(T2, "right", 0.15, 1.55, 0.2, 0.1),
    on_face(RIM, "left", 0.1, 1.3, 0.26, 0.18), on_face(RIM, "left", -0.45, 1.24, 0.14, 0.12),
    on_face(T2, "left", 0.35, 1.54, 0.16, 0.1), on_face(RIM, "back", 0.3, 1.3, 0.24, 0.16),
    on_face(RIM, "back", -0.35, 1.26, 0.18, 0.14), on_face(T2, "back", 0.05, 1.55, 0.2, 0.1),
    on_top(T3, 0.48, -0.3, 0.2, 0.16), on_top(T3, -0.5, 0.25, 0.18, 0.18), on_top(CROWN, 0.12, -0.1, 0.2, 0.18),
    on_top(CROWN, -0.2, 0.2, 0.14, 0.12), on_top(T2, 0.7, 0.3, 0.1, 0.16), on_top(T2, -0.7, -0.3, 0.1, 0.14),
]
for i, (c, s) in enumerate(SPOTS):
    box(f"Spot{i}", c, s, "spot", G, bevel=0.0)
# petits clous bruns épars (à moitié enfoncés)
BOLTS = [
    on_face(RIM, "front", -0.15, 1.38, 0.08, 0.08), on_face(RIM, "front", 0.72, 1.2, 0.08, 0.08),
    on_face(RIM, "front", -0.75, 1.22, 0.08, 0.08), on_face(T2, "front", 0.55, 1.58, 0.08, 0.08),
    on_face(RIM, "right", 0.0, 1.4, 0.08, 0.08), on_face(RIM, "left", -0.2, 1.38, 0.08, 0.08),
    on_face(RIM, "back", 0.15, 1.4, 0.08, 0.08), on_face(RIM, "back", -0.7, 1.2, 0.08, 0.08),
    on_top(T3, -0.3, -0.45, 0.08, 0.08), on_top(T3, 0.4, 0.42, 0.08, 0.08), on_top(CROWN, 0.3, 0.25, 0.08, 0.08),
]
for i, (c, s) in enumerate(BOLTS):
    box(f"Bolt{i}", c, (0.08, 0.08, 0.08), "bolt", G, bevel=0.1)
# pousses vertes sur le chapeau
for i, (x, y, z, h, r) in enumerate(((-0.55, -0.4, T3[2], 0.14, 15), (0.6, 0.1, T3[2], 0.1, -20), (0.15, 0.2, CROWN[2], 0.12, 10))):
    box(f"Sprout{i}", (x, y, z + h / 2), (0.05, 0.05, h), "moss_lt", G, rot=(0, r, 0), bevel=0.1)
    box(f"Leaf{i}", (x + 0.05, y, z + h), (0.1, 0.06, 0.06), "moss", G, rot=(0, r, 0), bevel=0.1)

# ---------------- LANTERNE (dos) ----------------
G = "Extras_Grp"
box("Hook", (0, 0.68, 1.0), (0.06, 0.06, 0.1), "iron_dk", G)
box("Chain0", (0, 0.68, 0.94), (0.05, 0.09, 0.08), "iron", G)
box("Chain1", (0, 0.68, 0.88), (0.09, 0.05, 0.08), "iron", G)
box("Chain2", (0, 0.68, 0.82), (0.05, 0.09, 0.08), "iron", G)
box("LampHandle", (0, 0.68, 0.76), (0.18, 0.05, 0.05), "iron", G)
LC, LW, LH = Vector((0, 0.68, 0.34)), 0.46, 0.6
box("LampTop", (LC.x, LC.y, LC.z + LH / 2), (LW + 0.08, LW + 0.08, 0.08), "iron_dk", G)
box("LampTopKnob", (LC.x, LC.y, LC.z + LH / 2 + 0.07), (0.22, 0.22, 0.06), "iron", G)
box("LampBottom", (LC.x, LC.y, LC.z - LH / 2), (LW + 0.08, LW + 0.08, 0.08), "iron_dk", G)
box("LampCore", (LC.x, LC.y, LC.z), (LW - 0.04, LW - 0.04, LH - 0.06), "lamp", G, bevel=0.0)
for i, (dx, dy) in enumerate(((1, 1), (-1, 1), (1, -1), (-1, -1))):
    box(f"LampPost{i}", (LC.x + dx * LW / 2, LC.y + dy * LW / 2, LC.z), (0.06, 0.06, LH), "iron", G)
# croisillons (fenêtres 2 × 2) sur les 4 faces
for i, (ax, sgn) in enumerate((("y", 1), ("y", -1), ("x", 1), ("x", -1))):
    off = Vector((0, sgn * LW / 2, 0)) if ax == "y" else Vector((sgn * LW / 2, 0, 0))
    hs = (LW, 0.035, 0.035) if ax == "y" else (0.035, LW, 0.035)
    vs = (0.035, 0.035, LH) if ax == "y" else (0.035, 0.035, LH)
    box(f"LampBarH{i}", LC + off, hs, "iron", G, bevel=0.0)
    box(f"LampBarV{i}", LC + off, vs, "iron", G, bevel=0.0)

# ---------------- contrôle au sol : point le plus bas à Z = 0 ----------------
bpy.context.view_layer.update()
minz = min((ob.matrix_world @ Vector(c)).z for ob in col.objects if ob.type == "MESH" for c in ob.bound_box)
root.location.z -= minz
bpy.context.view_layer.update()
print("ground offset:", -minz, "mesh blocks:", sum(1 for o in col.objects if o.type == "MESH"))


# =================================================================== ANIMATIONS (voxel_kit : 4 séquences de 48 images)
# Image 1 = pose de repos (exportée). Move (petits bonds, spores dorées), Idle (oscille, lanterne qui clignote ambre /
# émeraude), Hook (se plaque au sol, chapeau gonflé, puis rebondit en tournant), Attack (flash du chapeau, spores).
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_kit as vk  # noqa: E402

GLOW["fx_spore"] = ("ffd75a", 2.0)
vk.S.update(scene=scene, col=col, root=root, hex=HEX, glow=GLOW, texel=TEXEL)
vk.S["fx"] = bpy.data.collections.new("Falotin_FX")
scene.collection.children.link(vk.S["fx"])
vk.MATS.update(MATS)
vk.GROUPS.clear()
k, km = vk.k, vk.km
head, lamp, eyes = (GROUPS[n] for n in ("Head_Grp", "Extras_Grp", "Eyes_Grp"))
spores = vk.fx_burst("FX_Spores", (0, 0.3, 0.15), 10, 0.05, "fx_spore", radius=0.6, spread_z=0.1, seed=1)
cloud = vk.fx_burst("FX_SporeCloud", (0, -0.2, 1.2), 22, 0.07, "fx_spore", radius=1.0, spread_z=0.6, seed=2)

# Move : trois petits bonds rebondissants, spores dorées à chaque atterrissage
for h, f0 in enumerate((0, 16, 32)):
    for f, z, sq in ((0, 0, 1.0), (3, 0, 0.86), (8, 0.32, 1.08), (13, 0.0, 0.9), (15, 0, 1.0)):
        if f0 + f > 47:
            continue
        k(root, "Move", f0 + f, loc=(0, 0, z), scl=(1 + (1 - sq) * 0.5, 1 + (1 - sq) * 0.5, sq))
    for f, z in ((2, -0.04), (9, 0.05), (14, -0.06)):
        k(head, "Move", f0 + f, loc=(0, 0, z))
    for f, a in ((4, -12), (10, 10), (15, 0)):
        k(lamp, "Move", f0 + f, rot=(a, 0, 0))
    vk.fx_pop(spores, "Move", f0 + 13, f0 + 15 + 6 if f0 < 32 else 46, grow=1.6, rise=(0, 0.3, 0.15))

# Idle : oscille doucement de droite à gauche, lanterne et taches qui clignotent en alternance, clignement des yeux
for f, a in ((0, 0), (12, 6), (24, 0), (36, -6), (47, 0)):
    k(root, "Idle", f, rot=(0, a, 0))
    k(lamp, "Idle", f, rot=(0, -a * 1.5, 0))
for f, s in ((0, 6.0), (6, 9.0), (12, 3.0), (18, 9.0), (24, 3.0), (30, 9.0), (36, 3.0), (42, 9.0), (47, 6.0)):
    km("lamp", "Idle", f, s)
for f, s in ((0, 1.3), (6, 0.6), (12, 3.0), (18, 0.6), (24, 3.0), (30, 0.6), (36, 3.0), (42, 0.6), (47, 1.3)):
    km("spot", "Idle", f, s)
for f, s in ((0, 1), (36, 1), (38, 0.1), (40, 1)):
    k(eyes, "Idle", f, scl=(1, 1, s))

# Hook : se plaque au sol en gonflant son chapeau comme un coussin, puis rebondit en tournant, tiré vers -Y
for f, sq, hs in ((0, 1.0, 1.0), (5, 0.72, 1.25), (22, 0.7, 1.28), (26, 1.1, 1.0)):
    k(root, "Hook", f, scl=(1 + (1 - sq) * 0.6, 1 + (1 - sq) * 0.6, sq))
    k(head, "Hook", f, scl=(hs, hs, 1 + (hs - 1) * 0.6))
for f in range(6, 22, 3):
    k(root, "Hook", f, loc=(0.03 if (f // 3) % 2 else -0.03, 0, 0))
for f, z, y, r in ((22, 0, 0, 0), (28, 0.5, -0.5, 180), (34, 0.0, -0.9, 360), (38, 0.25, -1.2, 450),
                   (42, 0, -1.4, 540), (47, 0, 0, 0)):
    k(root, "Hook", f, loc=(0, y, z), rot=(0, 0, r))
k(root, "Hook", 34, scl=(1.12, 1.12, 0.85))
k(root, "Hook", 37, scl=1.0)
for f, a in ((24, 0), (28, 25), (32, -25), (36, 18), (42, 0)):
    k(lamp, "Hook", f, rot=(a, 0, 0))

# Attack : flash bref du chapeau pour éblouir et nuage de poussière de spores
for f, sq, hs in ((0, 1.0, 1.0), (6, 0.85, 0.95), (10, 1.12, 1.18), (14, 0.95, 1.0), (20, 1.0, 1.0)):
    k(root, "Attack", f, scl=(1 + (1 - sq) * 0.5, 1 + (1 - sq) * 0.5, sq))
    k(head, "Attack", f, scl=(hs, hs, hs))
for f, s in ((0, 1.3), (8, 1.3), (10, 14.0), (16, 10.0), (24, 1.3)):
    km("spot", "Attack", f, s)
for f, s in ((0, 6.0), (8, 6.0), (10, 16.0), (18, 6.0)):
    km("lamp", "Attack", f, s)
for f, s in ((0, 2.6), (8, 2.6), (10, 8.0), (20, 2.6)):
    km("eye", "Attack", f, s)
vk.fx_pop(cloud, "Attack", 10, 34, grow=2.2, rise=(0, -0.3, 0.6), spin=(0, 0, 60))

vk.finalize_anim()

# =================================================================== STUDIO
world = bpy.data.worlds.new("Studio")
scene.world = world
world.use_nodes = True
bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs["Color"].default_value = (*srgb("2c2c31"), 1)
bg.inputs["Strength"].default_value = 0.6

bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 0, 0))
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
bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 9, 8), rotation=(math.radians(90), 0, 0))
wall = bpy.context.object
wall.name = "Studio_Backdrop"
wm = bpy.data.materials.new("Backdrop")
next(n for n in wm.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (
    *srgb("2e2e33"),
    1,
)
wall.data.materials.append(wm)


def light(name, loc, rot, energy, color="ffffff", size=3):
    ld = bpy.data.lights.new(name, "AREA")
    ld.energy = energy
    ld.color = srgb(color)
    ld.size = size
    o = bpy.data.objects.new(name, ld)
    scene.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = [math.radians(r) for r in rot]


light("Key", (-2, -4, 6), (35, 0, -25), 420, "fff4e8", 4)
light("Fill", (4, -3, 2.5), (70, 0, 55), 140, "e8eeff", 4)
light("Rim", (1.5, 5, 4), (-55, 0, 165), 380, "a8c4ff", 3)
light("BackFill", (-4, 5, 3), (-70, 0, 210), 140, "fff0e0", 4)
light("Top", (0, 0, 7), (0, 0, 0), 120, "ffffff", 4)

scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 40
scene.cycles.use_denoising = True
scene.render.resolution_x = RES
scene.render.resolution_y = RES
scene.view_settings.view_transform = "Standard"
scene.view_settings.look = "None"
try:
    scene.render.use_compositing = True
    ng = bpy.data.node_groups.new("Glow", "CompositorNodeTree")
    scene.compositing_node_group = ng
    i = ng.nodes.new("CompositorNodeRLayers")
    g = ng.nodes.new("CompositorNodeGlare")
    o = ng.nodes.new("NodeGroupOutput")
    ng.interface.new_socket("Image", in_out="OUTPUT", socket_type="NodeSocketColor")
    for k, v in (("Type", "Fog Glow"), ("Threshold", 1.5), ("Size", 0.3), ("Strength", 0.5)):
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
cam_d.lens = 70
cam = bpy.data.objects.new("Camera", cam_d)
scene.collection.objects.link(cam)
scene.camera = cam


def aim(loc, target=(0, 0, 0.98)):
    cam.location = loc
    cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()


VIEWS = {
    "front": (0, -8.5, 2.9),
    "side": (8.5, 0, 2.9),
    "back": (0, 8.5, 2.9),
    "front34": (5.6, -6.4, 3.0),
}
blend = os.path.join(OUT, "falotin.blend")
if RENDER:
    for nm, loc in VIEWS.items():
        aim(loc)
        scene.render.filepath = os.path.join(OUT, f"render_{nm}.png")
        bpy.ops.render.render(write_still=True)
        print("rendered", nm)
if ANIM:
    vk.S["cam"] = cam
    vk.S["bounds"] = vk.bounds()
    vk.anim_sheet(OUT)
scene.frame_set(1)
aim(VIEWS["front34"])
bpy.ops.wm.save_as_mainfile(filepath=blend)
print("DONE", blend)
