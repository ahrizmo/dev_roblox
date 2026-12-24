"""Capture des monstres aux formes particulières (insectes, serpents, bipèdes, sphinx) : une chorégraphie propre à chacun.

Le joueur, le grappin et la caméra restent ceux de clips.py : mêmes durées, mêmes instants forts (tirage, accroche à l'image 28
de Launch, déséquilibre à l'image 21 de Flee, choc à l'image 52 de Struggle, arrachement à l'image 23 de Power). Seuls changent
le monstre, le crochet et les effets.

Repère du monstre : posé au sol, face à -Y. Rotations (tangage, roulis, lacet) en degrés, relatives à l'os parent ;
tangage > 0 = penché en avant, lacet > 0 = vers sa gauche. Paramètre absent d'une clé = valeur de la pose d'attente.
  pos : déplacement ; en contact avec le sol, pos.z est la hauteur du saut (0 = posé), quelle que soit l'inclinaison
  ppos, pyaw : place des pattes au sol (suivent le corps si absents) ; pawL / pawR : patte avant (avance, lever)
  run : course ; loose : pattes libres (sur le dos) ; down : insecte couché sur sa carapace ; osc : balancement permanent
"""

import json
import math
import os
import struct

import numpy as np
import player_rig as pr
import solver as sv
from build_camera import camera
from clips import CLIPS, FPS
from clips import FX as BASE_FX
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
BURIED = -0.8  # crochet sous terre : le câble disparaît dans le sable au-dessus de lui
STRETCH = 0.25  # étirement caché toléré à la hanche
BASE = {"pos": (0, 0, 0), "rot": (0, 0, 0), "rate": (0.9,), "osc": (1,), "shake": (0.15,), "run": (0,), "loose": (0,), "down": (0,),
        "ppos": (0, 0), "pyaw": (0,), "pawL": (0, 0), "pawR": (0, 0)}


def w(base, **k):
    return {**base, **k}


def sym(name, pitch=0, up=0, fwd=0):
    """Paire gauche / droite : up lève le bout, fwd l'amène vers l'avant."""
    return {name + "L": (pitch, -up, -fwd), name + "R": (pitch, up, fwd)}


def blend(v):
    return Vector((-v[0], v[2], v[1]))


