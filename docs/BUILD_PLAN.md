# Build Plan

## Milestone 0.1: Combat slice (this PR)
- [x] Godot 4 project, mobile renderer, autoloads, input map in code
- [x] Player: 10 moves, combo tree, dodge, block, parry, riposte, lock-on, skill
- [x] Camera: orbit, spring arm, lock-on framing, shake
- [x] 4 mob types, elites, boss wave, poise and stagger, attack token limit
- [x] Test arena with endless waves
- [x] Loot: 6 rarity tiers, affixes, 3 sets, magic find, pickups
- [x] Inventory: equip, compare, upgrade, salvage, set status
- [x] XP, levels, attribute points, derived stats
- [x] Style meter, hitstop, damage numbers
- [x] Souls-like remnant on death, save and load
- [x] Touch, gamepad, keyboard and mouse controls
- [x] Headless tests (unit, integration, bot playthrough) and CI

## Milestone 0.2: Feel pass (needs hands-on playtesting)
- [ ] Tune timings, lunge, hitstop, camera after playing on a phone
- [ ] Touch layout and sizes on real devices
- [ ] Character model and animations (Mixamo or Meshy rig), replace procedural swings
- [ ] Hit sparks, trails, death VFX, audio
- [ ] Pause menu separate from the bag

## Milestone 0.3: Content
- [ ] Second weapon type with its own moveset (twin blades or greataxe)
- [ ] Skill tree with 3 to 4 active skills
- [ ] 3 more mob types and 2 real bosses with phases
- [ ] First dungeon level with rooms, doors and checkpoint bonfires
- [ ] Legendary items with unique effects

## Milestone 0.4: Mobile release prep
- [ ] Android export (keystore, AAB), iOS export (Xcode, signing)
- [ ] Performance budget on a mid-range phone (target 60 fps)
- [ ] Settings: sensitivity, button size and layout, graphics quality
- [ ] TestFlight and Play internal testing

## Milestone 0.5: Mac and PC
- [ ] macOS and Windows exports
- [ ] Mouse and keyboard rebinding, higher graphics tier
- [ ] Steam or itch.io build pipeline

## How to run
- Editor: open the folder in Godot 4.7, press Play
- Tests: `godot --headless --path . -s res://tests/run_tests.gd -- --test`
