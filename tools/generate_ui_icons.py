"""Icônes originales de l'interface (remplacent les emojis) : dessins SVG -> modèles voxel -> planches PNG (Edge, Blender).

    py tools/generate_ui_icons.py assets/ui_icons <dossier temporaire>     1. dessins et couches
    blender ... --python tools/blender/build_ui_icons.py -- <dossier temporaire> assets/ui_icons/voxel [noms]     2. voxel
    py tools/generate_ui_icons.py assets/ui_icons                          3. planches

L'étape 3 écrit icons_1.png, icons_2.png (1024 x 1024, cases de 128) et src/shared/Config/IconConfig.luau.
Les ids publiés sont lus dans assets/ui_icons/image_ids.json. Bibliothèque standard uniquement.
Ajouter une icône = une ligne `icon(...)` À LA FIN (l'ordre fixe la case), relancer, republier la planche, mettre l'id à jour.
"""

import base64
import json
import math
import re
import subprocess
import sys
from pathlib import Path

CELL, COLUMNS = 128, 8
EDGE = r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"
INK = "#0b1130"  # contour bleu nuit (Theme.COLORS.OUTLINE)

# Dégradés verticaux : clair en haut, foncé en bas
PALETTE = {
    "gold": ("#ffec6e", "#f59a12"), "red": ("#ff7a66", "#cf1f33"), "blue": ("#6fd0ff", "#1c6ee0"),
    "green": ("#a6f04e", "#2f9e1e"), "purple": ("#c792ff", "#6a2fd0"), "steel": ("#f4f8ff", "#8fa2c8"),
    "iron": ("#93a4c8", "#4b5a84"), "white": ("#ffffff", "#cfdcf5"), "orange": ("#ffc04a", "#ee6a12"),
    "brown": ("#c98a4e", "#7c4722"), "tan": ("#f2cf96", "#c98f4c"), "pink": ("#ff9fd0", "#e03c8c"),
    "cyan": ("#c6fbff", "#38b6e8"), "bronze": ("#f2ab70", "#a8582a"), "night": ("#4a5a9c", "#232c5c"),
    "stone": ("#d3d9ea", "#8088a8"), "paper": ("#fff4d2", "#e6c68c"),
}

ICONS: list[tuple[str, str]] = []


def icon(name: str, *shapes: str) -> None:
    ICONS.append((name, "".join(shapes)))


def picture(name: str) -> str:
    # Image voxel de l'icône (tools/blender/build_currency_icons.py ou build_ui_icons.py)
    data = base64.b64encode((Path(sys.argv[1]) / "voxel" / f"{name}.png").read_bytes()).decode()
    return f'<image x="1" y="1" width="62" height="62" href="data:image/png;base64,{data}"/>'


def attrs(fill: str) -> str:
    return f"url(#{fill})" if fill in PALETTE else fill


def path(d: str, fill: str, extra: str = "") -> str:
    return f'<path d="{d}" fill="{attrs(fill)}" {extra}/>'


def line(d: str, color: str, width: float, extra: str = "") -> str:
    # userSpaceOnUse évite les dégradés dégénérés des traits droits : couleur moyenne
    if color in PALETTE:
        color = f"url(#{color}_s)"
    return (
        f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{width}" stroke-linecap="round" '
        f'stroke-linejoin="round" {extra}/>'
    )


def circle(x: float, y: float, r: float, fill: str) -> str:
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{attrs(fill)}"/>'


def ellipse(x: float, y: float, rx: float, ry: float, fill: str, extra: str = "") -> str:
    return f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{attrs(fill)}" {extra}/>'


def rect(x: float, y: float, w: float, h: float, fill: str, r: float = 0, extra: str = "") -> str:
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{attrs(fill)}" {extra}/>'


def group(transform: str, *shapes: str) -> str:
    return f'<g transform="{transform}">{"".join(shapes)}</g>'


def star(x: float, y: float, outer: float, inner: float, points: int, fill: str, turn: float = -90) -> str:
    out = []
    for i in range(points * 2):
        a = math.radians(turn + i * 180 / points)
        r = outer if i % 2 == 0 else inner
        out.append(f"{x + r * math.cos(a):.2f} {y + r * math.sin(a):.2f}")
    return path("M" + "L".join(out) + "Z", fill, f'stroke="{attrs(fill)}" stroke-width="2" stroke-linejoin="round"')


