class_name Hud
extends Control
## Immediate-mode HUD + touch controls. One canvas item = minimal overdraw and draw calls on phones.

const MAX_NUMBERS := 40
var bosses: Array[Foe] = []
var prompt := ""
var goal := ""                 ## what the story asks for next
var goal_at: Variant = null    ## where: a Vector3, or null
var bare := false              ## nothing but health and stamina: no skills, flasks, embers or rank
var _said: Array = []          # {node, t, a, d}: words over somebody's head
var _nums: Array = []
var _banner := {}
var _toasts: Array = []
var _tip := {}
var _hurt := 0.0
var _slow := 0.0
var _hp_lag := 1.0
var _style_pulse := 0.0
var _last_rank := 0
var _touches := {}             # finger -> {role, start, pos}
var _btns := {}                # name -> [center, radius]
var _m := Vector4.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	theme = Ui.theme()
	Game.toast.connect(func(t: String, c: Color) -> void: _push_toast(t, c))
	Game.loot_toast.connect(func(it: Dictionary) -> void: _push_toast(it.name, Loot.COLORS[it.rarity], _better(it)))
	resized.connect(_layout)
	_layout()


func _better(it: Dictionary) -> bool:
	var s: String = it.slot if it.slot != "weapon" else Game._best_weapon_slot(it)
	return Loot.score(it) > Loot.score(Game.profile.equip.get(s, {}))


func _push_toast(t: String, c: Color, up := false) -> void:
	_toasts.push_front({"t": t, "c": c, "life": 4.0, "up": up})
	if _toasts.size() > 5: _toasts.pop_back()


func number(p: Vector3, text: String, c: Color, s := 1.0) -> void:
	if _nums.size() > MAX_NUMBERS: _nums.pop_front()
	_nums.append({"p": p, "t": text, "c": c, "s": s, "a": 0.0, "dx": randf_range(-14, 14)})


func banner(t: String, c: Color, sub := "", dur := 1.7) -> void:
	_banner = {"t": t, "c": c, "s": sub, "a": 0.0, "d": dur}


func tip(t: String, dur := 9.0) -> void: _tip = {"t": t, "a": dur}


## Words that hang over somebody's head for a moment.
func say(who: Node3D, t: String, dur := 3.5) -> void:
	_said = _said.filter(func(s: Dictionary) -> bool: return s.node != who)
	_said.append({"node": who, "t": t, "a": 0.0, "d": dur})


func hush() -> void:
	_said.clear()
	_tip = {}


## Touch buttons that do nothing just now, and so are not there.
func _idle_btn(n: String) -> bool:
	if Game.player.calm and n in ["light", "heavy", "guard", "lock"]: return true
	return bare and n in ["skill1", "skill2", "ember", "swap", "flask", "menu"]
func hurt_flash() -> void: _hurt = 1.0
func slow_tint(t: float) -> void: _slow = t


# --- touch -------------------------------------------------------------------------------
func _layout() -> void:
	_m = Ui.safe_margins(size)
	var r := size.x - maxf(_m.z, 14.0)
	var b := size.y - maxf(_m.w, 10.0)
	_btns = {
		"light": [Vector2(r - 52, b - 42), 40.0], "guard": [Vector2(r - 158, b - 42), 27.0], "heavy": [Vector2(r - 143, b - 97), 27.0],
		"dodge": [Vector2(r - 102, b - 136), 27.0], "jump": [Vector2(r - 46, b - 148), 27.0], "skill1": [Vector2(r - 214, b - 77), 21.0], "skill2": [Vector2(r - 190, b - 135), 21.0],
		"ember": [Vector2(r - 145, b - 180), 21.0], "swap": [Vector2(r - 87, b - 204), 21.0], "lock": [Vector2(r - 24, b - 214), 19.0],
		"flask": [Vector2(r - 244, b - 28), 25.0],
		"menu": [Vector2(r - 24, 30 + _m.y), 19.0], "pause": [Vector2(r - 90, 30 + _m.y), 19.0],
	}


func has_touches() -> bool: return not _touches.is_empty()


func release_touches() -> void:
	for f: int in _touches: _release(f)
	_touches.clear()
	Controls.touch_move = Vector2.ZERO


func _release(f: int) -> void:
	var t: Dictionary = _touches[f]
	if t.role == "stick": Controls.touch_move = Vector2.ZERO
	elif t.role != "look": Input.action_release(t.role)


