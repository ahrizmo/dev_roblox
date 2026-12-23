"""Cristalou (familier Légendaire) : loup de cristal irisé, crinière et queue en gemmes.

  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\pets\\build_cristalou.py -- --out assets\\pets\\cristalou
"""

import os
import random
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pet_kit import cube, finish, gem, mk, vk  # noqa: E402

HEX = {"lav": "c3b9e0", "lav_dk": "a79bcf", "edge": "e6defa", "ink": "1c1a24", "in_ear": "8c78bc", "in_pink": "c79ac8", "pale": "d6cdec"}
GLOW = {"eye": ("9fd4fa", 0.7), "eye_wh": ("ffffff", 0.8), "eye_dk": ("5f9fd8", 0.8)}
mk.setup("Cristalou", HEX, GLOW, px_height=495, height=2.4, texel=0.05, seed=5)
rnd = random.Random(3)
mk.group("Torso_Grp", (0, 0, 190))
mk.group("Head_Grp", (0, -120, 270))
mk.group("Tail_Grp", (0, 155, 245))
for s, sx in (("L", 1), ("R", -1)):
    mk.group(f"LegF{s}_Grp", (70 * sx, -100, 195))
    mk.group(f"LegB{s}_Grp", (70 * sx, 110, 200))

IRIS = ["eeb0e4", "f3ebbc", "a8e8e4", "c3b0f0", "f2c4e2", "b4dcf6", "d9c4f4"]
WARM = ["cf9cf0", "f2b6da", "f5e6bc", "c8a8f2", "eee8ff"]
ICE = ["dfe6ff", "b9d4f6", "e9dcfb", "c9e6f8", "f6f8ff"]


def holo(name, force):
    """Peau irisée : grands carrés pastel sur fond lavande, projetés en pixels."""
    n = 64
    rs = np.random.RandomState(11)
    a = np.ones((n, n, 4), np.float32)
    a[:, :, :3] = mk.hexof("lav")
    for _ in range(150):
        w, h = rs.randint(2, 9), rs.randint(2, 9)
        x, y = rs.randint(n), rs.randint(n)
        c = mk.mix("lav", ("a9cdea", "cdb4ea", "aebde8", "dccdf2", "b4a6dc", "e6b9e0", "f0e6b4")[rs.choice(7, p=[.2, .2, .2, .17, .15, .05, .03])], force)
        for i in range(w):
            for j in range(h):
                a[(y + j) % n, (x + i) % n, :3] = c
    im = bpy.data.images.new("px_" + name, n, n)
    im.pixels.foreach_set(a.ravel())
    im.pack()
    m = vk.mat("lav").copy()
    m.name = name
    t = next(q for q in m.node_tree.nodes if q.type == "TEX_IMAGE")
    t.image = im
    mp = next(q for q in m.node_tree.nodes if q.type == "MAPPING")
    mp.inputs["Scale"].default_value = (1 / (0.05 * n),) * 3
    next(q for q in m.node_tree.nodes if q.type == "BSDF_PRINCIPLED").inputs["Roughness"].default_value = 0.4
    vk.MATS[name] = m


holo("holo", 0.75)
holo("holo_face", 0.35)  # tête presque unie


def skin(objs):
    """Arêtes chanfreinées plus claires, comme le liseré des planches."""
    for o in objs:
        me = o.data
        me.materials.append(vk.mat("edge"))
        big = max(p.area for p in me.polygons)
        for p in me.polygons:
            if p.area < big * 0.1:
                p.material_index = 1


def slab(name, prof, x0, x1, grp, ch=6, sym=False):
    """Volume de cristal : profil convexe (y, z) extrudé de x0 à x1, bords chanfreinés."""
    cy, cz = np.mean([p[0] for p in prof]), np.mean([p[1] for p in prof])
    pts = []
    for y, z in prof:
        d = max(1.0, np.hypot(y - cy, z - cz))
        yi, zi = y - (y - cy) / d * ch, z - (z - cz) / d * ch
        pts += [(x0 + ch, y, z), (x1 - ch, y, z), (x0, yi, zi), (x1, yi, zi)]
    skin(mk.hull(name, pts, "lav", grp, glow="holo_face" if grp == "Head_Grp" else "holo", sym=sym))