def spark(x: float, y: float, r: float, fill: str) -> str:
    k = r * 0.16
    return path(
        f"M{x} {y - r}Q{x + k} {y - k} {x + r} {y}Q{x + k} {y + k} {x} {y + r}Q{x - k} {y + k} {x - r} {y}"
        f"Q{x - k} {y - k} {x} {y - r}Z", fill)


def eyes(x1: float, x2: float, y: float, r: float = 2.6) -> str:
    return circle(x1, y, r, INK) + circle(x2, y, r, INK) + circle(x1 + 0.8, y - 0.9, r * 0.36, "#fff") + circle(
        x2 + 0.8, y - 0.9, r * 0.36, "#fff")


def sword(angle: float) -> str:
    return group(
        f"rotate({angle} 32 32)",
        path("M32 2L37.5 9V41H26.5V9Z", "steel"), path("M32 2L37.5 9V41H32Z", "#7d90ba", 'opacity=".55"'),
        rect(20, 40, 24, 6.5, "gold", 3), rect(28.6, 46, 6.8, 10, "brown", 2), circle(32, 58, 4.2, "gold"))


def gear(x: float, y: float, r: float, teeth: int, fill: str) -> str:
    out = [rect(x - r * 0.2, y - r, r * 0.4, r, fill, 2, f'transform="rotate({i * 360 / teeth} {x} {y})"')
           for i in range(teeth)]
    return "".join(out) + circle(x, y, r * 0.76, fill) + circle(x, y, r * 0.32, INK)


def medal(number: str, metal: str) -> str:
    return (path("M16 4H29L36 26H24Z", "blue") + path("M48 4H35L28 26H40Z", "red") + circle(32, 41, 18, metal)
            + circle(32, 41, 13, "rgba(60,30,0,.22)")
            + f'<text x="32" y="49" text-anchor="middle" font-family="Arial Black" font-size="22" fill="#fff">{number}</text>')


def horse(coat: str, mane: str, horn: bool) -> str:
    return (
        path("M22 58C20 44 24 38 22 32L12 38C7 38 5 33 8 29L22 13L25 4L32 11C47 14 55 30 54 58Z", coat)
        + path("M25 4L32 11C47 14 57 32 55 58H45C48 40 42 26 28 17Z", mane)
        + circle(24, 22, 2.7, INK) + circle(11.5, 32, 1.4, INK)
        + (path("M17 16L7 1L24 10Z", "gold") if horn else ""))


# --- Planche 1 : symboles courants -----------------------------------------------------------------------------------
icon("lock", line("M20 31V21a12 12 0 0 1 24 0V31", "steel", 7), rect(11, 28, 42, 31, "gold", 7),
     circle(32, 41, 4.6, INK), rect(29.8, 42, 4.4, 10, INK, 2))
icon("unlock", line("M18 31V17a11 11 0 0 1 22 0V21", "steel", 7), rect(11, 28, 42, 31, "green", 7),
     circle(32, 41, 4.6, INK), rect(29.8, 42, 4.4, 10, INK, 2))
icon("check", line("M11 34L26 49L53 16", "green", 12))
icon("cross", line("M15 15L49 49M49 15L15 49", "red", 12))
icon("swords", sword(45), sword(-45))
icon("sparkle", spark(27, 36, 23, "gold"), spark(50, 15, 11, "gold"), spark(51, 51, 8, "gold"))
icon("crown", path("M7 18L20 31L32 9L44 31L57 18L52 53H12Z", "gold", 'stroke="url(#gold)" stroke-width="3" stroke-linejoin="round"'),
     circle(7, 17, 4, "red"), circle(32, 9, 4.5, "red"), circle(57, 17, 4, "red"), rect(13, 46, 38, 7, "orange", 2),
     circle(32, 40, 4, "blue"))
icon("trophy", line("M17 13H8C8 26 13 31 21 31M47 13H56C56 26 51 31 43 31", "gold", 5), path("M15 6H49V20C49 34 41 40 32 40S15 34 15 20Z", "gold"),
     rect(28, 38, 8, 11, "orange"), rect(17, 47, 30, 11, "brown", 3), star(32, 21, 9, 4, 5, "#fff6c8"))
icon("star")  # modèle à part : tools/blender/build_currency_icons.py
icon("gem", path("M17 9H47L60 26L32 58L4 26Z", "purple"), path("M17 9L23 26L32 9L41 26L47 9Z", "#f0dcff", 'opacity=".75"'),
     path("M23 26H41L32 58Z", "#e3c4ff", 'opacity=".55"'))
