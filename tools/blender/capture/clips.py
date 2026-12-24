"""Chorégraphie de la capture : poses clés du joueur, du monstre, du grappin, du câble et de la caméra, dans UN seul jeu
de paramètres par clip. Les deux personnages partagent donc le même temps : le joueur tire -> le monstre glisse, etc.

Repère de la scène : joueur à l'origine face à +Y, X = sa droite. Angles en degrés : (tangage, roulis, lacet) ;
tangage > 0 = penché en avant. Monstre : positions relatives à son point d'accroche au sol, il regarde -Y (lacet 0).
Chaque clé : (image, courbe, {paramètre: valeur}) ; les paramètres absents gardent la valeur de la pose READY.
Courbes : s = douce, i = accélère, o = rapide puis se pose, b = dépasse puis revient, l = linéaire.
"""

FPS = 30

READY = {
    # joueur
    "pel": (0.0, -0.42, 1.88), "prot": (-8, 0, -6), "chest": (-10, 0, -22), "head": (6, 0, -4),
    "grap": (0.86, 0.12, 2.72), "aim": (0, 1, 0), "aimw": (1,),  # aimw 1 = le grappin vise le crochet
    "lf": (-0.66, 0.70, 0.0), "lfr": (0, 8), "rf": (0.70, -1.12, 0.0), "rfr": (0, -36),  # pieds : position, (tangage, lacet)
    "lhand": (1,), "lfree": (-1.3, 0.6, 2.6),  # main gauche : 1 = sur le grappin ; sinon position libre du poignet
    "shake": (0.15,),
    # monstre
    "mpos": (0.0, 0.35, -0.12), "mrot": (7, 3, -30), "mhead": (10, -4, 20), "mtail": (-14, 6, 10),
    "pyaw": (-30,), "ppos": (0.0, 0.35),  # pattes : lacet et position du groupe d'appuis
    "fl": (0.55, 0.10, 0.0), "fr": (0.38, 0.06, 0.0), "bl": (0.30, 0.05, 0.0), "br": (0.10, 0.05, 0.0),  # avance, écart, lever
    "run": (0,), "mshake": (0.15,),
    # câble, caméra
    "fly": (1,), "sag": (0.16,), "wave": (0.0,),
    "cam": (0, 0, 0), "look": (0, 0, 0), "fov": (50,), "roll": (0,), "cshake": (0,),
}

# Posture calme avant le tir
IDLE = dict(
    pel=(0.0, 0.0, 2.10), prot=(2, 0, -8), chest=(4, 0, -14), head=(0, 0, 0), grap=(1.05, 0.30, 2.55), aim=(0.0, 1, -0.35), aimw=(0,),
    lf=(-0.45, 0.34, 0), rf=(0.52, -0.38, 0), rfr=(0, -28), lhand=(0,), lfree=(-1.35, 0.25, 2.35), shake=(0,),
    mpos=(0, 0, 0), mrot=(0, 0, -30), mhead=(-4, 0, 12), mtail=(0, 0, 0), ppos=(0, 0), fl=(0, 0, 0), fr=(0, 0, 0), bl=(0, 0, 0), br=(0, 0, 0),
    mshake=(0,), fly=(0,), sag=(0,), cam=(-0.3, 0.9, -0.4),
)


def w(base, **k):
    return {**base, **k}


# ------------------------------------------------------------------ A. LANCEMENT (accroche à l'image 26)
WIND = w(IDLE, pel=(0.18, -0.46, 1.88), prot=(-4, 0, -34), chest=(-12, -6, -62), head=(2, 0, 4), grap=(1.55, -0.75, 3.25), aim=(-0.1, 1, 0.18),
         lfree=(-0.85, 1.35, 3.55), lf=(-0.52, 0.62, 0.22), lfr=(-12, 4), mhead=(-14, 0, 20), mpos=(0, 0.1, -0.05), cam=(-0.2, 0.3, -0.5))
