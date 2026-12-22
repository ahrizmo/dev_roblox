"""Grimopaille (Mythique) : chat-épouvantail encapuchonné qui lévite au-dessus de son cercle de runes, bras de bois et de
paille, sourire rougeoyant, queue-lanterne, grimoire et petit chat fantôme en orbite ; au plus près de la planche.

Re-exécutable (racine du repo) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\build_grimopaille.py -- --out assets\\monsters\\grimopaille [--norender] [--noanim]
Coordonnées en pixels de la planche (mesh_kit) ; exporté en maillages par export_monster_mesh.py.
Animations (48 images chacune) : Move (lévitation désarticulée et saccadée), Idle (tête penchée, grimoire qui s'ouvre
et tourne, lanterne instable), Hook (pantin qui griffe le vide, grimoire affolé), Attack (se fige, gueule éblouissante,
corbeaux de paille et runes sombres).
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
from voxel_kit import k, km  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/grimopaille")

HEX = {
    "cloth": "474060", "cloth_dk": "342e48", "cloth_lt": "5a5275", "rim": "2a2634",
    "burlap": "8d6e4e", "burlap_dk": "6a5038", "purple": "5b4668", "patch_tan": "a3835a", "patch_purp": "7a5273",
    "straw": "d0ae72", "straw_dk": "a58350", "wood": "80613f", "wood_dk": "5c442e", "rope": "a47c4d", "bone": "e2cda4",
    "fur": "3a3050", "fur_dk": "2a2339", "ear_in": "8d5a72", "void": "0d080a", "nose": "e0828e",
    "iron": "5f4d4c", "iron_dk": "433636", "book": "49306a", "book_dk": "33224c", "page": "ecdcc0", "page_dk": "cdb892",
    "ink": "8a5f52", "gold": "d39a3e", "disc": "46345f", "disc_dk": "33264a", "ghost_in": "3b2570", "thread": "d9b98a",
    "fx_crow": "1e1a22",
}
GLOW = {
    "eye": ("ff2f33", 3.0),
    "eye_hot": ("ff8f86", 4.0),
    "grin": ("ff4a26", 2.5),
    "grin_hot": ("ffb45e", 3.5),
    "lamp": ("ff8436", 4.0),
    "lamp_hot": ("ffe0a0", 5.0),
    "sigil": ("ff5a50", 1.6),
    "ghost": ("9a4fe0", 1.0),
    "ghost_eye": ("ffb0f0", 2.5),
    "ring": ("b765e6", 1.4),
    "fx_rune": ("b040ff", 2.5),
}
mk.setup("Grimopaille", HEX, GLOW, px_height=380, height=3.85, texel=0.045, seed=51)
rnd = random.Random(13)

mk.group("Legs_Grp", (0, 8, 50))
mk.group("Torso_Grp", (0, 0, 90))
mk.group("Head_Grp", (0, 0, 156))
mk.group("ArmL_Grp", (50, 0, 146))
mk.group("ArmR_Grp", (-50, 0, 146))
mk.group("Tail_Grp", (0, 46, 66))
mk.group("TailLamp_Grp", (158, 128, 178), "Tail_Grp")
BC = (-160, -10, 128)  # reliure du grimoire
mk.group("Book_Grp", (0, 0, 128))
mk.group("BookL_Grp", BC, "Book_Grp")
mk.group("BookR_Grp", BC, "Book_Grp")
mk.group("Ghost_Grp", (0, 0, 225))
mk.group("Disc_Grp", (0, 0, -40))


def sym_ring(y, pts):
    """Anneau fermé symétrique : points du côté gauche, de haut en bas (x = 0 au premier et au dernier)."""
    right = [(x, y, z) for x, z in pts]
    left = [(-x, y, z) for x, z in reversed(pts) if x]
    return right + left


def rag(name, p, d, n, L, w, col, grp, tip=0.5, col2=None, th=3.0, teeth=2):
    """Lambeau d'étoffe au bas déchiqueté en dents."""
    from mathutils import Vector

    d, n = Vector(d).normalized(), Vector(n)
    n = (n - d * n.dot(d)).normalized()
    s = d.cross(n)
    p = Vector(p)
    out = []
    for q in range(teeth):
        x0, x1 = -w / 2 + w * q / teeth, -w / 2 + w * (q + 1) / teeth
        l1 = L * rnd.uniform(1 - tip * 0.6, 1.0)
        xm = (x0 + x1) / 2 + rnd.uniform(-0.15, 0.15) * w / teeth
        flat = [p + s * x0, p + s * x1, p + s * (x1 * 1.05) + d * L * (1 - tip), p + s * xm + d * l1, p + s * (x0 * 1.05) + d * L * (1 - tip)]
        pts = [tuple(v + n * h) for v in flat for h in (-th / 2, th / 2)]
        out += mk.hull(f"{name}_{q}", pts, col2 or mk.shade(col, 0.8), grp, col_top=col)
    return out