icon("gift", rect(10, 28, 44, 31, "red", 4), rect(6, 18, 52, 13, "red", 4), rect(27, 18, 10, 41, "gold"),
     line("M32 17C26 3 12 5 16 13C18 17 27 17 32 17C37 17 46 17 48 13C52 5 38 3 32 17Z", "gold", 5))
icon("portal", ellipse(32, 32, 24, 28, "purple"), ellipse(32, 32, 17, 21, "#2a1366"),
     line("M32 32C32 26 41 27 40 35C39 45 24 45 23 33C22 20 38 15 44 24", "#6fe3ff", 5), circle(32, 32, 3.4, "#fff"))
icon("shield", path("M32 4L56 12V30C56 45 45 55 32 60C19 55 8 45 8 30V12Z", "steel"),
     path("M32 11L49 17V30C49 41 42 48 32 52C22 48 15 41 15 30V17Z", "blue"), path("M32 11L49 17V30C49 41 42 48 32 52Z", "#0d3f96", 'opacity=".35"'))
icon("castle", path("M7 16H13V21H18V16H24V31H28V24H32V24H36V31H40V16H46V21H51V16H57V58H7Z", "stone"), path("M7 16L15.5 3L24 16Z", "red"),
     path("M40 16L48.5 3L57 16Z", "red"), path("M25 58V46a7 7 0 0 1 14 0V58Z", INK), rect(13, 28, 5, 9, INK, 2), rect(46, 28, 5, 9, INK, 2))
icon("paw", path("M32 31C42 31 51 42 49 50C47 58 38 54 32 54S17 58 15 50C13 42 22 31 32 31Z", "orange"),
     ellipse(12, 29, 6, 8, "orange", 'transform="rotate(-24 12 29)"'), ellipse(24, 16, 6.5, 9, "orange"), ellipse(40, 16, 6.5, 9, "orange"),
     ellipse(52, 29, 6, 8, "orange", 'transform="rotate(24 52 29)"'))
icon("auto", line("M11 30A21 21 0 0 1 47 17", "cyan", 8), path("M56 6V28H34Z", "cyan"), line("M53 34A21 21 0 0 1 17 47", "cyan", 8),
     path("M8 58V36H30Z", "cyan"))
icon("wrench", group("rotate(45 32 32)", path(
    "M25 60V30A15 15 0 0 1 22 4V17L32 23L42 17V4A15 15 0 0 1 39 30V60A7 5 0 0 1 25 60Z", "steel"), circle(32, 56, 2.8, INK)))
icon("home", path("M12 30H52V58H12Z", "paper"), path("M32 5L60 32L55 37L32 16L9 37L4 32Z", "red", 'stroke="url(#red)" stroke-width="3" stroke-linejoin="round"'),
     path("M25 58V44a7 7 0 0 1 14 0V58Z", "brown"), circle(35.5, 50, 1.6, "gold"))
icon("gear", gear(32, 32, 28, 8, "steel"))
icon("book", path("M32 15C24 8 12 8 5 11V52C13 49 24 50 32 56C40 50 51 49 59 52V11C52 8 40 8 32 15Z", "blue"),
     path("M32 14C25 8 16 7 10 8V46C18 44 26 45 32 50C38 45 46 44 54 46V8C48 7 39 8 32 14Z", "paper"), line("M32 15V49", "#a87a44", 2.4),
     line("M16 18L26 20M16 27L26 29M38 20L48 18M38 29L48 27", "#a87a44", 2.6))
icon("up", path("M32 5L58 32H43V58H21V32H6Z", "green", 'stroke="url(#green)" stroke-width="3" stroke-linejoin="round"'))
icon("target", circle(32, 32, 27, "red"), circle(32, 32, 19, "white"), circle(32, 32, 12, "red"), circle(32, 32, 5, "white"))
icon("hook", line("M32 24V48M32 46C18 48 10 38 11 26M32 46C46 48 54 38 53 26", "steel", 7), path("M4 30L11 16L20 29Z", "steel"),
     path("M44 29L53 16L60 30Z", "steel"), path("M25 47H39L32 61Z", "steel"), line("M32 6a7 7 0 1 1-.1 0Z", "gold", 5), rect(26, 20, 12, 8, "gold", 3))