func _input(e: InputEvent) -> void:
	if not visible or not Controls.gameplay: return
	if e is InputEventScreenTouch:
		if e.pressed:
			var role := ""
			if prompt != "" and _prompt_rect().has_point(e.position): role = "interact"
			else:
				var bd := 1e9
				for n: String in _btns:
					if _idle_btn(n): continue
					var d: float = e.position.distance_to(_btns[n][0]) - _btns[n][1]
					if d < 14.0 and d < bd:
						bd = d
						role = n
			if role == "": role = "stick" if e.position.x < size.x * 0.44 and not _has("stick") else "look"
			_touches[e.index] = {"role": role, "start": e.position, "pos": e.position}
			if role not in ["stick", "look"]:
				Input.action_press(role)
				Game.vibrate(6)
		elif _touches.has(e.index):
			_release(e.index)
			_touches.erase(e.index)
	elif e is InputEventScreenDrag and _touches.has(e.index):
		var t: Dictionary = _touches[e.index]
		t.pos = e.position
		if t.role == "stick":
			var v: Vector2 = (t.pos - t.start) / 74.0
			if v.length() > 1.25: t.start = t.pos - v.normalized() * 74.0 * 1.25   # stick follows the thumb
			Controls.touch_move = v.limit_length(1.0) if v.length() > 0.14 else Vector2.ZERO
		elif t.role == "look" or e.position.distance_to(t.start) > 26.0:
			Controls.look += e.relative * 0.0052 * Game.setting("sens")


func _has(role: String) -> bool:
	for t: Dictionary in _touches.values():
		if t.role == role: return true
	return false


# --- update / draw --------------------------------------------------------------------------
func _process(dt: float) -> void:
	if not visible: return
	var real := dt / maxf(Engine.time_scale, 0.01)
	for i in range(_nums.size() - 1, -1, -1):
		_nums[i].a += real
		if _nums[i].a > 0.75: _nums.remove_at(i)
	for i in range(_toasts.size() - 1, -1, -1):
		_toasts[i].life -= real
		if _toasts[i].life <= 0.0: _toasts.remove_at(i)
	if not _banner.is_empty():
		_banner.a += real
		if _banner.a > _banner.d: _banner = {}
	if not _tip.is_empty():
		_tip.a -= real
		if _tip.a <= 0.0: _tip = {}
	for i in range(_said.size() - 1, -1, -1):
		_said[i].a += real
		if _said[i].a > _said[i].d or not is_instance_valid(_said[i].node): _said.remove_at(i)
	_hurt = maxf(0.0, _hurt - real * 2.2)
	_slow = maxf(0.0, _slow - real)
	_style_pulse = maxf(0.0, _style_pulse - real * 4.0)
	queue_redraw()


func _txt(font: Font, p: Vector2, t: String, s: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	if align == HORIZONTAL_ALIGNMENT_CENTER and w < 0.0:
		p.x -= font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT and w < 0.0:
		p.x -= font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
	draw_string_outline(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, 6, Color(0, 0, 0, 0.75 * c.a))
	draw_string(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, c)


func _bar(r: Rect2, k: float, c: Color, lag := 0.0) -> void:
	draw_rect(r.grow(2), Color(0.02, 0.015, 0.02, 0.85))
	if lag > k: draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(lag, 0, 1), r.size.y)), Color(1, 0.85, 0.6, 0.55))
	var w := r.size.x * clampf(k, 0, 1)
	draw_rect(Rect2(r.position, Vector2(w, r.size.y)), c)
	draw_rect(Rect2(r.position, Vector2(w, r.size.y * 0.4)), Color(1, 1, 1, 0.13))