# ---------------- PATTES DE CHAT ----------------
G = "Legs_Grp"
for sx in (1, -1):
    x = 28 * sx
    mk.hull(f"Thigh{sx}", [(x + a * 14, y, z) for a in (-1, 1) for y, z in ((-12, 60), (18, 60), (24, 36), (14, 20), (-8, 24), (-14, 42))], "fur_dk", G,
            col_top="fur")
    mk.hull(f"Shin{sx}", [(x + a * 12, y, z) for a in (-1, 1) for y, z in ((-6, 34), (20, 36), (14, 8), (-8, 8))], "fur_dk", G, col_top="fur")
    mk.cbox(f"Paw{sx}", (x, -6, 8), (30, 36, 16), "fur_dk", G, ch=4, col_top="fur", taper=(0.85, 0.8))
    for t in (-1, 0, 1):
        mk.cbox(f"Toe{sx}{t}", (x + t * 9, -25, 6), (8, 8, 11), "fur", G, ch=2)
        mk.cbox(f"Pad{sx}{t}", (x + t * 9, 12, 3), (6, 3, 5), "ear_in", G, ch=0)

# ---------------- CORPS : toile de jute rapiécée ----------------
G = "Torso_Grp"


def ring(rx, ry, z, n=12, cy=0.0, jag=0.0):
    return [(math.cos(a) * rx, cy + math.sin(a) * ry, z + (jag * (-1) ** i if jag else 0)) for i, a in ((i, (i + 0.5) / n * math.tau) for i in range(n))]


robe = mk.loft("Robe", [ring(38, 32, 60), ring(52, 40, 74), ring(50, 39, 92), ring(47, 37, 118), ring(38, 32, 146), ring(28, 26, 160)],
               lambda i, j: "purple" if (3 <= j < 8) == (i > 1) and j % 5 else ("burlap_dk" if (i + j) % 3 == 0 else "burlap"), G, facet=0.08)
hr = mk.surface(robe)
for i in range(13):  # jupe en lambeaux
    a = i / 13 * math.tau + 0.1
    c, s = math.cos(a), math.sin(a)
    front = s < 0
    col = ("burlap", "burlap_dk", "purple", "burlap", "patch_tan", "burlap", "purple")[i % 7] if front else ("cloth_dk", "burlap_dk")[i % 2]
    rag(f"Skirt{i}", (c * 49, s * 38, 88), (c * 0.28, s * 0.28, -1), (c, s, 0.1), rnd.uniform(46, 62), 30, col, G)
for z, rx, ry, r in ((89, 53, 42, 4.2), (84, 53, 42, 3.4)):
    mk.tube(f"Belt{z}", ring(rx, ry, z, 16) + [ring(rx, ry, z, 16)[0]], r, "rope", G, sides=5, sub=1)
mk.ball("Knot", (22, -43, 87), 7, "rope", G, sub=1)
mk.tube("KnotEnd", [(22, -45, 84), (28, -48, 70), (26, -47, 60)], [3.4, 3], "rope", G, sides=5, sub=2)
for i, (x, z, w, h, c) in enumerate(((-26, 118, 20, 22, "patch_purp"), (30, 108, 18, 20, "patch_tan"), (-14, 100, 14, 12, "purple"))):
    p, n = hr((x, -300, z), (0, 1, 0))
    mk.patch(f"RobePatch{i}", p, n, w, h, c, "thread", G, spin=12 - i * 14)

# cape : dos et côtés, ouverte devant, bas en lambeaux
CN = 13


def cape_ring(rx, ry, cy, z, drop=0.0):
    out = []
    for i in range(CN):
        a = math.radians(-32 + i * (244 / (CN - 1)))
        out.append((math.cos(a) * rx, cy + math.sin(a) * ry, z - drop * ((i * 7) % 3)))
    return out


