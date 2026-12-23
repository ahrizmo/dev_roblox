"""Joueur : squelette R15 exact de Roblox (articulations relevées dans Studio) + héros manga + blocs R15 de contrôle.

Repère du modèle : regarde -Y, sa gauche = +X, Z = haut, 1 unité = 1 stud. Les os portent les noms des pièces R15.
"""

import math

import bpy
import manga_kit as mk
from mathutils import Matrix, Vector

# Articulations au repos (monde) : os -> (parent, articulation, bout)
J = {
    "LowerTorso": (None, (0, 0, 2.192), (0, 0, 2.592)),
    "UpperTorso": ("LowerTorso", (0, 0, 2.592), (0, 0, 4.290)),
    "Head": ("UpperTorso", (0, 0, 4.290), (0, 0, 5.457)),
}
for side, s in (("Left", 1), ("Right", -1)):
    J[side + "UpperArm"] = ("UpperTorso", (0.972 * s, 0, 4.039), (1.473 * s, 0, 3.265))
    J[side + "LowerArm"] = (side + "UpperArm", (1.473 * s, 0, 3.265), (1.473 * s, 0, 2.458))
    J[side + "Hand"] = (side + "LowerArm", (1.473 * s, 0, 2.458), (1.473 * s, 0, 2.10))
    J[side + "UpperLeg"] = ("LowerTorso", (0.498 * s, 0, 2.192), (0.498 * s, 0, 1.272))
    J[side + "LowerLeg"] = (side + "UpperLeg", (0.498 * s, 0, 1.272), (0.498 * s, 0, 0.263))
    J[side + "Foot"] = (side + "LowerLeg", (0.498 * s, 0, 0.263), (0.498 * s, 0, 0.0))

# Os de démonstration (écharpe), jamais exportés vers Roblox : ils n'existent pas dans un avatar R15
DEMO = {
    "DEMO_Scarf1": ("UpperTorso", (0.42, 0.37, 4.26), (1.10, 0.68, 4.28)),
    "DEMO_Scarf2": ("DEMO_Scarf1", (1.10, 0.68, 4.28), (1.75, 0.95, 4.26)),
    "DEMO_Scarf3": ("DEMO_Scarf2", (1.75, 0.95, 4.26), (2.80, 1.22, 4.42)),
}


def scarf_weights(x):
    """Poids lissés le long des pans de l'écharpe."""
    names, cuts = ("UpperTorso", *DEMO), (0.42, 1.10, 1.75)
    out = {names[0]: 1.0}
    for n, c in zip(names[1:], cuts):
        t = min(1.0, max(0.0, (x - c + 0.22) / 0.44))
        out = {k: v * (1 - t) for k, v in out.items()}
        out[n] = t
    return tuple((k, v) for k, v in out.items() if v > 1e-3)


# Boîtes R15 : os -> (centre, taille), pour le mannequin de contrôle
BLOCKS = {
    "LowerTorso": ((0, 0, 2.392), (1.991, 1.0, 0.401)),
    "UpperTorso": ((0, 0, 3.441), (1.943, 1.0, 1.698)),
    "Head": ((0, 0, 4.866), (1.159, 1.161, 1.182)),
}
for side, s in (("Left", 1), ("Right", -1)):
    BLOCKS[side + "UpperArm"] = ((1.473 * s, 0, 3.62), (1.0, 1.0, 1.242))
    BLOCKS[side + "LowerArm"] = ((1.473 * s, 0, 2.99), (1.0, 1.0, 1.118))
    BLOCKS[side + "Hand"] = ((1.473 * s, 0, 2.326), (0.984, 1.028, 0.316))
    BLOCKS[side + "UpperLeg"] = ((0.498 * s, 0, 1.721), (0.993, 0.973, 1.363))
    BLOCKS[side + "LowerLeg"] = ((0.498 * s, 0, 0.859), (0.993, 0.973, 1.301))
    BLOCKS[side + "Foot"] = ((0.498 * s, 0, 0.157), (1.009, 1.001, 0.312))

C = {
    "skin": "f6c9a0", "hair": "33263f", "hair_lt": "5a3f6b", "coat": "f3efe4", "coat_dk": "2b8c9e", "pants": "2c3050",
    "boot": "8a4a2b", "boot_dk": "4b2a22", "glove": "d8443a", "scarf": "ee3f36", "scarf_dk": "b7262f", "gold": "ffc83d",
    "belt": "6b3b24", "eye": "ffffff", "iris": "1f8f86", "ink": "1a1526",
}