func _draw() -> void:
	var p := Game.player
	if not is_instance_valid(p): return
	var cam := Game.camera.cam
	if _slow > 0.0: draw_rect(Rect2(Vector2.ZERO, size), Color(0.15, 0.35, 0.8, 0.13 * minf(1.0, _slow * 2.0)))
	var low := clampf(0.3 - p.hp / Game.stats.hp, 0, 0.3) * 1.6 * (0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.006))
	_vignette(maxf(_hurt * 0.55, low))
	_draw_foes(cam)
	for n: Dictionary in _nums:
		if cam.is_position_behind(n.p): continue
		var k: float = n.a / 0.75
		var s: Vector2 = cam.unproject_position(n.p) + Vector2(n.dx * (1.0 + k), -46.0 * (1.0 - pow(1.0 - k, 3.0)))
		var pop := 1.0 + 0.6 * maxf(0.0, 1.0 - n.a * 9.0)
		_txt(Ui.bold, s, n.t, int(25 * n.s * pop), Color(n.c, 1.0 - k * k), HORIZONTAL_ALIGNMENT_CENTER)
	_draw_said(cam)
	if goal_at != null: _draw_marker(cam, goal_at)
	_draw_status(p)
	if not bare: _draw_style(p)
	if Game.main.world is Dungeon: _draw_map(p, Game.main.world)
	_draw_toasts()
	if bosses.any(func(b: Variant) -> bool: return is_instance_valid(b) and b.alive): _draw_boss()
	elif Game.main.world is Dungeon: _draw_hazard(p, Game.main.world)
	elif goal != "": _draw_goal()
	if not _banner.is_empty(): _draw_banner()
	if not _tip.is_empty(): _draw_tip()
	if prompt != "": _draw_prompt()
	if Controls.touch: _draw_touch(p)
	elif not bare: _draw_slots(p)
	if Game.setting("fps"): _txt(Ui.body, Vector2(size.x * 0.5, 20), "%d fps  %d draws" % [Engine.get_frames_per_second(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)], 16, Ui.DIM, HORIZONTAL_ALIGNMENT_CENTER)


func _vignette(a: float) -> void:
	if a <= 0.01: return
	var c := Color(0.75, 0.04, 0.02, a)
	var z := Color(c, 0.0)
	var d := minf(size.x, size.y) * 0.3
	var o := [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]
	var i := [Vector2(d, d), Vector2(size.x - d, d), size - Vector2(d, d), Vector2(d, size.y - d)]
	for k in 4:
		var j := (k + 1) % 4
		draw_polygon(PackedVector2Array([o[k], o[j], i[j], i[k]]), PackedColorArray([c, c, z, z]))


func _draw_foes(cam: Camera3D) -> void:
	for f in Game.foes:
		var top := f.global_position + Vector3.UP * 2.35 * f.model.scale.x
		if cam.is_position_behind(top): continue
		var s := cam.unproject_position(top)
		if not f.boss and (f.show_bar > 0.0 or not f.elite.is_empty()):
			var w := 84.0 if not f.elite.is_empty() else 54.0
			_bar(Rect2(s - Vector2(w * 0.5, 0), Vector2(w, 5)), f.hp / f.max_hp, Color(0.86, 0.2, 0.14))
			if f.data.poise > 30.0 or not f.elite.is_empty():
				draw_rect(Rect2(s + Vector2(-w * 0.5, 7), Vector2(w * clampf(f.poise / f.max_poise(), 0, 1), 2)), Color(0.95, 0.85, 0.5))
			if not f.elite.is_empty(): _txt(Ui.bold, s - Vector2(0, 8), f.title(), 17, Foes.ELITE[f.elite[0]].color.lightened(0.25), HORIZONTAL_ALIGNMENT_CENTER)
		if f.vulnerable(): _txt(Ui.bold, s - Vector2(0, 26), "STUNNED", 16, Color(1, 0.85, 0.4), HORIZONTAL_ALIGNMENT_CENTER)
	var l := Game.camera.lock
	if is_instance_valid(l) and l.alive:
		var c := cam.unproject_position(l.global_position + Vector3.UP * 1.1 * l.model.scale.x)
		var a := Time.get_ticks_msec() * 0.002
		for k in 4:
			var d := Vector2.from_angle(a + k * PI / 2)
			draw_line(c + d * 14, c + d * 22, Color(1.0, 0.8, 0.45, 0.95), 3.0, true)


