"""Des paramètres d'un clip (clips.py) aux matrices des os : interpolation, course, tremblements, IK, prise, câble.

Tout est calculé hors de Blender (aucune physique, aucune contrainte à reproduire dans Roblox), puis écrit en clés FK.
"""

import math

import numpy as np
import player_rig as pr
from clips import FPS, READY
from mathutils import Matrix, Quaternion, Vector

NAMES = list(READY)
SLICE, _o = {}, 0
for _n in NAMES:
    SLICE[_n] = slice(_o, _o + len(READY[_n]))
    _o += len(READY[_n])
FLIP = Matrix.Rotation(math.pi, 3, "Z")
MONSTER_AT = Vector((0.5, 11.0, 0.0))
HOOK_LOCAL = Vector((-0.05, -1.66, 1.62))
GRIP, MOUTH, RING = 1.55, 0.92, 1.5
STRETCH = 0.35  # étirement caché toléré à la hanche du monstre (studs)


def vec(p):
    return np.array([x for n in NAMES for x in p.get(n, READY[n])], float)


# =================================================================== INTERPOLATION
def pchip(ts, ys, loop):
    """Tangentes monotones : pas de dépassement parasite, vitesse conservée au passage des clés."""
    n = len(ts)
    h = np.diff(ts)[:, None]
    d = np.diff(ys, axis=0) / h
    m = np.zeros_like(ys)

    def tangent(d0, d1, h0, h1):
        a, b = 2 * h1 + h0, h1 + 2 * h0
        with np.errstate(divide="ignore", invalid="ignore"):
            v = (a + b) / (a / d0 + b / d1)
        return np.where(d0 * d1 > 0, np.nan_to_num(v), 0)

    for i in range(1, n - 1):
        m[i] = tangent(d[i - 1], d[i], h[i - 1], h[i])
    if loop:
        m[0] = m[-1] = tangent(d[-1], d[0], h[-1], h[0])
    return m


def warp(kind, u):
    if kind == "i":
        return u**1.7
    if kind == "o":
        return 1 - (1 - u) ** 1.8
    return u


def smooth_noise(i, n, seed):
    """Tremblement ~5 à 9 Hz, périodique sur la durée du clip (les boucles se referment)."""
    s = 0.0
    for k, f in enumerate((5.3, 7.1, 8.9)):
        cyc = max(1, round(n / FPS * f))
        s += math.sin(math.tau * cyc * i / n + seed * 2.4 + k * 1.7) / (k + 1.4)
    return s * 0.6


def expand(clip):
    """Clip -> tableau (images, paramètres), course et tremblements compris. Boucle : dernière image = première."""
    n = clip["length"]
    ts = np.array([k[0] for k in clip["keys"]], float)
    ys = np.array([vec(k[2]) for k in clip["keys"]])
    kinds = [k[1] for k in clip["keys"]]
    m = pchip(ts, ys, clip["loop"])
    out = []
    for f in range(n + 1):
        j = min(int(np.searchsorted(ts, f, side="right")) - 1, len(ts) - 2)
        h = ts[j + 1] - ts[j]
        u = (f - ts[j]) / h
        kd = kinds[j + 1]
        if kd == "l":
            out.append(ys[j] + (ys[j + 1] - ys[j]) * u)
            continue
        u = warp(kd, u)
        a, b = 2 * u**3 - 3 * u**2 + 1, u**3 - 2 * u**2 + u
        out.append(a * ys[j] + b * h * m[j] + (1 - a) * ys[j + 1] + (u**3 - u**2) * h * m[j + 1])
    X = np.array(out)
    S = SLICE

    def lag(a, k):
        i = np.arange(n + 1) - k
        i = i % n if clip["loop"] else np.maximum(i, 0)
        return a[i]

    # mouvement secondaire : tête, queue et grappin suivent le corps avec un léger retard
    src = X.copy()
    X[:, S["mtail"]] += np.clip((lag(src[:, S["mrot"]], 4) - src[:, S["mrot"]]) * [0.9, 0.9, 0.45], -34, 34)
    X[:, S["mtail"]][:, 0] += np.clip((src[:, S["mpos"]][:, 2] - lag(src[:, S["mpos"]], 4)[:, 2]) * 40, -20, 20)
    X[:, S["mhead"]] += np.clip((lag(src[:, S["mrot"]], 2) - src[:, S["mrot"]]) * [0.45, 0.4, 0.25], -20, 20)
    X[:, S["head"]] += np.clip((lag(src[:, S["chest"]], 2) - src[:, S["chest"]]) * [0.35, 0.3, 0.2], -16, 16)
    for f in range(n + 1):
        x = X[f]
        run = x[S["run"]][0]
        if run > 0.001:
            ph = math.tau * clip.get("run_hz", 4) * f / FPS
            for leg, o in (("fl", 0.0), ("fr", 0.9), ("bl", math.pi), ("br", math.pi + 0.9)):
                q = x[S[leg]]
                q[0] += run * 0.72 * math.cos(ph + o)
                q[2] += run * 0.62 * max(0, -math.sin(ph + o))
            x[S["mrot"]][0] += run * 9 * math.sin(ph + 0.4)
            x[S["mpos"]][2] += run * 0.14 * math.sin(ph + 1.9)
            x[S["mhead"]][0] -= run * 7 * math.sin(ph + 0.1)
            x[S["mtail"]][0] += run * 14 * math.sin(ph - 0.9)
        k = x[S["shake"]][0]
        N = lambda s: smooth_noise(f, n, s)  # noqa: B023, E731
        x[S["pel"]] += k * 0.022 * np.array([N(1), N(2), N(3) * 0.6])
        x[S["grap"]] += k * 0.040 * np.array([N(4), N(5), N(6)])
        x[S["chest"]] += k * 1.5 * np.array([N(7), N(8), N(9)])
        x[S["head"]] += k * 1.3 * np.array([N(10), N(11), N(12)])
        k = x[S["mshake"]][0]
        x[S["mpos"]] += k * 0.035 * np.array([N(13), N(14), N(15) * 0.6])
        x[S["mrot"]] += k * 1.6 * np.array([N(16), N(17), N(18)])
        x[S["mhead"]] += k * 2.4 * np.array([N(19), N(20), N(21)])
        k = x[S["cshake"]][0]
        x[S["cam"]] += k * 0.05 * np.array([N(22), 0, N(23)])
        x[S["look"]] += k * 0.05 * np.array([N(24), 0, N(25)])
    if clip["loop"]:
        X[n] = X[0]
    return X