C1 = [cape_ring(46, 36, 4, 156), cape_ring(62, 46, 8, 128), cape_ring(74, 56, 12, 92), cape_ring(84, 66, 16, 60), cape_ring(88, 74, 18, 48)]
rows = C1 + [[(x * 0.95, y * 0.95 + 1, z) for x, y, z in r_] for r_ in reversed(C1)]
cape = mk.loft("Cape", [list(col) for col in zip(*rows)], lambda i, j: "cloth" if j < 5 else "cloth_dk", G, facet=0.12)
hc = mk.surface(cape)
for i in range(12):
    a = math.radians(-30 + i * (240 / 11))
    c, s = math.cos(a), math.sin(a)
    rag(f"CapeRag{i}", (c * 85, 17 + s * 71, 58), (c * 0.16, s * 0.2, -1), (c, s, 0.1), rnd.uniform(34, 58), 38, "cloth" if i % 3 else "cloth_lt", G, th=4)
for i, (o, d, w, h, c, sp) in enumerate((((-22, 300, 104), (0, -1, 0), 30, 32, "patch_tan", 4), ((36, 300, 96), (0, -1, 0), 26, 28, "patch_purp", -8),
                                         ((300, 30, 100), (-1, 0, 0), 22, 34, "patch_tan", 6), ((-300, 36, 84), (1, 0, 0), 22, 26, "patch_purp", -10))):
    p, n = hc(o, d)
    if p is not None:
        mk.patch(f"CapePatch{i}", p, n, w, h, c, "thread", G, spin=sp)
# collerette déchiquetée, corde et brins de paille au cou
for i in range(14):
    a = i / 14 * math.tau + 0.12
    c, s = math.cos(a), math.sin(a)
    L = 60 if s > -0.6 else 32
    rag(f"Collar{i}", (c * 40, s * 34 + 2, 158), (c * 0.95, s * 0.8, -0.72), (c * 0.7, s * 0.7, 0.9), L, 30, "cloth_lt" if i % 3 == 0 else "cloth", G, th=4, teeth=1)
mk.tube("NeckRope", ring(48, 42, 155, 16) + [ring(48, 42, 155, 16)[0]], 4.4, "rope", G, sides=5, sub=1)
for i in range(16):
    a = i / 16 * math.tau
    c, s = math.cos(a), math.sin(a)
    p = (c * 48, s * 42, 153)
    mk.tube(f"NeckStraw{i}", [p, (p[0] + c * 9, p[1] + s * 9, 145 - (i % 3) * 3), (p[0] + c * 13, p[1] + s * 13, 136 - (i % 4) * 4)], [2.6, 1.6], "straw", G,
            sides=4, sub=1, col2="straw_dk", smooth=False)


def lantern(name, x, y, z, s, grp):
    """Petite lanterne : socle, montants, flamme, chapeau, anneau ; s = échelle."""
    mk.cbox(f"{name}Base", (x, y, z - 17 * s), (30 * s, 30 * s, 6 * s), "iron_dk", grp, ch=1.5 * s, col_top="iron")
    mk.cbox(f"{name}Lid", (x, y, z + 15 * s), (32 * s, 32 * s, 6 * s), "iron_dk", grp, ch=1.5 * s, col_top="iron")
    mk.cbox(f"{name}Cap", (x, y, z + 21 * s), (22 * s, 22 * s, 8 * s), "iron", grp, ch=2 * s, taper=(0.6, 0.6))
    mk.cbox(f"{name}Ring", (x, y, z + 28 * s), (9 * s, 4 * s, 10 * s), "iron_dk", grp, ch=1 * s)
    mk.cbox(f"{name}Core", (x, y, z - 1 * s), (20 * s, 20 * s, 27 * s), "lamp", grp, ch=0, glow="lamp")
    for i, (dx, dy) in enumerate(((1, 1), (-1, 1), (1, -1), (-1, -1))):
        mk.cbox(f"{name}Post{i}", (x + dx * 11.5 * s, y + dy * 11.5 * s, z - 1 * s), (5 * s, 5 * s, 27 * s), "iron", grp, ch=0)


