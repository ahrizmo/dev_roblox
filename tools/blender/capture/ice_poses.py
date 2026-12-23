"""Poses clés des monstres des Montagnes glacées qui ont leurs propres clips (conventions : creature.py).

Snowball-Penguin : boule de neige qui bat des ailerons et se dandine.   Frost-Corsair : il brandit son pistolet et résiste, cape au vent.
Aurora-Phoenix : Secret, à taille réelle, avec sa propre caméra.
Frost-Fox et Glacier-Mammoth reprennent les clips des quadrupèdes. Déroulé et vocabulaire : void_poses.story.
"""

from creature import add, effects, sym
from secret import effects as giant_effects
from upper_poses import track, turned
from void_poses import NO_SKID, feet, story


# =================================================================== SNOWBALL-PENGUIN
def penguin(wing, head=(0, 0, 0), tail=0, **more):
    """Ailerons : (tangage, ouverture, avancée)."""
    return dict(Head=head, Tail=(tail, 0, 0), **sym("Wing", *wing), **more)


add("SnowballPenguin", "snowball_penguin", {"Torso": None, "Head": "Torso", "WingL": "Torso", "WingR": "Torso", "Tail": "Torso"}, ("Torso", (0, -1.95, 1.3)), (0, -1.8, 2.8),
    dict(rot=(-3, 2, 0), Head=(3, 0, 0), **sym("Wing", 0, 6, 0)),
    story(guard=penguin((-10, 10, 14), (6, 0, -8), 8), open_=penguin((0, 62, 0), (-6, 0, 10), -14), left={**penguin((0, 20, 0), (4, 6, -14)), "WingL": (-40, -30, -50)},
          right={**penguin((0, 20, 0), (4, -6, 14)), "WingR": (-40, 30, 50)}, up=penguin((-20, 88, 10), (-7, 0, 0), -20), slam=penguin((10, 4, 0), (7, 0, 0), 20), reach=penguin((-50, 40, 24), (-6, 0, 8), 14),
          limp=penguin((12, 22, 0), (6, 6, 0), -8), roll=1.15, lift=0.8, drop=-0.15, k=0.8, legs=True, flap=1.5),
    effects(Flee=(NO_SKID, [("dust", 14, None, "PAWS", 0.8), ("ring", 53, None, "MFEET", 0.7), ("dust", 53, None, "PAWS", 1.0)]), Struggle=((), [("alert", 24, None, "MHEAD", 0.9), ("sweat", 40, None, "MHEAD", 0.8)]),
            Power=((), [("ring", 31, None, "MFEET", 0.8)])),
    legs=("LegL", "LegR"), osc={"Head": (1.5, 1.5, 0, 1, 0.4), "WingL": (0, -10, 0, 3, 0), "WingR": (0, 10, 0, 3, 0), "Tail": (4, 0, 0, 1, 0.6)},
    drag={"Head": (0.15, 0.05), "WingL": (0.5, 0.3), "WingR": (0.5, 0.3), "Tail": (0.4, 0.1)}, hinge=(0, 0, 0.6), distance=10.5, feet=feet(0.8, 1.0, 0.6))


# =================================================================== FROST-CORSAIR
def corsair(armL, armR, head=(0, 0, 0), cape=0, **more):
    """Bras : (tangage, ouverture) ; tangage < 0 = levé vers l'avant. Le droit tient le pistolet, déjà pointé au repos."""
    return dict(ArmL=(armL[0], -armL[1], 0), ArmR=(armR[0], armR[1], 0), Head=head, Cape=(cape, 0, 0), **more)


