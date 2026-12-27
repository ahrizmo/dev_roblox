"""Poses clés des monstres du Volcan et des Îles célestes qui ont leurs propres clips (conventions : creature.py).

Basalt-Crab : pinces sur le câble, il martèle le sol.        Cinder-Puff : boule de cendre têtue.   Crater-Golem : deux coups de poing sur le câble.
Obsidian-Imp : diablotin qui tire la langue, volette et se débat.
Frostfire-Lich et Galaxy-Dragon : monstres Secret, à taille réelle, avec leur propre caméra (`track`).
Les autres (quadrupèdes, Constellation-Seraph) reprennent les clips communs. Déroulé et vocabulaire : void_poses.story.
"""

from creature import add, effects, sym
from secret import effects as giant_effects
from void_poses import NO_SKID, feet, story

LEGS4 = ("LegFL", "LegFR", "LegBL", "LegBR")
TAIL3 = ["Tail0", "Tail1", "Tail2"]


def turned(make, yaw):
    """Même déroulé, avec des demi-tours réduits : un géant ou un crabe ne pivote pas comme un petit monstre."""

    def scaled(m):
        out = {}
        for name, keys in make(m).items():
            out[name] = [(t, ease, {**p, "rot": (*p["rot"][:2], p["rot"][2] * yaw)} if "rot" in p else p) for t, ease, p in keys]
        return out

    return scaled


# =================================================================== BASALT-CRAB
def crab(claw, head=0, turn=0, **more):
    return dict(Head=(head, 0, turn), **claw, **more)


PINCH = sym("Claw", -8, 4, 26)
add("BasaltCrab", "basalt_crab", {"Torso": None, "Head": "Torso", "ClawL": "Torso", "ClawR": "Torso"}, ("Torso", (0, -2.7, 2.6)), (0, -3.1, 2.9),
    dict(pos=(0, 0, -0.1), rot=(-2, 1, 0), Head=(4, 0, 0), **sym("Claw", -4, 2, 8)),
    turned(story(guard=crab(PINCH, 8), open_=crab(sym("Claw", -34, 12, -18), -10), left=crab(dict(ClawL=(12, 0, -28), ClawR=(-30, 8, -10)), 6, 8), right=crab(dict(ClawL=(-30, -8, 10), ClawR=(12, 0, 28)), 6, -8),
                 up=crab(sym("Claw", -52, 10, -6), -8, pawL=(0.2, 0.7), pawR=(0.2, 0.7)), slam=crab(sym("Claw", 14, 0, 12), 12), reach=crab(sym("Claw", -14, 2, 34), -12), limp=crab(sym("Claw", 12, -4, -14), 14, 4),
                 roll=0.6, lift=0.75, drop=-0.8, legs=True, k=0.95), 0.55),
    effects(Launch=((), [("ring", 36, None, "MFEET", 0.7)]), Struggle=({("sparks", "HOOK")}, [("impact", 27, None, "HOOK", 0.7), ("sparks", 28, None, "HOOK", 1.2), ("impact", 35, None, "HOOK", 0.8), ("sparks", 36, None, "HOOK", 1.4), ("ring", 52, None, "MFRONT", 1.1)]),
            Flee=((), [("ring", 53, None, "MFEET", 0.9), ("dust", 53, None, "PAWS", 1.2)]), Power=((), [("ring", 31, None, "MFEET", 1.1), ("dust", 31, None, "PAWS", 1.4)])),
    legs=("LegFL", "LegFR", "LegML", "LegMR", "LegBL", "LegBR"), osc={"ClawL": (3, 2, 0, 1, 0), "ClawR": (3, -2, 0, 1, 1.4), "Head": (1.5, 0, 0, 1, 0.5)},
    drag={"Head": (0.3, 0.1), "ClawL": (0.4, 0.2), "ClawR": (0.4, 0.2)}, hinge=(0, 0.3, 2.2), distance=13.0, back=2.5)


# =================================================================== OBSIDIAN-IMP
def imp(arm, wing, head, tail, **more):
    return dict(Head=head, tail=tail, **sym("Arm", *arm), **sym("Wing", *wing), **more)


