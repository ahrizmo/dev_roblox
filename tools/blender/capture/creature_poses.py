"""Poses clés des 9 monstres aux formes particulières (conventions : creature.py). Chacun a son caractère :

Falotin : maison-champignon qui sautille et culbute.          Sand-Puff : tire à la corde avec ses petits bras, freine sur les fesses.
Grimopaille : riposte avec son grimoire, puis le perd.         Dune-Scarab : finit renversé sur sa carapace.
Sun-Scarab : s'accroche à son petit soleil.                    Sandstorm-Scorpion : pinces sur le câble, dard qui frappe.
Mirage-Cobra : souple, tournoie sur ses anneaux.               Sarcophagus-Cobra : masse de pierre, se referme dans son tombeau.
Dune-Sphinx : chat ailé, s'envole et joue de la patte.
"""

import math

import player_rig as pr
from creature import add, clips, effects, sym, w
from mathutils import Vector

E = pr.euler


# =================================================================== FALOTIN
def falotin(m):
    return clips(
        m,
        calm=dict(rot=(0, 0, -14), Head=(0, 0, 0)), alert=dict(Head=(-8, 0, 0), Torso=(-4, 0, 0)),
        hit=dict(pos=(0, 0.7, 0.9), rot=(-24, 8, -6), Torso=(-8, 0, 0), Head=(-20, 6, 0), shake=(0.8,)),
        snag=dict(pos=(0, 0.5, 0), rot=(12, -5, 4), Torso=(8, 0, 0), Head=(16, 0, 0)),
        back=dict(pos=(0, 0.95, 0), rot=(-17, 6, 8), Torso=(-7, 0, 0), Head=(12, 0, -4), Extras=(-14, 0, 0)),
        drag=dict(pos=(0, -0.75, 0), rot=(17, -6, -8), Torso=(7, 0, 0), Head=(-14, 0, 6), Extras=(16, 0, 0)),
        hold=dict(pos=(0, 0, 0), rot=(-9, -7, 4), Head=(6, 0, 0)),
        # il s'enfuit à petits bonds, le chapeau le fait planer, le câble le plaque au sol : il culbute et se redresse
        flee=[(0, "s", {}), (9, "s", dict(rot=(10, 0, 40), Torso=(8, 0, 0), Head=(12, 0, 0))), (15, "o", dict(pos=(0.7, 1.0, 1.5), rot=(-8, 0, 110), Head=(-10, 0, 0))),
              (21, "i", dict(pos=(1.3, 1.9, 0), rot=(12, 0, 130), Torso=(6, 0, 0), Head=(10, 0, 0))), (29, "o", dict(pos=(1.7, 2.5, 2.7), rot=(-10, 10, 150), Head=(-14, 0, 0), shake=(0.5,), osc=(2,))),
              (39, "s", dict(pos=(1.9, 2.7, 3.0), rot=(-4, -12, 175), Head=(-8, 0, 0), shake=(0.7,), osc=(2,))), (47, "i", dict(pos=(1.3, 1.6, 0), rot=(20, 60, 120), Head=(-14, 10, 0), shake=(0.9,))),
              (54, "o", dict(pos=(0.8, 0.7, 0), rot=(24, 96, 70), Head=(8, -8, 0), shake=(0.8,))), (61, "s", dict(pos=(0.5, 0.4, 0), rot=(12, 82, 30), Head=(-6, 6, 0), shake=(0.5,))),
              (71, "i", dict(pos=(0.15, 0.3, 0.45), rot=(-6, -16, 0), Head=(-8, 6, 0))), (77, "o", dict(rot=(4, 8, 0), Head=(8, 0, 0))), (84, "s", {})],
        # toupie furieuse, deux coups de chapeau sur le câble, grand saut et atterrissage
        struggle=[(0, "s", {}), (7, "s", dict(pos=(-0.3, 0.4, 0.25), rot=(-6, 16, 52), Head=(0, -14, 0), shake=(0.6,))), (13, "s", dict(pos=(0.3, 0.4, 0.25), rot=(-6, -16, -52), Head=(0, 14, 0), shake=(0.6,))),
                  (19, "s", dict(pos=(-0.2, 0.4, 0.2), rot=(-6, 13, 38), Head=(0, -12, 0), shake=(0.6,))), (24, "s", dict(pos=(0, 0.9, 0.4), rot=(-20, 0, 0), Torso=(-10, 0, 0), Head=(-14, 0, 0))),
                  (28, "i", dict(pos=(0, 0.2, 0), rot=(24, 0, 0), Torso=(16, 0, 0), Head=(22, 0, 0))), (32, "o", dict(pos=(0, 0.7, 0.3), rot=(-12, 0, 0), Torso=(-6, 0, 0), Head=(-10, 0, 0))),
                  (36, "i", dict(pos=(0, 0.1, 0), rot=(26, 0, 5), Torso=(16, 0, 0), Head=(24, 0, 0))), (45, "o", dict(pos=(0, 1.1, 2.4), rot=(-14, 0, 0), Head=(-12, 0, 0), osc=(2,), shake=(0.5,))),
                  (52, "i", dict(pos=(0, 1.1, 0), rot=(9, 0, 0), Torso=(9, 0, 0), Head=(16, 0, 0), shake=(1,))), (61, "s", dict(pos=(0, 0.5, 0), rot=(-7, 0, 0), Head=(-6, 0, 0), shake=(0.4,))), (72, "s", {})],
        power=[(0, "s", {}), (12, "s", dict(pos=(0, 1.0, 0), rot=(-20, 5, 0), Torso=(-6, 0, 0), Head=(8, 0, 0), shake=(0.6,))), (17, "s", dict(pos=(0, 1.1, 0), rot=(-23, 6, 0), Torso=(-7, 0, 0), Head=(6, 0, 0), shake=(1.3,))),
               (23, "i", dict(pos=(0, -1.0, 1.5), rot=(16, 40, 0), Torso=(0, 0, 0), Head=(-20, 8, 0), osc=(2,), shake=(0.8,))), (31, "i", dict(pos=(0, -1.6, 0), rot=(-6, 88, -8), Head=(-10, 8, 0), shake=(1.2,))),
               (48, "s", dict(pos=(0, -1.8, 0), rot=(-6, 100, 8), Head=(-12, -6, 0), shake=(1.4,))), (62, "s", dict(pos=(0, -0.9, 0), rot=(-10, 34, -4), Head=(-6, 10, 0), shake=(0.6,))), (78, "s", TIRED_F)],
        tired=TIRED_F,
        rest=(dict(Head=(-4, 8, 0), Torso=(-2, 2, 0)), dict(pos=(0, -0.6, 0), rot=(4, -9, -4), Head=(-12, -6, 0), Extras=(10, 0, 0)), dict(Head=(4, -16, 0), Torso=(2, -6, 0), rot=(-8, -13, 0)),
              dict(pos=(0, 0.3, 0.35), rot=(-14, 8, 6), Head=(-8, 0, 0)), dict(pos=(0, -0.5, 0), rot=(-2, 12, 0), Head=(2, 14, 0))),
    )


# penché en arrière et sur le côté : baissé vers l'avant, son chapeau cacherait son visage
TIRED_F = dict(pos=(0, -0.3, 0), rot=(-9, 13, 0), Torso=(0, 5, 0), Head=(0, 14, 0), Extras=(-8, 0, 0), shake=(0.08,), rate=(0.6,), osc=(0.6,))
add("Falotin", "falotin", {"Legs": None, "Torso": "Legs", "Eyes": "Torso", "Extras": "Torso", "Head": "Torso"}, ("Torso", (0, -0.75, 0.9)), (0, -0.8, 1.7),
    dict(rot=(-6, 2, 0), Head=(4, 0, 0), osc=(1,)), falotin,
    effects(Launch=((), [("ring", 36, None, "MFEET", 0.5)]), Flee=({("skid", "PAWS")}, [("dust", 21, None, "PAWS", 0.8), ("ring", 47, None, "MFEET", 0.9), ("dust", 47, None, "PAWS", 1.2), ("skid", 47, 60, "PAWS", 0.7)]),
            Struggle=((), [("alert", 24, None, "MHEAD", 0.8)]), Power=((), [("ring", 30, None, "MFEET", 0.9)])),
    contact=("Legs", "Torso", "Head"), osc={"Head": (2, 1.5, 0, 1, 0.4), "Extras": (8, 3, 0, 1, 1.0)}, drag={"Head": (0.4, 0.3), "Extras": (0.9, 1.0), "Torso": (0.2, 0)}, distance=9.5, feet=[(-0.8, -0.7, 0), (0.8, -0.7, 0), (-0.8, 0.8, 0), (0.8, 0.8, 0)])


