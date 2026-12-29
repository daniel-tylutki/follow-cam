"""Reads a .glb and checks what the game relies on: baked colours, unit normals, applied scale, sane numbers.
Plain Python, so it works inside Blender (after every export) and outside (tools/blender/validate.py).
"""
import array
import json
import os
import struct

TYPES = {5121: ("B", 1, 255.0), 5123: ("H", 2, 65535.0), 5125: ("I", 4, 1.0), 5126: ("f", 4, 1.0)}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def load(path):
    with open(path, "rb") as f:
        magic, version, total = struct.unpack("<4sII", f.read(12))
        assert magic == b"glTF" and version == 2, "not a glTF 2 binary"
        assert total == os.path.getsize(path), "file is cut off"
        n, _ = struct.unpack("<II", f.read(8))
        g = json.loads(f.read(n))
        head = f.read(8)
        return g, f.read(struct.unpack("<II", head)[0]) if len(head) == 8 else b""


def values(g, blob, index):
    """An accessor as a flat array, plus its width."""
    a = g["accessors"][index]
    v = g["bufferViews"][a["bufferView"]]
    code, size, _ = TYPES[a["componentType"]]
    w = WIDTH[a["type"]]
    at = v.get("byteOffset", 0) + a.get("byteOffset", 0)
    step = v.get("byteStride", 0) or size * w
    out = array.array(code)
    if step == size * w:
        out.frombytes(blob[at:at + a["count"] * step])
    else:
        for i in range(a["count"]):
            out.frombytes(blob[at + i * step:at + i * step + size * w])
    return out, w


def check(path):
    """Returns a summary dict or raises AssertionError with what is wrong."""
    g, blob = load(path)
    lo, hi, tris, prims = [1e9] * 3, [-1e9] * 3, 0, 0
    assert g.get("meshes"), "no mesh"
    assert not g.get("images"), "contains textures; the game uses vertex colours only"
    for m in g["meshes"]:
        for p in m["primitives"]:
            at = p["attributes"]
            prims += 1
            assert p.get("mode", 4) == 4, "not a triangle list"
            assert "COLOR_0" in at, "no vertex colours"
            assert "NORMAL" in at, "no normals"
            a = g["accessors"][at["POSITION"]]
            lo = [min(x, y) for x, y in zip(lo, a["min"])]
            hi = [max(x, y) for x, y in zip(hi, a["max"])]
            idx, _ = values(g, blob, p["indices"])
            assert len(idx) % 3 == 0 and max(idx) < a["count"], "bad indices"
            tris += len(idx) // 3
            pos, _ = values(g, blob, at["POSITION"])
            assert all(abs(x) < 1e6 for x in pos), "broken positions"          # also catches NaN
            nor, _ = values(g, blob, at["NORMAL"])
            off = sum(1 for i in range(0, len(nor), 3) if abs(nor[i] ** 2 + nor[i + 1] ** 2 + nor[i + 2] ** 2 - 1.0) > 0.02)
            assert off == 0, "%d normals are not unit length" % off
    for n in g["nodes"]:
        assert max(abs(s - 1) for s in n.get("scale", [1])) < 1e-4, "unapplied scale"
    return dict(tris=tris, prims=prims, min=[round(v, 2) for v in lo], max=[round(v, 2) for v in hi], size=[round(b - a, 2) for a, b in zip(lo, hi)],
                joints=sum(len(s["joints"]) for s in g.get("skins", [])), kb=os.path.getsize(path) // 1024)
