"""Effets manga de la capture, dessinés image par image à partir de la liste FX de clips.py.

Style « animé » : le dessin change toutes les 2 images, sa position suit l'action à chaque image. Un dessin = un objet visible
une seule image ; aucune simulation. Dans Roblox, chaque effet se refait en particules / Beam aux mêmes images.
Lisibilité : lignes de vitesse seulement au bord de l'écran, aura derrière le joueur, un seul éclair franc par coup.
"""

import math
import random

import bpy
import manga_kit as mk
from mathutils import Matrix, Vector
from solver import FLIP, MONSTER_AT

WHITE, YELLOW, CYAN, PALE = "ffffff", "ffd23c", "5ff5ff", "d2fffa"
LIFE = {"dust": 17, "impact": 9, "strokes": 9, "sparks": 7, "snap": 9, "ring": 13, "sweat": 17, "alert": 13, "breath": 20}
SKID_LIFE = 13


def ease(t):
    return 1 - (1 - t) ** 3


class Frame:
    """Une image : repères utiles + les deux maillages à remplir (encré et lumineux)."""

    def __init__(self, f, cam, fov):
        self.f, self.M, self.at = f, cam.to_3x3(), cam.translation
        self.half = math.tan(math.radians(fov) / 2)
        self.solid, self.light = mk.Builder(), mk.Builder()
        P, m = f["player"][0], f["monster"]
        self.P = {"LF": FLIP @ P["LeftFoot"], "RF": FLIP @ P["RightFoot"], "PHEAD": FLIP @ P["Head"] + Vector((0, 0, 1.0)), "HOOK": f["end"] + (f["end"] - f["start"]).normalized() * 0.5}
        self.P["PFEET"] = (self.P["LF"] + self.P["RF"]) / 2
        self.P["BODY"] = FLIP @ P["LowerTorso"]
        self.paws = [MONSTER_AT + m[n][0] + m[n][1] @ Vector((0, 0, -1.3)) for n in ("LegFL", "LegFR", "LegBL", "LegBR")]
        self.P["MFEET"] = sum(self.paws, Vector()) / 4
        self.P["MHEAD"] = MONSTER_AT + m["Head"][0] + m["Head"][1] @ Vector((0, -0.7, 0.8))

    def face(self, p, x, y, push=0.0):
        """Point du plan de l'écran passant par p, rapproché de la caméra de push."""
        return p + (self.at - p).normalized() * push + self.M @ Vector((x, y, 0))

    def poly(self, pts, hexc, power=1.0):
        """Éventail plein autour du premier point."""
        self.light.add([tuple(p) for p in pts], [(0, i, i + 1) for i in range(1, len(pts) - 1)], mk.glow(hexc, power), "x", False)

    def needle(self, a, b, w, hexc, power=1.0, k=0.35):
        s = (b - a).cross(self.at - a)
        if s.length < 1e-6:
            return
        s = s.normalized() * w
        m = a.lerp(b, k)
        self.light.add([tuple(v) for v in (a, m + s, b, m - s)], [(0, 1, 2, 3)], mk.glow(hexc, power), "x", False)

    def cable(self, t):
        f = self.f
        return f["start"].lerp(f["end"], t) - Vector((0, 0, f["sag"] * 4 * t * (1 - t)))

    def zigzag(self, pts, amp, w, rnd, hexc=PALE, power=2.2):
        """Éclair : ruban brisé, épais au milieu."""
        n = len(pts) - 1
        q = [p + self.M @ Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), 0)) * amp * (0 < i < n) for i, p in enumerate(pts)]
        for i in range(n):
            s = (q[i + 1] - q[i]).cross(self.at - q[i])
            if s.length < 1e-6:
                continue
            s.normalize()
            wa, wb = (w * (1 - abs(2 * j / n - 1)) + 0.006 for j in (i, i + 1))
            V = [q[i] + s * wa, q[i + 1] + s * wb, q[i + 1] - s * wb, q[i] - s * wa]
            self.light.add([tuple(v) for v in V], [(0, 1, 2, 3)], mk.glow(hexc, power), "x", False)