# =================================================================== SAND-PUFF
def sand_puff(m):
    grab = sym("Arm", -8, 16, 26)  # les deux petites pattes tiennent le câble
    return clips(
        m,
        calm=dict(rot=(4, 0, -18), Head=(0, 0, 8), **sym("Ear", 0, -8), **sym("Arm")), alert=dict(Head=(-6, 0, 0), **sym("Ear", -6, 18)),
        hit=dict(pos=(0, 0.8, 0.8), rot=(-26, 6, -8), Head=(-16, 6, 0), shake=(0.8,), **sym("Ear", 24, 6), **sym("Arm", -50, 40), **sym("Leg", -30)),
        snag=dict(pos=(0, 0.5, 0), rot=(12, 0, 4), Head=(18, 0, 0), **sym("Ear", 20, -10), **grab),
        back=dict(pos=(0, 0.95, 0), rot=(-24, 5, 6), Head=(18, 0, -6), Tail=(10, 0, 16), **sym("Ear", 22, -10), **sym("Leg", -12), **sym("Arm", -26, 10, 26)),
        drag=dict(pos=(0, -0.7, 0), rot=(9, -5, -6), Head=(-12, 0, 6), Tail=(-10, 0, -16), **sym("Ear", -14, 8), **sym("Leg", -4), **sym("Arm", -40, 6, 26)),
        hold=dict(pos=(0, 0.05, 0), rot=(-15, -4, 0), Head=(12, 0, 4), **sym("Ear", 14, 0), **sym("Arm", -18, 12, 26)),
        # il détale en trois bonds, le câble l'arrête en l'air, il retombe sur le ventre et rebondit
        flee=[(0, "s", {}), (9, "s", dict(rot=(16, 0, 60), Head=(-8, 0, 20), **sym("Ear", -14, -10), **sym("Leg", 10))), (15, "o", dict(pos=(0.8, 1.0, 1.3), rot=(-18, 0, 110), Head=(4, 0, 0), **sym("Ear", 34, 0), **sym("Leg", 50), **sym("Arm", -30))),
              (21, "i", dict(pos=(1.5, 2.0, 0), rot=(12, 0, 115), Head=(-10, 0, 0), **sym("Ear", 0, 0), **sym("Leg", -14))), (28, "o", dict(pos=(1.9, 2.6, 1.5), rot=(-14, -8, 118), Head=(-4, 0, 14), **sym("Ear", 34, 0), **sym("Leg", 55), **sym("Arm", -40, 20))),
              (35, "i", dict(pos=(2.0, 2.8, 0), rot=(12, 6, 116), Head=(-10, 0, 10), **sym("Ear", 4, 0), **sym("Leg", -10))), (42, "o", dict(pos=(1.9, 2.7, 1.7), rot=(-22, 14, 100), Head=(16, 0, 26), shake=(0.8,), **sym("Ear", -34, 14), **sym("Leg", 40), **sym("Arm", -60, 50))),
              (51, "i", dict(pos=(1.0, 1.1, 0), rot=(24, -16, 40), Head=(-22, 0, 6), shake=(0.8,), **sym("Ear", -20, 24), **sym("Leg", 40), **sym("Arm", -50, 50))), (58, "o", dict(pos=(0.6, 0.6, 0.5), rot=(-6, 10, 16), Head=(-6, 0, 0), **sym("Ear", 14, 8), **sym("Arm", -40, 30))),
              (67, "s", dict(pos=(0.2, 0.7, 0), rot=(-16, -4, 0), Head=(12, 0, 0), **grab)), (84, "s", {})],
        # secoue la tête, mord le câble à pleines dents, puis se cabre et retombe assis
        struggle=[(0, "s", {}), (7, "s", dict(pos=(-0.25, 0.5, 0), rot=(-10, -14, -22), Head=(6, 20, 26), Tail=(0, 0, 30), shake=(0.6,), **sym("Ear", 10, 20), **grab)), (13, "s", dict(pos=(0.3, 0.5, 0), rot=(-10, 15, 22), Head=(6, -20, -26), Tail=(0, 0, -30), shake=(0.6,), **sym("Ear", 10, 20), **grab)),
                  (19, "s", dict(pos=(-0.2, 0.5, 0), rot=(-10, -12, -16), Head=(6, 16, 20), Tail=(0, 0, 24), shake=(0.6,), **sym("Ear", 10, 20), **grab)), (28, "i", dict(pos=(0, 0.3, 0), rot=(12, 0, 0), Head=(22, 0, 0), Tail=(20, 0, 0), **sym("Ear", 24, -6), **sym("Arm", -34, 10, 30))),
                  (32, "o", dict(pos=(0, 0.8, 0), rot=(-14, 0, 6), Head=(6, 0, 0), **sym("Ear", -10, 10), **sym("Arm", -20, 10, 30))), (36, "i", dict(pos=(0, 0.3, 0), rot=(13, 0, -6), Head=(24, 0, 0), Tail=(20, 0, 0), **sym("Ear", 24, -6), **sym("Arm", -34, 10, 30))),
                  (45, "o", dict(pos=(0, 0.9, 1.6), rot=(-20, 0, 0), Head=(-10, 0, 0), Tail=(24, 0, 0), shake=(0.4,), **sym("Ear", 26, 0), **sym("Leg", 40), **sym("Arm", -60, 40))), (52, "i", dict(pos=(0, 1.1, 0), rot=(-26, 0, 0), Head=(26, 0, 0), Tail=(-16, 0, 0), shake=(1,), **sym("Ear", -24, 20), **sym("Leg", -24), **sym("Arm", -30, 10, 26))),
                  (61, "s", dict(pos=(0, 0.6, 0), rot=(-18, 0, 0), Head=(14, 0, 0), **sym("Leg", -14), **grab)), (72, "s", {})],
        power=[(0, "s", {}), (12, "s", dict(pos=(0, 1.0, 0), rot=(-28, 5, 0), Head=(16, 0, 0), shake=(0.6,), **sym("Ear", 24, -10), **sym("Leg", -20), **sym("Arm", -26, 10, 26))), (17, "s", dict(pos=(0, 1.1, 0), rot=(-32, 5, 0), Head=(18, 0, 0), shake=(1.3,), **sym("Ear", 26, -12), **sym("Leg", -24), **sym("Arm", -26, 10, 26))),
               (23, "i", dict(pos=(0, -1.1, 1.4), rot=(16, 10, 6), Head=(-26, 0, 0), Tail=(24, 0, 0), shake=(0.8,), **sym("Ear", 40, 10), **sym("Leg", 60), **sym("Arm", -70, 40))),
               (31, "i", dict(pos=(0, -1.6, 0), rot=(-22, -6, -6), Head=(10, 0, 4), Tail=(20, 0, 0), shake=(1.2,), **sym("Ear", 30, 16), **sym("Leg", -26, 0, -14), **sym("Arm", -50, 30, 20))),
               (48, "s", dict(pos=(0, -1.8, 0), rot=(-24, 6, 6), Head=(14, 0, -4), Tail=(20, 0, 0), shake=(1.4,), **sym("Ear", 30, 16), **sym("Leg", -26, 0, -14), **sym("Arm", -50, 30, 20))),
               (62, "s", dict(pos=(0, -0.8, 0), rot=(-6, 5, 0), Head=(0, 0, 0), shake=(0.6,), **grab)), (78, "s", TIRED_S)],
        tired=TIRED_S,
        rest=(dict(rot=(10, 3, 0), Head=(10, 4, 0), **sym("Ear", 24, -34)), dict(pos=(0, -0.6, 0), rot=(16, -4, -4), Head=(2, -6, 0), Tail=(-8, 0, -12)), dict(rot=(20, -4, 0), Head=(18, -6, 0), **sym("Ear", 12, -48)),
              dict(pos=(0, 0.3, 0.3), rot=(-8, 5, 6), Head=(0, 0, 0), **sym("Ear", 10, -10), **sym("Arm", -30, 10, 26)), dict(pos=(0, -0.5, 0), rot=(19, 4, 0), Head=(17, 6, 0), **sym("Ear", 12, -46))),
    )


TIRED_S = dict(pos=(0, -0.3, 0), rot=(16, 3, 0), Head=(14, 5, 0), Tail=(-12, 0, 8), Puff=(-10, 0, 0), shake=(0.08,), rate=(0.6,), osc=(0.5,), **sym("Ear", 16, -42), **sym("Arm", 30, -10), **sym("Leg", -4, 0, -16))
add("SandPuff", "sand_puff", {"Torso": None, "Head": "Torso", "EarL": "Head", "EarR": "Head", "ArmL": "Torso", "ArmR": "Torso", "LegL": "Torso", "LegR": "Torso", "Tail": "Torso", "Puff": "Tail"},
    ("Torso", (0, -0.85, 0.8)), (0, -1.5, 2.2), dict(rot=(-8, 2, 0), Head=(4, 0, 0), **sym("Arm", -14, 10, 26), **sym("Ear", 6, 0)), sand_puff,
    effects(Launch=((), [("ring", 36, None, "MFEET", 0.4)]), Flee=({("skid", "PAWS")}, [("dust", 21, None, "PAWS", 0.9), ("dust", 35, None, "PAWS", 0.9), ("ring", 51, None, "MFEET", 0.8), ("skid", 51, 62, "PAWS", 0.9)]), Struggle=((), [("sweat", 40, None, "MHEAD", 0.8)])),
    contact=("Torso", "LegL", "LegR", "Head"), hinge=(0, 0.45, 0.5), osc={"EarL": (4, 3, 0, 1, 0.2), "EarR": (4, -3, 0, 1, 0.8), "Tail": (3, 0, 10, 1, 0), "Puff": (6, 0, 8, 1, 0.9), "ArmL": (7, 0, 0, 3, 0), "ArmR": (7, 0, 0, 3, 3.1)},
    drag={"EarL": (0.9, 1.0), "EarR": (0.9, 1.0), "Head": (0.3, 0), "Tail": (0.6, 0.6), "Puff": (0.8, 0.6)}, distance=10.0, feet=[(-0.95, -0.4, 0), (0.95, -0.4, 0), (-0.8, 0.8, 0), (0.8, 0.8, 0)])


# =================================================================== GRIMOPAILLE
def grimoire(m, x, out, ph):
    """Le grimoire flotte près de lui (book : écart, bookr : rotation, page : ouverture) ; le chat fantôme va d'une épaule à l'autre."""
    get, P = m.get, m.pivots
    pos = Vector(get(x, "pos"))
    bk = get(x, "book")
    flap = get(x, "page") + get(x, "flutter") * math.sin(4 * ph)
    at = P["BookL"] + Vector((pos.x, pos.y, pos.z)) + Vector(bk) + Vector((0, 0, 0.12 * get(x, "osc") * math.sin(ph)))
    R = E(*get(x, "bookr"))
    for b, s in (("BookL", -1), ("BookR", 1)):
        out[b] = (at, R @ E(0, s * flap, 0))
    low = min(float((m.hulls[b] @ [*out[b][1][2]]).min()) + out[b][0].z for b in ("BookL", "BookR"))
    if low < 0.03:
        for b in ("BookL", "BookR"):
            out[b] = (out[b][0] + Vector((0, 0, 0.03 - low)), out[b][1])
    # d'une épaule à l'autre en passant derrière la tête : il ne cache jamais le visage et regarde toujours le joueur
    side = Vector((-2.93, 0, 0))
    out["Ghost"] = (P["Ghost"] + pos + E(0, 0, -90 * (1 - math.cos(ph))) @ side - side + Vector((0, 0, get(x, "ghost") + 0.25 * math.sin(2 * ph))), E(0, 0, 0))