lantern("ChestLamp", 0, -58, 118, 1.15, G)
mk.tube("ChestCrack", [(-1, -70.5, 128), (5, -70.5, 122), (-4, -70.5, 114), (3, -70.5, 107)], 2, "iron_dk", G, sides=4, sub=1, smooth=False)
mk.tube("ChestHang", [(0, -46, 156), (0, -58, 150)], 3, "rope", G, sides=5, sub=1)

# ---------------- TÊTE : capuche à facettes ----------------
G = "Head_Grp"
RIM = [(0, 283), (46, 262), (82, 222), (78, 184), (46, 154), (0, 148)]
hood_rings = [
    sym_ring(-70, [(0, 274), (42, 254), (74, 219), (70, 186), (42, 158), (0, 153)]),
    sym_ring(-84, RIM),
    sym_ring(-52, [(0, 312), (58, 280), (98, 214), (90, 172), (52, 144), (0, 138)]),
    sym_ring(-8, [(0, 330), (64, 292), (104, 204), (96, 162), (54, 138), (0, 134)]),
    sym_ring(38, [(0, 322), (58, 280), (96, 198), (88, 160), (50, 138), (0, 134)]),
    sym_ring(72, [(0, 280), (40, 250), (70, 196), (64, 166), (38, 148), (0, 144)]),
    sym_ring(82, [(0, 248), (22, 236), (40, 200), (38, 176), (22, 160), (0, 156)]),
]
hood = mk.loft("Hood", hood_rings, lambda i, j: "void" if i == 0 else ("rim" if i == 1 else mk.mix("cloth_dk", "cloth_lt", (hood_rings[i][j][2] - 134) / 200)),
               G, facet=0.14)
hh = mk.surface(hood)
mk.hull("Void", [(x * 0.93, -71.5 + d, 213 + (z - 213) * 0.93) for x0, z in ((42, 254), (74, 219), (70, 186), (42, 158)) for x in (x0, -x0) for d in (0, 4)]
        + [(0, -71.5, 268), (0, -71.5, 157)], "void", G)
# ourlet usé du bord de la capuche
mk.tube("HoodRim", [(x, -84, z) for x, _, z in sym_ring(0, RIM)] + [(0, -84, 283)], 5, "cloth_dk", G, sides=5, sub=1, col2="cloth_dk", smooth=False)
for i, (x, z) in enumerate(((22, 272), (-16, 275), (64, 242), (-66, 240))):
    mk.spike(f"RimTear{i}", (x, -86, z), (0, 0.1, -1), 13, 9, "cloth_dk", "cloth", G)
# pointe du chapeau, repliée vers l'arrière
mk.tube("HatTip", [(0, 0, 272), (0, 34, 300), (0, 70, 312), (0, 102, 302), (0, 118, 278), (0, 108, 260), (0, 100, 266)], [58, 44, 30, 20, 13, 9, 5], "cloth", G,
        sides=7, sub=2, col2="cloth_dk", smooth=False)
for i, y in enumerate((50, 58)):
    mk.tube(f"HatStitch{i}", [(12 + i * 2, y + 4, 340 - i * 4), (20, y + 8, 335 - i * 5)], 1.6, "straw", G, sides=4, sub=1)

# visage : braises
FY = -77


def ember(name, pts, key, y, sym=True):
    mk.hull(name, [(x, y + d, z) for x, z in pts for d in (0, 5)], key, G, sym=sym, glow=key)


ember("Eye", [(14, 226), (24, 215), (38, 214), (50, 226), (54, 250), (42, 247), (20, 235)], "eye", FY)
ember("EyeHot", [(25, 224), (36, 222), (43, 232), (41, 239), (28, 232)], "eye_hot", FY - 2)
mk.hull("Nose", [(-7, -80, 207), (7, -80, 207), (0, -82, 198), (-6, -74, 206), (6, -74, 206), (0, -74, 199)], "nose", G)
# gueule : arc en dents de scie, bord interne plus chaud
TOP = [(-58, 206), (-46, 190), (-38, 196), (-28, 184), (-19, 191), (-9, 181), (0, 187), (9, 181), (19, 191), (28, 184), (38, 196), (46, 190), (58, 206)]
BOT = [(-54, 198), (-48, 176), (-38, 183), (-30, 166), (-20, 175), (-11, 163), (0, 170), (11, 163), (20, 175), (30, 166), (38, 183), (48, 176), (54, 198)]
for i in range(12):
    q = [TOP[i], TOP[i + 1], BOT[i + 1], BOT[i]]
    ember(f"Grin{i}", q, "grin", FY, sym=False)
    cx, cz = sum(p[0] for p in q) / 4, sum(p[1] for p in q) / 4
    if 1 < i < 10:
        ember(f"GrinHot{i}", [(cx + (x - cx) * 0.7, cz - 3 + (z - cz) * 0.42) for x, z in q], "grin_hot", FY - 2, sym=False)

