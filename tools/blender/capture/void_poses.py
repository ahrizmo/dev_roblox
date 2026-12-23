"""Poses clés des monstres de la Dimension mystérieuse (conventions : creature.py). Ils flottent : à bout de forces, ils tombent.

Void-Larva : boule du vide, bélier de la tête, flamme soufflée.       Void-Sentinel : ses poings détachés martèlent le sol.
Rift-Mantis : deux coups de faux sur le câble, bond sur ses pattes.    Cipher-Leviathan : serpent ailé, coup de tête du monolithe.
Void-Sovereign : quatre mains et quatre orbes, il écrase le sol puis perd sa couronne de lumière.

Même déroulé pour les cinq (`story`) ; le caractère vient de leur vocabulaire de gestes :
  guard retenu | open déployé | left / right coup sur le câble | up arme | slam abat | reach arraché vers le joueur | limp épuisé
"""

from creature import add, clips, effects, sym, w

LEGS = ("LegFL", "LegFR", "LegBL", "LegBR")


def story(guard, open_, left, right, up, slam, reach, limp, *, k=1.0, lift=1.0, roll=1.0, drop=-0.6, legs=False, flap=1.0):
    """k : déplacements, lift : hauteur des envols, roll : inclinaisons, drop : chute quand il est épuisé."""

    def at(x, y, z, a, b, c, v, **more):
        p = dict(pos=(x * k, y * k, z), rot=(a * roll, b * roll, c), **v)
        if legs and z < 0.3:  # les pattes restent un peu en arrière du corps
            p["ppos"] = (x * k * 0.8, y * k * 0.7)
        return {**p, **more}

    def make(m):
        tired = at(0, -0.3, drop, 12, 4, 0, limp, shake=(0.08,), rate=(0.6,), osc=(0.5,))
        fly = dict(osc=(2.5 * flap,), rate=(2.4,))
        flee = [(0, "s", {}), (9, "s", at(0, 0.1, 0, 10, 0, 40, guard)), (15, "o", at(0.8, 1.2, 1.0 * lift, -10, 0, 100, open_, **fly)),
                (22, "o", at(1.4, 2.1, 1.7 * lift, -14, -8, 140, open_, shake=(0.5,), **fly)), (32, "s", at(1.8, 2.6, 2.1 * lift, -17, 11, 160, guard, shake=(0.8,), **fly)),
                (43, "s", at(1.6, 2.2, 1.8 * lift, -8, -13, 140, open_, shake=(0.9,), **fly)), (53, "i", at(0.9, 1.0, 0, 15, 9, 40, slam, shake=(0.9,))),
                (62, "s", at(0.5, 0.6, 0.15, 7, -7, 14, guard, shake=(0.5,))), (72, "s", at(0.15, 0.4, 0.1, -8, 3, 0, open_)), (84, "s", {})]
        struggle = [(0, "s", {}), (7, "s", at(-0.3, 0.4, 0.15, -6, 11, -20, right, shake=(0.6,))), (13, "s", at(0.3, 0.4, 0.15, -6, -11, 20, left, shake=(0.6,))),
                    (19, "s", at(-0.2, 0.4, 0.1, -6, 8, -14, right, shake=(0.6,))), (24, "s", at(0, 0.7, 0.35, -14, 0, 0, up)), (28, "i", at(0, 0.15, 0, 13, 4, 8, left)),
                    (32, "o", at(0, 0.6, 0.3, -11, 0, 0, up)), (36, "i", at(0, 0.1, 0, 14, -4, -8, right)), (45, "o", at(0, 0.9, 1.5 * lift, -20, 0, 0, up, shake=(0.5,))),
                    (52, "i", at(0, 0.5, 0, 17, 0, 0, slam, shake=(1.1,))), (61, "s", at(0, 0.5, 0.1, 3, 0, 0, guard)), (72, "s", {})]
        power = [(0, "s", {}), (12, "s", at(0, 0.9, 0.1, -14, 4, 0, guard, shake=(0.6,))), (17, "s", at(0, 1.05, 0.1, -18, 5, 0, open_, shake=(1.3,))),
                 (23, "i", at(0, -1.0, 0.8 * lift, 13, 7, 0, reach, shake=(0.9,), osc=(2,))), (31, "i", at(0, -1.5, 0, 20, -6, -4, reach, shake=(1.3,))),
                 (48, "s", at(0, -1.7, drop * 0.5, 18, 6, 5, reach, shake=(1.4,))), (62, "s", at(0, -0.8, drop * 0.7, 6, -4, 0, guard, shake=(0.6,))), (78, "s", tired)]
        return clips(
            m,
            calm=dict(rot=(0, 0, -14)), alert=at(0, 0.1, 0, -5, 0, -8, guard),
            hit=at(0, 0.7, 0.6 * lift, -20, 6, -6, open_, shake=(0.8,)), snag=at(0, 0.5, 0, 10, -4, 3, guard),
            back=at(0, 0.95, 0.1, -13, 5, 8, guard), drag=at(0, -0.65, 0, 12, -5, -8, reach), hold=at(0, 0.1, 0.05, -7, -5, 3, open_),
            flee=flee, struggle=struggle, power=power, tired=tired,
            rest=(dict(rot=(8 * roll, 3, 0)), dict(pos=(0, -0.65 * k, drop), rot=(15 * roll, -4, -4)), dict(rot=(15 * roll, -3, 0)), dict(pos=(0, 0.1, drop * 0.4), rot=(-4, 4, 0), **guard), dict(pos=(0, -0.45 * k, drop), rot=(14 * roll, 4, 0))),
        )

    return make