# =================================================================== EFFETS D'UN COUP : age t de 0 à 1
def puffs(F, p, t, k, rnd, n, away, spread=1.0):
    """Bouffée de poussière : boules qui s'écartent, montent un peu, puis se dégonflent."""
    base = math.atan2(away[1], away[0])
    for i in range(n):
        a = base + rnd.uniform(-1.0, 1.0) * spread
        far = (i + 0.5) / n  # gros au centre, petits au bord : un nuage, pas des billes
        d, r0, up = 0.15 + 1.05 * far, (0.40 - 0.24 * far) * rnd.uniform(0.85, 1.15), rnd.uniform(0.05, 0.55)
        r = k * r0 * min(1, t * 5 + 0.35) * (1 - max(0, t - 0.4) / 0.6) ** 0.8
        if r < 0.02:
            continue
        e = ease(t) * k * d * 1.25
        F.solid.ball((p.x + math.cos(a) * e, p.y + math.sin(a) * e, r * 0.5 + up * ease(t) * k), r, mk.flat("fff3d6", 0), "x", (1.15, 1.15, 0.9), 9, 6)


def dust(F, who, t, k, rnd, two):
    if who == "PAWS":
        for p in F.paws:
            puffs(F, p, t, k * 1.25, rnd, 5, (-0.7, -0.5), 1.6)
    else:
        puffs(F, F.P[who], t, k, rnd, 9, (0.35, -1), 1.3)


def star(F, p, r1, r2, n, hexc, power, rnd, push):
    pts = [F.face(p, 0, 0, push)]
    for i in range(n * 2 + 1):
        j = i % (n * 2)
        if i == n * 2:
            pts.append(pts[1])
            break
        r = r1 * rnd.uniform(0.7, 1.3) if j % 2 == 0 else r2
        pts.append(F.face(p, math.cos(j / n * math.pi) * r, math.sin(j / n * math.pi) * r, push))
    F.poly(pts, hexc, power)


def impact(F, who, t, k, rnd, two):
    """Éclat en étoile au contact du crochet, puis éclats projetés."""
    p = F.P[who]
    if t < 0.62:
        s = k * (0.75 + 0.55 * ease(t / 0.62)) * (1 if t < 0.4 else 1 - (t - 0.4) / 0.24)
        star(F, p, 1.55 * s, 0.62 * s, 11, YELLOW, 1.3, rnd, 1.6)
        star(F, p, 1.15 * s, 0.45 * s, 11, WHITE, 1.6, rnd, 1.65)
    fix = random.Random(7)
    for i in range(14):
        a = (i + fix.uniform(0.1, 0.9)) / 14 * math.tau
        r = k * (0.9 + 1.7 * ease(t) * fix.uniform(0.7, 1.2))
        ln = k * fix.uniform(0.5, 1.0) * (1 - t)
        u = (math.cos(a), math.sin(a))
        F.needle(F.face(p, u[0] * r, u[1] * r, 1.6), F.face(p, u[0] * (r + ln), u[1] * (r + ln), 1.6), 0.05 * k, WHITE, 1.4, 0.6)


def strokes(F, who, t, k, rnd, two):
    """Traits de choc autour de la tête : le visage reste libre."""
    p, k = F.P[who], k * 1.35
    for i in range(9):
        a = math.radians(-20 + 220 * i / 8) + rnd.uniform(-0.08, 0.08)
        r = 1.45 + 0.75 * ease(t) + rnd.uniform(-0.1, 0.1)
        ln = k * rnd.uniform(0.55, 1.0) * (1 - t) ** 0.7
        u = (math.cos(a), math.sin(a))
        F.needle(F.face(p, u[0] * r, u[1] * r, 0.5), F.face(p, u[0] * (r + ln), u[1] * (r + ln), 0.5), 0.062 * k, WHITE, 1.3)


def sparks(F, who, t, k, rnd, two):
    p = F.P[who]
    fix = random.Random(3)
    if t < 0.45:
        star(F, p, 0.62 * k, 0.24 * k, 7, WHITE, 1.6, rnd, 1.2)
    for i in range(8):
        a, v = fix.uniform(0, math.tau), fix.uniform(0.6, 1.5)
        q = F.face(p, math.cos(a) * v * ease(t) * k * 1.3, math.sin(a) * v * ease(t) * k * 1.3 - 0.8 * t * t, 1.2)
        F.needle(q, F.face(q, math.cos(a) * 0.32 * (1 - t), math.sin(a) * 0.32 * (1 - t)), 0.035, YELLOW, 1.5)


