#!/usr/bin/env python3
"""Packs PBR materials into two texture arrays shared by the whole game (one shader, one bind, any material).

  assets/surfaces/albedo.png        N vertical slices, sRGB colour with a little AO baked in
  assets/surfaces/normal_rough.png  N vertical slices, normal.x, normal.y (OpenGL), roughness
  tools/heights/<layer>.png         relief used by bake_art.gd to displace walls and floors (not shipped)

Usage: make_surfaces.py [folder]   folder holds <layer>/{diff,nor,rough,ao,disp}.* scans (see fetch_surfaces.py).
A layer without a folder is generated procedurally, so the build never depends on a download.
"""
import glob, os, sys
import numpy as np
from PIL import Image

S = 1024
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SRC = sys.argv[1] if len(sys.argv) > 1 else ""
LAYERS = "wall_ashlar wall_brick floor_flag dirt wood metal leather cloth bone wall_rock macro".split()
NEUTRAL = {"wood", "metal", "leather", "cloth", "bone", "macro"}      # multiplied by a per-vertex colour, so stored at mean 0.5
# Colour grade for scans: (target brightness, saturation). One moody palette from many photographers.
GRADE = {"wall_ashlar": (.34, .75), "wall_brick": (.31, .62), "floor_flag": (.27, .5), "dirt": (.24, .7), "wall_rock": (.36, .5)}
yy, xx = np.mgrid[0:S, 0:S] / S


def noise(beta, seed, ax=1.0, ay=1.0):
    """Tileable spectral noise, 0..1. ax/ay stretch it into grain."""
    r = np.random.default_rng(seed)
    f = np.hypot(np.fft.fftfreq(S)[:, None] * S * ay, np.fft.fftfreq(S)[None, :] * S * ax)
    f[0, 0] = 1
    n = np.fft.ifft2(np.fft.fft2(r.standard_normal((S, S))) / f ** beta).real
    lo, hi = np.percentile(n, [1, 99])
    return np.clip((n - lo) / (hi - lo), 0, 1)


def blur(a, px):
    fy, fx = np.fft.fftfreq(S)[:, None], np.fft.fftfreq(S)[None, :]
    return np.fft.ifft2(np.fft.fft2(a) * np.exp(-2 * (np.pi * px) ** 2 * (fx * fx + fy * fy))).real


def blocks(rows, cols, seed, gap=0.012, jitter=0.25, warp=0.006):
    """Irregular masonry courses: height 0..1 with worn edges, and a random value per block."""
    r = np.random.default_rng(seed)
    x = (xx + (noise(1.8, seed + 1) - .5) * warp * 2) % 1
    y = (yy + (noise(1.8, seed + 2) - .5) * warp * 2) % 1
    e = np.cumsum(1 + r.uniform(-jitter, jitter, rows)); e = np.r_[0, e / e[-1]]
    row = np.clip(np.searchsorted(e, y, "right") - 1, 0, rows - 1)
    d, idv = np.zeros((S, S)), np.zeros((S, S))
    for i in range(rows):
        m = row == i
        n = cols + r.integers(-1, 2)
        c = np.cumsum(1 + r.uniform(-jitter, jitter, n)); c = np.r_[0, c / c[-1]]
        xs = (x[m] + (i % 2) * .5 / n + r.uniform(0, .2)) % 1
        k = np.clip(np.searchsorted(c, xs, "right") - 1, 0, n - 1)
        d[m] = np.minimum(np.minimum(xs - c[k], c[k + 1] - xs), np.minimum(y[m] - e[i], e[i + 1] - y[m]))
        idv[m] = r.random(n)[k]
    edge = d + (noise(1.2, seed + 3) - .5) * gap * 1.2
    return np.clip((edge - gap * .4) / (gap * 1.6), 0, 1) ** .6, idv


def mix(a, b, t):
    return np.asarray(a) * (1 - t[..., None]) + np.asarray(b) * t[..., None]