# oreilles de chat
mk.hull("Ear", [(40, -22, 286), (78, -20, 236), (52, 16, 290), (84, 12, 240), (62, -30, 262), (96, -6, 312), (90, -8, 306), (92, -14, 270), (66, -14, 296)],
        "cloth_dk", G, col_top="cloth_lt", sym=True)
mk.hull("EarIn", [(52, -32, 276), (78, -30, 244), (90, -17, 298), (66, -31, 258), (89, -20, 270), (70, -22, 286), (64, -24, 262)], "patch_purp", G,
        col_top="ear_in", sym=True)
# paille : gerbes aux oreilles et moustaches
for i, (p, d, L) in enumerate((
    ((84, -18, 252), (1, -0.3, 0.55), 34), ((86, -16, 246), (1, -0.4, 0.1), 40), ((84, -14, 240), (1, -0.2, -0.35), 34), ((88, 0, 250), (1, 0.4, 0.4), 34),
    ((86, 4, 242), (1, 0.5, -0.1), 36), ((60, -26, 272), (0.3, -0.7, 0.6), 24), ((66, -26, 262), (0.2, -0.9, 0.2), 26), ((46, -18, 296), (0.35, -0.4, 1), 34),
    ((52, -12, 296), (0.6, 0, 1), 30), ((90, -30, 184), (1, -0.2, -0.3), 26))):
    q = [p[j] + d[j] * L * 0.55 for j in range(3)], [p[j] + d[j] * L + (0, 0, -4)[j] for j in range(3)]
    mk.tube(f"EarStraw{i}", [p, *q], [3.4, 3, 1.6], "straw_dk" if i % 3 == 0 else "straw", G, sides=4, sub=1, col2="straw", smooth=False, sym=True)
for i, (z, dz, L) in enumerate(((212, 5, 50), (198, -2, 46), (186, -10, 38))):
    mk.tube(f"Whisker{i}", [(58, -82, z), (58 + L * 0.5, -92, z + dz * 0.7), (58 + L, -88, z + dz)], [2.6, 2.4, 1.2], "straw", G, sides=4, sub=1, sym=True,
            smooth=False)
for i, (o, d, w, h, c, sp) in enumerate((
    ((-24, -300, 292), (0, 1, 0), 30, 26, "patch_tan", 14), ((30, -300, 290), (0, 1, 0), 24, 22, "patch_tan", -18), ((-50, 300, 212), (0, -1, 0), 28, 28, "patch_purp", 8),
    ((44, 300, 224), (0, -1, 0), 28, 32, "patch_tan", -10), ((300, 10, 210), (-1, 0, 0), 24, 28, "patch_purp", 12), ((-300, 16, 224), (1, 0, 0), 26, 26, "patch_tan", -8),
    ((300, -30, 292), (-1, 0, 0), 28, 22, "patch_tan", 10))):
    p, n = hh(o, d)
    if p is not None:
        mk.patch(f"HoodPatch{i}", p, n, w, h, c, "thread", G, spin=sp)

