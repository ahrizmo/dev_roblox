"""Capture d'un monstre volant (Rune-Owl) : chorégraphie, ailes et pose des os. Aucun objet Blender ici.

Le joueur, le grappin et la caméra gardent les clips des quadrupèdes (clips.py) : mêmes durées, mêmes images clés, donc
aucune animation du joueur en plus à publier. Seuls changent le monstre, le crochet (posé sur le poitrail) et les effets.

Mêmes conventions que clips.py : (tangage, roulis, lacet), tangage > 0 = penché en avant, y > 0 = s'éloigne du joueur.
wing : (ouverture moyenne, amplitude du battement, écart gauche/droite, avancée des plumes, inclinaison du plan) en degrés ;
rate : battements par seconde ; legs : tangage des serres (< 0 = tendues vers le joueur).
"""

import json
import math
import os

import numpy as np
import player_rig as pr
import solver as sv
from clips import CLIPS, FPS
from clips import FX as BASE_FX
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
MESH = os.path.join(ROOT, "assets", "monsters", "rune_owl", "mesh")
INFO = json.load(open(os.path.join(MESH, "RuneOwl_mesh.json"), encoding="utf8"))
SCALE = INFO["scale"]
BONES = ["Torso", "Head", "Tail", "WingL", "WingR", "Legs"]
ALIAS = {"Eyes": "Head"}  # groupes qui suivent un autre os


def blend(v):
    return Vector((-v[0], v[2], v[1]))


BOX = {m["name"].split("_", 1)[1]: m for m in INFO["meshes"]}
PIVOTS = {b: blend(BOX[b]["pivot"]) for b in BONES}
_l = BOX["Legs"]  # pattes d'un seul bloc : elles tournent autour du haut de leur boîte (idem dans CaptureMotion)
PIVOTS["Legs"] = blend((_l["center"][0], _l["center"][1] + _l["size"][1] / 2, _l["center"][2]))
_t = BOX["Torso"]
COLLAR = blend((0, PIVOTS["Head"].z * 0.8, _t["center"][2] - _t["size"][2] / 2))  # crochet : devant du poitrail
CENTER = Vector((0, 0, 1.9))
FACING, SPREAD, TEMPO = 14, 16, 0.85  # réglages d'ensemble : lacet vers la caméra, avancée des ailes, rythme des battements

READY = {
    "mpos": (0.0, 0.45, 1.15), "mrot": (-16, 3, -20), "mhead": (18, -4, 12), "mtail": (-10, 0, 0),
    "wing": (72, 40, 0, 30, -20), "rate": (3.0,), "legs": (-28,), "mshake": (0.2,),
}
NAMES = list(READY)
SLICE, _o = {}, 0
for _n in NAMES:
    SLICE[_n] = slice(_o, _o + len(READY[_n]))
    _o += len(READY[_n])


def w(base, **k):
    return {**base, **k}


# ------------------------------------------------------------------ LANCEMENT : posé, il sursaute, s'envole, le câble le retient
PERCH = dict(mpos=(0, 0, 0), mrot=(0, 0, -20), mhead=(-4, 0, 10), mtail=(0, 0, 0), wing=(0, 0, 0, 0, 0), rate=(2.6,), legs=(0,), mshake=(0,))
LOOK = w(PERCH, mhead=(-10, 12, 20), mpos=(0, 0.05, -0.02), wing=(5, 0, 0, 0, 0))
CROUCH = w(PERCH, mpos=(0, 0.15, -0.02), mrot=(6, 0, -20), mhead=(-16, 0, 16), wing=(22, 0, 0, 8, 0))
HIT = dict(mpos=(0, 0.95, 0.75), mrot=(-30, 8, -16), mhead=(-14, 12, 14), mtail=(26, 0, 0), wing=(112, 12, 0, 40, -10), rate=(3.6,), legs=(-55,), mshake=(0.6,))
RISE = dict(mpos=(0, 1.25, 1.85), mrot=(-24, -5, -24), mhead=(16, -6, 16), mtail=(14, 0, 0), wing=(74, 46, 0, 34, -26), rate=(4.2,), legs=(-40,), mshake=(0.4,))
LAUNCH = [(0, "s", PERCH), (10, "s", LOOK), (19, "s", CROUCH), (25, "l", w(CROUCH, mpos=(0, 0.25, 0.0))), (28, "o", HIT), (38, "s", RISE),
          (45, "o", dict(mpos=(0, 0.05, 1.05), mrot=(-8, 4, -18), mhead=(6, 0, 12), wing=(88, 36, 0, 36, -20), rate=(4.0,), legs=(-44,), mshake=(0.6,))), (52, "s", READY)]