THROW = w(IDLE, pel=(0.02, 0.38, 1.90), prot=(12, 0, 14), chest=(24, 4, 30), head=(-8, 0, -6), grap=(0.62, 1.95, 3.42), aim=(0.02, 1, -0.10),
          lfree=(-1.55, -0.55, 2.95), lf=(-0.60, 0.98, 0), rf=(0.60, -0.80, 0), rfr=(28, -34), mhead=(-20, 0, 24), mpos=(0, 0.25, -0.22),
          mrot=(-3, 0, -30), fly=(0.12,), cam=(0.0, 0.7, -0.5), fov=(47,))
FLY = w(THROW, pel=(0.02, 0.46, 1.86), chest=(28, 4, 34), grap=(0.60, 2.02, 3.32), fly=(0.92,), sag=(0.35,), wave=(0.22,), mpos=(0, 0.35, -0.30), fov=(49,))
HIT = w(FLY, fly=(1,), sag=(0.45,), wave=(0.30,), mpos=(0, 0.95, 0.28), mrot=(-20, 6, -24), mhead=(-34, 10, 14), mtail=(26, 8, 0),
        ppos=(0, 0.7), lfree=(-2.05, 0.35, 2.75), fl=(0.50, 0.12, 0.62), fr=(0.40, 0.08, 0.48), aimw=(1,), cshake=(1,), cam=(0, 0.9, -0.5))
SNAG = w(READY, pel=(0.0, 0.18, 1.80), prot=(2, 0, 4), chest=(10, 0, 4), head=(-2, 0, -4), grap=(0.72, 1.25, 2.95), lhand=(0.35,), lfree=(-0.4, 1.3, 2.6),
         lf=(-0.62, 0.92, 0), rf=(0.64, -0.92, 0), sag=(0.30,), wave=(0.10,), mpos=(0, 0.75, -0.30), mrot=(16, -4, -34), mhead=(26, 0, 18), ppos=(0, 0.5),
         shake=(0.4,), cam=(0, 0.4, -0.2))
# Passage : le bras gauche s'ouvre vers l'extérieur au lieu de traverser l'épaule
SWING = {n: tuple((a + b) / 2 for a, b in zip(w(READY, **WIND)[n], w(READY, **THROW)[n])) for n in READY}
SWING["lfree"] = (-2.10, 0.75, 3.40)
SWING["grap"] = (1.55, 0.35, 3.55)  # le bras qui lance passe par-dessus, sans traverser l'épaule
LAUNCH = dict(length=52, loop=False, keys=[
    (0, "s", IDLE), (11, "s", WIND), (14, "s", w(WIND, grap=(1.62, -0.88, 3.28), chest=(-14, -6, -66), lfree=(-1.45, 1.30, 3.45))), (16, "i", SWING), (18, "l", w(THROW, lfree=(-2.35, -0.10, 3.20))), (25, "l", FLY),
    (28, "o", HIT), (37, "s", SNAG), (45, "o", w(READY, pel=(0, -0.62, 1.78), chest=(-18, 0, -24), grap=(0.84, -0.12, 2.66), mpos=(0, 0.15, -0.16), sag=(0.02,), shake=(0.5,))),
    (52, "s", READY)])

# ------------------------------------------------------------------ B. TRACTION / RÉSISTANCE (boucle, 3 intensités)
P_GATHER = dict(pel=(0.02, 0.06, 1.80), prot=(4, 0, -2), chest=(8, 0, -12), head=(-2, 0, -4), grap=(0.78, 0.86, 2.74))
P_HEAVE = dict(pel=(-0.02, -0.92, 1.56), prot=(-18, 0, -8), chest=(-30, 2, -26), head=(-6, 0, -2), grap=(0.84, -0.60, 2.58), rfr=(6, -36))
P_SLIP = dict(pel=(0.0, 0.16, 1.84), prot=(6, 0, -4), chest=(12, 2, -14), head=(4, 0, -6), grap=(0.80, 0.98, 2.66),
              lf=(-0.66, 1.02, 0), rf=(0.70, -0.78, 0), rfr=(10, -36))
