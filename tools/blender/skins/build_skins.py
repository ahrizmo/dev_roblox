"""Skins de grappin vendus en Étoiles : huit objets originaux qui remplacent le modèle du grappin (jamais ses stats).

  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\skins\\build_skins.py -- assets\\skins [Id ...]

Groupe « Head » (et ses enfants) = ce qui part au bout de la corde ; son pivot = point d'attache de la corde.
Export ensuite : export_monster_mesh.py -- assets/skins/<Id>/mesh <Id> <Id> 1.0 "" 512 0.45 0.3
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skin_kit import (block, egg, emit, finish, group, leaf, mix, plate, radial, ring, setup, shade, spike, star,  # noqa: E402
                      tube, turn)
from mathutils import Vector  # noqa: E402

BRASS = {"brass": "e2a83a", "brass_lt": "ffd978", "brass_dk": "a86a1e"}


def brass(prof):
    """Laiton tourné : claire au milieu, sombre aux bords."""
    n = len(prof) - 1
    return [(h, r, "brass_lt" if 0 < i < n else "brass_dk") for i, (h, r) in enumerate(prof)]


# ================================================================== 1. Canne à pêche
def fishing_rod():
    setup("FishingRod", {**BRASS, "cork": "dba468", "cork_lt": "f0c48a", "cork_dk": "b27a42", "teal": "1f8f8c", "teal_dk": "12595f",
                         "bam": "e8c25a", "bam_lt": "f8df8c", "bam_dk": "b5842e", "red": "e5383b", "red_dk": "a51d2d", "white": "fff8ea",
                         "line": "eafcff", "leaf": "74c043", "leaf_lt": "b6ea6a", "ink": "2b2230", "blue": "3fb7e8"},
          {"glint": ("8ff5ff", 1.0)})
    group("Handle")
    group("Reel", 0, 0.42, -0.42)
    group("Charm", 0, -0.98, -0.02)
    group("Rod1", 0, 0.75, 0)
    group("Rod2", 0, 1.85, 0)
    group("Rod3", 0, 2.95, 0)
    group("Head", 0, 3.95, 0)
    # poignée en liège, bagues de laiton
    turn("Butt", "Handle", brass([(-1.02, 0.1), (-0.99, 0.15), (-0.88, 0.16), (-0.85, 0.13)]))
    cork = [(-0.86, 0.12)] + [(-0.8 + 0.13 * i, 0.165 if i % 2 else 0.145) for i in range(8)] + [(0.2, 0.12)]
    turn("Cork", "Handle", [(h, r, "cork_lt" if i % 2 else "cork") for i, (h, r) in enumerate(cork)])
    turn("Seat", "Handle", [(0.18, 0.13, "teal_dk"), (0.22, 0.155, "teal"), (0.62, 0.15, "teal"), (0.68, 0.12, "teal_dk")])
    for i, f in enumerate((0.2, 0.64)):
        ring(f"SeatRing{i}", "Handle", (0, f, 0), (0, 1, 0), 0.145, 0.035, "brass_lt")
    turn("Winding", "Handle", [(0.66, 0.12, "red_dk"), (0.7, 0.13, "red"), (0.8, 0.115, "red_dk")])
    # moulinet : deux joues ajourées fixes, bobine et manivelle mobiles
    block("Foot", "Handle", (0, 0.42, -0.16), (0.14, 0.42, 0.12), "brass_dk", "brass", ch=0.03)
    for s in (-1, 1):
        turn(f"Cheek{s}", "Handle", [(0, 0.3, "teal_dk"), (0.02, 0.33, "brass_lt"), (0.06, 0.33, "brass"), (0.075, 0.29, "teal")],
             o=(0.17 * s, 0.42, -0.42), d=(s, 0, 0), seg=18)
        for k in range(6):
            x, u = radial(60 * k, 0.21)
            egg(f"Rivet{s}{k}", "Handle", (0.25 * s, 0.42 + x, -0.42 + u), (0.02, 0.035, 0.035), "brass", "brass_lt", sub=1)
    turn("Spool", "Reel", [(-0.165, 0.27, "brass_dk"), (-0.13, 0.25, "line"), (-0.07, 0.27, "blue"), (0, 0.25, "line"), (0.07, 0.27, "blue"),
                           (0.13, 0.25, "line"), (0.165, 0.27, "brass_dk")], o=(0, 0.42, -0.42), d=(1, 0, 0), seg=16)
    turn("Axle", "Reel", brass([(0.2, 0.07), (0.24, 0.085), (0.36, 0.08), (0.38, 0.05)]), o=(0, 0.42, -0.42), d=(1, 0, 0), seg=10)
    block("Arm", "Reel", (0.35, 0.42, -0.42), (0.05, 0.1, 0.52), "brass", "brass_lt", ch=0.02)
    for s in (-1, 1):
        turn(f"Knob{s}", "Reel", [(0, 0.045, "brass_dk"), (0.03, 0.05, "red_dk"), (0.1, 0.095, "red"), (0.18, 0.085, "red"), (0.21, 0.03, "red_dk")],
             o=(0.36, 0.42, -0.42 + 0.23 * s), d=(1, 0, 0), seg=10)
    # breloque : petit poisson
    tube("CharmString", "Charm", [(0, -0.98, -0.02), (0.02, -1.08, -0.08), (0, -1.15, -0.18)], 0.018, "red", sides=5)
    egg("FishBody", "Charm", (0, -1.17, -0.38), (0.07, 0.12, 0.19), "blue", "line", sub=2)
    for s in (-1, 1):
        leaf(f"FishTail{s}", "Charm", (0, -1.17, -0.54), (0, 0.5 * s, -1), (1, 0, 0), 0.2, 0.13, "blue", "teal", thick=0.3)
        egg(f"FishEye{s}", "Charm", (0.06 * s, -1.12, -0.29), 0.028, "ink", sub=1)
    # bambou en trois brins qui plient
    for k, (a, b, r0, r1) in enumerate(((0.75, 1.9, 0.105, 0.085), (1.85, 3.0, 0.085, 0.062), (2.95, 3.97, 0.062, 0.035))):
        g, prof, n = f"Rod{k + 1}", [], 3
        for i in range(n):
            t0, t1 = i / n, (i + 1) / n
            for t, w, c in ((t0, 1.0, "bam_dk"), (t0 + 0.05 / n, 1.22, "bam_lt"), (t0 + 0.14 / n, 0.98, "bam"), (t0 + 0.55 / n, 0.92, "bam_lt"), (t1 - 0.06 / n, 1.0, "bam")):
                prof.append((a + (b - a) * t, (r0 + (r1 - r0) * t) * w, c))
        prof.append((b, r1, "bam_dk"))
        turn(f"Bamboo{k}", g, prof, seg=10)
        f = b - 0.12  # anneau passe-fil et ligature
        turn(f"Wrap{k}", g, [(f - 0.1, r1 + 0.012, "red_dk"), (f - 0.07, r1 + 0.028, "red"), (f + 0.05, r1 + 0.026, "red"), (f + 0.08, r1 + 0.01, "red_dk")], seg=10)
        ring(f"Guide{k}", g, (0, f, -r1 - 0.1 + 0.02 * k), (0, 1, 0), 0.085 - 0.02 * k, 0.02, "brass_lt", seg=12, seg2=5)
    for i, (f, dx, du, L) in enumerate(((1.16, 0.7, 0.6, 0.42), (1.17, -0.5, 0.8, 0.34), (2.25, -0.8, 0.5, 0.3), (2.26, 0.3, 0.9, 0.24))):
        leaf(f"Leaf{i}", "Rod1" if f < 1.8 else "Rod2", (0, f, 0.05), (dx, 0.7, du), (-dx, 0.6, 1), L, L * 0.36, "leaf", "leaf_lt", bend=0.25)
    # tête : fil, flotteur, plumes et triple hameçon
    tube("Line", "Head", [(0, 3.95, 0), (0, 4.12, 0), (0, 4.3, 0)], 0.016, "line", sides=5)
    turn("Stem", "Head", [(4.2, 0.025, "red_dk"), (4.22, 0.045, "red"), (4.4, 0.05, "red_dk")], seg=8)
    bob = [(4.36, 0.06), (4.4, 0.15), (4.5, 0.235), (4.6, 0.265), (4.63, 0.27), (4.665, 0.27), (4.7, 0.262), (4.8, 0.22), (4.9, 0.13), (4.95, 0.05)]
    turn("Bobber", "Head", [(h, r, "red" if h < 4.62 else "ink" if h < 4.68 else "white") for h, r in bob], seg=18)
    egg("BobShine", "Head", (0.1, 4.5, 0.2), (0.05, 0.06, 0.03), "white", sub=1)
    turn("Swivel", "Head", brass([(4.93, 0.05), (4.96, 0.07), (5.04, 0.07), (5.07, 0.04)]), seg=10)
    for k in range(3):
        a = 90 + 120 * k
        pts = [(*[q for q in (radial(a, r)[0], 5.0 + f, radial(a, r)[1])],) for r, f in ((0.02, 0.02), (0.03, 0.3), (0.12, 0.45), (0.25, 0.4), (0.3, 0.24))]
        tube(f"Hook{k}", "Head", pts, [0.04, 0.04, 0.038, 0.034, 0.03], "brass", "brass_lt", sides=7)
        x, u = radial(a, 0.3)
        xi, ui = radial(a, -0.4)
        spike(f"Barb{k}", "Head", (x, 5.25, u), (0, -1, 0), 0.17, 0.09, "brass", "brass_lt")
        spike(f"Barb2{k}", "Head", (x, 5.17, u), (xi, 0.5, ui), 0.12, 0.05, "brass", "brass_lt")
        x, u = radial(a + 60, 0.06)
        leaf(f"Plume{k}", "Head", (x, 5.0, u), (x * 5, 1, u * 5), (x, -0.3, u), 0.4, 0.13, "teal", "blue", bend=-0.1)
    egg("Glint", "Head", (0, 5.08, 0), 0.06, "white", sub=1, glow="glint")


# ================================================================== 2. Ventouse
def plunger():
    setup("Plunger", {**BRASS, "wood": "c98a4b", "wood_lt": "eab676", "wood_dk": "8d5529", "rub": "ee4a3f", "rub_lt": "ff8a70", "rub_dk": "a8232f",
                      "deep": "5a1220", "white": "ffffff", "ink": "241a2b", "mint": "7fe3c4", "mint_dk": "3fae95", "cheek": "ffb0a0"},
          {"drop": ("63d8ff", 1.0)})
    group("Handle")
    group("Drops", 0, 0.5, 0)
    group("Head", 0, 1.1, 0)
    group("EyeL", -0.2, 1.48, 0.36)
    group("EyeR", 0.2, 1.48, 0.36)
    turn("Knob", "Handle", [(-1.12, 0.05, "rub_dk"), (-1.09, 0.13, "rub"), (-1.0, 0.19, "rub_lt"), (-0.9, 0.19, "rub"), (-0.82, 0.13, "rub_dk")])
    stick = [(-0.86, 0.11, "wood_dk"), (-0.8, 0.125, "wood"), (-0.45, 0.135, "wood_lt"), (0.0, 0.14, "wood"), (0.5, 0.13, "wood_lt"), (1.12, 0.12, "wood_dk")]
    turn("Stick", "Handle", stick, seg=12, paint=lambda i, a, c: shade(c, 0.9 + 0.14 * math.sin(a * 3)))
    for i in range(6):  # grip à rayures
        f = -0.42 + i * 0.13
        turn(f"Tape{i}", "Handle", [(f, 0.14, "mint_dk"), (f + 0.02, 0.17, "mint" if i % 2 else "white"), (f + 0.11, 0.17, "mint" if i % 2 else "white"), (f + 0.13, 0.14, "mint_dk")], seg=12)
    turn("Collar", "Handle", brass([(0.82, 0.13), (0.85, 0.19), (0.9, 0.21), (0.97, 0.19), (1.0, 0.14)]), seg=14)
    cup = [(1.04, 0.13, "rub_dk"), (1.07, 0.2, "rub"), (1.14, 0.22, "rub_lt"), (1.2, 0.2, "rub_dk"), (1.25, 0.27, "rub"), (1.34, 0.4, "rub_lt"), (1.5, 0.53, "rub"),
           (1.68, 0.6, "rub"), (1.82, 0.62, "rub_dk"), (1.86, 0.7, "rub_lt"), (1.93, 0.72, "rub_lt"), (1.98, 0.68, "rub"), (1.96, 0.58, "rub_dk"), (1.8, 0.5, "deep"), (1.55, 0.36, "deep"), (1.42, 0.12, "deep")]
    turn("Cup", "Head", cup, seg=24)
    for s, g in ((-1, "EyeL"), (1, "EyeR")):  # yeux globuleux, vus de derrière par le joueur
        egg(f"White{s}", g, (0.2 * s, 1.44, 0.5), (0.18, 0.18, 0.21), "white", sub=3)
        egg(f"Pupil{s}", g, (0.17 * s, 1.31, 0.58), (0.085, 0.07, 0.1), "ink", sub=2)
        egg(f"Shine{s}", g, (0.2 * s, 1.25, 0.63), 0.032, "white", sub=1)
        tube(f"Brow{s}", "Head", [(0.08 * s, 1.36, 0.73), (0.2 * s, 1.36, 0.79), (0.36 * s, 1.4, 0.7)], [0.03, 0.045, 0.02], "rub_dk", sides=6)
        egg(f"Cheek{s}", "Head", (0.43 * s, 1.5, 0.27), (0.07, 0.09, 0.09), "cheek", sub=2)
    # gouttes en orbite
    for k in range(3):
        x, u = radial(30 + 120 * k, 0.42)
        turn(f"Drop{k}", "Drops", [(-0.06, 0.03, "white"), (-0.02, 0.07, "white"), (0.04, 0.07, "white"), (0.17, 0.005, "white")], o=(x, 0.5 + 0.1 * k, u), d=(0, -1, 0), seg=8, glow="drop")


# ================================================================== 3. Parapluie
RIBS = 8


def umbrella():
    setup("Umbrella", {**BRASS, "wood": "9a5a34", "wood_lt": "d08a4e", "wood_dk": "633420", "pink": "ff7fae", "pink_dk": "d9487f", "cream": "fff3df", "cream_dk": "ecc9a8",
                       "in_p": "b83d72", "in_c": "d8a98a", "sky": "79c9f2", "sky_dk": "3a8cc9", "white": "ffffff"}, {"star": ("fff0a0", 1.1)})
    group("Handle")
    for i in range(RIBS):
        group(f"Rib{i + 1}", 0, 2.08, 0)
    group("Head", 0, 2.2, 0)
    tube("Crook", "Handle", [(0, 0.35, 0), (0, -0.3, 0), (0, -0.75, 0), (0, -1.03, -0.12), (0, -1.12, -0.36), (0, -0.98, -0.56), (0, -0.78, -0.58)],
         [0.115, 0.125, 0.125, 0.12, 0.115, 0.11, 0.08], "wood", "wood_lt", sides=10, sub=5)
    turn("CrookCap", "Handle", brass([(0, 0.07), (0.03, 0.11), (0.1, 0.1), (0.13, 0.05)]), o=(0, -0.82, -0.58), d=(0, 1, 0), seg=10)
    for i, f in enumerate((-0.5, 0.33)):
        turn(f"Band{i}", "Handle", brass([(f, 0.12), (f + 0.02, 0.155), (f + 0.09, 0.155), (f + 0.11, 0.12)]), seg=12)
    turn("Shaft", "Handle", [(0.4, 0.05, "brass_dk"), (0.6, 0.055, "brass_lt"), (1.4, 0.05, "brass"), (2.2, 0.05, "brass_dk")], seg=10)
    turn("Runner", "Handle", brass([(1.0, 0.06), (1.03, 0.11), (1.16, 0.11), (1.19, 0.07)]), seg=12)
    for s in (-1, 1):  # nœud en satin
        leaf(f"Bow{s}", "Handle", (0, 0.4, 0.1), (s, 0.25, 0.55), (0, -1, 0.3), 0.42, 0.26, "sky_dk", "sky", thick=0.35)
        leaf(f"Tail{s}", "Handle", (0, 0.38, 0.1), (0.55 * s, -1, 0.35), (0, 0.3, 1), 0.46, 0.13, "sky_dk", "sky", bend=0.2, thick=0.2)
    egg("Knot", "Handle", (0, 0.4, 0.14), (0.08, 0.08, 0.07), "sky", "white", sub=2)
    # toile : un pan par baleine, dessiné ouvert ; SkinMotion le replie le long du manche
    n, half = 7, math.radians(180 / RIBS)
    for i in range(RIBS):
        a0 = math.radians(360 / RIBS * i)
        main, inner = ("pink", "in_p") if i % 2 == 0 else ("cream", "in_c")
        v, c, f, w = [], [], [], 5
        for side in (0, 1):
            for r in range(n):
                t = r / (n - 1)
                rad = 0.04 + 1.36 * math.sin(t * math.pi / 2 * 0.94)
                fwd = 2.1 - 0.86 * (1 - math.cos(t * math.pi / 2 * 0.94)) - side * 0.035
                for k in range(w):
                    q = k / (w - 1) * 2 - 1
                    sag = (1 - q * q) * t  # toile creusée entre deux baleines, bord festonné
                    rr = rad * (math.cos(half) / math.cos(q * half)) * (1 - 0.07 * sag) - side * 0.02
                    an = a0 + q * half * 0.995
                    v.append((rr * math.cos(an), fwd + 0.1 * sag * t * t, rr * math.sin(an)))
                    trim = r >= n - 2
                    c.append(inner if side else ("brass_lt" if r == n - 1 else shade(main, 1.0 - 0.16 * abs(q) ** 3) if not trim else mix(main, "brass_lt", 0.25)))
        for r in range(n - 1):
            for k in range(w - 1):
                a, b = r * w + k, (r + 1) * w + k
                f += [[a, a + 1, b + 1, b], [n * w + a, n * w + b, n * w + b + 1, n * w + a + 1]]
        for r in range(n - 1):
            a, b = r * w, (r + 1) * w
            f += [[a, b, n * w + b, n * w + a], [a + w - 1, n * w + a + w - 1, n * w + b + w - 1, b + w - 1]]
        for k in range(w - 1):
            f += [[k, n * w + k, n * w + k + 1, k + 1], [(n - 1) * w + k, (n - 1) * w + k + 1, (2 * n - 1) * w + k + 1, (2 * n - 1) * w + k]]
        # emit teste le volume : ouvert ou mince, on oriente donc sur la première face extérieure
        p0, p1, p2 = (Vector(v[j]) for j in f[2 * (w - 1) * 3][:3])
        if (p1 - p0).cross(p2 - p0).y < 0:
            f = [q[::-1] for q in f]
        emit(f"Panel{i}", f"Rib{i + 1}", v, f, c)
        ed = a0 + half
        pts = []
        for r in range(n):
            t = r / (n - 1)
            rad = 0.04 + 1.36 * math.sin(t * math.pi / 2 * 0.94)
            pts.append((rad * math.cos(ed) * 1.005, 2.115 - 0.86 * (1 - math.cos(t * math.pi / 2 * 0.94)), rad * math.sin(ed) * 1.005))
        tube(f"Whale{i}", f"Rib{i + 1}", pts, 0.022, "brass", "brass_lt", sides=5, sub=1)
        egg(f"Bead{i}", f"Rib{i + 1}", pts[-1], 0.055, "brass", "brass_lt", sub=1)
        # motif : étoile brodée au milieu du pan
        r, fw = 0.93, 2.1 - 0.86 * (1 - math.cos(0.765)) + 0.075
        U = Vector((-math.sin(a0), 0, math.cos(a0)))
        V = Vector((math.cos(a0) * 0.78, -0.62, math.sin(a0) * 0.78))
        plate(f"Motif{i}", f"Rib{i + 1}", (r * math.cos(a0), fw, r * math.sin(a0)), U, V, star(0.15, 0.07), 0.03, "white" if i % 2 == 0 else "pink", "sky" if i % 2 == 0 else "pink_dk", dome=0.02)
    turn("Cap", "Head", brass([(2.08, 0.05), (2.1, 0.2), (2.16, 0.2), (2.24, 0.1), (2.36, 0.07), (2.38, 0.1), (2.44, 0.1), (2.47, 0.05)]), seg=14)
    plate("TipStar", "Head", (0, 2.72, 0), (1, 0, 0), (0, 1, 0), star(0.3, 0.13), 0.08, "brass_lt", "brass", dome=0.07)
    plate("TipStar2", "Head", (0, 2.72, 0), (0, 0, 1), (0, 1, 0), star(0.3, 0.13), 0.08, "brass_lt", "brass", dome=0.07)
    egg("TipGlow", "Head", (0, 2.72, 0), 0.13, "white", sub=2, glow="star")


# ================================================================== 4. Aimant
def magnet():
    setup("Magnet", {**BRASS, "navy": "2b3a67", "navy_lt": "4d64a8", "navy_dk": "182242", "red": "f03a3a", "red_lt": "ff7a62", "red_dk": "a31a2e", "steel": "e9f0f6",
                     "steel_dk": "9fb0c4", "yel": "ffc93c", "yel_dk": "d18e12", "ink": "1c1b29", "cop": "e58a4a", "cop_dk": "a3552a"},
          {"volt": ("62f0ff", 1.2), "cell": ("7dff9a", 1.0)})
    group("Handle")
    group("Gear", 0.3, 0.72, 0)
    group("Head", 0, 1.1, 0)
    group("Arc1", 0, 2.3, 0)
    group("Arc2", 0, 2.12, 0)
    turn("Pommel", "Handle", [(-0.92, 0.1, "yel_dk"), (-0.88, 0.18, "yel"), (-0.74, 0.19, "yel"), (-0.7, 0.13, "yel_dk")], seg=8)
    prof = [(-0.72, 0.13, "navy_dk")]
    for i in range(6):
        f = -0.66 + 0.15 * i
        prof += [(f, 0.17, "navy_lt"), (f + 0.09, 0.17, "navy"), (f + 0.12, 0.14, "navy_dk")]
    turn("Grip", "Handle", prof + [(0.3, 0.13, "navy_dk")], seg=12)
    block("Body", "Handle", (0, 0.66, 0), (0.46, 0.72, 0.44), "navy", "navy_lt", ch=0.08)
    for i in range(3):  # bandes de danger
        block(f"Hazard{i}", "Handle", (0, 0.44 + 0.2 * i, 0), (0.48, 0.07, 0.46), "yel", "yel", ch=0.075)
    for s in (-1, 1):  # piles lumineuses sur le dessus
        turn(f"Cell{s}", "Handle", [(0, 0.05, "ink"), (0.04, 0.075, "ink"), (0.06, 0.07, "ink")], o=(0.1 * s, 0.4, 0.27), seg=10)
        turn(f"CellGlow{s}", "Handle", [(0, 0.06, "ink"), (0.3, 0.06, "ink")], o=(0.1 * s, 0.455, 0.27), seg=10, glow="cell")
        turn(f"CellEnd{s}", "Handle", [(0, 0.07, "ink"), (0.02, 0.075, "ink"), (0.06, 0.05, "ink")], o=(0.1 * s, 0.75, 0.27), seg=10)
    turn("Socket", "Handle", [(0.98, 0.2, "steel_dk"), (1.02, 0.25, "steel"), (1.08, 0.25, "steel"), (1.12, 0.18, "steel_dk")], seg=14)
    # engrenage sur le côté
    teeth = []
    for k in range(10):
        for r, d in ((0.18, -13), (0.25, -8), (0.25, 8), (0.18, 13)):
            teeth.append(radial(36 * k + d, r))
    plate("Cog", "Gear", (0.29, 0.72, 0), (0, 1, 0), (0, 0, 1), teeth, 0.08, "brass_lt", "brass", dome=0.02)
    turn("CogHub", "Gear", [(0, 0.08, "red_dk"), (0.03, 0.08, "red"), (0.05, 0.04, "red_lt")], o=(0.32, 0.72, 0), d=(1, 0, 0), seg=10)
    # fer à cheval : bobine de cuivre, arc rouge, pôles d'acier
    turn("Coil", "Head", [(1.1 + 0.05 * i, 0.17 if i % 2 else 0.21, "cop_dk" if i % 2 else "cop") for i in range(8)], seg=14)

    def arc(t):  # t de -1 à 1 le long du U
        a = math.pi / 2 * max(-1, min(1, t / 0.62))
        x, f = 0.58 * math.sin(a), 1.98 - 0.42 * math.cos(a)
        return x, f + max(0, abs(t) - 0.62) * 1.35

    N, sec, v, c, f = 26, 12, [], [], []
    for i in range(N + 1):
        t = i / N * 2 - 1
        x, y = arc(t)
        x2, y2 = arc(min(1, t + 0.02))
        x1, y1 = arc(max(-1, t - 0.02))
        T = Vector((x2 - x1, y2 - y1, 0)).normalized()
        S = Vector((T.y, -T.x, 0))
        for k in range(sec):
            a = (k + 0.5) / sec * math.tau
            m = max(abs(math.cos(a)), abs(math.sin(a))) ** 0.7  # section carrée adoucie
            q = Vector((x, y, 0)) + S * math.cos(a) / m * 0.2 + Vector((0, 0, 1)) * math.sin(a) / m * 0.2
            v.append(tuple(q))
            hue = "steel" if abs(t) > 0.8 else "red"
            c.append(mix(hue + "_dk", hue, 0.35 + 0.65 * (math.sin(a) + 1) / 2) if hue == "red" else mix("steel_dk", "steel", (math.sin(a) + 1) / 2))
    for i in range(N):
        f += [[i * sec + k, i * sec + (k + 1) % sec, (i + 1) * sec + (k + 1) % sec, (i + 1) * sec + k] for k in range(sec)]
    f += [list(range(sec))[::-1], [N * sec + k for k in range(sec)]]
    emit("Horseshoe", "Head", v, f, c)
    for s in (-1, 1):
        x, y = arc(0.79 * s)
        block(f"Clamp{s}", "Head", (x, y, 0), (0.5, 0.09, 0.5), "yel_dk", "yel", ch=0.06)
        block(f"Pole{s}", "Head", (arc(1)[0] * s if s > 0 else -arc(1)[0], arc(1)[1] + 0.01, 0), (0.3, 0.06, 0.3), "navy", "navy_lt", ch=0.025)
    # éclair gravé au milieu, étincelles entre les pôles
    bolt = [(-0.02, 0.15), (0.09, 0.15), (0.03, 0.03), (0.1, 0.03), (-0.05, -0.17), (0.0, -0.03), (-0.09, -0.03)]
    plate("Bolt", "Head", (0, 1.56, 0.205), (1, 0, 0), (0, 1, 0), bolt, 0.05, "yel", "yel", glow="volt")
    for g, y, amp, k in (("Arc1", 2.32, 0.1, 0), ("Arc2", 2.14, 0.08, 1)):
        pts = [(-0.42 + 0.84 * i / 7, y + (amp if (i + k) % 2 else -amp) * (0 < i < 7), 0.06 * math.sin(i * 2.1)) for i in range(8)]
        tube(g + "Spark", g, pts, [0.02] + [0.035] * 6 + [0.02], "steel", sides=5, sub=1, glow="volt")


# ================================================================== 5. Main à ressort
def spring_glove():
    setup("SpringGlove", {**BRASS, "pur": "7b3fe0", "pur_lt": "a873ff", "pur_dk": "4a1f98", "yel": "ffcf3f", "yel_dk": "d9930f", "red": "f2414f", "red_lt": "ff7f7f", "red_dk": "a81d3c",
                          "steel": "e4ebf4", "steel_dk": "8d9bb3", "white": "ffffff", "white_dk": "d3d8ec", "ink": "33284a"}, {"bulb": ("ffe45c", 1.1)})
    group("Handle")
    group("Crank", 0.36, 0.72, 0)
    for i in range(6):
        group(f"Coil{i + 1}", 0, 1.2 + 0.11 * i, 0)
    group("Head", 0, 1.9, 0)
    # manche en sucre d'orge, boîte à diablotin
    turn("Grip", "Handle", [(-0.86, 0.09, "red_dk"), (-0.8, 0.16, "red")] + [(-0.7 + 0.1 * i, 0.15, "red" if i % 2 else "white") for i in range(10)] + [(0.32, 0.14, "red_dk")], seg=16,
         paint=lambda i, a, c: ("white" if (int(a / math.tau * 4 + i * 0.5) % 2) else "red") if 1 < i < 12 else c)
    turn("GripEnd", "Handle", [(-0.98, 0.05, "yel_dk"), (-0.95, 0.15, "yel"), (-0.84, 0.18, "yel"), (-0.79, 0.12, "yel_dk")], seg=12)
    block("Box", "Handle", (0, 0.72, 0), (0.7, 0.74, 0.7), "pur", "pur_lt", ch=0.07)
    for f in (0.37, 1.07):
        block(f"Rim{f}", "Handle", (0, f, 0), (0.78, 0.1, 0.78), "yel_dk", "yel", ch=0.035)
    for n, (c, U) in enumerate((((0, 0.72, 0.36), (1, 0, 0)), ((0, 0.72, -0.36), (-1, 0, 0)), ((-0.36, 0.72, 0), (0, 0, 1)))):
        plate(f"BoxStar{n}", "Handle", c, U, (0, 1, 0), star(0.24, 0.11), 0.05, "yel", "yel_dk", dome=0.03)
    for i, (x, u) in enumerate(((-1, -1), (-1, 1), (1, -1), (1, 1))):
        egg(f"Bulb{i}", "Handle", (0.35 * x, 1.09, 0.35 * u), 0.065, "white", sub=2, glow="bulb")
    turn("CrankAxle", "Crank", [(0, 0.09, "steel_dk"), (0.03, 0.1, "steel"), (0.1, 0.06, "steel")], o=(0.35, 0.72, 0), d=(1, 0, 0), seg=10)
    tube("CrankArm", "Crank", [(0.46, 0.72, 0), (0.48, 0.72, 0.16), (0.48, 0.72, 0.3)], 0.04, "steel_dk", "steel", sides=8)
    turn("CrankKnob", "Crank", [(0, 0.05, "red_dk"), (0.03, 0.09, "red"), (0.14, 0.1, "red_lt"), (0.2, 0.05, "red")], o=(0.46, 0.72, 0.31), d=(1, 0, 0), seg=10)
    for i in range(6):
        ring(f"Spring{i}", f"Coil{i + 1}", (0, 1.2 + 0.11 * i, 0), (0.12, 1, 0.06), 0.235 - 0.012 * i, 0.04, "steel" if i % 2 else "steel_dk", seg=18, seg2=6)
    # gant : manchette, paume, trois doigts et un pouce
    turn("Cuff", "Head", [(1.86, 0.2, "red_dk"), (1.88, 0.34, "red"), (1.96, 0.38, "red_lt"), (2.05, 0.34, "red"), (2.08, 0.26, "red_dk")], seg=18, flat=(1, 0.86))
    egg("Palm", "Head", (0, 2.34, 0), (0.42, 0.38, 0.26), "white_dk", "white")
    for i in range(3):  # coutures du dos de la main
        x = -0.2 + 0.2 * i
        tube(f"Seam{i}", "Head", [(x * 0.8, 2.16, 0.235), (x, 2.32, 0.262 - abs(x) * 0.17), (x * 1.1, 2.46, 0.235 - abs(x) * 0.15)], [0.02, 0.032, 0.02], "ink", sides=6)
    for i, x in enumerate((-0.29, 0.0, 0.29)):
        g = f"Finger{i + 1}"
        group(g, x, 2.56, 0)
        tube(g + "Tube", g, [(x * 0.95, 2.48, 0), (x * 1.15, 2.72, 0.05), (x * 1.3, 2.95, 0.04), (x * 1.35, 3.08, 0.0)], [0.135, 0.15, 0.155, 0.12], "white_dk", "white", sides=12, sub=4)
        egg(g + "Tip", g, (x * 1.35, 3.07, 0.0), 0.142, "white_dk", "white", sub=3)
    group("Finger4", -0.36, 2.26, 0)
    tube("Thumb", "Finger4", [(-0.3, 2.22, 0), (-0.52, 2.34, 0.02), (-0.66, 2.52, 0.02)], [0.13, 0.15, 0.13], "white_dk", "white", sides=12, sub=4)
    egg("ThumbTip", "Finger4", (-0.66, 2.54, 0.02), 0.142, "white_dk", "white", sub=3)


# ================================================================== 6. Poulpe
TENTACLES = 6


def kraken():
    setup("Kraken", {**BRASS, "skin": "9a5bea", "skin_lt": "cf9cff", "skin_dk": "5b2ca8", "suck": "ffc2dd", "white": "ffffff", "ink": "221534", "hat": "2a2745", "hat_lt": "4a4478",
                     "wood": "4f8f94", "wood_lt": "8cc7bf", "wood_dk": "2b5560", "rope": "f0d9a0", "rope_dk": "bd9550", "coral": "ff7f66", "coral_lt": "ffb394", "shell": "ffe3c8", "shell_dk": "f0a58c", "cheek": "ff9dc4"},
          {"pearl": ("aef7ff", 1.0)})
    group("Handle")
    group("Head", 0, 1.02, 0)
    # bois flotté, cordage, corail
    turn("Drift", "Handle", [(-0.95, 0.09, "wood_dk"), (-0.88, 0.16, "wood"), (-0.6, 0.14, "wood_lt"), (-0.2, 0.16, "wood"), (0.2, 0.14, "wood_lt"), (0.6, 0.16, "wood"), (0.95, 0.13, "wood_dk")], seg=9,
         paint=lambda i, a, c: shade(c, 0.88 + 0.2 * (math.sin(a * 4 + i) > 0)))
    for i in range(7):
        ring(f"Rope{i}", "Handle", (0, -0.42 + 0.085 * i, 0), (0.08, 1, 0.05), 0.155, 0.045, "rope" if i % 2 else "rope_dk", seg=14, seg2=6)
    turn("Guard", "Handle", brass([(0.72, 0.14), (0.75, 0.24), (0.8, 0.27), (0.87, 0.24), (0.9, 0.15)]), seg=16)
    for i, (x, u) in enumerate(((0.16, 0.1), (-0.17, 0.04), (0.02, -0.18))):
        base = (x * 0.8, 0.42 + 0.06 * i, u * 0.8)
        for k, (dx, df, L) in enumerate(((1, 0.3, 0.3), (1.2, -0.6, 0.22), (0.7, 1.3, 0.24))):
            tip = (x + dx * x * L * 5, base[1] + df * L * 0.6, u + dx * u * L * 5)
            tube(f"Coral{i}{k}", "Handle", [base, tuple((a + b) / 2 + 0.02 for a, b in zip(base, tip)), tip], [0.05, 0.042, 0.03], "coral", "coral_lt", sides=6, sub=2)
            egg(f"CoralTip{i}{k}", "Handle", tip, 0.045, "coral_lt", "shell", sub=1)
    shell = [radial(a, 0.2 * (1 + 0.08 * (n % 2))) for n, a in enumerate(range(0, 181, 15))] + [(-0.06, -0.1), (0.06, -0.1)]
    plate("Shell", "Handle", (0, 0.6, 0.17), (1, 0, 0), (0, 1, 0.12), shell, 0.05, "shell", "shell_dk", dome=0.05)
    egg("Pearl", "Handle", (0, 0.53, 0.25), 0.07, "white", sub=2, glow="pearl")
    # poulpe : tête ronde vers le joueur, bras vers l'avant
    egg("Mantle", "Head", (0, 1.32, 0.05), (0.44, 0.44, 0.42), "skin_dk", "skin_lt",
        paint=lambda p: mix("skin_dk", "skin_lt", min(1, max(0, 0.42 + p.z * 0.45 - p.y * 0.18))))
    egg("Skirt", "Head", (0, 1.64, 0), (0.36, 0.2, 0.34), "skin_dk", "skin")
    for i, (x, f, u, r) in enumerate(((0.3, 1.18, 0.28, 0.05), (0.36, 1.34, 0.22, 0.035), (-0.33, 1.15, 0.24, 0.045), (-0.18, 1.0, 0.27, 0.035))):
        egg(f"Spot{i}", "Head", (x, f, u), (r, r, r * 0.7), "skin_lt", "suck", sub=2)
    for s in (-1, 1):
        egg(f"Eye{s}", "Head", (0.19 * s, 1.34, 0.4), (0.13, 0.14, 0.1), "white", sub=3)
        egg(f"Iris{s}", "Head", (0.17 * s, 1.29, 0.46), (0.08, 0.09, 0.06), "ink", sub=2)
        egg(f"Gleam{s}", "Head", (0.2 * s, 1.25, 0.51), 0.028, "white", sub=1)
        egg(f"Blush{s}", "Head", (0.35 * s, 1.44, 0.27), (0.06, 0.07, 0.05), "cheek", sub=2)
    # pirate : cache-œil étoilé, sangle, sourire (le bas du visage est côté main)
    egg("Patch", "Head", (0.19, 1.34, 0.44), (0.165, 0.17, 0.1), "hat", "hat_lt", sub=3)
    plate("PatchStar", "Head", (0.195, 1.34, 0.535), (1, 0, 0), (0, 1, 0), star(0.085, 0.038), 0.03, "brass_lt", "brass", dome=0.025)
    strap = Vector((0.19, 0.02, 0.35)).cross(Vector((0.45, -1, 0)))
    ring("Strap", "Head", (0, 1.32, 0.05), tuple(strap), 0.43, 0.034, "hat", seg=28, seg2=6)
    tube("Smile", "Head", [(-0.16, 1.16, 0.41), (-0.08, 1.075, 0.41), (0.03, 1.07, 0.41), (0.13, 1.14, 0.415)], [0.02, 0.03, 0.03, 0.02], "ink", sides=6)
    egg("Dimple", "Head", (-0.17, 1.17, 0.4), 0.034, "ink", sub=1)
    spike("Fang", "Head", (-0.03, 1.085, 0.42), (0, -1, 0.1), 0.1, 0.07, "white", "white", sides=4)
    for i in range(TENTACLES):
        a = 90 + 360 / TENTACLES * (i + 0.5)
        A, B = f"Arm{i + 1}", f"Tip{i + 1}"

        def at(r, f):
            x, u = radial(a, r)
            return (x, f, u)

        group(A, *at(0.24, 1.62))
        group(B, *at(0.58, 2.04))
        tube(A + "T", A, [at(0.2, 1.56), at(0.38, 1.76), at(0.54, 1.94), at(0.58, 2.08)], [0.14, 0.13, 0.115, 0.1], "skin_dk", "skin", sides=9)
        tube(B + "T", B, [at(0.58, 2.02), at(0.58, 2.24), at(0.46, 2.44), at(0.42, 2.6), at(0.54, 2.7)], [0.1, 0.09, 0.07, 0.05, 0.02], "skin", "skin_lt", sides=9)
        for k, (r, f, s) in enumerate(((0.3, 1.86, 0.05), (0.43, 1.98, 0.046))):
            egg(f"{A}S{k}", A, at(r, f), s, "suck", "white", sub=1)
        for k, (r, f, s) in enumerate(((0.485, 2.14, 0.042), (0.47, 2.27, 0.038), (0.4, 2.4, 0.03))):
            egg(f"{B}S{k}", B, at(r, f), s, "suck", "white", sub=1)


# ================================================================== 7. Dragonnet
def dragonet():
    setup("Dragonet", {**BRASS, "sc": "1fae8b", "sc_lt": "62e6b4", "sc_dk": "0d6a63", "belly": "ffe2a0", "belly_dk": "e0a95a", "horn": "ffe9c2", "horn_dk": "c98f4c", "wing": "ff8f4d", "wing_dk": "d1493a",
                       "lea": "7a3b2a", "lea_lt": "a9583b", "tooth": "fffbe8", "mouth": "c3314b", "ink": "1c1726", "tong": "ff7f93"},
          {"eye": ("ffe14a", 1.1), "fire": ("ff9a2e", 1.2)})
    group("Handle")
    group("WingL", -0.2, 0.72, 0.12)
    group("WingR", 0.2, 0.72, 0.12)
    group("Head", 0, 1.12, 0)
    group("Jaw", 0, 1.42, -0.1)
    # poignée : cuir tressé, queue de dragon au pommeau
    tube("Tail", "Handle", [(0, -0.72, 0), (0, -1.0, 0), (0, -1.22, 0.12), (0, -1.3, 0.34)], [0.15, 0.11, 0.075, 0.03], "sc_dk", "sc", sides=9)
    plate("TailTip", "Handle", (0, -1.33, 0.44), (0, -0.25, 1), (1, 0, 0), [(0.2, 0), (0.02, 0.14), (-0.1, 0.05), (-0.1, -0.05), (0.02, -0.14)], 0.04, "wing", "wing_dk", dome=0.02)
    turn("Leather", "Handle", [(-0.74, 0.14, "lea")] + [(-0.68 + 0.12 * i, 0.175 if i % 2 else 0.15, "lea_lt" if i % 2 else "lea") for i in range(9)] + [(0.36, 0.14, "lea")], seg=12)
    for f in (-0.72, 0.36):
        turn(f"Cuff{f}", "Handle", brass([(f - 0.05, 0.14), (f - 0.02, 0.2), (f + 0.04, 0.2), (f + 0.07, 0.14)]), seg=14)
    turn("Neck", "Handle", [(0.38, 0.17, "sc_dk"), (0.5, 0.23, "sc"), (0.8, 0.25, "sc"), (1.1, 0.2, "sc_dk")], seg=14,
         paint=lambda i, a, c: c)
    for i in range(4):  # plaques du ventre et crête
        block(f"Plate{i}", "Handle", (0, 0.5 + 0.17 * i, -0.215), (0.26, 0.15, 0.09), "belly_dk", "belly", ch=0.03)
        spike(f"Crest{i}", "Handle", (0, 0.5 + 0.17 * i, 0.19), (0, -0.55, 1), 0.24 + 0.03 * i, 0.13, "wing_dk", "wing", sides=4)
    for s, g in ((-1, "WingL"), (1, "WingR")):  # ailes : un bras et trois doigts, toile entre eux
        root, wrist = (0.18 * s, 0.72, 0.12), (0.5 * s, 0.6, 0.52)
        tips = [(1.02 * s, 0.5, 0.66), (0.98 * s, 0.12, 0.36), (0.68 * s, -0.08, 0.16)]
        tube(f"WArm{s}", g, [root, (0.32 * s, 0.7, 0.36), wrist], [0.075, 0.06, 0.055], "sc", "sc_lt", sides=7, sub=2)
        for k, t in enumerate(tips):
            tube(f"WFin{s}{k}", g, [wrist, tuple((a + b) / 2 + (0.03 if n == 2 else 0) for n, (a, b) in enumerate(zip(wrist, t))), t], [0.045, 0.035, 0.012], "sc", "sc_lt", sides=6, sub=2)
        spike(f"WClaw{s}", g, wrist, (0.1 * s, 0.7, 0.8), 0.16, 0.08, "horn_dk", "horn")
        for k, (a, b) in enumerate(((tips[0], tips[1]), (tips[1], tips[2]), (tips[2], root))):
            m = tuple((p + q) / 2 * 0.72 + w * 0.28 for p, q, w in zip(a, b, wrist))
            v = [wrist, a, m, b]
            off = Vector((0.012 * s, -0.012, 0.014))
            vs = [tuple(Vector(q) + off) for q in v] + [tuple(Vector(q) - off) for q in v]
            fs = [[0, 1, 2], [0, 2, 3], [4, 6, 5], [4, 7, 6], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]]
            n1 = (Vector(vs[1]) - Vector(vs[0])).cross(Vector(vs[2]) - Vector(vs[0]))
            if n1.dot(off) < 0:
                fs = [q[::-1] for q in fs]
            emit(f"Web{s}{k}", g, vs, fs, ["wing_dk", "wing", "wing", "wing"] * 2)
    # tête
    egg("Skull", "Head", (0, 1.38, 0.08), (0.36, 0.36, 0.31), "sc_dk", "sc_lt")
    block("Snout", "Head", (0, 1.82, 0.08), (0.5, 0.66, 0.3), "sc", "sc_lt", ch=0.09, taper=(0.72, 0.72))
    egg("Nose", "Head", (0, 2.1, 0.14), (0.2, 0.13, 0.12), "sc", "sc_lt")
    block("Palate", "Head", (0, 1.8, -0.075), (0.4, 0.6, 0.05), "mouth", "mouth", ch=0.015, taper=(0.72, 1))
    egg("Fire", "Head", (0, 1.52, -0.09), (0.15, 0.16, 0.08), "mouth", sub=2, glow="fire")
    for s in (-1, 1):
        egg(f"Nostril{s}", "Head", (0.1 * s, 2.17, 0.2), (0.035, 0.04, 0.03), "ink", sub=1, glow="fire")
        egg(f"EyeBall{s}", "Head", (0.25 * s, 1.53, 0.25), (0.1, 0.13, 0.1), "ink", sub=3, glow="eye")
        egg(f"Slit{s}", "Head", (0.285 * s, 1.52, 0.31), (0.04, 0.045, 0.06), "ink", sub=2)
        tube(f"Brow{s}", "Head", [(0.13 * s, 1.72, 0.27), (0.27 * s, 1.56, 0.385), (0.36 * s, 1.36, 0.36)], [0.035, 0.065, 0.03], "sc_dk", "sc", sides=7)
        tube(f"Horn{s}", "Head", [(0.2 * s, 1.24, 0.28), (0.32 * s, 1.0, 0.46), (0.36 * s, 0.76, 0.54), (0.3 * s, 0.56, 0.68)], [0.095, 0.08, 0.055, 0.012], "horn_dk", "horn", sides=8)
        for k in range(3):  # collerette
            spike(f"Frill{s}{k}", "Head", (0.3 * s, 1.24 + 0.05 * k, 0.12 - 0.13 * k), (s, -1.0 + 0.1 * k, 0.35 - 0.4 * k), 0.36 - 0.05 * k, 0.15, "wing_dk", "wing", sides=4)
        for k in range(4):
            spike(f"Fang{s}{k}", "Head", ((0.2 - 0.018 * k) * s, 1.68 + 0.14 * k, -0.06), (0, 0.1, -1), 0.13 + 0.07 * (k == 3), 0.075, "tooth", "tooth", sides=5)
    for k in range(3):
        spike(f"NoseHorn{k}", "Head", (0, 2.02 - 0.2 * k, 0.2 + 0.03 * k), (0, -0.35, 1), 0.2 - 0.03 * k, 0.1, "horn_dk", "horn", sides=5)
    block("JawBone", "Jaw", (0, 1.76, -0.23), (0.42, 0.7, 0.14), "sc_dk", "sc", ch=0.05, taper=(0.66, 0.8))
    block("JawBelly", "Jaw", (0, 1.76, -0.29), (0.3, 0.6, 0.08), "belly_dk", "belly", ch=0.03, taper=(0.66, 0.8))
    tube("Tongue", "Jaw", [(0, 1.5, -0.15), (0, 1.8, -0.13), (0, 2.02, -0.15)], [0.08, 0.09, 0.05], "tong", sides=8, flat=0.5)
    for s in (-1, 1):
        for k in range(3):
            spike(f"JFang{s}{k}", "Jaw", ((0.17 - 0.02 * k) * s, 1.76 + 0.14 * k, -0.17), (0, 0.1, 1), 0.1 + 0.05 * (k == 2), 0.065, "tooth", "tooth", sides=5)
    spike("Beard", "Jaw", (0, 2.02, -0.28), (0, -0.4, -1), 0.24, 0.12, "wing_dk", "wing", sides=5)


# ================================================================== 8. Yo-yo cosmique
def cosmic_yoyo():
    setup("CosmicYoyo", {**BRASS, "nite": "3a2280", "nite_lt": "6a4ad0", "nite_dk": "1c0f4a", "pink": "ff6fc8", "cyan": "5fd6ff", "white": "ffffff", "gold": "ffc44a", "gold_lt": "ffeaa0", "gold_dk": "c47d18",
                         "ring": "ffb37a", "p1": "ff8a5c", "p2": "66e0c0"},
          {"star": ("fff2a8", 1.3), "neb": ("ff7ee0", 1.0), "comet": ("7fe9ff", 1.2)})
    group("Handle")
    group("Orbit", 0, 1.72, 0)
    group("Head", 0, 1.72, 0)
    turn("Pommel", "Handle", [(-0.98, 0.04, "gold_dk"), (-0.94, 0.12, "gold"), (-0.86, 0.15, "gold_lt"), (-0.78, 0.12, "gold_dk")], seg=8)
    egg("PommelGem", "Handle", (0, -1.05, 0), (0.09, 0.12, 0.09), "white", sub=1, glow="neb")
    turn("Wand", "Handle", [(-0.8, 0.11, "nite_dk"), (-0.5, 0.14, "nite_lt"), (0.0, 0.14, "nite"), (0.5, 0.12, "nite_lt"), (0.86, 0.1, "nite_dk")], seg=12)
    spiral = [(0.15 * math.cos(t * 0.9), -0.72 + t * 0.062, 0.15 * math.sin(t * 0.9)) for t in range(25)]
    tube("Spiral", "Handle", spiral, 0.028, "gold", "gold_lt", sides=6, sub=2)
    turn("Collar", "Handle", [(0.72, 0.1, "gold_dk"), (0.76, 0.2, "gold"), (0.8, 0.22, "gold_lt"), (0.86, 0.18, "gold"), (0.9, 0.1, "gold_dk")], seg=16)
    for k in range(5):  # petites étoiles serties dans le manche
        x, u = radial(90 + 72 * k, 0.21)
        egg(f"Stud{k}", "Handle", (x, 0.81, u), 0.04, "white", sub=1, glow="star")
    # croissant de lune qui tient le yo-yo, ouvert vers l'avant (dans le plan vertical f / u)
    pts, rad = [], []
    for i in range(15):
        t = i / 14 * 2 - 1
        a = t * math.radians(128)
        pts.append((0, 1.72 - 0.78 * math.cos(a), 0.78 * math.sin(a)))
        rad.append(0.02 + 0.13 * math.cos(t * math.pi / 2) ** 0.7)
    tube("Crescent", "Handle", pts, rad, "gold", "gold_lt", sides=10, sub=2)
    for s in (-1, 1):
        plate(f"MoonStar{s}", "Handle", (0, 2.26, 0.62 * s), (0, 1, 0), (0, 0, 1), star(0.13, 0.055), 0.05, "gold_lt", "gold", dome=0.03)
    # anneau de planètes, incliné
    ax = Vector((0.45, 0.25, 1)).normalized()
    ring("Halo", "Orbit", (0, 1.72, 0), ax, 0.98, 0.022, "white", seg=36, seg2=5, glow="comet")
    e1 = ax.cross(Vector((0, 1, 0))).normalized()
    e2 = ax.cross(e1)
    for k, (deg, r, c, c2) in enumerate(((20, 0.12, "p1", "gold_lt"), (150, 0.09, "p2", "white"), (265, 0.07, "pink", "white"))):
        q = Vector((0, 1.72, 0)) + (e1 * math.cos(math.radians(deg)) + e2 * math.sin(math.radians(deg))) * 0.98
        egg(f"Planet{k}", "Orbit", tuple(q), r, c, c2, sub=2)
        if k == 0:
            ring("Saturn", "Orbit", tuple(q), (0.3, 0.4, 1), 0.18, 0.02, "ring", seg=18, seg2=5)

    # yo-yo : deux coques de galaxie, axe horizontal
    def galaxy(i, a, c):
        swirl = math.sin(a * 2 + i * 1.1)
        return mix("nite_dk", "nite_lt", 0.5 + swirl * 0.5) if swirl < 0.35 else mix("nite_lt", "pink", (swirl - 0.35) / 0.65) if i % 2 else mix("nite_lt", "cyan", (swirl - 0.35) / 0.65)

    for s in (-1, 1):
        turn(f"Shell{s}", "Head", [(0.05, 0.1, "nite"), (0.07, 0.42, "nite"), (0.12, 0.52, "nite"), (0.2, 0.53, "nite"), (0.28, 0.48, "nite"), (0.33, 0.4, "nite"), (0.35, 0.3, "nite")],
             o=(0, 1.72, 0), d=(s, 0, 0), seg=28, paint=galaxy)
        ring(f"Edge{s}", "Head", (0.16 * s, 1.72, 0), (1, 0, 0), 0.525, 0.035, "gold_lt", seg=28, seg2=6)
        ring(f"Face{s}", "Head", (0.34 * s, 1.72, 0), (1, 0, 0), 0.34, 0.028, "gold", seg=24, seg2=6)
        plate(f"Star{s}", "Head", (0.36 * s, 1.72, 0), (0, 1, 0), (0, 0, 1), star(0.27, 0.12), 0.05, "gold_lt", "gold", dome=0.05, glow="star")
        for k in range(6):
            x, u = radial(60 * k + 25, 0.42)
            egg(f"Speck{s}{k}", "Head", (0.315 * s, 1.72 + x, u), 0.022 + 0.01 * (k % 2), "white", sub=1)
    turn("Axle", "Head", [(-0.07, 0.13, "white"), (0.07, 0.13, "cyan")], o=(0, 1.72, 0), d=(1, 0, 0), seg=14)


SKINS = {"FishingRod": fishing_rod, "Plunger": plunger, "Umbrella": umbrella, "Magnet": magnet, "SpringGlove": spring_glove, "Kraken": kraken,
         "Dragonet": dragonet, "CosmicYoyo": cosmic_yoyo}

if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1 :]
    for skin_id in args[1:] or SKINS:
        SKINS[skin_id]()
        finish(os.path.join(os.path.abspath(args[0]), skin_id))
