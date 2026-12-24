"""Génère les ciels originaux du jeu (6 faces par ciel, nuages voxel), avec le numpy fourni par Blender.

Usage (racine du dépôt) :
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup --python tools\\blender\\generate_skies.py -- assets\\skies [Hub] [EnchantedForest]
Écrit assets/skies/<Ciel>/<Ciel>_{ft,bk,lf,rt,up,dn}.png et <Ciel>_panorama.png (contrôle).
Chaque pixel est calculé à partir de sa direction dans le ciel : les faces se raccordent sans couture.
"""

import struct
import sys
import zlib
from functools import lru_cache
from pathlib import Path

import numpy as np

SIZE = 1024
STRIP = 64  # lignes calculées à la fois
SAMPLES = 2  # sur-échantillonnage (anticrénelage)
TABLE = 512  # demi-largeur de la grille de nuages, en cases
LAYERS = 40  # tranches d'épaisseur des nuages

# Face -> (avant, droite, haut) vus depuis le centre, nord = -Z. Orientation relevée dans Studio (22/12/2026) avec une
# mire : SkyboxLf est à l'EST (+X), SkyboxRt à l'ouest ; Up et Dn sont tournées d'un quart de tour.
FACES = {
    "ft": ((0, 0, -1), (1, 0, 0), (0, 1, 0)),
    "bk": ((0, 0, 1), (-1, 0, 0), (0, 1, 0)),
    "lf": ((1, 0, 0), (0, 0, 1), (0, 1, 0)),
    "rt": ((-1, 0, 0), (0, 0, -1), (0, 1, 0)),
    "up": ((0, 1, 0), (0, 0, -1), (1, 0, 0)),
    "dn": ((0, -1, 0), (0, 0, -1), (-1, 0, 0)),
}