def grimopaille(m):
    front = dict(book=(3.0, -2.6, 0.5), bookr=(-16, 0, 0), page=(-14,), flutter=(9,))  # le grimoire passe devant lui
    cast = {**sym("Arm", -46, 34, 20)}
    lost = dict(book=(0.1, -1.3, -2.4), bookr=(6, 4, 34), page=(-34,), flutter=(0,))
    return clips(
        m,
        calm=dict(rot=(0, 0, -16), Head=(0, 0, 0), page=(20,)), alert=dict(Head=(-6, 0, 10), **sym("Arm", -14, 18)),
        hit=dict(pos=(0, 0.8, 0.5), rot=(-20, 6, -8), Head=(-20, 8, 8), Tail=(22, 0, 0), shake=(0.8,), page=(-20,), book=(0, 0.6, 0.9), bookr=(-30, 20, 0), **sym("Arm", -40, 56)),
        snag=dict(pos=(0, 0.4, 0.1), rot=(14, -4, 4), Head=(18, 0, 0), page=(24,), **sym("Arm", -50, 10, 26)),
        back=dict(pos=(0, 1.0, 0.2), rot=(-18, 5, 8), Head=(16, -4, -8), Tail=(-10, 0, 18), Legs=(18, 0, 0), page=(18,), **sym("Arm", -34, 26)),
        drag=dict(pos=(0, -0.7, -0.15), rot=(13, -5, -8), Head=(-16, 4, 8), Tail=(14, 0, -18), Legs=(-26, 0, 0), page=(-12,), book=(0, 0.4, 0.2), **sym("Arm", -62, 12, 14)),
        hold=dict(pos=(0, 0, 0), rot=(-8, -4, 0), Head=(8, 0, -4), Legs=(6, 0, 0), flutter=(5,), **sym("Arm", -48, 20, 16)),
        # il s'élève dans une bourrasque de pages, le câble le ramène, le grimoire lui échappe un instant
        flee=[(0, "s", {}), (9, "s", dict(pos=(0, 0.2, -0.4), rot=(10, 0, 14), Head=(14, 0, 0), page=(40,), **sym("Arm", 6, -4))), (16, "i", dict(pos=(0.9, 1.4, 1.6), rot=(-10, -8, 60), Head=(-10, 0, 20), Legs=(24, 0, 0), page=(-20,), flutter=(14,), osc=(1.6,), book=(0.4, 0.5, 0.8), **sym("Arm", -20, 62))),
              (21, "o", dict(pos=(1.5, 2.1, 2.4), rot=(-16, -10, 88), Head=(-8, 0, 24), Tail=(16, 0, -16), Legs=(36, 0, 0), flutter=(16,), page=(-20,), osc=(1.6,), book=(0.8, 0.8, 1.0), **sym("Arm", -30, 74))),
              (31, "s", dict(pos=(1.8, 2.4, 2.9), rot=(-10, 10, 150), Head=(-4, 0, 26), Legs=(40, 0, 0), flutter=(16,), page=(-20,), osc=(1.6,), shake=(0.6,), book=(1.0, 1.0, 1.4), **sym("Arm", -26, 80))),
              (42, "s", dict(pos=(1.8, 2.3, 2.6), rot=(-14, -10, 210), Head=(-14, 6, 10), Legs=(30, 0, 0), flutter=(12,), page=(-10,), shake=(0.9,), book=(0.8, 0.4, 1.8), bookr=(-40, 30, -40), **sym("Arm", -40, 70))),
              (53, "i", dict(pos=(0.9, 1.0, -0.5), rot=(20, 10, 340), Head=(-20, -8, 0), Legs=(-30, 0, 0), shake=(1,), page=(-10,), book=(0.3, -0.2, 0.9), bookr=(-90, 40, -80), **sym("Arm", -70, 40))),
              (61, "s", dict(pos=(0.5, 0.6, -0.4), rot=(14, -6, 366), Head=(6, 6, -4), shake=(0.5,), page=(0,), book=(0, 0, -0.4), bookr=(-30, 10, -20), **sym("Arm", -60, 16, 10))), (71, "s", dict(pos=(0.15, 0.7, 0.1), rot=(-10, 3, 360), Head=(6, 0, 0), page=(14,), **sym("Arm", -40, 24))), (84, "s", dict(rot=(-5, 2, 360)))],
        # il lacère le câble de ses griffes, puis son grimoire passe devant lui et lance deux sorts ; enfin il s'abat
        struggle=[(0, "s", {}), (7, "s", dict(pos=(-0.3, 0.4, 0.1), rot=(-2, -8, -26), Head=(6, -10, 10), Tail=(0, 0, 24), shake=(0.6,), ArmL=(-96, 10, -36), ArmR=(-20, 40, 0))), (13, "s", dict(pos=(0.3, 0.4, 0.1), rot=(-2, 8, 26), Head=(6, 10, -10), Tail=(0, 0, -24), shake=(0.6,), ArmL=(-20, -40, 0), ArmR=(-96, -10, 36))),
                  (19, "s", dict(pos=(-0.2, 0.4, 0.1), rot=(-2, -7, -20), Head=(6, -8, 8), Tail=(0, 0, 20), shake=(0.6,), ArmL=(-92, 10, -34), ArmR=(-20, 40, 0), book=(1.2, -1.4, 0.3), page=(10,))), (25, "s", dict(pos=(0, 0.6, 0.4), rot=(-10, 0, 0), Head=(-4, 0, 0), osc=(1.5,), **front, **cast)),
                  (28, "o", dict(pos=(0, 0.9, 0.5), rot=(-15, 0, 0), Head=(4, 0, 0), osc=(1.5,), **w(front, book=(3.0, -2.0, 0.9), bookr=(-30, 0, 0)), **sym("Arm", -84, 14, 10))), (32, "s", dict(pos=(0, 0.6, 0.4), rot=(-9, 0, 0), Head=(-4, 0, 0), osc=(1.5,), **front, **cast)),
                  (36, "o", dict(pos=(0, 1.0, 0.6), rot=(-17, 0, 0), Head=(6, 0, 0), osc=(1.5,), **w(front, book=(3.0, -1.9, 1.0), bookr=(-32, 0, 0)), **sym("Arm", -88, 14, 10))), (45, "o", dict(pos=(0, 0.9, 2.1), rot=(-18, 0, 0), Head=(-14, 0, 0), Tail=(20, 0, 0), Legs=(20, 0, 0), page=(-10,), flutter=(12,), book=(0.6, 0, 0.6), shake=(0.5,), **sym("Arm", -150, 40))),
                  (52, "i", dict(pos=(0, 1.0, -0.7), rot=(20, 0, 0), Head=(16, 0, 0), Tail=(-20, 0, 0), Legs=(-26, 0, 0), page=(40,), shake=(1,), **sym("Arm", -44, 8, 10))), (61, "s", dict(pos=(0, 0.6, -0.2), rot=(6, 0, 0), Head=(8, 0, 0), page=(24,), **sym("Arm", -36, 18))), (72, "s", {})],
        # arraché : le grimoire vole, tombe ouvert dans la poussière ; ses griffes labourent le sol
        power=[(0, "s", {}), (12, "s", dict(pos=(0, 1.1, 0.4), rot=(-22, 5, 0), Head=(12, 0, 0), Legs=(20, 0, 0), page=(-10,), flutter=(10,), shake=(0.6,), osc=(1.5,), **sym("Arm", -40, 40))), (17, "s", dict(pos=(0, 1.2, 0.4), rot=(-26, 6, 0), Head=(14, 0, 0), Legs=(22, 0, 0), page=(-14,), flutter=(14,), shake=(1.4,), osc=(1.5,), **sym("Arm", -44, 44))),
               (23, "i", dict(pos=(0, -1.1, 1.0), rot=(18, 8, -6), Head=(-26, 6, 0), Tail=(30, 0, 0), Legs=(46, 0, 0), page=(-30,), shake=(1,), book=(0, 1.2, 1.8), bookr=(-70, 30, 20), **sym("Arm", -110, 30))), (31, "i", dict(pos=(0, -1.5, -0.95), rot=(40, -4, 4), Head=(-30, 0, 0), Tail=(-10, 0, 0), Legs=(20, 0, 0), page=(-34,), shake=(1.3,), book=(0.1, 0.6, 0.0), bookr=(-20, 20, 30), **sym("Arm", -96, 26))),
               (38, "i", dict(pos=(0, -1.6, -0.95), rot=(41, 3, 0), Head=(-28, 5, 0), Legs=(20, 0, 0), shake=(1.4,), **sym("Arm", -98, 28), **lost)), (48, "s", dict(pos=(0, -1.7, -0.95), rot=(40, 5, -4), Head=(-26, -5, 0), Legs=(20, 0, 0), shake=(1.4,), **sym("Arm", -98, 28), **lost)),
               (62, "s", dict(pos=(0, -0.9, -0.7), rot=(18, -5, 0), Head=(-4, 0, 0), shake=(0.6,), **sym("Arm", -50, 16), **lost)), (78, "s", TIRED_G)],
        tired=TIRED_G,
        rest=(dict(rot=(10, 3, 0), Head=(14, 4, 0)), dict(pos=(0, -0.7, -0.8), rot=(16, -4, -4), Head=(4, -5, 6), **sym("Arm", -60, 8)), dict(rot=(16, -4, 0), Head=(26, -6, 0), page=(-30,), flutter=(3,)),
              dict(pos=(0, 0.2, -0.45), rot=(-4, 5, 0), Head=(4, 4, 0), page=(-12,), flutter=(8,), **sym("Arm", -52, 26)), dict(pos=(0, -0.5, -0.88), rot=(17, 4, 0), Head=(24, 6, 0))),
    )


TIRED_G = dict(pos=(0, -0.3, -0.85), rot=(13, 4, 0), Head=(22, 5, 0), Tail=(-10, 0, 10), TailLamp=(0, 0, 0), Legs=(-8, 0, 0), shake=(0.08,), rate=(0.6,), osc=(0.5,), ghost=(-1.6,),
               book=(0.1, -1.3, -2.4), bookr=(6, 4, 34), page=(-34,), flutter=(0,), **sym("Arm", -10, -4))
