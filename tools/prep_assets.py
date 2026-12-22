#!/usr/bin/env python3
"""Prepares KayKit (CC0) source packs for mobile.

 * keeps ONE animation library per rig family (others share it at runtime)
 * drops IK/control-bone channels (already baked into deform bones)
 * externalises embedded textures so every mesh shares one texture

Usage: prep_assets.py <folder holding the three kaykit-* clones>
"""
import json, os, shutil, struct, sys

SRC = sys.argv[1]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")
ADV = SRC + "/kaykit-character-pack-adventures-1.0/addons/kaykit_character_pack_adventures"
SKE = SRC + "/kaykit-character-pack-skeletons-1.0/addons/kaykit_character_pack_skeletons"
DUN = SRC + "/kaykit-dungeon-remastered-1.0/addons/kaykit_dungeon_remastered/Assets/gltf"

DUNGEON = """floor_tile_large floor_tile_large_rocks floor_dirt_large floor_tile_big_grate floor_wood_large_dark
wall wall_cracked wall_broken wall_gated wall_arched wall_window_closed wall_shelves pillar pillar_decorated column torch_mounted
chest chest_gold barrel_large keg_decorated crates_stacked box_large box_stacked banner_red banner_patternA_red banner_blue
banner_green banner_patternC_white table_medium_decorated_A candle_triple coin_stack_small coin_stack_large sword_shield
sword_shield_gold trunk_medium_A shelf_small_candles rubble_half""".split()
IK = ("IK", "control-")
SKIP_ANIM = ("Sit_", "Lie_", "Crossbow", "T-Pose", "Unarmed_Pose", "1H_Ranged_Reload", "2H_Ranged_Reload")


def read_glb(path):
    b = open(path, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + n])
    return j, b[20 + n + 8:]


def write_glb(path, j, blob):
    js = json.dumps(j, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    blob += b"\0" * (-len(blob) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(js) + len(blob)))
        f.write(struct.pack("<I4s", len(js), b"JSON") + js)
        f.write(struct.pack("<I4s", len(blob), b"BIN\0") + blob)


def process(src, dst, tex_name, keep_anims):
    j, blob = read_glb(src)
    for im in j.get("images", []):
        if "bufferView" in im:
            v = j["bufferViews"][im["bufferView"]]
            t = os.path.join(os.path.dirname(dst), tex_name)
            if not os.path.exists(t):
                o = v.get("byteOffset", 0)
                open(t, "wb").write(blob[o:o + v["byteLength"]])
        im.clear()
        im["uri"] = tex_name
        im["name"] = tex_name[:-4]
    if keep_anims:
        names = [n.get("name", "") for n in j["nodes"]]
        anims = []
        for a in j.get("animations", []):
            if a["name"].startswith(SKIP_ANIM):
                continue
            ch = [c for c in a["channels"] if not any(k in names[c["target"]["node"]] for k in IK)]
            used = sorted({c["sampler"] for c in ch})
            for c in ch:
                c["sampler"] = used.index(c["sampler"])
            anims.append({"name": a["name"], "channels": ch, "samplers": [a["samplers"][i] for i in used]})
        j["animations"] = anims
    else:
        j.pop("animations", None)
    # Compact accessors + buffer views
    refs = []
    for m in j.get("meshes", []):
        for p in m["primitives"]:
            refs += [(p["attributes"], k) for k in p["attributes"]]
            if "indices" in p:
                refs.append((p, "indices"))
    refs += [(s, "inverseBindMatrices") for s in j.get("skins", []) if "inverseBindMatrices" in s]
    for a in j.get("animations", []):
        for s in a["samplers"]:
            refs += [(s, "input"), (s, "output")]
    amap, vmap, acc, views, out = {}, {}, [], [], bytearray()
    for d, k in refs:
        old = d[k]
        if old not in amap:
            a = dict(j["accessors"][old])
            vi = a["bufferView"]
            if vi not in vmap:
                v = dict(j["bufferViews"][vi])
                o = v.get("byteOffset", 0)
                out += b"\0" * (-len(out) % 4)
                v["byteOffset"] = len(out)
                out += blob[o:o + v["byteLength"]]
                vmap[vi] = len(views)
                views.append(v)
            a["bufferView"] = vmap[vi]
            amap[old] = len(acc)
            acc.append(a)
        d[k] = amap[old]
    j["accessors"], j["bufferViews"], j["buffers"] = acc, views, [{"byteLength": len(out)}]
    write_glb(dst, j, bytes(out))
    print(f"{os.path.basename(dst):34} {os.path.getsize(src)//1024:6} -> {os.path.getsize(dst)//1024} KiB")


for f in ("characters", "weapons", "dungeon"):
    os.makedirs(f"{OUT}/{f}", exist_ok=True)
for name, tex, keep in [("Knight", "knight", 1), ("Barbarian", "barbarian", 0), ("Mage", "mage", 0), ("Rogue_Hooded", "rogue", 0)]:
    process(f"{ADV}/Characters/gltf/{name}.glb", f"{OUT}/characters/{name}.glb", tex + "_texture.png", keep)
for name, keep in [("Minion", 1), ("Warrior", 0), ("Rogue", 0), ("Mage", 0)]:
    process(f"{SKE}/Characters/gltf/Skeleton_{name}.glb", f"{OUT}/characters/Skeleton_{name}.glb", "skeleton_texture.png", keep)
for base, names in [(ADV, ["sword_1handed", "sword_2handed", "sword_2handed_color", "axe_1handed", "axe_2handed", "dagger", "staff",
                           "shield_square_color", "arrow"]),
                    (SKE, ["Skeleton_Axe", "Skeleton_Blade", "Skeleton_Crossbow", "Skeleton_Staff", "Skeleton_Shield_Large_A"])]:
    for n in names:
        for ext in (".gltf", ".bin"):
            shutil.copy(f"{base}/Assets/gltf/{n}{ext}", f"{OUT}/weapons/")
        for im in json.load(open(f"{OUT}/weapons/{n}.gltf"))["images"]:
            shutil.copy(f"{base}/Assets/gltf/{im['uri']}", f"{OUT}/weapons/")
for n in DUNGEON:
    p = f"{DUN}/{n}.gltf.glb"
    process(p if os.path.exists(p) else f"{DUN}/{n}.glb", f"{OUT}/dungeon/{n}.glb", "dungeon_texture.png", 0)