M_BACK = dict(mpos=(0.05, 1.10, -0.28), mrot=(15, -5, -36), mhead=(24, -8, 26), mtail=(-22, -10, -8), ppos=(0.02, 0.62),
              fl=(0.95, 0.12, 0), fr=(0.78, 0.08, 0), bl=(0.10, 0.12, 0), br=(-0.12, 0.12, 0))
M_DRAG = dict(mpos=(0.0, -0.55, -0.10), mrot=(-6, 5, -22), mhead=(-16, 6, 14), mtail=(10, 12, 16), ppos=(0.0, -0.20),
              fl=(0.15, 0.12, 0), fr=(0.02, 0.10, 0.10), bl=(0.55, 0.08, 0), br=(0.40, 0.08, 0))


def scaled(k, pose):
    """Pose à l'intensité k : écart à READY multiplié par k."""
    return {n: tuple(r + k * (v - r) for r, v in zip(READY[n], val)) for n, val in pose.items()}


def pull(level):
    """1 = le joueur domine (monstre affaibli), 2 = égalité, 3 = effort maximal des deux côtés."""
    kp, km = {1: (0.55, 0.45), 2: (0.80, 0.78), 3: (1.05, 1.10)}[level]
    sh = {1: 0.2, 2: 0.5, 3: 0.9}[level]
    n = {1: 60, 2: 52, 3: 44}[level]
    f = lambda t: round(n * t)  # noqa: E731
    both = lambda p, m, **x: {**scaled(kp, p), **scaled(km, m), **x}  # noqa: E731
    return dict(length=n, loop=True, cycles=1, keys=[
        (0, "s", {}),
        (f(0.17), "s", both(P_GATHER, M_BACK, sag=(0.04,), shake=(sh * 0.5,), mshake=(sh,))),
        (f(0.36), "o", both(P_HEAVE, M_DRAG, sag=(0.0,), wave=(0.03 * kp,), shake=(sh,), mshake=(sh,), cshake=(0.12 * level,), cam=(-0.06 * level, 0.10 * level, -0.08 * level))),
        (f(0.54), "s", both(w(P_HEAVE, pel=(-0.02, -0.80, 1.60)), w(M_DRAG, mpos=(0, -0.20, -0.24), mrot=(10, -3, -28), mhead=(14, -4, 20)), sag=(0.0,), wave=(0.05 * kp,), shake=(sh * 1.3,), mshake=(sh * 1.4,))),
        (f(0.76), "i", both(P_SLIP, w(M_BACK, mpos=(0.05, 1.25, -0.30)), sag=(0.02,), shake=(sh * 0.4,), mshake=(sh,))),
        (n, "s", {})])


# ------------------------------------------------------------------ C. FUITE / PERTE D'ÉQUILIBRE
COIL = dict(mpos=(0, 0.10, -0.42), mrot=(6, 0, -8), mhead=(10, 0, 6), mtail=(-24, 0, 0), sag=(0.30,), fl=(0.3, 0.1, 0), fr=(0.3, 0.1, 0),
            pel=(0.0, -0.55, 1.84), chest=(-14, 0, -22))
BOLT = dict(mpos=(0.95, 1.25, 0.10), mrot=(-10, -10, 96), mhead=(-8, 0, 16), mtail=(20, 0, -20), ppos=(0.95, 1.25), pyaw=(96,), run=(1,),
            fl=(0, 0, 0), fr=(0, 0, 0), bl=(0, 0, 0), br=(0, 0, 0), sag=(0.0,), wave=(0.10,), mshake=(0.5,))
