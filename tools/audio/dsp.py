"""Small synthesis toolbox (numpy only).

Everything loop-shaped is processed circularly (FFT filters, FFT reverb, wrapped notes), so loops have no seam.
"""
import struct
import numpy as np

SR = 32000


def rng(seed):
    return np.random.default_rng(seed)


def t(sec):
    return np.arange(int(sec * SR)) / SR


def noise(sec, seed=0):
    return rng(seed).standard_normal(int(sec * SR))


def shape(x, curve):
    """Filter by a gain curve over frequency; circular, so the result loops."""
    f = np.fft.rfftfreq(x.shape[-1], 1 / SR)
    return np.fft.irfft(np.fft.rfft(x) * curve(f), x.shape[-1])


def lowpass(x, fc, order=2):
    return shape(x, lambda f: 1 / np.sqrt(1 + (f / fc) ** (2 * order)))


def highpass(x, fc, order=2):
    return shape(x, lambda f: 1 / np.sqrt(1 + (fc / np.maximum(f, 1e-3)) ** (2 * order)))


def band(x, lo, hi, order=2):
    return highpass(lowpass(x, hi, order), lo, order)


def peaks(x, items):
    """Resonances: items = [(freq, width, gain)], on top of silence."""
    return shape(x, lambda f: sum(g * np.exp(-0.5 * ((f - c) / w) ** 2) for c, w, g in items))


def slow(sec, rate, seed, lo=0.0, hi=1.0):
    """A looping random curve with roughly `rate` wiggles per second."""
    n = int(sec * SR)
    k = max(1, int(rate * sec))
    r = rng(seed)
    x = np.arange(n) / n
    y = sum(np.sin(2 * np.pi * (h * x + r.random())) * r.uniform(0.5, 1) / np.sqrt(h) for h in range(1, k + 1))
    y = (y - y.min()) / max(np.ptp(y), 1e-9)
    return lo + (hi - lo) * y


def env(n, attack, decay, curve=4.0):
    """Percussive envelope: linear attack, exponential decay."""
    x = np.arange(n) / SR
    return np.minimum(x / max(attack, 1e-4), 1.0) * np.exp(-np.maximum(x - attack, 0) / max(decay, 1e-4) * curve / 4.0)


def sweep(f0, f1, sec, k=6.0):
    x = t(sec)
    f = f1 + (f0 - f1) * np.exp(-x * k / sec)
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def fade(x, a=0.002, b=0.01):
    n, m = int(a * SR), int(b * SR)
    x = x.copy()
    if n:
        x[..., :n] *= np.linspace(0, 1, n)
    if m:
        x[..., -m:] *= np.linspace(1, 0, m)
    return x


def norm(x, peak=0.9):
    return x / max(np.abs(x).max(), 1e-9) * peak


def rms(x, level):
    return x / max(np.sqrt(np.mean(x ** 2)), 1e-9) * level


def soft(x, drive=1.0):
    return np.tanh(x * drive) / np.tanh(drive)


def mix(*parts):
    """parts = (start seconds, signal)."""
    n = max(int(s * SR) + len(x) for s, x in parts)
    out = np.zeros(n)
    for s, x in parts:
        i = int(s * SR)
        out[i:i + len(x)] += x
    return out


def tail(x, sec, wet=0.3, seed=1, tone=5000):
    """Mono reverb tail for one-shots."""
    n = len(x) + int(sec * SR)
    ir = lowpass(noise(sec, seed) * np.exp(-t(sec) * 6.0 / sec), tone)
    ir /= np.sqrt(np.sum(ir ** 2))
    f = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(ir, n), n)
    out = np.zeros(n)
    out[:len(x)] = x
    return fade(out + f * wet, 0, 0.05)


def write_wav(path, x, loop=False):
    """16 bit WAV; loops carry a `smpl` chunk so Godot imports them as looping."""
    x = np.atleast_2d(x)
    ch, n = x.shape
    pcm = (np.clip(x.T, -1, 1) * 32767).astype("<i2").tobytes()
    chunks = b"fmt " + struct.pack("<IHHIIHH", 16, 1, ch, SR, SR * ch * 2, ch * 2, 16)
    if loop:
        chunks += b"smpl" + struct.pack("<I9I6I", 60, 0, 0, int(1e9 / SR), 60, 0, 0, 0, 1, 0, 0, 0, 0, n - 1, 0, 0)
    chunks += b"data" + struct.pack("<I", len(pcm)) + pcm
    with open(path, "wb") as f:
        f.write(b"RIFF" + struct.pack("<I", 4 + len(chunks)) + b"WAVE" + chunks)