def feet(x, y, back):
    return [(-x, -y, 0), (x, -y, 0), (-x, back, 0), (x, back, 0)]


AIR = [("ring", 14, None, "MFEET", 0.7), ("ring", 53, None, "MFEET", 0.9), ("dust", 53, None, "PAWS", 1.1)]
NO_SKID = {("skid", "PAWS"), ("dust", "PAWS")}
TAIL4, TAIL5 = [f"Tail{i}" for i in range(4)], [f"Tail{i}" for i in range(5)]

# =================================================================== VOID-LARVA
add("VoidLarva", "void_larva", {"Torso": None, "Head": "Torso", "Flame": "Head", "Tail0": "Torso", **{f"Tail{i}": f"Tail{i - 1}" for i in range(1, 4)}}, ("Head", (0, -1.4, 1.5)), (0, -1.5, 2.0),
    dict(rot=(-6, 2, 0), Head=(4, 0, 0)),
    story(guard=dict(Head=(10, 0, -4), Flame=(-12, 0, 0), tail=(-14, 8)), open_=dict(Head=(-12, 5, 0), Flame=(14, 0, 0), tail=(24, -10)), left=dict(Head=(16, 10, 10), Flame=(-26, 0, 0), tail=(20, 26)),
          right=dict(Head=(16, -10, -10), Flame=(-26, 0, 0), tail=(20, -26)), up=dict(Head=(-20, 0, 0), Flame=(16, 0, 0), tail=(-22, 0)), slam=dict(Head=(20, 0, 0), Flame=(-34, 0, 0), tail=(34, 0)),
          reach=dict(Head=(-14, 0, 6), Flame=(26, 0, 0), tail=(16, 12)), limp=dict(Head=(16, 7, 0), Flame=(24, 10, 0), tail=(12, 8)), roll=1.25, lift=1.1, drop=-0.35, k=0.95),
    effects(Flee=(NO_SKID, AIR), Struggle=((), [("alert", 24, None, "MHEAD", 0.8)]), Power=((), [("ring", 31, None, "MFEET", 0.8)])),
    chains={"tail": TAIL4}, osc={"Head": (2, 1.5, 0, 1, 0.4), "Flame": (6, 6, 0, 2, 0.8), **{b: (3, 0, 4, 1, 0.6 * i) for i, b in enumerate(TAIL4)}}, drag={"Head": (0.4, 0.2), "Flame": (1.0, 0.8)},
    hinge=(0, 0, 1.4), around=("Motes",), spin={"Motes": 40}, distance=10.0, feet=feet(1.0, 0.9, 1.2))

# =================================================================== VOID-SENTINEL
FIST = dict(FistLAt=(0, 0, 0), FistRAt=(0, 0, 0))


def fists(l, r, pitch=0, **more):
    """Déplacement de chaque poing (vers l'extérieur, vers l'avant, vers le haut)."""
    return dict(FistLAt=(l[0], -l[1], l[2]), FistRAt=(-r[0], -r[1], r[2]), FistL=(pitch, 0, 0), FistR=(pitch, 0, 0), **more)


