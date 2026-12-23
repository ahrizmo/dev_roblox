"""Paradox-Wyrm, Secret de la Dimension mystérieuse (conventions : creature.py), à taille réelle avec sa propre caméra.

Dragon-horloge : ses faux détachées cisaillent le câble, il se dresse puis martèle le sol ; ses rouages s'affolent pendant tout
le combat. Les roues (WHEELS) tournent autour de leur axe : à chaque tour de phase elles avancent d'un angle qui les ramène à une
image identique (rayons, pointes), les engrenages d'épaule font tic-tac ; ainsi les boucles se raccordent sans saut.
"""

import math

from creature import add, blend
from mathutils import Matrix, Vector
from secret import effects as giant_effects
from upper_poses import TAIL3, track, turned
from void_poses import story

# os : (axe dans le repère Roblox, comme PARADOX_WYRM_RIG ; degrés par tour de phase ; tic-tac : aller-retour)
WHEELS = {
    "Core": ((0, 0, -1), 180, False), "Halo": ((0, 0.535, -0.272), 90, False), "HaloIn": ((0, -0.891, 0.454), 360, False),
    "GearL": ((-0.646, 0.161, -0.444), 24, True), "GearR": ((-0.646, -0.161, 0.444), 24, True),
    "DialL": ((1.049, -0.262, 0.721), 360, False), "DialR": ((1.049, 0.262, -0.721), 360, False), "Astro": ((-0.287, 1.338, -0.829), 144, False),
}

SIZE = 1.25  # agrandi de 25 % (23/12/2026) : déplacements en studs
RADIUS = 6.4 * SIZE  # astrolabe, pointes comprises (studs)


def clockwork(mon, x, out, ph):
    for bone, (axis, step, tick) in WHEELS.items():
        o, R = out[bone]
        angle = step * math.sin(ph) if tick else step * ph / math.tau
        out[bone] = (o, R @ Matrix.Rotation(math.radians(angle), 3, Vector(blend(axis)).normalized()))
    # L'astrolabe tourne : on garde tout son disque (pas seulement ses rayons du moment) au-dessus du sol
    o, R = out["Astro"]
    normal = R @ Vector(blend(WHEELS["Astro"][0])).normalized()
    low = o.z - RADIUS * math.sqrt(max(0, 1 - normal.z**2)) - 0.4
    if low < 0:
        for bone in mon.tree:
            out[bone] = (out[bone][0] - Vector((0, 0, low)), out[bone][1])


def wyrm(neck, head, tail, wing, left, right, beard=0):
    """left / right, une faux : (tangage < 0 = lame vers l'avant, ouverture, vers l'avant, vers le haut) ; wing : (ouverture, avancée)."""
    out = dict(Neck=neck, Head=head, Beard=(beard, 0, 0), tail=tail, WingL=(0, -wing[0], -wing[1]), WingR=(0, wing[0], wing[1]))
    for s, x, (pitch, spread, fwd, up) in (("L", 1, left), ("R", -1, right)):
        out["Scythe" + s] = (pitch, -x * spread, 0)
        out[f"Scythe{s}At"] = (x * spread * 0.05 * SIZE, -fwd * SIZE, up * SIZE)
    return out


CAM = track(19.6, 33, 15.0, 27.5)
for i in (1, 2, 3, 4, 5):  # arrachement : il se cabre, la caméra lève les yeux avec lui
    pose = CAM["Power"][i][2]
    pose["look"] = (*pose["look"][:2], pose["look"][2] + (3.0, 5.0, 7.0, 8.0, 4.0)[i - 1])

GUARD = (-34, -6, 2.0, 0.6)
add("ParadoxWyrm", "paradox_wyrm",
    {"Torso": None, "Neck": "Torso", "Head": "Neck", "Beard": "Head", "Halo": "Neck", "HaloIn": "Neck", "Core": "Torso", "GearL": "Torso", "GearR": "Torso", "DialL": "Torso", "DialR": "Torso",
     "WingL": "Torso", "WingR": "Torso", "ScytheL": "Torso", "ScytheR": "Torso", "Tail0": "Torso", "Tail1": "Tail0", "Tail2": "Tail1", "Astro": "Tail2"},
    ("Torso", (0, -3.5, 13.75)), (0, -13.0, 25.6),
    dict(rot=(-3, 0, 0), Neck=(3, 0, 0)),
    turned(story(guard=wyrm((8, 0, -6), (6, 0, -6), (8, 14), (6, 10), GUARD, GUARD, -10), open_=wyrm((-14, 0, 6), (-10, 0, 8), (-14, -18), (38, 0), (-30, 40, 0.5, 2.6), (-30, 40, 0.5, 2.6), 16),
                 left=wyrm((10, 6, 14), (6, 6, 12), (4, -28), (14, 16), (-88, -14, 5.0, 2.0), (18, 26, -1.0, 1.6), -12), right=wyrm((10, -6, -14), (6, -6, -12), (4, 28), (14, 16), (18, 26, -1.0, 1.6), (-88, -14, 5.0, 2.0), -12),
                 up=wyrm((-20, 0, 0), (-12, 0, 0), (-20, 0), (52, -8), (-136, 16, 1.0, 5.0), (-136, 16, 1.0, 5.0), 26), slam=wyrm((18, 0, 0), (10, 0, 0), (18, 0), (-14, 22), (-46, -8, 5.0, -2.2), (-46, -8, 5.0, -2.2), -24),
                 reach=wyrm((-10, 0, 8), (-14, 0, 8), (12, 16), (28, 24), (-66, 6, 4.0, 1.2), (-48, 14, 3.0, 1.8), 18), limp=wyrm((20, 5, 5), (14, 6, 4), (6, 12), (-26, 6), (16, 22, 0.6, -1.2), (10, 26, 1.2, -1.2), -12),
                 k=2.8 * SIZE, lift=3.4 * SIZE, roll=0.7, drop=-0.9 * SIZE, flap=1.3), 0.4),
    giant_effects([("dust", 15, None, "PAWS", 3.6), ("quake", 15, None, "MFEET", 0.6), ("roar", 30, None, "MHEAD", 0.9), ("quake", 53, None, "MFRONT", 1.4), ("dust", 53, None, "PAWS", 4.0)],
                  [("roar", 39, None, "MHEAD", 1.3), ("quake", 49, None, "MFRONT", 1.1), ("dust", 49, None, "PAWS", 3.4)]),
    chains={"tail": TAIL3}, extra=clockwork, more=dict(ScytheLAt=(0, 0, 0), ScytheRAt=(0, 0, 0)),
    osc={"Neck": (1.5, 0, 2, 1, 0), "Head": (2, 0, 2, 1, 0.6), "Beard": (5, 2, 0, 1, 1.2), "WingL": (0, -5, 2, 1, 0), "WingR": (0, 5, -2, 1, 0), "ScytheL": (4, 3, 0, 1, 0), "ScytheR": (4, -3, 0, 1, 1.6),
         **{b: (2, 0, 4, 1, 0.8 * i) for i, b in enumerate(TAIL3)}},
    drag={"Neck": (0.3, 0.05), "Head": (0.35, 0.05), "Beard": (0.9, 0.3), "WingL": (0.4, 0.15), "WingR": (0.4, 0.15), "ScytheL": (0.6, 0.2), "ScytheR": (0.6, 0.2)},
    hinge=(0, 0, 13.75), around=("Debris",), spin={"Debris": 34}, distance=33.0, feet=[(-5, -6, 0), (5, -6, 0), (-5, 6, 0), (5, 6, 0)], cam=CAM)
