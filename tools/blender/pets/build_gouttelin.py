"""Gouttelin (familier Rare) : goutte d'eau flottante, mèche enroulée, nageoires, bulles colorées.

  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup \
      --python tools\\blender\\pets\\build_gouttelin.py -- --out assets\\pets\\gouttelin
Peint opaque (transparence simulée par les couleurs). Le corps flotte à FLOAT pixels du sol.
"""

import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pet_kit import cube, finish, gem_material, mk, near, noise, pick, vk  # noqa: E402

HEX = {
    "rim": "4f90d2", "rim_dk": "3a78c0", "rim_lt": "a9cdf6", "foam": "dbe9ff", "water": "68c0e2", "water_dk": "50a4dc",
    "water_lt": "7fd6e6", "low": "93eaf0", "ink": "151438", "ink_lt": "2b2a5c", "white": "f4f8ff",
}
mk.setup("Gouttelin", HEX, {}, px_height=464, height=2.1, texel=0.05, seed=5)
C = 13
mk.group("Body_Grp", (0, 0, 180))
mk.group("Curl_Grp", (0, 0, 385), "Body_Grp")
mk.group("FinL_Grp", (138, 8, 165), "Body_Grp")
mk.group("FinR_Grp", (-138, 8, 165), "Body_Grp")
G = "Body_Grp"

Z_ = [0, 14, 28, 40, 54, 72, 92, 112, 142, 242, 254, 282, 302, 322, 342, 357, 372, 387, 400]
W_ = [26, 42, 60, 84, 100, 116, 130, 142, 150, 150, 142, 132, 122, 108, 94, 80, 64, 50, 38]


def half(z):
    return np.interp(z, Z_, W_)


def body(X, Y, Z):
    w = half(Z)
    return (np.abs(X) / w) ** 2.4 + (np.abs(Y) / w) ** 2.4 < 1


EYE = [".KKKK", "KKWKK", "KKKKK", "KKKKK", "KKKKK", ".PPP."]


