"""Capture manga, étape 5 : export vers Roblox (aucun rendu, quelques secondes).

Lancer (racine du repo) :
  & "...\\blender.exe" --background assets\\capture_anim\\capture_prototype.blend --python tools\\blender\\capture\\export_roblox.py
Écrit dans assets/capture_anim/roblox/ (dossier que Rojo ne synchronise pas) :
  CapturePlayerAnimations.rbxmx   8 KeyframeSequence R15, à publier avec l'Animation Editor
  reference.json                  positions attendues (contrôle dans Studio)
et dans src/client/Effects/CaptureMotion/Clips/<clip>.luau : monstre, grappin, câble, caméra et effets, image par image.
Volants : Clips/Flyer/<clip>.luau ne contient que le monstre et les effets ; le reste vient du clip de même nom.

Repères Roblox. « Scène » : joueur à l'origine au niveau du sol, face à -Z. Os du monstre : repère de son modèle (sol, face à -Z).
"""

import json
import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import creature as cr  # noqa: E402
import flyer as fl  # noqa: E402
import player_rig as pr  # noqa: E402
import secret as se  # noqa: E402
import solver as sv  # noqa: E402
from build_camera import camera  # noqa: E402
from clips import CLIPS, FPS, FX  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

OUT = os.path.abspath(os.path.join(HERE, "..", "..", "..", "assets", "capture_anim", "roblox"))
CLIPS_OUT = os.path.abspath(os.path.join(HERE, "..", "..", "..", "src", "client", "Effects", "CaptureMotion", "Clips"))
os.makedirs(OUT, exist_ok=True)
os.makedirs(CLIPS_OUT, exist_ok=True)
MODEL = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))  # repère d'un modèle : face -Y (Blender) -> -Z (Roblox)
SCENE = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))  # scène : le joueur regarde +Y (Blender) -> -Z (Roblox)
HANDLE = 1.9  # poignée de l'outil dans le modèle du grappin (GrappleModelBuilder.GRIP_POINT)
PIVOTS = {b.name: b.head_local.copy() for b in bpy.data.objects["RIG_Monster_Quadruped"].data.bones if b.name != "Root"}
BONES = ["Torso", "Head", "Tail", "LegFL", "LegFR", "LegBL", "LegBR"]


def rot(M, R):
    return M @ R @ M.transposed()


def num(v, d):
    s = f"{v:.{d}f}".rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


def quat(R, last):
    q = R.to_quaternion()
    if last is not None and q.dot(last) < 0:
        q.negate()
    return q


# =================================================================== JOUEUR : KeyframeSequence R15
class Xml:
    def __init__(self):
        self.out, self.n = [], 0

    def item(self, cls, props, children=()):
        self.n += 1
        self.out.append(f'<Item class="{cls}" referent="R{self.n}"><Properties>{props}</Properties>')
        for c in children:
            c()
        self.out.append("</Item>")


def cf(p, R):
    names = [f"R{i}{j}" for i in range(3) for j in range(3)]
    v = "".join(f"<{n}>{num(R[int(n[1])][int(n[2])], 5)}</{n}>" for n in names)
    return f'<CoordinateFrame name="CFrame"><X>{num(p.x, 4)}</X><Y>{num(p.y, 4)}</Y><Z>{num(p.z, 4)}</Z>{v}</CoordinateFrame>'


KIDS = {}
for name, (parent, *_) in pr.J.items():
    KIDS.setdefault(parent, []).append(name)


def transform(f, n):
    """Transform de l'articulation : rotation relative au parent ; seul le bassin se déplace."""
    pos, R = f["player"]
    par = pr.J[n][0]
    if par:
        return Vector(), rot(MODEL, R[par].transposed() @ R[n])
    return MODEL @ (pos[n] - Vector(pr.J[n][1])), rot(MODEL, R[n])


