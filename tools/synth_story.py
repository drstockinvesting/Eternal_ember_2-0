#!/usr/bin/env python3
"""Synthesises the animal sounds of the story opening. Like synth_audio.py, but with nothing beyond the standard library."""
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


def voice(d, pitch, loud, partials, rough=0.0, breath=0.0):
    ph = 0.0; out = []; n = int(SR * d)
    for i in range(n):
        t = i / SR; f = curve(pitch, t) * (1 + rough * random.uniform(-1, 1)); ph += f / SR
        out.append(curve(loud, t) * (sum(g * math.sin(2 * math.pi * ph * h) for h, g in partials) + breath * random.uniform(-1, 1)))
    return out


# A howl climbs, holds with a slow waver, and falls away; two more answer it from further off.
def howl(at, base, d, g):
    p = [(0, base * .62), (.35, base), (d * .6, base * 1.06), (d, base * .7)]
    x = voice(d, p, [(0, 0), (.25, 1), (d * .65, .8), (d, 0)], [(1, 1), (2, .45), (3, .18), (4, .06)], .004, .05)
    x = [v * (1 + .12 * math.sin(2 * math.pi * 5.2 * i / SR)) for i, v in enumerate(x)]
    return [0.0] * int(SR * at) + [v * g for v in low(x, 1500)]

parts = [howl(0, 415, 2.3, 1), howl(.7, 350, 2.1, .4), howl(1.05, 470, 1.8, .28)]
save("howl", [sum(p[i] if i < len(p) else 0.0 for p in parts) for i in range(max(map(len, parts)))], .6)
# A growl is a low throat with a rattle in it.
g = voice(1.1, [(0, 62), (.5, 74), (1.1, 55)], [(0, 0), (.12, 1), (.8, .8), (1.1, 0)], [(1, 1), (2, .8), (3, .6), (5, .4), (7, .25)], .05, .9)
save("growl", low([v * (.55 + .45 * math.copysign(1, math.sin(2 * math.pi * 27 * i / SR))) for i, v in enumerate(g)], 700), .6)
save("yelp", voice(.32, [(0, 620), (.06, 1050), (.32, 430)], [(0, 0), (.02, 1), (.12, .7), (.32, 0)], [(1, 1), (2, .5), (3, .3)], .01, .08), .5)

# The ember brightening: a breath of fire under a struck bell. Played higher the brighter it is (opening.gd).
n = int(SR * 1.5)
air = low(low([random.uniform(-1, 1) for _ in range(n)], 900), 900)
bell = [sum(a * math.exp(-t * d) * math.sin(2 * math.pi * f * t) for f, a, d in [(392, 1, 2.6), (393.6, .6, 2.4), (588, .55, 3.2), (784, .4, 4.2), (1176, .16, 6)]) * min(1, t / .03) for t in (i / SR for i in range(n))]
save("kindle", [(bell[i] * .6 + air[i] * 4.5 * curve([(0, 0), (.22, 1), (.6, .35), (1.5, 0)], i / SR)) * min(1, (n - i) / (SR * .1)) for i in range(n)], .6)
