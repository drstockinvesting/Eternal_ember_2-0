#!/usr/bin/env python3
"""Synthesises every sound in the game (no third-party audio)."""
import os, wave
import numpy as np
SR = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
rng = np.random.default_rng(7)


def t(d): return np.arange(int(SR * d)) / SR
def env(x, a=.005, p=5.0):
    n = len(x); e = np.exp(-p * np.arange(n) / n); k = max(1, int(a * SR)); e[:k] *= np.linspace(0, 1, k); return x * e
def noise(d): return rng.uniform(-1, 1, int(SR * d))
def filt(x, lo, hi):
    f = np.fft.rfft(x); q = np.fft.rfftfreq(len(x), 1 / SR)
    g = 1 / (1 + (q / hi) ** 4) * (1 - 1 / (1 + (q / max(lo, 1)) ** 4)); return np.fft.irfft(f * g, len(x))
def sweep(f0, f1, d, k=1.0):
    x = t(d); f = f0 * (f1 / f0) ** ((x / d) ** k); return np.sin(2 * np.pi * np.cumsum(f) / SR)
def norm(x): return x / (np.max(np.abs(x)) + 1e-9)
def mix(*parts):
    n = max(int(o * SR) + len(x) for x, o, g in parts); y = np.zeros(n)
    for x, o, g in parts: i = int(o * SR); y[i:i + len(x)] += x * g
    return y
def bell(f, d, p=5, parts=((1, 1), (2.01, .5), (2.76, .35), (5.4, .2))):
    return env(sum(g * np.sin(2 * np.pi * f * m * t(d)) * np.exp(-m * 2 * t(d)) for m, g in parts), .002, p)
def save(name, x, vol=.8):
    x = np.tanh(norm(x) * 1.2) / np.tanh(1.2) * vol
    with wave.open(f"{OUT}/{name}.wav", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32000).astype("<i2").tobytes())


def whoosh(d, lo, hi):
    n = filt(noise(d), lo, hi); return n * np.sin(np.pi * (np.arange(len(n)) / len(n)) ** .7) ** 2

for i, (lo, hi) in enumerate([(500, 2200), (650, 2800), (420, 1900)]): save(f"swing{i+1}", whoosh(.2, lo, hi), .45)
save("swing_heavy", whoosh(.34, 180, 1100), .6)
for i in range(3):
    save(f"hit{i+1}", mix((env(filt(noise(.14), 300, 3800 + 500 * i), .001, 9), 0, 1), (env(sweep(190 + 25 * i, 55, .14), .001, 6), 0, 1.2)), .7)
save("hit_heavy", mix((env(filt(noise(.3), 100, 2600), .001, 9), 0, .9), (env(sweep(150, 36, .34), .001, 5), 0, 1.6)), .9)
save("crit", mix((env(filt(noise(.2), 900, 7000), .001, 9), 0, .8), (env(sweep(210, 45, .26), .001, 6), 0, 1.3), (bell(1480, .3, 6), 0, .35)), .85)
save("bones", mix(*[(env(filt(noise(.05), 900, 5200), .001, 8), rng.uniform(0, .32), rng.uniform(.4, 1)) for _ in range(12)]), .55)
save("block", mix((bell(420, .22, 8), 0, .7), (env(filt(noise(.1), 400, 3000), .001, 8), 0, 1)), .6)
save("parry", mix((bell(1150, .8, 5), 0, 1), (bell(1735, .7, 5), .01, .7), (env(filt(noise(.12), 1500, 9000), .001, 8), 0, .7), (env(sweep(120, 40, .3), .001, 5), 0, .8)), .85)
save("dodge", whoosh(.24, 250, 1400), .45)
save("perfect_dodge", mix((whoosh(.6, 200, 2500), 0, .8), (env(sweep(900, 170, .7), .01, 3), 0, .5), (bell(660, .8, 4), .05, .35)), .8)
save("jump", whoosh(.16, 300, 1200), .35)
save("land", env(filt(noise(.14), 50, 500), .002, 7), .45)
save("step", env(filt(noise(.07), 80, 900), .002, 7), .25)
save("hurt", mix((env(sweep(220, 70, .24), .001, 5), 0, 1), (env(filt(noise(.2), 150, 1600), .001, 7), 0, 1)), .8)
save("explode", mix((env(filt(noise(.8), 40, 1400), .002, 6), 0, 1), (env(sweep(110, 26, .7), .001, 4), 0, 1.2)), .9)
save("fire", env(filt(noise(.5), 200, 2600) * (1 + .5 * np.sin(2 * np.pi * 23 * t(.5))), .03, 4), .6)
save("bolt", mix((env(sweep(1400, 260, .24), .002, 5), 0, .7), (env(filt(noise(.24), 700, 5000), .002, 6), 0, .5)), .5)
save("zap", env(np.sign(sweep(1800, 120, .22)) * .4 + filt(noise(.22), 1500, 8000), .001, 6), .45)
save("chain", mix(*[(bell(900 + 60 * k, .09, 6), .035 * k, .7) for k in range(8)]), .55)
save("break", mix((env(filt(noise(.25), 200, 2600), .001, 7), 0, 1), *[(env(filt(noise(.05), 500, 3000), .001, 6), .05 + .04 * k, .5) for k in range(5)]), .65)
save("embers", mix((bell(1320, .16, 7), 0, .6), (bell(1980, .14, 7), .04, .4)), .3)
save("heal", mix(*[(bell(f, .8, 4, ((1, 1), (2, .3))), .08 * k, .7) for k, f in enumerate((392, 494, 587, 784))]), .55)
save("levelup", mix(*[(bell(f, 1.3, 4, ((1, 1), (2, .4), (3, .2))), .1 * k, .8) for k, f in enumerate((294, 370, 440, 587, 740))]), .75)
save("upgrade", mix((bell(520, .4, 6), 0, 1), (bell(520, .4, 6), .26, 1), (bell(780, .9, 4), .54, 1)), .7)
for k, fs in enumerate([(523,), (587, 740), (587, 740, 880), (440, 587, 740, 988), (330, 440, 554, 659, 880, 1109)]):
    save(f"loot{k}", mix(*[(bell(f, .5 + .25 * k, 4), .07 * i, .8) for i, f in enumerate(fs)]), .4 + .09 * k)
