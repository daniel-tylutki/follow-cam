"""Generates every model as a .glb. Run from anywhere:
    blender --background --factory-startup --python tools/blender/build_assets.py -- [module or asset names]
Without names everything is rebuilt. Exits non-zero if any asset fails validation.
"""
import importlib
import os
import sys
import time
import traceback

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.normpath(os.path.join(HERE, "..", "mapgen"))]
from lib import export  # noqa: E402

MODULES = ["trees", "rocks", "park", "buildings", "lifts", "props", "gear", "rider", "night", "glacier", "backdrop"]


def main():
    want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    t0, n, bad = time.time(), 0, 0
    export.reset()
    for mod in MODULES:
        if not os.path.exists(os.path.join(HERE, "assets", mod + ".py")):
            continue
        m = importlib.import_module("assets." + mod)
        for name, fn in m.ASSETS.items():
            if want and name not in want and mod not in want:
                continue
            try:
                r = fn(name)
                objs, skins = r if isinstance(r, tuple) else (r, False)
                info = export.export(objs if isinstance(objs, list) else [objs], name, skins)
                n += 1
                print("ASSET %-18s %5d tris  %4d kB  %s .. %s" % (name, info["tris"], info["kb"], info["min"], info["max"]))
            except Exception:
                bad += 1
                print("ASSET FAILED", name)
                traceback.print_exc()
    print("ASSETS DONE %d ok, %d failed, %.1fs" % (n, bad, time.time() - t0))
    sys.exit(1 if bad else 0)


main()
