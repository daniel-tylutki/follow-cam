"""Builds map data. Usage (with Blender's bundled Python, which ships numpy):
    python tools/mapgen/build_maps.py [map ids...]        # default: all maps
"""
import importlib
import json
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import feature_defs  # noqa: E402

OUT = os.path.normpath(os.path.join(HERE, "..", "..", "world", "maps", "data"))
ALL = ["kestrel", "starlight", "fang", "onetake"]

if __name__ == "__main__":
    ids = sys.argv[1:] or ALL
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, "defs.json"), "w", newline="\n") as f:
        json.dump(feature_defs.as_json(), f, separators=(",", ":"))
    for mid in ids:
        t = time.time()
        info = importlib.import_module("maps." + mid).build().export(OUT)
        print("%-10s %5.1fs  %s" % (mid, time.time() - t, info))