def sequences(solved):
    x = Xml()

    def pose(f, n):
        t, R = transform(f, n)
        s = f'<string name="Name">{n}</string>{cf(t, R)}<token name="EasingStyle">0</token><float name="Weight">1</float>'
        x.item("Pose", s, [lambda c=c: pose(f, c) for c in KIDS.get(n, [])])

    def marker(e):
        kind, a, b, who, k = e
        x.item("KeyframeMarker", f'<string name="Name">FX</string><string name="Value">{kind},{who},{k:g},{0 if b is None else (b - a) / FPS:.3f}</string>')

    def keyframe(name, i, f):
        root = '<string name="Name">HumanoidRootPart</string>' + cf(Vector(), Matrix.Identity(3)) + '<float name="Weight">1</float>'
        kids = [lambda: x.item("Pose", root, [lambda: pose(f, "LowerTorso")])]
        kids += [lambda e=e: marker(e) for e in FX[name] if e[1] == i]
        x.item("Keyframe", f'<string name="Name">Keyframe</string><float name="Time">{i / FPS:.5f}</float>', kids)

    def sequence(name):
        clip, pn, _ = CLIPS[name]
        x.item("KeyframeSequence", f'<string name="Name">{pn}</string><bool name="Loop">{str(clip["loop"]).lower()}</bool><token name="Priority">2</token>',
               [lambda i=i, f=f: keyframe(name, i, f) for i, f in enumerate(solved[name])])

    x.item("Folder", '<string name="Name">CapturePlayerAnimations</string>', [lambda n=n: sequence(n) for n in solved])
    head = '<roblox xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" version="4">'
    with open(os.path.join(OUT, "CapturePlayerAnimations.rbxmx"), "w", encoding="utf8", newline="\n") as h:
        h.write(head + "\n".join(x.out) + "</roblox>\n")


# =================================================================== MONSTRE, GRAPPIN, CÂBLE, CAMÉRA : données Luau
def rows(name, F):
    """Une ligne de nombres par image (ordre : voir CaptureMotion/init.luau)."""
    out, last = [], {}

    def put(key, p, R):
        q = last[key] = quat(R, last.get(key))
        return [num(v, 3) for v in p] + [num(v, 4) for v in (q.x, q.y, q.z, q.w)]

    for f in F:
        m = f["monster"]
        tp, tr = m["Torso"]
        r = put("Torso", MODEL @ (tp - PIVOTS["Torso"]), rot(MODEL, tr))
        for b in BONES[1:]:
            p, R = m[b]  # écart à l'articulation portée par le torse (glissement caché des pattes)
            r += put(b, MODEL @ (p - (tp + tr @ (PIVOTS[b] - PIVOTS["Torso"]))), rot(MODEL, R))
        o, q = f["body"]
        A = q.to_matrix()
        r += put("grip", SCENE @ (o + A @ Vector((0, 0, HANDLE))), SCENE @ A)
        r += [num(v, 3) for v in SCENE @ f["hook"][0]]
        r += [num(f["fly"], 3), num(f["sag"], 3), num(f["wave"], 3)]
        p, R = camera(f)
        r += put("cam", SCENE @ p, SCENE @ R) + [num(f["fov"], 2)]
        out.append(",".join(r))
    return out


def luau(name, F):
    clip, pn, mn = CLIPS[name]
    fx = "\n".join(
        f'\t\t{{ kind = "{k}", from = {a / FPS:.4f}, to = {(b if b is not None else a) / FPS:.4f}, anchor = "{w}", power = {p:g} }},' for k, a, b, w, p in sorted(FX[name], key=lambda e: e[1])
    )
    body = "\n".join(f'\t\t"{r}",' for r in rows(name, F))
    with open(os.path.join(CLIPS_OUT, name + ".luau"), "w", encoding="utf8", newline="\n") as h:
        h.write(f"""--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Lu par CaptureMotion.
return {{
	player = "{pn}",
	monster = "{mn}",
	fps = {FPS},
	loop = {str(clip["loop"]).lower()},
	fx = {{
{fx}
	}},
	rows = {{
{body}
	}},
}}
""")