add("Grimopaille", "grimopaille", {"Torso": None, "Head": "Torso", "ArmL": "Torso", "ArmR": "Torso", "Legs": "Torso", "Tail": "Torso", "TailLamp": "Tail"}, ("Torso", (0, -1.0, 2.1)), (0, -1.6, 5.0),
    dict(rot=(-5, 2, 0), Head=(4, 0, 0), page=(16,), flutter=(2,), **sym("Arm", -34, 18)), grimopaille,
    effects(Launch=((), [("ring", 36, None, "MFEET", 0.6)]), Flee=({("dust", "PAWS"), ("skid", "PAWS")}, [("ring", 15, None, "MFEET", 0.9), ("feathers", 20, None, "MBODY", 0.9), ("feathers", 30, None, "MBODY", 0.7), ("ring", 53, None, "MFEET", 1.0), ("dust", 53, None, "PAWS", 1.1)]),
            Struggle=({("sparks", "HOOK")}, [("strokes", 7, None, "HOOK", 0.6), ("strokes", 13, None, "HOOK", 0.6), ("feathers", 25, None, "MBODY", 0.6), ("impact", 28, None, "HOOK", 0.7), ("bolts", 27, 40, "CABLE", 1.0), ("impact", 36, None, "HOOK", 0.9)]),
            Power=((), [("feathers", 23, None, "MBODY", 1.2), ("dust", 38, None, "PAWS", 0.8), ("ring", 31, None, "MFEET", 0.9)])),
    osc={"Head": (2, 2, 0, 1, 0.5), "ArmL": (5, 3, 0, 2, 0), "ArmR": (5, -3, 0, 2, 2.4), "Tail": (3, 0, 8, 1, 0), "TailLamp": (12, 8, 0, 1, 1), "Legs": (6, 0, 0, 1, 1)},
    drag={"Head": (0.35, 0.1), "ArmL": (0.6, 0.5), "ArmR": (0.6, 0.5), "Tail": (0.6, 0.5), "TailLamp": (1.0, 0.8), "Legs": (0.7, 0.5)}, hinge=(0, 0, 1.9), ground=("Disc",), extra=grimoire,
    more=dict(book=(0, 0, 0), bookr=(0, 0, 0), page=(0,), flutter=(0,), ghost=(0,)), distance=12.0, back=2.5, spin={"Disc": 30}, feet=[(-1.4, -1.2, 0), (1.4, -1.2, 0), (-1.4, 1.2, 0), (1.4, 1.2, 0)])


# =================================================================== SCARABÉES
def dune_scarab(m):
    return clips(
        m,
        calm=dict(rot=(0, 0, -16), Head=(4, 0, 0)), alert=dict(Head=(-10, 0, 8)),
        hit=dict(pos=(0, 0.8, 0.35), rot=(-17, 6, -10), Head=(-20, 0, 0), pawL=(0.3, 0.7), pawR=(0.2, 0.5), shake=(0.8,)), snag=dict(pos=(0, 0.6, -0.15), rot=(6, -3, 0), Head=(20, 0, 0)),
        back=dict(pos=(0, 1.0, -0.12), rot=(-8, 5, 9), Head=(16, 0, -9), ppos=(0, 0.6)), drag=dict(pos=(0, -0.7, -0.1), rot=(5, -5, -9), Head=(-14, 0, 9), ppos=(0, -0.35)), hold=dict(pos=(0, 0.1, -0.15), rot=(-4, -4, 0), Head=(12, 0, 0)),
        # il se met en boule et part en tonneau, le câble le retient, il retombe lourdement sur ses pattes
        flee=[(0, "s", {}), (9, "s", dict(pos=(0, 0.1, -0.35), rot=(4, 0, 40), Head=(20, 0, 0))), (16, "i", dict(pos=(0.9, 1.2, 0), rot=(-4, 0, 96), run=(1,), shake=(0.5,))), (23, "s", dict(pos=(1.6, 2.1, 0), rot=(-4, 0, 104), run=(1,), Head=(-10, 0, 14), shake=(0.6,))),
              (34, "s", dict(pos=(1.8, 2.4, 0.1), rot=(-9, -8, 108), run=(1,), Head=(-12, 0, 22), shake=(0.8,))), (44, "s", dict(pos=(1.7, 2.2, 0.3), rot=(-14, 16, 84), run=(1,), Head=(-10, 0, 26), shake=(0.9,))),
              (54, "i", dict(pos=(0.9, 1.0, -0.25), rot=(6, -12, 34), Head=(-16, 0, 14), run=(0.2,), shake=(0.9,))), (66, "s", dict(pos=(0.3, 0.7, -0.1), rot=(-6, 4, 6), Head=(12, 0, 0), run=(0.4,))), (84, "s", {})],
        # coups de corne à gauche et à droite, charge deux fois le câble, se cabre et martèle le sol
        struggle=[(0, "s", {}), (7, "s", dict(pos=(-0.25, 0.5, 0), rot=(-3, -11, 18), Head=(8, -16, 24), shake=(0.6,))), (13, "s", dict(pos=(0.3, 0.5, 0), rot=(-3, 11, -18), Head=(8, 16, -24), shake=(0.6,))), (19, "s", dict(pos=(-0.2, 0.5, 0), rot=(-3, -9, 14), Head=(8, -13, 18), shake=(0.6,))),
                  (24, "s", dict(pos=(0, 1.0, 0), rot=(-5, 0, 0), Head=(26, 0, 0))), (28, "i", dict(pos=(0, -0.2, 0), rot=(3, 0, 0), Head=(-22, 0, 0))), (32, "s", dict(pos=(0, 0.9, 0), rot=(-5, 0, 0), Head=(26, 0, 0))), (36, "i", dict(pos=(0, -0.3, 0), rot=(3, 0, 0), Head=(-26, 0, 0))),
                  (46, "s", dict(pos=(0, 0.9, 1.0), rot=(-32, 0, 0), Head=(-16, 0, 0), ppos=(0, 0.5), pawL=(0.6, 1.8), pawR=(0.5, 1.5), shake=(0.5,))), (52, "i", dict(pos=(0, 0.9, -0.3), rot=(8, 0, 0), Head=(18, 0, 0), shake=(1,))), (61, "s", dict(pos=(0, 0.5, -0.1), Head=(8, 0, 0))), (72, "s", {})],
        # arraché, il fait un tonneau complet et retombe à plat ventre, pattes écartées ; il n'arrive plus à se relever
        # (jamais laissé sur le dos : le filet de sable sous son ventre pointerait vers le ciel)
        power=[(0, "s", {}), (12, "s", dict(pos=(0, 1.0, -0.2), rot=(-10, 4, 0), Head=(18, 0, 0), ppos=(0, 0.6), shake=(0.6,))), (17, "s", dict(pos=(0, 1.1, -0.2), rot=(-12, 5, 0), Head=(20, 0, 0), ppos=(0, 0.6), shake=(1.3,))),
               (24, "s", dict(pos=(0, -0.3, 1.7), rot=(4, 110, 0), Head=(-10, 0, 0), loose=(0.8,), shake=(0.8,))), (30, "s", dict(pos=(0, -0.9, 1.5), rot=(2, 262, 0), Head=(-6, 0, 0), loose=(0.8,), shake=(0.8,))),
               (36, "i", dict(pos=(0, -1.3, -0.85), rot=(4, 360, 0), Head=(18, 0, 0), shake=(1.4,))), (50, "s", dict(pos=(0, -1.7, -0.75), rot=(2, 354, 10), Head=(-4, 0, -8), shake=(1.4,))),
               (62, "s", w(TIRED_D, rot=(3, 366, -6), Head=(-6, 0, 6), shake=(0.6,))), (78, "s", w(TIRED_D, rot=(5, 362, 0)))],
        tired=TIRED_D,
        rest=(dict(rot=(4, -1, 0), Head=(10, 6, 0)), dict(pos=(0, -1.0, -0.7), rot=(1, 4, -8), Head=(-8, 0, -6)), dict(rot=(5, -3, -3), Head=(14, -6, 6)), dict(pos=(0, -0.4, -0.35), rot=(-5, 5, 6), Head=(-14, 0, 0), shake=(0.8,)), dict(pos=(0, -0.8, -0.8), rot=(4, 0, 3), Head=(12, 0, 0))),
    )


TIRED_D = dict(pos=(0, -0.7, -0.8), rot=(5, 2, 0), Head=(8, 3, 0), shake=(0.1,), rate=(0.6,))
LEGS = ("LegFL", "LegFR", "LegML", "LegMR", "LegBL", "LegBR")
add("DuneScarab", "dune_scarab", {"Torso": None, "Head": "Torso"}, ("Head", (0, -2.4, 2.8)), (0, -2.5, 1.9), dict(rot=(-2, 1, 0), Head=(5, 0, 0)), dune_scarab,
    effects(Struggle=((), [("sparks", 24, None, "HOOK", 0.5)]), Power=((), [("ring", 35, None, "MFEET", 1.0), ("dust", 35, None, "PAWS", 1.2)]), Exhausted=((), [("alert", 57, None, "MHEAD", 0.6)])),
    legs=LEGS, osc={"Head": (2, 0, 0, 1, 0)}, drag={"Head": (0.4, 0.2)}, hinge=(0, 0.3, 1.0))


def rolling(m, x, out, ph):
    """Le petit soleil roule sur le sol, devant lui."""
    p = Vector(m.get(x, "ppos")).to_3d() + Vector(m.get(x, "orb"))
    P = m.pivots["Orb"]
    yaw = math.radians(m.get(x, "pyaw"))
    front = Vector((P.x * math.cos(yaw) - P.y * math.sin(yaw), P.x * math.sin(yaw) + P.y * math.cos(yaw), P.z))
    out["Orb"] = (front + p + Vector((0, 0, 0.06 * m.get(x, "osc") * math.sin(ph))), E(math.degrees(-(front.y + p.y) / 0.7), math.degrees((front.x + p.x) / 0.7), 0))