icon("clock", circle(32, 35, 24, "gold"), circle(32, 35, 18, "white"), rect(27, 3, 10, 9, "gold", 2), line("M32 24V35L40 40", INK, 4.4))
icon("skull", path("M32 4C48 4 58 15 58 29C58 38 53 42 48 45V56C48 59 45 60 42 60H22C19 60 16 59 16 56V45C11 42 6 38 6 29C6 15 16 4 32 4Z", "white"),
     circle(21, 30, 7.4, INK), circle(43, 30, 7.4, INK), path("M32 36L36.5 45H27.5Z", INK), line("M27 53V59M37 53V59", INK, 2.8))
icon("sort", path("M19 5L34 23H25V57H13V23H4Z", "blue"), path("M45 59L60 41H51V7H39V41H30Z", "gold"))
icon("fire", path("M34 3C37 15 55 23 54 41C53 53 44 60 32 60S10 53 10 40C10 30 17 25 18 15C24 18 26 22 26 27C33 21 35 12 34 3Z", "orange"),
     path("M34 28C36 36 45 39 44 48C43 55 38 57 32 57S20 54 20 46C20 40 25 38 26 33C29 35 30 37 30 40C33 37 34 33 34 28Z", "#ffe45c"))
icon("coin")  # idem
icon("blast", star(32, 32, 29, 15, 9, "red"), star(32, 32, 20, 11, 9, "orange", -70), star(32, 32, 11, 6, 7, "#fff2a0"))
icon("play", path("M16 9L54 32L16 55Z", "green", 'stroke="url(#green)" stroke-width="7" stroke-linejoin="round"'))
icon("pause", rect(11, 8, 16, 48, "gold", 5), rect(37, 8, 16, 48, "gold", 5))
icon("power", rect(16, 27, 32, 10, "steel", 2), rect(11, 12, 12, 40, "red", 4), rect(41, 12, 12, 40, "red", 4), rect(4, 20, 9, 24, "red", 3),
     rect(51, 20, 9, 24, "red", 3))
icon("demon", path("M12 26C4 20 4 11 8 4C12 12 18 13 23 14ZM52 26C60 20 60 11 56 4C52 12 46 13 41 14Z", "paper"),
     path("M32 12C49 12 56 23 55 36C54 50 45 60 32 60S10 50 9 36C8 23 15 12 32 12Z", "red"), path("M15 27L28 34C26 41 17 40 15 27ZM49 27L36 34C38 41 47 40 49 27Z", "#ffe45c"),
     circle(23, 35, 2.2, INK), circle(41, 35, 2.2, INK), path("M18 46H46C44 54 38 56 32 56S20 54 18 46Z", INK), path("M21 46H27L24 52ZM37 46H43L40 52Z", "#fff"))
icon("snow", "".join(group(f"rotate({a} 32 32)", line("M32 32V6M24 12L32 19L40 12", "cyan", 5.4)) for a in range(0, 360, 60)))
icon("warning", path("M32 8L59 55H5Z", "gold", 'stroke="url(#gold)" stroke-width="6" stroke-linejoin="round"'), line("M32 25V38", INK, 6.5), circle(32, 48.5, 3.8, INK))
icon("tent", path("M32 8L60 56H4Z", "orange"), path("M32 8L46 56H18Z", "#8c3510"), path("M32 8L38 56H26Z", INK), line("M32 10L28 3M32 10L36 3", "brown", 4))
icon("scroll", rect(14, 10, 36, 44, "paper"), rect(8, 4, 48, 11, "tan", 5), rect(8, 49, 48, 11, "tan", 5), line("M21 24H43M21 32H43M21 40H35", "#a0713c", 3.2))
icon("party", path("M6 58L20 22L42 44Z", "purple"), path("M15 35L29 49L20 53L11 45Z", "gold"), line("M34 24C34 15 42 15 40 6M42 32C50 33 50 25 58 27", "pink", 4.6),
     circle(26, 11, 4, "cyan"), circle(54, 44, 4, "green"), rect(48, 9, 8, 8, "gold", 1, 'transform="rotate(20 52 13)"'))
