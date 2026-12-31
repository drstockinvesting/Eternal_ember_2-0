"""Cuts the takes that tools/gen_sounds.py made into the game's files: assets/audio/<id>.wav, 22050 Hz mono.
    uv run --with numpy --with scipy tools/cut_sounds.py <folder with the takes>
Loudness is measured over the loudest 50 ms. Footfalls all get that of the synthesised step they replaced, as the ear weighs it (dBA),
so that a volume in the code means the same on every ground."""
import os, sys, wave
import numpy as np
from scipy.signal import butter, resample, resample_poly, sosfiltfilt

SR, OUT = 22050, os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
# id: (take, start and end in seconds or None for all of it, loudness)
VOICES = {
    "growl1": ("growl_6", None, .38), "growl2": ("growl_11", None, .38), "growl3": ("growl_3", None, .38),
    "snarl1": ("snarl_8", None, .40), "snarl2": ("snarl_4", None, .40), "snarl3": ("snarl_7", None, .40),
    "bite1": ("bite_10", None, .42), "bite2": ("bite_3", None, .42), "bite3": ("bite_7", None, .42),
    "yelp1": ("yelp_5", None, .36), "yelp2": ("yelp_11", None, .36), "yelp3": ("yelp_2", None, .36),
    "alpha_growl1": ("alphagrowl_2", None, .45), "alpha_growl2": ("alphagrowl_6", None, .45), "alpha_growl3": ("alphagrowl_1", None, .45),
    "alpha_snarl1": ("alpharoar_1", None, .45), "alpha_snarl2": ("alpharoar_9", None, .45), "alpha_snarl3": ("alpharoar_5", None, .45),
    "squeak": ("rat_0", (0, .36), .25)}
# The howls are built from takes of one lone wolf ("howl" in gen_sounds.py): they rise, hold and fall as a wolf does. The model's far, pack and
# giant howls do not: they stand on one note like a siren or a horn. Leave the breath in the takes; cleaned of it they sound like a flute.
# id: (loudness, seconds, seconds to fade, highest frequency let through, echo, [starts at, how strong, take, pitch])
HOWLS = {
    "howl_far": (.30, 6.2, 1.2, 2600, .18, [(0, 1, "howl_7", 1)]),
    "howl_pack": (.42, 7.0, 1.2, None, 0, [(0, 1, "howl_3", 1), (.7, .75, "howl_6", .88), (1.6, .65, "howl_10", 1.14), (2.6, .5, "howl_4", .8)]),
    "alpha_howl": (.45, 4.6, 1.3, None, 0, [(0, 1, "howl_7", .75), (0, .3, "alphagrowl_1", 1)])}      # with a growl under it
DEEP = {"alpha_bite1": "bite_4", "alpha_bite2": "bite_11", "alpha_bite3": "bite_6"}      # the same jaws, a good deal bigger
# ground: (take, highest frequency let through, seconds of one step). Earth and grass swallow a step, stone and boards ring.
STEPS = {"dirt": ("stepdirt_4", 1500, .20), "grass": ("stepgrass_2", 2600, .26), "stone": ("stepstone_2", None, .22), "wood": ("stepwood_2", None, .22)}


def load(folder, take):
    w = wave.open(os.path.join(folder, take + ".wav"))
    x = np.frombuffer(w.readframes(w.getnframes()), "<i2").reshape(-1, w.getnchannels()).mean(1) / 32768.0
    return resample_poly(x, SR, w.getframerate())


def loud(x):
    n = int(SR * .05)
    return np.sqrt(np.convolve(np.pad(x, (0, n)) ** 2, np.ones(n) / n, "valid").max())


def heard(x):
    """The same, weighted by how well each pitch is heard (the A curve)."""
    f = np.fft.rfftfreq(len(x) * 2, 1 / SR) ** 2
    a = 1.2589 * 12194**2 * f**2 / ((f + 20.6**2) * np.sqrt((f + 107.7**2) * (f + 737.9**2)) * (f + 12194**2))
    return loud(np.fft.irfft(np.fft.rfft(x, len(x) * 2) * a)[:len(x)])