def sun_scarab(m):
    return clips(
        m,
        calm=dict(rot=(0, 0, 0), Head=(4, 0, 0), orb=(0, -0.2, 0)), alert=dict(Head=(-10, 0, 0)),
        hit=dict(pos=(0, 0.8, 0.4), rot=(-19, 6, -8), Head=(-20, 0, 0), pawL=(0.4, 0.9), pawR=(0.3, 0.7), orb=(0, -0.7, 0), pyaw=(0,), shake=(0.8,)), snag=dict(pos=(0, 0.5, -0.2), rot=(6, -3, 0), Head=(18, 0, 0), orb=(0, -0.3, 0)),
        back=dict(pos=(0, 1.0, -0.15), rot=(-9, 5, 8), Head=(17, 0, -8), ppos=(0, 0.6), pyaw=(0,), orb=(0.2, 0, 0)), drag=dict(pos=(0, -0.7, -0.15), rot=(5, -5, -8), Head=(-14, 0, 8), ppos=(0, -0.35), pyaw=(0,), orb=(-0.2, -0.2, 0)),
        hold=dict(pos=(0, 0.1, -0.2), rot=(-4, -4, 0), Head=(12, 0, 0)),
        # il pousse son soleil devant lui en courant, le câble l'arrête, le soleil continue tout seul puis revient
        flee=[(0, "s", {}), (9, "s", dict(pos=(0, 0.3, -0.35), rot=(2, 0, 40), Head=(16, 0, 0), orb=(-0.4, 0.5, 0))), (16, "i", dict(pos=(0.9, 1.3, 0), rot=(-3, 0, 92), run=(1,), shake=(0.4,))), (23, "s", dict(pos=(1.6, 2.1, 0), rot=(-5, 0, 100), run=(1,), Head=(-10, 0, 14), orb=(1.2, 0, 0), shake=(0.6,))),
              (34, "s", dict(pos=(1.8, 2.4, 0.1), rot=(-10, -8, 104), run=(1,), Head=(-12, 0, 22), orb=(2.4, 0.2, 0), shake=(0.8,))), (44, "s", dict(pos=(1.7, 2.2, 0.35), rot=(-16, 16, 80), run=(1,), Head=(-10, 0, 26), orb=(2.0, 0.6, 0), shake=(0.9,))),
              (54, "i", dict(pos=(0.9, 1.0, -0.3), rot=(6, -12, 34), Head=(-16, 0, 14), run=(0.2,), orb=(1.0, 0.4, 0), shake=(0.9,))), (66, "s", dict(pos=(0.3, 0.7, -0.1), rot=(-6, 4, 6), Head=(12, 0, 0), run=(0.4,), orb=(0.1, -0.1, 0))), (84, "s", {})],
        # la corne balaie, il frappe deux fois son soleil pour repousser le câble, puis se cabre et l'écrase au sol
        struggle=[(0, "s", {}), (7, "s", dict(pos=(-0.25, 0.5, 0), rot=(-3, -11, 18), Head=(6, -16, 22), pyaw=(0,), shake=(0.6,))), (13, "s", dict(pos=(0.3, 0.5, 0), rot=(-3, 11, -18), Head=(6, 16, -22), pyaw=(0,), shake=(0.6,))), (19, "s", dict(pos=(-0.2, 0.5, 0), rot=(-3, -9, 14), Head=(6, -13, 18), pyaw=(0,), shake=(0.6,))),
                  (24, "s", dict(pos=(0, 0.9, 0.2), rot=(-10, 0, 0), Head=(-10, 0, 0), pawL=(0, 0.8), orb=(0, 0.1, 0))), (28, "i", dict(pos=(0, 0.3, -0.1), rot=(4, 0, 0), Head=(18, 0, 0), pawL=(0.6, 0.1), orb=(0, -0.8, 0.5))), (32, "s", dict(pos=(0, 0.9, 0.2), rot=(-10, 0, 0), Head=(-10, 0, 0), pawR=(0, 0.8), orb=(0, -0.1, 0))),
                  (36, "i", dict(pos=(0, 0.3, -0.1), rot=(4, 0, 0), Head=(18, 0, 0), pawR=(0.6, 0.1), orb=(0, -1.0, 0.7))), (46, "s", dict(pos=(0, 0.9, 1.0), rot=(-32, 0, 0), Head=(-14, 0, 0), ppos=(0, 0.5), pawL=(0.6, 2.0), pawR=(0.5, 1.8), orb=(0, -0.6, 0), shake=(0.5,))),
                  (52, "i", dict(pos=(0, 0.9, -0.35), rot=(8, 0, 0), Head=(18, 0, 0), orb=(0, -0.9, 0), shake=(1,))), (61, "s", dict(pos=(0, 0.5, -0.1), Head=(8, 0, 0), orb=(0, -0.3, 0))), (72, "s", {})],
        # traîné ventre à terre derrière son soleil qui roule vers le joueur
        power=[(0, "s", {}), (12, "s", dict(pos=(0, 1.0, -0.2), rot=(-11, 4, 0), Head=(18, 0, 0), ppos=(0, 0.6), shake=(0.6,))), (17, "s", dict(pos=(0, 1.1, -0.2), rot=(-13, 5, 0), Head=(20, 0, 0), ppos=(0, 0.6), shake=(1.3,))),
               (23, "i", dict(pos=(0, -1.2, 0.9), rot=(-6, 10, 0), Head=(-26, 0, 0), loose=(0.4,), pawL=(0.4, 1.0), pawR=(0.4, 0.8), orb=(0.3, -0.9, 0), shake=(0.9,))), (31, "i", dict(pos=(0, -1.6, -0.75), rot=(9, -5, 0), Head=(-16, 0, 0), orb=(0.8, -1.6, 0), shake=(1.3,))),
               (48, "s", dict(pos=(0, -1.8, -0.75), rot=(8, 6, 5), Head=(-12, 0, 0), orb=(1.3, -1.7, 0), shake=(1.4,))), (62, "s", dict(pos=(0, -0.8, -0.2), rot=(-4, -4, 0), orb=(0.7, -0.9, 0), shake=(0.6,))), (78, "s", TIRED_U)],
        tired=TIRED_U,
        rest=(dict(pos=(0, -0.3, -0.5), Head=(8, 3, 0)), dict(pos=(0, -0.7, -0.6), rot=(3, -4, -4), Head=(0, -5, 0), orb=(0.5, -0.5, 0)), dict(pos=(0, -0.35, -0.78), rot=(6, -3, 0), Head=(16, -5, 0)),
              dict(pos=(0, 0.3, -0.2), rot=(-8, 4, 0), Head=(4, 0, 0), pawL=(0.2, 0.3), orb=(0.3, -0.9, 0)), dict(pos=(0, -0.5, -0.75), rot=(5, 4, 0), Head=(14, 6, 0))),
    )


TIRED_U = dict(pos=(0, -0.3, -0.7), rot=(5, 3, 0), Head=(13, 4, 0), orb=(0.4, -0.7, 0), shake=(0.08,), rate=(0.6,))
add("SunScarab", "sun_scarab", {"Torso": None, "Head": "Torso"}, ("Head", (0, -2.5, 3.8)), (0, -2.4, 3.0), dict(rot=(-2, 1, 0), Head=(5, 0, 0)), sun_scarab,
    effects(Struggle=({("sparks", "HOOK")}, [("sparks", 28, None, "HOOK", 1.0), ("ring", 28, None, "MFRONT", 0.4), ("sparks", 36, None, "HOOK", 1.2), ("ring", 36, None, "MFRONT", 0.5)]), Power=((), [("ring", 31, None, "MFEET", 0.8)])),
    legs=LEGS, osc={"Head": (2, 0, 0, 1, 0)}, drag={"Head": (0.4, 0.2)}, hinge=(0, 0.3, 1.5), extra=rolling, more=dict(orb=(0, 0, 0)))