def get(x, n):
    v = x[SLICE[n]]
    return float(v[0]) if len(v) == 1 else tuple(float(a) for a in v)


# =================================================================== MONSTRE
def solve_monster(x, pivots):
    """Matrices (repère du rig) de chaque os. Pattes rigides : elles visent leur appui et coulissent le long de l'axe."""
    e = pr.euler
    pos, rot, yaw = Vector(get(x, "mpos")), get(x, "mrot"), get(x, "mrot")[2]
    B = e(rot[0], rot[1], yaw)
    c = Vector((0, 0, 1.7))
    spin = Matrix.Rotation(math.radians(yaw), 3, "Z")
    at = lambda p: c + B @ (p - c) + pos  # noqa: E731
    out = {"Torso": (at(pivots["Torso"]), B)}
    out["Head"] = (at(pivots["Head"]), B @ e(*get(x, "mhead")))
    out["Tail"] = (at(pivots["Tail"]), B @ e(*get(x, "mtail")))
    G = Matrix.Rotation(math.radians(get(x, "pyaw")), 3, "Z")
    g = Vector((*get(x, "ppos"), 0))
    seam = 0.0
    for leg, s, n in (("LegFL", 1, "fl"), ("LegFR", -1, "fr"), ("LegBL", 1, "bl"), ("LegBR", -1, "br")):
        fwd, side, lift = get(x, n)
        p = pivots[leg]
        paw = g + G @ Vector((p.x + side * s, p.y - fwd, 0)) + Vector((0, 0, max(0, lift)))
        hip = at(p)
        d = paw - hip
        tilt = math.acos(max(-1, min(1, -d.normalized().z)))
        paw.z += 0.50 * math.sin(tilt)  # la semelle reste au-dessus du sol quand la patte s'incline
        v = paw - hip
        reach = abs(p.z) + STRETCH
        if v.length > reach:  # trop loin : la patte décolle au lieu de se détacher du corps
            paw = hip + v.normalized() * reach
        d = paw - hip
        d.z = min(d.z, -0.6 * abs(p.z))  # patte levée haut : elle remonte dans le corps au lieu de basculer
        d.normalize()
        R = pr.frame(d, spin @ Vector((0, -1, 0))) @ pr.frame((0, 0, -1), (0, -1, 0)).transposed()
        o = paw - d * p.z
        seam = max(seam, (o - hip).dot(d))  # seul l'étirement se voit : le reste est caché dans le corps
        out[leg] = (o, R)
    t, R = out["Torso"]
    hook = MONSTER_AT + t + R @ (HOOK_LOCAL - pivots["Torso"])
    return out, hook, seam


# =================================================================== JOUEUR ET GRAPPIN
def aim_frame(aim):
    """Repère du grappin : -Z vers la cible, Y vers le haut."""
    z = -aim
    u = Vector((0, 0, 1))
    y = (u - z * u.dot(z)).normalized()
    return Matrix((y.cross(z), y, z)).transposed()