add("VoidSentinel", "void_sentinel", {"Torso": None, "Head": "Torso", "FistL": "Torso", "FistR": "Torso"}, ("Torso", (0, -1.5, 3.2)), (0, -1.4, 5.6),
    dict(rot=(-4, 2, 0), Head=(4, 0, 0)),
    story(guard=fists((-0.3, 0.7, 0.3), (-0.3, 0.7, 0.3), Head=(8, 0, -6)), open_=fists((0.6, 0.1, 0.7), (0.6, 0.1, 0.7), -12, Head=(-10, 0, 6)), left=fists((-0.6, 2.1, -0.3), (0.2, -0.3, 0.5), 10, Head=(6, 0, -14)),
          right=fists((0.2, -0.3, 0.5), (-0.6, 2.1, -0.3), 10, Head=(6, 0, 14)), up=fists((0, 0.3, 1.7), (0, 0.3, 1.7), -20, Head=(-10, 0, 0)), slam=fists((-0.1, 1.5, -1.2), (-0.1, 1.5, -1.2), 14, Head=(12, 0, 0)),
          reach=fists((-0.3, 1.8, 0.2), (0.1, 1.5, 0.5), 4, Head=(-14, 0, 8)), limp=fists((0.2, 0.2, -0.9), (0.2, 0.4, -0.9), 12, Head=(18, 6, 0)), roll=0.8, lift=0.9, drop=-0.5),
    effects(Flee=(NO_SKID, AIR + [("impact", 53, None, "HOOK", 0.6)]), Struggle=({("sparks", "HOOK")}, [("impact", 27, None, "HOOK", 0.8), ("sparks", 28, None, "HOOK", 1.0), ("impact", 35, None, "HOOK", 0.9), ("sparks", 36, None, "HOOK", 1.2), ("ring", 52, None, "MFRONT", 1.1)]),
            Power=((), [("ring", 31, None, "MFEET", 1.1), ("dust", 31, None, "PAWS", 1.3)])),
    osc={"Head": (1.5, 0, 2, 1, 0.4), "FistL": (4, 3, 0, 1, 0), "FistR": (4, -3, 0, 1, 1.6)}, drag={"Head": (0.3, 0.1), "FistL": (0.6, 0.3), "FistR": (0.6, 0.3)}, more=FIST,
    hinge=(0, 0, 2.5), around=("Rocks",), spin={"Rocks": 28}, distance=12.0, back=2.0, feet=feet(1.6, 1.2, 1.4))


# =================================================================== RIFT-MANTIS
def mantis(l, r, body=0, head=(0, 0, 0), ring=0):
    """Faux : (tangage, vers l'intérieur) ; tangage > 0 = elle s'abat."""
    return dict(ArmL=(l[0], 0, -l[1]), ArmR=(r[0], 0, r[1]), Head=head, Abdomen=(body, 0, 0), Ring=(0, ring, 0))


add("RiftMantis", "rift_mantis", {"Torso": None, "Head": "Torso", "Abdomen": "Torso", "Ring": "Torso", "ArmL": "Torso", "ArmR": "Torso"}, ("Torso", (0, -1.0, 4.2)), (0, -1.6, 6.4),
    dict(rot=(-3, 1, 0), Head=(5, 0, 0), ArmL=(-4, 0, 0), ArmR=(-4, 0, 0)),
    story(guard=mantis((-14, 14), (-14, 14), body=8, head=(8, 0, -8)), open_=mantis((-26, -26), (-26, -26), body=-14, head=(-12, 0, 8), ring=25), left=mantis((38, 22), (-22, -8), body=4, head=(8, 8, -10), ring=-20),
          right=mantis((-22, -8), (38, 22), body=4, head=(8, -8, 10), ring=20), up=mantis((-40, 0), (-40, 0), body=-12, head=(-8, 0, 0)), slam=mantis((36, 6), (36, 6), body=14, head=(12, 0, 0), ring=30),
          reach=mantis((14, 0), (8, 6), body=18, head=(-18, 0, 8), ring=-25), limp=mantis((24, -8), (30, -4), body=-8, head=(20, 10, 0), ring=-12), roll=0.7, lift=0.9, drop=-0.55, legs=True, k=0.95),
    effects(Struggle=({("sparks", "HOOK")}, [("strokes", 27, None, "HOOK", 0.7), ("sparks", 28, None, "HOOK", 1.3), ("strokes", 35, None, "HOOK", 0.8), ("sparks", 36, None, "HOOK", 1.5), ("ring", 52, None, "MFRONT", 0.8)]),
            Flee=((), [("ring", 14, None, "MFEET", 0.7), ("ring", 53, None, "MFEET", 0.9)]), Power=((), [("ring", 31, None, "MFEET", 0.9)])),
    legs=LEGS, osc={"Head": (2, 0, 3, 1, 0.4), "Abdomen": (3, 0, 4, 1, 0.8), "Ring": (0, 7, 0, 1, 0), "ArmL": (3, 0, 0, 1, 0), "ArmR": (3, 0, 0, 1, 1.5)},
    drag={"Head": (0.35, 0.1), "Abdomen": (0.6, 0.4), "ArmL": (0.4, 0.2), "ArmR": (0.4, 0.2)}, hinge=(0, 0.3, 3.0), distance=13.0, back=3.0)


