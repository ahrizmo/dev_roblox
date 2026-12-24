"""Exporte un modèle voxel Blender (blocs) en module Luau de blocs pour Roblox.

Utilisation (racine du repo) :
  blender --background --factory-startup <fichier.blend> --python tools/blender/export_voxel_model.py -- \
      <sortie.luau> <Id> <collection> <échelle>
Exemple :
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --factory-startup \
      wolf-golem/wolf_golem.blend --python tools/blender/export_voxel_model.py -- \
      src/shared/Config/VoxelModels/Lycanforge.luau Lycanforge WolfGolem 1.2

Conventions attendues dans le .blend :
- Chaque bloc est un objet maillage (cube de côté 1 mis à l'échelle), enfant d'un groupe vide « <Nom>_Grp »
  (Legs, Torso, Head, Arms, Tail) ; suffixe _L / _R pour les blocs d'un côté.
- Repère Blender : Z vers le haut, le modèle regarde vers -Y, pieds à Z = 0.
- Le premier matériau de chaque bloc donne son nom de matériau ; la couleur vient de la couleur de base du
  matériau (diffuse_color), sauf pour Lycanforge (table HEX ci-dessous).

Repère Roblox : Y vers le haut, avant vers -Z. Changement de repère M(x, y, z) = (-x, z, y) (rotation propre).
"""

import sys

import bpy

# Couleurs forcées par nom de matériau : réservées à Lycanforge (son .blend n'a pas de couleur de base fiable).
# Les autres modèles prennent la couleur de base de leurs matériaux (sinon « eye », « claw »... seraient écrasés).
LEGACY_HEX_MODELS = {"Lycanforge"}
HEX = {
    "fur_dark": "262038", "fur": "3b315c", "fur_light": "55497e", "face": "7f78a0", "face_lt": "9a93b8",
    "gold": "a07a3c", "gold_dk": "6e5128", "gold_lt": "c49c55", "metal": "2b2830", "pipe": "45414c",
    "claw": "8e86a2", "ear_in": "a8303a", "mouth": "5a1420", "tongue": "c0404a", "tooth": "e8e2d6",
    "core": "ffb02a", "core_rim": "ff5a10", "eye": "ff2a1a",
}


def to_roblox(v, scale):
    return (-v[0] * scale, v[2] * scale, v[1] * scale)


def material_hex(mat, model_id):
    if mat is None:
        return "ff00ff"
    if model_id in LEGACY_HEX_MODELS and mat.name in HEX:
        return HEX[mat.name]
    c = mat.diffuse_color
    return "%02x%02x%02x" % tuple(int(max(0, min(1, x)) ** (1 / 2.2) * 255) for x in c[:3])


def material_surface(mat):
    """Neon si le matériau émet de la lumière, Metal s'il est métallique, sinon Plastic."""
    if mat is None or mat.node_tree is None:
        return "Plastic"
    bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf is None:
        return "Plastic"
    if bsdf.inputs["Emission Strength"].default_value > 0 and not bsdf.inputs["Base Color"].is_linked:
        return "Neon"
    if bsdf.inputs["Metallic"].default_value > 0.3:
        return "Metal"
    return "Plastic"


def fmt(values):
    return ", ".join("%.4f" % (0.0 if abs(x) < 5e-5 else x) for x in values)


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    out_path, model_id, collection_name, scale = args[0], args[1], args[2], float(args[3])
    collection = bpy.data.collections[collection_name]
    blocks = []
    for ob in sorted(collection.all_objects, key=lambda o: o.name):
        if ob.type != "MESH":
            continue
        m = ob.matrix_world
        group = ob.parent.name.replace("_Grp", "") if ob.parent else "Body"
        mat = ob.data.materials[0] if ob.data.materials else None
        cols = [to_roblox([m[r][c] for r in range(3)], scale) for c in range(3)]
        pivot = ob.parent.matrix_world.translation if ob.parent else m.translation
        blocks.append({
            "name": ob.name, "group": group, "mat": mat.name if mat else "?", "hex": material_hex(mat, model_id),
            "surface": material_surface(mat), "pos": to_roblox(m.translation, scale), "cols": cols,
            "pivot": to_roblox(pivot, scale),
        })

    lines = [
        "--!strict",
        "-- GÉNÉRÉ par tools/blender/export_voxel_model.py : ne pas éditer à la main (relancer le script).",
        "-- Modèle voxel « %s » : blocs en repère Roblox (avant = -Z), en studs, origine au sol sous le modèle." % model_id,
        "-- Un bloc = position du centre + ses trois axes (la longueur de chaque axe = la taille du bloc).",
        "",
        "export type Block = {",
        "\tname: string,",
        "\tgroup: string, -- Legs, Torso, Head, Arms, Tail",
        "\tmaterial: string,",
        "\tsurface: string, -- Neon (lumineux), Metal ou Plastic",
        "\tcolor: string, -- hexadécimal",
        "\tposition: Vector3,",
        "\tx: Vector3,",
        "\ty: Vector3,",
        "\tz: Vector3,",
        "\tpivot: Vector3, -- origine du groupe Blender du bloc (articulation de l'animation)",
        "}",
        "",
        "local function b(name: string, group: string, material: string, surface: string, color: string, p: Vector3, "
        "x: Vector3, y: Vector3, z: Vector3, pivot: Vector3): Block",
        "\treturn {",
        "\t\tname = name,",
        "\t\tgroup = group,",
        "\t\tmaterial = material,",
        "\t\tsurface = surface,",
        "\t\tcolor = color,",
        "\t\tposition = p,",
        "\t\tx = x,",
        "\t\ty = y,",
        "\t\tz = z,",
        "\t\tpivot = pivot,",
        "\t}",
        "end",
        "",
        "local v = Vector3.new",
        "",
        "local BLOCKS: { Block } = {",
    ]
    for blk in blocks:
        c = blk["cols"]
        lines.append('\tb("%s", "%s", "%s", "%s", "%s", v(%s), v(%s), v(%s), v(%s), v(%s)),' % (
            blk["name"], blk["group"], blk["mat"], blk["surface"], blk["hex"], fmt(blk["pos"]), fmt(c[0]), fmt(c[1]),
            fmt(c[2]), fmt(blk["pivot"])))
    lines += ["}", "", "return table.freeze(BLOCKS)", ""]
    with open(out_path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines))
    groups = {}
    for blk in blocks:
        groups[blk["group"]] = groups.get(blk["group"], 0) + 1
    print("EXPORT", model_id, len(blocks), "blocs", groups, "->", out_path)


main()