add("ObsidianImp", "obsidian_imp", {"Torso": None, "Head": "Torso", "ArmL": "Torso", "ArmR": "Torso", "WingL": "Torso", "WingR": "Torso", "Tail": "Torso", "Tip": "Tail"},
    ("Torso", (0, -0.85, 1.6)), (0, -1.7, 3.5), dict(rot=(-7, 2, 0), Head=(5, 0, 0), **sym("Arm", -30, 8, 8)),
    story(guard=imp((-52, 6, 20), (0, 0, -8), (12, 0, -6), (8, 14)), open_=imp((-40, 46), (0, 34, 0), (-10, 0, 8), (-18, -14)),
          left={**imp((-60, 4, 24), (0, 22, 0), (6, 10, -12), (4, 26)), "ArmL": (-86, 0, -26)}, right={**imp((-60, 4, 24), (0, 22, 0), (6, -10, 12), (4, -26)), "ArmR": (-86, 0, 26)},
          up=imp((-120, 20), (0, 42, 0), (-14, 0, 0), (-24, 0)), slam=imp((-34, 0, 10), (0, -14, 0), (14, 0, 0), (26, 0)), reach=imp((-78, 6, 6), (0, 30, -20), (-14, 0, 8), (20, 16)),
          limp=imp((4, 8), (0, -26, -10), (14, 8, 0), (-10, 10)), roll=1.1, lift=1.0, drop=-0.25, k=0.95, legs=True, flap=1.4),
    effects(Flee=(NO_SKID, [("dust", 14, None, "PAWS", 0.8), ("ring", 53, None, "MFEET", 0.7), ("dust", 53, None, "PAWS", 1.0)]), Struggle=((), [("alert", 24, None, "MHEAD", 0.9), ("sweat", 40, None, "MHEAD", 0.8)]),
            Power=((), [("ring", 31, None, "MFEET", 0.8)])),
    legs=("LegL", "LegR"), chains={"tail": ["Tail", "Tip"]}, osc={"Head": (2, 1.5, 0, 1, 0.4), "WingL": (0, -9, 0, 3, 0), "WingR": (0, 9, 0, 3, 0), "Tail": (3, 0, 8, 1, 0), "Tip": (4, 0, 10, 1, 0.8), "ArmL": (4, 0, 0, 1, 0), "ArmR": (4, 0, 0, 1, 1.6)},
    drag={"Head": (0.35, 0.1), "WingL": (0.4, 0.2), "WingR": (0.4, 0.2), "ArmL": (0.5, 0.4), "ArmR": (0.5, 0.4)}, hinge=(0, 0, 1.0), distance=10.5, feet=feet(0.6, 0.5, 0.5))


# =================================================================== CINDER-PUFF
def puff(arm, flame, tail):
    return dict(Head=flame, Tail=(tail[0], 0, tail[1]), **sym("Arm", *arm))


# Boule têtue : tout le corps roule et s'écrase, la flamme suit avec du retard.
add("CinderPuff", "cinder_puff", {"Torso": None, "Head": "Torso", "ArmL": "Torso", "ArmR": "Torso", "Tail": "Torso"}, ("Torso", (0, -1.8, 1.1)), (0, -1.8, 2.2),
    dict(rot=(-6, 2, 0), Head=(4, 0, 0), **sym("Arm", -10, 10)),
    story(guard=puff((-24, 8), (-14, 0, 0), (-10, 8)), open_=puff((-14, 52), (16, 0, 0), (18, -10)), left={**puff((-20, 14), (-22, 10, 0), (12, 24)), "ArmL": (-70, 0, -10)},
          right={**puff((-20, 14), (-22, -10, 0), (12, -24)), "ArmR": (-70, 0, 10)}, up=puff((-10, 66), (18, 0, 0), (-18, 0)), slam=puff((-16, 24), (-30, 0, 0), (26, 0)),
          reach=puff((-58, 20), (26, 0, 0), (14, 12)), limp=puff((4, 4), (22, 12, 0), (10, 8)), roll=1.35, lift=0.9, drop=-0.15, k=0.9, legs=True),
    effects(Flee=(NO_SKID, [("dust", 14, None, "PAWS", 0.8), ("ring", 53, None, "MFEET", 0.7), ("dust", 53, None, "PAWS", 1.0)]), Struggle=((), [("alert", 24, None, "MHEAD", 0.8), ("sweat", 40, None, "MHEAD", 0.7)]),
            Power=((), [("ring", 31, None, "MFEET", 0.7)])),
    legs=("LegL", "LegR"), osc={"Head": (6, 6, 0, 2, 0.8), "Tail": (3, 0, 9, 1, 0.5), "ArmL": (4, 0, 0, 1, 0), "ArmR": (4, 0, 0, 1, 1.6)},
    drag={"Head": (0.9, 0.6), "ArmL": (0.5, 0.4), "ArmR": (0.5, 0.4)}, hinge=(0, 0, 1.0), around=("Motes",), spin={"Motes": 40}, distance=10.0, feet=feet(0.9, 0.9, 0.9))


