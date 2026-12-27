#!/usr/bin/env python3
"""Downloads the CC0 photo scans (polyhaven.com) that make_surfaces.py packs. Usage: fetch_surfaces.py <folder>"""
import json, os, sys, urllib.request
from concurrent.futures import ThreadPoolExecutor

PICKS = {"wall_ashlar": "rock_wall_08", "wall_brick": "castle_brick_02_red", "floor_flag": "monastery_stone_floor", "dirt": "brown_mud_rocks_01",
         "wood": "weathered_brown_planks", "leather": "brown_leather", "cloth": "hessian_230", "bone": "medieval_wall_01", "wall_rock": "broken_wall"}
MAPS = {"diff": ("Diffuse",), "nor": ("nor_gl",), "rough": ("Rough",), "ao": ("AO",), "disp": ("Displacement",)}


def get(url):
    return urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "game-asset-fetch/1.0"}), timeout=60).read()


def one(layer, asset):
    d = os.path.join(sys.argv[1], layer)
    os.makedirs(d, exist_ok=True)
    files = json.loads(get("https://api.polyhaven.com/files/" + asset))
    got = []
    for key, names in MAPS.items():
        for n in names:
            if n in files:
                f = files[n]["1k"]
                ext = "jpg" if "jpg" in f else "png"
                open(f"{d}/{key}.{ext}", "wb").write(get(f[ext]["url"]))
                got.append(key)
    return f"{layer:12} {asset:24} {' '.join(got)}"


with ThreadPoolExecutor(5) as p:
    for r in p.map(lambda kv: one(*kv), PICKS.items()): print(r)
