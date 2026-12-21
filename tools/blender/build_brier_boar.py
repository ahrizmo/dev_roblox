"""Brier-Boar (Épique) : sanglier violet-noir enserré de ronces, épines vertes, baies, défenses, yeux rouges.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_brier_boar.py -- --out assets\\monsters\\brier_boar [--norender] [--noanim]
Animations (48 images chacune) : Move (galop lourd, terre soulevée), Idle (gratte le sol, secoue la tête, ronces
qui frémissent), Hook (s'ancre, glisse en labourant, puis rue en étant tracté), Attack (coup de boutoir, épines).
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_kit as vk  # noqa: E402
from voxel_kit import box, chain, group, k, km  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/brier_boar")

HEX = {
    "fur": "2b2033",
    "fur_dk": "1d1625",
    "fur_lt": "3e2f4a",
    "snout": "3a2c46",
    "vine": "4c3226",
    "vine_dk": "33221b",
    "thorn": "3a9a3c",
    "thorn_lt": "62c64c",
    "berry": "d43f6c",
    "berry_dk": "a32f58",
    "grape": "8a4ac8",
    "grape_dk": "6a34a0",
    "tusk": "e6dcc2",
    "hoof": "18131a",
    "dirt": "6a4a30",
}
GLOW = {
    "eye": ("ff5a1e", 3.0),
    "fx_thorn": ("7ae05a", 1.4),
}
vk.setup("BrierBoar", HEX, GLOW, texel=0.06, seed=31)
rnd = random.Random(5)

group("Torso_Grp", (0, 0, 1.2))
group("Thorns_Grp", (0, 0, 1.4), "Torso_Grp")
group("Head_Grp", (0, -0.85, 1.35))
group("LegFL_Grp", (0.5, -0.55, 0.85))
group("LegFR_Grp", (-0.5, -0.55, 0.85))
group("LegBL_Grp", (0.5, 0.72, 0.85))
group("LegBR_Grp", (-0.5, 0.72, 0.85))
group("Tail_Grp", (0, 1.15, 1.5))

# ---------------- CORPS ----------------
G = "Torso_Grp"
box("Body", (0, 0.15, 1.25), (1.5, 1.9, 1.26), "fur", G)
box("Hump", (0, -0.4, 1.42), (1.62, 0.95, 1.36), "fur", G)
box("HumpTop", (0, -0.35, 2.12), (1.3, 0.8, 0.12), "fur_lt", G)
box("Rump", (0, 0.8, 1.25), (1.42, 0.7, 1.14), "fur_dk", G)
box("Belly", (0, 0.1, 0.66), (1.3, 1.6, 0.16), "fur_dk", G)
# taches plus claires (pelage)
for i in range(10):
    side = rnd.choice((1, -1))
    box(f"FurPatch{i}", (0.815 * side if i % 3 else rnd.uniform(-0.5, 0.5), rnd.uniform(-0.7, 0.9),
                         rnd.uniform(0.8, 1.8) if i % 3 else 2.11),
        (0.03, rnd.uniform(0.15, 0.35), rnd.uniform(0.12, 0.25)) if i % 3 else (0.25, 0.3, 0.03),
        "fur_lt", G, bevel=0.0)


def ring(y, phase, mat_name, name):
    """Liane qui fait le tour du corps (côté, dessus, autre côté) en ondulant."""
    hw, top = 0.87, 2.17 if y < 0.2 else 1.9
    pts = []
    for i, (x, z) in enumerate(((hw, 0.75), (hw, 1.2), (hw, 1.65), (hw * 0.6, top), (0, top + 0.02),
                                (-hw * 0.6, top), (-hw, 1.6), (-hw, 1.15), (-hw, 0.8))):
        pts.append((x, y + 0.12 * math.sin(i * 1.3 + phase), z))
    chain(name, pts, 0.13, mat_name, "Torso_Grp", bevel=0.12)


for i, (y, ph) in enumerate(((-0.72, 0.0), (-0.4, 2.2), (-0.08, 1.5), (0.25, 3.0), (0.55, 0.7), (0.9, 4.4))):
    ring(y, ph, "vine" if i % 2 else "vine_dk", f"Vine{i}")
# lianes en diagonale sur les flancs
for side in (1, -1):
    chain(f"VineDiag{'L' if side > 0 else 'R'}",
          [(0.84 * side, -0.85, 1.0), (0.85 * side, -0.4, 1.5), (0.85 * side, 0.1, 1.1), (0.85 * side, 0.6, 1.55),
           (0.84 * side, 1.05, 1.1)], 0.1, "vine", "Torso_Grp", bevel=0.12)

# ---------------- ÉPINES, CRÊTE, BAIES ----------------
G = "Thorns_Grp"
for i, y in enumerate((-0.75, -0.45, -0.15, 0.15, 0.45, 0.75, 1.0)):
    h = 0.55 if i < 3 else 0.4 - (i - 3) * 0.05
    z0 = 2.16 if y < 0.2 else 1.9
    box(f"Crest{i}", (0, y, z0 + h * 0.2), (0.18, 0.18, h * 0.45), "thorn", G)
    box(f"CrestTip{i}", (0, y + 0.03, z0 + h * 0.55), (0.09, 0.09, h * 0.35), "thorn_lt", G)
for i in range(64):
    side = rnd.choice((1, -1, 0))
    y = rnd.uniform(-0.85, 1.05)
    if side == 0:
        x, z, rot = rnd.uniform(-0.55, 0.55), (2.16 if y < 0.2 else 1.9), (rnd.uniform(-20, 20), rnd.uniform(-25, 25), 0)
    else:
        x, z, rot = 0.86 * side, rnd.uniform(0.85, 1.9), (0, 70 * side, rnd.uniform(-20, 20))
    box(f"Thorn{i}", (x, y, z), (0.09, 0.09, 0.24), rnd.choice(("thorn", "thorn_lt", "thorn")), G, rot=rot)
BERRIES = [((0.45, -0.75, 2.16), "berry"), ((-0.5, -0.6, 2.16), "berry"), ((0.62, 0.3, 1.92), "grape"),
           ((-0.6, 0.45, 1.92), "berry"), ((0.86, -0.3, 1.6), "grape"), ((-0.86, -0.2, 1.55), "grape"),
           ((0.86, 0.7, 1.3), "berry"), ((-0.86, 0.85, 1.4), "grape")]
for i, (c, m) in enumerate(BERRIES):
    for j, (dx, dy, dz) in enumerate(((0, 0, 0), (0.12, 0.1, 0.02), (-0.1, 0.12, 0.04), (0.02, -0.12, 0.08))):
        if abs(c[0]) > 0.8:
            p = (c[0] + 0.05 * (1 if c[0] > 0 else -1), c[1] + dy, c[2] + dx)
        else:
            p = (c[0] + dx, c[1] + dy, c[2] + 0.05 + dz)
        box(f"Berry{i}_{j}", p, (0.13, 0.13, 0.13), m if j % 2 == 0 else m + "_dk", G, bevel=0.15)

# ---------------- TÊTE ----------------
G = "Head_Grp"
box("Head", (0, -1.25, 1.3), (1.16, 0.82, 0.96), "fur", G)
box("Forehead", (0, -1.2, 1.82), (0.9, 0.6, 0.14), "fur_lt", G)
box("Snout", (0, -1.8, 1.02), (0.72, 0.5, 0.52), "snout", G)
box("SnoutPlate", (0, -2.06, 1.04), (0.6, 0.04, 0.42), "fur_dk", G, bevel=0.0)
box("Nostril", (0.13, -2.08, 1.06), (0.1, 0.03, 0.12), "hoof", G, sym=True, bevel=0.0)
box("Jaw", (0, -1.6, 0.76), (0.8, 0.6, 0.18), "fur_dk", G)
box("Cheek", (0.56, -1.4, 1.08), (0.14, 0.5, 0.4), "fur_dk", G, sym=True)
chain("Tusk", [(0.36, -1.84, 0.86), (0.46, -1.98, 1.06), (0.44, -2.02, 1.32)], [0.14, 0.1], "tusk", G, sym=True)
box("Eye", (0.3, -1.67, 1.48), (0.2, 0.04, 0.11), "eye", G, sym=True, bevel=0.0)
box("Brow", (0.3, -1.68, 1.6), (0.36, 0.1, 0.12), "fur_dk", G, rot=(0, -18, 0), sym=True)
box("Ear", (0.52, -1.0, 1.86), (0.26, 0.14, 0.34), "fur_dk", G, rot=(0, -30, 0), sym=True)
box("EarIn", (0.5, -1.08, 1.84), (0.12, 0.03, 0.2), "berry_dk", G, rot=(0, -30, 0), sym=True, bevel=0.0)
box("HeadCrest", (0, -1.15, 2.0), (0.22, 0.22, 0.3), "thorn", G)
box("HeadCrestTip", (0, -1.12, 2.28), (0.12, 0.12, 0.3), "thorn_lt", G)
for i, (x, y) in enumerate(((0.4, -1.4), (-0.42, -1.3), (0.2, -0.95), (-0.25, -0.98))):
    box(f"HeadThorn{i}", (x, y, 1.84), (0.08, 0.08, 0.2), "thorn_lt", G, rot=(rnd.uniform(-20, 20), x * 50, 0))
chain("HeadVine", [(0.6, -1.5, 0.95), (0.55, -1.3, 1.6), (0.2, -1.25, 1.82), (-0.3, -1.3, 1.8), (-0.6, -1.15, 1.3)],
      0.09, "vine", G, bevel=0.12)
for i, (c, m) in enumerate((((0.45, -0.95, 1.85), "berry"), ((-0.42, -1.4, 1.85), "berry"))):
    box(f"HeadBerry{i}", c, (0.13, 0.13, 0.13), m, G, bevel=0.15)
    box(f"HeadBerryB{i}", (c[0] + 0.1, c[1] + 0.06, c[2] + 0.05), (0.12, 0.12, 0.12), m + "_dk", G, bevel=0.15)

# ---------------- PATTES ----------------
for key, (x, y) in (("FL", (0.5, -0.55)), ("FR", (-0.5, -0.55)), ("BL", (0.5, 0.72)), ("BR", (-0.5, 0.72))):
    G = f"Leg{key}_Grp"
    box(f"Leg{key}", (x, y, 0.5), (0.42, 0.44, 0.74), "fur", G)
    box(f"Knee{key}", (x, y - 0.02, 0.36), (0.46, 0.46, 0.16), "vine", G)
    box(f"Hoof{key}", (x, y - 0.03, 0.08), (0.46, 0.5, 0.16), "hoof", G)
    box(f"HoofSplit{key}", (x, y - 0.29, 0.08), (0.05, 0.03, 0.12), "fur_dk", G, bevel=0.0)
    box(f"LegThorn{key}", (x + (0.23 if x > 0 else -0.23), y, 0.6), (0.07, 0.07, 0.18), "thorn_lt", G,
        rot=(0, 60 if x > 0 else -60, 0))

# ---------------- QUEUE (vrille de liane) ----------------
chain("Tail", [(0, 1.15, 1.6), (0, 1.38, 1.7), (0, 1.55, 1.58), (0, 1.55, 1.38), (0, 1.4, 1.32), (0, 1.33, 1.46)],
      [0.12, 0.11, 0.1, 0.09, 0.08], "vine", "Tail_Grp", bevel=0.12)

vk.ground()

# ---------------- EFFETS ----------------
dirtF = vk.fx_burst("FX_DirtF", (0, -0.7, 0.15), 12, 0.12, "dirt", radius=0.8, spread_z=0.1, seed=1)
dirtB = vk.fx_burst("FX_DirtB", (0, 0.8, 0.15), 10, 0.1, "dirt", radius=0.7, spread_z=0.1, seed=2)
dirtH = vk.fx_burst("FX_DirtHook", (0, -0.9, 0.12), 14, 0.13, "dirt", radius=0.9, spread_z=0.1, seed=3)
leafH = vk.fx_burst("FX_LeafHook", (0, -0.4, 0.4), 10, 0.09, "thorn_lt", radius=1.0, spread_z=0.2, seed=8)
thorns = vk.fx_burst("FX_ThornBurst", (0, -1.8, 1.1), 20, 0.1, "fx_thorn", radius=1.1, spread_z=0.8, seed=4)
scrape = vk.fx_burst("FX_Scrape", (0.5, -0.9, 0.1), 7, 0.08, "dirt", radius=0.4, spread_z=0.05, seed=5)

LEGS = ("LegFL_Grp", "LegFR_Grp", "LegBL_Grp", "LegBR_Grp")
PHASE = {"LegFL_Grp": 0.0, "LegFR_Grp": 0.12, "LegBL_Grp": 0.5, "LegBR_Grp": 0.62}


def gallop(seg, f0, f1, period, amp, bob, pitch):
    for f in range(f0, f1 + 1, 2):
        t = (f - f0) / period
        for leg in LEGS:
            k(leg, seg, f, rot=(amp * math.sin(math.tau * (t + PHASE[leg])), 0, 0))
        k("Torso_Grp", seg, f, loc=(0, 0, bob * abs(math.sin(math.pi * t * 2))),
          rot=(pitch * math.sin(math.tau * t), 0, 0))


# Move : galop lourd (2 foulées), terre soulevée
gallop("Move", 0, 46, 24, 38, 0.12, 4)
for f in range(0, 47, 6):
    k("Head_Grp", "Move", f, rot=(6 * math.sin(f / 24 * math.tau), 0, 0))
vk.fx_pop(dirtF, "Move", 4, 16, grow=1.8, rise=(0, 0.5, 0.3))
vk.fx_pop(dirtB, "Move", 14, 26, grow=1.8, rise=(0, 0.8, 0.3))
vk.fx_pop(dirtF, "Move", 28, 40, grow=1.8, rise=(0, 0.5, 0.3))

# Idle : gratte le sol de la patte avant, grogne en secouant la tête, ronces qui frémissent
for f, a, z in ((0, 0, 0), (4, -25, 0.15), (8, 28, 0.02), (12, -25, 0.15), (16, 28, 0.02), (20, 0, 0)):
    k("LegFL_Grp", "Idle", f, rot=(a, 0, 0), loc=(0, 0, z))
vk.fx_pop(scrape, "Idle", 8, 18, grow=1.5, rise=(0, 0.4, 0.2))
for f, a, b in ((22, 0, 0), (26, 14, -6), (29, -14, 4), (32, 12, -4), (35, -10, 3), (38, 6, 0), (42, 0, 0)):
    k("Head_Grp", "Idle", f, rot=(b, 0, a))
for f in range(0, 47, 2):
    s = 1.0 + (0.035 if (f // 2) % 2 else -0.01) if 22 <= f <= 40 else 1.0
    k("Thorns_Grp", "Idle", f, scl=s, interp="CONSTANT")
for f, z in ((0, 0), (12, 0.03), (24, 0), (36, 0.03), (47, 0)):
    k("Torso_Grp", "Idle", f, loc=(0, 0, z))

# Hook : s'ancre, glisse vers le joueur (-Y) en labourant, puis cède et rue en étant tracté
for f, fl, bl in ((0, 0, 0), (4, -35, 20), (30, -38, 22), (32, 0, 0)):
    for leg in ("LegFL_Grp", "LegFR_Grp"):
        k(leg, "Hook", f, rot=(fl, 0, 0))
    for leg in ("LegBL_Grp", "LegBR_Grp"):
        k(leg, "Hook", f, rot=(bl, 0, 0))
root = vk.S["root"]
for f, y, p in ((0, 0, 0), (4, 0.05, -10), (10, -0.15, -12), (14, -0.12, -9), (20, -0.35, -13), (24, -0.32, -10),
                (30, -0.55, -12)):
    k(root, "Hook", f, loc=(0, y, 0.02 if f else 0), rot=(p, 0, 0))
for f in range(4, 31, 3):
    k("Torso_Grp", "Hook", f, loc=(0.03 if (f // 3) % 2 else -0.03, 0, 0))
vk.fx_pop(dirtH, "Hook", 6, 18, grow=1.6, rise=(0, 0.3, 0.25))
vk.fx_pop(dirtH, "Hook", 18, 30, grow=1.6, rise=(0, 0.3, 0.25))
# ruade : tangage avant / arrière en étant tiré
for f, y, p, z in ((32, -0.6, 15, 0.2), (35, -0.8, -18, 0.35), (38, -1.0, 16, 0.25), (41, -1.2, -14, 0.3),
                   (44, -1.3, 8, 0.1), (47, 0, 0, 0)):
    k(root, "Hook", f, loc=(0, y, z), rot=(p, 0, 0))
for f, a in ((32, 0), (35, 30), (38, -25), (41, 25), (44, 0)):
    for leg in ("LegBL_Grp", "LegBR_Grp"):
        k(leg, "Hook", f, rot=(a, 0, 0))
vk.fx_pop(leafH, "Hook", 32, 46, grow=2.0, rise=(0, 0.6, 0.4), spin=(0, 0, 60))

# Attack : tête baissée, recul, charge, coup de boutoir (tête qui remonte), épines qui jaillissent
for f, y, p in ((0, 0, 0), (8, 0.35, 4), (14, 0.35, 4), (20, -1.4, -3), (24, -1.7, 0), (30, -1.6, 0), (44, 0, 0)):
    k(root, "Attack", f, loc=(0, y, 0), rot=(p, 0, 0))
for f, a in ((0, 0), (8, 18), (20, 22), (23, -28), (28, -10), (36, 0)):
    k("Head_Grp", "Attack", f, rot=(a, 0, 0))
gallop("Attack", 14, 22, 8, 45, 0.15, 5)
for f in (24, 44):
    for leg in LEGS:
        k(leg, "Attack", f, rot=(0, 0, 0))
    k("Torso_Grp", "Attack", f, loc=(0, 0, 0), rot=(0, 0, 0))
for f, s in ((0, 3.0), (8, 6.0), (24, 8.0), (34, 3.0)):
    km("eye", "Attack", f, s)
vk.fx_pop(thorns, "Attack", 23, 38, grow=2.6, rise=(0, -0.4, 0.5), spin=(0, 0, 40))
vk.fx_pop(dirtF, "Attack", 18, 28, grow=1.8, rise=(0, 0.5, 0.3))

vk.finalize_anim()
vk.studio()
if RENDER:
    vk.render_views(OUT, ("front", "side", "back", "front34"))
if ANIM:
    vk.anim_sheet(OUT)
vk.save(OUT, "brier_boar.blend")