# =================================================================== CRATER-GOLEM
def golem(l, r, head):
    """Bras (tangage, ouverture, avancée du poing) ; tangage < 0 = bras levé devant."""
    return dict(ArmL=(l[0], -l[1], 0), ArmR=(r[0], r[1], 0), FistL=(l[2], 0, 0), FistR=(r[2], 0, 0), Head=head)


def both(a, head):
    return golem(a, a, head)


add("CraterGolem", "crater_golem", {"Torso": None, "Head": "Torso", "ArmL": "Torso", "ArmR": "Torso", "FistL": "ArmL", "FistR": "ArmR"}, ("Torso", (0, -1.7, 3.1)), (0, -2.6, 8.8),
    dict(rot=(-3, 1, 0), Head=(5, 0, 0), **sym("Arm", -8, 5), FistL=(-10, 0, 0), FistR=(-10, 0, 0)),
    turned(story(guard=both((-34, 6, -30), (10, 0, -6)), open_=both((-14, 34, -16), (-14, 0, 6)), left=golem((-70, 0, -10), (-44, 14, -26), (8, 0, -14)), right=golem((-44, 14, -26), (-70, 0, -10), (8, 0, 14)),
                 up=both((-112, 12, -14), (-14, 0, 0)), slam=both((-46, 2, -12), (14, 0, 0)), reach=golem((-66, 8, -14), (-48, 12, -20), (-14, 0, 8)), limp=both((-20, 6, -8), (20, 6, 0)),
                 roll=0.6, lift=0.55, drop=-0.2, k=0.9, legs=True), 0.5),
    effects(Flee=(NO_SKID, [("dust", 14, None, "PAWS", 1.2), ("ring", 53, None, "MFEET", 1.3), ("dust", 53, None, "PAWS", 1.5)]),
            Struggle=({("sparks", "HOOK")}, [("impact", 27, None, "HOOK", 0.8), ("sparks", 28, None, "HOOK", 1.2), ("impact", 35, None, "HOOK", 0.9), ("sparks", 36, None, "HOOK", 1.4), ("ring", 52, None, "MFRONT", 1.4), ("dust", 52, None, "PAWS", 1.4)]),
            Power=((), [("ring", 31, None, "MFEET", 1.3), ("dust", 31, None, "PAWS", 1.5)])),
    legs=("LegL", "LegR"), osc={"Head": (1.5, 0, 2, 1, 0.4), "ArmL": (2, 1.5, 0, 1, 0), "ArmR": (2, -1.5, 0, 1, 0.8)}, drag={"Head": (0.25, 0.1), "ArmL": (0.35, 0.2), "ArmR": (0.35, 0.2)},
    hinge=(0, 0, 2.6), distance=15.5, back=8.0, feet=feet(2.0, 1.4, 1.0))


