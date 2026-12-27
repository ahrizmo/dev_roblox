"""Images de la fenêtre Invocation : grotte de cristal (fond), nid et œuf voxel (fonds transparents), et de la
séquence d'ouverture : œuf en deux moitiés, fissures, coffre fermé / ouvert, halo et rayons (blancs = teintés en jeu).

  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_summon_art.py -- assets\\ui_summon [noms des images à refaire]
Dessins originaux. Chaque cube a sa nuance ; un maillage par couleur. Images à publier : ids dans SummonArtConfig.luau.
"""

import math
import os
import random
import sys

import bpy

ARGS = sys.argv[sys.argv.index("--") + 1 :]
OUT, ONLY = os.path.abspath(ARGS[0]), ARGS[1:]
rnd = random.Random(7)
MATS = {}


def srgb(h):
    c = [int(h[i : i + 2], 16) / 255 for i in (0, 2, 4)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c] + [1]


def material(color, glow):
    key = (color, glow)
    if key not in MATS:
        m = bpy.data.materials.new(f"{color}_{glow}")
        m.use_nodes = True
        n = next(x for x in m.node_tree.nodes if x.type == "BSDF_PRINCIPLED")
        n.inputs["Base Color"].default_value = srgb(color)
        n.inputs["Roughness"].default_value = 0.65
        if glow:
            n.inputs["Emission Color"].default_value = srgb(color)
            n.inputs["Emission Strength"].default_value = glow
        MATS[key] = m
    return MATS[key]


class Blocks:
    """Cubes regroupés par matière, puis un objet par matière dans une collection."""

    def __init__(self, name):
        self.col = bpy.data.collections.new(name)
        bpy.context.scene.collection.children.link(self.col)
        self.sets = {}

    def add(self, x, y, z, sx, sy, sz, color, glow=0.0, yaw=0.0, tilt=0.0):
        verts, faces = self.sets.setdefault((color, glow), ([], []))
        base = len(verts)
        ca, sa, ct, st = math.cos(yaw), math.sin(yaw), math.cos(tilt), math.sin(tilt)
        for dx in (-0.5, 0.5):
            for dy in (-0.5, 0.5):
                for dz in (-0.5, 0.5):
                    px, py, pz = dx * sx, dy * sy, dz * sz
                    px, pz = px * ct + pz * st, -px * st + pz * ct
                    verts.append((x + px * ca - py * sa, y + px * sa + py * ca, z + pz))
        for f in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
            faces.append([base + i for i in f])

    def finish(self):
        for (color, glow), (verts, faces) in self.sets.items():
            mesh = bpy.data.meshes.new(color)
            mesh.from_pydata(verts, [], faces)
            mesh.materials.append(material(color, glow))
            ob = bpy.data.objects.new(color, mesh)
            self.col.objects.link(ob)
            if not glow:
                b = ob.modifiers.new("b", "BEVEL")
                b.width, b.segments = 0.018, 1


def crystal(b, x, y, z, size, color, lean):
    dark = {"49e0e8": "2aa6c8", "b46cff": "7f3fd6", "ff7ad8": "c94ab0"}[color]
    for i, (w, h, c, g) in enumerate(((1.0, 1.5, dark, 0.5), (0.8, 1.0, color, 1.0), (0.5, 0.7, color, 1.6), (0.25, 0.4, "ffffff", 1.2))):
        up = (0.0, 1.2, 2.0, 2.5)[i] * size
        b.add(x + math.sin(lean) * up, y, z + math.cos(lean) * up, w * size, w * size, h * size, c, g, 0.5, lean)


