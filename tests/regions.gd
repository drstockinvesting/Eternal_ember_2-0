extends Node
## Builds floors of every look and checks what stands in their rooms. godot --headless --fixed-fps 60 res://tests/regions.tscn
var fails := 0
var checks := 0


func ok(c: bool, what: String) -> void:
	checks += 1
	if not c:
		fails += 1
		printerr("FAIL: ", what)


func _ready() -> void:
	Game.save_enabled = false
	Game.profile = Game.new_profile()
	Game.profile.tutorial = 99
	Game.recompute()
	add_child(load("res://scenes/main.tscn").instantiate())
	run.call_deferred()


func run() -> void:
	Game.main.start_game()
	Game.player.god = true
	await _rooms()
	print("%d checks, %d failures" % [checks, fails])
	get_tree().quit(1 if fails else 0)


func _rooms() -> void:
	for look in Looks.ALL:
		for ruin: bool in [false, true]:
			var marks := 0
			for step in 5:
				var n := Looks.first_floor(look.id, ruin) + step
				if n > 100 or Refuges.has(n) or (Looks.ruined(n) != ruin and look.id != "heart"): continue
				Game.profile.seed = 100 + step
				Game.main._load_world(n)
				var d: Dungeon = Game.main.world
				await get_tree().physics_frame
				await get_tree().physics_frame
				marks += d.landmarks.size()
				for p in d.landmarks:
					var id := d.room_at(p + Vector3(0.5, 0, 0.5))
					var r := d.rooms[id]
					ok(r.rect.size.x >= 7 and r.rect.size.y >= 7 and r.type != "boss", "floor %d: landmark in a big room, not a boss's" % n)
					ok(d.hazard_in(id).is_empty(), "floor %d: no landmark where a hazard is" % n)
					ok(not d.on_stairs(p, 2.0), "floor %d: landmark off the stairs" % n)
				# Nothing solid on the way from door to door: straight lines between neighbouring rooms' middles
				for l: Array in d.layout.links:
					var a: Vector2i = d.rooms[l[0]].center
					var b: Vector2i = d.rooms[l[1]].center
					var t := a
					while t != b:
						var here := d.pos(t)
						if not d.on_stairs(here, 1.0) and not _clear(d, here): ok(false, "floor %d (%s): something blocks the way at %s" % [n, d.theme.id, t])
						t += (b - a).sign()
			ok(marks > 0, "%s%s has landmarks (%d)" % [look.id, ", ruined" if ruin else "", marks])


func _clear(d: Dungeon, p: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.55
	q.shape = s
	q.transform.origin = p + Vector3.UP * 1.0
	q.collision_mask = 16
	for i in d.interactables:                 # chests, shrines and braziers are meant to be there
		if Vector2(i.pos.x - p.x, i.pos.z - p.z).length() < 2.0: return true
	return d.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
