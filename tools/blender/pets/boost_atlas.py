"""Atlas d'un familier pastel, plus dense : la lumière de Roblox (surtout au hub) délave les teintes claires.

  blender --background --factory-startup --python tools/blender/pets/boost_atlas.py -- <atlas.png> <sortie.png> <luminosité> <saturation>

La sortie est publiée en asset Image ; son id remplace « _texture » dans mesh_ids.json.
"""

import os
import sys

import bpy
import numpy as np

src, out, value, saturation = sys.argv[sys.argv.index("--") + 1 :]
img = bpy.data.images.load(os.path.abspath(src))
a = np.array(img.pixels[:], dtype=np.float32).reshape(-1, 4)
grey = a[:, :3] @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
a[:, :3] = np.clip((grey[:, None] + (a[:, :3] - grey[:, None]) * float(saturation)) * float(value), 0, 1)
img.pixels.foreach_set(a.ravel())
img.filepath_raw = os.path.abspath(out)
img.file_format = "PNG"
img.save()