SKIES = {
    # Grand jour clair, nuages blancs
    "Hub": {
        "seed": 11,
        "gradient": [(0.0, "bfe9ff"), (0.18, "86d0fb"), (0.5, "459fee"), (1.0, "1f6fd0")],
        "below": [(0.0, "bfe9ff"), (0.5, "8fd0f5"), (1.0, "6db8ea")],
        "cloud_light": "ffffff",
        "cloud_shade": "b9d6f2",
        "sea_light": "ffffff",
        "sea_shade": "a9cdee",
        "coverage": 0.60,
        "stars": 0,
        "aurora": None,
        "moon": None,
    },
    # Ciel enchanté : turquoise à l'horizon, violet au-dessus, aurores, étoiles et grande lune
    "EnchantedForest": {
        "seed": 29,
        "gradient": [(0.0, "8ff5dc"), (0.12, "5fd3d6"), (0.34, "6b83dc"), (0.62, "6a48bd"), (1.0, "3d2389")],
        "below": [(0.0, "8ff5dc"), (0.4, "55b9c4"), (1.0, "4a5fae")],
        "cloud_light": "f3c8ff",
        "cloud_shade": "8b6fd6",
        "sea_light": "b9fff0",
        "sea_shade": "5f9fd0",
        "coverage": 0.65,
        "stars": 0.16,  # part des cases du ciel qui ont une étoile
        "aurora": ("7dffd0", "c68bff"),
        "moon": ((0.62, 0.42, -0.66), 0.115, "fff6dc", "e6d3f5"),
    },
    # Désert mystérieux : horizon de sable doré, turquoise profond au-dessus, nuages pêche et mer de sable en dessous.
    # Soleil en gros pixels, dans la direction du soleil de la place (ClockTime 14.5) : les ombres restent justes.
    "AncientDesert": {
        "seed": 47,
        "gradient": [(0.0, "ffcf7a"), (0.07, "ffab4e"), (0.17, "ff8f5c"), (0.30, "f0a08c"), (0.44, "6fcac4"), (0.68, "1f9fb8"), (1.0, "0c5f8c")],
        "below": [(0.0, "ffcf7a"), (0.35, "f0a24e"), (1.0, "a85a2c")],
        "cloud_light": "fff3cf",
        "cloud_shade": "e07a5c",
        "sea_light": "ffdf9a",
        "sea_shade": "cf7a40",
        "coverage": 0.62,
        "stars": 0,
        "aurora": None,
        "moon": ((-0.558, 0.728, -0.399), 0.13, "fffbe6", "fff6d2"),
        "rays": (16, "fff0b0"),  # nombre de rayons du soleil, couleur
    },
    # Volcan maudit : nuages de cendre brune éclairés par la lave, braise à l'horizon, presque noir au zénith
    "CursedVolcano": {
        "seed": 83,
        "gradient": [(0.0, "d9873f"), (0.10, "b0622f"), (0.28, "70402a"), (0.55, "3a2521"), (1.0, "1c1417")],
        "below": [(0.0, "d9873f"), (0.35, "a04a22"), (1.0, "4a1f18")],
        "cloud_light": "8a5a3a",
        "cloud_shade": "4a2f27",
        "sea_light": "c2703a",
        "sea_shade": "5a2a20",
        "coverage": 0.54,
        "stars": 0,
        "aurora": None,
        "moon": None,
    },
    # Montagnes glacées : nuit polaire claire, grandes aurores vertes et violettes, mer de brume bleue
    "FrozenMountains": {
        "seed": 101,
        "gradient": [(0.0, "bfeaf7"), (0.10, "8ccbea"), (0.28, "5a90d2"), (0.55, "36509f"), (1.0, "1b2559")],
        "below": [(0.0, "bfeaf7"), (0.4, "7fb4dc"), (1.0, "41639f")],
        "cloud_light": "e9f7ff",
        "cloud_shade": "86a9d8",
        "sea_light": "dff4ff",
        "sea_shade": "7fa6d2",
        "coverage": 0.67,
        "stars": 0.14,
        "aurora": ("6dffc4", "a98bff"),
        "moon": ((0.62, 0.42, -0.66), 0.085, "f4fbff", "cfe2f8"),
    },
    # Îles célestes : coucher de soleil doré, mer de nuages pêche ; soleil dans la direction de celui de la place
    "SkyIslands": {
        "seed": 131,
        "gradient": [(0.0, "ffe0a0"), (0.08, "ffc67c"), (0.20, "ffa98a"), (0.36, "e59ac0"), (0.60, "7f9ee0"), (1.0, "3f68bf")],
        "below": [(0.0, "ffe0a0"), (0.35, "ffc08a"), (1.0, "c98aa8")],
        "cloud_light": "fff6e2",
        "cloud_shade": "f0a48a",
        "sea_light": "fff0cf",
        "sea_shade": "eda486",
        "coverage": 0.55,
        "stars": 0,
        "aurora": None,
        "moon": ((-0.558, 0.728, -0.399), 0.12, "fffdf0", "fff0b8"),
        "rays": (16, "ffe9a0"),
    },
    # Dimension mystérieuse : néant violet, lueur magenta à l'horizon, étoiles serrées
    "ForgottenDimension": {
        "seed": 167,
        "gradient": [(0.0, "a64fb8"), (0.09, "7a3a9c"), (0.26, "482672"), (0.55, "241643"), (1.0, "0e0a1e")],
        "below": [(0.0, "a64fb8"), (0.3, "5c2c80"), (1.0, "1a1030")],
        "cloud_light": "8a4fb0",
        "cloud_shade": "3a2360",
        "sea_light": "8c4aa8",
        "sea_shade": "35205a",
        "coverage": 0.62,
        "stars": 0.26,
        "aurora": ("ff6fe0", "7a5cff"),
        "moon": ((0.62, 0.42, -0.66), 0.10, "f4dcff", "c58ae8"),
    },
}


def rgb(code):
    return np.array([int(code[i : i + 2], 16) / 255 for i in (0, 2, 4)])


def ramp(t, stops):
    xs = [s[0] for s in stops]
    cs = np.array([rgb(s[1]) for s in stops])
    return np.stack([np.interp(t, xs, cs[:, c]) for c in range(3)], axis=-1)


def hash2(ix, iz, seed):
    h = (ix.astype(np.int64) * 374761393 + iz.astype(np.int64) * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFF) / 65535.0


def noise(x, z, seed):
    ix, iz = np.floor(x), np.floor(z)
    fx, fz = x - ix, z - iz
    fx, fz = fx * fx * (3 - 2 * fx), fz * fz * (3 - 2 * fz)
    a, b = hash2(ix, iz, seed), hash2(ix + 1, iz, seed)
    c, d = hash2(ix, iz + 1, seed), hash2(ix + 1, iz + 1, seed)
    return (a * (1 - fx) + b * fx) * (1 - fz) + (c * (1 - fx) + d * fx) * fz


def cloud_height(cx, cz, seed, coverage):
    """Épaisseur (0 = vide, sinon 1 à 3 blocs) du nuage dans la case (cx, cz)."""
    n = 0.68 * noise(cx / 7.0, cz / 7.0, seed) + 0.32 * noise(cx / 2.7, cz / 2.7, seed + 5)
    return np.where(n > coverage, 1 + np.minimum(2, np.floor((n - coverage) * 16)), 0)


