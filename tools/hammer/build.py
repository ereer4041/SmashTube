"""Convert Wooden Hammer 01 by James Ray Cock (Poly Haven, CC0) to SMD.

Usage: python build.py <folder containing the 1k glTF and its .bin> <staging>
Run build.ps1 afterwards to compile the viewmodel and its material.
"""
import json
from pathlib import Path
import struct
import sys

source = Path(sys.argv[1])
dest = Path(sys.argv[2])
dest.mkdir(parents=True, exist_ok=True)
model = json.loads((source / "wooden_hammer_01_1k.gltf").read_text())
data = (source / model["buffers"][0]["uri"]).read_bytes()


def values(index, fmt):
    a = model["accessors"][index]
    v = model["bufferViews"][a["bufferView"]]
    start = v["byteOffset"]
    assert v["byteLength"] == a["count"] * struct.calcsize("<" + fmt)
    return struct.iter_unpack("<" + fmt, data[start:start + v["byteLength"]])


primitive = model["meshes"][0]["primitives"][0]
attr = primitive["attributes"]
vertices = list(zip(values(attr["POSITION"], "fff"), values(attr["NORMAL"], "fff"),
                    values(attr["TEXCOORD_0"], "ff")))
# Rigid root at the centre of the striking face. +X goes down the handle,
# +Z points towards the claw. Convert metres to Source units.
header = """version 1
nodes
0 "hammer" -1
end
skeleton
time 0
0 0 0 0 0 0 0
end
"""
(dest / "idle.smd").write_text(header, encoding="ascii")
with (dest / "hammer.smd").open("w", encoding="ascii") as f:
    f.write(header + "triangles\n")
    indices = [n for n, in values(primitive["indices"], "H")]
    for offset in range(0, len(indices), 3):
        f.write("hammer\n")
        for idx in indices[offset:offset+3]:
            (x, y, z), (nx, ny, nz), (u, v) = vertices[idx]
            point = ((0.1414-y)/0.0254, -z/0.0254, (x+0.0540452)/0.0254)
            fields = (*point, -ny, -nz, nx, u, 1-v)
            f.write("0 " + " ".join(f"{n:.8f}" for n in fields) + "\n")
    f.write("end\n")