func _draw_status(p: Player) -> void:
	var x := maxf(_m.x, 14.0) + 10.0
	var y := _m.y + 22.0
	var st: Dictionary = Game.stats
	_hp_lag = maxf(p.hp / st.hp, _hp_lag - 0.006)
	_bar(Rect2(x, y, 300, 19), p.hp / st.hp, Color(0.78, 0.12, 0.1), _hp_lag)
	_txt(Ui.bold, Vector2(x + 8, y + 16), "%s / %s" % [Loot.short(ceili(p.hp)), Loot.short(st.hp)], 16, Color.WHITE)
	_bar(Rect2(x, y + 26, 240, 9), p.stamina / st.stamina, Color(0.36, 0.72, 0.32) if p.stamina > 20 else Color(0.8, 0.55, 0.2))
	if bare: return
	var full := p.gauge >= 100.0 or p.ember_t > 0.0
	var gc := Color(1.0, 0.45, 0.1).lerp(Color(1.0, 0.85, 0.4), (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)) if full else 0.0)
	_bar(Rect2(x, y + 42, 240, 9), p.gauge / 100.0, gc)
	var fy := y + 60
	for i in p.max_flasks():
		var c := Vector2(x + 9 + i * 24, fy + 11)
		draw_circle(c + Vector2(0, 3), 8.0, Color(1.0, 0.55, 0.15) if i < p.flasks else Color(0.2, 0.17, 0.18), true, -1.0, true)
		draw_rect(Rect2(c + Vector2(-3, -9), Vector2(6, 6)), Color(0.75, 0.65, 0.5) if i < p.flasks else Color(0.3, 0.27, 0.26))
	var ex := x + p.max_flasks() * 24 + 14
	draw_circle(Vector2(ex + 6, fy + 12), 6.0, Ui.EMBER, true, -1.0, true)
	_txt(Ui.bold, Vector2(ex + 19, fy + 19), Loot.short(Game.profile.embers), 21, Color(1, 0.82, 0.55))
	var bx := x + 270.0
	for b: Array in p.buffs():
		_txt(Ui.bold, Vector2(bx, fy + 15), b[0], 16, b[2])
		draw_rect(Rect2(bx, fy + 20, 110 * clampf(b[1], 0, 1), 3), b[2])
		bx += 130.0


