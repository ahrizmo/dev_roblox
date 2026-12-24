"""Rune-Owl (Rare) : hibou d'écorce couvert de mousse, ailes de feuilles, runes cyan lumineuses.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_rune_owl.py -- --out assets\\monsters\\rune_owl [--norender] [--noanim]
Animations (48 images chacune, à la suite) : Move (vol stationnaire puis bond), Idle (tête qui pivote par saccades,
runes qui pulsent), Hook (battements frénétiques, feuilles perdues), Attack (ailes déployées, éclat runique).
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_kit as vk  # noqa: E402
from voxel_kit import box, chain, group, k, km  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/rune_owl")

HEX = {
    "bark": "4a3a2d",
    "bark_dk": "33271e",
    "bark_lt": "6a5542",
    "face": "8c7a60",
    "moss": "5a8a2c",
    "moss_lt": "84b23c",
    "leaf_dk": "24543c",
    "leaf": "2f7048",
    "leaf_lt": "4c9658",
    "teal": "2e8c86",
    "claw": "2a2a30",
    "beak": "3c3c44",
    "pupil": "141414",
}
GLOW = {
    "rune": ("49f0c8", 1.8),
    "eye": ("ffa21a", 0.8),
    "shine": ("fff6dc", 1.0),
    "fx_leaf": ("6af0b0", 1.6),
    "fx_rune": ("4ff0e0", 2.2),
}
vk.setup("RuneOwl", HEX, GLOW, texel=0.05, seed=21)

group("Torso_Grp")
group("Legs_Grp")
group("Head_Grp", (0, 0, 1.22))
group("Eyes_Grp", (0, -0.68, 1.62), "Head_Grp")
group("WingL_Grp", (0.74, 0.0, 1.22))
group("WingR_Grp", (-0.74, 0.0, 1.22))
group("Tail_Grp", (0, 0.6, 0.55))

# ---------------- CORPS (écorce) ----------------
G = "Torso_Grp"
box("Body", (0, 0.02, 0.76), (1.48, 1.2, 1.04), "bark", G)
box("BodyLow", (0, 0.02, 0.3), (1.28, 1.04, 0.14), "bark_dk", G)
box("Chest", (0, -0.6, 0.78), (1.0, 0.04, 0.86), "bark_lt", G, bevel=0.0)
# runes du torse : barres affleurantes
RUNES = [
    (-0.22, 0.98, 0.05, 0.3), (-0.12, 1.06, 0.18, 0.05), (-0.12, 0.88, 0.18, 0.05),
    (0.18, 0.98, 0.05, 0.3), (0.28, 1.04, 0.15, 0.05), (0.1, 0.84, 0.15, 0.05),
    (-0.3, 0.62, 0.05, 0.26), (-0.2, 0.62, 0.15, 0.05), (-0.1, 0.52, 0.05, 0.2),
    (0.02, 0.64, 0.05, 0.3), (0.22, 0.6, 0.05, 0.22), (0.32, 0.7, 0.15, 0.05),
    (0.0, 0.4, 0.3, 0.05), (-0.12, 0.34, 0.05, 0.12), (0.12, 0.34, 0.05, 0.12),
]
for i, (x, z, w, h) in enumerate(RUNES):
    box(f"Rune{i}", (x, -0.625, z), (w, 0.03, h), "rune", G, bevel=0.0)
BACK_RUNES = [(0, 0.98, 0.18, 0.05), (0, 0.9, 0.05, 0.2), (-0.25, 0.7, 0.05, 0.25), (0.25, 0.66, 0.05, 0.2),
              (0, 0.55, 0.24, 0.05), (0.1, 0.45, 0.05, 0.16)]
for i, (x, z, w, h) in enumerate(BACK_RUNES):
    box(f"BackRune{i}", (x, 0.625, z), (w, 0.03, h), "rune", G, bevel=0.0)
# mousse des épaules (devant et dessus)
for i, (x, y, z, sx, sy, sz, m) in enumerate((
    (0.55, -0.5, 1.22, 0.4, 0.24, 0.16, "moss"), (-0.55, -0.5, 1.22, 0.42, 0.24, 0.16, "moss_lt"),
    (0.3, -0.6, 1.14, 0.22, 0.1, 0.18, "moss_lt"), (-0.32, -0.6, 1.12, 0.2, 0.1, 0.22, "moss"),
    (0.62, 0.3, 1.24, 0.3, 0.5, 0.14, "moss"), (-0.6, 0.35, 1.24, 0.3, 0.4, 0.14, "moss_lt"),
    (0.0, 0.58, 1.18, 0.6, 0.12, 0.2, "moss"),
)):
    box(f"ShoulderMoss{i}", (x, y, z), (sx, sy, sz), m, G, bevel=0.12)

# ---------------- TÊTE ----------------
G = "Head_Grp"
box("Head", (0, 0, 1.62), (1.56, 1.28, 0.82), "bark", G)
box("HeadTop", (0, 0.04, 2.07), (1.3, 1.08, 0.12), "moss", G)
box("HeadTopMoss", (0.2, 0.1, 2.16), (0.7, 0.6, 0.08), "moss_lt", G)
for i, (x, z, sz) in enumerate(((0.62, 1.9, 0.32), (-0.64, 1.86, 0.4), (0.7, 1.6, 0.24))):
    box(f"SideMoss{i}", (x * 1.02, -0.62, z), (0.24, 0.08, sz), "moss_lt" if i % 2 else "moss", G, bevel=0.12)
# disque facial (contour clair des yeux)
box("FaceDisc", (0.36, -0.655, 1.62), (0.6, 0.04, 0.52), "face", G, sym=True, bevel=0.0)
box("Brow", (0.38, -0.68, 1.9), (0.5, 0.08, 0.1), "bark_dk", G, rot=(0, 12, 0), sym=True)
box("ForeheadRune", (0, -0.665, 1.9), (0.18, 0.03, 0.18), "rune", G, rot=(0, 45, 0), bevel=0.0)
box("ForeheadRuneIn", (0, -0.675, 1.9), (0.08, 0.03, 0.08), "bark_dk", G, rot=(0, 45, 0), bevel=0.0)
box("Beak", (0, -0.73, 1.4), (0.2, 0.16, 0.26), "beak", G)
box("BeakTip", (0, -0.76, 1.24), (0.12, 0.1, 0.12), "beak", G)
# aigrettes : petites branches
chain("Tuft", [(0.58, -0.1, 2.0), (0.66, -0.1, 2.24), (0.8, -0.06, 2.42)], [0.16, 0.12], "bark_dk", G, sym=True)
chain("TuftTwig", [(0.7, -0.08, 2.3), (0.86, -0.1, 2.34)], 0.06, "bark_dk", G, sym=True)
box("TuftLeaf", (0.84, -0.04, 2.46), (0.12, 0.08, 0.1), "moss_lt", G, sym=True)
# yeux
E = "Eyes_Grp"
box("Iris", (0.36, -0.685, 1.62), (0.36, 0.04, 0.36), "eye", E, sym=True, bevel=0.0)
box("Pupil", (0.36, -0.71, 1.6), (0.16, 0.03, 0.2), "pupil", E, sym=True, bevel=0.0)
box("Shine", (0.3, -0.72, 1.68), (0.06, 0.02, 0.06), "shine", E, sym=True, bevel=0.0)

# ---------------- AILES (rangées de plumes-feuilles) ----------------
for side, sx in (("L", 1), ("R", -1)):
    G = f"Wing{side}_Grp"
    rows = 5
    for r in range(rows):
        z = 1.14 - r * 0.19
        x = 0.8 + r * 0.025
        shades = (("leaf_dk", "leaf"), ("leaf", "leaf_dk", "leaf_lt"), ("leaf_lt", "leaf", "teal"),
                  ("leaf_lt", "teal"), ("teal", "leaf_lt"))[r]
        n = 4 + (r >= 2)
        for i in range(n):
            y = -0.44 + i * 0.27 + (0.1 if r % 2 else 0) + r * 0.04
            h = 0.3 - (0.04 if i % 2 else 0)
            box(f"Wing{side}_F{r}_{i}", ((x + (0.02 if i % 2 else 0)) * sx, y, z - (0.03 if i % 2 else 0)),
                (0.14, 0.26, h), shades[(i + r) % len(shades)], G, rot=(10 + i * 4, 0, 0))
    # pointes vers l'arrière, en bas
    for i, (y, z, m) in enumerate(((0.8, 0.4, "teal"), (0.95, 0.3, "leaf_lt"), (0.7, 0.26, "teal"),
                                   (1.02, 0.42, "leaf"))):
        box(f"Wing{side}_Tip{i}", ((0.8 - i * 0.04) * sx, y, z), (0.12, 0.3, 0.2), m, G, rot=(-28, 0, 0))
# mousse et feuilles sur les côtés de la tête et du ventre (silhouette plus ronde)
G = "Head_Grp"
for i, (y, z, sy, sz, m) in enumerate(((-0.3, 1.86, 0.4, 0.24, "moss"), (0.2, 1.8, 0.5, 0.3, "moss_lt"),
                                       (0.05, 1.45, 0.36, 0.2, "bark_lt"), (-0.35, 1.38, 0.3, 0.16, "moss"))):
    box(f"HeadSide{i}", (0.79, y, z), (0.04, sy, sz), m, G, sym=True, bevel=0.0)
G = "Torso_Grp"
box("Belly", (0, 0.02, 0.62), (1.56, 1.1, 0.5), "bark", G)
# plumes du dos (bord de l'écorce)
G = "Torso_Grp"
for i, x in enumerate((-0.5, -0.17, 0.17, 0.5)):
    box(f"BackLeaf{i}", (x, 0.64, 1.08), (0.3, 0.08, 0.26), "leaf" if i % 2 else "leaf_lt", G)
G = "Tail_Grp"
for i, (x, z, m) in enumerate(((0, 0.42, "teal"), (-0.22, 0.46, "leaf"), (0.22, 0.46, "leaf"),
                               (-0.1, 0.3, "leaf_lt"), (0.1, 0.3, "teal"))):
    box(f"Tail{i}", (x, 0.7, z), (0.2, 0.12, 0.4), m, G, rot=(-30, 0, 0))

# ---------------- PATTES ----------------
G = "Legs_Grp"
for side, sx in (("L", 1), ("R", -1)):
    box(f"Leg{side}", (0.36 * sx, -0.12, 0.2), (0.3, 0.3, 0.2), "leaf", G)
    box(f"Ankle{side}", (0.36 * sx, -0.22, 0.12), (0.3, 0.2, 0.08), "leaf_dk", G)
    for t, dx in enumerate((-0.11, 0.0, 0.11)):
        box(f"Toe{side}{t}", ((0.36 + dx) * sx, -0.36, 0.05), (0.08, 0.3, 0.1), "claw", G)
    box(f"BackToe{side}", (0.36 * sx, 0.06, 0.05), (0.08, 0.18, 0.1), "claw", G)

vk.ground()

# ---------------- EFFETS ----------------
leaves = vk.fx_burst("FX_Leaves", (0, 0.1, 0.9), 14, 0.1, "fx_leaf", radius=1.2, spread_z=0.6, seed=3)
leaves2 = vk.fx_burst("FX_Leaves2", (0, 0.2, 1.1), 10, 0.08, "fx_leaf", radius=1.0, spread_z=0.5, seed=4)
runeburst = vk.fx_burst("FX_RuneBurst", (0, -0.7, 1.1), 18, 0.09, "fx_rune", radius=0.9, spread_z=0.7, seed=5)
hop_leaves = vk.fx_burst("FX_HopLeaves", (0, 0, 0.1), 8, 0.07, "fx_leaf", radius=0.8, spread_z=0.05, seed=6)

# =================================================================== ANIMATIONS
R = "RuneOwl_Root"
root = vk.GROUPS.get(R) or vk.S["root"]


def flap(seg, f, a):
    k("WingL_Grp", seg, f, rot=(0, -a, 0))
    k("WingR_Grp", seg, f, rot=(0, a, 0))


# Move : décolle, vol stationnaire bas (battements doux), puis bond rapide et atterrissage
for f, z, a in ((0, 0, 0), (4, 0.15, 70), (8, 0.45, 15), (12, 0.55, 75), (16, 0.48, 15), (20, 0.56, 75),
                (24, 0.5, 15), (28, 0.55, 70), (32, 0.4, 20)):
    k(root, "Move", f, loc=(0, 0, z))
    flap("Move", f, a)
for f, z, y in ((36, 0.9, -0.6), (40, 0.25, -1.0), (42, 0.0, -1.0), (47, 0.0, 0.0)):
    k(root, "Move", f, loc=(0, y, z))
flap("Move", 36, 90)
flap("Move", 40, 30)
flap("Move", 43, 0)
k(root, "Move", 43, scl=(1.08, 1.08, 0.88))
k(root, "Move", 46, scl=1.0)
k(root, "Move", 0, scl=1.0)
vk.fx_pop(hop_leaves, "Move", 42, 47, grow=1.8, rise=(0, 0, 0.2))

# Idle : la tête pivote par saccades (jusqu'à 180°), les runes pulsent, léger dandinement
for f, a in ((0, 0), (6, 0), (7, 55), (12, 55), (13, 120), (16, 180), (26, 180), (27, 90), (32, 90), (33, 0),
             (38, 0), (39, -70), (44, -70), (45, 0)):
    k("Head_Grp", "Idle", f, rot=(0, 0, a), interp="CONSTANT")
for f, r in ((0, 0), (12, 3), (24, 0), (36, -3), (47, 0)):
    k("Torso_Grp", "Idle", f, rot=(0, r, 0))
for f, s in ((0, 1.8), (8, 4.5), (16, 1.0), (24, 4.5), (32, 1.0), (40, 4.5), (47, 1.8)):
    km("rune", "Idle", f, s)
flap("Idle", 0, 0)
flap("Idle", 20, 10)
flap("Idle", 24, 0)

# Hook : bat frénétiquement des ailes en reculant, puis cède et est tiré vers l'avant (le joueur, -Y)
for f in range(0, 44, 4):
    flap("Hook", f, 25)
    flap("Hook", f + 2, 95)
flap("Hook", 46, 10)
for f, y, z, tilt in ((0, 0, 0, 0), (6, 0.35, 0.35, -18), (14, 0.5, 0.45, -22), (20, 0.4, 0.4, -15),
                      (26, 0.55, 0.5, -24), (32, 0.1, 0.35, -5), (38, -0.7, 0.25, 15), (44, -1.1, 0.1, 10),
                      (47, 0, 0, 0)):
    k(root, "Hook", f, loc=(0, y, z), rot=(tilt, 0, 0))
vk.fx_pop(leaves, "Hook", 6, 26, grow=2.2, rise=(0, 0.6, -0.4), spin=(0, 0, 90))
vk.fx_pop(leaves2, "Hook", 22, 42, grow=2.0, rise=(0, 0.4, -0.5), spin=(0, 0, -80))

# Attack : déploie ses ailes, relève la tête (hululement), runes éblouissantes, éclat d'énergie runique
for f, a in ((0, 0), (6, 110), (30, 115), (36, 60), (44, 0)):
    flap("Attack", f, a)
for f, r in ((0, 0), (6, -10), (10, -22), (14, -18), (18, -24), (26, -20), (32, 0), (44, 0)):
    k("Head_Grp", "Attack", f, rot=(r, 0, 0))
for f, z in ((0, 0), (8, 0.25), (28, 0.25), (36, 0)):
    k(root, "Attack", f, loc=(0, 0, z))
for f, s in ((0, 1.8), (6, 3.0), (12, 9.0), (26, 9.0), (34, 1.8)):
    km("rune", "Attack", f, s)
vk.fx_pop(runeburst, "Attack", 12, 30, grow=3.2, rise=(0, -0.8, 0.2), spin=(0, 0, 45))

vk.finalize_anim()
vk.studio()
if RENDER:
    vk.render_views(OUT, ("front", "side", "back", "front34"))
if ANIM:
    vk.anim_sheet(OUT)
vk.save(OUT, "rune_owl.blend")