# =================================================================== CIPHER-LEVIATHAN
def serpent(head, tail, wing, fwd=0, chain=0):
    return dict(Head=head, tail=tail, Chain=(chain, 0, 0), **sym("Wing", 0, wing, fwd))


add("CipherLeviathan", "cipher_leviathan", {"Torso": None, "Head": "Torso", "WingL": "Torso", "WingR": "Torso", "Chain": "Torso", "Tail0": "Torso", **{f"Tail{i}": f"Tail{i - 1}" for i in range(1, 5)}}, ("Torso", (0, -5.0, 4.6)), (0, -5.1, 7.8),
    dict(rot=(-4, 1, 0), Head=(5, 0, 0)),
    story(guard=serpent((8, 0, -6), (10, 16), -14, -8), open_=serpent((-14, 0, 6), (-16, -18), 34, 8, 8), left=serpent((14, 10, 12), (6, -34), 16, 10, -10), right=serpent((14, -10, -12), (6, 34), 16, 10, -10),
          up=serpent((-20, 0, 0), (-22, 0), 40, 14, 12), slam=serpent((22, 0, 0), (16, 0), -24, 12, -16), reach=serpent((-16, 0, 8), (12, 14), 20, -26, 18), limp=serpent((20, 7, 0), (4, 12), -34, -16, -6),
          roll=0.6, lift=0.9, drop=-0.25, flap=1.3),
    effects(Flee=(NO_SKID, AIR + [("feathers", 22, None, "MBODY", 0.8), ("feathers", 34, None, "MBODY", 0.8)]), Struggle=((), [("impact", 27, None, "HOOK", 0.7), ("impact", 35, None, "HOOK", 0.8), ("ring", 52, None, "MFRONT", 1.1)]),
            Power=((), [("feathers", 23, None, "MBODY", 1.0), ("ring", 31, None, "MFRONT", 1.1)])),
    chains={"tail": TAIL5}, osc={"Head": (2, 0, 2, 1, 0.4), "WingL": (0, -6, 0, 2, 0), "WingR": (0, 6, 0, 2, 0), "Chain": (5, 0, 0, 1, 0.8), **{b: (2, 0, 4, 1, 0.7 * i) for i, b in enumerate(TAIL5)}},
    drag={"Head": (0.3, 0.1), "WingL": (0.3, 0.1), "WingR": (0.3, 0.1), "Chain": (0.8, 0.5)}, hinge=(0, -0.6, 3.0), distance=17.0, back=7.0, feet=[(-1.4, -4.4, 0), (1.4, -4.4, 0), (-1.2, 0.8, 0), (1.2, 0.8, 0)])


# =================================================================== VOID-SOVEREIGN
def four(arm, hand, orb, head, halo=0):
    """arm : (tangage, ouverture) ; hand et orb : (vers l'extérieur, vers l'avant, vers le haut), ou une paire (gauche, droite)."""
    pair = lambda v: v if isinstance(v[0], tuple) else (v, v)  # noqa: E731
    (al, ar), (hl, hr), (ol, or_) = pair(arm), pair(hand), pair(orb)
    out = dict(Head=head, Halo=(0, halo, 0), ArmL=(al[0], -al[1], 0), ArmR=(ar[0], ar[1], 0))
    for s, x, h, o in (("L", 1, hl, ol), ("R", -1, hr, or_)):
        out[f"Hand{s}At"] = (x * h[0], -h[1], h[2])
        out[f"OrbA{s}At"], out[f"OrbB{s}At"] = (x * o[0], -o[1], o[2]), (x * o[0] * 0.8, -o[1] * 0.8, o[2] * 1.1)
    return out


