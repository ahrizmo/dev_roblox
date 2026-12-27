"""Icône du jeu : Spore-Fox visé par le grappin de liane (vrais modèles du jeu).

Lancer (racine du repo) :
blender --background --factory-startup assets/monsters/spore_fox/spore_fox.blend --python tools/blender/render_icon.py -- assets/icon

Le renard et le grappin sont rendus séparément sur fond transparent, puis assemblés avec numpy
(fond, contour, lueur). Seules retouches de pose : yeux agrandis, bouche ouverte, griffes écartées.
"""

import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

OUT = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
GRAPPLES = os.path.abspath("assets/grapples/v1/grapples.blend")
SIZE = 1024  # rendu en double, réduit ensuite à 512
os.makedirs(OUT, exist_ok=True)
scene = bpy.context.scene
D = bpy.data.objects

# --- Renard : pose figée, tête tournée vers la caméra, air surpris -----------------------------
for o in D:
    o.animation_data_clear()
for name in ("Studio_Backdrop", "Studio_Floor"):
    D[name].hide_render = True
for o in bpy.data.collections["SporeFox_FX"].objects:
    o.hide_render = True


def scale_about(names, center, factor):
    m = Matrix.Translation(center) @ Matrix.Diagonal((factor[0], factor[1], factor[2], 1)) @ Matrix.Translation(-center)
    for n in names:
        D[n].matrix_world = m @ D[n].matrix_world


bpy.context.view_layer.update()
for side, sx in (("L", 1), ("R", -1)):
    c = Vector((sx * 0.31, -1.1, 1.70))
    scale_about([f"EyeRim_{side}"], c, (1.45, 1.0, 1.5))
    scale_about([f"Eye_{side}", f"EyeHot_{side}"], c, (1.95, 1.3, 1.95))
    D[f"EyeRimB_{side}"].hide_render = True
    D[f"BrowBar_{side}"].matrix_world = (
        Matrix.Translation((0, -0.03, 0.12)) @ D[f"BrowBar_{side}"].matrix_world
    )


def emissive(name, color, strength):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    n = next(x for x in mat.node_tree.nodes if x.type == "BSDF_PRINCIPLED")
    n.inputs["Base Color"].default_value = (*color, 1)
    n.inputs["Emission Color"].default_value = (*color, 1)
    n.inputs["Emission Strength"].default_value = strength
    return mat


bpy.ops.mesh.primitive_cube_add(size=1, location=(0, -1.495, 1.33))
mouth = bpy.context.object
mouth.scale = (0.17, 0.09, 0.1)
mouth.data.materials.append(emissive("MouthDark", (0.02, 0.003, 0.006), 0.0))
bpy.context.view_layer.update()
mouth.parent = D["Head_Grp"]
mouth.matrix_parent_inverse = D["Head_Grp"].matrix_world.inverted()

D["Head_Grp"].rotation_mode = "XYZ"
D["Head_Grp"].rotation_euler = (math.radians(-4), math.radians(-7), math.radians(13))
tail = D["Tail_Grp"]
tail.location.z += 0.3
tail.location.x += 0.12

# --- Caméra ------------------------------------------------------------------------------------
cam = D["Camera"]
target = Vector((0.2, -0.5, 1.97))
az, el, dist = math.radians(27), math.radians(5), 5.1
cam.location = target + dist * Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el)))
cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
for c in list(cam.constraints):
    cam.constraints.remove(c)
cam.data.type = "PERSP"
cam.data.sensor_width = 36
cam.data.lens = 67
cam.data.dof.use_dof = False
cam.data.shift_x = cam.data.shift_y = 0
scene.camera = cam
bpy.context.view_layer.update()
C = cam.matrix_world.copy()

# --- Grappin de liane, placé dans le repère de la caméra ----------------------------------------
with bpy.data.libraries.load(GRAPPLES, link=False) as (src, dst):
    dst.objects = [n for n in src.objects if n == "Grapple_Forest" or n.startswith("Forest_")]
for o in dst.objects:
    scene.collection.objects.link(o)
bpy.context.view_layer.update()

TIP = Vector((0.20, -0.25, -3.35))
AXIS = Vector((0.66, -0.60, 0.42)).normalized()  # des griffes vers l'anneau
front = Vector((-0.15, 0.25, 1.0))
front = (front - front.dot(AXIS) * AXIS).normalized()
y = -front
x = y.cross(AXIS)
rot = Matrix((x, y, AXIS)).transposed().to_4x4()
W = C @ Matrix.Translation(TIP) @ rot @ Matrix.Scale(0.39, 4)
inv = D["Grapple_Forest"].matrix_world.inverted()
grapple = []
for o in [o for o in dst.objects if o.type == "MESH"]:
    m = inv @ o.matrix_world
    if "Claw" in o.name:
        s = -1 if o.name.startswith("Forest_ClawL") else 1
        h = Matrix.Translation((s * 0.25, 0, 1.0))
        m = h @ Matrix.Rotation(-s * math.radians(24), 4, "Y") @ h.inverted() @ m
    o.parent = None
    o.matrix_world = W @ m
    grapple.append(o)

bpy.ops.mesh.primitive_cylinder_add(radius=0.09, depth=4, location=(0, 0, 0))
rope = bpy.context.object
rope.data.materials.append(emissive("RopeGlow", (0.12, 1.0, 0.45), 1.6))
rope.matrix_world = W @ Matrix.Translation((0, 0, 4.4))
grapple.append(rope)


