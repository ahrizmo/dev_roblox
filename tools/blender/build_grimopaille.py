"""Grimopaille (Mythique) : chat-épouvantail encapuchonné qui lévite, bras de bois et de paille, sourire rougeoyant,
queue terminée par une lanterne, grimoire et petit chat fantôme en orbite.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_grimopaille.py -- --out assets\\monsters\\grimopaille [--norender] [--noanim]
Animations (48 images chacune) : Move (lévitation désarticulée et saccadée), Idle (tête penchée, grimoire qui s'ouvre
et tourne, lanterne instable), Hook (pantin qui griffe le vide, grimoire affolé), Attack (se fige, gueule éblouissante,
corbeaux de paille et runes sombres).
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_kit as vk  # noqa: E402
from voxel_kit import box, chain, group, k, km  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/grimopaille")

HEX = {
    "cloak": "3a3548",
    "cloak_dk": "2a2636",
    "hood": "3e384e",
    "patch_tan": "a68c5a",
    "patch_purp": "6a4a6c",
    "straw": "c8a860",
    "straw_dk": "9a7e48",
    "wood": "8a6a40",
    "wood_dk": "6a4e2c",
    "rope": "b09060",
    "fur": "2c2438",
    "ear_in": "c48a9a",
    "void": "120c10",
    "nose": "e08aa0",
    "iron": "2a2a30",
    "book": "4a2a6a",
    "page": "e8dcc0",
    "gold": "c8a050",
    "fx_crow": "1e1a22",
}
GLOW = {
    "eye": ("ff3a3a", 3.0),
    "grin": ("ff5a30", 2.5),
    "lamp": ("ff8a3a", 4.0),
    "sigil": ("ff4040", 1.6),
    "ghost": ("9a60d0", 1.0),
    "ghost_eye": ("ff80d0", 2.5),
    "fx_rune": ("b040ff", 2.5),
}
vk.setup("Grimopaille", HEX, GLOW, texel=0.05, seed=51)
rnd = random.Random(13)

group("Legs_Grp", (0, 0, 0.45))
group("Torso_Grp", (0, 0, 0.9))
group("Head_Grp", (0, 0, 1.6))
group("ArmL_Grp", (0.56, 0, 1.45))
group("ArmR_Grp", (-0.56, 0, 1.45))
group("Tail_Grp", (0.2, 0.38, 0.85))
group("TailLamp_Grp", (0.62, 0.82, 2.2), "Tail_Grp")
group("Book_Grp", (0, 0, 1.75))
group("BookL_Grp", (-1.35, -0.25, 1.75), "Book_Grp")
group("BookR_Grp", (-1.35, -0.25, 1.75), "Book_Grp")
group("Ghost_Grp", (0, 0, 2.5))

# ---------------- PATTES DE CHAT ----------------
G = "Legs_Grp"
for side, sx in (("L", 1), ("R", -1)):
    box(f"Leg{side}", (0.22 * sx, 0.0, 0.3), (0.22, 0.24, 0.42), "fur", G)
    box(f"Paw{side}", (0.22 * sx, -0.05, 0.06), (0.26, 0.34, 0.12), "fur", G)
    box(f"PawPad{side}", (0.22 * sx, -0.22, 0.06), (0.2, 0.02, 0.08), "ear_in", G, bevel=0.0)

# ---------------- CORPS : robe en lambeaux, jupe de paille, ceinture de corde, lanterne de poitrine ----------------
G = "Torso_Grp"
box("Straw", (0, 0.02, 0.66), (0.86, 0.66, 0.32), "straw", G)
box("Robe", (0, 0, 1.12), (0.96, 0.74, 0.9), "cloak", G)
box("Belt", (0, 0, 0.84), (1.0, 0.78, 0.08), "rope", G)
box("BeltKnot", (0.1, -0.41, 0.8), (0.12, 0.06, 0.16), "rope", G)
box("Collar", (0, 0, 1.56), (1.28, 0.9, 0.14), "cloak_dk", G)
# ourlet déchiré : bandes qui pendent à des longueurs différentes, tout autour
for i in range(14):
    a = i / 14 * math.tau
    x, y = math.cos(a) * 0.5, math.sin(a) * 0.4
    L = rnd.uniform(0.25, 0.55)
    box(f"Hem{i}", (x, y, 0.72 - L / 2), (0.2 if abs(math.sin(a)) > 0.7 else 0.08, 0.08 if abs(math.sin(a)) > 0.7 else 0.2, L),
        "cloak_dk" if i % 2 else "cloak", G, rot=(0, 0, math.degrees(a) + 90), bevel=0.05)
for i in range(10):
    a = i / 10 * math.tau + 0.3
    L = rnd.uniform(0.15, 0.3)
    box(f"CollarRag{i}", (math.cos(a) * 0.62, math.sin(a) * 0.44, 1.5 - L / 2), (0.16, 0.16, L), "cloak_dk", G,
        rot=(0, 0, math.degrees(a)))
# pièces cousues
for i, (x, y, z, w, h, m) in enumerate(((0.25, -0.375, 1.25, 0.18, 0.18, "patch_tan"),
                                        (-0.28, -0.375, 1.0, 0.16, 0.2, "patch_purp"),
                                        (0.485, 0.1, 1.2, 0.18, 0.16, "patch_purp"),
                                        (-0.2, 0.375, 1.15, 0.22, 0.2, "patch_tan"),
                                        (0.2, 0.375, 0.98, 0.16, 0.16, "patch_purp"))):
    size = (w, 0.02, h) if abs(y) > 0.3 else (0.02, w, h)
    box(f"Patch{i}", (x, y, z), size, m, G, bevel=0.0)
# paille qui dépasse de la ceinture et du col
for i in range(16):
    a = i / 16 * math.tau
    box(f"StrawTuft{i}", (math.cos(a) * 0.5, math.sin(a) * 0.4, 0.88 if i % 2 else 1.6), (0.04, 0.04, 0.26),
        "straw" if i % 3 else "straw_dk", G, rot=(math.sin(a) * 50, -math.cos(a) * 50, 0), bevel=0.0)
# lanterne de poitrine
box("ChestLampTop", (0, -0.43, 1.32), (0.2, 0.16, 0.05), "iron", G)
box("ChestLamp", (0, -0.43, 1.18), (0.14, 0.1, 0.2), "lamp", G, bevel=0.0)
box("ChestLampBot", (0, -0.43, 1.06), (0.2, 0.16, 0.05), "iron", G)
box("ChestLampBar", (0, -0.49, 1.18), (0.03, 0.02, 0.22), "iron", G, bevel=0.0)

# ---------------- TÊTE : capuche, chapeau pointu, oreilles de chat, visage d'ombre ----------------
G = "Head_Grp"
box("Hood", (0, 0.02, 2.1), (1.2, 1.06, 1.0), "hood", G)
box("HoodBrim", (0, -0.5, 2.1), (1.08, 0.1, 0.92), "cloak_dk", G)
box("HoodDrape", (0.6, -0.25, 1.72), (0.12, 0.56, 0.42), "hood", G, rot=(0, -8, 0), sym=True)
box("HoodDrapeRag", (0.64, -0.4, 1.46), (0.1, 0.18, 0.2), "cloak_dk", G, sym=True)
box("HoodBack", (0, 0.5, 1.68), (0.9, 0.2, 0.3), "hood", G)
box("Face", (0, -0.555, 2.04), (0.84, 0.04, 0.68), "void", G, bevel=0.0)
box("Eye", (0.22, -0.58, 2.2), (0.24, 0.03, 0.14), "eye", G, rot=(0, -18, 0), sym=True, bevel=0.0)
box("Pupil", (0.24, -0.59, 2.19), (0.08, 0.02, 0.06), "void", G, rot=(0, -18, 0), sym=True, bevel=0.0)
box("Nose", (0, -0.58, 2.07), (0.08, 0.02, 0.05), "nose", G, bevel=0.0)
# sourire de citrouille : arc de blocs avec des dents (trous) réguliers
for i, (x, z, w, h) in enumerate(((-0.3, 1.98, 0.08, 0.1), (-0.22, 1.92, 0.1, 0.12), (-0.12, 1.88, 0.08, 0.14),
                                  (0.0, 1.86, 0.1, 0.12), (0.12, 1.88, 0.08, 0.14), (0.22, 1.92, 0.1, 0.12),
                                  (0.3, 1.98, 0.08, 0.1))):
    box(f"Grin{i}", (x, -0.58, z), (w, 0.02, h), "grin", G, bevel=0.0)
for i, x in enumerate((-0.17, -0.06, 0.06, 0.17)):
    box(f"GrinUp{i}", (x, -0.58, 1.97), (0.05, 0.02, 0.05), "grin", G, bevel=0.0)
box("Ear", (0.42, -0.02, 2.68), (0.32, 0.22, 0.36), "hood", G, rot=(0, -20, 0), sym=True)
box("EarTip", (0.5, -0.02, 2.88), (0.16, 0.16, 0.16), "hood", G, rot=(0, -20, 0), sym=True)
box("EarIn", (0.42, -0.135, 2.66), (0.16, 0.02, 0.22), "ear_in", G, rot=(0, -20, 0), sym=True, bevel=0.0)
box("HatBrim", (0, 0.04, 2.64), (0.82, 0.76, 0.14), "cloak_dk", G)
box("Hat1", (0, 0.06, 2.82), (0.56, 0.52, 0.24), "hood", G)
box("Hat2", (0, 0.1, 3.03), (0.38, 0.36, 0.22), "hood", G)
chain("HatTip", [(0, 0.12, 3.12), (0, 0.22, 3.34), (0, 0.42, 3.42), (0, 0.56, 3.32)], [0.24, 0.16, 0.1], "hood", G)
box("HatPatch", (0.285, 0.05, 2.84), (0.02, 0.16, 0.14), "patch_tan", G, bevel=0.0)
for i, (x, y, z, w, h, m) in enumerate(((0.605, -0.1, 2.3, 0.2, 0.18, "patch_tan"), (-0.605, 0.2, 1.95, 0.18, 0.2, "patch_purp"),
                                        (0.3, 0.555, 2.2, 0.2, 0.2, "patch_tan"), (-0.25, 0.555, 1.9, 0.18, 0.16, "patch_purp"))):
    size = (0.02, w, h) if abs(x) > 0.5 else (w, 0.02, h)
    box(f"HoodPatch{i}", (x, y, z), size, m, G, bevel=0.0)
# moustaches et mèches de paille
for side, sx in (("L", 1), ("R", -1)):
    for j, (z, a) in enumerate(((2.06, 8), (1.98, -6), (1.9, -18))):
        box(f"Whisker{side}{j}", (0.62 * sx, -0.5, z), (0.5, 0.03, 0.03), "straw", G, rot=(0, a * sx, -15 * sx),
            bevel=0.0)
    for j, (y, z) in enumerate(((0.0, 2.45), (0.3, 2.2), (-0.2, 1.75))):
        box(f"HoodStraw{side}{j}", (0.64 * sx, y, z), (0.32, 0.04, 0.04), "straw_dk" if j % 2 else "straw", G,
            rot=(0, 25 * sx * (1 if j % 2 else -1), 10), bevel=0.0)

# ---------------- BRAS : bâtons, bandes de paille, griffes ----------------
for side, sx in (("L", 1), ("R", -1)):
    G = f"Arm{side}_Grp"
    pts = [(0.56 * sx, 0, 1.45), (0.92 * sx, -0.08, 1.15), (1.12 * sx, -0.18, 0.86)]
    chain(f"Arm{side}", pts, [0.16, 0.13], "wood", G)
    for j, p in enumerate(((0.66 * sx, -0.02, 1.37), (0.98 * sx, -0.11, 1.07))):
        box(f"ArmWrap{side}{j}", p, (0.2, 0.2, 0.08), "rope", G, rot=(0, 40 * sx, 0))
    box(f"ArmStraw{side}", (0.86 * sx, -0.06, 1.2), (0.3, 0.04, 0.04), "straw", G, rot=(0, -20 * sx, 0), bevel=0.0)
    for j, (dx, dy) in enumerate(((-0.08, -0.06), (0.0, -0.1), (0.08, -0.06), (0.06, 0.06))):
        chain(f"Claw{side}{j}", [(1.12 * sx, -0.18, 0.86),
                                 ((1.14 + dx) * sx, -0.22 + dy, 0.66),
                                 ((1.12 + dx * 1.3) * sx, -0.3 + dy * 1.4, 0.5)], [0.06, 0.045], "wood_dk", G)

# ---------------- QUEUE + LANTERNE ----------------
G = "Tail_Grp"
chain("Tail", [(0.2, 0.38, 0.85), (0.42, 0.62, 1.0), (0.62, 0.86, 1.4), (0.68, 0.9, 1.9), (0.62, 0.82, 2.2)],
      [0.2, 0.18, 0.16, 0.14], "fur", G)
for j, p in enumerate(((0.52, 0.74, 1.18), (0.66, 0.9, 1.66))):
    box(f"TailWrap{j}", p, (0.22, 0.22, 0.06), "rope", G)
G = "TailLamp_Grp"
box("TLHook", (0.62, 0.82, 2.12), (0.05, 0.05, 0.12), "iron", G)
box("TLTop", (0.62, 0.82, 2.02), (0.24, 0.24, 0.06), "iron", G)
box("TLCore", (0.62, 0.82, 1.86), (0.16, 0.16, 0.26), "lamp", G, bevel=0.0)
box("TLBot", (0.62, 0.82, 1.71), (0.24, 0.24, 0.06), "iron", G)
for j, (dx, dy) in enumerate(((1, 1), (-1, 1), (1, -1), (-1, -1))):
    box(f"TLPost{j}", (0.62 + dx * 0.1, 0.82 + dy * 0.1, 1.86), (0.04, 0.04, 0.3), "iron", G, bevel=0.0)

# ---------------- GRIMOIRE (deux moitiés autour du dos, pivot = reliure) ----------------
BC = (-1.35, -0.25, 1.75)
for side, sgn in (("L", 1), ("R", -1)):
    G = f"Book{side}_Grp"
    ang = math.radians(-20 + sgn * 55)
    d = (math.cos(ang), math.sin(ang))
    c = (BC[0] + d[0] * 0.22, BC[1] + d[1] * 0.22, BC[2])
    rz = math.degrees(ang)
    box(f"Cover{side}", c, (0.46, 0.04, 0.58), "book", G, rot=(0, 0, rz), bevel=0.1)
    pc = (c[0] - d[1] * 0.035 * -sgn, c[1] + d[0] * 0.035 * -sgn, c[2])
    box(f"Pages{side}", pc, (0.42, 0.05, 0.52), "page", G, rot=(0, 0, rz), bevel=0.05)
    # sigil rouge sur la page (un cercle simplifié en croix)
    sc = (pc[0] - d[1] * 0.03 * -sgn, pc[1] + d[0] * 0.03 * -sgn, pc[2] + 0.05)
    box(f"Sigil{side}a", sc, (0.18, 0.02, 0.04), "sigil", G, rot=(0, 0, rz), bevel=0.0)
    box(f"Sigil{side}b", sc, (0.04, 0.02, 0.18), "sigil", G, rot=(0, 0, rz), bevel=0.0)
    for j, dz in enumerate((-0.27, 0.27)):
        box(f"CoverGold{side}{j}", (c[0], c[1], c[2] + dz), (0.48, 0.05, 0.04), "gold", G, rot=(0, 0, rz), bevel=0.0)
box("Spine", BC, (0.08, 0.08, 0.6), "book", "BookL_Grp")

# ---------------- CHAT FANTÔME ----------------
G = "Ghost_Grp"
GC = (-1.2, -0.15, 2.55)
box("GhostHead", GC, (0.3, 0.26, 0.26), "ghost", G, bevel=0.1)
box("GhostEar", (GC[0] + 0.1, GC[1], GC[2] + 0.17), (0.08, 0.06, 0.1), "ghost", G, bevel=0.0)
box("GhostEarB", (GC[0] - 0.1, GC[1], GC[2] + 0.17), (0.08, 0.06, 0.1), "ghost", G, bevel=0.0)
box("GhostEye", (GC[0] + 0.07, GC[1] - 0.135, GC[2] + 0.02), (0.06, 0.02, 0.05), "ghost_eye", G, bevel=0.0)
box("GhostEyeB", (GC[0] - 0.07, GC[1] - 0.135, GC[2] + 0.02), (0.06, 0.02, 0.05), "ghost_eye", G, bevel=0.0)
box("GhostWisp", (GC[0] + 0.05, GC[1], GC[2] - 0.2), (0.16, 0.14, 0.16), "ghost", G, rot=(0, 20, 0), bevel=0.0)
box("GhostWisp2", (GC[0] + 0.12, GC[1], GC[2] - 0.32), (0.08, 0.08, 0.1), "ghost", G, rot=(0, 35, 0), bevel=0.0)

vk.ground()

# ---------------- EFFETS ----------------
crows = vk.fx_burst("FX_Crows", (0.62, 0.82, 1.9), 12, 0.14, "fx_crow", radius=0.8, spread_z=0.6, seed=1)
runes = vk.fx_burst("FX_DarkRunes", (0.62, 0.82, 1.9), 14, 0.09, "fx_rune", radius=1.0, spread_z=0.8, seed=2)
straw_fx = vk.fx_burst("FX_Straw", (0, -0.2, 1.2), 12, 0.08, "straw", radius=0.9, spread_z=0.5, seed=3)

root = vk.S["root"]


def arms(seg, f, a_l, a_r, x_l=0, x_r=0, interp="BEZIER"):
    """a = écartement (degrés, + vers l'extérieur), x = avant / arrière."""
    k("ArmL_Grp", seg, f, rot=(x_l, -a_l, 0), interp=interp)
    k("ArmR_Grp", seg, f, rot=(x_r, a_r, 0), interp=interp)


def book_open(seg, f, a, interp="BEZIER"):
    """a = 0 : ouvert comme au repos ; > 0 : se referme."""
    k("BookL_Grp", seg, f, rot=(0, 0, -a), interp=interp)
    k("BookR_Grp", seg, f, rot=(0, 0, a), interp=interp)


# Move : lévitation saccadée, corps tordu de biais, grimoire en orbite
for i, f in enumerate(range(0, 46, 4)):
    r = random.Random(100 + i)
    k(root, "Move", f, loc=(r.uniform(-0.15, 0.15), 0, 0.45 + r.uniform(0, 0.25)),
      rot=(r.uniform(-10, 10), r.uniform(-18, 18), 0), interp="CONSTANT")
    k("Head_Grp", "Move", f, rot=(0, r.uniform(-25, 25), 0), interp="CONSTANT")
    arms("Move", f, r.uniform(-10, 30), r.uniform(-10, 30), r.uniform(-20, 20), r.uniform(-20, 20), "CONSTANT")
k(root, "Move", 46, loc=(0, 0, 0.45), rot=(0, 0, 0))
for f in range(0, 48, 4):
    k("Book_Grp", "Move", min(f, 47), rot=(0, 0, -min(f, 47) * 3.75), interp="LINEAR")
    k("Ghost_Grp", "Move", min(f, 47), rot=(0, 0, min(f, 47) * 3.75), interp="LINEAR")
for f, a in ((0, 0), (12, 20), (24, -10), (36, 20), (47, 0)):
    k("Tail_Grp", "Move", f, rot=(0, a, 0))

# Idle : flotte, tête penchée de travers, le grimoire s'ouvre / se ferme et tourne, lanterne instable
for f, z in ((0, 0.45), (12, 0.55), (24, 0.45), (36, 0.55), (47, 0.45)):
    k(root, "Idle", f, loc=(0, 0, z))
for f, y, x in ((0, 0, 0), (6, 32, 6), (20, 34, 8), (21, 40, 8), (30, 36, 6), (31, 28, 4), (42, 32, 6), (47, 0, 0)):
    k("Head_Grp", "Idle", f, rot=(x, y, 0))
for f, a in ((0, 0), (10, 70), (20, 0), (30, 70), (40, 0)):
    book_open("Idle", f, a)
for f in range(0, 48, 4):
    k("Book_Grp", "Idle", min(f, 47), rot=(0, 0, -min(f, 47) * 7.5), interp="LINEAR")
    k("Ghost_Grp", "Idle", min(f, 47), rot=(0, 0, min(f, 47) * 3.75), interp="LINEAR")
for f, a in ((0, 0), (10, 14), (22, -12), (34, 12), (47, 0)):
    k("TailLamp_Grp", "Idle", f, rot=(a, 0, 0))
    k("Tail_Grp", "Idle", f, rot=(0, a * 0.6, 0))
for f in range(0, 48, 3):
    km("lamp", "Idle", f, random.Random(f).uniform(1.5, 6.0))
arms("Idle", 0, 0, 0)
arms("Idle", 24, 8, 8, -5, -5)

# Hook : pantin désarticulé, griffe le vide, jambes qui battent, grimoire affolé (pages qui claquent), tiré vers -Y
for f in range(0, 45, 3):
    s = 1 if (f // 3) % 2 else -1
    arms("Hook", f, 40 + 25 * s, 40 - 25 * s, -40 * s, 40 * s)
    k("Legs_Grp", "Hook", f, rot=(25 * s, 0, 0))
    k("Head_Grp", "Hook", f, rot=(0, 20 * s, 10 * s))
    book_open("Hook", f, 80 if s > 0 else 0)
for f, y, z, r in ((0, 0, 0.45, 0), (8, 0.3, 0.6, -15), (16, 0.2, 0.5, 12), (24, 0.35, 0.65, -14),
                   (32, -0.2, 0.55, 8), (40, -0.9, 0.45, 15), (47, 0, 0.45, 0)):
    k(root, "Hook", f, loc=(0, y, z), rot=(r * 0.6, r, 0))
for f in range(0, 48, 4):
    k("Book_Grp", "Hook", min(f, 47), rot=(0, 0, -min(f, 47) * 15), interp="LINEAR")
vk.fx_pop(straw_fx, "Hook", 10, 32, grow=2.0, rise=(0, 0.5, -0.4), spin=(0, 0, 90))

# Attack : se fige, relève la tête, ouvre grand une gueule éblouissante, corbeaux de paille et runes depuis la lanterne
for f, z in ((0, 0.45), (47, 0.45)):
    k(root, "Attack", f, loc=(0, 0, z))
for f, x in ((0, 0), (6, 0), (10, -22), (30, -24), (36, 0)):
    k("Head_Grp", "Attack", f, rot=(x, 0, 0))
arms("Attack", 0, 0, 0)
arms("Attack", 8, 0, 0)
arms("Attack", 12, 70, 70, -30, -30)
arms("Attack", 30, 75, 75, -30, -30)
arms("Attack", 38, 0, 0)
book_open("Attack", 10, -40)
book_open("Attack", 32, -40)
book_open("Attack", 40, 0)
for f, s in ((0, 2.5), (8, 2.5), (12, 14.0), (28, 14.0), (36, 2.5)):
    km("grin", "Attack", f, s)
for f, s in ((0, 3.0), (8, 3.0), (12, 10.0), (28, 10.0), (36, 3.0)):
    km("eye", "Attack", f, s)
for f, s in ((0, 4.0), (12, 10.0), (30, 10.0), (38, 4.0)):
    km("lamp", "Attack", f, s)
vk.fx_pop(crows, "Attack", 12, 32, grow=2.8, rise=(0.6, 0.4, 1.0), spin=(0, 0, 120))
vk.fx_pop(runes, "Attack", 14, 34, grow=2.6, rise=(0.3, 0.2, 0.8), spin=(0, 0, -90))

vk.finalize_anim()
vk.studio()
if RENDER:
    vk.render_views(OUT, ("front", "side", "back", "front34"))
if ANIM:
    vk.anim_sheet(OUT)
vk.save(OUT, "grimopaille.blend")