icon("infinity", line("M32 32C25 22 20 19 16 19A13 13 0 0 0 16 45C20 45 25 42 32 32S44 19 48 19A13 13 0 0 1 48 45C44 45 39 42 32 32Z", "purple", 9))
icon("bolt", path("M37 3L10 36H28L23 61L54 25H35Z", "gold", 'stroke="url(#gold)" stroke-width="2" stroke-linejoin="round"'))
icon("orb", path("M14 50H50L55 60H9Z", "gold"), circle(32, 29, 25, "purple"), ellipse(24, 19, 8, 5.4, "#f5e6ff", 'transform="rotate(-32 24 19)"'), spark(37, 34, 10, "#ffe9ff"))
icon("heart", path("M32 58C10 43 5 32 5 22A14 14 0 0 1 32 16A14 14 0 0 1 59 22C59 32 54 43 32 58Z", "red"), ellipse(17, 20, 5, 4, "#ffd8d0", 'transform="rotate(-35 17 20)"'))
icon("finish", rect(9, 4, 6, 56, "brown", 3), rect(15, 7, 42, 32, "white"),
     "".join(rect(15 + c * 10.5, 7 + r * 8, 10.5, 8, INK) for r in range(4) for c in range(4) if (r + c) % 2 == 0))
icon("flag", rect(11, 4, 6, 56, "brown", 3), path("M17 7L56 21L17 37Z", "red"))
icon("moon", path("M40 5A28 28 0 1 0 59 42A24 24 0 0 1 40 5Z", "gold"), spark(49, 19, 8, "#fff6c8"))
icon("flask", path("M24 6H40V25L55 51C57 56 54 60 49 60H15C10 60 7 56 9 51L24 25Z", "white"), path("M19 39H45L52 52C53 55 52 57 49 57H15C12 57 11 55 12 52Z", "green"),
     rect(20, 3, 24, 7, "steel", 3), circle(26, 48, 3, "#e9ffc8"), circle(37, 51, 2.2, "#e9ffc8"))
icon("egg", path("M32 4C44 4 54 24 54 38A22 22 0 0 1 10 38C10 24 20 4 32 4Z", "paper"), circle(23, 27, 5, "orange"), circle(40, 40, 6.5, "orange"), circle(24, 46, 4, "orange"),
     circle(37, 18, 3, "orange"))
icon("search", line("M40 40L55 55", "brown", 10), circle(26, 26, 22, "gold"), circle(26, 26, 15, "cyan"), line("M17 26A9 9 0 0 1 26 17", "#fff", 3.6))
icon("hammer", group("rotate(-40 32 32)", rect(27.5, 22, 9, 40, "brown", 3), rect(10, 6, 44, 20, "steel", 4), rect(26, 5, 12, 22, "iron", 2)))
icon("boot", path("M20 5H42V31C46 37 60 37 60 48V52H14C13 38 20 30 20 5Z", "orange"), rect(12, 50, 49, 9, "brown", 3), rect(17, 4, 28, 9, "paper", 3),
     line("M4 26H12M2 36H10M4 46H9", "white", 4))
icon("phone", rect(15, 3, 34, 58, "night", 6), rect(19, 10, 26, 40, "cyan", 2), circle(32, 55.5, 2.6, "#fff"), path("M35 15L24 32H31L29 45L40 27H33Z", "gold"))
icon("medal_1", medal("1", "gold"))
icon("medal_2", medal("2", "steel"))
icon("medal_3", medal("3", "bronze"))
icon("chat", path("M14 7H50Q59 7 59 16V35Q59 44 50 44H32L18 58V44H14Q5 44 5 35V16Q5 7 14 7Z", "white"), circle(19, 26, 4, "#3a66c8"), circle(32, 26, 4, "#3a66c8"), circle(45, 26, 4, "#3a66c8"))
icon("globe", circle(32, 32, 27, "blue"), path("M14 13C22 8 32 9 32 15S23 21 24 27S14 34 8 28C8 22 10 17 14 13ZM38 27C46 22 58 26 58 34C56 46 48 54 42 56C36 50 40 44 36 39S32 31 38 27Z", "green"))
icon("back", path("M4 25L25 6V17H39C52 17 60 26 60 38S51 58 39 58H20V46H38C44 46 48 43 48 38S44 30 38 30H25V44Z", "cyan", 'stroke="url(#cyan)" stroke-width="2" stroke-linejoin="round"'))
icon("bow", line("M13 9C44 4 60 20 55 51", "brown", 7), line("M13 9L55 51", "#fff", 2.6), line("M8 56L46 18", "tan", 4.6), path("M57 7L52 24L40 12Z", "steel"), path("M4 60L6 46L18 58Z", "red"))
icon("gold", path("M20 9H44L49 30H15Z", "gold"), path("M8 33H29L33 56H3Z", "gold"), path("M35 33H56L61 56H31Z", "gold"), path("M23 13H41L42 18H22Z", "#fff7c0"))
icon("giant", path("M32 2L46 17H37V27H47V18L62 32L47 46V37H37V47H46L32 62L18 47H27V37H17V46L2 32L17 18V27H27V17H18Z", "orange"))
icon("ghost", path("M32 4C46 4 54 14 54 28V59L46 52L39 60L32 53L25 60L18 52L10 59V28C10 14 18 4 32 4Z", "white"), ellipse(24, 27, 4, 6, INK), ellipse(40, 27, 4, 6, INK),
     ellipse(32, 40, 4, 5, INK))