def eye_at(x, z):
    """Yeux ronds en pixels, reflet en haut vers le centre comme sur la planche."""
    for x0 in (-104, 39):
        a, b = int((x - x0) // C), int((247 - z) // C)
        if 0 <= a < 5 and 0 <= b < 6:
            c = (EYE[b] if x0 < 0 else EYE[b][::-1])[a]
            if c != ".":
                return {"K": "ink", "P": "ink_lt", "W": "white"}[c]
    return None


def water(x, y, z, n):
    w = half(z)
    r = noise(x, y, z, *n)
    if y < -60:
        e = eye_at(x, z)
        if e:
            return e
    if n[2] < 0:
        return pick(r, "rim", "water_lt", "rim_dk")
    a = abs(x) if n[1] else abs(y) if n[0] else min(abs(x), abs(y))
    if n[2] and w - a < C * 2:
        return pick(r, "foam", "rim_lt", "rim_lt", "rim")
    e = w - a
    if n[0] and abs(x) < 0.8 * w and e < C * 3:  # petites marches de la face avant ou arrière : pas de contour
        return mk.mix("water_lt", "rim_lt", 0.4 * r)
    if e < C * 1.3:
        return pick(noise(a, z // 13, 2), "rim_lt", "rim", "foam", "rim")
    if z > 372:
        return pick(r, "rim", "rim_dk", "rim_lt")
    if (n[1] < 0 or n[2]) and y < 0 and x < 0 or (n[1] > 0 or n[2]) and y > 0 and x > 0:  # grand reflet blanc en haut à gauche
        if 268 < z < 330 and 26 < e - (z - 268) * 0.1 < 66:
            return "foam" if r < 0.8 else "white"
    if e < C * 3 and (z > 250 or e < C * 2):
        return pick(r, "rim", "water_dk", "rim_dk") if z > 120 else pick(r, "low", "rim_lt", "water_lt")
    if z < 66:
        return pick(r, "water_lt", "low", "water")
    if z < 92:
        return pick(r, "low", "low", "c4f6f6")
    if z > 215:
        return mk.mix("water", "rim", min(1, (z - 215 + 40 * (r - 0.5)) / 170) if z > 235 else 0.0)
    return mk.mix("water_lt", "water", min(1, max(0, (z - 92) / 130)))


mk.vgrid("Drop", G, C, (-156, -156, 0), (156, 156, 403), body, water, jitter=0.025)
cube("MouthA", (0, -154, 180), (52, 14, 15), "ink", G, ch=0)
cube("MouthB", (0, -153, 167), (26, 12, 13), "ink", G, ch=0)

# mèche enroulée, dans un plan en diagonale : visible de face (vers la gauche du familier) et de côté (vers l'avant)
curl = near([(-10, 380), (-6, 412), (14, 438), (48, 448), (84, 440), (100, 418), (92, 402)])


def curl_fill(X, Y, Z):
    d = curl(X, Z)
    return (d < np.interp(Z, [380, 402, 445], [40, 24, 19])) & (np.abs(Y) < 19.5)


def curl_col(x, y, z, n):
    r = noise(x, y, z, *n)
    if n[1] and curl(x, z) < 14:
        return pick(r, "9fdcec", "b8ecf2", "8fd0ea")
    return pick(r, "rim_lt", "foam", "rim", "rim_lt")


mk.vgrid("Curl", "Curl_Grp", C, (-52, -19.5, 378), (130, 19.5, 469), curl_fill, curl_col, rot=(0, 0, -42))

# nageoires
fin = near([(128, 158), (168, 134), (200, 106)])


def fin_fill(X, Y, Z):
    return (fin(X, Z) < np.interp(X, [128, 175, 200], [24, 33, 31])) & (np.abs(Y - 14) < np.interp(X, [128, 190], [26, 34]))


def fin_col(x, y, z, n):
    r = noise(x, y, z, *n)
    if n[0] > 0 and x > 200 and abs(y - 14) < 20 and 80 < z < 130:
        return pick(r, "9fe4ee", "water_lt", "c4f2f6")
    if fin(x, z) > 20 or n[2] > 0:
        return pick(r, "rim_lt", "rim", "foam", "rim_lt")
    return pick(r, "water_lt", "9fe4ee", "water_lt", "water")


mk.vgrid("Fin", "Fin{s}_Grp", C, (114, -25, 66), (244, 53, 196), fin_fill, fin_col, sym=True)


# bulles à moitié sorties de la surface
def bubble(name, x, y, z, r, col):
    for o in mk.ball(name, (x, y, z), r, mk.mix(col, "8fd8ea", 0.25), G, col_top=mk.mix(col, "ffffff", 0.6)):
        o.data.materials.clear()
        o.data.materials.append(gem_material(0.2, 0.15))
    s = 1 if y > 0 else -1
    cube(name + "_Hi", (x - r * 0.35 * -s, y + s * r * 0.72, z + r * 0.38), r * 0.34, "white", G, ch=0)


def skin(x, z):
    w = half(z)
    return w * (1 - (abs(x) / w) ** 2.4) ** (1 / 2.4)


for i, (x, z, r, c, s) in enumerate((
    (-70, 135, 16, "6fd8f0", -1), (45, 126, 23, "f0e08a", -1), (-15, 87, 25, "dc8fe8", -1), (-27, 272, 15, "7df0d0", -1),
    (22, 235, 21, "5fdcf4", 1), (-42, 202, 18, "d08fea", 1), (13, 169, 24, "c98cec", 1), (-48, 147, 18, "74ecc4", 1), (65, 136, 14, "8cc8ff", 1),
)):
    bubble(f"Bubble{i}", x, s * (skin(x, z) - r * 0.35), z, r, c)
# grosse goutte derrière la mèche
bubble("BackDrop", 0, 74, 356, 40, "9fd4f0")
# légère lueur propre : l'eau ne vire pas au gris dans l'ombre
nt = mk._paint().node_tree
b = next(q for q in nt.nodes if q.type == "BSDF_PRINCIPLED")
nt.links.new(next(q for q in nt.nodes if q.type == "TEX_IMAGE").outputs["Color"], b.inputs["Emission Color"])
b.inputs["Emission Strength"].default_value = 0.18
b.inputs["Roughness"].default_value = 0.35
vk.ground()
FLOAT = 26
vk.S["root"].location.z += FLOAT * vk.S["u"]
finish("gouttelin")