def m(k):
    return mk.flat(C[k], 0.14)


def armature(collection):
    data = bpy.data.armatures.new("RIG_Player_R15")
    ob = bpy.data.objects.new("RIG_Player_R15", data)
    collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    for n, (p, h, t) in {**J, **DEMO}.items():
        b = data.edit_bones.new(n)
        b.head, b.tail = h, t
        b.align_roll(Vector((0, -1, 0)))
        if p:
            b.parent = data.edit_bones[p]
    bpy.ops.object.mode_set(mode="OBJECT")
    data.display_type = "STICK"
    ob.show_in_front = True
    for pb in ob.pose.bones:
        pb.rotation_mode = "QUATERNION"
    return ob


def hero(arm, collection):
    """Chasseur manga : tête forte, cheveux en pointes, veste courte à emblème, écharpe, gants et bottes épais."""
    b = mk.Builder()
    # ---- bassin, torse
    b.loft([((0, 0, 2.02), 0.50, 0.36), ((0, 0, 2.2), 0.70, 0.44), ((0, 0, 2.62), 0.62, 0.40)], m("pants"), "LowerTorso", power=2.6)
    b.loft([((0, 0, 2.5), 0.68, 0.45), ((0, 0, 2.68), 0.67, 0.44)], m("belt"), "LowerTorso", power=2.6)
    b.box((0, -0.46, 2.59), (0.26, 0.08, 0.24), m("gold"), "LowerTorso")
    b.box((-0.5, 0.36, 2.42), (0.36, 0.26, 0.42), m("belt"), "LowerTorso")
    b.box((-0.5, 0.5, 2.5), (0.12, 0.06, 0.14), m("gold"), "LowerTorso")
    b.loft([((0, 0, 2.6), 0.60, 0.38), ((0, 0, 3.0), 0.66, 0.42)], m("ink"), "UpperTorso", power=2.4)
    b.loft([((0, 0, 2.80), 0.80, 0.52), ((0, 0, 2.94), 0.84, 0.54), ((0, 0, 3.4), 0.92, 0.55), ((0, 0, 3.9), 0.98, 0.52), ((0, 0, 4.18), 0.72, 0.42),
            ((0, 0, 4.3), 0.36, 0.3)], m("coat"), "UpperTorso", seg=18, power=2.7)
    b.loft([((0, 0, 2.74), 0.83, 0.55), ((0, 0, 2.92), 0.86, 0.565)], m("coat_dk"), "UpperTorso", seg=18, power=2.7)
    b.box((0, -0.55, 3.4), (0.10, 0.05, 1.0), m("coat_dk"), "UpperTorso")
    # emblème au dos : un crochet (vu par la caméra pendant toute la capture)
    pts = [(0.0, 3.92), (0.0, 3.42)] + [(0.24 - 0.24 * math.cos(a), 3.42 - 0.26 * math.sin(a)) for a in (0.5, 1.1, 1.7, 2.3, 2.9)]
    b.loft([((x - 0.30, 0.555, z), 0.075, 0.035) for x, z in pts], m("coat_dk"), "UpperTorso", seg=8, up=(0, 1, 0), power=4)
    b.spike((0.18, 0.555, 3.42), (0.02, 0.555, 3.62), 0.15, m("coat_dk"), "UpperTorso", up=(0, 1, 0), flat_=0.24)
    b.loft([((-0.30 + 0.13 * math.cos(a), 0.555, 3.98 + 0.13 * math.sin(a)), 0.05, 0.035) for a in [i / 10 * math.tau for i in range(11)]],
           m("coat_dk"), "UpperTorso", seg=6, up=(0, 1, 0))
    # ---- écharpe
    ring = [i / 14 * math.tau for i in range(15)]
    b.loft([((0.44 * math.cos(a), 0.40 * math.sin(a), 4.30 + 0.05 * math.sin(a * 2)), 0.17, 0.19) for a in ring], m("scarf"), "UpperTorso", seg=8, up=(0, 0, 1))
    # pans de l'écharpe qui volent (prototype : hors squelette R15, à recréer en accessoire ou à omettre)
    first = len(b.w)
    b.loft([((0.42, 0.36, 4.28), 0.15, 0.07), ((0.95, 0.62, 4.40), 0.21, 0.045), ((1.50, 0.80, 4.22), 0.24, 0.045), ((2.05, 1.05, 4.46), 0.23, 0.045),
            ((2.55, 1.15, 4.36), 0.17, 0.04), ((2.80, 1.22, 4.42), 0.02, 0.02)], m("scarf"), "UpperTorso", seg=8, up=(0, 1, 0.3), power=3)
    b.loft([((0.40, 0.38, 4.20), 0.13, 0.07), ((0.85, 0.72, 4.12), 0.17, 0.045), ((1.35, 1.0, 3.88), 0.19, 0.045), ((1.85, 1.25, 3.98), 0.14, 0.04),
            ((2.05, 1.32, 3.94), 0.02, 0.02)], m("scarf_dk"), "UpperTorso", seg=8, up=(0, 1, 0.3), power=3)
    b.w[first:] = [scarf_weights(v[0]) for v in b.v[first:]]
    # ---- tête
    hz = 4.98
    b.ball((0, 0, hz), 0.70, m("skin"), "Head", (0.98, 0.95, 0.98), 18, 12)
    b.loft([((0, -0.30, hz - 0.32), 0.40, 0.30), ((0, -0.36, hz - 0.62), 0.20, 0.17)], m("skin"), "Head")
    for s in (1, -1):
        b.ball((0.69 * s, 0.05, hz - 0.08), 0.15, m("skin"), "Head", (0.5, 0.9, 1.2))
        b.ball((0.27 * s, -0.585, hz - 0.06), 0.165, m("eye"), "Head", (0.95, 0.40, 1.15))
        b.ball((0.245 * s, -0.625, hz - 0.07), 0.13, m("iris"), "Head", (0.85, 0.32, 1.12))
        b.ball((0.24 * s, -0.655, hz - 0.07), 0.07, m("ink"), "Head", (0.9, 0.3, 1.2))
        b.ball((0.21 * s, -0.678, hz - 0.01), 0.035, m("eye"), "Head", (1, 0.3, 1))
        # paupière et sourcil froncés : regard déterminé
        b.loft([((0.08 * s, -0.69, hz + 0.015), 0.045, 0.04), ((0.28 * s, -0.665, hz + 0.085), 0.055, 0.045), ((0.48 * s, -0.55, hz + 0.13), 0.03, 0.03)],
               m("ink"), "Head", seg=6)
        b.loft([((0.07 * s, -0.70, hz + 0.10), 0.05, 0.04), ((0.46 * s, -0.58, hz + 0.29), 0.04, 0.035)], m("hair"), "Head", seg=6)
    b.box((0, -0.62, hz - 0.37), (0.24, 0.06, 0.09), m("ink"), "Head")
    b.box((0, -0.64, hz - 0.37), (0.20, 0.05, 0.045), m("eye"), "Head")
    # cheveux : calotte + mèches vers l'arrière et le haut
    b.ball((0, 0.09, hz + 0.12), 0.74, m("hair"), "Head", (1.02, 0.98, 0.95), 18, 12)
    # cheveux en bataille : rangées de mèches couchées sur le crâne, pointes vers l'extérieur (lisibles de dos)
    o = Vector((0, 0.09, hz + 0.12))
    rows = ((62, 5, 0.62, 0.55), (28, 7, 0.66, 0.12), (-4, 7, 0.62, -0.25), (-34, 5, 0.50, -0.6))  # hauteur, nombre, longueur, élan
    for q, (el, n, ln, lift) in enumerate(rows):
        for i in range(n):
            az = math.radians(-105 + 210 * (i + (0.5 if q % 2 else 0.25)) / n)
            e = math.radians(el)
            nrm = Vector((math.sin(az) * math.cos(e), math.cos(az) * math.cos(e), math.sin(e)))
            flow = (nrm * 0.62 + Vector((math.sin(az) * 0.35, 0.35, lift))).normalized()
            base = o + nrm * 0.50
            k = ln * (1.12 if (i + q) % 2 else 0.9)
            b.spike(base, base + flow * (k + 0.28), 0.30, m("hair_lt" if q == 0 and i % 2 else "hair"), "Head", nrm * 0.07, 0.6, up=tuple(nrm))
    front = [
        ((0.10, -0.40, hz + 0.62), (0.34, -0.88, hz + 0.24), 0.26, (0, -0.16, 0.12)),
        ((-0.18, -0.38, hz + 0.62), (-0.44, -0.84, hz + 0.16), 0.26, (0, -0.16, 0.12)),
        ((0.46, -0.28, hz + 0.45), (0.74, -0.60, hz - 0.10), 0.22, (0.08, -0.08, 0.05)),
        ((-0.46, -0.28, hz + 0.45), (-0.74, -0.58, hz - 0.14), 0.22, (-0.08, -0.08, 0.05)),
    ]
    for a, t, r, k in front:
        b.spike(a, t, r, m("hair"), "Head", k, 0.62)
    # bandeau
    b.loft([((0.75 * math.cos(a), 0.09 + 0.725 * math.sin(a), hz + 0.30 - 0.05 * math.sin(a)), 0.09, 0.035) for a in [i / 24 * math.tau for i in range(25)]],
           m("gold"), "Head", seg=6, up=(0, 0, 1))
    # ---- bras et jambes
    for side, s in (("Left", 1), ("Right", -1)):
        ax, lx = 1.473 * s, 0.498 * s
        U, L, H = side + "UpperArm", side + "LowerArm", side + "Hand"
        b.ball((1.10 * s, 0, 3.93), 0.42, m("coat"), U, (1.05, 0.98, 0.95))
        b.loft([((1.12 * s, 0, 3.95), 0.38, 0.38), ((1.30 * s, 0, 3.66), 0.37, 0.37), ((1.41 * s, 0, 3.42), 0.36, 0.36)], m("coat"), U)
        b.loft([((1.385 * s, 0, 3.47), 0.40, 0.40), ((1.43 * s, 0, 3.36), 0.40, 0.40)], m("coat_dk"), U)
        b.loft([((1.40 * s, 0, 3.42), 0.24, 0.24), ((ax, 0, 3.24), 0.23, 0.23)], m("skin"), U)
        b.ball((ax, 0, 3.265), 0.235, m("skin"), L)
        b.loft([((ax, 0, 3.26), 0.23, 0.23), ((ax, 0, 2.98), 0.25, 0.25), ((ax, 0, 2.80), 0.22, 0.22)], m("skin"), L)
        b.loft([((ax, 0, 2.90), 0.30, 0.30), ((ax, 0, 2.80), 0.33, 0.33), ((ax, 0, 2.46), 0.25, 0.25)], m("glove"), L)
        b.loft([((ax, 0, 2.93), 0.32, 0.32), ((ax, 0, 2.86), 0.35, 0.35)], m("gold"), L)
        # poing fermé : paume, quatre doigts repliés vers la paume, pouce
        b.loft([((ax, 0, 2.50), 0.22, 0.24), ((ax, 0, 2.34), 0.27, 0.32), ((ax, 0, 2.14), 0.25, 0.30)], m("glove"), H, power=2.8)
        for q in range(4):
            y = -0.235 + q * 0.155
            b.loft([((ax + 0.08 * s, y, 2.10), 0.085, 0.085), ((ax - 0.12 * s, y, 2.04), 0.09, 0.09), ((ax - 0.30 * s, y, 2.12), 0.085, 0.085),
                    ((ax - 0.32 * s, y, 2.27), 0.075, 0.075)], m("skin"), H, seg=7)
        b.loft([((ax - 0.10 * s, -0.30, 2.40), 0.09, 0.09), ((ax - 0.30 * s, -0.36, 2.28), 0.085, 0.085)], m("skin"), H, seg=7)
        T, K, F = side + "UpperLeg", side + "LowerLeg", side + "Foot"
        b.ball((0.46 * s, 0, 2.15), 0.42, m("pants"), T, (0.95, 1, 0.9))
        b.loft([((0.46 * s, 0, 2.16), 0.41, 0.42), ((lx, 0, 1.75), 0.42, 0.43), ((lx, 0, 1.30), 0.35, 0.36)], m("pants"), T)
        b.ball((lx, 0, 1.272), 0.355, m("pants"), K)
        b.loft([((lx, 0, 1.27), 0.35, 0.355), ((lx, 0, 1.02), 0.38, 0.39), ((lx, 0, 0.88), 0.30, 0.31)], m("pants"), K)
        b.loft([((lx, 0.02, 0.24), 0.27, 0.29), ((lx, 0, 0.62), 0.31, 0.33), ((lx, 0, 0.84), 0.37, 0.39)], m("boot"), K)
        b.loft([((lx, 0, 0.80), 0.40, 0.42), ((lx, 0, 0.94), 0.41, 0.43)], m("boot_dk"), K)
        b.box((lx, -0.36, 0.60), (0.34, 0.12, 0.10), m("gold"), K)
        b.loft([((lx, 0.34, 0.17), 0.24, 0.17), ((lx, 0.14, 0.23), 0.29, 0.23), ((lx, -0.30, 0.20), 0.33, 0.20), ((lx, -0.62, 0.15), 0.29, 0.14),
                ((lx, -0.72, 0.13), 0.16, 0.10)], m("boot"), F, up=(0, 0, 1), power=2.5)
        b.loft([((lx, 0.37, 0.05), 0.25, 0.05), ((lx, -0.30, 0.05), 0.35, 0.05), ((lx, -0.76, 0.05), 0.22, 0.05)], m("boot_dk"), F, up=(0, 0, 1), power=3)
    ob = b.build("Player_Manga", collection, arm)
    mk.outline(ob, 0.032)
    return ob