# --- Lumières ------------------------------------------------------------------------------------
def light(name, pos, color, energy, size):
    data = bpy.data.lights.new(name, "AREA")
    data.color, data.energy, data.size = color, energy, size
    o = bpy.data.objects.new(name, data)
    scene.collection.objects.link(o)
    o.location = C @ Vector(pos)
    o.rotation_euler = (target - o.location).to_track_quat("-Z", "Y").to_euler()


light("RimCyan", (-3.5, 1.5, -8), (0.2, 0.9, 1.0), 500, 2)
light("RimPink", (3.5, 2.5, -8), (0.9, 0.3, 1.0), 500, 2)
light("Front", (-1.2, 1.6, 0.3), (1.0, 0.93, 0.82), 90, 2)
light("GemGlow", (0.7, -0.9, -3.2), (0.2, 1.0, 0.5), 14, 0.5)
light("ClawKey", (0.2, 1.2, -1.6), (1.0, 0.9, 0.7), 45, 1)

# --- Rendus séparés --------------------------------------------------------------------------------
scene.render.film_transparent = True
scene.render.resolution_x = scene.render.resolution_y = SIZE
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.view_settings.view_transform = "Standard"
others = [o for o in D if o.type == "MESH" and o not in grapple and not o.hide_render]


def shot(name, show, hide):
    for o in show:
        o.hide_render = False
    for o in hide:
        o.hide_render = True
    path = os.path.join(bpy.app.tempdir, name + ".png")
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    img = bpy.data.images.load(path)
    img.alpha_mode = "STRAIGHT"
    a = np.empty(SIZE * SIZE * 4, dtype=np.float32)
    img.pixels.foreach_get(a)
    return a.reshape(SIZE, SIZE, 4)[::-1].copy()


fox = shot("fox", others, grapple)
claw = shot("claw", grapple, others)


# --- Assemblage ------------------------------------------------------------------------------------
def blur(a, s):
    r = int(s * 3)
    k = np.exp(-(np.arange(-r, r + 1) ** 2) / (2 * s * s))
    k /= k.sum()
    a = np.pad(a, r, mode="edge")
    a = np.apply_along_axis(lambda v: np.convolve(v, k, "valid"), 0, a)
    return np.apply_along_axis(lambda v: np.convolve(v, k, "valid"), 1, a)


def grow(a, r):
    out = a.copy()
    for t in np.linspace(0, 2 * math.pi, 40, endpoint=False):
        for q in (r, r / 2):
            dx, dy = round(q * math.cos(t)), round(q * math.sin(t))
            p = np.pad(a, r + 1, mode="edge")
            out = np.maximum(out, p[r + 1 + dy : r + 1 + dy + SIZE, r + 1 + dx : r + 1 + dx + SIZE])
    return out


def over(base, color, alpha):
    return base * (1 - alpha[..., None]) + np.asarray(color, dtype=np.float32) * alpha[..., None]


yy, xx = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32) / SIZE
dx, dy = xx - 0.48, yy - 0.5
r = np.sqrt(dx * dx + dy * dy)
t = np.clip(r / 0.68, 0, 1)[..., None]
inner, mid, outer = (np.array(c, dtype=np.float32) for c in ((0.45, 1.0, 0.93), (0.10, 0.62, 0.86), (0.33, 0.12, 0.70)))
bg = np.where(t < 0.5, inner + (mid - inner) * t * 2, mid + (outer - mid) * (t * 2 - 1))
rays = np.clip(np.sin(np.arctan2(dy, dx) * 14) * 6, -1, 1) * np.clip(r * 2.2, 0, 1)
bg = np.clip(bg * (1 + 0.11 * rays[..., None]), 0, 1)

img = bg
fa, ca = fox[..., 3], claw[..., 3]
navy = (0.07, 0.04, 0.20)
img = over(img, (0.92, 1.0, 0.75), np.clip(blur(grow(fa, 24), 26), 0, 1) * 0.75)
img = over(img, navy, grow(fa, 17))
img = over(img, (1, 1, 1), grow(fa, 11))
img = over(img, fox[..., :3], fa)
img = over(img, navy, np.clip(blur(grow(ca, 14), 16), 0, 1) * 0.55 * fa)  # ombre du grappin sur le renard
img = over(img, navy, grow(ca, 9))
img = over(img, claw[..., :3], ca)

# Halo des parties lumineuses, contraste et saturation
luma = img.mean(axis=2, keepdims=True)
sat = img.max(axis=2) - img.min(axis=2)
hot = np.clip((img.max(axis=2) - 0.88) * 8, 0, 1) * np.clip(sat * 1.6 - 0.4, 0, 1) * np.maximum(fa, ca)
for i in range(3):
    img[..., i] += blur(hot * img[..., i], 16) * 0.55
img = np.clip(luma + (img - luma) * 1.14, 0, 1)
img = np.clip((img - 0.5) * 1.06 + 0.51, 0, 1)


def save(a, name):
    h, w = a.shape[:2]
    im = bpy.data.images.new(name, w, h, alpha=False)
    im.pixels.foreach_set(np.dstack([a, np.ones((h, w))])[::-1].astype(np.float32).ravel())
    im.filepath_raw = os.path.join(OUT, name + ".png")
    im.file_format = "PNG"
    im.save()


def shrink(a, n):
    s = a.shape[0] // n
    return a[: n * s, : n * s].reshape(n, s, n, s, 3).mean(axis=(1, 3))


save(img, "icon_1024")
save(shrink(img, 512), "icon_512")
# Planche de contrôle : tailles réelles d'affichage
sheet = np.full((256, 460, 3), 0.1, dtype=np.float32)
sheet[0:256, 0:256] = shrink(img, 256)
sheet[0:128, 270:398] = shrink(img, 128)
sheet[150:214, 270:334] = shrink(img, 64)
save(sheet, "_preview_sizes")