YANK = w(BOLT, mpos=(1.55, 2.05, -0.02), mrot=(8, -6, 104), mhead=(-14, 0, 26), ppos=(1.55, 2.05), pyaw=(104,),
         pel=(0.06, 0.62, 1.98), prot=(22, 0, 4), chest=(38, 2, 6), head=(-22, 0, -6), grap=(0.66, 2.02, 2.74),
         rf=(0.66, -0.86, 0.10), rfr=(42, -30), lf=(-0.62, 0.86, 0), lfr=(14, 4), shake=(0.8,), cshake=(0.8,), cam=(0.15, 0.7, -0.4), fov=(54,))
STEP1 = w(YANK, mpos=(1.70, 2.20, -0.05), pel=(0.05, 1.12, 1.86), prot=(18, -4, 8), chest=(34, -5, 14), grap=(0.66, 2.42, 2.50),
          lf=(-0.58, 1.62, 0.34), lfr=(-14, 4), rf=(0.66, -0.52, 0.06), rfr=(46, -26), roll=(1.5,), fov=(55,))
STEP2 = w(STEP1, pel=(0.10, 1.38, 1.74), prot=(14, 5, -2), chest=(26, 7, -8), head=(-14, -4, 0), grap=(0.78, 2.46, 2.52), lf=(-0.62, 2.05, 0), lfr=(0, 6),
          rf=(0.74, 0.40, 0.36), rfr=(26, -30), mpos=(1.72, 2.25, -0.12), roll=(-1.0,))
CATCH = w(STEP2, pel=(0.04, 0.92, 1.52), prot=(-8, 0, -6), chest=(-10, 0, -20), head=(2, 0, -4), grap=(0.84, 1.52, 2.44), rf=(0.76, 0.12, 0), rfr=(0, -38),
          lf=(-0.70, 2.02, 0), mpos=(1.62, 2.10, -0.34), mrot=(22, 14, 92), mhead=(-20, 8, 34), run=(0.55,), shake=(0.9,), roll=(0,), fov=(53,))
SLIPPED = w(CATCH, pel=(0.0, 0.42, 1.44), prot=(-18, 0, -8), chest=(-30, 0, -26), head=(-6, 0, -2), grap=(0.84, 0.72, 2.42),
            mpos=(1.05, 1.30, -0.42), mrot=(18, -14, 50), mhead=(-10, -10, 30), ppos=(0.95, 1.30), pyaw=(56,), run=(0.0,),
            fl=(0.55, 0.42, 0.05), fr=(0.60, 0.40, 0.0), bl=(0.35, 0.25, 0), br=(0.10, 0.25, 0), cshake=(0.4,), fov=(51,))
REGAIN = w(READY, pel=(0.0, -0.05, 1.70), prot=(-10, 0, -6), chest=(-16, 0, -22), grap=(0.86, 0.42, 2.58), lf=(-0.68, 1.15, 0.24), lfr=(-8, 8), rf=(0.72, -0.52, 0),
           mpos=(0.35, 0.72, -0.20), mrot=(-4, 6, -4), mhead=(-12, 4, 16), ppos=(0.30, 0.70), pyaw=(0,), fl=(0.3, 0.12, 0.18), fr=(0.3, 0.1, 0), bl=(0.3, 0.1, 0.12), br=(0.1, 0.1, 0))
FLEE = dict(length=84, loop=False, run_hz=4.0, keys=[
    (0, "s", {}), (9, "s", COIL), (16, "i", BOLT), (21, "o", YANK), (28, "s", STEP1), (35, "s", STEP2), (43, "s", CATCH), (55, "s", SLIPPED), (67, "s", REGAIN),
    (76, "s", w(READY, pel=(0, -0.62, 1.78), chest=(-18, 0, -24), grap=(0.86, -0.08, 2.66), rf=(0.70, -0.85, 0.16), rfr=(10, -36), shake=(0.4,))), (84, "s", READY)])