def stage():
    b = Blocks("Stage")
    # Mur de la grotte : colonnes de blocs, plus claires vers le centre
    for ix in range(-34, 35):
        for iz in range(-4, 13):
            x, z = ix * 0.62, iz * 0.62
            d = math.hypot(x / 9.5, (z - 2.2) / 4.4)
            depth = 5.6 - min(d, 1.8) ** 2 * 2.6 + rnd.random() * 0.8
            c = "4a3f9a" if d < 0.45 else "3b3385" if d < 0.75 else "2c2870" if d < 1.1 else "201f58" if d < 1.5 else "171843"
            if rnd.random() < 0.12:
                c = "2f5a8f" if d < 1.1 else "1d3365"
            b.add(x, depth, z, 0.62, 1.6, 0.62, c)
    # Sol en marches, mousse et dalles
    for ix in range(-34, 35):
        for iy in range(-6, 10):
            x, y = ix * 0.62, iy * 0.62
            h = -1.7 + max(0, abs(x) - 5) * 0.16 + (rnd.random() < 0.2) * 0.14 + max(0, iy) * 0.05
            c = rnd.choice(("3f8f6a", "4ba673", "367d63")) if rnd.random() < 0.62 else rnd.choice(("5a5a96", "4c4c84"))
            b.add(x, y, h, 0.62, 0.62, 0.7, c)
    # Rochers et cristaux de chaque côté
    for side in (-1, 1):
        for x, y, z, s, c in ((5.2, 2.2, -1.0, 0.85, "49e0e8"), (6.5, 1.4, -0.9, 1.25, "b46cff"), (7.9, 2.4, -0.6, 0.9, "ff7ad8"),
                              (9.4, 1.0, -0.4, 1.3, "49e0e8"), (10.9, 2.0, 0.0, 1.5, "b46cff"), (12.6, 1.2, 0.3, 1.1, "ff7ad8")):
            x += rnd.uniform(-0.3, 0.3)
            crystal(b, side * x, y, z, s * 0.8, c, side * rnd.uniform(0.08, 0.4))
            for _ in range(5):
                q = rnd.uniform(0.35, 0.8)
                b.add(side * x + rnd.uniform(-0.9, 0.9), y - 0.5 + rnd.uniform(-0.4, 0.4), z - 0.3, q, q, q, rnd.choice(("35336e", "45438a", "3f8f6a")), 0, rnd.random())
        for i in range(9):  # stalactites
            x = side * (3.2 + i * 1.25)
            for k in range(rnd.randint(1, 4)):
                w = 0.75 - k * 0.17
                b.add(x, 2.6, 5.4 + i * 0.02 - k * 0.55, w, w, 0.6, "2a2768" if k % 2 else "353082")
    # Halo de blocs clairs derrière l'œuf
    for ix in range(-9, 10):
        for iz in range(-2, 10):
            x, z = ix * 0.62, iz * 0.62
            d = math.hypot(x / 4.6, (z - 2.0) / 3.0) + rnd.uniform(-0.12, 0.12)
            if d < 1:
                c = "a88cff" if d < 0.4 else "8468ea" if d < 0.7 else "6450c4"
                b.add(x, 1.9 + d * 1.2, z, 0.62, 0.7, 0.62, c, 0.35 * (1 - d))
    # Lueurs qui flottent
    for _ in range(80):
        x, z = rnd.uniform(-12, 12), rnd.uniform(-0.8, 4.8)
        q = rnd.choice((0.06, 0.09, 0.13))
        b.add(x, rnd.uniform(-0.5, 3), z, q, q, q, rnd.choice(("ffe9a0", "8ff4ff", "e0b0ff")), 3.0)
    b.finish()
    return b.col


