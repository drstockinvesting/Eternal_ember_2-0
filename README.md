# Eternal Ember

A third-person action RPG built in **Godot 4.7**. Diablo's loot, Devil May Cry's combat, Souls' stakes.
Android first; the same project exports to iOS, macOS, Windows, Linux and web.

**Status: 0.1, a playable vertical slice.** The systems are complete end to end. Content (floors, bosses, art variety) is what grows next.

## The opening

A new hero starts with the story, about 3 to 6 minutes, played almost entirely by hand:

1. **The village.** A boy, Edric, hears that a girl, Maren, has not come back from picking mushrooms on the mountain, and goes to look.
2. **The mountain path.** Small animals along the way to practise on, and Maren's spilled basket in a shaft of sun just before the cave.
3. **The cave.** Seven wolves stand round her, facing her; each turns on him only when he strikes it. An ember glows in the rock behind them. Every wolf slain widens its light a step, with a sound, up to half; the other half comes as the great wolf loses health. His blows grow with it from 2 to 23. The great wolf knocks him down, he gets up and kills it, and the ember breaks free and follows him.
4. **The kingdom rises.** Three pictures in under 10 seconds, a tap moves on.
5. **The hunt.** Rowan, the hero of the game, weeks away from home and in his hunting gear (which he wears until he puts on what he finds in the tower), sees the room at the top of the tower blown open from across the valley. Nothing shows who caused it.
6. **The prince.** Only now does anyone say king, queen or prince, always with the names, so that the player finds out who Edric and Maren became. A day's journey later the castle comes into view and the camera climbs the whole height of its tower (the castle is about 145 m high to its tallest spires, the tower 251 m to the floor of the room at its top and about 350 m with its roof; both are drawn in `tools/bake_story.gd`). He finds the fortress overrun and fights up the street. The last defenders are digging toward the royal quarters, where Queen Maren was resting, and saw King Edric race up the tower. He enters the castle to find his father, and arrives at the Hearth.

Nobody can die in it. Nothing on the screen explains what to do: a small light marks where the story leads, and the controls are under "How to fight" in the menus. The chapter reached is saved; the pause menu can skip it. Saves from before the story go straight to the Hearth.
Settings has "Replay the intro" once the opening is over (at the title or the Hearth, not on a floor). A fresh hero plays it while the real one is set aside, so the save is not touched; it ends at the Hearth, or leave it from the pause menu.
The ember hangs in a room like a lighthouse's lantern (`tower_lantern`). After the blast the same room stands broken (`tower_broken`), and the last battle on floor 100 is fought in it (`scripts/world/tower_top.gd`).
Words, names and animals are in `scripts/data/story.gd`; what happens when is in `scripts/story/opening.gd`; the places are beside it (`outdoors.gd` is the open-air world the others build on, `folk.gd` the villagers).

## The loop

Rest at the Hearth, climb the tower, fight through sealed rooms, clear the guardians or boss, take the stairs up or bank your Embers at home.
Die and your Embers stay where you fell. Die again before reclaiming them and they are gone.