# ------------------------------------------------------------------ D. LUTTE (boucle) : il se secoue et cherche à arracher le crochet
H = dict(shake=(0.7,), mshake=(0.6,), sag=(0.05,), wave=(0.08,))
STRUGGLE = dict(length=72, loop=True, cycles=1, keys=[
    (0, "s", {}),
    (7, "s", w(H, mrot=(4, -20, -52), mpos=(-0.30, 0.55, -0.05), mhead=(8, -22, -18), mtail=(-10, 22, 26), fr=(0.4, 0.1, 0.25), grap=(0.66, 0.28, 2.74), chest=(-10, 3, -12), pel=(-0.08, -0.40, 1.86))),
    (13, "s", w(H, mrot=(4, 22, -6), mpos=(0.36, 0.55, -0.02), mhead=(4, 24, 40), mtail=(-8, -24, -26), fl=(0.5, 0.1, 0.28), grap=(1.05, 0.30, 2.70), chest=(-10, -3, -32), pel=(0.10, -0.42, 1.84))),
    (19, "s", w(H, mrot=(6, -18, -48), mpos=(-0.22, 0.60, -0.08), mhead=(10, -20, -10), mtail=(-12, 20, 22), fr=(0.4, 0.1, 0.20), grap=(0.70, 0.36, 2.72), chest=(-10, 2, -14), pel=(-0.06, -0.38, 1.84))),
    # baisse la tête et griffe le crochet de la patte avant
    (28, "s", dict(mrot=(20, 4, -26), mpos=(0, 0.55, -0.30), mhead=(38, 0, 14), mtail=(16, 0, 0), fl=(0.75, -0.22, 0.95), fr=(0.45, 0.10, 0), sag=(0.18,), grap=(0.86, 0.02, 2.70), pel=(0, -0.58, 1.82), chest=(-14, 0, -22))),
    (32, "o", dict(mrot=(18, 6, -30), mpos=(0, 0.60, -0.30), mhead=(34, 6, 10), mtail=(18, 6, 0), fl=(0.35, -0.10, 0.45), fr=(0.45, 0.10, 0), sag=(0.10,), wave=(0.10,), grap=(0.86, 0.10, 2.70), pel=(0, -0.55, 1.82), chest=(-13, 0, -22))),
    (36, "s", dict(mrot=(20, 2, -24), mpos=(0, 0.55, -0.30), mhead=(40, 0, 16), mtail=(16, 0, 0), fl=(0.78, -0.22, 0.95), fr=(0.45, 0.10, 0), sag=(0.16,), grap=(0.86, 0.02, 2.70), pel=(0, -0.60, 1.80), chest=(-15, 0, -22))),
    # se cabre puis retombe en tirant : le joueur encaisse le choc
    (46, "s", dict(mrot=(-26, 0, -26), mpos=(0, 0.75, 0.42), mhead=(-22, 0, 14), mtail=(24, 0, 0), fl=(0.55, 0.05, 1.10), fr=(0.45, 0.05, 0.92), sag=(0.0,), shake=(0.5,), grap=(0.82, 0.40, 2.80), pel=(0, -0.30, 1.86), chest=(-6, 0, -20))),
    (52, "i", dict(mrot=(18, 0, -34), mpos=(0, 1.15, -0.36), mhead=(30, 0, 22), mtail=(-26, 0, 0), fl=(0.90, 0.12, 0), fr=(0.75, 0.10, 0), sag=(0.0,), wave=(0.12,), shake=(1,), mshake=(1,), cshake=(0.7,),
                   grap=(0.78, 0.98, 2.62), pel=(0.02, 0.10, 1.74), prot=(6, 0, -4), chest=(14, 0, -14), head=(-6, 0, -4))),
    (61, "s", dict(mrot=(10, -4, -34), mpos=(0, 0.60, -0.22), mhead=(16, 0, 22), sag=(0.0,), shake=(0.8,), grap=(0.86, -0.10, 2.64), pel=(0, -0.66, 1.72), prot=(-12, 0, -6), chest=(-20, 0, -24))),
    (72, "s", {})])