func _draw_style(p: Player) -> void:
	var r := p.rank()
	if r != _last_rank:
		if r > _last_rank: _style_pulse = 1.0
		_last_rank = r
	if p.combo < 2 and r == 0: return
	var x := size.x - maxf(_m.z, 14.0) - (24.0 if not Controls.touch else 24.0)
	var y := _m.y + 208.0
	const C: Array[Color] = [Color.GRAY, Color("9fb0b8"), Color("7fc7a0"), Color("6aa9ff"), Color("c07bff"), Color("ffcf4a"), Color("ff9a2e"), Color("ff4d2e")]
	const W: Array[String] = ["", "DIM", "CRACKLING", "BLAZING", "ASHEN FURY", "SEARING", "SOULFIRE", "ETERNAL EMBER"]
	if Controls.touch:      # right thumb owns the right side, so rank sits under the health bar
		x = maxf(_m.x, 14.0) + 10.0
		y = _m.y + 172.0
		var w := 0.0
		if r > 0:
			w = Ui.title_font.get_string_size(Player.RANKS[r], 0, -1, 58).x + 14
			_txt(Ui.title_font, Vector2(x, y), Player.RANKS[r], int(58 * (1.0 + _style_pulse * 0.5)), C[r])
			_txt(Ui.bold, Vector2(x + w, y), W[r], 16, C[r])
			_bar(Rect2(x, y + 10, 150, 4), (p.style - Player.RANK_AT[r]) / ((Player.RANK_AT[r + 1] if r < 7 else 900.0) - Player.RANK_AT[r]), C[r])
		if p.combo > 1: _txt(Ui.bold, Vector2(x + w, y - 20), "%d HITS" % p.combo, 23, Color(1, 0.95, 0.85))
		return
	if r > 0:
		_txt(Ui.title_font, Vector2(x, y), Player.RANKS[r], int(62 * (1.0 + _style_pulse * 0.5)), C[r], HORIZONTAL_ALIGNMENT_RIGHT)
		_txt(Ui.bold, Vector2(x, y + 22), W[r], 17, C[r], HORIZONTAL_ALIGNMENT_RIGHT)
		var lo := Player.RANK_AT[r]
		var hi: float = Player.RANK_AT[r + 1] if r < 7 else 900.0
		_bar(Rect2(x - 120, y + 30, 120, 4), (p.style - lo) / (hi - lo), C[r])
	if p.combo > 1: _txt(Ui.bold, Vector2(x, y + 60), "%d HITS" % p.combo, 24, Color(1, 0.95, 0.85), HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_map(p: Player, d: Dungeon) -> void:
	var c := Vector2(size.x - maxf(_m.z, 14.0) - (230.0 if Controls.touch else 84.0), _m.y + 82.0)
	draw_circle(c, 70, Color(0.03, 0.025, 0.04, 0.62), true, -1.0, true)
	draw_arc(c, 70, 0, TAU, 40, Color(Ui.LINE, 0.9), 2.0, true)
	var me := Vector2(p.global_position.x, p.global_position.z) / World.T
	const S := 2.3
	var yaw := Game.camera.yaw
	for l: Array in d.layout.links:
		if not (d.visited.has(l[0]) or d.visited.has(l[1])): continue
		var a := ((Vector2(d.rooms[l[0]].center) - me) * S).rotated(yaw)
		var b := ((Vector2(d.rooms[l[1]].center) - me) * S).rotated(yaw)
		var hit := Geometry2D.segment_intersects_circle(a, b, Vector2.ZERO, 66)
		if a.length() < 66 and b.length() < 66: draw_line(c + a, c + b, Color(0.45, 0.38, 0.33), 3.0)
		elif a.length() < 66 and hit >= 0.0: draw_line(c + a, c + a.lerp(b, hit), Color(0.45, 0.38, 0.33), 3.0)
		elif b.length() < 66: draw_line(c + b, c + b.lerp(a, Geometry2D.segment_intersects_circle(b, a, Vector2.ZERO, 66)), Color(0.45, 0.38, 0.33), 3.0)
	for r in d.rooms:
		var known := d.visited.has(r.id)
		if not known:
			for n: int in r.links: known = known or d.visited.has(n)
			if not known: continue
		var o := ((Vector2(r.rect.position) + Vector2(r.rect.size) * 0.5 - me) * S).rotated(yaw)
		if o.length() > 60: continue
		var h := Vector2(r.rect.size) * S * 0.5
		var col := Color(0.62, 0.55, 0.48) if d.visited.has(r.id) else Color(0.3, 0.27, 0.27)
		if r.type in ["boss", "guardian"]: col = Color(0.85, 0.25, 0.18)
		elif r.type == "treasure": col = Color(0.95, 0.78, 0.3)
		elif r.type == "shrine": col = Color(0.4, 0.65, 1.0)
		var danger := d.hazard_in(r.id)
		draw_set_transform(c + o, yaw, Vector2.ONE)
		draw_rect(Rect2(-h, h * 2), col if r.id != d.current else col.lightened(0.3), true)
		if not danger.is_empty() and danger.seen:
			draw_rect(Rect2(-h, h * 2), Color(Hazards.EFFECTS[danger.effects[0]].color, 0.75), true)
			draw_rect(Rect2(-h, h * 2), Color(1, 1, 1, 0.55), false, 1.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# What ends a hazard: Keepers show as soon as their hazard has been seen, switches once their room has been found.
	for g: Dictionary in d.hazards:
		if not g.on or g.source < 0 or not (g.seen if g.end == "keeper" else d.visited.has(g.source)): continue
		var o := ((Vector2(d.rooms[g.source].center) - me) * S).rotated(yaw).limit_length(62.0)
		var gc: Color = Hazards.EFFECTS[g.effects[0]].color
		var k := 7.0 if g.end == "keeper" else 5.0
		draw_circle(c + o, k + 2.0, Color(0, 0, 0, 0.8), true, -1.0, true)
		if g.end == "keeper": draw_colored_polygon(PackedVector2Array([c + o + Vector2(0, -k), c + o + Vector2(k, 0), c + o + Vector2(0, k), c + o + Vector2(-k, 0)]), gc.lightened(0.2))
		else: draw_circle(c + o, k, gc.lightened(0.2), true, -1.0, true)
	var f := Vector2.from_angle(PI / 2 - p.face + yaw)
	draw_colored_polygon(PackedVector2Array([c + f * 8, c + f.rotated(2.5) * 6, c + f.rotated(-2.5) * 6]), Color.WHITE)
	_txt(Ui.bold, c + Vector2(0, 88), "Floor %d" % d.level, 16, Ui.DIM, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_toasts() -> void:
	var y := maxf(size.y * 0.42, 230.0)
	var x := maxf(_m.x, 14.0) + 10.0
	for t: Dictionary in _toasts:
		var a := minf(1.0, t.life)
		draw_rect(Rect2(x - 6, y - 19, 4, 24), Color(t.c, a))
		_txt(Ui.bold, Vector2(x + 4, y), t.t, 19, Color(t.c, a))
		if t.up: _txt(Ui.bold, Vector2(x + 12 + Ui.bold.get_string_size(t.t, 0, -1, 19).x, y), "UPGRADE", 15, Color(0.4, 1.0, 0.5, a))
		y += 28.0


func _draw_boss() -> void:
	var w := minf(620.0, size.x * 0.46)
	var x := (size.x - w) * 0.5
	var y := _m.y + 44.0
	var each := (w + 14.0) / bosses.size() - 14.0          # two at once share the width
	var named := false
	for i in bosses.size():
		var at := x + i * (each + 14.0)
		if not is_instance_valid(bosses[i]):
			_bar(Rect2(at, y, each, 13), 0.0, Color(0.8, 0.14, 0.1))
			continue
		var b := bosses[i]
		if not named: _txt(Ui.title_font, Vector2(size.x * 0.5, y - 9), b.data.name, 23, Color(1, 0.88, 0.7), HORIZONTAL_ALIGNMENT_CENTER)
		named = true
		_bar(Rect2(at, y, each, 13), maxf(b.hp, 0.0) / b.max_hp, Color(0.8, 0.14, 0.1))
		for c: float in (b as Boss).cuts if b is Boss else []: draw_rect(Rect2(at + each * c - 1, y, 2, 13), Color(0, 0, 0, 0.7))
		_bar(Rect2(at, y + 18, each, 4), b.poise / b.max_poise() if b.state != Foe.S.STUN and b.alive else 0.0, Color(0.95, 0.85, 0.45))


## What fills this room, what to do about it, and how to end it.
func _draw_hazard(p: Player, d: Dungeon) -> void:
	var h := d.hazard_in(d.room_at(p.global_position))
	if h.is_empty(): return
	var y := _m.y + 40.0
	var e: Dictionary = Hazards.EFFECTS[h.effects[0]]
	_txt(Ui.bold, Vector2(size.x * 0.5, y), d.hazard_name(h), 22, e.color.lightened(0.3), HORIZONTAL_ALIGNMENT_CENTER)
	var line: String = "Your feet are held! Dodge or jump" if p.root_t > 0.0 else ". ".join(h.effects.map(func(k: String) -> String: return Hazards.EFFECTS[k].hint))
	_txt(Ui.body, Vector2(size.x * 0.5, y + 22), line, 17, Ui.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	var how: String = Hazards.ENDS[h.end] if h.end != "braziers" else "Light the braziers inside: %d of 3" % h.lit
	_txt(Ui.body, Vector2(size.x * 0.5, y + 42), how, 16, Ui.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	var by := y + 52
	for z: RoomHazard in h.nodes:
		if z.meter < 0.0 or not z.holds(p.global_position): continue
		_bar(Rect2(size.x * 0.5 - 90, by, 180, 7), z.meter, Hazards.EFFECTS[z.kind].color)
		by += 13


func _draw_goal() -> void:
	var y := _m.y + 40.0
	var w := Ui.face.get_string_size(goal, 0, -1, 21).x
	var c := Vector2(size.x * 0.5 - w * 0.5 - 18.0, y - 7.0)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -7), c + Vector2(7, 0), c + Vector2(0, 7), c + Vector2(-7, 0)]), Ui.EMBER)
	_txt(Ui.face, Vector2(size.x * 0.5, y), goal, 21, Color(1.0, 0.92, 0.78), HORIZONTAL_ALIGNMENT_CENTER)


## A small light over the place to go, or at the edge of the screen on the side it lies.
func _draw_marker(cam: Camera3D, p: Vector3) -> void:
	var d := p.distance_to(Game.player.global_position)
	if d < 5.0: return
	var top := p + Vector3.UP * 3.0
	var mid := size * 0.5
	var s := cam.unproject_position(top)
	var local := cam.global_transform.affine_inverse() * top
	var box := Rect2(Vector2.ZERO, size).grow_individual(-70, -90, -70, -120)
	var c := Color(1.0, 0.72, 0.35, clampf((d - 5.0) / 4.0, 0.0, 0.95))
	if local.z > -0.5 or not box.has_point(s):
		var way := Vector2(local.x, -local.y if local.z < 0.0 else size.y).normalized()
		var k := minf((box.size.x * 0.5) / maxf(absf(way.x), 0.001), (box.size.y * 0.5) / maxf(absf(way.y), 0.001))
		s = mid + way * k
		draw_colored_polygon(PackedVector2Array([s + way * 17.0, s + way.rotated(2.3) * 11.0, s + way.rotated(-2.3) * 11.0]), c)
		return
	s.y += sin(Time.get_ticks_msec() * 0.004) * 4.0
	draw_colored_polygon(PackedVector2Array([s + Vector2(0, 11), s + Vector2(8, 0), s + Vector2(0, -11), s + Vector2(-8, 0)]), c)
	_txt(Ui.bold, s + Vector2(0, -17), "%d m" % d, 15, Color(c, c.a * 0.85), HORIZONTAL_ALIGNMENT_CENTER)


func _draw_said(cam: Camera3D) -> void:
	for q: Dictionary in _said:
		var tall: float = 2.55 * (q.node.scale.y if q.node is ActorModel else 1.0)
		var top: Vector3 = q.node.global_position + Vector3.UP * tall
		if cam.is_position_behind(top): continue
		var a: float = clampf(q.a * 5.0, 0, 1) * clampf((q.d - q.a) * 3.0, 0, 1)
		var ts := Ui.body.get_multiline_string_size(q.t, HORIZONTAL_ALIGNMENT_CENTER, 330.0, 19)
		var s := cam.unproject_position(top) - Vector2(ts.x * 0.5, ts.y + 14.0)
		s.x = clampf(s.x, 24.0, size.x - ts.x - 24.0)
		s.y = clampf(s.y, 70.0, size.y - ts.y - 60.0)
		draw_style_box(Ui.sb(Color(0.04, 0.03, 0.04, 0.78 * a), Color(Ui.LINE, 0.8 * a), 1, 8), Rect2(s, ts).grow(9))
		draw_multiline_string(Ui.body, s + Vector2(0, Ui.body.get_ascent(19)), q.t, HORIZONTAL_ALIGNMENT_CENTER, ts.x + 1.0, 19, -1, Color(0.97, 0.92, 0.83, a))


func _draw_banner() -> void:
	var a: float = clampf(_banner.a * 7.0, 0, 1) * clampf((_banner.d - _banner.a) * 3.0, 0, 1)
	var y := size.y * 0.27
	var c := Vector2(size.x * 0.5, y)
	var w := Ui.title_font.get_string_size(_banner.t, 0, -1, 42).x * 0.5 + 80
	draw_polygon(PackedVector2Array([c + Vector2(-w, -44), c + Vector2(0, -44), c + Vector2(0, 16), c + Vector2(-w, 16)]), PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0.5 * a), Color(0, 0, 0, 0.5 * a), Color(0, 0, 0, 0)]))
	draw_polygon(PackedVector2Array([c + Vector2(0, -44), c + Vector2(w, -44), c + Vector2(w, 16), c + Vector2(0, 16)]), PackedColorArray([Color(0, 0, 0, 0.5 * a), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.5 * a)]))
	_txt(Ui.title_font, c, _banner.t, int(42 + 10 * maxf(0.0, 1.0 - _banner.a * 8.0)), Color(_banner.c, a), HORIZONTAL_ALIGNMENT_CENTER)
	if _banner.s != "": _txt(Ui.body, c + Vector2(0, 32), _banner.s, 21, Color(0.92, 0.87, 0.8, a), HORIZONTAL_ALIGNMENT_CENTER)


