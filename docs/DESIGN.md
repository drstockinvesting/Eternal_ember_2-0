# Eternal Ember: Design Doc (v0.1)

Third person souls-like action RPG. Diablo loot and mob density, Devil May Cry combat speed and style ranking. Built in Godot 4. Mobile first, then Mac and PC.

## Pillars
- Fast, readable combat: short windups, cancels, combos, style rank
- Defense is skill: dodge i-frames, block, parry into riposte
- Lots of mobs: waves, elites, bosses
- Loot that matters: rarity tiers, affixes, sets, upgrades
- One codebase for touch, gamepad, keyboard and mouse

## Combat (player)
| Input | Result |
|---|---|
| L | Slash > Backslash > Thrust (3 hit chain) |
| H | Cleave > Ground Slam |
| L, H (or L, L, H) | Rising Slash (high poise damage) |
| L, L, L, H | Cyclone (360 spin) |
| L late in a dodge | Dash Strike |
| L or H after a parry | Riposte (guaranteed crit, huge poise damage) |
| Skill | Ember Nova (360 AoE, 6s cooldown) |
| Dodge | Roll with i-frames. Getting "hit" during i-frames = perfect dodge (slow-mo, style bonus) |
| Block (hold) | 80% damage reduction, drains stamina. Guard break at 0 stamina |
| Block pressed just before a hit | Parry: attacker staggered, riposte window opens |
| Lock-on | Camera and attacks track the target. Switch target button |

Other rules:
- Recovery frames can be cancelled into a dodge or the next combo hit
- Inputs are buffered for 0.35s
- Attacks auto-aim at the nearest enemy in front when not locked on
- Attacks can bat projectiles back at the caster; parrying a projectile reflects it
- Hitstop and camera shake on hits
- Stamina gates attacks, dodges and blocking

## Style meter
- Ranks D, C, B, A, S, SS, SSS
- Varied moves add points; repeating the same move gives 35%
- Parries, perfect dodges and reflected bolts add bonus points
- Getting hit cuts points by 60%; points decay faster at high rank
- Kill XP is multiplied by 1 + 0.15 per rank

## Enemies
| Mob | Role | Tell |
|---|---|---|
| Ashen Husk | Basic melee, comes in numbers | Red glow, leans back |
| Cinder Stalker | Fast lunger | Short red windup, then dash |
| Molten Brute | Slow heavy, big arc, high poise | Long windup. White glow = unblockable |
| Ember Acolyte | Ranged caster, keeps distance | Fires bolts that can be reflected |

- Poise: damage breaks poise and staggers; heavies break poise faster
- At most 3 melee mobs attack at once so crowds stay fair
- Elites (from wave 3): x3 HP, gold ring, affix (Blazing, Ironhide, Swift, Vampiric), guaranteed Rare+ drop
- Boss every 5th wave: Warden of Cinders, guaranteed Epic+ and a set item

## Loot
- Tiers: Common, Uncommon, Rare, Epic, Legendary, Set
- Slots: Weapon, Helm, Chest, Gloves, Boots, Ring, Amulet
- Base stats scale with item level; rarity multiplies them and adds 0 to 4 affixes
- Magic find shifts drop weights toward higher tiers
- Upgrades: spend Ember Shards for +1 to +10 (cap depends on rarity)
- Salvage items into Ember Shards
- Sets (2/3/4 piece bonuses):
  - Ashen Vanguard (tank)
  - Stormdancer (speed and crit)
  - Ember Lord's Regalia (damage and magic find)

## Progression
- XP curve: 100 x level^1.5 per level, cap 60
- 3 attribute points per level: Strength (damage), Dexterity (crit, stamina), Vitality (HP)
- Armor gives damage reduction with diminishing returns (cap 75%)

## Souls-like death
- Dying drops all unbanked Ember Shards as a remnant where you fell
- Touch the remnant to reclaim it. Die again first and it is gone
- Level and gear are kept; the wave run restarts at wave 1

## Platforms and input
- Renderer: Mobile (Vulkan / Metal), works on Mac and PC too
- Touch: left virtual stick, right side buttons (L, H, Roll, Guard, Nova, Lock), drag right side to turn camera
- Gamepad: X light, Y heavy, A dodge, LB block, RB skill, R3 lock-on, D-pad right switch target, Back bag, Start menu
- Keyboard and mouse: WASD, mouse look, LMB light, RMB heavy, Space dodge, Shift block, F lock-on, Q switch target, E skill, I or Tab bag
- Save file in user://, saved on wave clear, death and closing the bag

## Out of scope for v0.1
- Real art, animation, audio
- Story, levels beyond the test arena, hub town
- Multiple weapon movesets, skill tree
- Online features
