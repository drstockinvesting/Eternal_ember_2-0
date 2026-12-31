"""What is heard in the background of the nine refuges and on the Storm Stair, each a loop without a seam, and thunder.
    uv run --with numpy tools/synth_places.py          writes assets/audio/amb_*.wav and thunder*.wav"""
import os, wave
import numpy as np

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
rng = np.random.default_rng(11)


def noise(n, lo, hi, tilt=0.0):
    """Noise between two frequencies, darker the higher the tilt. Made in the frequency domain, so its end meets its start."""
    f = np.fft.rfftfreq(n, 1 / SR)
    m = 1 / (1 + (lo / np.maximum(f, 1e-3)) ** 6) / (1 + (f / hi) ** 6) * np.maximum(f, 20.0) ** -tilt
    m[0] = 0
    x = np.fft.irfft(m * np.exp(2j * np.pi * rng.random(len(f))), n)
    return x / np.abs(x).std() / 3


def sway(n, slowest, deep, k=5):
    """A slow swell around 1 that comes round again at the end of the loop."""
    t = np.arange(n) / n
    s = sum(np.sin(2 * np.pi * ((slowest + i) * t + rng.random())) / (1 + i * 0.5) for i in range(k))
    return np.clip(1 + deep * s / k * 1.8, 0.02, None)


def put(x, y, at, gain=1.0):
    """Adds y to the loop, running on from the end into the start."""
    x[(int(at) + np.arange(len(y))) % len(x)] += y * gain


def grain(ms, lo, hi, attack=0.02):
    n = max(8, int(SR * ms / 1000))
    f = np.fft.rfftfreq(n, 1 / SR)
    y = np.fft.irfft(np.fft.rfft(rng.standard_normal(n)) * ((f > lo) & (f < hi)), n)
    t = np.linspace(0, 1, n)
    return y / (np.abs(y).max() + 1e-9) * np.minimum(t / attack, 1) * np.exp(-5 * t)


def tone(hz, ms, decay=5.0, bend=0.0):
    t = np.arange(int(SR * ms / 1000)) / SR
    f = hz * (1 + bend * t / t[-1])
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-decay * t / t[-1]) * np.minimum(t / 0.004, 1)


def fire(n, crackles, body=1.0):
    x = noise(n, 90, 2600, 0.5) * 0.05 * body * sway(n, 9, 0.35, 9) + noise(n, 3000, 9000) * 0.012 * body
    at = 0.0
    while at < n:                                   # it spits in flurries, not evenly
        for _ in range(1 + rng.poisson(2.2)):
            put(x, grain(rng.uniform(1.5, 9) if rng.random() < 0.85 else rng.uniform(20, 45), rng.uniform(500, 1800), 10500, 0.01), at, 0.05 + rng.random() ** 3 * 0.95)
            at += SR * rng.exponential(0.035)
        at += SR * rng.exponential(3.0 / crackles)
    return x


def drip(x, times, lo=700, hi=1500):
    for _ in range(times):
        at, f, g = rng.integers(len(x)), rng.uniform(lo, hi), rng.uniform(0.06, 0.2)
        for k in range(4): put(x, tone(f, 90, 7, 0.5), at + k * SR * 0.19, g * 0.4 ** k)


def forge(n):
    x = noise(n, 35, 170, 0.5) * 0.45 * sway(n, 2, 0.25) + fire(n, 5, 0.5) * 0.6
    for _ in range(5):                              # steam
        m = int(SR * rng.uniform(1.4, 3.0))
        put(x, noise(m, 2200, 7500) * np.sin(np.linspace(0, np.pi, m)) ** 2, rng.integers(n), rng.uniform(0.08, 0.2))
    return x


def kettle(n):
    x = fire(n, 13)
    for _ in range(int(7 * n / SR)): put(x, tone(rng.uniform(260, 700), rng.uniform(20, 55), 5, 0.9), rng.integers(n), rng.uniform(0.01, 0.07))
    return x


def water(n):
    x = noise(n, 200, 2400, 0.8) * 0.05 * sway(n, 4, 0.6)
    for _ in range(12):                             # a lap: a rush of bubbles, each a chirp of its own
        at, g = rng.integers(n), rng.uniform(0.4, 1.0)
        m = int(SR * rng.uniform(0.9, 1.6))
        put(x, noise(m, 300, 3400, 0.7) * np.sin(np.linspace(0, np.pi, m)) ** 3, at, 0.16 * g)
        for _ in range(26): put(x, tone(rng.uniform(320, 1500), rng.uniform(12, 50), 5, rng.uniform(0.2, 1.1)), at + m * rng.beta(3, 3), rng.uniform(0.01, 0.09) * g)
    drip(x, 6)
    for _ in range(4):                              # a rope takes the strain
        t = np.arange(int(SR * 0.7)) / SR
        put(x, np.sign(np.sin(2 * np.pi * (48 + 14 * t) * t)) * np.sin(2 * np.pi * 330 * t) * np.sin(np.pi * t / 0.7) ** 2, rng.integers(n), 0.02)
    return x