icon("rainbow", *(line(f"M{32 - r} 48A{r} {r} 0 0 1 {32 + r} 48", c, 6) for r, c in ((25, "#ff5a5a"), (20, "#ffb52e"), (15, "#7be04a"), (10, "#4ab8ff"))),
     *(circle(x, y, r, "white") for x, y, r in ((9, 50, 7), (18, 52, 6), (55, 50, 7), (46, 52, 6))))
# --- Planche 2 : montures et familiers -------------------------------------------------------------------------------
icon("sprout", line("M32 60C32 46 31 40 32 30", "green", 6), path("M32 33C12 34 5 22 5 9C21 8 32 16 32 33Z", "green"), path("M32 27C32 12 44 5 59 7C60 22 48 30 32 27Z", "green"))
icon("drop", path("M32 3C43 19 53 29 53 40A21 21 0 0 1 11 40C11 29 21 19 32 3Z", "blue"), ellipse(23, 39, 4.6, 8, "#e2f6ff", 'transform="rotate(14 23 39)"'))
icon("sun", star(32, 32, 30, 19, 12, "orange"), circle(32, 32, 17, "gold"))
icon("boar", path("M8 8L24 14L14 26ZM56 8L40 14L50 26Z", "brown"), path("M32 10C48 10 55 22 54 35C53 50 44 59 32 59S11 50 10 35C9 22 16 10 32 10Z", "brown"),
     path("M26 4H38L36 20H28Z", "#5a3018"), ellipse(32, 44, 14, 10.5, "tan"), ellipse(27, 44, 2.6, 4, INK), ellipse(37, 44, 2.6, 4, INK),
     path("M17 52C10 50 9 42 11 36C14 42 17 44 21 45ZM47 52C54 50 55 42 53 36C50 42 47 44 43 45Z", "white"), eyes(21, 43, 28, 3))
icon("stag", line("M25 24C16 20 13 13 14 4M15 14L5 12M18 19L7 23M39 24C48 20 51 13 50 4M49 14L59 12M46 19L57 23", "paper", 4.6),
     path("M10 29L24 27L22 36ZM54 29L40 27L42 36Z", "brown"), path("M32 20C44 20 46 30 43 40C41 47 41 60 32 60S23 47 21 40C18 30 20 20 32 20Z", "brown"),
     ellipse(32, 53, 6.4, 6, "tan"), ellipse(32, 50.5, 3.8, 2.8, INK), eyes(25.5, 38.5, 34, 2.8))
icon("ram", path("M32 9C44 9 50 20 47 33C45 44 41 58 32 58S19 44 17 33C14 20 20 9 32 9Z", "white"), circle(32, 12, 7, "white"), circle(23, 14, 6, "white"), circle(41, 14, 6, "white"),
     line("M20 20C5 12 1 32 9 38C16 43 22 34 15 30M44 20C59 12 63 32 55 38C48 43 42 34 49 30", "tan", 7), eyes(25.5, 38.5, 32, 2.8), path("M27 47H37L32 53Z", INK))
icon("lion", star(32, 33, 29, 23, 13, "bronze"), circle(17, 18, 6, "gold"), circle(47, 18, 6, "gold"), circle(32, 34, 19, "gold"), ellipse(32, 43, 9.5, 7, "paper"),
     path("M27 37H37L32 43Z", INK), line("M32 43V47", INK, 2), eyes(24.5, 39.5, 31, 2.9))
