# Génère src/server/World/GrappleModelData.luau à partir de l'export Blender (grapples.json) et des ids
# de mesh relevés dans Studio après l'upload (mesh_ids.json).
#   py tools/blender/make_grapple_model_data.py assets/grapples/fbx/grapples.json assets/grapples/mesh_ids.json src/server/World/GrappleModelData.luau
#
# Repère de sortie = repère des MeshParts importées : Y haut, avant = -Z, pied des griffes à Y = 0.
# L'importeur de Studio tourne le FBX de 180° autour de Y par rapport à grapples.json : (x, y, z) -> (-x, y, -z)
# (vérifié dans Studio le 19/12/2026 : la lampe industrielle est à -Z, ClawL à +X).
import json
import sys


def conv(v):
    return (-v[0], v[1], -v[2])


def v3(v):
    return "Vector3.new(%.4f, %.4f, %.4f)" % tuple(v)


def main(meta_path, ids_path, out_path):
    meta = json.load(open(meta_path, encoding="utf-8"))
    ids = json.load(open(ids_path, encoding="utf-8"))
    lines = [
        "--!strict",
        "-- GÉNÉRÉ par tools/blender/make_grapple_model_data.py : ne pas éditer à la main.",
        "-- Modèles 3D des grappins (tools/blender/build_grapples.py), uploadés sur le compte du porteur du projet.",
        "-- Repère : Y haut, avant = -Z, pied des griffes à Y = 0. clawSide : +1 / -1 = griffe qui s'ouvre vers +X / -X,",
        "-- 0 = pièce fixe. hinge = point de rotation des griffes.",
        "",
        "export type PartData = {",
        "\tname: string,",
        "\tmeshId: string,",
        "\tcolor: Color3,",
        "\tmaterial: Enum.Material,",
        "\tglow: boolean,",
        "\tposition: Vector3,",
        "\tsize: Vector3,",
        "\tclawSide: number,",
        "\thinge: Vector3,",
        "}",
        "",
        "local DATA: { [string]: { PartData } } = {",
    ]
    for gid, g in meta.items():
        lines.append("\t%s = {" % gid)
        for p in g["parts"]:
            pos = conv(p["center"])
            hinge = conv(p["hinge"])
            role = p["role"]
            side = 0
            if role in ("ClawL", "ClawR"):
                side = 1 if hinge[0] > 0 else -1
            lines += [
                "\t\t{",
                '\t\t\tname = "%s",' % p["name"],
                '\t\t\tmeshId = "rbxassetid://%s",' % ids[p["name"]],
                '\t\t\tcolor = Color3.fromHex("%s"),' % p["color"],
                "\t\t\tmaterial = Enum.Material.%s," % p["material"],
                "\t\t\tglow = %s," % ("true" if p["material"] == "Neon" else "false"),
                "\t\t\tposition = %s," % v3(pos),
                "\t\t\tsize = %s," % v3(p["size"]),
                "\t\t\tclawSide = %d," % side,
                "\t\t\thinge = %s," % v3(hinge),
                "\t\t},",
            ]
        lines.append("\t},")
    lines += ["}", "", "return table.freeze(DATA)", ""]
    with open(out_path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines))


if __name__ == "__main__":
    main(*sys.argv[1:4])