# ---------------- BRAS DE BOIS ET DE PAILLE ----------------
for side, sx in (("L", 1), ("R", -1)):
    G = f"Arm{side}_Grp"
    S0, EL, WR, HD = (52, -2, 146), (84, -14, 118), (112, -30, 88), (128, -40, 66)
    for i, (ox, oy) in enumerate(((0, -6), (6, 5), (-7, 4))):
        P = [((p[0] + ox) * sx, p[1] + oy, p[2] + (ox if j == 1 else 0)) for j, p in enumerate((S0, EL, WR))]
        mk.tube(f"Stick{side}{i}", P, [5, 5.5, 4.5], ("wood", "wood_dk", "straw_dk")[i], G, sides=5, sub=1, smooth=False)
    for i, t in enumerate((0.12, 0.5, 0.66)):
        a, b = (S0, EL) if t < 0.5 else (EL, WR)
        f = t * 2 % 1
        c = [a[j] + (b[j] - a[j]) * f for j in range(3)]
        mk.cbox(f"Wrap{side}{i}", (c[0] * sx, c[1], c[2]), (24, 22, 7), "rope", G, rot=(0, 42 * sx, 0), ch=2)
    # manchette de paille
    for i in range(12):
        a = i / 12 * math.tau
        u, v = math.cos(a), math.sin(a)
        c = (108 + u * 8, -28 + v * 11, 92 + u * 9)
        mk.tube(f"Cuff{side}{i}", [(c[0] * sx, c[1], c[2]), ((c[0] - 16 + u * 13) * sx, c[1] + 8 + v * 15, c[2] + 18 + u * 9)], [3.4, 1.8], "straw_dk", G, sides=4, sub=1,
                col2="straw", smooth=False)
    mk.cbox(f"CuffBand{side}", (108 * sx, -28, 90), (30, 30, 9), "rope", G, rot=(0, 42 * sx, 0), ch=3)
    # paume en lattes et doigts griffus
    for i in range(4):
        o = (i - 1.5) * 9
        mk.cbox(f"Palm{side}{i}", (122 * sx + o * 0.55 * sx, -38 - o * 0.75, 72 + o * 0.2), (10, 10, 36), ("wood", "wood_dk")[i % 2], G, rot=(16, 30 * sx, 0), ch=2, col_top="straw_dk")
        b = ((130 + o * 0.7) * sx, -44 - o * 0.95, 57)
        mk.tube(f"Finger{side}{i}", [b, (b[0] + (9 + o * 0.35) * sx, b[1] - 7, b[2] - 14), (b[0] + (8 + o * 0.45) * sx, b[1] - 10, b[2] - 28),
                                     (b[0] + (1 + o * 0.4) * sx, b[1] - 13, b[2] - 40)], [5.4, 5, 4.2, 1], "wood", G, sides=5, sub=2, col2="bone", smooth=False)
    mk.tube(f"Thumb{side}", [(114 * sx, -46, 66), (102 * sx, -58, 54), (102 * sx, -62, 40)], [5, 4.4, 1], "wood", G, sides=5, sub=2, col2="bone", smooth=False)

# ---------------- QUEUE + LANTERNE ----------------
G = "Tail_Grp"
TP = [(0, 46, 66), (34, 78, 48), (76, 100, 54), (108, 112, 92), (118, 120, 140), (134, 126, 176), (160, 128, 190), (178, 128, 188)]
mk.tube("Tail", TP, [14, 15, 15, 14, 13, 13, 12, 10], "fur_dk", G, sides=7, sub=3, col2="fur", smooth=False)
for i, p in enumerate(((78, 101, 55), (110, 113, 98), (119, 121, 144), (137, 127, 178))):
    mk.tube(f"TailStitch{i}", [(p[0] - 10, p[1] - 12, p[2] - 4), (p[0] + 2, p[1] - 14, p[2] + 2), (p[0] + 10, p[1] - 10, p[2] + 8)], 1.8, "straw_dk", G, sides=4, sub=1)
ringp = [(158 + math.cos(a) * 0, 128 + math.cos(a) * 15, 189 + math.sin(a) * 15) for a in (i / 8 * math.tau for i in range(9))]
mk.tube("TailRope", ringp, 3.4, "rope", G, sides=5, sub=1)
lantern("TL", 158, 128, 138, 1.15, "TailLamp_Grp")
mk.tube("TLHook", [(158, 128, 168), (158, 128, 178)], 2.4, "iron_dk", "TailLamp_Grp", sides=5, sub=1)

# ---------------- GRIMOIRE : ouvert à plat, incliné vers l'arrière, couvertures visibles de face ----------------
from mathutils import Matrix, Vector  # noqa: E402