# ------------------------------------------------------------------ E. TRACTION PUISSANTE
P_LOAD = dict(pel=(0.04, 0.10, 1.52), prot=(14, 0, -2), chest=(24, 0, -10), head=(-8, 0, -4), grap=(0.76, 1.10, 2.34))
P_MAX = dict(pel=(-0.02, -1.02, 1.36), prot=(-22, 0, -8), chest=(-36, 3, -26), head=(-10, 0, -2), grap=(0.80, -0.90, 2.40), lfr=(-6, 10), rf=(0.86, -1.22, 0), rfr=(0, -36))
M_FLUNG = dict(mpos=(0, -1.55, 0.46), mrot=(-20, 8, -20), mhead=(-34, 8, 12), mtail=(30, 10, 0), ppos=(0, -1.10), fl=(0.30, 0.12, 0.75), fr=(0.20, 0.10, 0.60), bl=(0.50, 0.12, 0.12), br=(0.40, 0.1, 0.05))
M_SKID = dict(mpos=(0, -1.60, -0.38), mrot=(20, -5, -34), mhead=(22, -6, 24), mtail=(-28, -8, 0), ppos=(0, -1.75), fl=(1.00, 0.28, 0), fr=(0.90, 0.24, 0), bl=(0.75, 0.20, 0), br=(0.55, 0.20, 0))
PW = dict(fov=(50,), roll=(-3,), cam=(-0.15, 0.0, -0.9), look=(-0.55, 0, 0.0))
POWER = dict(length=78, loop=False, keys=[
    (0, "s", {}), (12, "s", {**P_LOAD, **M_BACK, "shake": (0.5,), "sag": (0.0,), "cam": (-0.2, 0.2, -0.7)}),
    (17, "s", {**P_LOAD, **M_BACK, "pel": (0.04, 0.16, 1.44), "grap": (0.76, 1.16, 2.28), "chest": (28, 0, -10), "shake": (1.2,), "mshake": (0.8,), "sag": (0.0,), "cam": (-0.15, 0.2, -0.8), "fov": (49,)}),
    (23, "i", {**P_MAX, **M_FLUNG, **PW, "shake": (1.0,), "wave": (0.16,), "sag": (0.0,), "cshake": (1.2,)}),
    (31, "s", {**P_MAX, **M_SKID, **PW, "shake": (1.6,), "mshake": (1.4,), "wave": (0.10,), "sag": (0.0,), "cshake": (0.6,)}),
    (48, "s", {**P_MAX, **M_SKID, **PW, "pel": (-0.02, -1.08, 1.34), "mpos": (0, -1.75, -0.34), "ppos": (0, -1.90), "shake": (1.9,), "mshake": (1.6,), "wave": (0.10,), "sag": (0.0,), "cshake": (0.5,)}),
    (62, "s", {"pel": (0, -0.55, 1.70), "chest": (-16, 0, -22), "grap": (0.86, 0.0, 2.62), "mpos": (0, -0.55, -0.2), "ppos": (0, -0.55), "fl": (0.35, 0.12, 0.22), "br": (0.0, 0.08, 0.16), "rf": (0.80, -1.18, 0)}),
    (78, "s", READY)])

# ------------------------------------------------------------------ F. ÉPUISEMENT (boucle) : traction régulière, monstre qui cède
TIRED = dict(
    pel=(-0.01, -0.62, 1.74), prot=(-12, 0, -6), chest=(-18, 0, -23), head=(2, 0, -4), grap=(0.86, -0.10, 2.66), shake=(0.15,),
    mpos=(0, -0.35, -0.52), mrot=(9, 5, -30), mhead=(30, 10, 14), mtail=(-34, 12, 8), ppos=(0, -0.25), fl=(0.62, 0.30, 0), fr=(0.40, 0.26, 0), bl=(0.32, 0.22, 0), br=(0.05, 0.22, 0),
    mshake=(0.1,), sag=(0.10,))