def nest():
    b = Blocks("Nest")
    for r, z, h, cols in ((2.7, -1.75, 0.5, ("5a5a96", "66669f", "50508a")), (2.25, -1.3, 0.45, ("7a7ab8", "8686c2", "6e6eaa"))):
        n = int(r * 9)
        for i in range(n):  # couronnes de pierre
            a = 2 * math.pi * i / n
            b.add(math.cos(a) * r, math.sin(a) * r, z, 0.72, 0.6, h, rnd.choice(cols), 0, a + math.pi / 2)
        b.add(0, 0, z, r * 1.5, r * 1.5, h * 0.9, cols[0])
        b.add(0, 0, z, r * 1.5, r * 1.5, h * 0.88, cols[2], 0, math.pi / 4)
    for i in range(10):  # runes dorées
        a = 2 * math.pi * (i + 0.5) / 10
        b.add(math.cos(a) * 2.54, math.sin(a) * 2.54, -1.3, 0.3, 0.16, 0.2, "ffd45a", 2.2, a + math.pi / 2)
    for ring in range(4):  # brindilles et feuilles
        for i in range(34):
            a = 2 * math.pi * i / 34 + ring * 0.13 + rnd.uniform(-0.05, 0.05)
            if math.sin(a) > 0.12:
                continue  # devant seulement : l'image du nid passe par-dessus le bas de l'œuf
            r = 1.95 + ring * 0.07 - (ring == 3) * 0.12
            c = rnd.choice(("a8693a", "c4834a", "8a5230", "d99c5c"))
            b.add(math.cos(a) * r, math.sin(a) * r, -1.0 + ring * 0.2, 0.62, 0.2, 0.17, c, 0, a + math.pi / 2 + rnd.uniform(-0.4, 0.4), rnd.uniform(-0.3, 0.3))
    for i in range(26):
        a = 2 * math.pi * i / 26 + rnd.uniform(-0.1, 0.1)
        if math.sin(a) > 0.12:
            continue
        b.add(math.cos(a) * 2.15, math.sin(a) * 2.15, -0.62 + rnd.uniform(-0.3, 0.14), 0.4, 0.26, 0.1, rnd.choice(("6fce5a", "4fb04e", "93e070")), 0, a, 0.5)
    for a in (-2.4, -1.95, -1.15, -0.7):
        x, y = math.cos(a) * 2.3, math.sin(a) * 2.3
        for dx, dz in ((0.14, 0), (-0.14, 0), (0, 0.14), (0, -0.14)):
            b.add(x + dx, y - 0.1, -0.7 + dz, 0.15, 0.1, 0.15, rnd.choice(("ff9ad5", "fff0fa")))
        b.add(x, y - 0.14, -0.7, 0.13, 0.12, 0.13, "ffd45a", 1.0)
    b.finish()
    return b.col


def crack_line(a):
    """Hauteur de la fissure principale (zigzag) selon l'angle ; 0 = face avant."""
    u = (a * 2.6) % 2
    return 0.62 + 0.34 * (abs(u - 1) * 2 - 1)


def egg(part="all"):
    """part : all, top (coque du haut), bottom, cracks (lumière des fissures, face avant)."""
    b = Blocks("Egg_" + part)
    s, top, low = 0.17, 2.75, 1.65
    n = 18
    gold = {(0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)}

    def radius(z):
        k = z / (top if z > 0 else low)
        return 1.6 * math.sqrt(max(0, 1 - k * k)) * (1 - 0.1 * max(0, z) / top)

    for iz in range(-n, n + 1):
        z = iz * s
        r = radius(z)
        if r < s * 1.5:
            continue  # pas de cube isolé aux deux bouts
        for ix in range(-n, n + 1):
            for iy in range(-n, n + 1):
                x, y = ix * s, iy * s
                d = math.hypot(x, y)
                if d > r or (d < r - 0.36 and abs(iz) < 9 and radius(z + s) > d and radius(z - s) > d):
                    continue
                a = math.atan2(x, -y)
                wave = z - 0.13 * math.sin(a * 6)
                glow = 0.0
                if -0.32 < wave < 0.42:
                    c = rnd.choice(("7a4be0", "8656ea", "6f41d2"))
                    if abs(wave - 0.38) < 0.1 or abs(wave + 0.28) < 0.1:
                        c, glow = "ffd45a", 0.5
                    u = ((a + 0.55) % 1.1) - 0.55  # étoiles de la bande
                    if (round(u * 1.7 / s), round((z - 0.05) / s)) in gold and y < 0:
                        c, glow = "fff2b0", 1.2
                elif wave > 1.55:
                    c = rnd.choice(("4fd6d8", "66e2e0", "3fc4cc"))
                    if wave < 1.72:
                        c, glow = "ffd45a", 0.5
                elif wave < -1.0:
                    c = rnd.choice(("4fd6d8", "3fc4cc"))
                else:
                    c = rnd.choice(("fff0d0", "ffe6bd", "fff6e2"))
                    if rnd.random() < 0.05:
                        c = "ffc9e6"
                split = z - crack_line(a)
                if part == "cracks":
                    # Un seul cube d'épaisseur : le plus en avant de chaque colonne
                    front = y < 0 and math.hypot(x, y - s) > r
                    left = -0.55 + 0.2 * math.sin(z * 5)
                    right = 0.6 + 0.22 * math.sin(z * 4 + 1)
                    arms = (abs(x - left) <= s / 2 and -0.75 < z < 0.6) or (abs(x - right) <= s / 2 and 0.6 < z < 1.7)
                    if front and (-s * 0.5 <= split < s * 0.5 or arms):
                        b.add(x, y, z, s * 1.02, s * 1.02, s * 1.02, "ffffff", 1.0)
                    continue
                if (part == "top" and split < 0) or (part == "bottom" and split >= 0):
                    continue
                b.add(x, y, z, s, s, s, c, glow)
    b.finish()
    return b.col