def old_step():
    """The step the game had before, from tools/synth_audio.py: 70 ms of noise between 80 and 900 Hz, dying away, peak at .244."""
    r = np.random.default_rng(1)
    out = []
    for _ in range(200):
        n = int(SR * .07)
        x = sosfiltfilt(butter(2, [80, 900], "band", fs=SR, output="sos"), r.uniform(-1, 1, n)) * np.exp(-7 * np.arange(n) / n)
        out.append(heard(x / np.abs(x).max() * .244))
    return np.mean(out)


def cut(x, a=.004, b=.05):
    x = x.copy()
    n, m = int(SR * a), min(int(SR * b), len(x) // 2)
    x[:n] *= np.linspace(0, 1, n)
    x[-m:] *= np.linspace(1, 0, m) ** 1.5
    return x


def trim(x, k=.02):
    x = x[:len(x) - int(SR * .25)]                 # the model leaves a little noise at the very end
    e = np.sqrt(np.convolve(x * x, np.ones(220) / 220, "same"))
    on = np.where(e > e.max() * k)[0]
    return x[max(0, on[0] - 100):on[-1] + 400]


def save(name, x, level, by=loud):
    x = x * level / by(x)
    top = np.abs(x).max()
    if top > .97: x = np.tanh(x / .97 * 1.0) * .97 if top < 1.6 else x / top * .97
    w = wave.open(os.path.join(OUT, name + ".wav"), "wb")
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()); w.close()
    print("%-14s %.2f s  loudness %.3f  peak %.2f" % (name, len(x) / SR, loud(x), np.abs(x).max()))


def echo(x, wet):
    """The far side of a valley answering, 1.2 s of it."""
    n = int(SR * 1.2)
    ir = sosfiltfilt(butter(2, [150, 2200], "band", fs=SR, output="sos"), np.random.default_rng(1).normal(size=n) * np.exp(-6.9 * np.arange(n) / n))
    size = len(x) + n
    w = np.fft.irfft(np.fft.rfft(x, 2 * size) * np.fft.rfft(ir, 2 * size))[:size]
    return np.pad(x, (0, n)) + wet * w * np.sqrt((x ** 2).sum() / (w ** 2).sum())


def howl(folder, secs, fade, top, wet, parts):
    out = np.zeros(int(SR * (secs + 6)))
    for at, strong, take, pitch in parts:
        x = trim(load(folder, take))
        x = cut(x / np.abs(x).max(), .03, .4)
        if "growl" in take: x = cut(x[:int(SR * 2.2)], .03, 1.6)
        x = resample(x, int(len(x) / pitch))
        i = int(SR * at)
        out[i:i + len(x)] += strong * x[:len(out) - i]
    if top: out = sosfiltfilt(butter(2, top, "low", fs=SR, output="sos"), out)
    if wet: out = echo(out, wet)
    return cut(out[:int(SR * secs)], .006, fade)


def main(folder):
    low = butter(2, 45, "high", fs=SR, output="sos")
    for name, (take, part, level) in VOICES.items():
        x = sosfiltfilt(low, load(folder, take))
        x = x[int(part[0] * SR):int(part[1] * SR)] if part else trim(x, .25 if "bite" in name else .02)      # a bite starts right where the jaws close
        save(name, cut(x, .006, .12), level)
    for name, (level, *how) in HOWLS.items(): save(name, howl(folder, *how), level)
    for name, take in DEEP.items(): save(name, cut(resample_poly(trim(sosfiltfilt(low, load(folder, take)), .25), 3, 2)), .45)
    step = old_step()
    for ground, (take, top, length) in STEPS.items():
        x = sosfiltfilt(butter(2, 60, "high", fs=SR, output="sos"), load(folder, take))
        e = np.sqrt(np.convolve(x * x, np.ones(110) / 110, "same"))
        hits, i = [], int(SR * .3)
        while i < len(x) - int(SR * .5):                # every step: where it gets loud after some quiet
            if e[i] > e.max() * .16:
                hits.append(i)
                i += int(SR * .4)
            i += 1
        # the four most alike in loudness, so that none stands out
        cuts = [x[h - int(SR * .012):h + int(SR * length)] for h in hits]
        mid = np.median([loud(c) for c in cuts])
        for n, c in enumerate(sorted(cuts, key=lambda c: abs(np.log(loud(c) / mid)))[:4]):
            if top: c = sosfiltfilt(butter(2, top, "low", fs=SR, output="sos"), c)
            save("step_%s%d" % (ground, n + 1), cut(c, .002, .08), step, heard)


main(sys.argv[1])