def blocky(arm, collection):
    """Avatar R15 standard (15 blocs) sur le même squelette : preuve de compatibilité."""
    b = mk.Builder()
    for n, (c, s) in BLOCKS.items():
        col = "f2c14e" if ("Arm" in n or "Hand" in n or n == "Head") else "2f6fd0" if "Torso" in n else "4a9a4a"
        b.box(c, tuple(x * 0.985 for x in s), mk.flat(col), n)
    ob = b.build("Player_R15_Blocks", collection, arm)
    mk.outline(ob, 0.03)
    return ob


# =================================================================== POSE
def frame(d, f):
    """Repère orthonormé : axe d, face f."""
    d = Vector(d).normalized()
    f = Vector(f)
    f = (f - d * f.dot(d)).normalized()
    return Matrix((d, f, d.cross(f))).transposed()


def two_bone(a, t, l1, l2, pole):
    """Milieu d'une chaîne de deux os allant de a vers t, pliée du côté pole ; renvoie aussi le bout atteint."""
    a, t = Vector(a), Vector(t)
    d = t - a
    L = min(d.length, (l1 + l2) * 0.9995)
    d.normalize()
    x = (l1 * l1 - l2 * l2 + L * L) / (2 * L)
    h = math.sqrt(max(0, l1 * l1 - x * x))
    p = Vector(pole) - d * Vector(pole).dot(d)
    return a + d * x + p.normalized() * h, a + d * L