func _draw_tip() -> void:
	var w := minf(520.0, size.x * 0.38)
	var h := Ui.body.get_multiline_string_size(_tip.t, HORIZONTAL_ALIGNMENT_CENTER, w, 20).y
	var a: float = clampf(_tip.a * 2.0, 0, 1)
	var r := Rect2(size.x * 0.44 - w * 0.5, size.y * (0.75 if Controls.touch else 0.8) - h * 0.5, w, h).grow(12)
	draw_style_box(Ui.sb(Color(0.05, 0.035, 0.05, 0.8 * a), Color(Ui.LINE, a), 1, 8), r)
	draw_multiline_string(Ui.body, r.position + Vector2(12, 12 + Ui.body.get_ascent(20)), _tip.t, HORIZONTAL_ALIGNMENT_CENTER, w, 20, -1, Color(0.97, 0.9, 0.78, a))


func _prompt_rect() -> Rect2:
	var w := Ui.bold.get_string_size(prompt, 0, -1, 23).x + 70
	return Rect2(size.x * 0.5 - w * 0.5, size.y * 0.66, w, 56)


func _draw_prompt() -> void:
	var r := _prompt_rect()
	draw_style_box(Ui.sb(Color(0.1, 0.07, 0.09, 0.9), Ui.EMBER, 2, 10), r)
	var h := Controls.hint("interact")
	_txt(Ui.bold, r.get_center() + Vector2(0, 8), prompt if h == "" else "[%s]  %s" % [h, prompt], 23, Color(1, 0.93, 0.8), HORIZONTAL_ALIGNMENT_CENTER)