- **Combat:** 3 weapon classes with their own combo trees, heavy branches, launchers, air juggles, plunges, stingers, mid-combo weapon swaps, jump and dodge cancels.
- **Defence:** dodge (last-moment = *Ember Time* slow motion), guard (last-moment = *Perfect Guard* and riposte). Red flashes cannot be guarded.
- **Style rank D to SSS:** rewards variety; higher ranks raise Embers and loot quality.
- **Enemies:** 5 mob types, 5 elite modifiers. Attack tokens keep crowds fair.
- **Bosses:** 10, three in every ten floors. The Butcher, Veyra and Malgrave hold floors 3, 6 and 10; from floor 30 to 80 each region ends with its own, who guards the stairs to the next refuge: Eirwen, the Winter Abbess (hides in ice pillars, breathes frost), Captain Orrin, the Drowned (drags you in with his anchor, sends waves to jump), the Archivist (puts out the lights and walks among copies), the Twin Shades (two at once), Old Mother Thorn (roots in lines, blooms that heal her), King Aurelian, the Gilded (a duel; perfect guards break his stance). The other boss floors are rematches, and Malgrave comes back on floor 90. From floor 49 each has a third phase with an attack more. The Shatterer waits on floor 100, in the broken room at the top of the great tower under the open sky, with some of everyone's tricks; a short ending follows the first time he falls.
- **Loot:** Common 70%, Magic 15%, Rare 10%, Epic 4%, Legendary 1%, and Set pieces apart from these. A rarer tier is also stronger: on the same floor the worst of a tier beats the best of the one below. Legendaries exist from floor 10. Bosses never drop Common gear (Magic 50%, Rare 33%, Epic 13%, Legendary 3%). Magic find and style rank raise the odds. The hero starts in Hunting Gear: damage on the weapons, armor on the leathers, nothing else. 9 legendary powers. Chest armor changes your character's body.
- **Sets:** 8 of them (two per armor type) with 2, 4 and 5-piece bonuses, in five slots: helm, chest, gloves, boots, amulet. Two are built around room hazards. They drop from floor 20, about 3 pieces a floor, and lean toward the set you wear most: a full set takes about 4 floors, one you have picked out about 6.
- **Progression:** 5 attributes, 6 active and 8 passive skills (a point at the Hearth teaches one; using it earns the experience that ranks it up, and passives learn from every kill), forge tempering to +10, property reforging, salvage.
- **Floors:** endless, procedurally generated. Floors 1 to 4 are small (6 to 8 rooms); from floor 5 they have 16 to 20. Difficulty is tuned down to floor 100. Mobs deal half damage on floors 1 to 10 (`GENTLE` in `foes.gd`); bosses do not.
- **Regions:** a new look every 10 floors, each with its own walls, props, light and a landmark in its big rooms: Hollow Crypt, Cinder Halls, Frozen Ossuary, Drowned Vault, Starless Library, Pale Abyss, Rootworks, Gilded Court, Storm Stair (no roof: rain, wind and lightning), Shattered Heart. The upper half of each is in ruins: darker, more broken, the light changed. Past floor 100 the ruined regions and their bosses go round again. Every floor of the Cinder Halls, the Ossuary and the Storm Stair has the hazard the place is known for (`HOME` in `hazards.gd`).
- **Refuges:** floors 11, 21 ... 91 are places of rest without a fight, each unlike the others and tied to the ten floors above it: the Quenching Room, the Warm Room, the Lantern Dock, the Last Candle, the Empty Chapel, the Queen's Garden, the Servants' Passage, the Broken Balcony, the Ember Keeper's Room. One can rest and level up there, falling further up one wakes in the last one, and the Burning Gate leads to any of them. Who is there tells what they saw of King Edric. New skills and the forge are only at the Hearth.
- **Room hazards:** from floor 11, 2 rooms a floor, rising to 6 by floor 80. Fire, poison, lightning and shadow first; frost and blood from 30; grave hands and rising water from 50. A switch in another room, a named Keeper or three braziers inside ends each one. From floor 40 one switch or Keeper can hold several rooms; from 61 a room can have two effects.

## Controls

| | Touch | Keyboard / mouse | Gamepad |
|---|---|---|---|
| Move / look | left stick / drag right side | WASD / mouse | sticks |
| Light, Heavy | sword buttons | LMB or J, RMB or K | X, Y |
| Dodge, Jump | arrows | Shift, Space | B, A |
| Guard | shield | Ctrl or L | LB |
| Swap, Lock-on | side buttons | Q, Tab | RB, R3 |
| Skills | blue buttons | 1, 2 | LT, RT |
| Ember, Flask | flame, bottle | R, F | L3, D-pad up |
| Interact, Bag, Pause | tap prompt, bag, pause | E, I, Esc | D-pad down, Back, Start |

Heavy: tap = heavy, **hold** = launcher, toward a distant foe = stinger, in the air = plunge.

## Running and testing

Open the folder in Godot 4.7.2 and press Play, or:

```bash
godot --headless --import                                                   # first run only
godot --headless res://tests/unit.tscn                                      # logic tests
XDG_DATA_HOME=/tmp/ember godot --headless --fixed-fps 60 res://tests/mechanics.tscn   # combat, death and save checks
godot --headless --fixed-fps 60 res://tests/sim.tscn -- 1 6 0.7             # bot plays: seed, floors, skill
godot --headless --fixed-fps 60 res://tests/sim.tscn -- 1 70 0.8 70 1       # the same, starting at floor 70 with fitting gear, one try
godot --headless res://tests/curve.tscn -- 1                                # quick difficulty table for floors 1 to 100: seed
godot res://tests/play.tscn -- 40                                           # play floor 40 yourself with fitting gear; your save is not touched
godot res://tests/play.tscn -- 60 water                                     # the same, with rising water in every hazard room
godot res://tests/play.tscn -- 60 frost grave                               # the same, wearing a full set: vanguard storm cinder warlord grave glass sky dusk
godot res://tests/play.tscn -- 40 sky 4                                     # only 4 pieces of it
godot res://tests/play.tscn -- ossuary                                      # the first floor of a look: crypt cinder ossuary vault library abyss roots court storm heart
godot res://tests/play.tscn -- ossuary ruined                               # the same place in its upper half
godot res://tests/play.tscn -- garden                                       # a refuge: quench warm dock candle chapel garden servants balcony keeper
godot res://tests/play.tscn -- king                                         # straight to a boss: butcher knight witch abbess drowned archivist shades thorn king shatterer
godot res://tests/play.tscn -- king ruined                                  # the same boss on the second visit
godot res://tests/play.tscn -- story cave                                   # the opening from a chapter on: village mountain cave hunt prince
godot --headless --fixed-fps 60 res://tests/opening.tscn                    # a bot plays the opening from the title to the Hearth
godot --fixed-fps 60 res://tests/opening.tscn -- shots /tmp/shots prince    # the same with pictures, from a chapter on (TOUCH=1, Q=0, IDLE=1, EMPTY=1, REPLAY=1)
godot --headless --fixed-fps 60 res://tests/bosses.tscn                     # bosses: which floor has whom, every trick, the ending
godot --headless --fixed-fps 60 res://tests/bosses.tscn -- fight 1 0.8 18 24    # the bot fights only the bosses of floors 18 and 24: seed, skill
godot res://tests/bosses.tscn -- look /tmp/shots king                       # pictures of a boss and each attack (RUIN=1 second visit)
godot --headless --fixed-fps 60 res://tests/regions.tscn                    # builds floors of every look; landmarks and clear paths
godot --headless res://tests/refuges.tscn                                   # the nine refuges: ways through, meetings, waking there, the gate
godot res://tests/refuges.tscn -- /tmp/shots 21 61                          # pictures of those refuges (Q=0)
godot res://tests/looks.tscn -- /tmp/shots 13 62                            # pictures of those floors (ROOM=boss, HAZARD=fire, DANGER=1, CLOSE=1, FLASH=1, Q=0)
godot --headless --fixed-fps 60 res://tests/hazards.tscn                    # room hazards: every effect, every way to end one
godot --headless --fixed-fps 60 res://tests/sets.tscn                       # set bonuses that act in play
godot res://tests/shots.tscn -- /tmp/shots combat boss                      # screenshots
godot res://tests/menus.tscn -- /tmp/shots                                  # in-game menu checks and pictures (TOUCH=1, UI=1.3)
```

The simulation is the balance tool. It prints clear times, damage taken and deaths per floor. Re-run it after changing numbers.

Set bonuses and their drop odds (`SET_FROM`, `SET_SHARE`, `SET_LEAN`) are in `scripts/data/loot.gd`; what a bonus does in play is mostly in `scripts/actors/player.gd`.

## Exporting

Presets are in `export_presets.cfg`; install the matching export templates first.

- **Android:** `tools/setup_android_export.sh` then `godot --headless --export-debug Android build/EternalEmber.apk`. This is debug-signed for sideloading. The Play Store needs your own release key and an AAB (Gradle) build.
- **TestFlight (iOS and Mac App Store):** on a Mac with Xcode 26, run `tools/apple/setup_mac.sh` once. `tools/apple/release.sh ios check` (or `macos check`) builds without an account; `APPLE_TEAM_ID=... tools/apple/release.sh ios upload` signs and uploads. The TestFlight workflow does the same on GitHub's Macs.
- **Web:** `tools/build_web.sh` writes a ready-to-host site to `build/web-site`, with the game split into parts under 32 MB. The start page is `web/index.html`; it also pauses the game when the browser takes the mouse back on Esc. To try it locally, run `python3 -m http.server -d build/web-site`. In a browser, guard with L: Ctrl+W closes the tab.
- **macOS / Windows / Linux:** `godot --headless --export-release <name> <path>`. Desktop builds are not notarized or signed for distribution.

## Layout

