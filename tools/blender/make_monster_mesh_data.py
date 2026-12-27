# Génère src/server/World/MonsterMeshData.luau à partir des exports de export_monster_mesh.py (<Id>_mesh.json) et des
# ids relevés dans Studio après l'upload (mesh_ids.json : un id de mesh par nom de maillage, « _texture » = atlas).
#   py tools/blender/make_monster_mesh_data.py src/server/World/MonsterMeshData.luau \
#       assets/monsters/primordial_wyrm/mesh/PrimordialWyrm_mesh.json assets/monsters/primordial_wyrm/mesh/mesh_ids.json [...]
# (une paire json / ids par monstre ; familiers et skins : même commande vers PetMeshData.luau ou SkinMeshData.luau). Repère : celui de export_voxel_model.py (sol à Y = 0, avant = -Z) ; les maillages
# importés gardent ce repère (vérifié dans Studio le 21/12/2026 : aucune rotation).
import json
import sys


def v3(v):
    return "Vector3.new(%.4f, %.4f, %.4f)" % tuple(v)


def main(out_path, pairs):
    lines = [
        "--!strict",
        "-- GÉNÉRÉ par tools/blender/make_monster_mesh_data.py : ne pas éditer à la main.",
        "-- %s en maillages texturés (tools/blender/export_monster_mesh.py), publiés sur le compte du porteur du"
        % ("Familiers" if "PetMeshData" in out_path else "Skins de grappin" if "SkinMeshData" in out_path else "Monstres"),
        "-- projet. Un maillage par articulation (group = groupe Blender) ; glow = blocs lumineux (Neon, sans texture).",
        "-- Repère : sol à Y = 0, avant = -Z (MonsterMeshBuilder retire rootHeight). lights = points lumineux.",
        "",
        "export type MeshPartData = {",
        "\tname: string,",
        "\tgroup: string,",
        "\tmeshId: string,",
        "\ttextureId: string?,",
        "\tcolor: Color3,",
        "\tglow: boolean,",
        "\tposition: Vector3,",
        "\tsize: Vector3,",
        "\tpivot: Vector3,",
        "\tlights: { Vector3 },",
        "}",
        "",
        "local DATA: { [string]: { MeshPartData } } = {",
    ]
    for meta_path, ids_path in pairs:
        meta = json.load(open(meta_path, encoding="utf-8"))
        ids = json.load(open(ids_path, encoding="utf-8"))
        lines.append("\t%s = {" % meta["id"])
        for m in meta["meshes"]:
            lines += [
                "\t\t{",
                '\t\t\tname = "%s",' % m["name"],
                '\t\t\tgroup = "%s",' % m["group"],
                '\t\t\tmeshId = "rbxassetid://%s",' % ids[m["name"]],
            ]
            if not m["glow"]:
                lines.append('\t\t\ttextureId = "rbxassetid://%s",' % ids["_texture"])
            lines += [
                '\t\t\tcolor = Color3.fromHex("%s"),' % m["color"],
                "\t\t\tglow = %s," % ("true" if m["glow"] else "false"),
                "\t\t\tposition = %s," % v3(m["center"]),
                "\t\t\tsize = %s," % v3(m["size"]),
                "\t\t\tpivot = %s," % v3(m["pivot"]),
                "\t\t\tlights = { %s }," % ", ".join(v3(p) for p in m["lights"]),
                "\t\t},",
            ]
        lines.append("\t},")
    lines += ["}", "", "return table.freeze(DATA)", ""]
    open(out_path, "w", encoding="utf-8", newline="\n").write("\n".join(lines))
    print("ok ->", out_path)


if __name__ == "__main__":
    args = sys.argv[1:]
    main(args[0], list(zip(args[1::2], args[2::2])))