# corps et pattes
slab("Barrel", [(-150, 262), (-60, 276), (150, 268), (168, 240), (160, 150), (60, 124), (-120, 118), (-165, 170)], -76, 76, "Torso_Grp")
slab("Neck", [(-190, 250), (-150, 330), (-70, 330), (-50, 250), (-70, 170), (-160, 150)], -80, 80, "Torso_Grp")
slab("Belly", [(-110, 130), (40, 130), (20, 112), (-90, 112)], -52, 52, "Torso_Grp")
LF, LB = "LegF{s}_Grp", "LegB{s}_Grp"
slab("Shoulder", [(-150, 200), (-110, 216), (-62, 204), (-52, 150), (-86, 60), (-160, 60)], 34, 106, LF, sym=True)
slab("Shin", [(-156, 80), (-84, 80), (-92, 14), (-158, 14)], 36, 104, LF, sym=True)
slab("Paw", [(-180, 34), (-168, 44), (-92, 44), (-90, 0), (-180, 0)], 34, 106, LF, ch=5, sym=True)
slab("Thigh", [(46, 230), (80, 250), (140, 248), (164, 226), (162, 140), (116, 110), (62, 136), (46, 180)], 36, 108, LB, sym=True)
slab("Hock", [(96, 142), (160, 156), (194, 122), (184, 30), (130, 30), (128, 92)], 38, 104, LB, sym=True)
slab("PawB", [(76, 34), (88, 46), (178, 46), (184, 0), (76, 0)], 36, 106, LB, ch=5, sym=True)
for g, y in ((LF, -181), (LB, 75)):
    for x in (58, 82):
        cube(f"Toe{y}{x}", (x, y, 15), (3, 4, 28), "lav_dk", g, ch=0, sym=True)

# tête
G = "Head_Grp"
slab("Skull", [(-276, 372), (-250, 396), (-130, 404), (-88, 380), (-84, 250), (-120, 226), (-270, 230)], -112, 112, G, ch=12)
slab("Jaw", [(-262, 270), (-120, 270), (-130, 212), (-250, 212)], -92, 92, G, ch=10)
slab("Snout", [(-332, 284), (-268, 302), (-250, 226), (-326, 222)], -48, 48, G, ch=5)
slab("Chin", [(-318, 226), (-250, 226), (-254, 206), (-312, 206)], -42, 42, G, ch=4)
cube("Nose", (0, -334, 274), (56, 18, 32), "ink", G)
cube("NoseB", (0, -333, 253), (32, 12, 16), "ink", G, ch=0)
cube("NoseC", (0, -332, 238), (9, 8, 20), "ink", G, ch=0)
cube("Mouth", (0, -330, 226), (66, 8, 8), "ink", G, ch=0)
cube("MouthS", (47, -296, 225), (6, 66, 8), "ink", G, ch=0, sym=True)
cube("MouthE", (49, -262, 233), (6, 10, 16), "ink", G, ch=0, sym=True)
Y = -278
for i, (x, z, w, h, c) in enumerate(((68, 338, 60, 14, "ink"), (44, 317, 13, 44, "ink"), (92, 317, 13, 44, "ink"), (103, 326, 12, 11, "ink"),
                                     (68, 296, 44, 5, "lav_dk"), (72, 366, 52, 12, "lav_dk"))):
    cube(f"Lid{i}", (x, Y, z), (w, 6, h), c, G, ch=0, sym=True)
cube("Iris", (68, Y + 1, 315), (44, 6, 34), "ink", G, ch=0, sym=True, glow="eye")
cube("IrisDk", (68, Y - 1, 327), (44, 5, 9), "ink", G, ch=0, sym=True, glow="eye_dk")
cube("Shine", (62, Y - 2, 312), (18, 5, 20), "ink", G, ch=0, sym=True, glow="eye_wh")

# oreilles : pyramide creuse, pointe irisée
for o in mk.hull("Ear", [(118, -168, 350), (120, -112, 350), (36, -160, 396), (40, -112, 396), (122, -166, 440), (122, -118, 440), (64, -160, 446),
                         (66, -120, 446), (88, -140, 497)], "lav", G, glow="holo", sym=True):
    o.data.materials.append(vk.mat("edge"))
mk.hull("EarIn", [(108, -169, 372), (54, -166, 398), (110, -170, 432), (72, -165, 436), (88, -156, 460), (84, -150, 410)], "in_ear", G, sym=True)
mk.hull("EarPink", [(102, -173, 380), (66, -170, 398), (102, -173, 420), (84, -170, 440), (86, -160, 410)], "in_pink", G, sym=True)
for i, (z, c) in enumerate(((364, "9cdcdc"), (386, "e2a4e0"), (408, "f0e4b4"), (430, "b4e4ec"))):
    cube(f"EarBand{i}", (121, -140, z), (5, 44, 21), c, G, ch=0, sym=True)