def snap(F, who, t, k, rnd, two):
    """Le câble se tend d'un coup : une onde le parcourt, des éclats s'en détachent."""
    c = ease(t)
    for s in (0.5 - 0.5 * c, 0.5 + 0.5 * c):
        p = F.cable(max(0.02, min(0.98, s)))
        for q in (-1, 1):
            F.needle(F.face(p, 0, 0.10 * q, 0.2), F.face(p, 0, (0.12 + 0.75 * k * (1 - t)) * q, 0.2), 0.05, WHITE, 1.4)
    for i in range(12):
        s = (i + 0.5) / 12
        q = 1 if i % 2 else -1
        o = 0.12 + 0.55 * c * k
        F.needle(F.face(F.cable(s), 0, o * q, 0.2), F.face(F.cable(min(1, s + 0.02)), 0, (o + 0.26 * k * (1 - t)) * q, 0.2), 0.03, PALE, 1.4)


def ring(F, who, t, k, rnd, two):
    """Onde au sol, brisée comme un trait de pinceau."""
    p = F.P[who]
    r = k * (0.7 + 3.0 * ease(t))
    w = 0.26 * k * (1 - t)
    n = 44
    mat = mk.glow(PALE, 1.2)
    for i in range(n):
        if rnd.random() < 0.16 + 0.45 * t:
            continue
        a, b = i / n * math.tau, (i + 1) / n * math.tau
        V = [(p.x + math.cos(c) * q, p.y + math.sin(c) * q, 0.07) for c, q in ((a, r), (b, r), (b, r - w), (a, r - w))]
        F.light.add(V, [(0, 1, 2, 3)], mat, "x", False)


def sweat(F, who, t, k, rnd, two):
    """Gouttes d'effort, projetées au-dessus de la tête."""
    p = F.P[who]
    fix = random.Random(11)
    for i in range(5):
        a = math.radians((25, 60, 100, 135, 165)[i] + fix.uniform(-8, 8))
        v = fix.uniform(1.0, 1.5)
        d = (1.05 if who == "PHEAD" else 0.9) + v * ease(t) * 0.95
        c = F.face(p, math.cos(a) * d, math.sin(a) * d - 1.1 * t * t, 0.6)
        r = (0.125 if who == "PHEAD" else 0.19) * k * min(1, t * 6) * (1 - max(0, t - 0.6) / 0.4)
        if r > 0.015:
            F.solid.ball(c, r, mk.flat("a9ecff", 0), "x", (0.8, 0.8, 1.35), 8, 6)


def alert(F, who, t, k, rnd, two):
    """Trois traits de surprise au-dessus de la tête (signe classique du manga)."""
    p = F.P[who]
    s = k * min(1, t * 6) * (1 if t < 0.7 else (1 - t) / 0.3)
    for a in (62, 90, 118):
        u = (math.cos(math.radians(a)), math.sin(math.radians(a)))
        r = 1.35 if who == "PHEAD" else 1.5
        if s > 0.05:
            F.solid.spike(F.face(p, u[0] * r, u[1] * r, 0.6), F.face(p, u[0] * (r + 0.85 * s), u[1] * (r + 0.85 * s), 0.6), 0.10 * s, mk.flat(YELLOW, 0), "x")


def breath(F, who, t, k, rnd, two):
    """Souffle court du monstre épuisé."""
    p = F.P[who] + Vector((-0.15, -0.9, -0.55))
    for i in range(3):
        r = 0.34 * k * min(1, t * 4) * (1 - t) ** 0.7 * (1 - 0.2 * i)
        if r > 0.02:
            F.solid.ball(p + Vector((-0.35 * i - 0.5 * ease(t), -0.25 * i - 0.6 * ease(t), 0.45 * t + 0.1 * i)), r, mk.flat("f4f8ff", 0), "x", (1.1, 1, 0.9), 9, 6)


