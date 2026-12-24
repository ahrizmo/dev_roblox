"""Capture des monstres Secret (Primordial-Wyrm, Pyramid-Wyrm) : chorégraphie, caméra et effets propres à chacun.

Le joueur garde ses 8 animations (clips.py) : mêmes durées, mêmes instants forts (tirage, déséquilibre à l'image 21 de Flee,
choc à l'image 52 de Struggle, arrachement à l'image 23 de Power). Le monstre reste à sa taille réelle, à 22 ou 27 studs, et la
caméra se place bas derrière le joueur pour le montrer minuscule devant lui.

Repère du monstre : posé au sol, face à -Y. (tangage, roulis, lacet), tangage > 0 = penché en avant. Unités : studs et degrés.
wing : (levée, amplitude du battement, écart gauche/droite, avancée) ; tail : (tangage, lacet, ondulation) répartis sur la chaîne ;
squat : corps descendu entre les pattes ; cap : chute de la pointe de pyramide. eye / look : caméra et point visé (scène).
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

BURIED = -0.8  # monstre sous terre : le câble disparaît dans le sable au-dessus de lui

READY = {
    "pos": (0, 0, 0), "rot": (0, 0, 0), "chest": (0,), "squat": (0,), "head": (0, 0, 0), "wing": (0, 0, 0, 0), "rate": (0.8,),
    "legs": (0,), "tail": (0, 0, 6), "cap": (0,), "shake": (0.15,),
    "eye": (4.4, -9.6, 3.3), "look": (0.6, 28, 9.5), "fov": (62,), "roll": (0,), "cshake": (0,),
}
NAMES = list(READY)
SLICE, _o = {}, 0
for _n in NAMES:
    SLICE[_n] = slice(_o, _o + len(READY[_n]))
    _o += len(READY[_n])


def w(base, **k):
    return {**base, **k}


def blend(v):
    return Vector((-v[0], v[2], v[1]))


class Monster:
    def __init__(self, id_, folder, bones, chain, hinge, collar, face, feet, ready, keys, fx, spin, distance):
        self.id, self.bones, self.chain, self.hinge = id_, bones, chain, Vector(hinge)
        self.mesh = os.path.join(ROOT, "assets", "monsters", folder, "mesh")
        self.info = json.load(open(os.path.join(self.mesh, id_ + "_mesh.json"), encoding="utf8"))
        box = {m["name"].split("_", 1)[1]: m for m in self.info["meshes"]}
        self.pivots = {b: blend(box[b]["pivot"]) for b in bones}
        self.collar_bone, self.collar = collar[0], Vector(collar[1])
        self.face, self.feet, self.spin = Vector(face), [Vector(p) for p in feet], spin
        self.at = Vector((0.5, distance, 0.0))
        self.ready, self.keys, self.fx = {**READY, **ready}, keys, fx

    def vec(self, p):
        return np.array([x for n in NAMES for x in p.get(n, self.ready[n])], float)


# =================================================================== PRIMORDIAL-WYRM : dragon des racines
D_READY = dict(pos=(0, 0.8, 0), rot=(-5, 0, 0), head=(9, 0, 0), wing=(6, 9, 0, 6), rate=(1.0,), tail=(0, 0, 7))
D_REAR = dict(pos=(0, 1.0, 0.2), rot=(-33, 0, 0), chest=(-4,), head=(-12, 0, 0), wing=(20, 8, 0, 22), rate=(1.6,), tail=(10, 0, 8), shake=(0.8,),
              eye=(4.8, -10.6, 2.6), look=(0.6, 26, 14.5), fov=(57,), cshake=(0.6,))
D_ROAR = w(D_REAR, rot=(-27, 0, 0), head=(16, 0, 0), wing=(14, 14, 0, 30), rate=(3.0,), shake=(1.6,), cshake=(1.4,))
D_SLAM = dict(pos=(0, -1.6, 0), rot=(3, 0, 0), squat=(3.0,), chest=(6,), head=(16, 0, 0), wing=(-20, 6, 0, -8), tail=(-14, 0, 8), shake=(1.2,),
              eye=(4.4, -9.4, 3.0), look=(0.6, 27, 8.6), fov=(60,), cshake=(1.6,))
D_CALM = dict(pos=(0, 1.2, 0), rot=(0, 0, 0), head=(-4, 0, 0), wing=(0, 3, 0, 0), eye=(5.6, -11.5, 4.2), look=(0.6, 28, 11), fov=(58,))
D_LAUNCH = [(0, "s", D_CALM), (18, "s", w(D_CALM, head=(10, 0, 0))), (25, "l", w(D_CALM, head=(12, 0, 0))),
            (28, "o", dict(pos=(0, 1.6, 0), rot=(-9, 3, 0), head=(-26, 8, 6), wing=(26, 6, 0, 10), shake=(1.0,), cshake=(1,))),
            (36, "s", D_REAR), (44, "s", D_ROAR), (49, "i", D_SLAM), (52, "o", w(D_SLAM, squat=(1.4,), rot=(-1, 0, 0), chest=(2,), cshake=(0.7,)))]

D_BACK = dict(pos=(0, 2.6, 0), rot=(-11, 0, 5), chest=(-4,), head=(26, 0, -9), wing=(20, 14, 0, 16), tail=(-8, 14, 8), look=(0.6, 28, 10.4))
D_DRAG = dict(pos=(0, -1.6, 0), rot=(1, 0, -4), chest=(6,), squat=(1.3,), head=(-15, 0, 8), wing=(-12, 12, 0, -4), tail=(12, -14, 8), cshake=(0.35,), eye=(4.2, -9.2, 3.1))
D_HOLD = dict(pos=(0, 0.2, 0), rot=(-6, 0, -2), head=(16, 0, 4), wing=(10, 16, 0, 10), tail=(2, -6, 8))

# Fuite : il s'arrache du sol, le câble le ramène, il s'écrase
D_COIL = dict(pos=(0, 1.6, 0), rot=(4, 0, 8), squat=(3.6,), chest=(4,), head=(-10, 0, 10), wing=(34, 0, 0, 16), rate=(1.2,), tail=(-14, 0, 6))
D_LIFT = dict(pos=(2.0, 3.6, 7.0), rot=(-20, 8, 30), head=(-8, 0, 12), wing=(-24, 40, 0, 6), rate=(2.6,), legs=(26,), tail=(-26, 10, 10), shake=(0.8,),
              look=(1.0, 28, 15), eye=(4.6, -10.4, 2.6), fov=(62,), cshake=(1,))
D_SOAR = w(D_LIFT, pos=(4.2, 6.0, 12.0), rot=(-26, 14, 52), head=(-4, 0, 22), wing=(8, 42, 0, 12), legs=(34,), look=(1.8, 28, 19.5), eye=(5.0, -11.6, 2.4), fov=(64,), roll=(3,))
D_SOAR2 = w(D_SOAR, pos=(4.6, 6.6, 12.6), rot=(-22, -10, 58), head=(4, 0, 26), roll=(-2,))
D_FALL = dict(pos=(1.6, 2.0, 6.0), rot=(16, -20, 20), head=(-28, 12, 4), wing=(44, 8, 14, -20), rate=(2.0,), legs=(-20,), tail=(24, -10, 12), shake=(1.4,),
              look=(1.0, 28, 12.5), eye=(4.8, -10.8, 2.8), fov=(62,), cshake=(1,))
D_CRASH = w(D_SLAM, pos=(0.6, -0.6, 0), squat=(5.0,), chest=(9,), rot=(3, 6, 6), head=(20, 8, -4), wing=(-26, 0, 8, -14), cshake=(2.6,), look=(0.7, 27, 7.6))
D_FLEE = [(0, "s", {}), (10, "s", D_COIL), (17, "i", D_LIFT), (22, "o", w(D_LIFT, pos=(3.0, 4.6, 9.0), rot=(-24, 10, 40))), (30, "s", D_SOAR), (40, "s", D_SOAR2), (46, "s", w(D_SOAR2, pos=(4.0, 5.6, 12.0), head=(-20, 0, 20))),
          (54, "i", D_FALL), (59, "i", D_CRASH), (66, "s", w(D_CRASH, cshake=(0.8,), head=(28, 0, 0))), (84, "s", {})]

# Lutte : il balaie de la tête, mord le câble, se cabre et retombe de tout son poids à l'image 52
T = dict(shake=(0.9,), rate=(1.6,), cshake=(0.5,))
D_BITE = dict(pos=(0, 0.2, 0), rot=(-2, 0, 0), squat=(1.8,), chest=(5,), head=(36, 0, 0), wing=(22, 8, 0, 14), tail=(10, 0, 9), eye=(4.0, -9.0, 3.0), look=(0.6, 27, 8.6), fov=(58,))
D_STRUGGLE = [(0, "s", {}), (7, "s", w(T, pos=(-1.2, 1.4, 0), rot=(-7, -7, -10), head=(6, 24, -30), wing=(14, 14, 16, 10), tail=(0, 26, 9), roll=(1.5,))),
              (13, "s", w(T, pos=(1.3, 1.4, 0), rot=(-7, 7, 10), head=(6, -24, 32), wing=(14, 14, -16, 10), tail=(0, -26, 9), roll=(-1.5,))),
              (19, "s", w(T, pos=(-0.9, 1.4, 0), rot=(-6, -5, -8), head=(8, 18, -24), wing=(14, 14, 12, 10), tail=(0, 20, 9), roll=(1,))),
              (27, "i", D_BITE), (32, "o", w(D_BITE, head=(10, 8, 6), rot=(-7, 0, 0))), (36, "i", w(D_BITE, head=(38, -6, -4))),
              (46, "s", D_REAR), (52, "i", D_SLAM), (60, "s", w(D_SLAM, squat=(1.6,), cshake=(0.5,))), (72, "s", {})]

# Traction puissante : le géant est arraché vers l'avant, s'effondre, laboure le sol, puis ne se relève plus
D_TIRED = dict(pos=(0, -2.0, 0), rot=(1, 2, 0), squat=(5.0,), chest=(5,), head=(24, 5, 5), wing=(-30, 3, 0, -14), rate=(0.5,), tail=(-16, 0, 4), shake=(0.08,),
               eye=(4.6, -10.6, 3.5), look=(0.6, 26, 8.4), fov=(60,))
D_POWER = [(0, "s", {}), (12, "s", w(D_BACK, rot=(-19, 0, 6), pos=(0, 3.4, 0), head=(-10, 0, -6), wing=(30, 12, 0, 24), rate=(2.0,), shake=(1,), fov=(56,), eye=(4.0, -8.6, 2.8))),
           (17, "s", w(D_BACK, rot=(-23, 0, 6), pos=(0, 3.8, 0), head=(-16, 0, -8), wing=(34, 10, 0, 28), rate=(2.4,), shake=(1.6,), fov=(54,), eye=(3.8, -8.2, 2.7), cshake=(0.8,))),
           (23, "i", dict(pos=(0, -1.4, 1.6), rot=(12, 7, -4), chest=(5,), head=(-24, 10, 8), wing=(46, 0, 0, -26), tail=(26, 0, 10), shake=(1.2,), fov=(70,), eye=(4.8, -10.8, 2.7), roll=(-3,), cshake=(1.6,))),
           (29, "i", w(D_CRASH, pos=(0, -3.8, 0), rot=(4, 3, -3), roll=(-3,), fov=(66,), eye=(4.6, -10.2, 2.9), look=(0.6, 26, 7.2))),
           (48, "o", w(D_CRASH, pos=(0, -5.2, 0), rot=(3, -4, 4), head=(8, -8, 8), shake=(1.8,), cshake=(1.0,), roll=(-1.5,), fov=(62,), look=(0.6, 25, 7))),
           (62, "s", w(D_TIRED, pos=(0, -3.0, 0), squat=(3.4,), head=(-6, 0, -6), wing=(-6, 10, 0, 0), shake=(0.7,), look=(0.6, 26, 8))), (78, "s", D_TIRED)]
D_EXHAUSTED = [(0, "s", D_TIRED), (16, "s", w(D_TIRED, squat=(4.2,), head=(14, 3, 4), wing=(-24, 4, 0, -12))),
               (30, "s", w(D_TIRED, pos=(0, -2.8, 0), head=(4, -8, 2), tail=(-10, 10, 4))), (45, "s", w(D_TIRED, squat=(5.4,), head=(30, -5, 4))),
               (58, "s", w(D_TIRED, pos=(0, -1.4, 0), squat=(3.0,), rot=(-4, -3, 3), head=(-2, 0, -8), wing=(-4, 12, 0, 2), rate=(1.0,), shake=(0.6,), look=(0.6, 26, 7.6))),
               (72, "s", w(D_TIRED, pos=(0, -2.4, 0), squat=(5.2,), head=(28, 6, 6))), (90, "s", D_TIRED)]

# =================================================================== PYRAMID-WYRM : ver-pyramide sous le sable
P_READY = dict(rot=(-9, 0, 0), head=(5, 0, 0), tail=(0, 0, 9), rate=(1.0,), look=(0.5, 28, 8.0), eye=(4.4, -9.4, 3.1), fov=(56,))
P_UNDER = dict(pos=(0, 0, -21), rot=(-24, 0, 0), head=(-10, 0, 0), look=(0.6, 28, 7), eye=(5.0, -10.6, 3.4), fov=(58,))
P_TOWER = dict(pos=(0, 0.6, 1.0), rot=(-22, 0, 0), head=(-20, 0, 0), tail=(6, 0, 12), cap=(-1.4,), shake=(1.0,), look=(0.5, 27, 11.5), eye=(4.8, -10.2, 2.5), fov=(58,), cshake=(1.0,))
P_BITE = dict(pos=(0, -3.0, 0.6), rot=(10, 0, 0), head=(16, 0, 0), tail=(-4, 0, 9), eye=(4.0, -9.0, 3.0), look=(0.5, 27, 6.8), fov=(54,), cshake=(0.8,))
P_SLAM = dict(pos=(0, -4.0, -0.4), rot=(15, 0, 0), head=(9, 0, 0), tail=(-6, 0, 12), cap=(1.0,), shake=(1.2,), look=(0.5, 26, 6), eye=(4.4, -9.6, 2.9), cshake=(2.4,))
P_LAUNCH = [(0, "s", P_UNDER), (22, "s", P_UNDER), (28, "i", w(P_TOWER, pos=(0, 0.6, 3.0), rot=(-27, 6, 0), cshake=(2.2,))), (37, "s", P_TOWER),
            (44, "s", w(P_TOWER, rot=(-18, 0, 0), head=(4, 0, 0), shake=(1.8,), cshake=(1.6,), pos=(0, -0.6, 1.4))), (52, "s", {})]

P_BACK = dict(pos=(0, 2.0, 0.4), rot=(-20, 0, 7), head=(12, 0, -7), tail=(4, 14, 9), look=(0.5, 28, 9))
P_DRAG = dict(pos=(0, -2.2, 0), rot=(5, 0, -6), head=(-10, 0, 6), tail=(-3, -14, 10), cshake=(0.35,), eye=(4.2, -9.0, 3.0))
P_HOLD = dict(pos=(0, -0.2, 0), rot=(-8, 3, -3), head=(8, 0, 3), tail=(2, -4, 9))

# Fuite : il plonge, le câble s'enfonce dans le sable, puis il en est arraché
P_DEEP = dict(pos=(5.0, 5.0, -19), rot=(26, 0, 24), head=(8, 0, 0), tail=(0, 10, 8), look=(1.6, 28, 5.2), eye=(4.8, -10.2, 3.6), fov=(60,), cshake=(0.9,), shake=(0.6,))
P_BURST = dict(pos=(2.0, 1.0, 3.2), rot=(-26, 12, 10), head=(-18, 8, 0), tail=(10, -10, 14), cap=(-2.4,), shake=(1.4,), look=(0.8, 27, 12.5), eye=(4.9, -10.6, 2.4), fov=(60,), roll=(2,), cshake=(2.2,))
P_FLEE = [(0, "s", {}), (9, "s", w(P_TOWER, pos=(0, 1.0, 2.0), cshake=(0,))), (18, "i", w(P_DEEP, pos=(2.0, 1.5, -11), rot=(40, 0, 10), head=(16, 0, 0))), (26, "s", P_DEEP), (44, "s", w(P_DEEP, pos=(6.4, 6.0, -20), rot=(18, 0, 30))),
          (51, "i", P_BURST), (60, "i", P_SLAM), (67, "s", w(P_SLAM, cshake=(0.6,), pos=(0, -2.6, -0.2))), (84, "s", {})]
P_STRUGGLE = [(0, "s", {}), (7, "s", w(T, pos=(-1.0, 0, 0.3), rot=(-10, -16, -14), head=(2, -14, -12), tail=(0, 22, 10), roll=(1.5,))),
              (13, "s", w(T, pos=(1.1, 0, 0.3), rot=(-10, 17, 14), head=(2, 15, 12), tail=(0, -22, 10), roll=(-1.5,))),
              (19, "s", w(T, pos=(-0.8, 0, 0.3), rot=(-10, -13, -10), head=(3, -10, -8), tail=(0, 16, 10), roll=(1,))),
              (27, "i", P_BITE), (32, "o", w(P_BITE, rot=(-6, 0, 3), head=(-6, 0, 3), pos=(0, -1.2, 0.4))), (36, "i", w(P_BITE, rot=(11, 4, -3))),
              (46, "s", P_TOWER), (52, "i", P_SLAM), (60, "s", w(P_SLAM, cshake=(0.5,), rot=(8, 0, 0), pos=(0, -2.4, -0.2))), (72, "s", {})]
P_TIRED = dict(pos=(0, -3.4, -1.0), rot=(13, 4, 0), head=(9, 2, 4), tail=(0, 0, 4), rate=(0.5,), cap=(1.3,), shake=(0.08,), look=(0.5, 25, 5.2), eye=(4.0, -8.6, 3.1), fov=(54,))
P_POWER = [(0, "s", {}), (12, "s", w(P_BACK, rot=(-28, 0, 8), pos=(0, 2.6, 0), shake=(1,), fov=(52,), eye=(4.0, -8.6, 2.8))),
           (17, "s", w(P_BACK, rot=(-32, 0, 9), pos=(0, 3.0, -0.6), shake=(1.6,), fov=(50,), eye=(3.8, -8.2, 2.7), cshake=(0.8,))),
           (23, "i", dict(pos=(0, -2.0, 3.4), rot=(-6, 9, -4), head=(-20, 8, 0), tail=(12, 0, 14), cap=(-3.0,), shake=(1.2,), fov=(60,), look=(0.5, 26, 10.0), eye=(4.8, -10.8, 2.6), roll=(-3,), cshake=(1.8,))),
           (29, "i", w(P_SLAM, pos=(0, -4.2, -0.4), rot=(15, 4, -3), roll=(-3,), fov=(62,), cshake=(2.6,))),
           (48, "o", w(P_SLAM, pos=(0, -5.2, -0.8), rot=(11, -4, 4), shake=(1.6,), cshake=(1.0,), roll=(-1.5,))),
           (62, "s", w(P_TIRED, rot=(-4, 0, -5), pos=(0, -3.8, -0.2), cap=(0.2,), shake=(0.7,), look=(0.5, 26, 6.6))), (78, "s", P_TIRED)]
P_EXHAUSTED = [(0, "s", P_TIRED), (16, "s", w(P_TIRED, rot=(8, 3, 0), head=(5, 0, 4))), (30, "s", w(P_TIRED, pos=(0, -4.2, -0.9), rot=(6, -4, 3), head=(2, -3, 0))),
               (45, "s", w(P_TIRED, rot=(14, -3, 0), head=(10, 0, 2), pos=(0, -3.4, -1.3))), (58, "s", w(P_TIRED, pos=(0, -2.4, -0.2), rot=(-5, 5, -4), head=(-2, 4, -5), cap=(0.0,), rate=(1.0,), shake=(0.6,), look=(0.5, 26, 6.2))),
               (72, "s", w(P_TIRED, pos=(0, -3.8, -1.1), rot=(14, 3, 2))), (90, "s", P_TIRED)]


# =================================================================== CLIPS ET EFFETS COMMUNS
def pulls(ready, back, drag, hold):
    full = {**READY, **ready}
    out = {}
    for level, k, rate, sh in ((1, 0.55, 0.8, 0.2), (2, 0.85, 1.2, 0.5), (3, 1.2, 1.7, 1.0)):
        n = CLIPS[f"Pull_{level}"][0]["length"]
        mix = lambda pose, **x: {**{p: tuple(r + k * (v - r) for r, v in zip(full[p], val)) for p, val in pose.items()}, "rate": (rate,), "shake": (sh,), **x}  # noqa: B023, E731
        f = lambda t: round(n * t)  # noqa: B023, E731
        rest = dict(rate=(rate,))
        out[f"Pull_{level}"] = [(0, "s", rest), (f(0.17), "s", mix(back)), (f(0.36), "o", mix(drag)), (f(0.56), "s", mix(hold)), (f(0.78), "s", mix(back)), (n, "s", rest)]
    return out


def fx(name, add):
    """Effets du joueur et du câble gardés tels quels ; ceux du monstre sont refaits à sa taille."""
    kept = [e for e in BASE_FX[name] if e[3] not in ("PAWS", "MFEET", "MHEAD", "HOOK")]
    return sorted([*kept, *add], key=lambda e: e[1])


def effects(flee, launch):
    out = {f"Pull_{i}": fx(f"Pull_{i}", [("dust", round(CLIPS[f"Pull_{i}"][0]["length"] * 0.34), None, "PAWS", k)]) for i, k in ((1, 1.6), (2, 2.4), (3, 3.2))}
    out["Pull_3"] = sorted([*out["Pull_3"], ("roar", 6, None, "MHEAD", 0.6)], key=lambda e: e[1])
    out["Launch"] = fx("Launch", [("trail", 18, 28, "HOOK", 1.0), ("impact", 27, None, "HOOK", 2.4), ("flash", 27, None, "SCREEN", 1.0), *launch])
    out["Flee"] = fx("Flee", [("impact", 20, None, "HOOK", 1.6), *flee])
    out["Struggle"] = fx("Struggle", [("roar", 8, None, "MHEAD", 0.6), ("sparks", 27, None, "HOOK", 2.0), ("sparks", 36, None, "HOOK", 2.2), ("roar", 43, None, "MHEAD", 0.9),
                                      ("quake", 52, None, "MFRONT", 1.0), ("dust", 52, None, "PAWS", 3.4)])
    out["Power"] = fx("Power", [("roar", 11, None, "MHEAD", 0.8), ("impact", 22, None, "HOOK", 2.4), ("flash", 22, None, "SCREEN", 1.0), ("quake", 29, None, "MFEET", 1.3),
                                ("skid", 30, 48, "PAWS", 3.0), ("chains", 32, 88, "MBODY", 1.0)])
    out["Exhausted"] = fx("Exhausted", [("chains", 0, 97, "MBODY", 1.0), ("dust", 45, None, "PAWS", 1.6), ("dust", 60, None, "PAWS", 1.8)])
    return out


DRAGON = Monster(
    "PrimordialWyrm", "primordial_wyrm", ["Torso", "Head", "WingL", "WingR", "Legs", "Tail0", "Tail1", "Tail2", "Tail3", "Tail4", "Tail5"],
    ["Tail0", "Tail1", "Tail2", "Tail3", "Tail4", "Tail5"], (0, 4.0, 0), ("Torso", (0, -11.6, 8.6)), (0, -14.5, 18.5), [(-6, -9, 0), (6, -9, 0), (-6, 3, 0), (6, 3, 0)], D_READY,
    {"Launch": D_LAUNCH, **pulls(D_READY, D_BACK, D_DRAG, D_HOLD), "Flee": D_FLEE, "Struggle": D_STRUGGLE, "Power": D_POWER, "Exhausted": D_EXHAUSTED},
    effects([("dust", 15, None, "PAWS", 4.0), ("quake", 15, None, "MFEET", 0.7), ("dust", 28, None, "PAWS", 2.6), ("roar", 30, None, "MHEAD", 0.8), ("quake", 59, None, "MFRONT", 1.3), ("dust", 59, None, "PAWS", 4.0)],
            [("roar", 39, None, "MHEAD", 1.2), ("quake", 49, None, "MFRONT", 1.0), ("dust", 49, None, "PAWS", 3.2)]), {}, 27.0)
PYRAMID = Monster(
    "PyramidWyrm", "pyramid_wyrm", ["Torso", "Head", "Cap", "Seg0", "Seg1", "Seg2", "Tip", "Storm", "Shard", "Sand"],
    ["Seg0", "Seg1", "Seg2", "Tip"], (0, 1.0, 0), ("Head", (0, -9.2, 5.9)), (0, -8.5, 11.5), [(-7, -4, 0), (7, -4, 0), (-6, 7, 0), (6, 7, 0)], P_READY,
    {"Launch": P_LAUNCH, **pulls(P_READY, P_BACK, P_DRAG, P_HOLD), "Flee": P_FLEE, "Struggle": P_STRUGGLE, "Power": P_POWER, "Exhausted": P_EXHAUSTED},
    effects([("quake", 15, None, "MFEET", 0.9), ("skid", 18, 48, "PAWS", 3.2), ("quake", 48, None, "MFEET", 1.3), ("roar", 51, None, "MHEAD", 1.0), ("quake", 60, None, "MFRONT", 1.1)],
            [("quake", 24, None, "MFEET", 1.4), ("dust", 25, None, "PAWS", 4.0), ("roar", 38, None, "MHEAD", 1.2)]), {"Storm": 40, "Shard": -26, "Cap": 55}, 22.0)
MONSTERS = {m.id: m for m in (DRAGON, PYRAMID)}


# =================================================================== INTERPOLATION
def expand(mon, name):
    """Images x paramètres, phase du battement en dernière colonne (nombre entier de tours par clip)."""
    clip, keys = CLIPS[name][0], mon.keys[name]
    n, loop = clip["length"], clip["loop"]
    ts, ys = np.array([k[0] for k in keys], float), np.array([mon.vec(k[2]) for k in keys])
    assert ts[-1] == n, (mon.id, name)
    m, out = sv.pchip(ts, ys, loop), []
    for f in range(n + 1):
        j = min(int(np.searchsorted(ts, f, side="right")) - 1, len(ts) - 2)
        h = ts[j + 1] - ts[j]
        u = sv.warp(keys[j + 1][1], (f - ts[j]) / h)
        a, b = 2 * u**3 - 3 * u**2 + 1, u**3 - 2 * u**2 + u
        out.append(a * ys[j] + b * h * m[j] + (1 - a) * ys[j + 1] + (u**3 - u**2) * h * m[j + 1])
    X, src = np.array(out), np.array(out)
    phase = np.concatenate([[0], np.cumsum(src[:-1, SLICE["rate"]][:, 0])]) / FPS
    phase *= math.tau * max(1, round(phase[-1])) / phase[-1]
    late = src[(np.arange(n + 1) - 3) % n if loop else np.maximum(np.arange(n + 1) - 3, 0)]
    X[:, SLICE["head"]] += np.clip((late[:, SLICE["rot"]] - src[:, SLICE["rot"]]) * [0.35, 0.3, 0.25], -9, 9)
    for f in range(n + 1):
        x = X[f]
        N = lambda s: sv.smooth_noise(f, n, s)  # noqa: B023, E731
        k, c = x[SLICE["shake"]][0], x[SLICE["cshake"]][0]
        x[SLICE["pos"]] += k * 0.12 * np.array([N(13), N(14), 0])
        x[SLICE["rot"]] += k * 0.8 * np.array([N(16), N(17), N(18)])
        x[SLICE["head"]] += k * 1.8 * np.array([N(19), N(20), N(21)])
        x[SLICE["eye"]] += c * 0.07 * np.array([N(22), 0, N(23)])
        x[SLICE["look"]] += c * 0.22 * np.array([N(24), 0, N(25)])
    X = np.column_stack([X, phase])
    if loop:
        X[n, :-1] = X[0, :-1]
    return X


def get(x, n):
    v = x[SLICE[n]]
    return float(v[0]) if len(v) == 1 else tuple(float(a) for a in v)


# =================================================================== POSE
def solve(mon, x):
    """Os (position de l'articulation, orientation) et point d'accroche, dans le repère du monstre posé au sol."""
    e, P, rad, ph = pr.euler, mon.pivots, math.radians, x[-1]
    pos, (pitch, roll, yaw) = Vector(get(x, "pos")), get(x, "rot")
    B = e(pitch, roll, yaw)
    whole = lambda p: mon.hinge + B @ (p - mon.hinge) + pos  # noqa: E731
    C = B @ e(get(x, "chest"), 0, 0)
    base = whole(P["Torso"]) - Vector((0, 0, get(x, "squat")))
    at = lambda p: base + C @ (p - P["Torso"])  # noqa: E731
    out = {"Torso": (at(P["Torso"]), C)}
    H = C @ e(*get(x, "head"))
    out["Head"] = (at(P["Head"]), H)
    if "Legs" in P:
        out["Legs"] = (whole(P["Legs"]), B @ e(get(x, "legs"), 0, 0))
        up, amp, asym, sweep = get(x, "wing")
        for bone, s in (("WingL", 1), ("WingR", -1)):
            a = up + amp * math.cos(ph) + s * asym
            R = Matrix.Rotation(-s * rad(sweep), 3, "Z") @ Matrix.Rotation(-s * rad(a), 3, "Y") @ e(0.35 * amp * math.sin(ph), 0, 0)
            out[bone] = (at(P[bone]), C @ R)
    # Queue : chaque segment part du bout du précédent ; elle garde le cap du corps, pas son tangage
    tp, ty, wave = get(x, "tail")
    n = len(mon.chain)
    prev_o, prev_R, prev_p = *out["Torso"], P["Torso"]
    for i, bone in enumerate(mon.chain):
        o = prev_o + prev_R @ (P[bone] - prev_p)
        t = (i + 1) / n
        R = e(pitch * 0.35 * (1 - t) + tp * t + 0.4 * wave * math.sin(ph - 0.9 * i), 0, yaw + ty * t + wave * t * math.sin(ph - 0.7 * i))
        out[bone] = (o, R)
        prev_o, prev_R, prev_p = o, R, P[bone]
    if "Sand" in P:
        for bone in ("Storm", "Shard"):  # le sable en orbite suit le corps, sans pencher ni s'enterrer tout à fait
            out[bone] = (Vector((pos.x, pos.y, max(pos.z, -9))) + P[bone], e(pitch * 0.3, roll * 0.3, 0))
        out["Cap"] = (out["Head"][0] + H @ (P["Cap"] - P["Head"] - Vector((0, 0, get(x, "cap") - 0.25 * math.sin(ph)))), H)
        out["Sand"] = (Vector((pos.x, pos.y, 0)) + P["Sand"], Matrix.Identity(3))
    o, R = out[mon.collar_bone]
    hook = o + R @ (mon.collar - P[mon.collar_bone])
    hook.z = max(hook.z, BURIED)
    return out, hook


def frame(mon, x, base):
    """Image complète : joueur et grappin du clip d'origine, monstre, crochet et caméra du Secret."""
    f = dict(base)
    f["monster"], local = solve(mon, x)
    hook, (o, A) = mon.at + local, f["body"]
    d = (hook - o).normalized()
    hk = o.lerp(hook - d * 0.12, f["fly"])
    hq = A.slerp(sv.aim_frame(d).to_quaternion(), min(1, f["fly"] * 6))
    sc = f["hook"][2]
    f["hook"], f["end"] = (hk, hq, sc), hk + hq @ Vector((0, 0, sv.RING * sc))
    eye = Vector(get(x, "eye"))
    R = (Vector(get(x, "look")) - eye).to_track_quat("-Z", "Y").to_matrix() @ Matrix.Rotation(math.radians(get(x, "roll")), 3, "Z")
    f["camera"], f["fov"] = (eye, R), get(x, "fov")
    return f


def frames(mon, name, base):
    return [frame(mon, x, b) for x, b in zip(expand(mon, name), base)]


def action(mon, name):
    return f"{CLIPS[name][2]}_{mon.id}"
