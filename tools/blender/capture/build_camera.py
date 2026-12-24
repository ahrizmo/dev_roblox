"""Caméra de capture, commune à la scène, aux effets et à l'export : mêmes valeurs partout."""

import math

from mathutils import Matrix, Vector

CAM_AT, CAM_LOOK = Vector((5.0, -7.4, 5.1)), Vector((0.75, 3.4, 2.35))


def camera(f):
    """Position et orientation (Blender, regard vers -Z local) de la caméra pour une image résolue."""
    p = CAM_AT + Vector(f["cam"])
    R = (CAM_LOOK + Vector(f["look"]) - p).to_track_quat("-Z", "Y").to_matrix()
    return p, R @ Matrix.Rotation(math.radians(f["roll"]), 3, "Z")