def procedural(name, seed):
    """-> albedo (sRGB 0..1), height 0..1, roughness, relief strength"""
    big, mid, fine = noise(1.9, seed), noise(1.3, seed + 10), noise(.7, seed + 20)
    crack = np.clip(1 - np.abs(noise(1.7, seed + 30) - .5) * 55, 0, 1) * (noise(1.8, seed + 31) > .55)
    if name in ("wall_ashlar", "wall_brick", "floor_flag"):
        rows, cols, gap, a, b = {"wall_ashlar": (6, 3, .012, (.30, .30, .31), (.47, .45, .43)),
                                 "wall_brick": (14, 6, .007, (.27, .16, .12), (.44, .27, .2)),
                                 "floor_flag": (4, 4, .008, (.27, .27, .28), (.43, .41, .39))}[name]
        m, idv = blocks(rows, cols, seed, gap)
        h = m * (.72 + .16 * idv + .1 * mid) + .05 * fine - .16 * crack * m
        c = mix(a, b, np.clip(.45 * idv + .35 * big + .3 * (mid - .3), 0, 1))
        c = mix((.12, .105, .09), c, np.clip(m * 1.3, 0, 1))
        c = c * (.82 + .3 * fine)[..., None] * (1 - .5 * crack * m)[..., None]
        return c, h, np.clip(.78 - .16 * m * big + .1 * fine, .4, 1), 9.0
    if name == "dirt":
        st = np.clip((noise(1.0, seed + 5) - .62) * 6, 0, 1)
        h = .4 * mid + .2 * big + .35 * st + .1 * fine
        return mix((.17, .13, .1), (.36, .31, .26), np.clip(.5 * mid + .5 * st, 0, 1)) * (.8 + .35 * fine)[..., None], h, .92 - .1 * st, 7.0
    if name == "wall_rock":
        r = 1 - np.abs(noise(1.75, seed + 6) - .5) * 2
        h = .55 * big + .3 * r + .2 * mid
        return mix((.17, .18, .18), (.44, .43, .4), np.clip(h * 1.1 - .1, 0, 1)) * (.8 + .35 * fine)[..., None], h, .85 - .12 * r, 12.0
    if name == "wood":
        g, gf = noise(1.4, seed + 7, ay=.06), noise(.8, seed + 8, ay=.04)
        p = (yy * 6) % 1; gapm = np.clip(np.minimum(p, 1 - p) * 26, 0, 1)
        h = gapm * (.6 + .3 * g) + .15 * gf
        v = (.5 + .7 * (g - .5) + .3 * (gf - .5)) * (.35 + .65 * gapm)
        return np.repeat(v[..., None], 3, 2), h, .72 + .15 * gf, 6.0
    if name == "metal":
        sc, dent, rust = noise(.6, seed + 7, ax=.05, ay=1.4), noise(1.6, seed + 8), np.clip((noise(1.5, seed + 9) - .74) * 4, 0, 1)
        v = mix((1, 1, 1), (.62, .42, .3), rust) * (.46 + .1 * sc + .06 * mid)[..., None]
        return v, .35 * dent + .08 * sc + .1 * rust * fine, np.clip(.3 + .14 * sc + .16 * mid + .35 * rust, .2, 1), 4.0
    if name == "leather":
        c1 = np.abs(noise(1.15, seed + 7) - .5) * 2
        return np.repeat((.32 + .3 * c1 + .22 * big)[..., None], 3, 2), np.clip(c1 * 2.2, 0, 1) * .5 + .3 * big, .56 + .2 * (1 - c1), 6.0
    if name == "cloth":
        w = .5 + .25 * (np.sin(xx * np.pi * 2 * 96) * np.sign(np.sin(yy * np.pi * 2 * 48)) + np.sin(yy * np.pi * 2 * 96) * np.sign(np.sin(xx * np.pi * 2 * 48)))
        return np.repeat((.34 + .14 * w + .25 * big + .1 * fine)[..., None], 3, 2), .3 * w + .5 * big, .93 + 0 * w, 4.0
    if name == "macro":      # very low frequency noise: grime, growth, puddles and drifts
        return np.repeat(big[..., None], 3, 2), big, big, 1.0
    pit = np.clip((noise(1.0, seed + 7) - .7) * 5, 0, 1)
    return np.repeat((.52 + .16 * mid - .28 * pit + .1 * (big - .5) - .25 * crack)[..., None], 3, 2), .4 * mid - .4 * pit - .3 * crack + .3 * big, .68 + .15 * pit, 5.0


def normal(h, strength):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    l = np.sqrt(gx * gx + gy * gy + 1)
    return np.stack([-gx / l, gy / l], -1) * .5 + .5


def read(d, key, gray=False):
    f = glob.glob(f"{d}/{key}.*")
    if not f: return None
    im = Image.open(f[0])
    if gray and im.mode.startswith("I"): return np.asarray(im.resize((S, S)), float) / 65535
    return np.asarray(im.convert("L" if gray else "RGB").resize((S, S), Image.LANCZOS), float) / 255


def main():
    A, N = [], []
    os.makedirs(f"{ROOT}/tools/heights", exist_ok=True)
    for i, n in enumerate(LAYERS):
        d = f"{SRC}/{n}"
        if SRC and os.path.isdir(d):
            c, h, ro, nor, ao = read(d, "diff"), read(d, "disp", True), read(d, "rough", True), read(d, "nor"), read(d, "ao", True)
            nor = nor[..., :2]
            if ao is not None: c = c * (.35 + .65 * ao)[..., None]
            kind = "scan"
            if n in GRADE:
                g = c.mean(-1, keepdims=True)
                c = (g + (c - g) * GRADE[n][1]) * (GRADE[n][0] / c.mean())
        else:
            c, h, ro, st = procedural(n, 100 + i * 57)
            nor = normal(h, st)
            cav = np.clip((h - blur(h, 14)) * 1.6, -.5, .35)
            c = c * (1 + cav)[..., None]
            kind = "procedural"
        if n in NEUTRAL:
            g = c.mean(-1, keepdims=True)
            keep = .55 if n == "metal" else .3       # keep some hue so rust and stains survive tinting
            c = g + (c - g) * keep - (c - g).mean((0, 1)) * keep
            c = c * (.5 / c.mean())
        lo, hi = np.percentile(h, [.5, 99.5])
        Image.fromarray((np.clip((h - lo) / (hi - lo), 0, 1) * 255).astype("uint8")).resize((256, 256), Image.LANCZOS).save(f"{ROOT}/tools/heights/{n}.png")
        A.append((np.clip(c, 0, 1) * 255).astype("uint8"))
        N.append((np.clip(np.dstack([nor, ro]), 0, 1) * 255).astype("uint8"))
        print(f"{n:12} {kind:10} mean {c.mean((0,1)).round(2)} rough {ro.mean():.2f}")
    Image.fromarray(np.concatenate(A)).save(f"{ROOT}/assets/surfaces/albedo.png")
    Image.fromarray(np.concatenate(N)).save(f"{ROOT}/assets/surfaces/normal_rough.png")


main()