add("FrostCorsair", "frost_corsair", {"Torso": None, "Head": "Torso", "Cape": "Torso", "ArmL": "Torso", "ArmR": "Torso"}, ("Torso", (0, -1.15, 3.5)), (0, -1.4, 5.8),
    dict(rot=(-4, 1, 0), Head=(5, 0, 0), ArmL=(-10, -6, 0), ArmR=(4, 4, 0)),
    turned(story(guard=corsair((-52, 4), (12, -4), (8, 0, -8), 14), open_=corsair((-30, 52), (-26, 34), (-10, 0, 8), 34), left=corsair((-92, -10), (16, 12), (6, 8, -12), 20), right=corsair((-20, 16), (-34, -14), (6, -8, 12), 20),
                 up=corsair((-128, 18), (-74, 12), (-14, 0, 0), 30), slam=corsair((-34, 0), (18, -4), (14, 0, 0), -4), reach=corsair((-84, 4), (-10, 6), (-14, 0, 6), 40), limp=corsair((-4, 6), (34, 4), (18, 8, 4), -4),
                 k=1.2, lift=1.2, roll=0.95, drop=-0.35, legs=True), 0.8),
    effects(Struggle=({("sparks", "HOOK")}, [("impact", 27, None, "HOOK", 0.8), ("sparks", 28, None, "HOOK", 1.3), ("impact", 35, None, "HOOK", 0.9), ("sparks", 36, None, "HOOK", 1.5), ("ring", 52, None, "MFRONT", 1.2)]),
            Flee=((), [("ring", 53, None, "MFEET", 1.0), ("dust", 53, None, "PAWS", 1.3)]), Power=((), [("ring", 31, None, "MFEET", 1.2), ("dust", 31, None, "PAWS", 1.4)])),
    legs=("LegL", "LegR"), osc={"Head": (1.5, 1, 1, 1, 0.4), "Cape": (6, 2, 0, 1, 0.9), "ArmL": (3, 0, 0, 1, 0), "ArmR": (2, 0, 0, 1, 1.4)},
    drag={"Head": (0.3, 0.05), "Cape": (0.9, 0.3), "ArmL": (0.5, 0.2), "ArmR": (0.3, 0.1)}, hinge=(0, 0, 2.0), distance=13.5, back=2.5, feet=feet(1.0, 0.9, 0.9))


# =================================================================== AURORA-PHOENIX
def phoenix(wing, head, tail, legs=0, **more):
    """Ailes : (tangage, ouverture, avancée), levées au repos ; ouverture < 0 = rabattues. Pattes : elles pendent en vol."""
    return dict(Head=head, tail=tail, Legs=(legs, 0, 0), **sym("Wing", *wing), **more)


add("AuroraPhoenix", "aurora_phoenix", {"Torso": None, "Head": "Torso", "WingL": "Torso", "WingR": "Torso", "Legs": "Torso", "Tail0": "Torso", "Tail1": "Tail0"}, ("Torso", (0, -5.0, 10.5)), (0, -6.0, 16.8),
    dict(rot=(-3, 0, 0), Head=(4, 0, 0)),
    turned(story(guard=phoenix((0, -22, 16), (12, 0, -8), (8, 12), 4), open_=phoenix((-6, -46, 0), (-10, 0, 8), (-14, -16), 18), left=phoenix((0, -12, 30), (10, 8, 16), (4, -26), 6), right=phoenix((0, -30, 20), (10, -8, -16), (4, 26), 6),
                 up=phoenix((-8, 12, -8), (-16, 0, 0), (-18, 0), 26), slam=phoenix((8, -72, 18), (18, 0, 0), (12, 0), -4), reach=phoenix((-4, -40, 34), (-16, 0, 8), (12, 16), 22), limp=phoenix((12, -66, 6), (22, 8, 6), (-4, 10), 0),
                 k=2.6, lift=4.6, roll=0.75, drop=-0.4, flap=1.6), 0.4),
    giant_effects([("dust", 15, None, "PAWS", 3.4), ("quake", 15, None, "MFEET", 0.5), ("roar", 30, None, "MHEAD", 0.9), ("quake", 53, None, "MFRONT", 1.2), ("dust", 53, None, "PAWS", 3.6)],
                  [("roar", 39, None, "MHEAD", 1.2), ("quake", 49, None, "MFRONT", 0.9), ("dust", 49, None, "PAWS", 3.0)]),
    chains={"tail": ["Tail0", "Tail1"]}, osc={"Head": (1.5, 0, 2, 1, 0.5), "WingL": (0, -7, 2, 1, 0), "WingR": (0, 7, -2, 1, 0), "Tail0": (3, 0, 4, 1, 0.6), "Tail1": (4, 0, 6, 1, 1.4)},
    drag={"Head": (0.3, 0.05), "WingL": (0.5, 0.2), "WingR": (0.5, 0.2)}, hinge=(0, 0.5, 5.0), around=("Motes",), spin={"Motes": 26}, distance=25.0, feet=[(-3, -3, 0), (3, -3, 0), (-3, 3, 0), (3, 3, 0)],
    cam=track(11.5, 25, 8.0, 15.5))


# =================================================================== SNOW-SEAL
def seal(fin, head=(0, 0, 0), tail=0, **more):
    """Nageoires avant : (tangage, ouverture, avancée) ; elle rebondit sur le ventre."""
    return dict(Head=head, Tail=(tail, 0, 0), **sym("Arm", *fin), **more)