def chest_parts():
    """Coffre fermé, ouvert (couvercle basculé, lumière dedans) et lumière des jointures."""
    s, w, d, hb = 0.2, 10, 6, 9  # demi-largeur, demi-profondeur et hauteur du corps, en cubes
    gold, violet = ("ffc93a", "f7b51e", "ffd866"), ("7a3fd6", "6c34c4", "8a50e6")

    def lid_height(iy):
        return round(5 * math.sqrt(max(0, 1 - (iy / (d + 1.2)) ** 2)))

    body, lid, light_, seams = [Blocks(n) for n in ("Body", "Lid", "Inside", "Seams")]
    state = rnd.getstate()
    for ix in range(-w, w + 1):
        for iy in range(-d, d + 1):
            x, y = ix * s, iy * s
            edge = abs(ix) == w or abs(iy) == d
            band = abs(ix) >= w - 1 or abs(ix) in (4, 5)
            for iz in range(hb):
                if not edge and iz > 0:
                    continue
                frame = band or iz in (0, hb - 1)
                body.add(x, y * (1.05 if frame else 1), iz * s, s, s, s, rnd.choice(gold if frame else violet))
            if not edge:
                q = 1 - 0.5 * math.hypot(ix / w, iy / d)
                light_.add(x, y, (hb - 1.6 + rnd.random() * 0.9) * s, s, s, s, "fffbe6" if q > 0.75 else "ffeaa0", 1.2)
            top = lid_height(iy)
            for iz in range(top + 1):
                if not edge and iz < top - 1:
                    continue
                frame = band or iz == 0
                lid.add(x, y * (1.05 if frame else 1), (hb + iz) * s, s, s, s, rnd.choice(gold if frame else violet))
            if iy == -d:
                seams.add(x, y - 0.1, (hb - 0.5) * s, s, s, s * (0.75 if ix % 3 else 1.3), "ffffff", 1.0)
                if abs(ix) in (3, 6) or ix == 0:
                    for k in range(1, 4):  # rais verticaux qui filtrent
                        seams.add(x, y - 0.1, (hb - 0.5 + (k if ix else -k)) * s, s * (1 - k * 0.22), s, s, "ffffff", 1.0)
    for ix in range(-2, 3):  # serrure
        for iz in range(-3, 2):
            hole = ix == 0 and iz in (-1, -2)
            lid.add(ix * s, -(d + 0.9) * s, (hb + iz) * s, s, s, s, "3a1c66" if hole else rnd.choice(gold))
    rnd.setstate(state)
    for b in (body, lid, light_, seams):
        b.finish()
    return body.col, lid.col, light_.col, seams.col


def open_lid(col):
    from mathutils import Matrix

    hinge = Matrix.Translation((0, 6 * 0.2, 9 * 0.2))
    for ob in col.objects:
        ob.matrix_world = hinge @ Matrix.Rotation(math.radians(-72), 4, "X") @ hinge.inverted()


def flat_image(name, size, alpha):
    """Image blanche dont seule la transparence varie : teintée en jeu (ImageColor3)."""
    import numpy as np

    c = (np.arange(size) + 0.5) / size * 2 - 1
    x, y = np.meshgrid(c, c)
    px = np.ones((size, size, 4), np.float32)
    px[..., 3] = np.clip(alpha(np, np.hypot(x, y), np.arctan2(y, x)), 0, 1)
    img = bpy.data.images.new(name, size, size, alpha=True)
    img.alpha_mode = "STRAIGHT"
    img.pixels.foreach_set(px.ravel())
    img.filepath_raw = os.path.join(OUT, name + ".png")
    img.file_format = "PNG"
    img.save()