icon("horse", horse("brown", "#4a2612", False))
icon("unicorn", horse("white", "pink", True))
icon("question", line("M18 22C18 2 47 4 46 21C45 32 32 31 32 43", "gold", 10), circle(32, 56, 6, "gold"))
icon("key", line("M24 30L52 58M45 51L53 43M37 43L44 36", "gold", 7), circle(18, 21, 15, "gold"), circle(18, 21, 6.5, INK))
icon("bond", group("translate(20 0) scale(.66)", path("M32 58C10 43 5 32 5 22A14 14 0 0 1 32 16A14 14 0 0 1 59 22C59 32 54 43 32 58Z", "red")),
     group("translate(-1 17) scale(.74)", path("M32 58C10 43 5 32 5 22A14 14 0 0 1 32 16A14 14 0 0 1 59 22C59 32 54 43 32 58Z", "pink"),
           ellipse(17, 20, 5, 4, "#ffe6f2", 'transform="rotate(-35 17 20)"')))
# Versions blanches, lisibles sur un bouton de couleur
icon("check_light", line("M11 34L26 49L53 16", "white", 12))
icon("cross_light", line("M15 15L49 49M49 15L15 49", "white", 12))
icon("play_light", path("M16 9L54 32L16 55Z", "white", 'stroke="url(#white)" stroke-width="7" stroke-linejoin="round"'))
icon("tap", line("M13 22A15 15 0 0 1 42 17", "cyan", 5),
     path("M24 23a5 5 0 0 1 10 0V36L48 39a7 7 0 0 1 6 8L52 55a6 6 0 0 1-6 5H30a7 7 0 0 1-6-3L12 44a4.6 4.6 0 0 1 7-6L24 42Z", "white"))
# Deux chasseurs côte à côte : bonus d'amis
icon("friends", path("M27 60V52C27 40 34 36 44 36S62 40 62 52V60Z", "blue"), circle(44, 21, 13.5, "tan"),
     path("M30 21C29 9 36 4 44 4S59 9 58 21C53 15 47 14 44 14S35 15 30 21Z", "brown"), eyes(41, 51, 24, 2.6),
     path("M0 60V54C0 42 8 37 20 37S41 42 41 54V60Z", INK), path("M2.5 60V54C2.5 44 9 40 20 40S38 44 38 54V60Z", "green"),
     circle(20, 26, 17, INK), circle(20, 26, 14, "paper"),
     path("M5 26C4 13 11 8 20 8S36 13 35 26C30 19 24 18 20 18S10 19 5 26Z", "orange"), eyes(15, 26, 29, 2.8),
     line("M16 35Q20.5 38.5 25 35", INK, 2.2))


def layers_svg(items: list[tuple[str, str]], flat: bool) -> str:
    """Dessins bruts, 128 px par icône, pour build_ui_icons.py. `flat` : une teinte de gris par couche au lieu des couleurs."""
    body = ""
    for i, (_, shapes) in enumerate(items):
        if flat:
            level, last = 0, ""

            def repaint(match: re.Match) -> str:
                nonlocal level, last
                tag = re.sub(r' opacity="[^"]*"', "", match[0])
                paint = next(c for c in re.findall(r'(?:fill|stroke)="([^"]*)"', tag) if c != "none")
                if paint != last:
                    level, last = level + 1, paint
                return re.sub(r'(fill|stroke)="(?!none)[^"]*"', rf'\1="rgb({level * 10},0,0)"', tag)

            shapes = re.sub(r"<(?:path|circle|ellipse|rect|text)[^>]*>", repaint, shapes)
        body += (f'<svg x="{i % COLUMNS * CELL}" y="{i // COLUMNS * CELL}" width="{CELL}" height="{CELL}" viewBox="0 0 64 64"'
                 f'{" shape-rendering=" + chr(34) + "crispEdges" + chr(34) if flat else ""}>{shapes}</svg>')
    size = CELL * COLUMNS
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}"><defs>{gradients()}</defs>{body}</svg>'


def gradients() -> str:
    return "".join(
        f'<linearGradient id="{n}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{a}"/><stop offset="1" stop-color="{b}"/></linearGradient>'
        f'<linearGradient id="{n}_s" gradientUnits="userSpaceOnUse" x1="0" y1="4" x2="0" y2="60"><stop offset="0" stop-color="{a}"/><stop offset="1" stop-color="{b}"/></linearGradient>'
        for n, (a, b) in PALETTE.items())