# ------------------------------------------------------------------ TRACTION : il recule en battant des ailes, le joueur le ramène
BACK = dict(mpos=(0.10, 1.45, 1.75), mrot=(-28, -5, -24), mhead=(28, -6, 16), mtail=(-22, 0, 0), wing=(70, 50, 0, 38, -34), legs=(-46,))
DRAG = dict(mpos=(0.0, -0.75, 0.75), mrot=(12, 6, -14), mhead=(-8, 6, 8), mtail=(22, 0, 0), wing=(98, 30, 0, 14, 8), legs=(-66,))
HOLD = dict(mpos=(0.02, -0.25, 0.95), mrot=(-6, -4, -18), mhead=(12, -4, 12), mtail=(4, 0, 0), wing=(82, 46, 0, 30, -20), legs=(-50,))


def scaled(k, pose):
    return {n: tuple(r + k * (v - r) for r, v in zip(READY[n], val)) for n, val in pose.items()}


def pull(level):
    n = CLIPS[f"Pull_{level}"][0]["length"]
    k = {1: 0.5, 2: 0.8, 3: 1.1}[level]
    rate, sh = {1: 2.6, 2: 3.4, 3: 4.4}[level], {1: 0.2, 2: 0.45, 3: 0.8}[level]
    f = lambda t: round(n * t)  # noqa: E731
    p = lambda pose, **x: {**scaled(k, pose), "rate": (rate,), "mshake": (sh,), **x}  # noqa: E731
    ready = dict(rate=(rate,))
    return [(0, "s", ready), (f(0.17), "s", p(BACK)), (f(0.36), "o", p(DRAG)), (f(0.54), "s", p(HOLD, mshake=(sh * 1.4,))),
            (f(0.76), "i", p(w(BACK, mpos=(0.10, 1.65, 1.85)))), (n, "s", ready)]


# ------------------------------------------------------------------ FUITE : demi-tour, il tire vers le ciel, puis part en vrille
DIP = dict(mpos=(0, 0.20, 0.62), mrot=(14, 0, 0), mhead=(-10, 0, 0), wing=(118, 6, 0, 30, 0), rate=(3.0,), legs=(-10,))
BOLT = dict(mpos=(0.85, 1.45, 1.90), mrot=(-6, 24, 105), mhead=(-14, 0, 20), mtail=(16, 0, 0), wing=(66, 56, 12, 24, 6), rate=(5.0,), legs=(34,), mshake=(0.5,))
YANK = w(BOLT, mpos=(1.35, 2.35, 2.45), mrot=(-22, 14, 132), mhead=(-10, 0, 30), mtail=(-20, 0, 0), wing=(74, 58, 0, 32, 0), legs=(46,), mshake=(0.9,))
CLIMB = w(YANK, mpos=(1.55, 2.60, 2.80), mrot=(-30, -12, 140), mhead=(-4, 0, 36), wing=(72, 60, -10, 34, 0))
CLIMB2 = w(CLIMB, mpos=(1.45, 2.65, 2.60), mrot=(-26, 14, 128), wing=(74, 60, 12, 34, 0))
SPIN = dict(mpos=(1.15, 1.70, 1.45), mrot=(24, 62, 70), mhead=(-18, -20, 20), mtail=(30, 12, 0), wing=(104, 26, 34, 20, 10), rate=(4.0,), legs=(-20,), mshake=(1.0,))
FALL = dict(mpos=(0.55, 0.85, 0.45), mrot=(10, -30, 6), mhead=(-14, 20, 10), mtail=(18, -8, 0), wing=(96, 34, -30, 24, 0), rate=(4.4,), legs=(-34,), mshake=(0.8,))
FLEE = [(0, "s", {}), (9, "s", DIP), (16, "i", BOLT), (21, "o", YANK), (28, "s", CLIMB), (36, "s", CLIMB2), (43, "s", w(CLIMB, mpos=(1.60, 2.45, 2.55), mrot=(-14, -10, 124))),
        (52, "i", SPIN), (60, "o", FALL), (70, "s", dict(mpos=(0.15, 0.75, 1.40), mrot=(-22, 8, -20), mhead=(20, 0, 14), wing=(74, 50, 6, 36, -26), rate=(4.4,), legs=(-40,), mshake=(0.4,))), (84, "s", READY)]