def read_points(path, scale):
    """Sommets de chaque groupe (repère Blender, studs), lus directement dans le .glb du jeu."""
    b = open(path, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    g, data = json.loads(b[20 : 20 + n]), b[28 + n :]
    out = {}
    for node in g["nodes"]:
        if "mesh" in node:
            for p in g["meshes"][node["mesh"]]["primitives"]:
                a = g["accessors"][p["attributes"]["POSITION"]]
                v = g["bufferViews"][a["bufferView"]]
                q = np.frombuffer(data, "<f4", a["count"] * 3, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, 3) + np.array(node.get("translation", [0, 0, 0]))
                out.setdefault(node["name"].split("_")[1], []).append(np.stack([q[:, 0], -q[:, 2], q[:, 1]], 1) * scale)
    return {k: np.concatenate(v) for k, v in out.items()}


def hull(points):
    """Points les plus saillants (240 directions) : suffisants pour savoir ce qui touche le sol."""
    k = np.arange(240) + 0.5
    phi, th = np.arccos(1 - 2 * k / 240), math.pi * (1 + 5**0.5) * k
    D = np.stack([np.cos(th) * np.sin(phi), np.sin(th) * np.sin(phi), np.cos(phi)], 1)
    return points[np.unique((points @ D.T).argmax(0))]


class Creature:
    def __init__(self, id_, folder, tree, collar, face, ready, keys, fx, *, contact=(), legs=(), ground=(), around=(), chains=None, osc=None, drag=None,
                 extra=None, more=None, hinge=(0, 0, 0), distance=11.0, back=0.0, spin=None, feet=None, cam=None):
        self.id, self.tree = id_, tree  # os -> parent ; le premier est la racine
        self.root, self.legs = next(iter(tree)), list(legs)
        self.ground, self.around = list(ground), list(around)
        self.chains, self.osc, self.drag = chains or {}, osc or {}, drag or {}
        self.cam = cam  # caméra propre au monstre (Secret) : {clip: clés}, ou fonction (durée, force) pour Pull_1 à 3
        self.extra, self.hinge, self.back, self.spin = extra, Vector(hinge), back, spin or {}
        self.mesh = os.path.join(ROOT, "assets", "monsters", folder, "mesh")
        self.info = json.load(open(os.path.join(self.mesh, id_ + "_mesh.json"), encoding="utf8"))
        groups = {m["group"]: m for m in self.info["meshes"]}
        self.detached = [b for b in groups if b not in tree and b not in self.legs + self.ground + self.around]
        self.bones = [*tree, *self.legs, *self.ground, *self.around, *self.detached]
        assert set(self.bones) == set(groups), (id_, set(groups) ^ set(self.bones))
        self.pivots = {b: blend(groups[b]["pivot"]) for b in self.bones}
        points = read_points(os.path.join(self.mesh, id_ + ".glb"), self.info["scale"])
        self.hulls = {b: hull(points[b]) - np.array(self.pivots[b]) for b in self.bones}
        self.solid = list(contact) or [b for b in tree]
        self.contact = bool(contact)
        self.foot = {}
        for leg in self.legs:
            q = points[leg]
            low = q[q[:, 2] < q[:, 2].min() + 0.35]
            self.foot[leg] = Vector((*low[:, :2].mean(0), 0.0))
        self.collar_bone, self.collar, self.face = collar[0], Vector(collar[1]), Vector(face)
        self.at = Vector((0.5, distance, 0.0))
        self.feet = [Vector(p) for p in feet] if feet else [self.foot[g] for g in self.legs]
        joints = {b: (0, 0, 0) for b in tree if b != self.root and not any(b in c for c in self.chains.values())}
        self.ready = {**BASE, **joints, **{c: (0, 0) for c in self.chains}, **(more or {}), **ready}
        self.names = list(self.ready)
        self.slice, o = {}, 0
        for n in self.names:
            self.slice[n] = slice(o, o + len(self.ready[n]))
            o += len(self.ready[n])
        self.keys, self.fx = keys(self) if callable(keys) else keys, fx

    def vec(self, p):
        assert set(p) <= set(self.names), (self.id, set(p) - set(self.names))
        q = {**self.ready, **p}
        if "ppos" not in p:
            q["ppos"] = q["pos"][:2]
        if "pyaw" not in p:
            q["pyaw"] = (q["rot"][2],)
        return np.array([x for n in self.names for x in q[n]], float)

    def get(self, x, n):
        v = x[self.slice[n]]
        return float(v[0]) if len(v) == 1 else tuple(float(a) for a in v)


# =================================================================== INTERPOLATION
def expand(mon, name):
    """Images x paramètres ; phase du balancement en dernière colonne (nombre entier de tours par clip)."""
    clip, keys, S = CLIPS[name][0], mon.keys[name], mon.slice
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
    phase = np.concatenate([[0], np.cumsum(src[:-1, S["rate"]][:, 0])]) / FPS
    phase *= math.tau * max(1, round(phase[-1])) / phase[-1]

    def late(a, k):
        i = np.arange(n + 1) - k
        return a[i % n if loop else np.maximum(i, 0)]

    rot, pos = src[:, S["rot"]], src[:, S["pos"]]
    jerk = np.clip(late(rot, 3) - rot, -30, 30)
    rise = np.clip((pos[:, 2:] - late(pos[:, 2:], 3)) * 14, -26, 26)  # il monte : ce qui pend reste en bas
    for bone, (gain, lift) in mon.drag.items():
        X[:, S[bone]] += jerk * [gain, gain, gain * 0.6]
        X[:, S[bone]][:, :1] += rise * lift
    for f in range(n + 1):
        x = X[f]
        N = lambda s: sv.smooth_noise(f, n, s)  # noqa: B023, E731
        k = x[S["shake"]][0]
        x[S["pos"]][:2] += k * 0.035 * np.array([N(13), N(14)])
        x[S["rot"]] += k * 1.4 * np.array([N(16), N(17), N(18)])
        for i, bone in enumerate(b for b in mon.tree if b in S):
            x[S[bone]] += k * 1.8 * np.array([N(19 + 3 * i), N(20 + 3 * i), N(21 + 3 * i)])
    X = np.column_stack([X, phase, np.arange(n + 1)])
    if loop:
        X[n, :-2] = X[0, :-2]
    return X


# =================================================================== POSE
def lowest(mon, out, bones):
    return min(float((mon.hulls[b] @ np.array(out[b][1])[2]).min()) + out[b][0].z for b in bones)


def leg_pose(mon, x, leg, i, hip, body):
    """Patte rigide : elle vise son appui en gardant sa longueur (elle s'écarte quand le corps descend)."""
    P, F = mon.pivots[leg], mon.foot[leg]
    rest = F - P
    side, front = (1 if F.x > 0 else -1), i < 2
    G = Matrix.Rotation(math.radians(mon.get(x, "pyaw")), 3, "Z")
    fwd, lift = mon.get(x, "paw" + ("L" if side > 0 else "R")) if front else (0, 0)
    run, ph = mon.get(x, "run"), math.tau * 4.2 * x[-1] / FPS + (math.pi if (i // 2 + (side > 0)) % 2 else 0)
    fwd += run * 0.5 * math.cos(ph)
    lift += run * 0.5 * max(0, -math.sin(ph))
    foot = Vector((*mon.get(x, "ppos"), 0)) + G @ Vector((F.x, F.y - fwd, 0)) + Vector((0, 0, max(0, lift)))
    d = foot - hip
    flat, L = Vector((d.x, d.y, 0)), rest.length
    if d.length < L and abs(d.z) < L and flat.length > 1e-3:
        flat = flat + (G @ Vector((rest.x, rest.y, 0))) * 0.6  # toujours un peu vers l'extérieur : jamais de volte-face
        d = flat.normalized() * math.sqrt(L * L - d.z * d.z) + Vector((0, 0, d.z))
    reach = min(d.length, L + STRETCH)
    d.normalize()
    q = (G @ rest).rotation_difference(d).to_matrix() @ G
    o = hip + d * (reach - L)
    loose = mon.get(x, "loose")
    if loose > 0.001:  # sur le dos : les pattes battent l'air
        a = 24 * math.sin(math.tau * 3 * x[-1] / 30 + i * 2.1)
        free = body @ pr.euler(a, -side * (12 + 0.5 * a), 0)
        q = q.to_quaternion().slerp(free.to_quaternion(), loose).to_matrix()
        o = o.lerp(hip, loose)
    sink = -float((mon.hulls[leg] @ np.array(q)[2]).min()) - o.z - 0.04
    if sink > 0:
        o = o + Vector((0, 0, sink))
    return o, q


def solve(mon, x):
    """Os (position de l'articulation, orientation) et point d'accroche, dans le repère du monstre posé au sol."""
    e, P, ph, get = pr.euler, mon.pivots, x[-2], mon.get
    pos, osc = Vector(get(x, "pos")), get(x, "osc")
    B = e(*get(x, "rot"))
    out = {mon.root: (mon.hinge + B @ (P[mon.root] - mon.hinge) + Vector((pos.x, pos.y, 0)), B)}
    chained = {b: (c, len(bones)) for c, bones in mon.chains.items() for b in bones}
    for i, (bone, parent) in enumerate(mon.tree.items()):
        if parent is None:
            continue
        o, R = out[parent]
        name, n = chained.get(bone, (bone, 1))
        a = np.array(get(x, name)) / n
        if n > 1:
            a = np.array([a[0], 0, a[1]])  # queue : (tangage, lacet) partagés entre les segments
        if bone in mon.osc:
            p, r, y, turns, late = mon.osc[bone]
            a = a + osc * np.array([p, r, y]) * math.sin(turns * ph - late)
        at = P[bone] + (Vector(get(x, bone + "At")) if bone + "At" in mon.slice else Vector())
        out[bone] = (o + R @ (at - P[parent]), R @ e(*a))
    low = lowest(mon, out, mon.solid)
    rest = pos.z - low
    up = rest if mon.contact else (1 - get(x, "down")) * (pos.z + max(0, -low - pos.z)) + get(x, "down") * rest
    out = {b: (o + Vector((0, 0, up)), R) for b, (o, R) in out.items()}
    root_o, root_R = out[mon.root]
    for i, leg in enumerate(mon.legs):
        out[leg] = leg_pose(mon, x, leg, i, root_o + root_R @ (P[leg] - P[mon.root]), root_R)
    for b in mon.ground:
        out[b] = (P[b] + Vector((pos.x, pos.y, 0)), e(0, 0, get(x, "rot")[2]))
    for b in mon.around:
        out[b] = (P[b] + Vector((pos.x, pos.y, pos.z)), e(0, 0, 0))
    if mon.extra:
        mon.extra(mon, x, out, ph)
    o, R = out[mon.collar_bone]
    hook = o + R @ (mon.collar - P[mon.collar_bone])
    hook.z = max(hook.z, BURIED)
    return out, hook


CAM = {"eye": slice(0, 3), "look": slice(3, 6), "fov": slice(6, 7), "roll": slice(7, 8), "cshake": slice(8, 9)}


def own_camera(mon, name):
    """Caméra d'un Secret image par image : œil, point visé (scène), champ, roulis et secousse."""
    clip, keys = CLIPS[name][0], mon.cam[name]
    n = clip["length"]
    if callable(keys):
        keys = keys(n, int(name[-1]) * 0.4)
    ts, ys = np.array([k[0] for k in keys], float), np.array([[v for c in CAM for v in k[2][c]] for k in keys], float)
    assert ts[-1] == n, (mon.id, name)
    m, out = sv.pchip(ts, ys, clip["loop"]), []
    for f in range(n + 1):
        j = min(int(np.searchsorted(ts, f, side="right")) - 1, len(ts) - 2)
        h = ts[j + 1] - ts[j]
        u = sv.warp(keys[j + 1][1], (f - ts[j]) / h)
        a, b = 2 * u**3 - 3 * u**2 + 1, u**3 - 2 * u**2 + u
        c = a * ys[j] + b * h * m[j] + (1 - a) * ys[j + 1] + (u**3 - u**2) * h * m[j + 1]
        N = lambda s: sv.smooth_noise(f, n, s)  # noqa: B023, E731
        c[CAM["eye"]] += c[8] * 0.07 * np.array([N(22), 0, N(23)])
        c[CAM["look"]] += c[8] * 0.22 * np.array([N(24), 0, N(25)])
        eye = Vector(c[CAM["eye"]])
        R = (Vector(c[CAM["look"]]) - eye).to_track_quat("-Z", "Y").to_matrix() @ Matrix.Rotation(math.radians(c[7]), 3, "Z")
        out.append((eye, R, float(c[6])))
    return out


def frame(mon, x, base):
    """Image complète : joueur, grappin et caméra du clip d'origine ; monstre et crochet de la créature."""
    f = dict(base)
    f["monster"], local = solve(mon, x)
    hook, (o, A) = mon.at + local, f["body"]
    d = (hook - o).normalized()
    hk = o.lerp(hook - d * 0.12, f["fly"])
    hq = A.slerp(sv.aim_frame(d).to_quaternion(), min(1, f["fly"] * 6))
    sc = f["hook"][2]
    f["hook"], f["end"] = (hk, hq, sc), hk + hq @ Vector((0, 0, sv.RING * sc))
    eye, R = camera(base)
    f["camera"] = (eye + R @ Vector((0, 0, mon.back)), R)  # recul pour les plus grands
    return f


def frames(mon, name, base):
    out = [frame(mon, x, b) for x, b in zip(expand(mon, name), base)]
    if mon.cam:
        for f, (eye, R, fov) in zip(out, own_camera(mon, name)):
            f["camera"], f["fov"] = (eye, R), fov
    return out


def action(mon, name):
    return f"{CLIPS[name][2]}_{mon.id}"


# =================================================================== CLIPS COMMUNS
def pulls(mon, back, drag, hold):
    """Résistance : il recule, le joueur le ramène, il se bloque. Trois intensités."""
    full, out = mon.ready, {}
    for level, k, rate, sh in ((1, 0.55, 0.8, 0.2), (2, 0.85, 1.3, 0.5), (3, 1.15, 1.9, 0.9)):
        n = CLIPS[f"Pull_{level}"][0]["length"]
        mix = lambda pose, **x: {**{p: tuple(r + k * (v - r) for r, v in zip(full[p], val)) for p, val in pose.items()}, "rate": (rate,), "shake": (sh,), **x}  # noqa: B023, E731
        f = lambda t: round(n * t)  # noqa: B023, E731
        rest = dict(rate=(rate,))
        out[f"Pull_{level}"] = [(0, "s", rest), (f(0.17), "s", mix(back)), (f(0.36), "o", mix(drag)), (f(0.56), "s", mix(hold)), (f(0.78), "s", mix(back)), (n, "s", rest)]
    return out


def launch(calm, hit, snag, **alert):
    return [(0, "s", calm), (17, "s", w(calm, **alert)), (25, "l", w(calm, **alert)), (28, "o", hit), (37, "s", snag), (52, "s", {})]


def exhausted(tired, breath, tug, slump, start, slump2):
    return [(0, "s", tired), (16, "s", w(tired, **breath)), (30, "s", w(tired, **tug)), (45, "s", w(tired, **slump)), (58, "s", w(tired, **{"shake": (0.6,), **start})), (72, "s", w(tired, **slump2)), (90, "s", tired)]


def effects(**change):
    """Effets de clips.py, avec pour chaque clip : (à retirer : {(effet, ancre)}, à ajouter)."""
    out = {}
    for name, base in BASE_FX.items():
        drop, add = change.get(name, ((), ()))
        out[name] = sorted([*(e for e in base if (e[0], e[3]) not in drop), *add], key=lambda e: e[1])
    return out


def clips(mon, *, calm, hit, snag, alert, back, drag, hold, flee, struggle, power, tired, rest):
    return {"Launch": launch(calm, hit, snag, **alert), **pulls(mon, back, drag, hold), "Flee": flee, "Struggle": struggle, "Power": power, "Exhausted": exhausted(tired, *rest)}


CREATURES = {}


def add(*a, **k):
    c = Creature(*a, **k)
    CREATURES[c.id] = c


import creature_poses  # noqa: E402, F401  (remplit CREATURES)
import void_poses  # noqa: E402, F401  (Dimension mystérieuse)
import upper_poses  # noqa: E402, F401  (Volcan et Îles célestes)

import ice_poses  # noqa: E402, F401  (Montagnes glacées)
import paradox_poses  # noqa: E402, F401  (Secret de la Dimension mystérieuse)