# =================================================================== SANDSTORM-SCORPION
def scorpion(m):
    low = sym("Claw", 8, 0, 6)
    pinch = sym("Claw", -10, 6, 34)  # les pinces se referment sur le câble
    wide = sym("Claw", -34, 16, -22)
    return clips(
        m,
        calm=dict(rot=(0, 0, -10), tail=(-10, 0), **low), alert=dict(Head=(-8, 0, 6), tail=(-26, 0), **sym("Claw", -16, 6)),
        hit=dict(pos=(0, 0.9, 0.5), rot=(-15, 5, -6), Head=(-18, 0, 0), tail=(-50, 0), pawL=(0, 0.8), pawR=(0, 0.6), shake=(0.8,), **wide), snag=dict(pos=(0, 0.6, -0.5), rot=(6, -3, 0), Head=(16, 0, 0), tail=(20, 0), **pinch),
        back=dict(pos=(0, 1.3, -0.4), rot=(-8, 4, 7), Head=(14, 0, -7), tail=(-26, 16), ppos=(0, 0.8), **sym("Claw", -14, 4, 20)), drag=dict(pos=(0, -0.8, -0.3), rot=(5, -4, -7), Head=(-12, 0, 7), tail=(22, -16), ppos=(0, -0.3), **sym("Claw", -4, 4, 26)),
        hold=dict(pos=(0, 0.2, -0.5), rot=(-4, -3, 0), Head=(8, 0, 0), tail=(6, 0), **pinch),
        # il détale de côté dans sa tempête ; le câble le retourne, il plante ses pinces
        flee=[(0, "s", {}), (9, "s", dict(pos=(0, 0.2, -0.9), rot=(4, 0, 20), tail=(-20, 0), **sym("Claw", -6, 0, 20))), (16, "i", dict(pos=(1.0, 1.5, 0.1), rot=(-6, 0, 66), run=(1,), tail=(-44, -20), shake=(0.5,), **sym("Claw", -20, 6))), (23, "s", dict(pos=(1.9, 2.6, 0.2), rot=(-8, -4, 78), run=(1.2,), Head=(-8, 0, 16), tail=(-50, -30), shake=(0.7,), **sym("Claw", -30, 10, -10))),
              (34, "s", dict(pos=(2.2, 2.9, 0.3), rot=(-10, 8, 80), run=(1.2,), Head=(-10, 0, 24), tail=(-40, 34), shake=(0.9,), **wide)), (44, "s", dict(pos=(2.0, 2.6, 0.5), rot=(-15, 14, 62), run=(1,), Head=(-10, 0, 26), tail=(-54, -20), shake=(1,), **wide)),
              (54, "i", dict(pos=(1.0, 1.1, -0.7), rot=(8, -8, 24), Head=(-12, 0, 10), tail=(30, 0), run=(0.2,), shake=(0.9,), **sym("Claw", 10, 0, 10))), (66, "s", dict(pos=(0.3, 0.8, -0.4), rot=(-5, 3, 4), Head=(8, 0, 0), tail=(-14, 0), run=(0.4,), **pinch)), (84, "s", {})],
        # pinces sur le câble, dard qui frappe deux fois, puis il se dresse et abat ses pinces
        struggle=[(0, "s", {}), (7, "s", dict(pos=(-0.4, 0.5, -0.2), rot=(-3, -9, 14), Head=(4, 0, 14), tail=(-10, 30), shake=(0.6,), **pinch)), (13, "s", dict(pos=(0.4, 0.5, -0.2), rot=(-3, 9, -14), Head=(4, 0, -14), tail=(-10, -30), shake=(0.6,), **pinch)), (20, "s", dict(pos=(0, 0.8, -0.2), rot=(-6, 0, 0), tail=(-64, 0), **pinch)),
                  (28, "i", dict(pos=(0, 0, -0.4), rot=(5, 0, 0), Head=(8, 0, 0), tail=(62, 0), **pinch)), (32, "o", dict(pos=(0, 0.6, -0.2), rot=(-5, 0, 0), tail=(-50, 0), **pinch)), (36, "i", dict(pos=(0, -0.1, -0.4), rot=(6, 0, 0), Head=(8, 0, 0), tail=(66, 0), **pinch)),
                  (46, "s", dict(pos=(0, 1.1, 1.1), rot=(-26, 0, 0), Head=(-8, 0, 0), tail=(-60, 0), ppos=(0, 0.6), pawL=(0.4, 1.8), pawR=(0.3, 1.5), shake=(0.5,), **sym("Claw", -46, 20, -20))), (52, "i", dict(pos=(0, 1.0, -0.9), rot=(8, 0, 0), Head=(10, 0, 0), tail=(34, 0), shake=(1,), **sym("Claw", 6, 0, 14))),
                  (61, "s", dict(pos=(0, 0.6, -0.4), rot=(0, 0, 0), tail=(-10, 0), shake=(0.4,), **low)), (72, "s", {})],
        power=[(0, "s", {}), (12, "s", dict(pos=(0, 1.3, -0.5), rot=(-10, 3, 0), Head=(14, 0, 0), tail=(-30, 0), ppos=(0, 0.8), shake=(0.6,), **pinch)), (17, "s", dict(pos=(0, 1.4, -0.5), rot=(-12, 4, 0), Head=(16, 0, 0), tail=(-36, 0), ppos=(0, 0.8), shake=(1.4,), **pinch)),
               (23, "i", dict(pos=(0, -1.0, 0.8), rot=(-3, 8, 0), Head=(-22, 0, 0), tail=(-74, 0), pawL=(0.4, 1.4), pawR=(0.4, 1.1), shake=(1,), **sym("Claw", -40, 20, -10))), (31, "i", dict(pos=(0, -1.5, -1.7), rot=(5, -4, 0), Head=(-10, 0, 0), tail=(30, 14), shake=(1.4,), **sym("Claw", -14, 0, -14))),
               (48, "s", dict(pos=(0, -1.7, -1.7), rot=(5, 5, 4), Head=(-6, 0, 0), tail=(20, -16), shake=(1.5,), **sym("Claw", -14, 0, -20))), (62, "s", dict(pos=(0, -0.8, -1.0), rot=(-2, -3, 0), tail=(-10, 10), shake=(0.7,), **sym("Claw", -6, 4, 0))), (78, "s", TIRED_C)],
        tired=TIRED_C,
        rest=(dict(pos=(0, -0.2, -1.4), Head=(4, 2, 0), tail=(36, 10)), dict(pos=(0, -0.6, -1.5), rot=(3, -3, -3), tail=(44, -14), **sym("Claw", -14, 0, 6)), dict(pos=(0, -0.3, -1.85), Head=(8, -3, 0), tail=(64, -10)),
              dict(pos=(0, 0.3, -1.0), rot=(-5, 3, 0), tail=(0, 10), **sym("Claw", -22, 6, 10)), dict(pos=(0, -0.5, -1.8), tail=(60, 12))),
    )


TIRED_C = dict(pos=(0, -0.3, -1.7), rot=(4, 2, 0), Head=(6, 3, 0), tail=(56, 12), shake=(0.08,), rate=(0.6,), **sym("Claw", -14, 0, -6))
TAIL = tuple(f"Tail{i}" for i in range(6))
add("SandstormScorpion", "sandstorm_scorpion", {"Torso": None, "Head": "Torso", "ClawL": "Torso", "ClawR": "Torso", "Tail0": "Torso", **{f"Tail{i}": f"Tail{i - 1}" for i in range(1, 6)}}, ("Head", (0, -2.8, 3.2)), (0, -2.9, 3.7),
    dict(pos=(0, 0, -0.2), rot=(-2, 1, 0), Head=(4, 0, 0), **sym("Claw", -4, 2, 12)), scorpion,
    effects(Launch=((), [("ring", 36, None, "MFEET", 0.7)]), Struggle=({("sparks", "HOOK")}, [("impact", 27, None, "HOOK", 0.7), ("sparks", 28, None, "HOOK", 1.3), ("impact", 35, None, "HOOK", 0.8), ("sparks", 36, None, "HOOK", 1.5), ("ring", 52, None, "MFRONT", 1.1)]),
            Power=((), [("ring", 30, None, "MFEET", 1.3), ("dust", 30, None, "PAWS", 1.5)]), Flee=((), [("ring", 54, None, "MFRONT", 0.9)])),
    legs=LEGS, chains={"tail": TAIL}, osc={"ClawL": (3, 2, 0, 1, 0), "ClawR": (3, -2, 0, 1, 1.4), **{b: (2.4, 0, 2.5, 1, 0.5 * i) for i, b in enumerate(TAIL)}}, drag={"Head": (0.3, 0.1), "ClawL": (0.5, 0.3), "ClawR": (0.5, 0.3)},
    hinge=(0, 0.7, 3.0), ground=("Dust",), around=("Storm",), distance=14.0, back=4.0, spin={"Storm": 55, "Dust": 34})


# =================================================================== COBRAS
def mirage(m):
    return clips(
        m,
        calm=dict(rot=(0, 0, -20), Neck=(4, 0, 0), Head=(4, 0, 16)), alert=dict(Neck=(-6, 0, 0), Head=(-4, 0, 12)),
        hit=dict(pos=(0, 0.6, 0), rot=(-5, 0, 0), Neck=(-30, 8, 0), Head=(-22, 6, 0), Tail=(20, 0, 20), shake=(0.8,)), snag=dict(pos=(0, 0.4, 0), Neck=(20, -5, 0), Head=(14, 0, 0)),
        back=dict(pos=(0, 0.8, 0), rot=(-4, 0, 14), Neck=(-24, 8, 4), Head=(30, -6, -10), Tail=(0, 0, 26)), drag=dict(pos=(0, -0.7, 0), rot=(2, 0, -14), Neck=(28, -8, -4), Head=(-32, 6, 10), Tail=(10, 0, -26)), hold=dict(pos=(0, 0, 0), Neck=(-12, -10, 0), Head=(16, 8, 0)),
        # il tournoie sur ses anneaux et s'élance ; le câble le déroule
        flee=[(0, "s", {}), (9, "s", dict(rot=(0, 0, -40), Neck=(-14, 0, 0), Head=(20, 0, 10))), (16, "i", dict(pos=(0.8, 1.3, 0.3), rot=(4, 0, 90), Neck=(34, 0, 0), Head=(-30, 0, 0), Tail=(20, 0, 0), shake=(0.5,))), (22, "o", dict(pos=(1.7, 2.3, 0), rot=(2, 0, 120), Neck=(44, 0, -8), Head=(-36, 0, 16), Tail=(10, 0, 20), shake=(0.7,))),
              (31, "s", dict(pos=(1.8, 2.5, 0), rot=(0, 0, 190), Neck=(20, 16, 0), Head=(-10, -10, 10), Tail=(10, 0, -24), shake=(0.8,))), (42, "s", dict(pos=(1.7, 2.3, 0.2), rot=(0, 0, 290), Neck=(30, -20, 0), Head=(-26, 12, 0), Tail=(20, 0, 24), shake=(0.9,))),
              (53, "i", dict(pos=(0.8, 0.8, 0), rot=(4, 0, 372), Neck=(38, 10, 0), Head=(-38, 0, -6), Tail=(20, 0, 0), shake=(0.9,))), (66, "s", dict(pos=(0.3, 0.6, 0), rot=(-3, 0, 366), Neck=(-20, -6, 0), Head=(26, 0, 0))), (84, "s", dict(rot=(0, 0, 360)))],
        # se balance en fouet, mord le câble deux fois, se dresse de tout son long et s'abat
        struggle=[(0, "s", {}), (7, "s", dict(pos=(-0.2, 0.3, 0), rot=(0, 0, 16), Neck=(-6, -26, 0), Head=(8, 26, 14), Tail=(0, 0, 30), shake=(0.6,))), (13, "s", dict(pos=(0.2, 0.3, 0), rot=(0, 0, -16), Neck=(-6, 26, 0), Head=(8, -26, -14), Tail=(0, 0, -30), shake=(0.6,))), (19, "s", dict(pos=(-0.2, 0.3, 0), rot=(0, 0, 10), Neck=(-8, -20, 0), Head=(8, 20, 10), Tail=(0, 0, 24), shake=(0.6,))),
                  (25, "s", dict(pos=(0, 0.5, 0), Neck=(-28, 0, 0), Head=(18, 0, 0))), (28, "i", dict(pos=(0, 0, 0), Neck=(40, 0, 0), Head=(10, 0, 0))), (32, "o", dict(pos=(0, 0.4, 0), Neck=(-20, 6, 0), Head=(14, 0, 0))), (36, "i", dict(pos=(0, 0, 0), Neck=(43, -6, 0), Head=(10, 0, 0))),
                  (46, "s", dict(pos=(0, 0.8, 0.3), rot=(-7, 0, 0), Neck=(-32, 0, 0), Head=(4, 0, 0), Tail=(30, 0, 0), shake=(0.5,))), (52, "i", dict(pos=(0, 1.0, 0), rot=(3, 0, 0), Neck=(30, 0, 0), Head=(12, 0, 0), Tail=(-10, 0, 0), shake=(1,))), (61, "s", dict(pos=(0, 0.5, 0), Neck=(-6, 0, 0), Head=(10, 0, 0))), (72, "s", {})],
        power=[(0, "s", {}), (12, "s", dict(pos=(0, 0.9, 0), rot=(-4, 0, 0), Neck=(-30, 5, 0), Head=(34, 0, 0), shake=(0.6,))), (17, "s", dict(pos=(0, 1.0, 0), rot=(-4, 0, 0), Neck=(-34, 6, 0), Head=(38, 0, 0), shake=(1.3,))),
               (23, "i", dict(pos=(0, -0.9, 0.8), rot=(8, 0, 10), Neck=(40, 8, 0), Head=(-46, 0, 0), Tail=(30, 0, 20), shake=(0.9,))), (31, "i", dict(pos=(0, -1.3, 0), rot=(0, 0, -8), Neck=(62, -4, 0), Head=(-44, 0, 0), Tail=(20, 0, -20), shake=(1.3,))),
               (48, "s", dict(pos=(0, -1.5, 0), rot=(0, 0, 8), Neck=(62, 6, 0), Head=(-40, 0, 6), Tail=(20, 0, 20), shake=(1.4,))), (62, "s", dict(pos=(0, -0.7, 0), Neck=(20, -10, 0), Head=(-4, 8, 0), shake=(0.6,))), (78, "s", TIRED_M)],
        tired=TIRED_M,
        rest=(dict(Neck=(28, 6, 0), Head=(8, 0, 0)), dict(pos=(0, -0.6, 0), Neck=(42, -8, 0), Head=(-12, 6, 0)), dict(Neck=(40, -8, 0), Head=(18, 6, 0)), dict(pos=(0, 0.2, 0), Neck=(8, 12, 0), Head=(8, -10, 0), Tail=(0, 0, 20)), dict(pos=(0, -0.5, 0), Neck=(41, 6, 0), Head=(16, -6, 0))),
    )


