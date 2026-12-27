"""Chrono-Kraken (récompense du 7e jour de connexion, id DailyChampion) : pieuvre d'horlogerie, cadran au front, hublots
d'engrenages, huit tentacules segmentés sarcelle et or, deux pendules, halo ouvert et rouages en orbite.

Re-exécutable (racine du repo) : blender --background --factory-startup --python tools\\blender\\build_chrono_kraken.py -- --out assets\\monsters\\chrono_kraken [--norender] [--noanim]
Coordonnées en pixels de la vue de face agrandie 2 fois (sol à 860, axe à 815) ; exporté par export_monster_mesh.py.
Les groupes Hour, Minute, Port*, Jaw* tournent sur leur axe (rôle « wheel » ; axes affichés en fin de script, à recopier dans MonsterConfig).
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import clock_kit as ck  # noqa: E402
import mesh_kit as mk  # noqa: E402
import voxel_kit as vk  # noqa: E402
import world_kit as wk  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

OUT, RENDER, ANIM = vk.parse_out("assets/monsters/chrono_kraken")
HEX = {"ink": "0a1a1c", "dp": "0b302f", "teal": "12504b", "teal_lt": "22877a", "teal_hi": "3fb5a2", "face": "1a8f96", "gold": "cf8d2a", "gold_lt": "f6c254", "gold_dk": "80501c",
       "cry": "1f9fc4", "cry_lt": "8df2ff"}
# Teintes du cadran assombries à la main dans mesh/DailyChampion_mesh.json (Head_Glow 2f9c9e, Head_Glow2 0c6a78) : en jeu, Neon
# noyait les aiguilles. À refaire après un export.
GLOW = {"core": ("c8fff8", 1.6), "cyan": ("35e0ea", 1.3)}
mk.setup("ChronoKraken", HEX, GLOW, px_height=830, height=4.0, texel=0.05, seed=47, grain=0.4)
rnd = random.Random(21)
TAU = math.tau
SIDES = (("L", 1), ("R", -1))
GOLDS = ("gold", "gold_lt", "gold", "gold_dk")
AXES = {}

T, H = "Torso_Grp", "Head_Grp"
C = Vector((0, 0, 585))  # centre du cadran
mk.group(T, (0, 0, 360))
mk.group(H, (0, 10, 420))
mk.group("Halo_Grp", (0, 40, 752), H)
mk.group("Orbit_Grp", (0, 0, 600))


def wheel(name, F, speed=1.0, parent=None):
    mk.group(name + "_Grp", tuple(F[0]), parent)
    AXES[name] = F[3] * speed


def gem(name, grp, p, r, h, tilt=30):
    pts = [(math.cos(i / 6 * TAU) * r, math.sin(i / 6 * TAU) * r, z) for i in range(6) for z in (-h * 0.2, h * 0.22)] + [(0, 0, h / 2), (0, 0, -h / 2)]
    mk.hull(name, pts, "cry", grp, col_top="cry_lt", at=p, rot=(rnd.uniform(-tilt, tilt), rnd.uniform(-tilt, tilt), rnd.uniform(0, 90)))


# ================================================================ TÊTE : boule sarcelle cerclée d'or, axe avant-arrière
F0 = ck.frame(C, (0, -1, 0))
ball = [(168, -120), (184, -70), (186, 0), (176, 60), (146, 112), (90, 146)]  # rayon, avancée vers l'arrière
for i, ((r0, y0), (r1, y1)) in enumerate(zip(ball, ball[1:])):
    mk.hull(f"Ball{i}", [tuple(ck.at(F0, r, (j + 0.5) / 16 * TAU, -y)) for r, y in ((r0, y0), (r1, y1)) for j in range(16)], "dp", H, col_top="teal")
ck.crown("Rim1", H, F0, 160, 192, 92, 134, 18, ("gold_dk", "gold"), jut=8, top="gold")
ck.disc("RimIn", H, F0, 164, 100, 138, 24, "ink")
ck.hoop("Rim2", H, F0, 134, 11, 14, 32, "gold_lt", w=152)
ck.hoop("Rim3", H, F0, 154, 5, 8, 32, "gold", w=140)
for i in range(12):  # créneaux du cadran
    ck.spoke(f"Lug{i}", H, F0, 140, 172, (i + 0.5) / 12 * TAU, 22, 26, "gold" if i % 2 else "gold_dk", off=146, top="gold_lt" if i % 2 else "gold")
ck.crown("Shell1", H, F0, 176, 197, 34, 86, 14, ("teal", "dp", "teal"), jut=7, start=0.1, top="teal_lt")
ck.crown("Rib", H, F0, 176, 202, 0, 24, 20, ("gold_dk", "gold"), jut=5, top="gold")
ck.crown("Shell2", H, F0, 160, 188, -70, -14, 14, ("dp", "teal"), jut=6, start=0.2, top="teal_lt")
ck.crown("Back1", H, F0, 134, 172, -108, -74, 16, ("gold", "gold_dk"), jut=6, start=0.05, top="gold_lt")
ck.crown("Back2", H, F0, 104, 134, -136, -108, 14, ("teal", "dp"), jut=0, top="teal_lt")
ck.crown("Back3", H, F0, 78, 104, -160, -130, 16, ("gold", "gold_lt"), jut=4, top="gold_lt")
ck.disc("BackIn", H, F0, 80, -150, -120, 16, "face")
ck.hoop("BackRing", H, F0, 50, 5, 5, 16, "gold_lt", w=-153)
ck.disc("BackCore", H, F0, 26, -160, -140, 8, "core", glow="core")
for i in range(8):
    ck.spoke(f"BackBar{i}", H, F0, 54, 80, i / 8 * TAU, 8, 8, "gold", off=-152)
for i in range(4):  # quatre fermoirs dans le dos
    ck.spoke(f"BackLug{i}", H, F0, 92, 162, i / 4 * TAU, 26, 22, "gold", off=-140 if i % 2 else -138, top="gold_lt")

# cadran : fond sarcelle, disque lumineux, chiffres, aiguilles
ck.disc("Face", H, F0, 124, 130, 141, 24, "face", top="teal_hi")
ck.disc("FaceGlow", H, F0, 72, 138, 146, 20, "cyan", glow="cyan")
ck.hoop("FaceRing", H, F0, 74, 3, 4, 24, "gold_lt", w=145)
for i in range(12):
    ck.numeral(f"Num{i}", H, F0, 98, i, 34, 8, "gold_lt", off=146)
for i in range(8):
    ck.spoke(f"Ray{i}", H, F0, 20, 66, (i + 0.5) / 8 * TAU, 4, 4, "core", off=147, taper=0.4, glow="core")
FM = ck.frame(C + Vector((0, -156, 0)), (0, -1, 0))
wheel("Hour", FM, 0.35, H)
wheel("Minute", FM, 1.6, H)
ck.hand("HourH", "Hour_Grp", FM, math.radians(150), 74, 24, 6, "gold_lt")
ck.hand("MinH", "Minute_Grp", FM, math.radians(38), 98, 20, 6, "gold_lt", off=8)
ck.disc("Pin", "Minute_Grp", FM, 13, -4, 16, 8, "gold")

# faîte : plaques d'or et bouton
for i, (z, y, w, d, h) in enumerate(((768, 0, 190, 150, 26), (786, 4, 134, 108, 22), (802, 6, 74, 62, 18), (818, 6, 32, 32, 26))):
    mk.cbox(f"Cap{i}", (0, y, z), (w, d, h), ("gold_dk", "gold", "gold_lt", "gold")[i], H, ch=6, col_top="gold_lt")
for i, (x, y, z) in enumerate(((120, -20, 738), (120, 70, 728), (70, 130, 716), (150, 30, 700))):
    for _, sx in SIDES:
        mk.cbox(f"Stud{i}{sx}", (x * sx, y, z), (40, 44, 34), "gold" if i % 2 else "gold_dk", H, rot=(0, 40 * sx, 0), ch=6, col_top="gold_lt")

# hublots : tambour d'or, vitre lumineuse, rouage qui tourne
for key, sx in SIDES:
    FP = ck.frame((0, 10, 535), (sx, 0, 0))
    ck.crown(f"Drum{key}", H, FP, 60, 98, 160, 238, 12, ("gold_dk", "gold"), jut=5, start=0.13, top="gold_lt")
    ck.crown(f"Drm2{key}", H, FP, 66, 90, 236, 262, 16, ("gold_lt", "gold"), jut=0, top="gold_lt")
    ck.disc(f"Glass{key}", H, FP, 68, 200, 246, 16, "face", top="teal_hi")
    ck.disc(f"GlassG{key}", H, FP, 48, 240, 252, 14, "cyan", glow="cyan")
    FG = ck.frame((258 * sx, 10, 535), (sx, 0, 0))
    wheel(f"Port{key}", FG, 0.8 * sx, H)
    ck.gear(f"PG{key}", f"Port{key}_Grp", FG, 56, 10, ("gold_lt", "gold"), thick=5, spokes=6, core="core")

# ================================================================ MÂCHOIRE : yeux, boucle, rouages, départ des tentacules
mk.cbox("Jaw", (0, 6, 396), (300, 236, 76), "dp", T, ch=26, col_top="teal")
mk.cbox("Neck", (0, 6, 346), (232, 200, 76), "ink", T, ch=30, col_top="dp")
mk.cbox("BeltB", (0, 118, 390), (250, 26, 24), "gold_dk", T, ch=5, col_top="gold_lt")
for _, sx in SIDES:
    for i, (x, y, z, w, d, h, r) in enumerate(((108, -112, 444, 120, 54, 26, 16), (150, -70, 412, 44, 90, 66, 0), (60, -118, 372, 60, 40, 30, -10), (150, 60, 406, 60, 100, 60, 0))):
        mk.cbox(f"Jw{i}{sx}", (x * sx, y, z), (w, d, h), ("gold_dk", "teal", "gold", "teal")[i], T, rot=(0, r * sx * -1, 0), ch=6, col_top=("gold_lt", "teal_lt", "gold_lt", "teal_lt")[i])
    # œil : losange incliné, colère ; bordure sombre
    eye = [(40, 0, 2), (62, 0, 22), (150, 14, 48), (146, 18, -6), (74, 0, -24)]
    for nm, k, dy, c, g in (("S", 1.28, 0, "ink", None), ("E", 1.0, -12, "cyan", "cyan"), ("C", 0.42, -18, "core", "core")):
        m = Vector((94, 0, 14))
        mk.hull(f"Eye{nm}{sx}", [((m.x + (x - m.x) * k) * sx, -126 + y + dy + e, 394 + m.z + (z - m.z) * k) for x, y, z in eye for e in (0, 16)], c, T, glow=g)
mk.cbox("Buckle", (0, -140, 362), (84, 26, 66), "gold", T, ch=7, col_top="gold_lt")
mk.cbox("BuckleIn", (0, -152, 362), (46, 14, 34), "gold_dk", T, ch=3)
mk.cbox("BuckleGem", (0, -158, 362), (26, 12, 26), "core", T, ch=0, glow="core", rot=(0, 45, 0))
FB = ck.frame((0, 136, 392), (0, 1, 0))
ck.gear("BackGear", T, FB, 48, 8, ("gold_lt", "gold"), thick=9, core="core")
for key, sx in SIDES:
    FJ = ck.frame((205 * sx, -46, 398), (0.55 * sx, -1, 0))
    wheel(f"Jaw{key}", FJ, -0.9 * sx, T)
    ck.gear(f"JG{key}", f"Jaw{key}_Grp", FJ, 54, 8, ("gold", "gold_dk"), thick=13, core="cyan")
    mk.cbox(f"Axle{key}", (176 * sx, -14, 398), (60, 40, 30), "gold_dk", T, ch=5, col_top="gold")


# ================================================================ TENTACULES : tuiles sarcelle dessus, or dessous, ventouses carrées
def tentacle(name, grp, az, path, w0, w1, n, suckers=(), glow_line=False, sink=0.0):
    """path = (distance, hauteur) dans le plan vertical d'azimut az (degrés depuis +X, vers l'arrière). Renvoie les points."""
    h = Vector((math.cos(math.radians(az)), math.sin(math.radians(az)), 0))
    dense = mk.spline([tuple(h * r + Vector((0, 0, z))) for r, z in path], 8)
    L = [0.0]
    for a, b in zip(dense, dense[1:]):
        L.append(L[-1] + (b - a).length)

    def point(s):
        for i in range(1, len(L)):
            if s <= L[i] or i == len(L) - 1:
                f = (s - L[i - 1]) / max(1e-6, L[i] - L[i - 1])
                return dense[i - 1].lerp(dense[i], min(1, f))

    side = Vector((0, 0, 1)).cross(h)
    P = [point(L[-1] * i / n) for i in range(n + 1)]
    for i in range(n):
        p, q = P[i], P[i + 1]
        d = (q - p).normalized()
        up = d.cross(side)
        w = w0 + (w1 - w0) * i / (n - 1)
        ln = (q - p).length
        rot = tuple(math.degrees(v) for v in Matrix((d, side, up)).transposed().to_euler())
        m = (p + q) / 2
        odd = i % 2
        mk.cbox(f"{name}a{i}", tuple(m + up * w * 0.06), (ln * 1.12, w * (0.94 + 0.08 * odd), w * 0.72), "dp" if odd else "teal", grp, rot=rot, ch=w * 0.11, col_top="teal" if odd else "teal_lt")
        mk.cbox(f"{name}b{i}", tuple(m + up * w * (0.44 + 0.03 * odd)), (ln * 1.0, w * 0.6, w * 0.22), "teal_lt" if i % 3 else "teal", grp, rot=rot, ch=0, col_top="teal_hi" if i % 5 == 2 else "teal_lt")
        mk.cbox(f"{name}c{i}", tuple(m - up * w * 0.4), (ln * (0.9 if odd else 1.02), w * 0.74, w * 0.3), "gold_dk" if odd else "gold", grp, rot=rot, ch=0, col_top="gold" if odd else "gold_lt")
        if i in suckers:
            F = (m - up * w * 0.6, d, side, -up)
            ck.crown(f"{name}k{i}", grp, F, w * 0.2, w * 0.42, -w * 0.1, w * 0.2, 6, ("gold", "gold_lt"), jut=0, bevel=2)
            ck.disc(f"{name}g{i}", grp, F, w * 0.21, -w * 0.05, w * 0.1, 6, "cyan", glow="cyan")
    return P, h, side


def swirl(name, grp, c, r, z, a0, a1, w=5, rise=20, squash=0.55):
    pts = [(c[0] + r * math.cos(a0 + (a1 - a0) * i / 16), c[1] + r * squash * math.sin(a0 + (a1 - a0) * i / 16), z + rise * i / 16) for i in range(17)]
    mk.tube(name, pts, [w * 0.2, w, w, w * 0.2], "cyan", grp, sides=4, sub=1, smooth=False, glow="cyan")


for key, sx in SIDES:
    G = f"Arm{key}_Grp"
    mk.group(G, (120 * sx, 0, 330), T)
    az = -8 if sx > 0 else 188
    P, h, side = tentacle(f"Arm{key}", G, az, ((60, 335), (140, 250), (225, 200), (310, 212), (366, 290), (376, 390), (412, 478), (486, 508), (556, 480), (590, 412)), 88, 50, 19, suckers=(5, 8, 11, 14))
    swirl(f"Sw{key}", G, (360 * sx, -40), 105, 300, 0.4 if sx > 0 else math.pi - 0.4, 5.2 if sx > 0 else math.pi - 5.2)
    # pendule : chaîne, roue à cœur lumineux, chaîne, pointe
    tip = P[-1]
    S = f"Pend{key}_Grp"
    mk.group(S, tuple(tip), G)
    x, y = tip.x, tip.y
    for i, (z, w) in enumerate(((394, 26), (366, 18), (342, 26))):
        mk.cbox(f"Ch{key}{i}", (x, y, z), (w, 44 - w, 32), "gold" if i % 2 else "gold_dk", S, ch=4, col_top="gold_lt")
    FW = ck.frame((x, y, 246), (0.35 * sx, -1, 0))
    ck.gear(f"Pn{key}", S, FW, 84, 10, ("gold", "gold_lt", "gold_dk"), thick=17, spokes=4, core="cyan")
    ck.hoop(f"PnX{key}", S, ck.frame((x, y, 246), (1, 0.35 * sx, 0)), 58, 5, 8, 14, "gold_dk")
    mk.cbox(f"PnC{key}", (x, y, 148), (22, 22, 26), "gold_dk", S, ch=4)
    mk.hull(f"PnS{key}", [(x + a, y + b, 118) for a in (-24, 24) for b in (-24, 24)] + [(x + a, y + b, 134) for a in (-15, 15) for b in (-15, 15)] + [(x, y, 34)], "gold", S, col_top="gold_lt")

LEGS = (("LegFL", -48), ("LegFR", 228), ("LegBL", 46), ("LegBR", 134))
for i, (nm, az) in enumerate(LEGS):
    G = nm + "_Grp"
    a = math.radians(az)
    mk.group(G, (90 * math.cos(a), 90 * math.sin(a), 330))
    front = i < 2
    path = ((50, 345), (112, 250), (180, 128), (280, 62), (386, 66), (458, 124), (462, 204), (404, 226)) if front else ((50, 345), (120, 250), (200, 120), (300, 58), (380, 70), (430, 132), (416, 200), (366, 196))
    tentacle(nm, G, az, path, 92, 44, 14, suckers=(7, 9, 11, 13))
for nm, az, tip in (("HangF", -90, True), ("HangB", 90, False)):
    G = nm + "_Grp"
    s = -1 if tip else 1
    mk.group(G, (0, 70 * s, 330))
    P, h, side = tentacle(nm, G, az, ((60, 345), (104, 270), (118, 190), (112, 112)), 66, 56, 6)
    y = P[-1].y
    mk.cbox(nm + "Cap", (0, y, 104), (92, 66, 40), "gold", G, ch=8, col_top="gold_lt")
    for sx in (1, -1):
        mk.cbox(f"{nm}W{sx}", (44 * sx, y, 88), (26, 40, 44), "gold_dk", G, ch=5, rot=(0, 20 * sx, 0), col_top="gold_lt")
    mk.hull(nm + "Tip", [(a, y + b, 88) for a in (-34, 34) for b in (-24, 24)] + [(0, y, 6)], "gold_dk", G, col_top="gold_lt")
    mk.cbox(nm + "Gem", (0, y - 34 * (1 if tip else -1), 100), (26, 14, 26), "core", G, ch=0, rot=(0, 45, 0), glow="core")
    for i, z in enumerate((280, 226, 172)):
        q = 100 + 16 * math.sin((330 - z) / 220 * math.pi)
        mk.cbox(f"{nm}Q{i}", (0, (q + 34) * s, z), (20, 10, 28), "gold_lt", G, ch=2)

# ================================================================ HALO OUVERT, ÉTOILE
FH = ck.frame((0, 60, 742), (0.1, -0.3, 1), up=(0, 1, 0))
a0, a1, n = math.radians(-48), math.radians(212), 22
for i in range(n):
    q = a0 + (a1 - a0) * i / n
    ck.arc(f"Halo{i}", "Halo_Grp", FH, 236, 262 + 5 * (i % 2), q, q + (a1 - a0) / n * 0.98, -9, 9, GOLDS[i % 4], top="gold_lt", bevel=3)
ck.hoop("HaloG", "Halo_Grp", FH, 232, 4, 4, 30, "cyan", glow="cyan", a0=a0, a1=a1)
for i, q in enumerate((a0, a1)):
    p = ck.at(FH, 250, q)
    mk.hull(f"HSt{i}", [tuple(p + Vector(v)) for v in ((0, 0, 62), (0, 0, -52), (30, 0, 0), (-30, 0, 0), (0, 16, 0), (0, -16, 0))], "gold", "Halo_Grp", col_top="gold_lt")
    mk.cbox(f"HSc{i}", tuple(p), (13, 34, 13), "core", "Halo_Grp", ch=0, rot=(0, 45, 0), glow="core")

# ================================================================ ORBITE : rouages, aiguilles, cristaux, filets de lumière
O = "Orbit_Grp"
for i, (a, r, z, s) in enumerate(((200, 380, 700, 62), (20, 400, 716, 54), (100, 390, 730, 58))):
    a = math.radians(a)
    p = (r * math.cos(a), r * math.sin(a), z)
    ck.gear(f"OG{i}", O, ck.frame(p, (0.35 * math.cos(a) + 0.3, -1 + 0.6 * i, 0.2)), s, 10, ("gold", "gold_lt"), thick=8, spokes=6)
for i, a in enumerate((-28, 150, 62)):  # aiguilles-feuilles
    a = math.radians(a)
    F = ck.frame((400 * math.cos(a), 400 * math.sin(a), 640 + 20 * i), (math.cos(a) * 0.5 + 0.2, -1, 0.1), up=(0.6 - 0.5 * i, 0, 1))
    o, u, v, nn = F
    for nm, k, c, ct, t in (("O", 1.0, "gold_dk", "gold_lt", 7), ("I", 0.62, "teal", "teal_hi", 11)):
        mk.hull(f"Leaf{nm}{i}", [tuple(o + u * x * k + v * y * k + nn * e) for x, y in ((0, 92), (30, 20), (26, -26), (0, -54), (-26, -26), (-30, 20)) for e in (t, -t)], c, O, col_top=ct)
    ck.spoke(f"LeafS{i}", O, F, 50, 100, -math.pi / 2, 10, 10, "gold", taper=0.6)
for i in range(12):
    a = math.radians(-52 + 284 * (i + rnd.uniform(0.2, 0.8)) / 12)  # rien devant le cadran au repos
    r = rnd.uniform(440, 540)
    s = rnd.uniform(54, 92)
    gem(f"Cry{i}", O, (r * math.cos(a), r * 0.8 * math.sin(a), rnd.uniform(560, 700)), s * 0.3, s)
for i in range(3):
    b = i / 3 * TAU
    swirl(f"OSw{i}", O, (0, 0), 400 + 24 * i, 150 + 60 * i, b, b + 1.5, w=6, rise=50, squash=0.9)

for nm, v in AXES.items():  # repère Roblox : (x, y, z) -> (-x, z, y) ; longueur = vitesse, signe = sens
    print(f"AXIS {nm} = Vector3.new({-v.x:.3f}, {v.z:.3f}, {v.y:.3f}),")
wk.run(OUT, "chrono_kraken.blend", RENDER, ANIM, H, None,
       sway=(("ArmL_Grp", 7, 1, 1), ("ArmR_Grp", -7, 1, 1), ("PendL_Grp", 14, 1, 2), ("PendR_Grp", -14, 1, 2), ("HangF_Grp", 8, 0, 1), ("HangB_Grp", -8, 0, 1), ("LegFL_Grp", 5, 2, 1), ("LegFR_Grp", -5, 2, 1), ("LegBL_Grp", -5, 2, 1), ("LegBR_Grp", 5, 2, 1)),
       spin=("Orbit_Grp",), glow="cyan", fx="cyan")
