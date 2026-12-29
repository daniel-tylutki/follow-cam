"""Sound effects. LOOPS are modulated by the game (volume, pitch); SHOTS are fire-and-forget."""
import numpy as np
from dsp import *


# ---- loops ---------------------------------------------------------------------------------------------------
def wind_low():
    s = 6.0
    x = shape(noise(s, 1), lambda f: 1 / (1 + (f / 180) ** 1.6) * (f > 25)) * slow(s, 1.2, 2, 0.55, 1.0)
    return rms(x, 0.20)


def wind_high():
    s = 6.0
    a = band(noise(s, 3), 500, 1500, 2) * slow(s, 1.6, 4, 0.35, 1.0)
    b = peaks(noise(s, 5), [(1150, 60, 1.0), (1720, 90, 0.6)]) * slow(s, 0.9, 6, 0.0, 1.0) * 5
    return rms(a + b * 0.35, 0.15)


def glide():
    s = 3.0
    x = band(noise(s, 7), 1800, 6500, 1) * slow(s, 9, 8, 0.65, 1.0) + band(noise(s, 9), 250, 700, 1) * 0.5
    return rms(x, 0.13)


def carve():
    s = 3.0
    grit = (rng(10).random(int(s * SR)) > 0.990) * rng(11).standard_normal(int(s * SR)) * 3
    x = band(noise(s, 12), 700, 5200, 1) * slow(s, 14, 13, 0.6, 1.0) + band(grit, 900, 4500, 1) * 1.6 + band(noise(s, 14), 90, 340, 2) * 1.6
    return rms(soft(rms(x, 0.35), 1.5), 0.17)


def powder():
    s = 4.0
    return rms(lowpass(noise(s, 15), 850, 1) * slow(s, 5, 16, 0.6, 1.0) + band(noise(s, 17), 2500, 7000, 1) * 0.18, 0.15)


def ice():
    s = 3.0
    chatter = 0.45 + 0.55 * np.abs(np.sin(2 * np.pi * 21 * t(s) + 2 * np.sin(2 * np.pi * 2 * t(s))))
    x = peaks(noise(s, 18), [(2600, 220, 1.0), (4100, 300, 0.8), (6200, 500, 0.4), (900, 160, 0.5)]) * chatter + band(noise(s, 19), 3000, 9000, 1) * 0.2
    return rms(x, 0.13)


def grind_metal():
    s = 3.0
    x = noise(s, 20)
    y = peaks(x, [(430, 9, 1.0), (812, 12, 1.1), (1373, 14, 0.9), (2121, 22, 0.8), (3140, 40, 0.5), (4420, 60, 0.35)]) * 7
    y = y * slow(s, 11, 21, 0.6, 1.0) + band(x, 1500, 7500, 1) * 0.5
    return rms(soft(y * 0.5, 1.5), 0.17)


def grind_wood():
    s = 3.0
    n = int(s * SR)
    knock = np.zeros(n)
    r = rng(22)
    for i in range(48):
        k = r.integers(0, n)
        g = env(1400, 0.001, 0.012) * np.sin(2 * np.pi * r.uniform(140, 260) * np.arange(1400) / SR) * r.uniform(0.3, 1)
        knock[(k + np.arange(1400)) % n] += g
    return rms(peaks(noise(s, 23), [(240, 60, 1), (520, 90, 0.8), (1100, 260, 0.35)]) * 3 + knock * 0.9 + band(noise(s, 24), 1200, 4200, 1) * 0.35, 0.17)


def rumble():
    s = 6.0
    x = shape(noise(s, 25), lambda f: 1 / (1 + (f / 75) ** 2.2) * (f > 22)) * slow(s, 5, 26, 0.5, 1.0)
    return rms(soft(rms(x, 0.4), 1.6) + band(noise(s, 27), 200, 900, 1) * 0.05 * slow(s, 7, 28), 0.24)


def lift_hum():
    s = 4.0
    x = sum(np.sin(2 * np.pi * f * t(s) + p) * g for f, g, p in [(55, 1, 0), (110, 0.7, 1), (165, 0.35, 2), (220.25, 0.25, 0.4)])
    click = np.zeros(int(s * SR))
    for k in range(8):
        i = int(k * SR * 0.5)
        click[i:i + 900] += env(900, 0.001, 0.008) * noise(900 / SR, 30 + k)
    return rms(x * 0.5 + band(click, 300, 2600, 1) * 1.1 + lowpass(noise(s, 29), 300, 1) * 0.5, 0.11)


# ---- one-shots -----------------------------------------------------------------------------------------------
def thump(f0, f1, sec, seed, body=1.0, snow=0.6, bright=3000):
    n = int(sec * SR)
    return sweep(f0, f1, sec, 9) * env(n, 0.002, sec * 0.28) * body + band(noise(sec, seed), 300, bright, 1) * env(n, 0.003, sec * 0.22) * snow


