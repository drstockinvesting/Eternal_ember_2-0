#!/usr/bin/env python3
"""Packs PBR materials into two texture arrays shared by the whole game (one shader, one bind, any material).

  assets/surfaces/albedo.png        N vertical slices, sRGB colour with a little AO baked in
  assets/surfaces/normal_rough.png  N vertical slices, normal.x, normal.y (OpenGL), roughness
  tools/heights/<layer>.png         relief used by bake_art.gd to displace walls and floors (not shipped)

Usage: make_surfaces.py [folder]     folder holds <layer>/{diff,nor,rough,ao,disp}.* scans (see fetch_surfaces.py).
       make_surfaces.py keep <layer>...   redraws only these layers and leaves the rest of the packed files as they are.
A layer without a folder is generated procedurally, so the build never depends on a download.
The shader has room for 16 layers, and all are taken.
"""
import glob, os, sys
import numpy as np
from PIL import Image

S = 1024
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
KEEP = sys.argv[1:2] == ["keep"]
REDO = sys.argv[2:]
SRC = sys.argv[1] if len(sys.argv) > 1 and not KEEP else ""
LAYERS = "wall_ashlar wall_brick floor_flag dirt wood metal leather cloth bone wall_rock macro ossuary books bark marble glass".split()
NEUTRAL = {"wood", "metal", "leather", "cloth", "bone", "macro", "marble"}      # multiplied by a per-vertex colour, so stored at mean 0.5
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
    if name == "ossuary": return ossuary(seed, big, mid, fine)
    if name == "books": return books(seed, big, mid, fine)
    if name == "bark":
        w = (xx * 9 + (noise(2.0, seed + 5, ay=1.8) - .5) * 2.6) % 1                 # deep furrows that wander up the trunk
        r = np.abs(noise(1.35, seed + 6, ax=.3, ay=2.4) - .5) * 2
        fur = np.clip(np.minimum(w, 1 - w) * 3.2, 0, 1) ** .7
        h = np.clip(.5 * fur + .55 * r ** .7 + .12 * (noise(.9, seed + 8, ax=.5, ay=2.) - .5), 0, 1)
        c = mix((.075, .06, .045), (.42, .33, .235), np.clip(h * 1.15 - .12 + .25 * (big - .5), 0, 1))
        c = mix(c, (.2, .25, .1), np.clip((noise(1.6, seed + 9) - .62) * 3, 0, .7) * (h < .75))
        return c * (.8 + .35 * fine)[..., None], h, .93 - .12 * h, 10.0
    if name == "marble":
        v1 = np.clip(1 - np.abs(noise(1.75, seed + 5) - .5) * 16, 0, 1) ** 1.6
        v2 = np.clip(1 - np.abs(noise(1.55, seed + 6, ax=1.3, ay=.8) - .5) * 26, 0, 1) ** 1.4 * (big > .45)
        c = mix((.86, .85, .84), (.62, .62, .65), np.clip(.9 * noise(1.9, seed + 7) - .1, 0, 1))
        c = mix(c, (.3, .29, .31), .75 * v1)
        c = mix(c, (.62, .44, .2), .6 * v2)
        g = np.minimum(np.minimum(xx * 4 % 1, 1 - xx * 4 % 1), np.minimum(yy * 4 % 1, 1 - yy * 4 % 1))     # slabs of one metre
        j = np.clip((g - .008) / .012, 0, 1)
        return c * (.45 + .55 * j)[..., None] * (.96 + .06 * fine)[..., None], .3 * j + .03 * big, .2 + .5 * (1 - j) + .14 * mid + .1 * v1, 3.0
    if name == "glass": return glass(seed, big, mid, fine)
    pit = np.clip((noise(1.0, seed + 7) - .7) * 5, 0, 1)
    return np.repeat((.52 + .16 * mid - .28 * pit + .1 * (big - .5) - .25 * crack)[..., None], 3, 2), .4 * mid - .4 * pit - .3 * crack + .3 * big, .68 + .15 * pit, 5.0