def quill(n):
    x = noise(n, 150, 3000, 0.9) * 0.012
    at = 0.4 * SR
    while at < n - SR * 2.2:
        for _ in range(rng.integers(5, 11)):        # a line of writing, then the pen is dipped
            put(x, grain(rng.uniform(60, 150), 1500, 9500, 0.3), at, rng.uniform(0.06, 0.15))
            at += SR * rng.uniform(0.11, 0.24)
        at += SR * rng.uniform(0.9, 2.0)
    return x


def empty(n):
    return noise(n, 70, 210, 0.5) * 0.3 * sway(n, 1, 0.55) + noise(n, 380, 520) * 0.05 * sway(n, 2, 0.9)


def garden(n):
    x = noise(n, 900, 5200, 0.7) * 0.07 * sway(n, 3, 0.25) + noise(n, 120, 600, 0.6) * 0.07 * sway(n, 2, 0.5)
    for _ in range(int(9 * n / SR)): put(x, tone(rng.uniform(700, 1900), 45, 6, 0.4), rng.integers(n), rng.uniform(0.01, 0.04))
    for bird in range(5):
        f0, far = rng.uniform(2300, 4600), rng.uniform(0.25, 1.0)
        for _ in range(3):
            at = rng.integers(n)
            for k in range(rng.integers(2, 7)):
                m = int(SR * rng.uniform(0.06, 0.15))
                t = np.linspace(0, 1, m)
                f = f0 * (1 + rng.uniform(-0.16, 0.16) + rng.uniform(-0.22, 0.22) * t + 0.05 * np.sin(2 * np.pi * rng.uniform(2, 5) * t))
                y = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * t) ** 1.5
                put(x, y, at, 0.16 * far)
                put(x, y, at + 0.13 * SR, 0.03 * far)
                at += m + SR * rng.uniform(0.03, 0.12)
    return x


def whisper(n):
    x = fire(n, 2, 0.6) * 0.6
    for who in range(3):                            # voices without words, from behind boards
        for _ in range(3):
            at = rng.integers(n)
            for k in range(rng.integers(4, 9)):
                m = int(SR * rng.uniform(0.09, 0.24))
                c = rng.uniform(420, 1100) + who * 160
                put(x, noise(m, c * 0.7, c * 1.5) * np.sin(np.linspace(0, np.pi, m)) ** 1.5, at, rng.uniform(0.05, 0.12))
                at += m + SR * rng.uniform(0.02, 0.09)
    return x


def wind(n, rain=0.13):
    x = noise(n, 60, 340, 0.7) * 0.55 * sway(n, 2, 0.6)
    for f in (410, 560, 730): x += noise(n, f * 0.92, f * 1.08) * 0.1 * sway(n, 3, 1.1) ** 2
    return x + noise(n, 1500, 8000, 0.3) * rain * sway(n, 2, 0.25)


def embers(n):
    return fire(n, 2.4, 0.5) * 0.8 + noise(n, 90, 300, 0.7) * 0.2 * sway(n, 1, 0.8)


def thunder(sec, near):
    n = int(SR * sec)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for _ in range(9):                              # one clap after another, further and further off
        at = rng.random() ** 2 * sec * 0.5
        m = int(SR * rng.uniform(0.7, 2.0))
        y = noise(m, 28, rng.uniform(110, 420 if near else 200), 0.8) * np.exp(-np.linspace(0, 5, m)) * np.minimum(np.arange(m) / (SR * 0.03), 1)
        i = int(at * SR)
        x[i:i + m] += y[:n - i] * (1 - at / sec)
    return np.tanh(x * 1.6) * np.minimum((sec - t) / 1.5, 1)


def save(name, x, peak):
    x = x / np.abs(x).max() * peak
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1), w.setsampwidth(2), w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


if __name__ == "__main__":
    n = SR * 14
    for name, fn in {"forge": forge, "kettle": kettle, "water": water, "quill": quill, "empty": empty, "garden": garden, "whisper": whisper, "wind": wind, "embers": embers}.items():
        save("amb_" + name, fn(n), 0.6)
    for i, near in enumerate((True, False, False)): save("thunder%d" % (i + 1), thunder(5.0, near), 0.85)