def whoosh(sec, lo, hi, seed, peak=0.45, q=0.35):
    """Band of noise whose centre rises and falls."""
    n = int(sec * SR)
    x = np.arange(n) / n
    w = np.exp(-((x - peak) / 0.20) ** 2)
    out = np.zeros(n)
    src = noise(sec, seed)
    for i in range(12):
        c = lo * (hi / lo) ** (i / 11)
        g = np.exp(-((w - i / 11) / q) ** 2)
        out += peaks(src, [(c, c * 0.22, 1.0)]) * g
    return fade(out * w, 0.01, 0.03)


def bell(f, sec, partials=((1, 1), (2.01, 0.45), (3.02, 0.22), (5.4, 0.10)), decay=0.35):
    x = t(sec)
    return sum(np.sin(2 * np.pi * f * r * x) * g * np.exp(-x / (decay / r ** 0.6)) for r, g in partials) * np.minimum(x / 0.002, 1)


def clank(freqs, sec, seed):
    x = t(sec)
    r = rng(seed)
    y = sum(np.sin(2 * np.pi * f * x + r.random() * 6) * np.exp(-x / r.uniform(0.05, 0.16)) * g for f, g in freqs)
    return y + highpass(noise(sec, seed + 1), 2000, 1) * env(len(x), 0.0005, 0.010)


def arp(freqs, gap, sec, decay=0.4, **kw):
    return mix(*[(i * gap, bell(f, sec, decay=decay, **kw)) for i, f in enumerate(freqs)])


NOTE = lambda m: 440.0 * 2 ** ((m - 69) / 12)

LOOPS = {f.__name__: f for f in (wind_low, wind_high, glide, carve, powder, ice, grind_metal, grind_wood, rumble, lift_hum)}