TIRED_M = dict(pos=(0, -0.3, 0), rot=(0, 0, 0), Neck=(36, 6, 0), Head=(12, -5, 0), Tail=(-8, 0, 0), Gem=(0, 0, 0), shake=(0.08,), rate=(0.6,), osc=(0.6,))
add("MirageCobra", "mirage_cobra", {"Coil": None, "Neck": "Coil", "Head": "Neck", "Gem": "Head", "Tail": "Coil"}, ("Neck", (0, -1.85, 2.7)), (0, -2.3, 5.5), dict(Neck=(-7, 0, 0), Head=(10, 0, 0)), mirage,
    effects(Struggle=((), [("strokes", 27, None, "HOOK", 0.6), ("strokes", 35, None, "HOOK", 0.7)]), Flee=({("skid", "PAWS")}, [("skid", 16, 50, "PAWS", 0.9), ("ring", 53, None, "MFEET", 0.7)]), Power=((), [("ring", 31, None, "MFRONT", 0.7)])),
    contact=("Coil", "Neck", "Head"), osc={"Neck": (3, 5, 0, 1, 0), "Head": (2, -4, 3, 1, 0.5), "Gem": (0, 0, 24, 1, 0), "Tail": (4, 0, 12, 2, 0)}, drag={"Neck": (0.5, 0), "Head": (0.4, 0.2), "Tail": (0.6, 0.6)}, hinge=(0, 0.4, 0.5),
    ground=("Sand",), distance=12.0, back=1.0, feet=[(-1.7, -1.4, 0), (1.7, -1.4, 0), (-1.7, 1.8, 0), (1.7, 1.8, 0)])


def sarcophagus(m):
    return clips(
        m,
        calm=dict(rot=(0, 0, -10), Neck=(0, 0, 0), Head=(6, 0, 8), NeckAt=(0, 0, -0.5)), alert=dict(NeckAt=(0, 0, 0), Neck=(-5, 0, 0), Head=(-4, 0, 6)),
        hit=dict(pos=(0, 0.5, 0), rot=(-4, 0, 0), Neck=(-20, 5, 0), Head=(-20, 4, 0), shake=(0.8,)), snag=dict(pos=(0, 0.3, 0), Neck=(13, -3, 0), Head=(14, 0, 0)),
        back=dict(pos=(0, 0.6, 0), rot=(-3, 0, 8), Neck=(-17, 5, 2), Head=(20, -4, -6)), drag=dict(pos=(0, -0.6, 0), rot=(1, 0, -8), Neck=(20, -5, -2), Head=(-24, 4, 6)), hold=dict(Neck=(-8, -6, 0), Head=(12, 5, 0)),
        # il se referme dans ses anneaux comme un couvercle de tombeau ; le câble l'en arrache
        flee=[(0, "s", {}), (9, "s", dict(Neck=(-14, 0, 0), Head=(-10, 0, 0), NeckAt=(0, 0, 0.3))), (17, "i", dict(pos=(0, 1.0, 0), Neck=(4, 0, 14), Head=(18, 0, 0), NeckAt=(0, 0.3, -3.6), rot=(0, 0, 40), shake=(0.8,))), (24, "s", dict(pos=(0.6, 1.8, 0), rot=(0, 0, 70), Neck=(2, 0, 10), Head=(14, 0, 0), NeckAt=(0, 0.3, -4.3), shake=(1,))),
              (42, "s", dict(pos=(0.9, 2.1, 0), rot=(0, 0, 84), Neck=(4, 4, 6), Head=(12, 0, 10), NeckAt=(0, 0.3, -4.1), shake=(1.2,))), (52, "o", dict(pos=(0.6, 1.0, 0), rot=(-3, 0, 30), Neck=(-16, -6, 0), Head=(-24, 0, 0), NeckAt=(0, 0, 0.5), shake=(1,))),
              (59, "i", dict(pos=(0.3, 0.4, 0), rot=(1, 0, 6), Neck=(26, 4, 0), Head=(-14, 0, 0), shake=(0.9,))), (70, "s", dict(pos=(0.1, 0.4, 0), Neck=(-13, -3, 0), Head=(16, 0, 0))), (84, "s", {})],
        # lourds balancements, deux coups de tête comme un marteau, puis il s'élève et s'écrase
        struggle=[(0, "s", {}), (8, "s", dict(pos=(-0.2, 0.2, 0), rot=(0, 0, 9), Neck=(-4, -16, 0), Head=(8, 14, 10), shake=(0.5,))), (17, "s", dict(pos=(0.2, 0.2, 0), rot=(0, 0, -9), Neck=(-4, 16, 0), Head=(8, -14, -10), shake=(0.5,))), (24, "s", dict(pos=(0, 0.5, 0), Neck=(-22, 0, 0), Head=(-8, 0, 0))),
                  (28, "i", dict(Neck=(26, 0, 0), Head=(16, 0, 0))), (32, "o", dict(pos=(0, 0.4, 0), Neck=(-14, 4, 0), Head=(-4, 0, 0))), (36, "i", dict(Neck=(28, -4, 0), Head=(18, 0, 0))), (46, "s", dict(pos=(0, 0.6, 0), rot=(-3, 0, 0), Neck=(-24, 0, 0), Head=(-14, 0, 0), NeckAt=(0, 0, 0.7), shake=(0.6,))),
                  (52, "i", dict(pos=(0, 0.7, 0), rot=(1, 0, 0), Neck=(24, 0, 0), Head=(14, 0, 0), NeckAt=(0, 0, -0.4), shake=(1,))), (61, "s", dict(pos=(0, 0.4, 0), Neck=(0, 0, 0), Head=(10, 0, 0))), (72, "s", {})],
        power=[(0, "s", {}), (12, "s", dict(pos=(0, 0.7, 0), rot=(-3, 0, 0), Neck=(-22, 4, 0), Head=(24, 0, 0), shake=(0.6,))), (17, "s", dict(pos=(0, 0.8, 0), rot=(-3, 0, 0), Neck=(-25, 4, 0), Head=(26, 0, 0), shake=(1.4,))),
               (23, "i", dict(pos=(0, -0.8, 0.3), rot=(4, 0, 6), Neck=(28, 6, 0), Head=(-36, 0, 0), shake=(1,))), (31, "i", dict(pos=(0, -1.2, 0), rot=(0, 0, -4), Neck=(50, -3, 0), Head=(-32, 0, 0), shake=(1.4,))),
               (48, "s", dict(pos=(0, -1.4, 0), rot=(0, 0, 4), Neck=(50, 4, 0), Head=(-28, 0, 4), shake=(1.5,))), (62, "s", dict(pos=(0, -0.6, 0), Neck=(16, -7, 0), Head=(0, 6, 0), shake=(0.6,))), (78, "s", TIRED_T)],
        tired=TIRED_T,
        rest=(dict(Neck=(21, 4, 0), Head=(8, 0, 0)), dict(pos=(0, -0.5, 0), Neck=(33, -6, 0), Head=(-8, 5, 0)), dict(Neck=(32, -6, 0), Head=(16, 4, 0)), dict(pos=(0, 0.2, 0), Neck=(5, 8, 0), Head=(6, -6, 0)), dict(pos=(0, -0.4, 0), Neck=(33, 4, 0), Head=(14, -4, 0))),
    )


TIRED_T = dict(pos=(0, -0.3, 0), Neck=(28, 4, 0), Head=(11, -4, 0), NeckAt=(0, 0, -0.5), shake=(0.08,), rate=(0.6,), osc=(0.6,))
add("SarcophagusCobra", "sarcophagus_cobra", {"Coil": None, "Neck": "Coil", "Head": "Neck"}, ("Neck", (0, -2.75, 3.6)), (0, -3.2, 7.0), dict(Neck=(-5, 0, 0), Head=(8, 0, 0)), sarcophagus,
    effects(Launch=((), [("dust", 20, None, "PAWS", 1.0), ("ring", 36, None, "MFEET", 0.7)]), Flee=({("skid", "PAWS"), ("dust", "PAWS")}, [("dust", 15, None, "PAWS", 1.5), ("ring", 17, None, "MFEET", 1.0), ("skid", 17, 48, "PAWS", 1.0), ("impact", 49, None, "HOOK", 0.8), ("dust", 50, None, "PAWS", 1.6), ("ring", 59, None, "MFRONT", 1.0)]),
            Struggle=((), [("ring", 28, None, "MFRONT", 0.6), ("ring", 36, None, "MFRONT", 0.7), ("dust", 36, None, "PAWS", 0.8)]), Power=((), [("ring", 31, None, "MFRONT", 1.3), ("dust", 31, None, "PAWS", 1.6)])),
    contact=("Coil",), osc={"Neck": (1.5, 2, 0, 1, 0), "Head": (1.5, -2, 0, 1, 0.5)}, drag={"Neck": (0.4, 0), "Head": (0.4, 0.2)}, hinge=(0, 0.9, 0.7), more=dict(NeckAt=(0, 0, 0)), distance=13.0, back=2.5,
    feet=[(-2.8, -2.4, 0), (2.8, -2.4, 0), (-2.8, 3.6, 0), (2.8, 3.6, 0)])