# =================================================================== EFFETS TENUS : g = enveloppe 0..1, i = image depuis le début
def lines(F, who, g, k, rnd, i):
    """Lignes de vitesse depuis les bords ; le milieu, où sont les personnages, reste libre."""
    D = 0.6
    hy, asp = F.half * D, 16 / 9
    M = Matrix.Translation(F.at) @ F.M.to_4x4()
    for _ in range(int(52 * k * g)):
        a = rnd.uniform(0, math.tau)
        c, s = math.cos(a), math.sin(a)
        edge = 1 / max(abs(c), abs(s))  # distance du bord de l'écran dans cette direction
        r0 = edge * rnd.uniform(0.74, 0.97)
        w = rnd.uniform(0.004, 0.013) * (0.6 + 0.4 * k)
        V = [M @ Vector((x * hy * asp, y * hy, -D)) for x, y in ((c * r0, s * r0), (math.cos(a + w) * 1.6, math.sin(a + w) * 1.6), (math.cos(a - w) * 1.6, math.sin(a - w) * 1.6))]
        F.light.add([tuple(v) for v in V], [(0, 1, 2)], mk.glow(WHITE, 1.0), "x", False)


def trail(F, who, g, k, rnd, i):
    """Traînée du crochet lancé."""
    h, s = F.f["hook"][0], F.f["start"]
    d = (h - s).normalized()
    ln = min((h - s).length, 2.8)
    for _ in range(7):
        o = F.M @ Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), 0)) * 0.36
        F.needle(h + o + d * 0.4, h + o * 1.4 - d * ln * rnd.uniform(0.5, 1), 0.04, rnd.choice((WHITE, PALE)), 1.3, 0.2)


def tension(F, who, g, k, rnd, i):
    """Vibration : traits courts qui longent le câble."""
    for _ in range(round(3 + 7 * k * g)):
        s = rnd.uniform(0.08, 0.86)
        o = rnd.choice((-1, 1)) * rnd.uniform(0.17, 0.34)
        F.needle(F.face(F.cable(s), 0, o, 0.1), F.face(F.cable(s + rnd.uniform(0.05, 0.10)), 0, o * 1.05, 0.1), 0.028 * (0.6 + 0.5 * k), WHITE, 1.3, 0.5)


def bolts(F, who, g, k, rnd, i):
    """Énergie : éclairs qui s'enroulent autour du câble."""
    for _ in range(max(1, round(3 * k * g))):
        s, ln = rnd.uniform(0.02, 0.62), rnd.uniform(0.2, 0.34)
        F.zigzag([F.cable(s + ln * q / 7) + (F.at - F.cable(s)).normalized() * 0.15 for q in range(8)], 0.30 * k, 0.045, rnd, rnd.choice((PALE, CYAN)))


def aura(F, who, g, k, rnd, i):
    """Énergie de la traction puissante : flammes derrière la silhouette, éclats qui montent autour."""
    p = F.P["BODY"]
    back = -1.5  # derrière le joueur : elle le découpe sans jamais le cacher
    lean = FLIP @ F.f["player"][0]["Head"] - p
    axis = F.M.transposed() @ lean
    axis = Vector((axis.x, axis.y))
    side = Vector((-axis.y, axis.x)).normalized()
    for hexc, sc, bk, pw in ((CYAN, 1.0, back - 0.05, 1.0), (PALE, 0.82, back, 1.15)):
        L, n = [], 22
        for q in range(n + 1):
            a = q / n * math.pi * 1.5 - math.pi * 0.25  # du flanc droit au flanc gauche en passant par la tête
            r = sc * 1.75 * g**0.5
            v = side * (-math.cos(a) * r * 1.05) + axis.normalized() * (math.sin(a) * r * 1.35 + axis.length * 0.62)
            if q % 2:  # langue de flamme : elle monte toujours vers le haut de l'écran, plus haute au sommet
                h = 0.45 + 0.95 * max(0, math.sin(a)) + rnd.uniform(-0.15, 0.35)
                v += Vector((math.cos(a) * -0.28 * (1 if side.x > 0 else -1), h)) * sc * g
            L.append(F.face(p, v.x, v.y, bk))
        c = axis * 0.35
        F.poly([F.face(p, c.x, c.y, bk), *L], hexc, pw)
    feet = F.P["PFEET"]
    fix = random.Random(5)
    for _ in range(14):  # éclats montants
        a, sp, ph = fix.uniform(0, math.tau), fix.uniform(0.045, 0.085), fix.random()
        t = (i * sp + ph) % 1
        r = 1.5 + fix.uniform(0, 0.9)
        q = Vector((feet.x + math.cos(a) * r, feet.y + math.sin(a) * r * 1.2, 0.1 + 4.6 * t))
        s = g * math.sin(math.pi * t)
        F.needle(q, q + Vector((0, 0, 0.75 * s)), 0.05 * s, CYAN, 1.5, 0.5)
    if g > 0.6:
        for _ in range(2):
            a = rnd.uniform(-0.4, math.pi + 0.4)
            o = [F.face(p, math.cos(a + 0.18 * q) * 2.0, 0.6 + math.sin(a + 0.18 * q) * 2.4, back + 0.3) for q in range(7)]
            F.zigzag(o, 0.24, 0.05, rnd, WHITE)


