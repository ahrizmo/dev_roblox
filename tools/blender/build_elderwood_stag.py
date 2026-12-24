"""Elderwood-Stag (Légendaire) : cerf de bois vivant couvert de feuillage, runes dorées, ramure fleurie et lucioles.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_elderwood_stag.py -- --out assets\\monsters\\elderwood_stag [--norender] [--noanim]
Animations (48 images chacune) : Move (galop bondissant, traînée de pétales), Idle (tête fière, ramure qui ondule,
lucioles en orbite), Hook (se cabre, secoue sa ramure, explosion de pétales, puis tiré), Attack (frappe du sabot,
racines lumineuses, coup de tête circulaire).
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_kit as vk  # noqa: E402
from voxel_kit import box, chain, group, k, km  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/elderwood_stag")

HEX = {
    "bark": "6a4428",
    "bark_dk": "4a2e1a",
    "bark_lt": "8a5c36",
    "tan": "a77e54",
    "leaf": "4e8a2a",
    "leaf_lt": "76ae3c",
    "leaf_dk": "35661f",
    "hoof": "3a2414",
    "antler": "5c3b22",
    "antler_dk": "45291a",
    "pink": "f2a4c4",
    "pink_dk": "d27ca2",
    "nose": "2a1a10",
}
GLOW = {
    "rune": ("ffd24a", 2.4),
    "eye": ("45e8e0", 2.0),
    "flower": ("66f0e8", 2.0),
    "flower_core": ("fff6c0", 2.0),
    "firefly": ("ffe680", 4.0),
    "fx_petal": ("f8b4d2", 0.9),
    "fx_root": ("c8ff6a", 2.4),
}
vk.setup("ElderwoodStag", HEX, GLOW, texel=0.06, seed=41)
rnd = random.Random(9)

group("Torso_Grp", (0, 0, 2.4))
group("Head_Grp", (0, -1.0, 2.75))
group("Fireflies_Grp", (0, -1.4, 4.9), "Head_Grp")
group("LegFL_Grp", (0.3, -0.85, 2.05))
group("LegFR_Grp", (-0.3, -0.85, 2.05))
group("LegBL_Grp", (0.3, 1.0, 2.05))
group("LegBR_Grp", (-0.3, 1.0, 2.05))
group("Tail_Grp", (0, 1.35, 2.75))

# ---------------- CORPS ----------------
G = "Torso_Grp"
box("Body", (0, 0.1, 2.42), (0.98, 2.3, 0.9), "bark", G)
box("Chest", (0, -0.85, 2.45), (1.06, 0.75, 1.12), "bark", G)
box("Rump", (0, 1.0, 2.46), (1.0, 0.7, 1.0), "bark_dk", G)
box("Belly", (0, 0.1, 1.96), (0.8, 1.6, 0.12), "tan", G)
# couverture de feuilles sur le dos et les épaules (paliers)
for i in range(16):
    y = -1.1 + i * 0.16
    w = 1.04 + 0.06 * math.sin(i)
    box(f"BackLeaf{i}", (0, y, 2.9 + (0.05 if i % 2 else 0)), (w, 0.2, 0.12),
        ("leaf", "leaf_lt", "leaf_dk")[i % 3], G)
for side in (1, -1):
    for i in range(9):
        y = -1.05 + i * 0.28
        drop = 0.35 + 0.12 * math.sin(i * 1.7)
        box(f"FlankLeaf{'L' if side > 0 else 'R'}{i}", (0.52 * side, y, 2.86 - drop / 2), (0.06, 0.24, drop),
            ("leaf", "leaf_dk", "leaf_lt")[i % 3], G, bevel=0.0)
# poitrail feuillu qui retombe
for i, (x, z, h) in enumerate(((0, 2.1, 0.6), (0.25, 2.2, 0.5), (-0.25, 2.2, 0.5), (0.12, 1.92, 0.3),
                               (-0.12, 1.95, 0.32))):
    box(f"ChestLeaf{i}", (x, -1.24, z), (0.24, 0.1, h), ("leaf", "leaf_lt", "leaf_dk")[i % 3], G)
# runes dorées : traits en diagonale sur les flancs et V sur le poitrail
for side in (1, -1):
    s = "L" if side > 0 else "R"
    for i, (y, z, a, ln) in enumerate(((-0.75, 2.4, 35, 0.4), (-0.35, 2.35, -30, 0.36), (0.1, 2.38, 40, 0.42),
                                       (0.55, 2.32, -35, 0.38), (0.95, 2.4, 30, 0.34))):
        box(f"Rune{s}{i}", (0.505 * side, y, z), (0.03, 0.06, ln), "rune", G, rot=(a, 0, 0), bevel=0.0)
for i, (x, z, a) in enumerate(((0.16, 2.5, -30), (-0.16, 2.5, 30), (0.0, 2.3, 0))):
    box(f"ChestRune{i}", (x, -1.225, z), (0.06, 0.03, 0.34 if i < 2 else 0.2), "rune", G, rot=(0, a, 0), bevel=0.0)

# ---------------- COU ET TÊTE ----------------
G = "Head_Grp"
chain("Neck", [(0, -1.0, 2.6), (0, -1.2, 3.1), (0, -1.38, 3.6)], [0.62, 0.54], "bark", G)
for i, z in enumerate((2.85, 3.1, 3.35, 3.55)):
    box(f"NeckMane{i}", (0, -1.42 + i * -0.03 + 0.1, z), (0.6, 0.12, 0.3), ("leaf", "leaf_lt")[i % 2], G,
        rot=(-20, 0, 0))
box("Head", (0, -1.5, 3.86), (0.62, 0.72, 0.58), "bark", G)
box("Crown", (0, -1.45, 4.18), (0.5, 0.5, 0.1), "leaf", G)
box("Muzzle", (0, -1.95, 3.72), (0.42, 0.5, 0.38), "tan", G)
box("Nose", (0, -2.2, 3.78), (0.26, 0.04, 0.16), "nose", G, bevel=0.0)
box("Chin", (0, -1.9, 3.52), (0.34, 0.36, 0.08), "bark_dk", G)
box("Blaze", (0, -1.86, 3.98), (0.2, 0.36, 0.06), "tan", G)
box("Eye", (0.31, -1.72, 3.95), (0.04, 0.14, 0.1), "eye", G, sym=True, bevel=0.0)
box("EyeFront", (0.22, -1.86, 3.95), (0.1, 0.04, 0.08), "eye", G, sym=True, bevel=0.0)
box("Ear", (0.45, -1.42, 4.08), (0.34, 0.12, 0.16), "bark", G, rot=(0, -25, 0), sym=True)
box("EarIn", (0.45, -1.49, 4.08), (0.22, 0.03, 0.08), "tan", G, rot=(0, -25, 0), sym=True, bevel=0.0)

# ramure : arbre ramifié, miroir
A = "antler"
chain("Beam", [(0.2, -1.45, 4.18), (0.5, -1.4, 4.6), (0.9, -1.3, 5.0), (1.35, -1.2, 5.3), (1.7, -1.15, 5.38)],
      [0.2, 0.17, 0.14, 0.11], A, G, sym=True)
chain("TineA", [(0.5, -1.4, 4.6), (0.48, -1.62, 5.05), (0.55, -1.7, 5.35)], [0.12, 0.09], "antler_dk", G, sym=True)
chain("TineB", [(0.9, -1.3, 5.0), (0.88, -1.4, 5.5), (0.95, -1.45, 5.8)], [0.12, 0.09], A, G, sym=True)
chain("TineC", [(1.35, -1.2, 5.3), (1.5, -1.3, 5.7)], 0.09, "antler_dk", G, sym=True)
chain("TineD", [(0.7, -1.35, 4.8), (1.0, -1.15, 4.75), (1.25, -1.05, 4.9)], [0.1, 0.08], A, G, sym=True)
LEAF_CLUSTERS = [(0.55, -1.7, 5.35, 0.42), (0.95, -1.45, 5.8, 0.48), (1.5, -1.3, 5.7, 0.44), (1.7, -1.15, 5.4, 0.4),
                 (1.25, -1.05, 4.92, 0.36), (1.1, -1.35, 5.3, 0.4), (0.72, -1.55, 5.05, 0.3)]
for i, (x, y, z, s) in enumerate(LEAF_CLUSTERS):
    box(f"Foliage{i}", (x, y, z), (s, s * 0.8, s * 0.7), ("leaf", "leaf_lt", "leaf_dk")[i % 3], G, sym=True)
    box(f"FoliageTop{i}", (x + 0.05, y + 0.04, z + s * 0.38), (s * 0.6, s * 0.5, s * 0.2), "leaf_lt", G, sym=True)
FLOWERS = [(0.95, -1.7, 5.82, "pink"), (1.55, -1.52, 5.72, "flower"), (0.58, -1.9, 5.38, "flower"),
           (1.75, -1.35, 5.45, "pink"), (1.3, -1.25, 4.95, "pink"), (1.15, -1.56, 5.32, "flower")]
for i, (x, y, z, m) in enumerate(FLOWERS):
    box(f"Petal{i}a", (x, y, z), (0.24, 0.06, 0.08), m, G, sym=True, bevel=0.0)
    box(f"Petal{i}b", (x, y, z), (0.08, 0.06, 0.24), m, G, sym=True, bevel=0.0)
    box(f"FlowerCore{i}", (x, y - 0.02, z), (0.07, 0.05, 0.07), "flower_core" if m == "pink" else "pink_dk", G,
        sym=True, bevel=0.0)
# lucioles (tournent autour de la ramure)
F = "Fireflies_Grp"
for i in range(10):
    a = i / 10 * math.tau
    r = 1.2 + 0.5 * (i % 2)
    box(f"Firefly{i}", (math.cos(a) * r, -1.4 + math.sin(a) * 0.5, 4.9 + 0.35 * math.sin(a * 2)),
        (0.07, 0.07, 0.07), "firefly", F, bevel=0.0)

# ---------------- PATTES ----------------
for key, (x, y), back in (("FL", (0.3, -0.85), False), ("FR", (-0.3, -0.85), False),
                          ("BL", (0.3, 1.0), True), ("BR", (-0.3, 1.0), True)):
    G = f"Leg{key}_Grp"
    up = (0.38, 0.5, 0.75) if back else (0.32, 0.36, 0.7)
    box(f"Thigh{key}", (x, y, 1.72), up, "bark", G)
    box(f"Shin{key}", (x, y + (0.06 if back else 0), 0.86), (0.2, 0.22, 1.1), "bark_dk" if back else "bark", G)
    box(f"Moss{key}", (x, y + (0.06 if back else 0), 0.42), (0.26, 0.28, 0.12), "leaf", G)
    box(f"Hoof{key}", (x, y + (0.04 if back else -0.02), 0.09), (0.26, 0.32, 0.18), "hoof", G)
    box(f"LegLeaf{key}", (x + 0.1 * (1 if x > 0 else -1), y, 1.95), (0.14, 0.4, 0.3), "leaf_lt", G)

# ---------------- QUEUE (touffe de feuilles) ----------------
G = "Tail_Grp"
for i, (x, y, z, m) in enumerate(((0, 1.45, 2.62, "leaf"), (0.1, 1.55, 2.48, "leaf_lt"), (-0.1, 1.52, 2.45, "leaf_dk"),
                                  (0, 1.6, 2.3, "leaf"))):
    box(f"Tail{i}", (x, y, z), (0.22, 0.2, 0.34), m, G, rot=(-30, 0, 0))

vk.ground()

# ---------------- EFFETS ----------------
petals = vk.fx_burst("FX_Petals", (0, 0.8, 2.0), 16, 0.1, "fx_petal", radius=1.1, spread_z=0.8, seed=1)
petals2 = vk.fx_burst("FX_Petals2", (0, -1.4, 4.8), 22, 0.11, "fx_petal", radius=1.6, spread_z=0.8, seed=2)
glowpet = vk.fx_burst("FX_GlowPetals", (0, -1.4, 5.0), 14, 0.09, "flower", radius=1.4, spread_z=0.6, seed=3)
roots = vk.group("FX_Roots", (0, -1.4, 0.0), fx=True)
roots["hidden"] = True
roots["base_scale"] = [1.0, 1.0, 1.0]
for i in range(9):
    a = i / 9 * math.tau
    r = 0.5 + 0.5 * (i % 3) / 2
    h = 0.6 + 0.3 * (i % 2)
    box(f"FX_Root{i}", (math.cos(a) * r, -1.4 + math.sin(a) * r, h / 2), (0.12, 0.12, h), "fx_root", "FX_Roots",
        rot=(math.sin(a) * 25, -math.cos(a) * 25, 0), bevel=0.0)
roots.scale = (0, 0, 0)

LEGS_F = ("LegFL_Grp", "LegFR_Grp")
LEGS_B = ("LegBL_Grp", "LegBR_Grp")
root = vk.S["root"]
REST = tuple(root.location)

# Move : galop bondissant (2 bonds) : il semble flotter au sommet de chaque foulée
for f0 in (0, 24):
    for f, z, p, fr, br in ((0, 0, 0, 30, -25), (5, 0.2, -6, -10, 35), (10, 0.75, -2, -45, 25), (14, 0.9, 4, -40, -20),
                            (18, 0.45, 8, 20, -35), (22, 0.05, 2, 30, -25)):
        if f0 + f > 46:
            continue
        k(root, "Move", f0 + f, loc=(0, 0, z), rot=(p, 0, 0))
        for leg in LEGS_F:
            k(leg, "Move", f0 + f, rot=(fr, 0, 0))
        for leg in LEGS_B:
            k(leg, "Move", f0 + f, rot=(br, 0, 0))
k(root, "Move", 47, loc=(0, 0, 0), rot=(0, 0, 0))
for f in range(0, 47, 6):
    k("Head_Grp", "Move", f, rot=(-5 + 5 * math.sin(f / 24 * math.tau), 0, 0))
vk.fx_pop(petals, "Move", 10, 26, grow=1.6, rise=(0, 1.0, -0.6), spin=(0, 0, 40))
vk.fx_pop(petals, "Move", 30, 46, grow=1.6, rise=(0, 1.0, -0.6), spin=(0, 0, -40))
for f in range(0, 47, 4):
    k("Fireflies_Grp", "Move", f, rot=(0, 0, f * 7.5), interp="LINEAR")

# Idle : tête dressée, ramure qui ondule au vent, lucioles en orbite
for f, x, y in ((0, 0, 0), (8, -8, 2), (18, -8, -3), (28, -7, 3), (38, -8, -2), (47, 0, 0)):
    k("Head_Grp", "Idle", f, rot=(x, y, 0))
for f in range(0, 48, 4):
    k("Fireflies_Grp", "Idle", min(f, 47), rot=(0, 0, min(f, 47) * 7.5), interp="LINEAR")
for f, z in ((0, 0), (12, 0.02), (24, 0), (36, 0.02), (47, 0)):
    k("Torso_Grp", "Idle", f, loc=(0, 0, z))
for f, s in ((0, 2.0), (12, 3.2), (24, 2.0), (36, 3.2), (47, 2.0)):
    km("flower", "Idle", f, s)

# Hook : se cabre sur les pattes arrière, pattes avant qui battent, ramure secouée, pétales lumineux, puis tiré
HIND = (0, 1.0, 0.0)
for f, a, y in ((0, 0, 0), (8, -32, 0), (14, -38, 0.1), (20, -34, 0.05), (26, -38, 0.1), (32, -20, -0.3),
                (38, -5, -0.8), (44, 0, -1.2), (47, 0, 0)):
    off = vk.pivot_offset((a, 0, 0), HIND, REST)
    k(root, "Hook", f, loc=(off[0], off[1] + y, off[2]), rot=(a, 0, 0))
for f in range(8, 32, 3):
    a = -45 if (f // 3) % 2 else 10
    k("LegFL_Grp", "Hook", f, rot=(a, 0, 0))
    k("LegFR_Grp", "Hook", f, rot=(-35 - a, 0, 0))
for leg in LEGS_F:
    k(leg, "Hook", 36, rot=(0, 0, 0))
for leg in LEGS_B:
    k(leg, "Hook", 8, rot=(20, 0, 0))
    k(leg, "Hook", 32, rot=(20, 0, 0))
    k(leg, "Hook", 38, rot=(0, 0, 0))
for f, y in ((8, 0), (12, 16), (15, -16), (18, 16), (21, -16), (24, 14), (27, -12), (30, 0)):
    k("Head_Grp", "Hook", f, rot=(10, y, 0))
k("Head_Grp", "Hook", 36, rot=(0, 0, 0))
vk.fx_pop(petals2, "Hook", 12, 30, grow=2.4, rise=(0, 0.8, 0.6), spin=(0, 0, 70))
vk.fx_pop(glowpet, "Hook", 16, 32, grow=2.2, rise=(0, 0.6, 0.8), spin=(0, 0, -60))

# Attack : lève et abat le sabot avant, racines lumineuses, puis grand coup de tête circulaire
for f, a in ((0, 0), (6, -55), (10, -60), (13, 8), (16, 0)):
    k("LegFL_Grp", "Attack", f, rot=(a, 0, 0))
for f, p, z in ((0, 0, 0), (6, -5, 0.1), (13, 3, 0), (20, 0, 0)):
    k(root, "Attack", f, rot=(p, 0, 0), loc=(0, 0, z))
roots_pop = (13, 34)
k(roots, "Attack", roots_pop[0] - 1, scl=(0, 0, 0), interp="CONSTANT")
k(roots, "Attack", roots_pop[0], scl=(1, 1, 0.05))
k(roots, "Attack", roots_pop[0] + 5, scl=(1.1, 1.1, 1.2))
k(roots, "Attack", roots_pop[1] - 4, scl=(1.2, 1.2, 1.0))
k(roots, "Attack", roots_pop[1], scl=(1.3, 1.3, 0.05), interp="CONSTANT")
k(roots, "Attack", roots_pop[1] + 1, scl=(0, 0, 0))
for f, x, z in ((16, 0, 0), (20, 22, 0), (24, 22, -35), (29, 18, 0), (34, 22, 35), (39, 8, 0), (44, 0, 0)):
    k("Head_Grp", "Attack", f, rot=(x, 0, z))
for f, s in ((0, 2.4), (13, 6.0), (30, 6.0), (40, 2.4)):
    km("rune", "Attack", f, s)

vk.finalize_anim()
vk.studio()
if RENDER:
    vk.render_views(OUT, ("front", "side", "back", "front34"))
if ANIM:
    vk.anim_sheet(OUT)
vk.save(OUT, "elderwood_stag.blend")
