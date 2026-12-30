#!/usr/bin/env python3
"""Synthesises the ember of the story opening. Like synth_audio.py, but with nothing beyond the standard library.
The wolves are not synthesised: see gen_sounds.py."""
import math, os, random, struct, wave
SR = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
random.seed(5)


def save(name, x, vol):
    top = max(abs(v) for v in x) or 1.0
    with wave.open(f"{OUT}/{name}.wav", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(math.tanh(v / top * 1.2) / math.tanh(1.2) * vol * 32000)) for v in x))


def low(x, hz):
    """One-pole low-pass."""
    k = 1 - math.exp(-2 * math.pi * hz / SR); y = 0.0; out = []
    for v in x: y += k * (v - y); out.append(y)
    return out


def curve(points, t):
    for (t0, v0), (t1, v1) in zip(points, points[1:]):
        if t <= t1:
            k = (t - t0) / (t1 - t0); k = k * k * (3 - 2 * k); return v0 + (v1 - v0) * k
    return points[-1][1]


# The ember brightening: a breath of fire under a struck bell. Played higher the brighter it is (opening.gd).
n = int(SR * 1.5)
air = low(low([random.uniform(-1, 1) for _ in range(n)], 900), 900)
bell = [sum(a * math.exp(-t * d) * math.sin(2 * math.pi * f * t) for f, a, d in [(392, 1, 2.6), (393.6, .6, 2.4), (588, .55, 3.2), (784, .4, 4.2), (1176, .16, 6)]) * min(1, t / .03) for t in (i / SR for i in range(n))]
save("kindle", [(bell[i] * .6 + air[i] * 4.5 * curve([(0, 0), (.22, 1), (.6, .35), (1.5, 0)], i / SR)) * min(1, (n - i) / (SR * .1)) for i in range(n)], .6)