# ------------------------------------------------------------------ LUTTE : il se secoue, attaque le crochet à coups de bec, puis repart en arrière
S = dict(rate=(4.0,), mshake=(0.6,))
PECK = dict(mpos=(0, 0.55, 1.05), mrot=(-20, 0, -18), mhead=(52, 0, 4), mtail=(12, 0, 0), wing=(80, 40, 0, 36, -24), legs=(-72,), rate=(3.4,), mshake=(0.3,))
STRUGGLE = [(0, "s", {}),
            (7, "s", dict(S, mpos=(-0.45, 0.60, 1.30), mrot=(-10, -32, -42), mhead=(10, 24, -12), wing=(78, 40, 26, 30, -20))),
            (13, "s", dict(S, mpos=(0.50, 0.60, 1.20), mrot=(-10, 34, 4), mhead=(8, -26, 30), wing=(78, 40, -26, 30, -20))),
            (19, "s", dict(S, mpos=(-0.35, 0.65, 1.30), mrot=(-8, -28, -38), mhead=(12, 20, -8), wing=(78, 40, 22, 30, -20))),
            (28, "i", PECK), (32, "o", w(PECK, mhead=(14, 0, 8), mrot=(-26, 0, -18))), (36, "i", w(PECK, mhead=(56, 0, 2))),
            (46, "s", dict(mpos=(0, 0.95, 2.45), mrot=(-34, 0, -20), mhead=(22, 0, 12), mtail=(20, 0, 0), wing=(112, 22, 0, 40, -10), rate=(3.4,), legs=(-30,), mshake=(0.5,))),
            (52, "i", dict(mpos=(0, 1.65, 1.35), mrot=(-22, 0, -24), mhead=(20, 0, 16), mtail=(-26, 0, 0), wing=(44, 30, 0, 30, -34), rate=(4.2,), legs=(-54,), mshake=(1,))),
            (61, "s", dict(mpos=(0, 0.75, 1.10), mrot=(-14, -4, -22), wing=(80, 42, 0, 32, -22), rate=(3.6,), mshake=(0.4,))), (72, "s", {})]

# ------------------------------------------------------------------ TRACTION PUISSANTE : arraché du ciel, ailes rejetées en arrière, il freine des serres
FLUNG = dict(mpos=(0, -1.75, 0.85), mrot=(28, 8, -14), mhead=(-14, 6, 8), mtail=(36, 0, 0), wing=(128, 8, 0, -22, 26), rate=(3.0,), legs=(30,), mshake=(0.8,))
SKID = dict(mpos=(0, -1.85, 0.34), mrot=(-18, -5, -22), mhead=(14, -6, 14), mtail=(-24, 0, 0), wing=(94, 34, 0, 30, -24), rate=(5.0,), legs=(-46,), mshake=(1.2,))
POWER = [(0, "s", {}), (12, "s", w(BACK, rate=(4.2,), mshake=(0.6,))), (17, "s", w(BACK, mpos=(0.10, 1.60, 1.85), rate=(4.6,), mshake=(0.9,))), (23, "i", FLUNG), (31, "s", SKID),
         (48, "s", w(SKID, mpos=(0, -2.05, 0.30), mshake=(1.5,))), (62, "s", dict(mpos=(0, -0.70, 0.95), mrot=(-20, 5, -20), wing=(76, 46, 0, 34, -26), rate=(3.8,), legs=(-40,))), (78, "s", READY)]