| Path | What |
|---|---|
| `scripts/data/` | **Tune here:** `moves.gd` combos, `foes.gd` enemies, `bosses.gd` bosses, their attacks and floors (the tricks themselves are in `scripts/actors/boss.gd`), `looks.gd` how each region looks, `refuges.gd` who is in each refuge and what is said (how it is built is in `scripts/world/refuge.gd`), `loot.gd` items, `skills.gd`, `hazards.gd` which rooms get which hazard (their damage and timing are in `scripts/world/room_hazard.gd`) |
| `scripts/actors/` | Player, enemies, shared character model, projectiles |
| `scripts/world/` | Floor generator, encounters, hub, camera, effects |
| `scripts/ui/` | HUD with touch controls, menus |
| `scripts/autoload/` | Game state and saves, input, audio |
| `web/` | Start page and loader for the browser version |
| `tools/` | Art pipeline (below), audio synthesis, icon, strike-frame measurement |

## Credits

Characters, weapons and dungeon pieces by [Kay Lousberg (KayKit)](https://www.kaylousberg.com), CC0, re-materialised and re-proportioned by `tools/bake_art.gd`. Stone, brick, wood, leather, cloth and ground scans from [Poly Haven](https://polyhaven.com), CC0 (list in `tools/fetch_surfaces.py`). Fonts: Cinzel and Alegreya Sans, SIL OFL 1.1 (licences in `assets/fonts`). Wolves, the rat and footsteps were made with Stable Audio 3 Small SFX on a local machine (`tools/gen_sounds.py`, cut by `tools/cut_sounds.py`); all other audio is synthesised by `tools/synth_audio.py`, `tools/synth_story.py` and `tools/synth_places.py`.

## Changing the look

```
python3 tools/fetch_surfaces.py /tmp/scans         # CC0 photo scans; swap any material in PICKS
python3 tools/make_surfaces.py /tmp/scans          # pack + colour grade -> assets/surfaces (texture arrays)
godot --headless --import
godot --headless --path . -s tools/bake_art.gd     # KayKit models + masonry -> assets/baked
python3 tools/make_surfaces.py keep marble glass   # redraw only these surfaces; the drawn ones need no scans
godot --headless --path . -s tools/bake_art.gd -- looks   # only the walls, props and landmarks of the regions, and what the bosses carry
godot --headless --path . -s tools/bake_art.gd -- bosses  # only what the bosses carry, wear and raise from the floor (tools/bake_bosses.gd)
godot --headless --path . -s tools/bake_art.gd -- story   # only the village, the mountain, the fortress and the animals (tools/bake_story.gd)
godot --headless --path . -s tools/bake_art.gd -- refuges # only the Storm Stair and what stands in the refuges (tools/bake_refuges.gd)
uv run --with numpy tools/synth_places.py          # what is heard in the refuges, wind and thunder -> assets/audio
python3 tools/synth_story.py                       # the sound of the ember brightening -> assets/audio
uv run --with numpy --with scipy tools/cut_sounds.py /tmp/takes    # wolves and footsteps from the takes of tools/gen_sounds.py -> assets/audio
```

Inventory pictures are renders in `assets/gear`. After changing gear models or adding an item kind (`Loot.art_id` names them), refresh them; this one needs a window:

```bash
godot --path . --rendering-method forward_plus -s tools/make_gear_art.gd    # add "-- ring_band" for just one
godot --headless --import
```

The in-game menus are cut from the title screen's stone. After changing `assets/title`, run `godot --headless --path . -s tools/make_menu_art.gd` to refresh `assets/menu`. Menu colours, buttons and sliders are in `scripts/ui/ui.gd`; the doorway is `scripts/ui/menu_frame.gd` and `shaders/menu_frame.gdshader`.

A footstep is chosen by the ground (`underfoot()` in `world.gd` and `outdoors.gd`): dirt, grass, stone or wood, 4 takes of each.

The game only loads `assets/baked` and `assets/surfaces`; the KayKit folders are bake inputs and are left out of builds.
Palette, lighting, walls, floor, props, breakables and landmark of each region, and what changes when it is in ruins, are in `scripts/data/looks.gd`. The pieces themselves (bookshelves, roots, marble, ice, landmarks) are built in `tools/bake_looks.gd`. Keep floors and light away from red: attack warnings are orange-red and must stand out.