# =================================================================== CAMÉRA DES SECRETS
def track(z, y, low, high):
    """Caméra basse derrière le joueur. z : hauteur visée au repos, y : distance visée, low / high : visée abattu / dressé."""
    p = lambda dz=0.0, eye=(4.4, -9.6, 3.2), fov=60, roll=0, shake=0.0: dict(eye=eye, look=(0.6, y, z + dz), fov=(fov,), roll=(roll,), cshake=(shake,))  # noqa: E731
    r, near, far = p(), (3.9, -8.4, 2.8), (4.9, -11.2, 2.6)
    down, up = low - z, high - z
    pull = lambda n, k: [(0, "s", r), (round(n * 0.36), "o", p(-0.6 * k, (4.2, -9.2, 3.0), 60, 0, 0.35 * k)), (n, "s", r)]  # noqa: E731
    tired = p(down, (4.6, -10.4, 3.4), 60)
    return {
        "Launch": [(0, "s", p(1.5, (5.6, -11.5, 4.2), 58)), (25, "s", p(1.5, (5.2, -10.8, 3.8), 58)), (28, "o", p(1.5, shake=1.0)), (36, "s", p(up, far, 58, 0, 0.6)), (44, "s", p(up, far, 58, 0, 1.4)), (49, "i", p(down, shake=1.6)), (52, "o", r)],
        "Pull_1": pull, "Pull_2": pull, "Pull_3": pull,
        "Flee": [(0, "s", r), (15, "o", p(up * 0.7, far, 62, 0, 0.9)), (30, "s", p(up * 1.3, far, 64, 2, 0.8)), (43, "s", p(up, far, 63, -2, 0.8)), (53, "i", p(down, far, 62, 0, 2.4)), (66, "s", p(down * 0.5, shake=0.6)), (84, "s", r)],
        "Struggle": [(0, "s", r), (10, "s", p(0, roll=1.5, shake=0.5)), (18, "s", p(0, roll=-1.5, shake=0.5)), (28, "i", p(down * 0.4, near, 57, 0, 0.9)), (36, "i", p(down * 0.4, near, 57, 0, 1.0)), (45, "s", p(up, far, 58, 0, 0.6)), (52, "i", p(down, shake=2.2)), (61, "s", p(down * 0.5, shake=0.5)), (72, "s", r)],
        "Power": [(0, "s", r), (12, "s", p(0.8, near, 55)), (17, "s", p(1.0, (3.7, -8.0, 2.7), 53, 0, 0.8)), (23, "i", p(down * 0.4, far, 68, -3, 1.6)), (31, "i", p(down, far, 65, -3, 2.4)), (48, "o", p(down, far, 62, -1.5, 1.0)), (78, "s", tired)],
        "Exhausted": [(0, "s", tired), (45, "s", p(down - 0.5, (4.5, -10.2, 3.4), 60)), (90, "s", tired)],
    }


# =================================================================== FROSTFIRE-LICH : moitié givre, moitié flamme
LICH = 1.25  # agrandi de 25 % (25/12/2026) : déplacements et cotes en studs


def lich(armL, armR, head=(0, 0, 0), cape=0, staff=0, torso=0):
    """Bras : (tangage, ouverture) ; tangage < 0 = levé vers l'avant. Le bâton suit la main gauche."""
    return dict(ArmL=(armL[0], -armL[1], 0), ArmR=(armR[0], armR[1], 0), Head=head, Cape=(cape, 0, 0), Loin=(-cape * 0.4, 0, 0), Staff=(staff, 0, 0))