# ------------------------------------------------------------------ ÉPUISEMENT : vol bas et lourd, il touche terre, repart, retombe
TIRED = dict(mpos=(0, -0.20, 0.34), mrot=(4, 5, -20), mhead=(24, 8, 8), mtail=(-22, 0, 0), wing=(48, 26, 0, 16, -10), rate=(1.7,), legs=(-14,), mshake=(0.1,))
EXHAUSTED = [(0, "s", TIRED), (16, "s", w(TIRED, mpos=(0, -0.10, 0.62), mrot=(-6, -4, -20), mhead=(12, 6, 10), wing=(62, 34, 0, 22, -14))),
             (30, "s", w(TIRED, mpos=(0, -0.75, 0.30), mrot=(12, 6, -18), mhead=(8, -10, 8), wing=(60, 22, 8, 10, 4), legs=(-30,))),
             (45, "s", w(TIRED, mpos=(0, -0.55, 0.02), mrot=(10, -6, -20), mhead=(34, -12, 8), wing=(26, 10, -6, 8, 0), legs=(-6,), rate=(1.2,))),  # à terre
             (58, "s", w(TIRED, mpos=(0.02, 0.25, 0.80), mrot=(-14, 4, -22), mhead=(16, 4, 14), wing=(70, 42, 0, 28, -20), rate=(2.8,), legs=(-30,), mshake=(0.5,))),  # dernier sursaut
             (72, "s", w(TIRED, mpos=(0, -0.60, 0.18), mrot=(12, 8, -18), mhead=(32, 10, 6), wing=(42, 18, 8, 10, 0))), (90, "s", TIRED)]

KEYS = {"Launch": LAUNCH, "Pull_1": pull(1), "Pull_2": pull(2), "Pull_3": pull(3), "Flee": FLEE, "Struggle": STRUGGLE, "Power": POWER, "Exhausted": EXHAUSTED}
ACTION = {n: CLIPS[n][2] + "_Flyer" for n in KEYS}


# =================================================================== EFFETS
def swap(name, drop=(), add=()):
    """Effets du clip d'origine sans ceux des pattes, plus ceux du vol. PAWS et MFEET = sol sous le monstre."""
    kept = [e for e in BASE_FX[name] if e[3] not in ("PAWS", "MFEET") and (e[0], e[1]) not in drop]
    return sorted([*kept, *add], key=lambda e: e[1])


def pull_fx(level):
    n, k = CLIPS[f"Pull_{level}"][0]["length"], {1: 0.35, 2: 0.6, 3: 0.9}[level]
    return swap(f"Pull_{level}", add=[("feathers", round(n * 0.36), None, "MBODY", k)])


FX = {
    "Launch": swap("Launch", add=[("dust", 27, None, "PAWS", 1.0), ("feathers", 28, None, "MBODY", 1.1)]),
    "Pull_1": pull_fx(1), "Pull_2": pull_fx(2), "Pull_3": pull_fx(3),
    "Flee": swap("Flee", drop=(("strokes", 46),), add=[("dust", 13, None, "PAWS", 0.8), ("feathers", 20, None, "MBODY", 1.2), ("strokes", 52, None, "MHEAD", 0.8),
                                                      ("feathers", 53, None, "MBODY", 0.9), ("dust", 60, None, "PAWS", 0.9)]),
    "Struggle": swap("Struggle", drop=(("sparks", 32), ("alert", 43)), add=[("feathers", 12, None, "MBODY", 0.7), ("alert", 42, None, "MHEAD", 0.9), ("feathers", 52, None, "MBODY", 1.0)]),
    "Power": swap("Power", add=[("feathers", 22, None, "MBODY", 1.4), ("dust", 30, None, "PAWS", 1.2), ("skid", 30, 50, "PAWS", 1.1)]),
    "Exhausted": swap("Exhausted", add=[("dust", 44, None, "PAWS", 0.7), ("feathers", 58, None, "MBODY", 0.5)]),
}


# =================================================================== INTERPOLATION
def vec(p):
    return np.array([x for n in NAMES for x in p.get(n, READY[n])], float)


