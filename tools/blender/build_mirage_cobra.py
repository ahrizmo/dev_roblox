"""Mirage-Cobra (Rare) : cobra d'ocre à cornes, collerette gravée de turquoise, flamme de cristal au bout de la queue.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_mirage_cobra.py -- --out assets\\monsters\\mirage_cobra [--norender] [--noanim]
Coordonnées en pixels de la planche agrandie 2 fois (mesh_kit, desert_kit) ; exporté par export_monster_mesh.py.
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import desert_kit as dk  # noqa: E402
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
from desert_kit import cell, noise, prism  # noqa: E402
from mathutils import Vector  # noqa: E402
from voxel_kit import k  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/mirage_cobra")

HEX = {
    "ochre": "d99a42", "ochre_lt": "ecb656", "ochre_dk": "b87632", "ochre_dp": "7e4c22", "gold": "f2c95a", "belly": "e3bd86", "belly_lt": "f0d2a0", "belly_dk": "cb9c66",
    "teal_lt": "66dcb8", "teal": "3f9f88", "teal_dk": "2f7a6a", "ink": "1a1512", "sand": "e2c09c", "sand_lt": "f0d6b6", "sand_dk": "c9a27c", "amber": "e8962c", "amber_lt": "ffd878",
}
GLOW = {"rune": ("4fe8c0", 1.3), "eye": ("3ff0e0", 1.8), "flame": ("ffbe3c", 1.6), "flame_lt": ("fff0a8", 2.2), "fx_sand": ("ffd878", 0.7)}
mk.setup("MirageCobra", HEX, GLOW, px_height=530, height=3.5, texel=0.05, seed=31)
rnd = random.Random(14)
mk.group("Coil_Grp", (0, 30, 40))
mk.group("Neck_Grp", (0, -70, 90))
mk.group("Head_Grp", (0, -40, 400), "Neck_Grp")
mk.group("Gem_Grp", (0, -78, 500), "Head_Grp")
mk.group("Tail_Grp", (110, 120, 70))
mk.group("Sand_Grp", (0, 0, 0))

# ---------------- SOCLE DE SABLE ----------------
G = "Sand_Grp"
prism("Disc", G, [(0, dk.ngon(172, 176, 0, 18, 2)), (9, dk.ngon(164, 168, 0, 18, 2))], lambda x, y, z, n: "sand_lt" if cell(16, x, y) > 0.5 else "sand", px=14)
for i in range(54):
    a = i / 54 * math.tau + rnd.uniform(-0.05, 0.05)
    r = rnd.uniform(148, 190)
    s, h = rnd.uniform(18, 38), rnd.choice((10, 14, 18, 24, 32))
    mk.cbox(f"Stone{i}", (math.cos(a) * r, math.sin(a) * r, h / 2), (s * 1.3, s, h), rnd.choice(("sand", "sand_dk", "sand")), G, rot=(0, 0, 45 * rnd.randint(0, 3) * (i % 2)), ch=2, col_top="sand_lt")


def scale(x, y, z, side):
    r = cell(12, x, y, z)
    if r > 0.91 and side > -0.3:
        return "gold"
    return mk.mix("ochre_dk", "ochre_lt", 0.35 + 0.4 * cell(30, x, y, z) + 0.2 * side)


# ---------------- ANNEAU ----------------
G = "Coil_Grp"
ring = [(math.sin(a) * 104, 34 - math.cos(a) * 104, 60 + 8 * math.sin(a * 2)) for a in [math.tau * i / 14 for i in range(0, 14)]]
ring.append(ring[0])


def coil(s, a, p, n):
    if n.z < -0.55 or (n.z < -0.1 and p.z < 48):
        return "belly_dk"
    return scale(p.x, p.y, p.z, n.z)


dk.pipe("Coil", G, ring, [(42, 42), (42, 42)], coil, sides=10, px=10, sub=2, caps=(False, False))

# ---------------- COU DRESSÉ ----------------
G = "Neck_Grp"
NECK = [(0, 0, 40), (0, -70, 52), (0, -112, 110), (0, -104, 180), (0, -60, 254), (0, -26, 320), (0, -26, 372), (0, -52, 410)]


def neck(s, a, p, n):
    if n.y < -0.35 or (n.z < -0.6 and p.z > 60) or (p.z < 80 and n.y < -0.1):  # ventre rayé
        return ("belly_lt" if cell(20, p.x + 60, 4) > 0.5 else "belly") if int(s / 9) % 2 else "belly_dk"
    return scale(p.x, p.y, p.z, 0.3)


dk.pipe("Neck", G, NECK, [(42, 38), (46, 42), (46, 40), (44, 38), (40, 34), (38, 32), (38, 32), (38, 32)], neck, sides=8, px=10, sub=3, up=(1, 0, 0), e=4)

# ---------------- COLLERETTE : 16 colonnes par côté, creuse vers l'avant ----------------
HOOD = {}
BACK = {}
EDGE = {0: 5, 1: 6, 2: 7, 3: 8, 4: 8, 5: 9, 6: 10, 7: 11, 8: 11, 9: 12, 10: 13, 11: 13, 12: 14, 13: 14, 14: 15, 15: 15, 16: 16, 17: 16, 18: 16, 19: 16, 20: 16, 21: 16, 22: 15, 23: 15,
        24: 14, 25: 14, 26: 13, 27: 11, 28: 9, 29: 6}
FRONT = {  # motifs de la face avant (rangée depuis le bas : colonnes depuis l'axe)
    4: "5", 5: "5", 6: "56", 7: "56", 8: "567", 9: "567", 10: "678", 11: "5678", 12: "5789", 13: "589A", 14: "59A", 15: "569A", 16: "59ABC", 17: "ABCD", 18: "56BCD", 19: "67CD", 20: "7BCD",
    21: "5678ABC", 22: "9ABC", 23: "89", 24: "789A", 25: "89A"}
REAR = {4: "0", 5: "0", 6: "02", 7: "023", 8: "0124", 9: "0245", 10: "02456", 11: "0236", 12: "02457", 13: "02346", 14: "024", 15: "0123456789AB", 16: "0123456789ABC", 17: "0BCD", 18: "01234BD",
        19: "0346CD", 20: "0567C", 21: "05689B", 22: "0489B", 23: "378A", 24: "269A", 25: "129", 26: "0", 27: "1"}
for j, e in EDGE.items():
    for i in range(e):
        front, rear = "0123456789ABCDEF"[i] in FRONT.get(j, ""), "0123456789ABCDEF"[i] in REAR.get(j, "")
        for m in (15 - i, 16 + i):
            rim = i >= e - 2 or j < 3
            c = ("rune" if noise(i // 2, j // 2, 8) > 0.62 else "teal_lt" if noise(i, j, 6) > 0.35 else "teal") if front else ("ochre_lt" if noise(i, j) > 0.4 else "ochre") if rim else ("ochre_dp" if noise(i, j, 2) > 0.5 else "ochre_dk")
            HOOD[(m, j)] = (c, 26 if rim and not front else 16)
            BACK[(m, j)] = "teal" if rear else mk.mix("ochre", "ochre_lt", noise(m, j, 3)) if noise(m, j, 7) < 0.9 else "gold"


def cup(p):
    x, y, z = p
    t = (z - 150) / 300
    return (x, y - 34 + 208 * t - 149 * t * t - 0.0021 * x * x, z)


dk.slab_cells("Hood", G, HOOD, 32, 30, ((0, -28, 300), (1, 0, 0), (0, 0, 1), (0, -1, 0)), 10, back=BACK, side="ochre", xf=cup)

# ---------------- TÊTE ----------------
G = "Head_Grp"
C = 9


def skin(x, y, z, n):
    if n[2] > 0 and z > 446 and (abs(x) + abs(y + 96)) % 27 < 9 and abs(x) < 36 and -140 < y < -54:
        return "teal"
    if z < 390 and n[2] <= 0:
        return "belly_dk"
    return mk.mix("ochre", "ochre_lt", 0.3 + 0.6 * cell(18, x, y, z)) if cell(9, x, y, z) < 0.93 else "ochre_dk"


head = dk.union(dk.box(-63, 63, -135, -18, 396, 450), dk.box(-54, 54, -126, -18, 387, 459), dk.box(-36, 36, -198, -120, 387, 423), dk.box(-45, 45, -162, -120, 387, 432),
                dk.prof([(423, -190, -120), (450, -135, -120)], 36), dk.box(-72, 72, -72, -18, 405, 441))
dk.vox("Skull", G, C, (-81, -207, 387), (81, -9, 468), head, skin)
dk.vox("Jaw", G, C, (-36, -189, 369), (36, -36, 387), dk.box(-36, 36, -180, -36, 369, 387), lambda x, y, z, n: "belly" if cell(9, x, y) > 0.3 else "belly_dk")
for sx in (1, -1):
    mk.cbox(f"Nost{sx}", (17 * sx, -199, 407), (8, 5, 12), "ochre_dp", G, ch=0)
    mk.cbox(f"NostT{sx}", (17 * sx, -197, 424), (16, 14, 8), "ochre_lt", G, ch=0)
    mk.cbox(f"Socket{sx}", (54 * sx, -134, 420), (24, 6, 34), "ink", G, ch=0)
    mk.cbox(f"SocketS{sx}", (62.5 * sx, -116, 420), (6, 34, 34), "ink", G, ch=0)
    mk.cbox(f"Eye{sx}", (54 * sx, -137, 418), (15, 5, 24), "eye", G, ch=0, glow="eye")
    mk.cbox(f"EyeS{sx}", (65 * sx, -118, 418), (5, 16, 24), "eye", G, ch=0, glow="eye")
    mk.cbox(f"Brow{sx}", (54 * sx, -126, 442), (34, 34, 14), "ochre_lt", G, ch=2, rot=(0, -14 * sx, 0))
    for i, (x, y, z, w, h, r) in enumerate(((62, -42, 458, 38, 30, 0), (82, -42, 474, 32, 28, 0), (90, -44, 498, 26, 34, -6), (82, -46, 520, 16, 22, -16))):
        mk.cbox(f"Horn{sx}{i}", (x * sx, y, z), (w, w * 0.95, h), "ochre_dk" if i < 2 else "ochre", G, ch=3, rot=(0, r * sx, 0), col_top="gold" if i > 1 else "ochre_lt", taper=(0.85, 0.85))
GEM = [".....G.....", ".G..GGG..G.", "..G.....G..", "...GGGGG...", ".G.GTTTG.G.", "GG.GTTTG.GG", ".G.GTTTG.G.", "...GGGGG...", "..G.....G..", ".G..GGG..G.", ".....G....."]
dk.slab("Gem", "Gem_Grp", GEM, {"G": ("gold", 9), "T": ("rune", 22)}, ((0, -78, 500), (1, 0, 0), (0, 0, 1), (0, -1, 0)), 6, 9)

# ---------------- QUEUE ET FLAMME DE CRISTAL ----------------
G = "Tail_Grp"
dk.pipe("Tail", G, [(70, 96, 58), (120, 124, 60), (166, 146, 54), (186, 150, 72), (188, 150, 108)], [(34, 30), (28, 24), (20, 18), (17, 16), (13, 13)], coil, sides=8, px=10, sub=2)
F = Vector((188, 150, 100))
for i, (dx, dy, dz, d, r, L, lt) in enumerate(((0, 0, 4, (0, 0, 1), 24, 122, 1), (0, -16, 6, (0, -0.12, 1), 13, 92, 0), (0, 0, 0, (0.55, 0.1, 1), 14, 88, 1), (0, 0, 0, (-0.6, 0.1, 1), 14, 84, 0), (0, 0, 0, (0.1, -0.6, 1), 14, 82, 1), (0, 0, 0, (0, 0.65, 1), 13, 80, 0),
                                              (8, 0, 0, (1, 0.3, 0.7), 10, 56, 0), (-8, 0, 0, (-1, -0.3, 0.7), 10, 54, 1), (0, -6, 0, (0.4, -1, 0.7), 10, 52, 0))):
    if i in (1, 4, 6):
        dk.crystal(f"Flame{i}", tuple(F + Vector((dx, dy, dz))), d, r, L, G, glow="flame")
    else:
        dk.crystal(f"Flame{i}", tuple(F + Vector((dx, dy, dz))), d, r, L, G, col="amber", col_top="amber_lt")
mk.cbox("FlameCore", tuple(F + Vector((0, -18, 34))), (20, 20, 24), "flame_lt", G, ch=0, glow="flame_lt")
for i, (x, y, z) in enumerate(((44, 0, 90), (-40, 12, 110), (30, -34, 40), (-46, -10, 50), (52, 20, 30))):
    mk.cbox(f"Twk{i}", tuple(F + Vector((x, y, z))), (6, 6, 6), "flame_lt", G, ch=0, glow="flame_lt", rot=(45, 35, 0))

vk.ground()
# ---------------- ANIMATIONS ----------------
fx = vk.fx_burst("FX_Mirage", (0, -1.8, 1.6), 18, 0.09, "fx_sand", radius=0.8, spread_z=0.6, seed=2)
for seg, amp in (("Move", 9), ("Idle", 5)):
    dk.anim_sway("Neck_Grp", seg, amp, axis=1)
    dk.anim_sway("Head_Grp", seg, amp, axis=2, phase=0.25)
    dk.anim_spin("Gem_Grp", (seg,))
dk.anim_hook("Head_Grp", 0.5)
for f, a in ((0, 0), (10, -14), (17, 26), (26, 14), (40, 0)):
    k("Neck_Grp", "Attack", f, rot=(a, 0, 0))
dk.anim_attack("Head_Grp", back=0, lunge=0.1, fx=fx, glow="rune")
mk.done(OUT, "mirage_cobra.blend", RENDER, ANIM)