add("FrostfireLich", "frostfire_lich", {"Torso": None, "Head": "Torso", "Cape": "Torso", "Loin": "Torso", "ArmL": "Torso", "ArmR": "Torso", "Staff": "ArmL"}, ("Torso", (0, -5.4 * LICH, 12.5 * LICH)), (0, -6.5 * LICH, 18.5 * LICH),
    dict(rot=(-4, 0, 0), Head=(8, 0, 0)),
    turned(story(guard=lich((-16, 2), (-26, -4), (10, 0, -6), 8, 8), open_=lich((-34, 22), (-40, 30), (-8, 0, 6), -14, 16), left=lich((-46, -6), (-10, 12), (8, 6, -10), 8, 40), right=lich((-6, 10), (-66, -14), (8, -6, 10), 8, 4),
                 up=lich((-74, 10), (-84, 16), (-14, 0, 0), -16, 50), slam=lich((-22, 0), (-20, -6), (16, 0, 0), 22, 16), reach=lich((-36, -4), (-48, 0), (-14, 0, 6), 26, 22), limp=lich((-10, 0), (-6, -4), (22, 6, 0), -4, -2),
                 k=2.6 * LICH, lift=2.2 * LICH, roll=0.75, drop=-2.4 * LICH, legs=True), 0.35),
    giant_effects([("dust", 15, None, "PAWS", 3.4), ("quake", 15, None, "MFEET", 0.6), ("roar", 30, None, "MHEAD", 0.8), ("quake", 53, None, "MFRONT", 1.3), ("dust", 53, None, "PAWS", 3.6)],
                  [("roar", 39, None, "MHEAD", 1.2), ("quake", 49, None, "MFRONT", 0.9)]),
    legs=("LegL", "LegR"), osc={"Head": (1.5, 0, 1.5, 1, 0.4), "Cape": (4, 1.5, 0, 1, 0.9), "Loin": (3, 0, 0, 1, 1.4), "ArmL": (2, 0, 0, 1, 0), "ArmR": (3, 0, 0, 1, 1.6)},
    drag={"Head": (0.3, 0), "Cape": (0.8, 0.12), "Loin": (0.7, 0.1), "ArmR": (0.3, 0.05)}, hinge=(0, 0.6 * LICH, 7.0 * LICH), ground=("Disc",), spin={"Disc": 24}, distance=25.0 * LICH, feet=[(x * LICH, y * LICH, 0) for x, y in ((-4, -4), (4, -4), (-4, 3), (4, 3))],
    cam=track(11.5 * LICH, 25 * LICH, 8.5 * LICH, 15.0 * LICH))


# =================================================================== GALAXY-DRAGON : dragon-galaxie
def dragon(neck, head, tail, galaxy=0, **more):
    return dict(Neck=neck, Head=head, tail=tail, Galaxy=(galaxy, 0, 0), **more)


add("GalaxyDragon", "galaxy_dragon", {"Torso": None, "Neck": "Torso", "Head": "Neck", "Galaxy": "Torso", "Tail0": "Torso", "Tail1": "Tail0", "Tail2": "Tail1"}, ("Neck", (0, -6.6, 11.5)), (0, -11.5, 17.5),
    dict(rot=(-3, 0, 0), Neck=(2, 0, 0), Head=(-2, 0, 0)),
    turned(story(guard=dragon((10, 0, -6), (-10, 0, -6), (8, 14)), open_=dragon((-14, 0, 6), (-10, 0, 8), (-16, -18), -12), left=dragon((12, 6, 16), (-4, 8, 14), (4, -30)), right=dragon((12, -6, -16), (-4, -8, -14), (4, 30)),
                 up=dragon((-22, 0, 0), (-8, 0, 0), (-18, 0), -20, pawL=(1.2, 3.0), pawR=(1.0, 2.4)), slam=dragon((18, 0, 0), (-4, 0, 0), (16, 0), 14), reach=dragon((-12, 0, 8), (-14, 0, 8), (12, 16), -16), limp=dragon((20, 5, 5), (-8, 6, 4), (6, 12), 10),
                 k=2.8, lift=3.6, roll=0.7, drop=-2.0, legs=True), 0.4),
    giant_effects([("dust", 15, None, "PAWS", 4.0), ("quake", 15, None, "MFEET", 0.7), ("roar", 30, None, "MHEAD", 0.8), ("quake", 53, None, "MFRONT", 1.3), ("dust", 53, None, "PAWS", 4.0)],
                  [("roar", 39, None, "MHEAD", 1.2), ("quake", 49, None, "MFRONT", 1.0), ("dust", 49, None, "PAWS", 3.2)]),
    legs=LEGS4, chains={"tail": TAIL3}, osc={"Neck": (1.5, 0, 2, 1, 0), "Head": (2, 0, 2, 1, 0.6), "Galaxy": (6, 4, 0, 1, 0.3), **{b: (2, 0, 4, 1, 0.8 * i) for i, b in enumerate(TAIL3)}},
    drag={"Neck": (0.3, 0.05), "Head": (0.35, 0.05)}, hinge=(0, 1.0, 5.0), around=("Comets",), spin={"Comets": 34}, distance=26.0, cam=track(10.5, 26, 7.0, 16.0))