def flyer_luau(name, F):
    """Os du volant (même convention que les quadrupèdes) et effets ; une ligne par image du clip d'origine."""
    out, last = [], {}
    P = fl.PIVOTS
    for f in F:
        tp, tr = f["monster"]["Torso"]
        r = []
        for b in fl.BONES:
            p, R = f["monster"][b]
            at = p - P[b] if b == "Torso" else p - (tp + tr @ (P[b] - P["Torso"]))
            q = last[b] = quat(rot(MODEL, R), last.get(b))
            r += [num(v, 3) for v in MODEL @ at] + [num(v, 4) for v in (q.x, q.y, q.z, q.w)]
        out.append(f'\t\t"{",".join(r)}",')
    fx = "\n".join(
        f'\t\t{{ kind = "{k}", from = {a / FPS:.4f}, to = {(b if b is not None else a) / FPS:.4f}, anchor = "{w}", power = {p:g} }},' for k, a, b, w, p in fl.FX[name]
    )
    os.makedirs(os.path.join(CLIPS_OUT, "Flyer"), exist_ok=True)
    with open(os.path.join(CLIPS_OUT, "Flyer", name + ".luau"), "w", encoding="utf8", newline="\n") as h:
        h.write(f"""--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Monstre volant ; joueur et caméra : Clips/{name}.
return {{
	monster = "{fl.ACTION[name]}",
	fx = {{
{fx}
	}},
	rows = {{
""" + "\n".join(out) + """
	},
}
""")


def own_luau(mon, name, F, action, own_camera):
    """Os d'un monstre qui a ses propres clips, puis (Secret) sa caméra et son champ ; une ligne par image du clip d'origine."""
    out, last = [], {}
    P, digits = mon.pivots, 3 if own_camera else 2  # 0,01 stud suffit à 11 studs ; un géant vu de près demande mieux

    def put(key, p, R):
        q = last[key] = quat(R, last.get(key))
        return [num(v, digits) for v in p] + [num(v, digits + 1) for v in (q.x, q.y, q.z, q.w)]

    for f in F:
        root = getattr(mon, "root", "Torso")
        tp, tr = f["monster"][root]
        r = []
        for b in mon.bones:
            p, R = f["monster"][b]
            at = p - P[b] if b == root else p - (tp + tr @ (P[b] - P[root]))
            r += put(b, MODEL @ at, rot(MODEL, R))
        if own_camera:
            eye, R = f["camera"]
            r += put("camera", SCENE @ eye, SCENE @ R) + [num(f["fov"], 2)]
        out.append(f'\t\t"{",".join(r)}",')
    fx = "\n".join(
        f'\t\t{{ kind = "{k}", from = {a / FPS:.4f}, to = {(b if b is not None else a) / FPS:.4f}, anchor = "{w}", power = {p:g} }},' for k, a, b, w, p in mon.fx[name]
    )
    with open(os.path.join(CLIPS_OUT, mon.id, name + ".luau"), "w", encoding="utf8", newline="\n") as h:
        h.write(f"""--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. {mon.id} ; joueur : Clips/{name}.
return {{
	monster = "{action}",
	fx = {{
{fx}
	}},
	rows = {{
""" + "\n".join(out) + """
	},
}
""")