gem("Crown", (0, -170, 392), (0, 0.15, 1), 56, 58, ICE, G, sides=6)
for i, (p, d, L, w) in enumerate((((100, -190, 304), (1, -0.1, 0.12), 54, 58), ((100, -185, 262), (1, -0.1, -0.15), 46, 52), ((104, -150, 330), (1, 0.4, 0.35), 40, 44),
                                  ((100, -140, 284), (1, 0.7, 0), 52, 54), ((96, -150, 240), (0.8, 0.5, -0.5), 48, 46))):
    gem(f"Cheek{i}", p, d, L, w, ICE, G, spin=i, sym=True)

# plastron et crinière
G = "Torso_Grp"
A = [(-60, -204, 206), (0, -224, 214), (60, -204, 206), (54, -208, 150), (0, -196, 64), (-54, -208, 150), (0, -238, 146)]
B = [(-50, -160, 206), (50, -160, 206), (0, -160, 96)]
bib = mk.hull("Bib", A + B, "c9b6ee", G, glow="holo")[0].data
bib.materials.clear()
for i, c in enumerate(("e8a6e0", "a0dce0", "f0dcae", "c4acf0", "b0d0f0")):
    vk.S["hex"][f"bib{i}"] = c
    bib.materials.append(vk.mat(f"bib{i}"))
for i, p in enumerate(bib.polygons):
    p.material_index = i % 5
for i, (p, d, L, w) in enumerate((
    ((76, -168, 200), (0.5, -0.5, -0.6), 74, 48), ((88, -140, 236), (0.75, -0.3, -0.5), 70, 52), ((84, -120, 290), (0.9, 0, 0.1), 56, 54),
    ((80, -76, 262), (0.85, 0.3, -0.2), 68, 72), ((78, -30, 252), (0.75, 0.75, 0.1), 74, 54), ((78, -30, 226), (0.8, 0.4, -0.4), 50, 42),
    ((70, -92, 300), (0.75, 0.35, 0.65), 86, 58), ((48, -60, 280), (0.5, 0.45, 0.85), 124, 62), ((50, -6, 266), (0.45, 0.7, 0.62), 96, 48),
)):
    gem(f"Mane{i}", p, d, L, w, IRIS if i % 3 else WARM, G, spin=i * 0.7, sym=True)
for i, (y, z, L, w, dy) in enumerate(((-96, 316, 104, 58, 0.22), (-52, 276, 158, 76, 0.55), (4, 264, 112, 62, 0.8), (54, 262, 82, 48, 1.0))):
    gem(f"Ridge{i}", (0, y, z), (0, dy, 1), L, w, WARM if i % 2 else IRIS, G, spin=i * 0.4)
gem("KneeBud", (104, -120, 58), (1, -0.1, 0.2), 16, 20, ICE, LF, sym=True)

# queue : grappe de cristaux de glace
G = "Tail_Grp"
for i, (p, d, L, w) in enumerate((
    ((0, 145, 262), (0, 1, -0.25), 110, 62), ((4, 210, 244), (0.05, 1, -0.15), 100, 76), ((8, 262, 228), (0.1, 0.75, 0.9), 150, 70), ((-6, 236, 246), (-0.3, 0.25, 1), 84, 46),
    ((10, 280, 226), (0.15, 1, 0.12), 96, 54), ((6, 262, 212), (0.1, 0.8, -0.65), 92, 48), ((-4, 220, 226), (-0.1, 0.45, -1), 84, 44),
    ((14, 240, 230), (1, 0.5, 0.1), 74, 40), ((-14, 240, 230), (-1, 0.5, 0.05), 74, 40), ((16, 270, 236), (0.8, 0.7, 0.7), 78, 38), ((-10, 270, 222), (-0.7, 0.7, -0.6), 72, 36),
    ((-14, 262, 240), (-0.8, 0.7, 0.6), 72, 36), ((0, 180, 232), (0.6, 0.6, -0.7), 54, 34), ((0, 180, 232), (-0.6, 0.6, -0.7), 54, 34),
)):
    gem(f"Tail{i}", p, d, L, w, ICE, G, spin=i * 0.9)
vk.ground()
finish("cristalou")