def ossuary(seed, big, mid, fine):
    """Six courses of skulls, each over three rows of thigh-bone ends, packed in dark mortar."""
    r = np.random.default_rng(seed)
    h, val, dark = np.zeros((S, S)), np.zeros((S, S)), np.zeros((S, S))
    wx, wy = xx * 4 + (noise(1.6, seed + 1) - .5) * .05, yy * 4 + (noise(1.6, seed + 2) - .5) * .05          # metres

    def put(cx, cy, rx, ry, top, v, skull):
        x0, x1, y0, y1 = [int(q * S / 4) for q in (cx - rx * 1.3, cx + rx * 1.3, cy - ry * 1.3, cy + ry * 1.3)]
        ix, iy = np.arange(x0, x1) % S, np.arange(y0, y1) % S
        X = (wx[np.ix_(iy, ix)] - cx + 2) % 4 - 2
        Y = (wy[np.ix_(iy, ix)] - cy + 2) % 4 - 2
        X, Y = X / rx, Y / ry
        if skull: X = X * np.where(Y > .35, 1 + (Y - .35) * .75, 1)                      # cheeks narrow toward the jaw
        d2 = X * X + Y * Y
        z = np.sqrt(np.clip(1 - d2, 0, 1)) * top
        dk = np.zeros_like(z)
        if skull:
            for ex in (-.38, .38): dk = np.maximum(dk, np.clip(1.6 - 1.6 * (((X - ex) / .27) ** 2 + ((Y - .12) / .25) ** 2), 0, 1))
            dk = np.maximum(dk, np.clip(1.5 - 1.5 * ((X / .13) ** 2 + ((Y - .47) / .17) ** 2), 0, 1))
            teeth = (np.abs(Y - .78) < .13) & (np.abs(X) < .42)
            dk = np.maximum(dk, teeth * (.45 * (np.abs((X * 7) % 1 - .5) > .36) + .5 * (np.abs(Y - .78) < .025)))
        else: dk = np.clip(.5 - np.abs(np.abs(X) - .05) * 5, 0, 1) * (Y > -.5) * .5       # the notch between the two knuckles
        z = z * (1 - .55 * dk)
        m = z > h[np.ix_(iy, ix)]
        for a, b in ((h, z), (val, np.full_like(z, v)), (dark, dk)):
            t = a[np.ix_(iy, ix)]
            t[m] = b[m]
            a[np.ix_(iy, ix)] = t

    for c in range(6):
        y = c * 4 / 6
        for k in range(3):
            n = 33 + int(r.integers(-2, 3))
            for i in range(n):
                put(4 * (i + .5 * (k % 2)) / n + r.uniform(-.012, .012), y + .37 + k * .105 + r.uniform(-.012, .012), 2.12 / n * r.uniform(.9, 1.1), .058 * r.uniform(.88, 1.12), .62 * r.uniform(.8, 1.1), r.random(), False)
        for i in range(14):
            put(4 * (i + .5 * (c % 2)) / 14 + r.uniform(-.02, .02), y + .165 + r.uniform(-.015, .015), .138 * r.uniform(.94, 1.05), .172 * r.uniform(.94, 1.05), r.uniform(.88, 1.02), r.random(), True)
    solid = np.clip(h * 3.5, 0, 1)
    c = mix((.40, .33, .25), (.66, .61, .52), np.clip(.5 * val + .5 * h + .4 * (big - .5), 0, 1))
    c = mix(c, (.07, .055, .045), dark * .92)
    c = mix((.055, .05, .05), c, solid)
    return c * (.86 + .22 * fine)[..., None] * (.55 + .5 * h)[..., None], h, .74 + .12 * fine, 9.0