# =================================================================== DUNE-SPHINX
def sphinx(m):
    spread = sym("Wing", -8, 34, 10)
    fold = sym("Wing", 6, -20, -24)
    return clips(
        m,
        calm=dict(rot=(0, 0, -20), Head=(4, 0, 18), **fold), alert=dict(Head=(-6, 0, 10), **sym("Wing", 0, 4)),
        hit=dict(pos=(0, 0.7, 0.7), rot=(-20, 6, -8), Head=(-16, 8, 0), Tail=(0, 0, 30), pawL=(0.5, 1.1), pawR=(0.4, 0.8), osc=(2,), shake=(0.8,), **spread), snag=dict(pos=(0, 0.5, 0), rot=(9, -3, 0), Head=(16, 0, 0), **sym("Wing", 0, 20)),
        back=dict(pos=(0, 0.95, 0), rot=(-13, 5, 8), Head=(17, -5, -8), Tail=(0, 0, 24), ppos=(0, 0.35), pawL=(0.35, 0), pawR=(0.3, 0), **sym("Wing", -4, 24, 8)), drag=dict(pos=(0, -0.65, 0), rot=(11, -5, -8), Head=(-14, 5, 8), Tail=(0, 0, -24), ppos=(0, -0.55), **sym("Wing", 4, 10, -10)),
        hold=dict(rot=(-7, -4, 0), Head=(10, 0, 0), pawL=(0.2, 0), pawR=(0.2, 0), **sym("Wing", 0, 18)),
        # il s'envole d'un bond, bat des ailes au bout du câble, est ramené et retombe comme un chat
        flee=[(0, "s", {}), (9, "s", dict(rot=(12, 0, 40), Head=(-6, 0, 10), **sym("Wing", 0, 46))), (15, "i", dict(pos=(0.8, 1.2, 1.4), rot=(-22, 0, 86), Head=(6, 0, 10), rate=(2.4,), osc=(6,), pawL=(0.6, 0.6), pawR=(0.5, 0.4), **sym("Wing", 0, -10))), (22, "o", dict(pos=(1.5, 2.1, 2.3), rot=(-18, -6, 104), Head=(0, 0, 14), rate=(3,), osc=(7,), Tail=(20, 0, 0), shake=(0.5,), **sym("Wing", 0, 10, 10))),
              (32, "s", dict(pos=(1.8, 2.4, 2.8), rot=(-24, 10, 110), Head=(4, 0, 24), rate=(3,), osc=(7,), Tail=(20, 0, 20), shake=(0.8,), **sym("Wing", 0, 14, 10))), (43, "s", dict(pos=(1.7, 2.2, 2.6), rot=(-14, -14, 96), Head=(-10, 0, 30), rate=(3,), osc=(7,), Tail=(20, 0, -20), shake=(0.9,), **sym("Wing", 0, 14, 10))),
              (53, "i", dict(pos=(0.9, 1.0, 0), rot=(13, 6, 30), Head=(-14, 0, 6), rate=(1.2,), pawL=(0.5, 0), pawR=(0.4, 0), shake=(0.8,), **spread)), (60, "s", dict(pos=(0.6, 0.7, 0), rot=(6, -5, 14), Head=(-4, 0, 0), pawL=(0.3, 0), pawR=(0.3, 0), **sym("Wing", 0, 26))), (70, "s", dict(pos=(0.15, 0.6, 0), rot=(-9, 2, 4), Head=(10, 0, 0))), (84, "s", {})],
        # secoue la tête, donne trois coups de patte au câble, se dresse ailes déployées et retombe
        struggle=[(0, "s", {}), (7, "s", dict(pos=(-0.2, 0.4, 0), rot=(-6, -10, -16), Head=(4, -20, 18), Tail=(0, 0, 30), shake=(0.6,), osc=(2.5,), **sym("Wing", 0, 22))), (13, "s", dict(pos=(0.25, 0.4, 0), rot=(-6, 10, 16), Head=(4, 20, -18), Tail=(0, 0, -30), shake=(0.6,), osc=(2.5,), **sym("Wing", 0, 22))), (19, "s", dict(pos=(0, 0.4, 0), rot=(-6, 0, 0), Head=(10, 0, 0), pawL=(0.6, 1.9), **sym("Wing", 0, 16))),
                  (24, "i", dict(pos=(0, 0.3, 0), rot=(4, 4, -8), Head=(16, 0, 0), pawL=(1.2, 0.5))), (28, "o", dict(pos=(0, 0.4, 0), rot=(-5, -3, 6), Head=(10, 0, 0), pawR=(0.6, 1.9))), (32, "i", dict(pos=(0, 0.3, 0), rot=(4, -4, 8), Head=(16, 0, 0), pawR=(1.2, 0.5), pawL=(0, 0.2))), (36, "o", dict(pos=(0, 0.4, 0), rot=(-3, 2, -4), Head=(14, 0, 0), pawL=(1.0, 1.0))),
                  (46, "s", dict(pos=(0, 0.8, 0.3), rot=(-30, 0, 0), Head=(4, 0, 0), pawL=(0.7, 2.2), pawR=(0.6, 1.9), Tail=(10, 0, 0), shake=(0.5,), **sym("Wing", -10, 50, 20))), (52, "i", dict(pos=(0, 0.8, 0), rot=(13, 0, 0), Head=(12, 0, 0), pawL=(0.4, 0), pawR=(0.3, 0), shake=(1,), **sym("Wing", 0, -16, 10))), (61, "s", dict(pos=(0, 0.5, 0), rot=(-3, 0, 0), Head=(8, 0, 0))), (72, "s", {})],
        power=[(0, "s", {}), (12, "s", dict(pos=(0, 0.9, 0), rot=(-18, 4, 0), Head=(18, 0, 0), ppos=(0, 0.4), pawL=(0.4, 0), pawR=(0.4, 0), shake=(0.6,), **sym("Wing", -4, 34, 8))), (17, "s", dict(pos=(0, 1.0, 0), rot=(-21, 5, 0), Head=(20, 0, 0), ppos=(0, 0.4), pawL=(0.5, 0), pawR=(0.5, 0), shake=(1.3,), **sym("Wing", -4, 40, 8))),
               (23, "i", dict(pos=(0, -1.1, 1.0), rot=(8, 8, 0), Head=(-26, 6, 0), pawL=(0.9, 0.9), pawR=(0.9, 0.7), Tail=(30, 0, 0), osc=(3,), shake=(0.9,), **sym("Wing", 0, 46, -20))), (31, "i", dict(pos=(0, -1.6, 0), rot=(18, -5, -4), Head=(-20, 0, 0), ppos=(0, -1.7), pawL=(1.0, 0), pawR=(0.8, 0), Tail=(10, 0, 20), shake=(1.3,), **sym("Wing", 0, 26, -30))),
               (48, "s", dict(pos=(0, -1.8, 0), rot=(18, 5, 4), Head=(-16, 0, 0), ppos=(0, -1.9), pawL=(1.0, 0), pawR=(0.8, 0), Tail=(10, 0, -20), shake=(1.4,), **sym("Wing", 0, 26, -30))), (62, "s", dict(pos=(0, -0.7, 0), rot=(2, -4, 0), Head=(0, 0, 0), shake=(0.6,), **sym("Wing", 0, 0, -10))), (78, "s", TIRED_X)],
        tired=TIRED_X,
        rest=(dict(rot=(10, 3, 0), Head=(14, 5, 0)), dict(pos=(0, -0.6, 0), rot=(14, -4, -4), Head=(4, -6, 0), ppos=(0, -0.4), pawL=(0.6, 0.15)), dict(rot=(17, -3, 0), Head=(24, -6, 0)), dict(pos=(0, 0.2, 0), rot=(-3, 4, 0), Head=(8, 0, 0), ppos=(0, 0), **sym("Wing", 0, 14, 0)), dict(pos=(0, -0.5, 0), rot=(17, 4, 0), Head=(22, 6, 0))),
    )


TIRED_X = dict(pos=(0, -0.3, 0), rot=(15, 3, 0), Head=(20, 6, 0), Tail=(0, 0, 10), pawL=(0.55, 0), pawR=(0.45, 0), shake=(0.08,), rate=(0.6,), osc=(0.6,), **sym("Wing", 10, -30, -34))
add("DuneSphinx", "dune_sphinx", {"Torso": None, "Head": "Torso", "Halo": "Head", "WingL": "Torso", "WingR": "Torso", "Tail": "Torso", "TailTip": "Tail"}, ("Torso", (0, -1.65, 2.55)), (0, -2.0, 4.4),
    dict(rot=(-5, 2, 0), Head=(7, 0, 0)), sphinx,
    effects(Flee=({("skid", "PAWS")}, [("ring", 14, None, "MFEET", 0.7), ("feathers", 22, None, "MBODY", 0.8), ("feathers", 34, None, "MBODY", 0.8), ("dust", 53, None, "PAWS", 1.1), ("ring", 53, None, "MFEET", 0.8)]),
            Struggle=({("sparks", "HOOK")}, [("sparks", 24, None, "HOOK", 0.8), ("sparks", 32, None, "HOOK", 0.8), ("sparks", 36, None, "HOOK", 0.9), ("feathers", 46, None, "MBODY", 0.6)]), Power=((), [("feathers", 23, None, "MBODY", 0.9)])),
    contact=("Torso", "Head"), legs=("LegFL", "LegFR"), hinge=(0, 0.9, 0.5), osc={"WingL": (2, 5, 0, 1, 0), "WingR": (2, -5, 0, 1, 0), "Head": (2, 0, 2, 1, 0.5), "Halo": (0, 0, 6, 1, 0), "Tail": (0, 0, 5, 1, 0), "TailTip": (2, 0, 5, 1, 0.9)},
    drag={"Head": (0.35, 0.1), "WingL": (0.4, 0), "WingR": (0.4, 0), "Tail": (0.5, 0.4), "TailTip": (0.5, 0.5)}, feet=[(-0.5, -1.2, 0), (0.5, -1.2, 0), (-1.0, 1.2, 0), (1.0, 1.2, 0)])