HN = Vector((0.0, 0.62, 0.78)).normalized()  # normale des pages
HA = Vector((0, -0.78, 0.62)).normalized()  # axe de la reliure (monte vers l'avant)
for side, sg in (("L", 1), ("R", -1)):
    G = f"Book{side}_Grp"
    R = Matrix.Rotation(math.radians(20) * -sg, 3, HA)
    ax, nn = R @ Vector((sg, 0, 0)), R @ HN
    if nn.dot(HN) < 0:
        nn = -nn
    if ax.z < 0:  # les pages remontent sur les bords
        R = Matrix.Rotation(math.radians(20) * sg, 3, HA)
        ax, nn = R @ Vector((sg, 0, 0)), R @ HN

    def slab(name, u0, u1, v0, v1, h0, h1, col, glow=None, c2=None):
        mk.hull(name, [tuple(Vector(BC) + ax * u + HA * v + nn * h) for u in (u0, u1) for v in (v0, v1) for h in (h0, h1)], col, G, col_top=c2, glow=glow)

    slab(f"Cover{side}", 0, 62, -39, 39, -4, 1, "book_dk", c2="book")
    slab(f"Pages{side}", 1, 56, -34, 34, 1, 9, "page_dk", c2="page")
    slab(f"PageTop{side}", 2, 53, -32, 32, 9, 11, "page")
    for i in range(6):
        slab(f"Line{side}{i}", 9, 46 - (i * 7) % 13, 24 - i * 9, 26.5 - i * 9, 11, 11.8, "ink")
    slab(f"Drawing{side}", 14, 30, -6, 12, 11, 12, "patch_purp")
    for i, v in enumerate((-37, 37)):
        slab(f"Corner{side}{i}", 50, 63, v - 5 if v > 0 else v - 3, v + 3 if v > 0 else v + 5, -5.5, 10, "gold")
    # sceau rougeoyant sur la couverture
    c = 32
    P = [tuple(Vector(BC) + ax * (c + math.cos(a) * 13) + HA * math.sin(a) * 13 - nn * 5) for a in (i / 10 * math.tau for i in range(11))]
    mk.tube(f"Sigil{side}", P, 1.8, "sigil", G, sides=4, sub=1, glow="sigil", smooth=False)
    for i in range(4):
        a = i / 4 * math.pi
        q = [tuple(Vector(BC) + ax * (c + math.cos(a) * t) + HA * math.sin(a) * t - nn * 5) for t in (-19, 19)]
        mk.tube(f"SigilRay{side}{i}", q, 1.3, "sigil", G, sides=4, sub=1, glow="sigil", smooth=False)
mk.hull("Spine", [tuple(Vector(BC) + Vector((x, 0, 0)) + HA * v + HN * h) for x in (-6, 6) for v in (-40, 40) for h in (-6, 1)], "book_dk", "BookL_Grp", col_top="book")

# ---------------- CHAT FANTÔME (pixels) ----------------
G = "Ghost_Grp"
ART = ("G.........G",
       "GG.......GG",
       "GIG.....GIG",
       "GIIGGGGGIIG",
       "GIIIIIIIIIG",
       "GIEEIIIEEIG",
       "GIIEIIIEIIG",
       "GIIIIEIIIIG",
       "GIIIEIEIIIG",
       ".GIIIIIIIG.",
       "..GGGGGGG..")
PX = 4.2
GX, GZ = -152, 226


def art(x, z):
    c, r_ = int((x - GX) / PX + 5.5), int((GZ - z) / PX + 5.5)
    return ART[r_][c] if 0 <= r_ < 11 and 0 <= c < 11 else "."


def ghost_fill(X, Y, Z):
    import numpy as np

    return np.vectorize(lambda x, z: art(x, z) != ".")(X, Z) & ((np.abs(Y + 10) < 9) | ((np.abs(X - GX) < 17) & (np.abs(Z - GZ) < 14)))


def ghost_color(x, y, z, n):
    ch = art(x, z)
    if ch == "E" and n[1] < 0:
        return "ghost_eye"
    return "ghost" if ch == "G" else mk.mix("ghost_in", "6a3fb0", max(0, (GZ + 8 - z) / 40))


mk.vgrid("Ghost", G, PX, (GX - 5.5 * PX, -10 - 3.5 * PX, GZ - 5.5 * PX), (GX + 5.5 * PX, -10 + 3.5 * PX, GZ + 5.5 * PX), ghost_fill, ghost_color)
for i, (x, z, s) in enumerate(((-158, 200, 14), (-166, 194, 13), (-175, 191, 11), (-184, 194, 10), (-190, 201, 8), (-187, 208, 6), (-196, 220, 4), (-150, 198, 11))):
    mk.cbox(f"Wisp{i}", (x, -10, z), (s, s * 0.8, s * 0.8), "ghost", G, ch=0, glow="ghost")

