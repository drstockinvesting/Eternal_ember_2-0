extends Node
## Global signal bus. Systems talk through these signals instead of
## holding references to each other.

signal enemy_killed(enemy: Node3D, xp: int)
signal player_damaged(amount: float)
signal player_died
signal player_respawned
signal loot_picked(item: Item)
signal shards_picked(amount: int)
signal message(text: String, color: Color)
signal wave_started(wave: int)
signal wave_cleared(wave: int)
signal parry_success
signal perfect_dodge
signal level_up(level: int)
signal touch_look(delta: Vector2)
signal inventory_toggled(open: bool)
signal hit_landed(target: Node3D, amount: float, crit: bool)
signal camera_shake(strength: float)
signal stats_changed


func toast(text: String, color: Color = Color.WHITE) -> void:
	message.emit(text, color)
