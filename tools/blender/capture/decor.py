"""Décor réel du jeu dans Blender : pièces lues dans Workspace.Map (Forêt enchantée), centimètres / centièmes de degré.

Fichier source : une pièce par ligne, relative à ORIGIN (Roblox) :
  forme (b bloc, c cylindre axe X), x, y, z, sx, sy, sz, rx, ry, rz (CFrame:ToOrientation), couleur, néon, transparence
Repère Blender de la scène : le joueur est à l'origine et regarde +Y ; X = sa droite ; Z = haut ; 1 unité = 1 stud.
"""

import math

import bpy
import numpy as np

ORIGIN = np.array([909.0, 24.2, 258.0])


def srgb(h):
    c = [int(h[i : i + 2], 16) / 255 for i in (0, 2, 4)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]


def basis(direction):
    """Matrice Roblox -> Blender pour un joueur qui regarde `direction` (x, z)."""
    d = np.array([direction[0], 0, direction[1]], float)
    d /= np.linalg.norm(d)
    right = np.cross(d, [0, 1, 0])
    return np.array([right, d, [0, 1, 0]])


def orientation(rx, ry, rz):
    a, b, c = (math.radians(v) for v in (rx, ry, rz))
    X = np.array([[1, 0, 0], [0, math.cos(a), -math.sin(a)], [0, math.sin(a), math.cos(a)]])
    Y = np.array([[math.cos(b), 0, math.sin(b)], [0, 1, 0], [-math.sin(b), 0, math.cos(b)]])
    Z = np.array([[math.cos(c), -math.sin(c), 0], [math.sin(c), math.cos(c), 0], [0, 0, 1]])
    return Y @ X @ Z


BOX_V = np.array([(x, y, z) for x in (-0.5, 0.5) for y in (-0.5, 0.5) for z in (-0.5, 0.5)])
BOX_F = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]


def cylinder(n=16):
    v = [(sx, 0.5 * math.cos(i / n * math.tau), 0.5 * math.sin(i / n * math.tau)) for sx in (-0.5, 0.5) for i in range(n)]
    f = [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    return np.array(v), f + [tuple(range(n))[::-1], tuple(range(n, 2 * n))]


def load(path, player, direction, collection, mats, view_range=420.0, behind=40.0):
    """Construit un objet « Decor » (opaque) et « DecorGlow » (néon). Renvoie la liste des blocs opaques proches."""
    B = basis(direction)
    P = np.array(player)
    groups = {0: ([], [], []), 1: ([], [], [])}
    near = []
    cyl = cylinder()
    for line in open(path, encoding="utf8"):
        q = line.strip().split(",")
        if len(q) != 13 or float(q[12]) > 60:
            continue
        v = [float(x) / 100 for x in q[1:10]]
        c = B @ (np.array(v[:3]) + ORIGIN - P)
        size = np.array(v[3:6])
        if c[1] < -behind or np.hypot(c[0], c[1]) > view_range:
            continue
        R = B @ orientation(*v[6:9])
        bv, bf = cyl if q[0] == "c" else (BOX_V, BOX_F)
        w = (bv * size) @ R.T + c
        V, F, C = groups[int(q[11])]
        o = sum(len(a) for a in V)
        V.append(w)
        # Les pièces de Roblox sont directes dans les deux repères : l'ordre des faces ne change pas
        F.extend(tuple(o + i for i in f) for f in bf)
        C.extend([srgb(q[10])] * len(bf))
        if np.hypot(c[0], c[1]) < 45:
            near.append((c, size, R))
    for neon, name in ((0, "Decor"), (1, "DecorGlow")):
        V, F, C = groups[neon]
        if not V:
            continue
        me = bpy.data.meshes.new(name)
        me.from_pydata(np.concatenate(V).tolist(), [], F)
        at = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        cols = np.ones((len(me.loops), 4), dtype=np.float32)
        i = 0
        for f, c in zip(F, C):
            cols[i : i + len(f), :3] = c
            i += len(f)
        at.data.foreach_set("color", cols.ravel())
        me.materials.append(mats[neon])
        me.update()
        ob = bpy.data.objects.new(name, me)
        collection.objects.link(ob)
    return near