def expand(name):
    """Clé -> tableau (images, paramètres), phase du battement en dernière colonne (nombre entier de battements par clip)."""
    clip, keys = CLIPS[name][0], KEYS[name]
    n, loop = clip["length"], clip["loop"]
    ts, ys = np.array([k[0] for k in keys], float), np.array([vec(k[2]) for k in keys])
    assert ts[-1] == n, name
    m, out = sv.pchip(ts, ys, loop), []
    for f in range(n + 1):
        j = min(int(np.searchsorted(ts, f, side="right")) - 1, len(ts) - 2)
        h = ts[j + 1] - ts[j]
        u = sv.warp(keys[j + 1][1], (f - ts[j]) / h)
        a, b = 2 * u**3 - 3 * u**2 + 1, u**3 - 2 * u**2 + u
        out.append(a * ys[j] + b * h * m[j] + (1 - a) * ys[j + 1] + (u**3 - u**2) * h * m[j + 1])
    X, src = np.array(out), np.array(out)
    phase = np.concatenate([[0], np.cumsum(src[:-1, SLICE["rate"]][:, 0])]) * TEMPO / FPS
    phase *= math.tau * max(1, round(phase[-1])) / phase[-1]

    def late(k):
        i = np.arange(n + 1) - k
        return src[i % n if loop else np.maximum(i, 0)]

    # retard de la queue, des serres et de la tête sur le corps
    r, p = SLICE["mrot"], SLICE["mpos"]
    X[:, SLICE["mtail"]] += np.clip((late(4)[:, r] - src[:, r]) * [0.8, 0.6, 0.4], -30, 30)
    X[:, SLICE["legs"]][:, 0] += np.clip((src[:, p] - late(4)[:, p])[:, 1] * 30, -30, 30)
    X[:, SLICE["mhead"]] += np.clip((late(2)[:, r] - src[:, r]) * [0.4, 0.4, 0.25], -18, 18)
    for f in range(n + 1):
        x = X[f]
        k = x[SLICE["mshake"]][0]
        N = lambda s: sv.smooth_noise(f, n, s)  # noqa: B023, E731
        x[p] += k * 0.035 * np.array([N(13), N(14), N(15) * 0.6])
        x[r] += k * 1.6 * np.array([N(16), N(17), N(18)])
        x[SLICE["mhead"]] += k * 2.4 * np.array([N(19), N(20), N(21)])
    X = np.column_stack([X, phase])
    if loop:
        X[n, :-1] = X[0, :-1]
    return X


def get(x, n):
    v = x[SLICE[n]]
    return float(v[0]) if len(v) == 1 else tuple(float(a) for a in v)


# =================================================================== POSE
def solve(x):
    """Os (position de l'articulation, orientation) et point d'accroche, dans le repère du monstre posé au sol."""
    e, rad = pr.euler, math.radians
    mean, amp, asym, sweep, twist = get(x, "wing")
    sweep += SPREAD * min(1, mean / 60)
    ph = x[-1] - 0.35 * math.sin(x[-1])  # l'aile s'abaisse plus vite qu'elle ne remonte
    beat = amp / 45
    pos = Vector(get(x, "mpos")) - Vector((0, 0, 0.16 * beat * math.cos(ph - 0.5)))  # le corps monte quand l'aile s'abaisse
    pitch, roll, yaw = get(x, "mrot")
    B = e(pitch + 3 * beat * math.sin(ph), roll, yaw + FACING)
    at = lambda p: CENTER + B @ (p - CENTER) + pos  # noqa: E731
    hp, hr, hy = get(x, "mhead")
    tp, tr, ty = get(x, "mtail")
    out = {
        "Torso": (at(PIVOTS["Torso"]), B),
        "Head": (at(PIVOTS["Head"]), B @ e(hp - 3 * beat * math.sin(ph), hr, hy)),
        "Tail": (at(PIVOTS["Tail"]), B @ e(tp + 9 * beat * math.sin(ph - 0.8), tr, ty)),
        "Legs": (at(PIVOTS["Legs"]), B @ e(get(x, "legs") + 6 * beat * math.sin(ph - 1.2), 0, 0)),
    }
    for bone, s in (("WingL", 1), ("WingR", -1)):
        a = max(0, mean + amp * math.cos(ph) + s * asym)
        lag = twist + 14 * beat * math.sin(ph)  # le bord de fuite traîne derrière le battement
        R = e(lag, 0, 0) @ Matrix.Rotation(-s * rad(sweep), 3, "Z") @ Matrix.Rotation(-s * rad(a), 3, "Y")
        out[bone] = (at(PIVOTS[bone]), B @ R)
    return out, at(COLLAR)


def frame(x, base):
    """Image complète : celle du quadrupède (joueur, grappin, caméra) avec le volant et son crochet."""
    f = dict(base)
    f["monster"], local = solve(x)
    hook = sv.MONSTER_AT + local
    o, A = f["body"]
    d = (hook - o).normalized()
    H = sv.aim_frame(d).to_quaternion()
    hk, hq, sc = o.lerp(hook - d * 0.12, f["fly"]), A.slerp(H, min(1, f["fly"] * 6)), f["hook"][2]
    f["hook"], f["end"] = (hk, hq, sc), hk + hq @ Vector((0, 0, sv.RING * sc))
    return f


def frames(name, base):
    return [frame(x, b) for x, b in zip(expand(name), base)]