def books(seed, big, mid, fine):
    """Six shelves of old books, 4 m wide and high. The boards lie at multiples of 2/3 m, where bake_looks.gd puts the real ones."""
    r = np.random.default_rng(seed)
    c, h, ro = np.zeros((S, S, 3)), np.zeros((S, S)), np.full((S, S), .85)
    c[:] = (.03, .024, .02)
    dyes = np.array([(.30, .09, .07), (.10, .17, .12), (.09, .12, .22), (.33, .21, .11), (.17, .10, .07), (.38, .32, .22), (.21, .07, .14), (.12, .12, .13)])
    for s in range(6):
        top, bot = round(s * S / 6), round((s + 1) * S / 6)
        x = 0
        while x < S:
            if r.random() < .05:                                  # a gap where one was taken
                x += int(r.integers(14, 40))
                continue
            series, dye = int(r.integers(1, 5)), dyes[r.integers(len(dyes))] * r.uniform(.75, 1.25)
            w0, tall = int(r.integers(15, 34)), r.uniform(.58, .9)
            bands = np.sort(r.uniform(.08, .92, int(r.integers(1, 4))))
            for _ in range(series):
                w = min(w0, S - x)
                if w < 8: x = S; break
                y0 = int(bot - 12 - (bot - top - 12) * tall * r.uniform(.98, 1.0))
                u = (np.arange(w) + .5) / w
                rnd = np.sqrt(np.clip(1 - (u * 2 - 1) ** 2, 0, 1))
                v = np.linspace(0, 1, bot - 12 - y0)[:, None]
                body = dye[None, None] * (.45 + .7 * rnd)[None, :, None] * np.ones((len(v), 1, 1)) * r.uniform(.85, 1.15)
                hh = .35 + .35 * rnd[None, :] * np.ones((len(v), 1)) + r.uniform(-.05, .08)
                gold = np.zeros((len(v), 1))
                for b in bands: gold = np.maximum(gold, (np.abs(v - b) < .011) * 1.)
                for b in (.3, .7): hh += .1 * (np.abs(v - b) < .02)
                body = body * (1 - .75 * gold[..., None]) + np.array((.5, .36, .15)) * .75 * gold[..., None] * (.5 + .6 * rnd)[None, :, None]
                c[y0:bot - 12, x:x + w] = body
                h[y0:bot - 12, x:x + w] = hh
                ro[y0:bot - 12, x:x + w] = .62 - .2 * gold
                x += w + 1
        c[bot - 12:bot] = np.array((.2, .125, .075)) * (.8 + .5 * noise(1.2, seed + 9, ay=1, ax=.05)[bot - 12:bot, :, None])
        h[bot - 12:bot] = .95
        shade = np.clip((np.arange(top, bot) - top) / 60., .25, 1)                    # dark under the board above
        c[top:bot - 12] *= shade[:bot - 12 - top, None, None]
    return c * (.75 + .3 * fine + .25 * big)[..., None], h, np.clip(ro + .2 * (big - .3), .3, 1), 6.0


def glass(seed, big, mid, fine):
    """Black glass in broken facets. Embers show in the cracks: the shader lights whatever is redder than it is blue."""
    r = np.random.default_rng(seed)
    n = 54
    pts = r.random((n, 2))
    X, Y = xx + (noise(1.9, seed + 1) - .5) * .03, yy + (noise(1.9, seed + 2) - .5) * .03
    D = []
    for a, b in pts:
        dx, dy = np.abs(X - a), np.abs(Y - b)
        D.append(np.hypot(np.minimum(dx, 1 - dx), np.minimum(dy, 1 - dy)))
    D = np.array(D)
    ids = D.argmin(0)
    edge = np.full((S, S), 9.)
    for i, (a, b) in enumerate(pts):                                    # true distance to the nearest border between two facets
        gap = np.abs(pts - (a, b))
        gap = np.maximum(np.hypot(*np.minimum(gap, 1 - gap).T), 1e-6)
        m = ids == i
        for k in range(n):
            if k != i: edge[m] = np.minimum(edge[m], (D[k][m] ** 2 - D[i][m] ** 2) / (2 * gap[k]))
    tilt = r.uniform(-1, 1, (n, 2))
    dx = (X - pts[ids, 0] + .5) % 1 - .5
    dy = (Y - pts[ids, 1] + .5) % 1 - .5
    h = .5 + 1.5 * (dx * tilt[ids, 0] + dy * tilt[ids, 1]) + .5 * np.clip(edge * 14, 0, 1) - .3
    live = np.clip((noise(1.7, seed + 3) - .42) * 4, 0, 1)
    heat = np.clip(1.3 - edge / (.0016 + .0042 * live), 0, 1) * live
    c = mix((.075, .072, .09), (.175, .168, .19), np.clip(.55 * r.random(n)[ids] + .4 * big + .2 * (mid - .5), 0, 1))
    c = c * (.55 + .45 * np.clip(edge * 40, 0, 1))[..., None]
    c = mix(c, (1., .36, .07), heat)
    return c, np.clip(h, 0, 1.2) - .35 * heat, np.clip(.16 + .22 * mid * big + .5 * heat, .08, 1), 5.0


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
    old = [np.asarray(Image.open(f"{ROOT}/assets/surfaces/{f}.png")) for f in ("albedo", "normal_rough")] if KEEP else []
    for i, n in enumerate(LAYERS):
        if KEEP and n not in REDO:
            A.append(old[0][i * S:i * S + S])
            N.append(old[1][i * S:i * S + S])
            continue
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
