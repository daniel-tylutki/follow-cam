"""Hillshade preview of a map: python preview.py kestrel out.png"""
import importlib, sys, time
import numpy as np
from geom import write_png, lerp
from layout import Layout
sys.path.insert(0, ".")
t = time.time()
m = importlib.import_module("maps." + sys.argv[1])
c, runs = m.build(preview=True)[:2]
c.auto_rock()
L = Layout(c, "x", "", "")
l, n = L.hillshade(3)
s = slice(None, None, 3)
img = np.repeat(lerp(0.25, 1.0, l)[..., None], 3, 2)
img = lerp(img, img * np.array([0.55, 0.45, 0.40]), c.rock[s, s][..., None])
img = lerp(img, np.array([0.5, 0.8, 1.0]), c.ice[s, s][..., None] * 0.7)
col = dict(blue=(0.2, 0.45, 1), red=(1, 0.25, 0.2), black=(0.1, 0.1, 0.1), green=(0.2, 0.8, 0.3), park=(1, 0.6, 0.1))
for r in runs.values():
    for p in r.pts[::2]:
        i, j = int((p[0] - c.x0) / c.cell / 3), int((p[1] - c.z0) / c.cell / 3)
        img[max(0, j - 1):j + 1, max(0, i - 1):i + 1] = col[r.diff]
write_png(sys.argv[2], np.clip(img * 255, 0, 255).astype(np.uint8))
sl = c.slope()
print("H", c.H.min(), c.H.max(), "slope mean %.2f p95 %.2f max %.2f" % (sl.mean(), np.percentile(sl, 95), sl.max()), "sec %.1f" % (time.time() - t))
for r in runs.values():
    g = -np.gradient(c.sample(r.pts[:, 0], r.pts[:, 1])) / (r.s[1] - r.s[0])
    print("%-9s len %5.0f  drop %4.0f  grade mean %.2f min %.2f p5 %.2f max %.2f" % (r.id, r.length, c.sample(*r.pts[0]) - c.sample(*r.pts[-1]), g.mean(), g.min(), np.percentile(g, 5), g.max()))