def euler(pitch, roll, yaw):
    """Degrés, repère du modèle : pitch > 0 = se penche en avant, roll > 0 = vers sa gauche, yaw > 0 = tourne à gauche."""
    r = math.radians
    return Matrix.Rotation(r(yaw), 3, "Z") @ Matrix.Rotation(r(roll), 3, "Y") @ Matrix.Rotation(r(pitch), 3, "X")


def solve(p):
    """Résout une posture. p : pelvis (position, rotation), chest, head (rotations monde), hands / feet
    {side: (cible du poignet / de la cheville, matrice 3x3 monde ou None, pôle)}. Tout en repère du modèle."""
    rest = {n: Vector(j[1]) for n, j in J.items()}
    R, pos = {}, {}
    pos["LowerTorso"], R["LowerTorso"] = Vector(p["pelvis"][0]), p["pelvis"][1]

    def child(n):
        par = J[n][0]
        return pos[par] + R[par] @ (rest[n] - rest[par])

    pos["UpperTorso"], R["UpperTorso"] = child("UpperTorso"), p["chest"]
    pos["Head"], R["Head"] = child("Head"), p["head"]
    short = {}
    for part, A, B, E in (("hands", "UpperArm", "LowerArm", "Hand"), ("feet", "UpperLeg", "LowerLeg", "Foot")):
        for side, (target, rot, pole) in p[part].items():
            a, b, e = side + A, side + B, side + E
            pos[a] = child(a)
            l1, l2 = (rest[b] - rest[a]).length, (rest[e] - rest[b]).length
            mid, end = two_bone(pos[a], target, l1, l2, pole)
            short[e] = (Vector(target) - end).length
            # le pli (coude vers l'arrière, genou vers l'avant) donne la face de l'os
            face = Vector((0, 1, 0)) if part == "hands" else Vector((0, -1, 0))
            bend = mid - (pos[a] + end) / 2
            bend = bend if bend.length > 0.02 else Vector(pole)
            R[a] = frame(mid - pos[a], bend) @ frame(rest[b] - rest[a], face).transposed()
            pos[b] = mid
            R[b] = frame(end - mid, bend) @ frame(rest[e] - rest[b], face).transposed()
            pos[e] = end
            R[e] = rot if rot is not None else R[b]
    return pos, R, short


def pose(arm, p):
    """Applique une posture résolue par solve()."""
    pos, R, short = solve(p)
    for n in J:
        rb = arm.data.bones[n].matrix_local.to_3x3()
        M = (R[n] @ rb).to_4x4()
        M.translation = pos[n]
        arm.pose.bones[n].matrix = M
        bpy.context.view_layer.update()
    return pos, R, short
