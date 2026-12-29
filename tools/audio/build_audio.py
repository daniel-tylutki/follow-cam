"""Renders every sound of the game into audio/. Usage (needs numpy; Blender's bundled Python has it):
    <blender>/5.3/python/bin/python tools/audio/build_audio.py [names...]
"""
import os
import sys
import time
from concurrent.futures import ProcessPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)


def job(item):
    import numpy as np
    import dsp
    import music
    import sfx
    kind, name = item
    t0 = time.time()
    if kind == "loop":
        x = sfx.LOOPS[name]()
        dsp.write_wav(f"{ROOT}/audio/sfx/{name}.wav", np.clip(x, -1, 1), loop=True)
    elif kind == "shot":
        x = sfx.SHOTS[name]()
        dsp.write_wav(f"{ROOT}/audio/sfx/{name}.wav", dsp.fade(x, 0, 0.01))
    else:
        full, air = music.TRACKS[name]()
        dsp.write_wav(f"{ROOT}/audio/music/{name}.wav", full, loop=True)
        dsp.write_wav(f"{ROOT}/audio/music/{name}_air.wav", air, loop=True)
        x = full
    seam = abs(float(np.atleast_2d(x)[0, 0] - np.atleast_2d(x)[0, -1]))
    return f"{kind:5s} {name:14s} {np.atleast_2d(x).shape[1] / dsp.SR:6.2f}s peak {np.abs(x).max():.2f} rms {np.sqrt(np.mean(x ** 2)):.3f} seam {seam:.3f}  ({time.time() - t0:.1f}s)"


def main():
    import music
    import sfx
    jobs = [("music", n) for n in music.TRACKS] + [("loop", n) for n in sfx.LOOPS] + [("shot", n) for n in sfx.SHOTS]
    want = sys.argv[1:]
    if want:
        jobs = [j for j in jobs if j[1] in want or j[0] in want]
    for d in ("sfx", "music"):
        os.makedirs(f"{ROOT}/audio/{d}", exist_ok=True)
    with ProcessPoolExecutor(max_workers=min(6, os.cpu_count() or 2)) as pool:
        for line in pool.map(job, jobs):
            print(line, flush=True)


if __name__ == "__main__":
    main()