def foot(at, pitch, yaw, pole):
    r = math.radians(abs(pitch))
    up = (0.70 if pitch > 0 else 0.36) * math.sin(r) - 0.263 * (1 - math.cos(r))
    return (FLIP @ Vector((at[0], at[1], at[2] + 0.263 + max(0, up))), pr.euler(pitch, 0, yaw), FLIP @ Vector(pole))


def solve_player(x, hook):
    grap = Vector(get(x, "grap"))
    base = {
        "pelvis": (FLIP @ Vector(get(x, "pel")), pr.euler(*get(x, "prot"))),
        "chest": pr.euler(*get(x, "chest")),
        "head": pr.euler(*get(x, "head")),
        "feet": {
            "Left": foot(get(x, "lf"), *get(x, "lfr"), (-0.35, 1, 0.35)),
            "Right": foot(get(x, "rf"), *get(x, "rfr"), (0.75, 0.85, 0.35)),
        },
    }
    wl, wa = get(x, "lhand"), get(x, "aimw")
    free = Vector(get(x, "lfree"))
    gap = 0
    for _ in range(16):
        aim = (hook - grap).normalized() * wa + Vector(get(x, "aim")).normalized() * (1 - wa)
        aim.normalize()
        A = aim_frame(aim)
        o = grap + aim * GRIP
        hands, targets = {}, {}
        for side, s, z, h, pole in (("Right", -1, 1.95, (-0.35, 0, -1), (1, -0.6, -0.3)), ("Left", 1, 1.42, (0.5, 0, -1), (-1, -0.1, -0.5))):
            h = Vector(h)
            h = (h - aim * h.dot(aim)).normalized()
            R = pr.frame(h, aim) @ pr.frame((0, 0, -1), (0, -1, 0)).transposed()
            t = o - aim * z - R @ Vector((-s, 0, 0)) * 0.42 - h * 0.26
            if side == "Left" and wl < 0.999:
                d = (free - Vector((-0.9, 0, 3.9))).normalized()
                F = pr.frame(d, (0.2, 1, 0.3)) @ pr.frame((0, 0, -1), (0, -1, 0)).transposed()
                k = max(0.0, min(1.0, wl))
                R = F.to_quaternion().slerp(R.to_quaternion(), k).to_matrix()
                t = free.lerp(t, k)
                pole = Vector((-0.25, -0.35, -1)).lerp(Vector(pole), k)  # coude vers le bas quand le bras est libre
            hands[side] = (FLIP @ t, FLIP @ R, FLIP @ Vector(pole))
            targets[side] = t
        pos, R, short = pr.solve({**base, "hands": hands})
        # le grappin se rapproche si un bras est trop court : les mains ne le lâchent jamais
        miss = Vector()
        gap = 0
        for side, k in (("Right", 1.0), ("Left", wl)):
            v = FLIP @ pos[side + "Hand"] - targets[side]
            if k > 0.95:
                miss += v
                gap = max(gap, v.length)
        # le bassin descend vers un pied hors d'atteinte : les appuis ne glissent jamais
        fgap, sink = 0, Vector()
        for side in ("Left", "Right"):
            v = base["feet"][side][0] - pos[side + "Foot"]
            fgap = max(fgap, v.length)
            sink += v
        if gap < 0.004 and fgap < 0.004:
            break
        grap = grap + miss
        base["pelvis"] = (base["pelvis"][0] + sink * 1.3, base["pelvis"][1])
    return pos, R, (o, A, aim), gap, fgap


def frame(x, pivots):
    """Une image complète : tout ce qu'il faut pour poser la scène et mesurer sa cohérence."""
    mon, hook, seam = solve_monster(x, pivots)
    pos, R, (o, A, aim), gap, fgap = solve_player(x, hook)
    d = (hook - o).normalized()
    fly = max(0.0, min(1.0, get(x, "fly")))
    end = hook - d * 0.12
    H = aim_frame(d)
    hk = o.lerp(end, fly)
    hq = A.to_quaternion().slerp(H.to_quaternion(), min(1, fly * 6))
    sc = 1 + 0.3 * min(1, fly * 4)
    return dict(monster=mon, player=(pos, R), body=(o, A.to_quaternion()), hook=(hk, hq, sc), seam=seam, gap=gap, fgap=fgap, fly=fly,
                sag=get(x, "sag"), wave=get(x, "wave"), cam=get(x, "cam"), look=get(x, "look"), fov=get(x, "fov"), roll=get(x, "roll"),
                start=o - A.to_quaternion() @ Vector((0, 0, -MOUTH)), end=hk + hq @ Vector((0, 0, RING * sc)))


def basis(rest, parent_rest, pose, parent_pose):
    """matrix_basis d'un os FK, sans passer par le dépendancier de Blender."""
    return (parent_rest.inverted() @ rest).inverted() @ parent_pose.inverted() @ pose


__all__ = ["Quaternion"]
