# Eternal Ember

Third person souls-like action RPG. Diablo meets Devil May Cry. A Thrive Forge game built in Godot 4.

Status: v0.1 combat slice with placeholder art. See [docs/DESIGN.md](docs/DESIGN.md) and [docs/BUILD_PLAN.md](docs/BUILD_PLAN.md).

## Run it
1. Install Godot 4.7 (standard build, not .NET)
2. Open this folder in Godot (Import > select `project.godot`)
3. Press Play (F5)

## Controls
| Action | Keyboard / Mouse | Gamepad | Touch |
|---|---|---|---|
| Move | WASD | Left stick | Left stick |
| Camera | Mouse (click to capture) | Right stick | Drag right side |
| Light attack | LMB or J | X / Square | L |
| Heavy attack | RMB or K | Y / Triangle | H |
| Dodge | Space | A / Cross | Roll |
| Block / Parry | Shift or L (hold) | LB / L1 | Guard |
| Skill | E | RB / R1 | Nova |
| Lock-on | F or MMB | R3 | Lock |
| Switch target | Q | D-pad right | |
| Bag / Pause | I, Tab, Esc | Back, Start | Bag button |

## Tests
```
godot --headless --path . -s res://tests/run_tests.gd -- --test
```
Runs unit tests, integration tests with real physics, and a bot that plays the arena.

## Layout
- `scripts/autoload` events bus, input map, game state and saves
- `scripts/data` items, rarity, sets, stats, progression, move list, mobs, style meter
- `scripts/actors` player, enemy, projectile, loot
- `scripts/world` arena and waves
- `scripts/ui` HUD, touch controls, inventory
- `tests` headless tests