@lru_cache(maxsize=None)
def height_table(seed, coverage):
    """cloud_height précalculé (les rayons tombent des millions de fois dans les mêmes cases)."""
    axis = np.arange(-TABLE, TABLE)
    cx, cz = np.meshgrid(axis, axis, indexing="ij")
    # Moins de nuages juste au-dessus et en dessous du regard : le ciel reste dégagé au zénith
    clear = coverage + 0.22 * np.exp(-(cx**2 + cz**2) / 6.0**2)
    return cloud_height(cx.astype(float), cz.astype(float), seed, clear).astype(np.int8), hash2(cx, cz, seed + 9)


def slab(color, d, seed, coverage, height, cell, light, shade, haze, above):
    """Couche de nuages en blocs. above = au-dessus du regard (on voit le dessous et les côtés), sinon mer de nuages."""
    vertical = np.abs(d[..., 1])
    visible = (d[..., 1] > 0.035) if above else (d[..., 1] < -0.035)
    safe = np.maximum(vertical, 0.03)
    done = ~visible
    heights, tints = height_table(seed, coverage)
    for k in range(LAYERS):
        part = k / (LAYERS - 1)  # 0 = côté du regard
        plane = height + part * 3 * cell * 0.55
        x, z = d[..., 0] / safe * plane, d[..., 2] / safe * plane
        cx = np.clip(np.floor(x / cell).astype(int) + TABLE, 0, 2 * TABLE - 1)
        cz = np.clip(np.floor(z / cell).astype(int) + TABLE, 0, 2 * TABLE - 1)
        blocks = heights[cx, cz]
        # Vu d'en dessous, la base est plate ; vu d'en haut, ce sont les sommets qui sont en relief
        solid = blocks > part * 3 if above else (blocks > 0) & (blocks >= (1 - part) * 3)
        hit = solid & ~done
        if not hit.any():
            continue
        if above:
            tone = 0.30 if k == 0 else 0.55 + 0.45 * part
        else:
            tone = 1.0 - 0.6 * part
        tint = 0.06 * (tints[cx, cz] - 0.5)
        mix = np.clip(tone + tint, 0, 1)[..., None]
        cloud = shade * (1 - mix) + light * mix
        fade = np.clip((vertical - 0.035) / 0.16, 0, 1)[..., None] ** 0.8
        mixed = haze * (1 - fade) + cloud * fade
        opacity = np.clip((vertical - 0.035) / 0.05, 0, 1)[..., None] * 0.96
        color = np.where(hit[..., None], color * (1 - opacity) + mixed * opacity, color)
        done = done | hit
    return color