SHOTS = {
    "land_soft": lambda: norm(thump(130, 48, 0.30, 40, 0.8, 0.8, 2600), 0.7),
    "land_hard": lambda: norm(tail(thump(170, 38, 0.45, 41, 1.0, 0.9, 3600), 0.3, 0.25), 0.95),
    "land_perfect": lambda: norm(mix((0, thump(150, 45, 0.35, 42) * 1.0), (0.01, arp([NOTE(79), NOTE(86)], 0.05, 0.5) * 0.24)), 0.9),
    "pop": lambda: norm(mix((0, whoosh(0.28, 300, 2200, 43, 0.3)), (0, thump(220, 80, 0.12, 44, 0.8, 0.5) * 0.7)), 0.75),
    "pop_perfect": lambda: norm(mix((0, whoosh(0.34, 400, 3600, 45, 0.3)), (0, thump(240, 70, 0.14, 46) * 0.7), (0.0, bell(NOTE(88), 0.35, decay=0.16) * 0.35)), 0.85),
    "swish_a": lambda: norm(whoosh(0.42, 260, 1500, 47), 0.6),
    "swish_b": lambda: norm(whoosh(0.36, 340, 2100, 48), 0.6),
    "swish_c": lambda: norm(whoosh(0.50, 220, 1200, 49), 0.6),
    "grab": lambda: norm(band(noise(0.12, 50), 700, 4500, 1) * env(int(0.12 * SR), 0.004, 0.03) + band(noise(0.12, 51), 150, 420, 2) * env(int(0.12 * SR), 0.002, 0.02) * 2, 0.55),
    "rail_metal": lambda: norm(clank([(523, 1), (847, 0.9), (1391, 0.8), (2210, 0.6), (3320, 0.4)], 0.5, 52), 0.8),
    "rail_wood": lambda: norm(thump(260, 120, 0.22, 54, 1.0, 0.5, 1800) + clank([(310, 0.5), (640, 0.4)], 0.22, 55) * 0.4, 0.8),
    "switch_up": lambda: norm(clank([(980, 1), (1620, 0.7), (2600, 0.5)], 0.18, 56) + whoosh(0.18, 500, 2500, 57), 0.55),
    "hit_tree": lambda: norm(tail(mix((0, thump(190, 55, 0.35, 58, 1.2, 1.0, 2200)), (0.02, highpass(noise(0.7, 59), 2200, 1) * env(int(0.7 * SR), 0.03, 0.22) * 0.35)), 0.3, 0.2), 0.95),
    "tumble_a": lambda: norm(thump(120, 50, 0.24, 60, 0.7, 1.0, 1800), 0.7),
    "tumble_b": lambda: norm(thump(95, 42, 0.30, 61, 0.7, 1.0, 1500), 0.7),
    "tumble_c": lambda: norm(thump(145, 60, 0.20, 62, 0.6, 1.0, 2200), 0.7),
    "boost": lambda: norm(mix((0, whoosh(0.8, 180, 2600, 63, 0.25)), (0, sweep(70, 210, 0.5, -1.2) * env(int(0.5 * SR), 0.03, 0.2) * 0.5)), 0.8),
    "slingshot": lambda: norm(mix((0, whoosh(0.55, 300, 4200, 64, 0.22)), (0, sweep(140, 520, 0.28, -1.5) * env(int(0.28 * SR), 0.01, 0.1) * 0.4)), 0.85),
    "charge": lambda: norm(bell(NOTE(84), 0.18, decay=0.07) + bell(NOTE(91), 0.18, decay=0.05) * 0.5, 0.45),
    "near_miss": lambda: norm(whoosh(0.34, 420, 2600, 65, 0.5, 0.3), 0.85),
    "score": lambda: norm(bell(NOTE(76), 0.35, ((1, 1), (2, 0.35), (3, 0.12)), 0.16), 0.5),
    "bank": lambda: norm(tail(arp([NOTE(m) for m in (72, 76, 79, 84)], 0.055, 0.6, 0.3), 0.6, 0.25), 0.7),
    "lose": lambda: norm(tail(mix((0, sweep(420, 150, 0.45, 3) * env(int(0.45 * SR), 0.01, 0.2)), (0.02, sweep(316, 112, 0.45, 3) * env(int(0.45 * SR), 0.01, 0.2) * 0.7)), 0.3, 0.2), 0.5),
    "gate": lambda: norm(arp([NOTE(83), NOTE(88)], 0.05, 0.35, 0.16), 0.55),
    "gate_miss": lambda: norm(lowpass(np.sign(np.sin(2 * np.pi * 116 * t(0.28))) + np.sign(np.sin(2 * np.pi * 123 * t(0.28))), 900) * env(int(0.28 * SR), 0.005, 0.12), 0.5),
    "beep": lambda: norm(fade(np.sin(2 * np.pi * NOTE(76) * t(0.14)) + 0.2 * np.sin(4 * np.pi * NOTE(76) * t(0.14)), 0.004, 0.05), 0.5),
    "go": lambda: norm(tail(fade(sum(np.sin(2 * np.pi * NOTE(m) * t(0.45)) for m in (76, 83, 88)) * np.exp(-t(0.45) * 5), 0.004, 0.05), 0.4, 0.2), 0.7),
    "reel": lambda: norm(tail(mix((0, arp([NOTE(m) for m in (79, 83, 86, 91, 95)], 0.045, 0.5, 0.22)), (0.24, clank([(1800, 0.4), (2600, 0.3)], 0.06, 66) * 0.5), (0.30, clank([(1700, 0.4), (2500, 0.3)], 0.06, 67) * 0.5)), 0.5, 0.25), 0.7),
    "medal": lambda: norm(tail(mix((0, arp([NOTE(m) for m in (67, 72, 76, 79)], 0.11, 0.9, 0.5)), (0.46, sum(bell(NOTE(m), 1.4, decay=0.9) for m in (72, 76, 79, 84)) * 0.6)), 0.9, 0.3), 0.85),
    "fail": lambda: norm(tail(arp([NOTE(m) for m in (67, 63, 60)], 0.16, 0.7, 0.4), 0.5, 0.25), 0.55),
    "ui_move": lambda: norm(fade(bell(NOTE(81), 0.06, ((1, 1), (2, 0.2)), 0.03), 0.001, 0.01), 0.28),
    "ui_ok": lambda: norm(arp([NOTE(76), NOTE(83)], 0.045, 0.2, 0.10), 0.45),
    "ui_back": lambda: norm(arp([NOTE(79), NOTE(72)], 0.045, 0.2, 0.10), 0.4),
    "shutter": lambda: norm(mix((0, clank([(2300, 0.5), (3900, 0.4)], 0.05, 68)), (0.07, clank([(1900, 0.5), (3100, 0.4)], 0.07, 69))), 0.6),
    "zone": lambda: norm(tail(mix((0, bell(NOTE(64), 1.6, decay=1.0) * 0.6), (0.0, bell(NOTE(71), 1.6, decay=0.9) * 0.5), (0.12, bell(NOTE(76), 1.5, decay=0.8) * 0.4)), 1.0, 0.4), 0.5),
    "avalanche": lambda: norm(tail(mix((0, thump(90, 26, 1.4, 70, 1.4, 0.8, 900)), (0.25, lowpass(noise(1.6, 71), 260) * env(int(1.6 * SR), 0.3, 0.7) * 2)), 0.8, 0.3), 0.95),
}