SHOTS = {"dust": dust, "impact": impact, "strokes": strokes, "sparks": sparks, "snap": snap, "ring": ring, "sweat": sweat, "alert": alert, "breath": breath}
HELD = {"lines": lines, "trail": trail, "tension": tension, "bolts": bolts, "aura": aura}


def draw(frames, cams, events, n0, loop):
    """Dessins de chaque image. events : (effet, début, fin, ancre, force, graine) en images de cette séquence."""
    out = []
    if loop:
        events = [(e[0], e[1] + j * n0, e[2] + j * n0 if e[2] is not None else None, *e[3:]) for e in events for j in (-1, 0)]
    for i, (f, (cam, fov)) in enumerate(zip(frames, cams)):
        F = Frame(f, cam, fov)
        j = i % n0 if loop else i
        for kind, a, b, who, k, seed in events:
            if j < a:
                continue
            rnd = random.Random(seed * 977 + (j - a) // 2)
            if kind in SHOTS:
                t = (j - a) / LIFE[kind]
                if t < 1:
                    # poussière : un seul tirage pour toute sa vie, et elle reste où elle est née
                    if kind == "dust":
                        G = Frame(frames[max(0, a)], cam, fov)
                        G.solid = F.solid
                        dust(G, who, t, k, random.Random(seed), 0)
                    else:
                        SHOTS[kind](F, who, t, k, rnd, 0)
            elif kind == "skid":
                for s in range(a, min(b, j) + 1, 3):
                    t = (j - s) / SKID_LIFE
                    if 0 <= t < 1:
                        G = Frame(frames[max(0, min(s, len(frames) - 1))], cam, fov)
                        r = random.Random(seed * 31 + s)
                        for p in G.paws if who == "PAWS" else [G.P[who]]:
                            puffs(F, p, t, k * (1.15 if who == "PAWS" else 0.8), r, 2, (0, 1) if who != "PAWS" else (-0.4, 0.2), 1.5)
            elif j <= b:
                g = min(1, (j - a + 1) / 4, (b - j + 1) / 7)
                HELD[kind](F, who, g, k, rnd, j - a)
        out.append((F.solid, F.light))
    return out


def objects(name, drawings, collection, loop, viewport):
    """Un objet par dessin non vide, visible une seule image. Une action FX_<clip>, un emplacement par objet.
    viewport : masque aussi dans la vue 3D (fichier enregistré) ; inutile et 4 fois plus lent pour un simple rendu."""
    act = bpy.data.actions.new("FX_" + name)
    act.use_fake_user, act.use_frame_range, act.use_cyclic = True, True, loop
    act.frame_start, act.frame_end = 1, len(drawings)
    strip = act.layers.new("Base").strips.new(type="KEYFRAME")
    n = 0
    for i, pair in enumerate(drawings):
        for b, tag in zip(pair, ("Encre", "Lumiere")):
            if not b.v:
                continue
            ob = b.build(f"FX_{name}_{i + 1:03d}_{tag}", collection)
            ob.visible_shadow = False
            if tag == "Encre":
                mk.outline(ob, 0.028)
            slot = act.slots.new(id_type="OBJECT", name=ob.name)
            bag = strip.channelbag(slot, ensure=True)
            for path in ("hide_render", "hide_viewport") if viewport else ("hide_render",):
                fc = bag.fcurves.new(path)
                keys = [(i + 1, 0.0), (i + 2, 1.0)] if i == 0 else [(0, 1.0), (i + 1, 0.0), (i + 2, 1.0)]
                fc.keyframe_points.add(len(keys))
                for kp, co in zip(fc.keyframe_points, keys):
                    kp.co, kp.interpolation = co, "CONSTANT"
                fc.update()
            ad = ob.animation_data_create()
            ad.action, ad.action_slot = act, slot
            n += 1
    return n
