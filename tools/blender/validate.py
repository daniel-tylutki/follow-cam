"""Checks every exported model and that the maps only use models that exist. Needs nothing but Python:
    python tools/blender/validate.py
"""
import glob
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)
from lib.glb_check import check  # noqa: E402

MODELS = os.path.join(ROOT, "assets", "models")
MAPS = os.path.join(ROOT, "world", "maps", "data")
SIZES = {"rider": (1.5, 2.1), "sitter": (0.8, 1.8), "ski": (1.4, 2.1), "snowboard": (1.3, 1.8), "chair": (1.5, 5.0)}   # largest side, metres


def expected(name, info):
    """Scale and origin: metres, standing on (or reaching below) y = 0, centred near the origin."""
    big = max(info["size"])
    if name.startswith("backdrop_"):
        assert big > 1500, "a backdrop of only %.0f m" % big
        return
    lo, hi = SIZES.get(name, (0.05, 140.0))
    assert lo <= big <= hi, "largest side is %.2f m, expected %.2f to %.2f" % (big, lo, hi)
    assert info["min"][1] < 1.6 and info["max"][1] >= 0.0, "floats or is buried: y %.2f to %.2f" % (info["min"][1], info["max"][1])
    for i in (0, 2):
        assert info["min"][i] < 0.6 * big and info["max"][i] > -0.6 * big, "origin is outside the model"


def used():
    """Every model name the map data asks for."""
    names, d = set(), json.load(open(os.path.join(MAPS, "defs.json")))
    for t in d["trees"]:
        names |= {t, t + "_far"}
    names |= set(d["rocks"])
    for path in glob.glob(os.path.join(MAPS, "*.json")):
        m = json.load(open(path))
        if "id" not in m:
            continue
        names.add("backdrop_" + m["id"])
        names |= {p["m"] for p in m["props"]} | {r["t"] for r in m["rails"]}
        for f in m["features"]:
            names.add("%s_%s" % (f["t"], f["look"]))
        for slot in m.get("slots", []):
            for f in slot.get("features", []) if isinstance(slot, dict) else []:
                names.add("%s_%s" % (f["t"], f["look"]))
    return names


def main():
    bad, tris, have = 0, 0, {}
    for path in sorted(glob.glob(os.path.join(MODELS, "*.glb"))):
        name = os.path.basename(path)[:-4]
        try:
            have[name] = check(path)
            expected(name, have[name])
            tris += have[name]["tris"]
        except AssertionError as e:
            bad += 1
            print("BAD MODEL %-20s %s" % (name, e))
    need = used()
    composite = {"tower": ["tower_pole", "tower_head"]}                          # drawn from several models
    for name in sorted(need):
        for part in composite.get(name, [name]):
            if part not in have:
                bad += 1
                print("MISSING MODEL", part)
    code = " ".join(open(p, encoding="utf-8").read() for p in glob.glob(os.path.join(ROOT, "**", "*.gd"), recursive=True) if "addons" not in p)
    words = set(re.findall(r'"([a-z_0-9]+)"', code)) | set(re.findall(r'models/([a-z_0-9]+)\.glb', code))
    idle = [n for n in have if n not in need and n not in words and re.sub("_far$", "", n) not in words | need and re.sub("_(park|neon|natural)$", "", n) not in json.dumps(sorted(need))]
    print("MODELS %s: %d files, %d triangles, %d names used by maps%s" % ("OK" if bad == 0 else "FAILED", len(have), tris, len(need), ", not used: " + " ".join(idle) if idle else ""))
    sys.exit(1 if bad else 0)


main()