save("ui", env(sweep(700, 520, .05), .002, 5), .3)
save("deny", env(np.sign(sweep(150, 110, .16)), .004, 4), .25)
save("ignite", mix((env(filt(noise(1.4), 60, 1800), .12, 4), 0, 1), (env(sweep(60, 240, 1.0), .1, 3), 0, .7), (bell(294, 1.6, 3), .25, .5)), .85)
save("roar", mix((env(filt(np.sign(sweep(95, 44, 1.5)) * (1 + .6 * np.sin(2 * np.pi * 31 * t(1.5))) + .8 * noise(1.5), 50, 900), .12, 3), 0, 1)), .9)
save("death", mix((env(sweep(147, 73, 2.4), .02, 3), 0, 1), (env(sweep(175, 87, 2.4), .02, 3), 0, .7), (env(filt(noise(2.4), 40, 400), .2, 3), 0, .7)), .8)
save("telegraph", mix((bell(1760, .22, 6), 0, 1), (bell(2217, .2, 6), .03, .6)), .35)


# --- music: seamless loops (tails wrap round) ---
def loop(d, parts):
    n = int(d * SR); y = np.zeros(n)
    for x, o, g in parts:
        i = (np.arange(len(x)) + int(o * SR)) % n; np.add.at(y, i, x * g)
    return y
def pad(f, d):
    x = t(d); s = sum(np.sin(2 * np.pi * f * (1 + dt) * h * x + dt * 900) / h ** 1.6 for dt in (-.003, 0, .0035) for h in (1, 2, 3, 4)); return s * np.sin(np.pi * x / d) ** .8
def drum(f=70, d=.5): return env(sweep(f * 1.9, f * .6, d), .001, 6) + .3 * env(filt(noise(d), 80, 900), .001, 14)
def pluck(f, d=1.2): return env(sum(np.sin(2 * np.pi * f * h * t(d)) / h * np.exp(-h * 2.2 * t(d)) for h in range(1, 7)), .003, 4)
def hz(m): return 440 * 2 ** ((m - 69) / 12)

chords = [(38, 45, 53, 57), (34, 41, 50, 53), (36, 43, 52, 55), (33, 45, 49, 52)]
p = [(pad(hz(m), 9.5), 6 * i, .5 if m < 40 else .28) for i, c in enumerate(chords) for m in c]
mel = [(0, 69), (3, 65), (4.5, 64), (7.5, 62), (10.5, 65), (12, 67), (15, 64), (18, 61), (21, 64)]
p += [(pluck(hz(m), 2.4), o, .5) for o, m in mel]
save("music_hub", loop(24, p), .45)

B = 60 / 132.0; bars = 16; parts = []
roots = [38, 38, 41, 36, 38, 38, 34, 33] * 2
for b in range(bars):
    r = roots[b]; o = b * 4 * B
    for k, s in enumerate((0, 1.5, 2, 3, 3.5)): parts.append((drum(62, .4), o + s * B, 1.1 if k == 0 else .75))
    parts += [(env(filt(noise(.2), 700, 5000), .001, 8), o + s * B, .5) for s in (1, 3)]
    parts += [(env(filt(noise(.05), 4000, 9000), .001, 6), o + s * .5 * B, .16) for s in range(8)]
    for s in range(8):
        if s in (0, 1, 3, 4, 6, 7): parts.append((env(filt(np.sign(np.sin(2 * np.pi * hz(r) * t(.24))), 40, 750), .004, 4), o + s * .5 * B, .5))
    parts += [(pad(hz(m), 4 * B * 1.25), o, .2) for m in (r + 12, r + 19, r + 24)]
riff = [62, 65, 69, 68, 65, 62, 61, 57]
for b in range(8, 16):
    for s, m in enumerate(riff):
        if (s + b) % 3 != 2: parts.append((pluck(hz(m + (roots[b] - 38) % 12), .7), (b * 4 + s * .5) * B, .42))
save("music_battle", loop(bars * 4 * B, parts), .5)