def sheet_svg(items: list[tuple[str, str]]) -> str:
    # Contour épais ajouté autour de la silhouette + léger relief éclairé d'en haut à gauche
    fx = (
        '<filter id="fx" filterUnits="userSpaceOnUse" x="-4" y="-4" width="72" height="72" color-interpolation-filters="sRGB">'
        f'<feMorphology in="SourceAlpha" operator="dilate" radius="2.4" result="fat"/><feGaussianBlur in="fat" stdDeviation=".5" result="soft"/>'
        '<feComponentTransfer in="soft" result="edge"><feFuncA type="linear" slope="4" intercept="-1.4"/></feComponentTransfer>'
        f'<feFlood flood-color="{INK}"/><feComposite in2="edge" operator="in" result="ink"/>'
        '<feGaussianBlur in="SourceAlpha" stdDeviation="1.5" result="b"/>'
        '<feSpecularLighting in="b" surfaceScale="3" specularConstant=".7" specularExponent="16" lighting-color="#fff" result="s">'
        '<feDistantLight azimuth="235" elevation="42"/></feSpecularLighting><feComposite in="s" in2="SourceAlpha" operator="in" result="shine"/>'
        '<feMerge><feMergeNode in="ink"/><feMergeNode in="SourceGraphic"/><feMergeNode in="shine"/></feMerge></filter>')
    body = ""
    for i, (_, shapes) in enumerate(items):
        x, y = i % COLUMNS * CELL, i // COLUMNS * CELL
        # 64 unités dessinées dans 112 px : 8 px de marge, aucun débordement sur la case voisine
        body += f'<g transform="translate({x + 8} {y + 8}) scale(1.75)" filter="url(#fx)">{shapes}</g>'
    size = CELL * COLUMNS
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}"><defs>{gradients()}{fx}</defs>{body}</svg>'


def render(svg: str, out: Path, tag: str, background: str) -> None:
    page = out / f"_{tag}.html"
    page.write_text(f'<!doctype html><meta charset="utf-8"><style>body{{margin:0}}svg{{display:block}}</style>{svg}', encoding="utf-8")
    target = out / f"{tag}.png"
    subprocess.run([EDGE, "--headless", "--disable-gpu", "--hide-scrollbars", f"--default-background-color={background}",
                    "--force-device-scale-factor=1", f"--window-size={CELL * COLUMNS},{CELL * COLUMNS}",
                    f"--screenshot={target.resolve()}", page.resolve().as_uri()], check=True, capture_output=True)
    page.unlink()


def write_config(ids: dict[str, str]) -> None:
    per = COLUMNS * COLUMNS
    rows = [f'\t{name} = {{ sheet = {i // per + 1}, x = {i % per % COLUMNS * CELL}, y = {i % per // COLUMNS * CELL} }},'
            for i, (name, _) in enumerate(ICONS)]
    sheets = [f'\t"{ids.get("icons_" + str(n + 1), "")}",' for n in range((len(ICONS) - 1) // per + 1)]
    Path("src/shared/Config/IconConfig.luau").write_text("\n".join([
        "--!strict",
        "-- GÉNÉRÉ par tools/generate_ui_icons.py : ne pas éditer à la main.",
        "-- Icônes originales de l'interface : planches d'images et case de chaque icône.",
        "",
        "export type Icon = { sheet: number, x: number, y: number }",
        "",
        "local IconConfig = {}",
        "",
        f"IconConfig.CELL = {CELL} -- côté d'une case, en pixels",
        "",
        "IconConfig.SHEETS = table.freeze({", *sheets, "})",
        "",
        "IconConfig.ICONS = table.freeze({", *rows, "} :: { [string]: Icon })",
        "",
        "return table.freeze(IconConfig)",
        "",
    ]), encoding="utf-8", newline="\n")


def main() -> None:
    out = Path(sys.argv[1])
    per = COLUMNS * COLUMNS
    sheets = [ICONS[start:start + per] for start in range(0, len(ICONS), per)]
    if len(sys.argv) > 2:  # dessins pour build_ui_icons.py
        layers = Path(sys.argv[2])
        layers.mkdir(parents=True, exist_ok=True)
        for number, items in enumerate(sheets, 1):
            render(layers_svg(items, False), layers, f"color_{number}", "00000000")
            render(layers_svg(items, True), layers, f"layer_{number}", "00000000")
        (layers / "names.json").write_text(json.dumps([name for name, _ in ICONS]))
        return
    for number, items in enumerate(sheets, 1):
        render(sheet_svg([(name, picture(name)) for name, _ in items]), out, f"icons_{number}", "00000000")
    ids_file = out / "image_ids.json"
    write_config(json.loads(ids_file.read_text()) if ids_file.exists() else {})
    print(len(ICONS), "icones")


main()