add("SnowSeal", "snow_seal", {"Torso": None, "Head": "Torso", "ArmL": "Torso", "ArmR": "Torso", "Tail": "Torso"}, ("Torso", (0, -1.0, 1.2)), (0, -2.8, 2.2),
    dict(rot=(-3, 2, 0), Head=(3, 0, 0)),
    story(guard=seal((0, 4, 22), (8, 0, -8), -10), open_=seal((0, 44, 0), (-14, 0, 10), 22), left={**seal((0, 16, 0), (6, 8, -16), 12), "ArmL": (0, -34, -40)},
          right={**seal((0, 16, 0), (6, -8, 16), 12), "ArmR": (0, 34, 40)}, up=seal((0, 58, 10), (-22, 0, 0), 30), slam=seal((0, 2, 8), (12, 0, 0), -14), reach=seal((0, 26, 40), (-16, 0, 8), 18),
          limp=seal((0, 6, -20), (10, 6, 0), 0), roll=1.05, lift=0.7, drop=-0.05, k=0.85, flap=1.5),
    effects(Flee=(NO_SKID, [("dust", 14, None, "PAWS", 0.8), ("ring", 53, None, "MFEET", 0.8), ("dust", 53, None, "PAWS", 1.1)]), Struggle=((), [("alert", 24, None, "MHEAD", 0.9), ("sweat", 40, None, "MHEAD", 0.8)]),
            Power=((), [("ring", 31, None, "MFEET", 0.8), ("dust", 31, None, "PAWS", 0.9)])),
    osc={"Head": (1.5, 1.5, 0, 1, 0.4), "ArmL": (0, -9, 0, 3, 0), "ArmR": (0, 9, 0, 3, 0), "Tail": (6, 0, 4, 1, 0.6)},
    drag={"Head": (0.2, 0.1), "ArmL": (0.5, 0.3), "ArmR": (0.5, 0.3), "Tail": (0.5, 0.2)}, hinge=(0, 0, 0.7), distance=11.0, feet=feet(1.3, 1.6, 1.8))


# =================================================================== FROST-YETI
def yeti(l, r, head, tail=0):
    """Bras : (tangage, ouverture) ; tangage < 0 = levé vers l'avant."""
    return dict(ArmL=(l[0], -l[1], 0), ArmR=(r[0], r[1], 0), Head=head, Tail=(tail, 0, 0))


add("FrostYeti", "frost_yeti", {"Torso": None, "Head": "Torso", "ArmL": "Torso", "ArmR": "Torso", "Tail": "Torso"}, ("Torso", (0, -2.0, 2.9)), (0, -2.2, 5.0),
    dict(rot=(-4, 1, 0), Head=(4, 0, 0), ArmL=(-10, -6, 0), ArmR=(-10, 6, 0)),
    turned(story(guard=yeti((-42, 4), (-42, 4), (8, 0, -8), 10), open_=yeti((-24, 46), (-24, 46), (-10, 0, 8), -14), left=yeti((-88, -8), (-34, 20), (6, 8, -12), 16), right=yeti((-34, 20), (-88, -8), (6, -8, 12), 16),
                 up=yeti((-140, 16), (-140, 16), (-14, 0, 0), -22), slam=yeti((-40, 0), (-40, 0), (12, 0, 0), 22), reach=yeti((-80, 2), (-64, 8), (-14, 0, 6), 16), limp=yeti((-6, 4), (-6, 4), (16, 8, 4), -4),
                 k=1.1, lift=1.0, roll=0.85, drop=-0.3, legs=True), 0.7),
    effects(Struggle=({("sparks", "HOOK")}, [("impact", 27, None, "HOOK", 0.8), ("sparks", 28, None, "HOOK", 1.2), ("impact", 35, None, "HOOK", 0.9), ("sparks", 36, None, "HOOK", 1.4), ("ring", 52, None, "MFRONT", 1.3), ("dust", 52, None, "PAWS", 1.3)]),
            Flee=((), [("ring", 53, None, "MFEET", 1.1), ("dust", 53, None, "PAWS", 1.4)]), Power=((), [("ring", 31, None, "MFEET", 1.2), ("dust", 31, None, "PAWS", 1.4)])),
    legs=("LegL", "LegR"), osc={"Head": (1.5, 1, 1, 1, 0.4), "ArmL": (3, 1.5, 0, 1, 0), "ArmR": (3, -1.5, 0, 1, 1.2), "Tail": (5, 0, 5, 1, 0.8)},
    drag={"Head": (0.3, 0.05), "ArmL": (0.45, 0.2), "ArmR": (0.45, 0.2), "Tail": (0.6, 0.3)}, hinge=(0, 0, 1.9), around=("Motes",), spin={"Motes": 30}, distance=13.5, back=2.5, feet=feet(1.4, 1.1, 1.0))