EXHAUSTED = dict(length=90, loop=True, cycles=1, keys=[
    (0, "s", TIRED),
    (16, "s", w(TIRED, mpos=(0, -0.32, -0.40), mrot=(5, 4, -30), mhead=(20, 8, 16), mtail=(-26, 8, 8))),  # inspire
    (30, "s", w(TIRED, pel=(-0.02, -0.84, 1.62), chest=(-25, 0, -25), grap=(0.86, -0.42, 2.60), mpos=(0, -0.75, -0.50), mrot=(4, -5, -26), mhead=(14, -10, 12), ppos=(0, -0.45), fr=(0.55, 0.26, 0.10), sag=(0.0,))),
    (45, "s", w(TIRED, mpos=(0, -0.45, -0.58), mrot=(12, -5, -30), mhead=(36, -10, 14), mtail=(-36, -10, 0))),
    (58, "s", w(TIRED, pel=(0, -0.42, 1.78), chest=(-12, 0, -22), grap=(0.86, 0.16, 2.70), mpos=(0.02, 0.20, -0.42), mrot=(14, 3, -36), mhead=(24, 4, 26), sag=(0.0,), mshake=(0.6,))),  # dernier petit sursaut
    (72, "s", w(TIRED, pel=(-0.01, -0.80, 1.64), chest=(-24, 0, -25), grap=(0.86, -0.36, 2.60), mpos=(0, -0.55, -0.60), mhead=(38, 8, 12), sag=(0.0,))),
    (90, "s", TIRED)])

# nom -> (clip, nom de l'animation du joueur, nom de celle du monstre)
CLIPS = {
    "Launch": (LAUNCH, "Player_Launch", "Monster_Hooked"),
    "Pull_1": (pull(1), "Player_Pull_1", "Monster_Resist_1"),
    "Pull_2": (pull(2), "Player_Pull_2", "Monster_Resist_2"),
    "Pull_3": (pull(3), "Player_Pull_3", "Monster_Resist_3"),
    "Flee": (FLEE, "Player_OffBalance", "Monster_Flee"),
    "Struggle": (STRUGGLE, "Player_Hold", "Monster_Struggle"),
    "Power": (POWER, "Player_PowerPull", "Monster_Dragged"),
    "Exhausted": (EXHAUSTED, "Player_Finish", "Monster_Exhausted"),
}
# Enchaînement de démonstration (une capture complète), fondu de 8 images entre deux clips
DEMO = ["Launch", "Pull_2", "Flee", "Pull_3", "Struggle", "Power", "Pull_1", "Exhausted"]

# =================================================================== EFFETS MANGA (dessinés par effects.py)
# (effet, début, fin, ancre, force) ; images du clip. Pour les effets d'un seul coup, fin = None (durée propre à l'effet).
# Ancres : LF RF = pieds du joueur ; PAWS = les 4 pattes ; HOOK = crochet ; MHEAD = tête du monstre ; PHEAD = tête du joueur ;
# BODY = joueur entier ; CABLE ; SCREEN. Cette liste servira telle quelle à déclencher les effets dans Roblox.


def pull_fx(level):
    n = {1: 60, 2: 52, 3: 44}[level]
    f = lambda t: round(n * t)  # noqa: E731
    k = {1: 0.45, 2: 0.7, 3: 1.0}[level]
    fx = [("dust", f(0.33), None, "RF", 0.7 * k + 0.2), ("tension", f(0.26), f(0.60), "CABLE", k), ("dust", f(0.80), None, "LF", 0.5 * k + 0.1)]
    if level >= 2:
        fx += [("dust", f(0.34), None, "PAWS", 0.7 * k), ("strokes", f(0.36), None, "MHEAD", 0.7 * k)]
    if level == 3:
        fx += [("sweat", f(0.38), None, "PHEAD", 0.8), ("bolts", f(0.32), f(0.62), "CABLE", 0.7), ("lines", f(0.30), f(0.56), "SCREEN", 0.35)]
    return fx