def own_rig(mon, own_camera):
    """Ce que CaptureMotion doit savoir de la carrure du monstre."""
    v3 = lambda v: "Vector3.new(" + ", ".join(num(c, 3) for c in MODEL @ v) + ")"  # noqa: E731
    feet = "\n".join(f"\t\t{v3(p)}," for p in mon.feet)
    pivots = "\n".join(f"\t\t{b} = {v3(mon.pivots[b])}," for b in mon.bones)
    root = getattr(mon, "root", "Torso")
    scale_bone = next(b for b in (root, "Torso", "Head") if b in mon.pivots and mon.pivots[b].z > 0.3)
    spin = "".join(f"\n\t\t{b} = {a}," for b, a in mon.spin.items())
    os.makedirs(os.path.join(CLIPS_OUT, mon.id), exist_ok=True)
    with open(os.path.join(CLIPS_OUT, mon.id, "Rig.luau"), "w", encoding="utf8", newline="\n") as h:
        h.write(f"""--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de {mon.id} (studs, sol en Y = 0, face à -Z).
return {{
	bones = {{ {", ".join(f'"{b}"' for b in mon.bones)} }},
	root = "{getattr(mon, "root", "Torso")}", -- os qui porte le corps
	scaleBone = "{scale_bone}", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = {num(mon.at.y, 2)}, -- du joueur au monstre
	camera = {str(own_camera).lower()}, -- caméra propre à ses clips
	back = {num(getattr(mon, "back", 0), 2)}, -- recul de la caméra commune
	pivots = {{ -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
{pivots}
	}} :: {{ [string]: Vector3 }},
	collarBone = "{mon.collar_bone}",
	collar = {v3(mon.collar - mon.pivots[mon.collar_bone])}, -- depuis l'articulation de collarBone
	face = {v3(mon.face - mon.pivots["Head"])}, -- depuis l'articulation de la tête
	feet = {{
{feet}
	}},
	spin = {{ -- degrés par seconde autour de la verticale{spin}
	}} :: {{ [string]: number }},
}}
""")


solved, ref = {}, {}
for mon in se.MONSTERS.values():
    own_rig(mon, True)
for mon in cr.CREATURES.values():
    own_rig(mon, mon.cam is not None)
grips = []
for name, (clip, *_) in CLIPS.items():
    F = solved[name] = [sv.frame(x, PIVOTS) for x in sv.expand(clip)]
    luau(name, F)
    flyer_luau(name, fl.frames(name, F))
    for mon in se.MONSTERS.values():
        own_luau(mon, name, se.frames(mon, name, F), se.action(mon, name), True)
    for mon in cr.CREATURES.values():
        own_luau(mon, name, cr.frames(mon, name, F), cr.action(mon, name), mon.cam is not None)
    ref[name] = []
    for i in range(0, len(F), 6):
        f = F[i]
        pos, R = f["player"]
        hand = SCENE @ (sv.FLIP @ pos["RightHand"])
        paws = {b: list(MODEL @ (f["monster"][b][0] + f["monster"][b][1] @ Vector((0, 0, -PIVOTS[b].z)))) for b in BONES[3:]}
        ref[name].append({
            "frame": i, "joints": {n: list(MODEL @ p) for n, p in pos.items()}, "paws": paws,
            "pivots": {b: list(MODEL @ f["monster"][b][0]) for b in BONES}, "hook": list(SCENE @ f["end"]), "start": list(SCENE @ f["start"]),
        })
        if sv.get(sv.expand(clip)[i], "lhand") > 0.99:
            H = SCENE @ sv.FLIP @ R["RightHand"] @ MODEL.transposed()
            A = SCENE @ f["body"][1].to_matrix()
            g = H.transposed() @ (SCENE @ (f["body"][0] + f["body"][1].to_matrix() @ Vector((0, 0, HANDLE))) - hand)
            grips.append((*g, *(H.transposed() @ A).to_euler()))
sequences(solved)
with open(os.path.join(OUT, "reference.json"), "w", encoding="utf8") as h:
    json.dump(ref, h)
print("PRISE dans la main droite (repère du poignet), min :", [round(min(c), 3) for c in zip(*grips)])
print("PRISE dans la main droite (repère du poignet), max :", [round(max(c), 3) for c in zip(*grips)])
print("PIVOTS", {b: [round(v, 4) for v in MODEL @ p] for b, p in PIVOTS.items()})
print("CROCHET dans le torse", [round(v, 4) for v in MODEL @ sv.HOOK_LOCAL], "MONSTRE", [round(v, 3) for v in SCENE @ sv.MONSTER_AT])
print("VOLANT pivots", {b: [round(v, 3) for v in MODEL @ p] for b, p in fl.PIVOTS.items()}, "crochet", [round(v, 3) for v in MODEL @ fl.COLLAR])
print("EXPORT OK", {n: len(f) for n, f in solved.items()})