# ---------------- CERCLE DE RUNES SOUS LES PIEDS ----------------
G = "Disc_Grp"
E = []
for i in range(24):  # bord crénelé
    a = (i + 0.5) / 24 * math.tau
    r_ = 98 if i % 2 else 93
    E.append((math.cos(a) * r_, math.sin(a) * r_))
mk.loft("Disc", [[(x * 0.96, y * 0.96, -47) for x, y in E], [(x, y, -43) for x, y in E], [(x, y, -36) for x, y in E], [(x * 0.97, y * 0.97, -34) for x, y in E]],
        lambda i, j: "disc_dk" if i < 2 else "disc", G, facet=0.1)
for nm, r_, w in (("Out", 84, 1.7), ("Mid", 74, 1.2), ("In", 40, 1.6)):
    mk.tube(f"Ring{nm}", [(math.cos(a) * r_, math.sin(a) * r_, -33.6) for a in (i / 28 * math.tau for i in range(29))], w, "ring", G, sides=4, sub=1, glow="ring",
            smooth=False)
for i in range(2):
    P = [(math.sin(a) * 74, math.cos(a) * 74, -33.6) for a in (math.pi * i + q / 3 * math.tau for q in range(4))]
    for q in range(3):
        mk.tube(f"Star{i}{q}", P[q : q + 2], 1.3, "ring", G, sides=4, sub=1, glow="ring", smooth=False)

vk.ground()

# ---------------- EFFETS ----------------
crows = vk.fx_burst("FX_Crows", (1.6, 1.3, 1.9), 12, 0.14, "fx_crow", radius=0.8, spread_z=0.6, seed=1)
runes = vk.fx_burst("FX_DarkRunes", (1.6, 1.3, 1.9), 14, 0.09, "fx_rune", radius=1.0, spread_z=0.8, seed=2)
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
    k(root, "Move", f, loc=(r.uniform(-0.15, 0.15), 0, 0.05 + r.uniform(0, 0.25)),
      rot=(r.uniform(-10, 10), r.uniform(-18, 18), 0), interp="CONSTANT")
    k("Head_Grp", "Move", f, rot=(0, r.uniform(-25, 25), 0), interp="CONSTANT")
    arms("Move", f, r.uniform(-10, 30), r.uniform(-10, 30), r.uniform(-20, 20), r.uniform(-20, 20), "CONSTANT")
k(root, "Move", 46, loc=(0, 0, 0.05), rot=(0, 0, 0))
for f in range(0, 48, 4):
    k("Book_Grp", "Move", min(f, 47), rot=(0, 0, -min(f, 47) * 3.75), interp="LINEAR")
    k("Ghost_Grp", "Move", min(f, 47), rot=(0, 0, min(f, 47) * 3.75), interp="LINEAR")
for f, a in ((0, 0), (12, 20), (24, -10), (36, 20), (47, 0)):
    k("Tail_Grp", "Move", f, rot=(0, a, 0))

# Idle : flotte, tête penchée de travers, le grimoire s'ouvre / se ferme et tourne, lanterne instable
for f, z in ((0, 0.05), (12, 0.15), (24, 0.05), (36, 0.15), (47, 0.05)):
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
for f, y, z, r in ((0, 0, 0.05, 0), (8, 0.3, 0.2, -15), (16, 0.2, 0.1, 12), (24, 0.35, 0.25, -14),
                   (32, -0.2, 0.15, 8), (40, -0.9, 0.05, 15), (47, 0, 0.05, 0)):
    k(root, "Hook", f, loc=(0, y, z), rot=(r * 0.6, r, 0))
for f in range(0, 48, 4):
    k("Book_Grp", "Hook", min(f, 47), rot=(0, 0, -min(f, 47) * 15), interp="LINEAR")
vk.fx_pop(straw_fx, "Hook", 10, 32, grow=2.0, rise=(0, 0.5, -0.4), spin=(0, 0, 90))

# Attack : se fige, relève la tête, ouvre grand une gueule éblouissante, corbeaux de paille et runes depuis la lanterne
for f, z in ((0, 0.05), (47, 0.05)):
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

mk.done(OUT, "grimopaille.blend", RENDER, ANIM)