func _circle_btn(n: String, on: bool, c: Color, cd := 0.0) -> void:
	var b: Array = _btns[n]
	var held := _has(n)
	draw_circle(b[0], b[1], Color(0.06, 0.045, 0.06, 0.5 if not held else 0.85), true, -1.0, true)
	if cd > 0.0:
		var pts := PackedVector2Array([b[0]])
		for i in 25: pts.append(b[0] + Vector2.from_angle(-PI / 2 + TAU * cd * i / 24.0) * (b[1] - 2.0))
		draw_colored_polygon(pts, Color(0, 0, 0, 0.55))
	draw_arc(b[0], b[1], 0, TAU, 40, Color(c, 0.75 if on else 0.3), 1.6 if not held else 5.0, true)


func _draw_touch(p: Player) -> void:
	for t: Dictionary in _touches.values():
		if t.role == "stick":
			draw_circle(t.start, 78, Color(1, 1, 1, 0.07), true, -1.0, true)
			draw_arc(t.start, 78, 0, TAU, 40, Color(1, 1, 1, 0.25), 2.0, true)
			draw_circle(t.start + (t.pos - t.start).limit_length(74), 32, Color(1, 0.85, 0.65, 0.4), true, -1.0, true)
	if not _has("stick"):
		var c := Vector2(maxf(_m.x, 14.0) + 150, size.y - 150)
		draw_arc(c, 78, 0, TAU, 40, Color(1, 1, 1, 0.13), 2.0, true)
		draw_circle(c, 30, Color(1, 1, 1, 0.08), true, -1.0, true)
	var w := Color(0.95, 0.85, 0.7)
	for n in ["light", "heavy", "dodge", "guard", "jump", "swap", "lock", "menu", "pause"]:
		if _idle_btn(n): continue
		var on: bool = n != "lock" or Game.camera.lock != null
		_circle_btn(n, on, Ui.EMBER if n == "light" else w)
		Glyph.draw(self, n, _btns[n][0], _btns[n][1] * 0.52, w if on else Color(w, 0.6))
	if bare: return
	_circle_btn("flask", p.flasks > 0, Color(1.0, 0.6, 0.2))
	var fr: float = _btns.flask[1]
	Glyph.draw(self, "flask", _btns.flask[0], fr * 0.5, Color(1.0, 0.65, 0.25) if p.flasks > 0 else Color(w, 0.3))
	_txt(Ui.bold, _btns.flask[0] + Vector2(0.5, 0.72) * fr, str(p.flasks), roundi(fr * 0.56), Color.WHITE)
	_circle_btn("ember", p.gauge >= 100.0, Color(1.0, 0.5, 0.15), 1.0 - p.gauge / 100.0 if p.ember_t <= 0.0 else 0.0)
	Glyph.draw(self, "ember", _btns.ember[0], _btns.ember[1] * 0.525, Color(1.0, 0.65, 0.25) if p.gauge >= 100.0 else Color(w, 0.45))
	for i in 2:
		var id: String = Game.profile.slots[i]
		var n := "skill%d" % (i + 1)
		var cdk: float = p.cds[i] / Skills.ACTIVE[id].cd if id != "" else 0.0
		_circle_btn(n, id != "" and cdk <= 0.0, Color(0.55, 0.75, 1.0), cdk)
		if id != "": Glyph.draw(self, id, _btns[n][0], _btns[n][1] * 0.525, Color(0.75, 0.88, 1.0) if cdk <= 0.0 else Color(w, 0.35))