FX = {
    "Launch": [
        ("dust", 17, None, "LF", 0.7), ("lines", 17, 29, "SCREEN", 0.55), ("trail", 18, 28, "HOOK", 1.0),
        ("impact", 27, None, "HOOK", 0.85), ("strokes", 28, None, "MHEAD", 1.0), ("dust", 36, None, "PAWS", 0.8),
        ("snap", 42, None, "CABLE", 0.7), ("tension", 41, 52, "CABLE", 0.6), ("dust", 43, None, "RF", 0.6),
    ],
    "Pull_1": pull_fx(1),
    "Pull_2": pull_fx(2),
    "Pull_3": pull_fx(3),
    "Flee": [
        ("dust", 13, None, "PAWS", 1.0), ("lines", 14, 46, "SCREEN", 1.0), ("skid", 15, 44, "PAWS", 0.8), ("snap", 20, None, "CABLE", 1.0),
        ("impact", 20, None, "HOOK", 0.55), ("tension", 19, 62, "CABLE", 1.0), ("alert", 21, None, "PHEAD", 1.0), ("sweat", 26, None, "PHEAD", 0.9),
        ("dust", 28, None, "LF", 0.7), ("dust", 36, None, "RF", 0.7), ("skid", 41, 54, "LF", 0.8), ("skid", 41, 54, "RF", 0.8),
        ("strokes", 46, None, "MHEAD", 0.8), ("skid", 45, 58, "PAWS", 1.1), ("dust", 68, None, "LF", 0.5),
    ],
    "Struggle": [
        ("strokes", 6, None, "MHEAD", 0.8), ("strokes", 12, None, "MHEAD", 0.9), ("strokes", 18, None, "MHEAD", 0.8), ("tension", 4, 22, "CABLE", 0.5),
        ("sparks", 28, None, "HOOK", 0.8), ("sparks", 32, None, "HOOK", 0.8), ("sparks", 36, None, "HOOK", 0.8), ("alert", 43, None, "MHEAD", 0.9),
        ("dust", 52, None, "PAWS", 1.2), ("ring", 52, None, "MFEET", 0.7), ("snap", 52, None, "CABLE", 0.8), ("tension", 48, 64, "CABLE", 0.9),
        ("dust", 54, None, "RF", 0.7), ("sweat", 55, None, "PHEAD", 0.7),
    ],
    "Power": [
        ("aura", 5, 60, "BODY", 1.0), ("bolts", 10, 50, "CABLE", 1.0), ("tension", 8, 54, "CABLE", 1.0), ("ring", 13, None, "PFEET", 0.5),
        ("impact", 22, None, "HOOK", 0.7), ("ring", 22, None, "PFEET", 1.2), ("lines", 20, 50, "SCREEN", 1.0), ("dust", 21, None, "RF", 1.2), ("dust", 21, None, "LF", 1.0),
        ("strokes", 23, None, "MHEAD", 1.1), ("snap", 22, None, "CABLE", 1.0), ("skid", 28, 48, "PAWS", 1.1), ("sweat", 27, None, "MHEAD", 0.9),
    ],
    "Exhausted": [
        ("sweat", 2, None, "MHEAD", 0.7), ("breath", 15, None, "MHEAD", 0.9), ("tension", 24, 40, "CABLE", 0.35), ("dust", 28, None, "RF", 0.5),
        ("skid", 24, 32, "PAWS", 0.5), ("sweat", 36, None, "MHEAD", 0.8), ("breath", 45, None, "MHEAD", 0.9), ("strokes", 57, None, "MHEAD", 0.45),
        ("tension", 64, 80, "CABLE", 0.4), ("dust", 70, None, "RF", 0.5), ("breath", 76, None, "MHEAD", 0.8),
    ],
}
