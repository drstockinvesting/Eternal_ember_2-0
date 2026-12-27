#!/usr/bin/env python3
"""Renders the app icon (flame + blade) and the Android adaptive layers."""
import os, numpy as np
from PIL import Image
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
N = 1728
y, x = np.mgrid[0:N, 0:N] / N * 2 - 1
def flame(w, h, oy):
    v = (oy - y) / h; v = np.clip(v, 0, 1)
    c = .10 * np.sin(v * 5.5) * v
    return np.clip((w * np.sqrt(np.clip(v * 3.2, 0, 1)) * (1 - v) ** .85 - np.abs(x - c)) * 28, 0, 1) * (y < oy)
bg = np.zeros((N, N, 3)); r = np.sqrt(x * x + (y - .1) ** 2)
bg[:] = np.array([.035, .025, .05]); bg += np.clip(1 - r / 1.15, 0, 1)[..., None] ** 2 * np.array([.42, .10, .03])
fg = np.zeros((N, N, 4))
def over(mask, col):
    fg[..., :3] = fg[..., :3] * (1 - mask[..., None]) + np.array(col) * mask[..., None]; fg[..., 3] = fg[..., 3] + mask * (1 - fg[..., 3])
over(flame(.50, 1.18, .50), (.80, .16, .04)); over(flame(.36, .90, .48), (1, .46, .08)); over(flame(.21, .60, .46), (1, .83, .36))
blade = np.clip((np.minimum(.055, (y + .42) * .5) - np.abs(x)) * 60, 0, 1) * (y < .34) * (y > -.42); over(blade, (.10, .08, .13))
over(np.clip((.20 - np.abs(x)) * 60, 0, 1) * (np.abs(y - .36) < .035), (.10, .08, .13)); over((np.abs(x) < .035) * (y > .36) * (y < .58) * 1.0, (.10, .08, .13))
full = bg * (1 - fg[..., 3:]) + fg[..., :3] * fg[..., 3:]
im = lambda a: Image.fromarray((np.clip(a, 0, 1) * 255).astype("uint8"))
im(full).resize((512, 512), 3).save(f"{OUT}/icon.png"); im(bg).resize((432, 432), 3).save(f"{OUT}/assets/icon_bg.png")
im(fg).resize((432, 432), 3).save(f"{OUT}/assets/icon_fg.png"); im(full).resize((192, 192), 3).save(f"{OUT}/assets/icon_192.png")
im(full).resize((1024, 1024), 3).save(f"{OUT}/assets/icon_1024.png")  # App Store: opaque, square