def light(kind, loc, energy, color, size=3.0):
    d = bpy.data.lights.new(kind, kind)
    d.energy, d.color = energy, srgb(color)[:3]
    if kind == "AREA":
        d.size = size
    ob = bpy.data.objects.new(kind, d)
    ob.location = loc
    ob.rotation_euler = (-__import__("mathutils").Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(ob)


for ob in list(bpy.data.objects):
    bpy.data.objects.remove(ob)
cols = {"stage": stage(), "nest": nest()}
shell = rnd.getstate()
for key, part in {"egg": "all", "egg_top": "top", "egg_bottom": "bottom", "egg_cracks": "cracks"}.items():
    rnd.setstate(shell)  # mêmes couleurs dans les quatre images
    cols[key] = egg(part)
body, lid, inside, seams = chest_parts()
shown = {name: [col] for name, col in cols.items()}
shown |= {"chest": [body, lid], "chest_glow": [seams], "chest_open": [body, inside, lid]}
light("AREA", (-5, -9, 9), 1300, "fff0d8", 5)
light("AREA", (7, -6, 4), 420, "8fc8ff", 4)
light("AREA", (1.5, -14, 3), 900, "fff4e4", 6)
light("AREA", (0, 3.5, 8), 700, "c8a0ff", 5)
sc = bpy.context.scene
w = bpy.data.worlds.new("w")
sc.world = w
w.use_nodes = True
bg = next(x for x in w.node_tree.nodes if x.type == "BACKGROUND")
bg.inputs[0].default_value, bg.inputs[1].default_value = srgb("8890d8"), 0.45
sc.view_settings.view_transform = "Standard"
sc.render.image_settings.file_format = "PNG"
sc.render.image_settings.color_mode = "RGBA"
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
sc.collection.objects.link(cam)
sc.camera = cam
cam.data.type = "ORTHO"
cam.rotation_euler = (math.radians(80), 0, 0)
for eng in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
    try:
        sc.render.engine = eng
        break
    except TypeError:
        pass
# nom : largeur, hauteur, échelle de la caméra, hauteur visée, inclinaison
EGG = (384, 512, 4.8, 0.55, 80)
CHEST = (512, 512, 6.4, 1.7, 68)
VIEWS = {
    "stage": (1024, 320, 21.0, 1.35, 80),
    "nest": (512, 256, 6.6, -1.2, 80),
    **{k: EGG for k in ("egg", "egg_top", "egg_bottom", "egg_cracks")},
    **{k: CHEST for k in ("chest", "chest_glow", "chest_open")},
}
every = {col for group in shown.values() for col in group}
for name, (rw, rh, scale, z, angle) in VIEWS.items():
    if ONLY and name not in ONLY:
        continue
    if name == "chest_open":
        open_lid(lid)
    for col in every:
        col.hide_render = col not in shown[name]
    sc.render.film_transparent = name != "stage"
    sc.render.resolution_x, sc.render.resolution_y = rw, rh
    cam.data.ortho_scale = scale
    a = math.radians(angle)
    cam.rotation_euler = (a, 0, 0)
    cam.location = (0, -20 * math.sin(a), z + 20 * math.cos(a))
    sc.render.filepath = os.path.join(OUT, name + ".png")
    bpy.ops.render.render(write_still=True)
if not ONLY or "glow" in ONLY:
    flat_image("glow", 256, lambda np, d, a: np.clip(1 - d, 0, 1) ** 2.2)
if not ONLY or "rays" in ONLY:
    # Rayons de largeurs inégales, qui s'éteignent vers le bord
    flat_image("rays", 512, lambda np, d, a: np.clip((np.cos(a * 12) * 0.6 + np.cos(a * 5 + 1) * 0.4) * 5 + 0.2, 0, 1)
               * np.clip(1 - d, 0, 1) ** 1.1 * np.clip(d * 6, 0, 1))