MORE = {f"{b}{s}At": (0, 0, 0) for b in ("Hand", "OrbA", "OrbB") for s in "LR"}
add("VoidSovereign", "void_sovereign", {"Torso": None, "Head": "Torso", "Halo": "Torso", "ArmL": "Torso", "ArmR": "Torso", **{f"{b}{s}": "Torso" for b in ("Hand", "OrbA", "OrbB") for s in "LR"}}, ("Torso", (0, -1.9, 4.6)), (0, -2.0, 7.2),
    dict(rot=(-4, 1, 0), Head=(5, 0, 0)),
    story(guard=four((-14, -6), (-0.3, 0.7, 0), (-0.5, 0.6, 0.2), (8, 0, -6), 12), open_=four((-22, 26), (0.5, 0, 0.6), (0.8, -0.2, 1.0), (-12, 0, 8), -25), left=four(((-54, 0), (8, 14)), ((-0.6, 2.2, -0.3), (0.3, -0.3, 0.4)), ((-1.0, 2.6, -0.4), (0.4, 0, 0.6)), (8, 6, -10), 25),
          right=four(((8, 14), (-54, 0)), ((0.3, -0.3, 0.4), (-0.6, 2.2, -0.3)), ((0.4, 0, 0.6), (-1.0, 2.6, -0.4)), (8, -6, 10), -25), up=four((-40, 30), (0, 0.4, 1.4), (0, 0.4, 2.0), (-12, 0, 0), 30), slam=four((-30, 4), (0.1, 1.6, -1.4), (0, 1.8, -1.8), (12, 0, 0), -30),
          reach=four((-58, 8), (-0.2, 1.8, 0.2), (0.3, 1.6, 0.4), (-16, 0, 8), 20), limp=four((10, 4), (0.2, 0.3, -1.3), (0.3, 0.4, -1.9), (20, 7, 0), -10), roll=0.7, lift=0.8, drop=-0.5),
    effects(Flee=(NO_SKID, AIR), Struggle=({("sparks", "HOOK")}, [("impact", 27, None, "HOOK", 0.8), ("bolts", 27, 40, "CABLE", 1.0), ("sparks", 28, None, "HOOK", 1.2), ("impact", 35, None, "HOOK", 0.9), ("sparks", 36, None, "HOOK", 1.4), ("ring", 52, None, "MFRONT", 1.4)]),
            Power=((), [("ring", 31, None, "MFEET", 1.4), ("dust", 31, None, "PAWS", 1.4)])),
    osc={"Head": (1.5, 0, 2, 1, 0.4), "Halo": (0, 8, 0, 1, 0), "ArmL": (4, 3, 0, 1, 0), "ArmR": (4, -3, 0, 1, 1.4), "HandL": (3, 4, 0, 1, 0.8), "HandR": (3, -4, 0, 1, 2.0)},
    drag={"Head": (0.3, 0.1), "ArmL": (0.4, 0.3), "ArmR": (0.4, 0.3), "Halo": (0.2, 0)}, more=MORE, hinge=(0, 0, 3.2), around=("Swirl", "Motes"), spin={"Swirl": 60, "Motes": -30},
    distance=14.0, back=5.5, feet=feet(1.6, 1.4, 1.4))

# =================================================================== ECHO-JELLY
JELLY = ("TentFL", "TentFR", "TentBL", "TentBR")


def jelly(curl, twist=0, head=(0, 0, 0)):
    """Tentacules : curl > 0 = écartés en corolle, < 0 = ramenés sous la cloche ; twist les fait tourner ensemble."""
    out = dict(Head=head)
    for b in JELLY:
        fx, sx = (1 if b[4] == "F" else -1), (1 if b[5] == "L" else -1)
        out[b] = (-curl * fx + twist, -curl * 0.6 * sx, 0)
    return out


add("EchoJelly", "echo_jelly", {"Torso": None, "Head": "Torso", **{b: "Torso" for b in JELLY}}, ("Head", (0, -1.7, 2.4)), (0, -1.9, 2.9),
    dict(rot=(-5, 2, 0)),
    story(guard=jelly(-14, 0, (4, 0, -4)), open_=jelly(38, 0, (-5, 0, 5)), left=jelly(16, 26, (6, 4, 8)), right=jelly(16, -26, (6, -4, -8)), up=jelly(-22, 0, (-7, 0, 0)), slam=jelly(46, 0, (7, 0, 0)),
          reach=jelly(10, -34, (-6, 0, 4)), limp=jelly(24, 10, (6, 4, 0)), roll=1.2, lift=1.2, drop=-0.3, k=0.95),
    effects(Flee=(NO_SKID, AIR), Struggle=((), [("alert", 24, None, "MHEAD", 0.8), ("ring", 52, None, "MFEET", 0.9)]), Power=((), [("ring", 31, None, "MFEET", 0.8)])),
    osc={"Head": (1.5, 1, 0, 1, 0.4), **{b: (6, 4, 0, 1, 0.9 * i) for i, b in enumerate(JELLY)}}, drag={"Head": (0.15, 0.1), **{b: (1.0, 0.8) for b in JELLY}},
    hinge=(0, 0, 2.2), distance=10.5, feet=feet(1.2, 1.2, 1.2))