func _draw_slots(p: Player) -> void:
	var y := size.y - 52.0
	var x := size.x * 0.5 - 96.0
	var items := [["skill1", Game.profile.slots[0], p.cds[0]], ["skill2", Game.profile.slots[1], p.cds[1]], ["ember", "ember", 0.0], ["flask", "flask", 0.0]]
	for it: Array in items:
		var c := Vector2(x, y)
		draw_circle(c, 27, Color(0.06, 0.045, 0.06, 0.75), true, -1.0, true)
		var k := 0.0
		if it[0].begins_with("skill") and it[1] != "": k = it[2] / Skills.ACTIVE[it[1]].cd
		elif it[0] == "ember" and p.ember_t <= 0.0: k = 1.0 - p.gauge / 100.0
		elif it[0] == "flask" and p.flasks == 0: k = 1.0
		if k > 0.0:
			var pts := PackedVector2Array([c])
			for i in 25: pts.append(c + Vector2.from_angle(-PI / 2 + TAU * minf(k, 0.999) * i / 24.0) * 26.0)
			draw_colored_polygon(pts, Color(0, 0, 0, 0.6))
		draw_arc(c, 27, 0, TAU, 32, Ui.EMBER if k <= 0.0 else Color(Ui.LINE, 1), 2.0, true)
		if it[1] != "": Glyph.draw(self, it[1], c, 15, Color(1, 0.9, 0.75) if k <= 0.0 else Color(1, 1, 1, 0.35))
		_txt(Ui.bold, c + Vector2(0, 43), Controls.hint(it[0]), 14, Ui.DIM, HORIZONTAL_ALIGNMENT_CENTER)
		x += 64.0