def shade_sky(d, sky):
    up = d[..., 1]
    color = np.where((up >= 0)[..., None], ramp(np.clip(up, 0, 1), sky["gradient"]), ramp(np.clip(-up, 0, 1), sky["below"]))
    haze = rgb(sky["gradient"][0][1])

    if sky["stars"]:
        # Étoiles carrées : une case sur N du cube des directions, position tirée par hachage
        axis = np.argmax(np.abs(d), axis=-1)
        major = np.take_along_axis(d, axis[..., None], -1)[..., 0]
        u = np.take_along_axis(d, ((axis + 1) % 3)[..., None], -1)[..., 0] / major
        v = np.take_along_axis(d, ((axis + 2) % 3)[..., None], -1)[..., 0] / major
        cells = 44
        cu, cv = np.floor(u * cells), np.floor(v * cells)
        face = (axis * 2 + (major > 0)) * 13 + sky["seed"]
        present = hash2(cu, cv, face) < sky["stars"]
        size = 0.03 + 0.05 * hash2(cu, cv, face + 100)
        du = u * cells - cu - 0.15 - 0.7 * hash2(cu, cv, face + 200)
        dv = v * cells - cv - 0.15 - 0.7 * hash2(cu, cv, face + 300)
        lit = present & (np.abs(du) < size) & (np.abs(dv) < size) & (up > 0.18)
        power = lit * np.clip((up - 0.18) * 3, 0, 1) * (0.5 + 0.5 * hash2(cu, cv, face + 400))
        color = color * (1 - power[..., None]) + power[..., None]

    if sky["aurora"]:
        low, high = (rgb(c) for c in sky["aurora"])
        angle = np.arctan2(d[..., 0], -d[..., 2])
        for i, base in enumerate((0.30, 0.46)):
            wave = base + 0.07 * np.sin(angle * 2 + i * 2.1) + 0.035 * np.sin(angle * 5 + i)
            t = (up - wave) / 0.26
            curtain = np.where((t > 0) & (t < 1), np.minimum(t / 0.10, 1) * (1 - np.clip(t, 0, 1)) ** 1.6, 0)
            steps = np.floor(angle / (2 * np.pi) * 180)
            curtain = curtain * (0.55 + 0.45 * hash2(steps, steps * 0 + i, 77))  # colonnes nettes, style voxel
            curtain = curtain * (0.65 + 0.35 * np.sin(angle * 1.0 + i * 2.6 + 0.8)) * 1.0
            tint = low * (1 - np.clip(t, 0, 1)[..., None]) + high * np.clip(t, 0, 1)[..., None]
            color = color * (1 - curtain[..., None]) + tint * curtain[..., None]

    if sky["moon"]:
        direction, radius, light, crater = sky["moon"]
        v = np.array(direction) / np.linalg.norm(direction)
        side = np.cross(v, (0, 1, 0))
        side /= np.linalg.norm(side)
        top = np.cross(side, v)
        front = d @ v > 0
        px, py = d @ side, d @ top
        if sky.get("rays"):
            # Rayons en marches d'escalier autour du soleil, un long sur deux
            count, ray_color = sky["rays"]
            turn = np.arctan2(py, px) / (2 * np.pi) * count
            index = np.floor(turn)
            reach = np.where(index % 2 == 0, 5.2, 3.2) * radius
            away = np.floor(np.hypot(px, py) / (radius / 3)) * (radius / 3)
            wedge = np.abs(turn - index - 0.5) < 0.26
            ray = wedge * front * np.clip(1 - away / reach, 0, 1) * 0.55
            color = color * (1 - ray[..., None]) + rgb(ray_color) * ray[..., None]
        glow = np.exp(-np.maximum(np.hypot(px, py) - radius, 0) / 0.09) * front * 0.45
        color = color * (1 - glow[..., None]) + rgb(light) * glow[..., None]
        pixel = radius / 9  # lune en gros pixels
        qx, qy = np.floor(px / pixel) + 0.5, np.floor(py / pixel) + 0.5
        disc = front & (np.hypot(qx, qy) < 9.2)
        holes = noise(qx / 2.6 + 40, qy / 2.6 + 40, 3) > 0.62
        color = np.where(disc[..., None], np.where(holes[..., None], rgb(crater), rgb(light)), color)

    args = (sky["coverage"], 1.0, 0.16)
    color = slab(color, d, sky["seed"], *args, rgb(sky["cloud_light"]), rgb(sky["cloud_shade"]), haze, True)
    color = slab(
        color, d, sky["seed"] + 50, sky["coverage"] - 0.13, 1.0, 0.2, rgb(sky["sea_light"]), rgb(sky["sea_shade"]), haze, False
    )
    return color


def write_png(path, image):
    data = (np.clip(image, 0, 1) * 255 + 0.5).astype(np.uint8)
    h, w, _ = data.shape
    raw = np.concatenate([np.zeros((h, 1), np.uint8), data.reshape(h, w * 3)], axis=1).tobytes()

    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))

    header = struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))


def downsample(image):
    h, w, c = image.shape
    return image.reshape(h // SAMPLES, SAMPLES, w // SAMPLES, SAMPLES, c).mean(axis=(1, 3))


def render_face(sky, face):
    n = SIZE * SAMPLES
    axis = (np.arange(n) + 0.5) / n * 2 - 1
    forward, right, top = (np.array(a, float) for a in FACES[face])
    strips = []
    for start in range(0, n, STRIP):  # par bandes : tient dans le cache du processeur, bien plus rapide
        u, v = np.meshgrid(axis, -axis[start : start + STRIP])
        d = forward + u[..., None] * right + v[..., None] * top
        d /= np.linalg.norm(d, axis=-1, keepdims=True)
        strips.append(downsample(shade_sky(d, sky)))
    return np.concatenate(strips)


def render_panorama(sky, width=1200):
    w, h = width, width // 2
    lon, lat = np.meshgrid((np.arange(w) + 0.5) / w * 2 * np.pi - np.pi, np.pi / 2 - (np.arange(h) + 0.5) / h * np.pi)
    d = np.stack([np.sin(lon) * np.cos(lat), np.sin(lat), -np.cos(lon) * np.cos(lat)], axis=-1)
    return shade_sky(d, sky)


def main():
    args = sys.argv[sys.argv.index("--") + 1 :]
    quick = "--preview" in args  # panorama seulement
    faces = [a[7:] for a in args if a.startswith("--face=")] or list(FACES)  # --face=ft : une seule face
    args = [a for a in args if not a.startswith("--")]
    out = Path(args[0])
    for name in args[1:] or SKIES:
        folder = out / name
        folder.mkdir(parents=True, exist_ok=True)
        if quick or len(faces) == len(FACES):
            write_png(folder / f"{name}_panorama.png", render_panorama(SKIES[name]))
        if not quick:
            for face in faces:
                write_png(folder / f"{name}_{face}.png", render_face(SKIES[name], face))
        print("ciel", name)


main()
