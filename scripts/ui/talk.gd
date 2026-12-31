class_name Talk
extends Control
## A conversation at the foot of the screen, one line at a time. A tap or any key finishes the line, then moves on.

signal finished
signal spoke(i: int)               ## line i has come up

const SPEED := 58.0                ## letters a second

var lines: Array = []              ## [who, what]
var at := -1
var _shown := 0.0
var _age := 0.0
var _who: Label
var _what: Label
var _more: Label
var _panel: PanelContainer


static func open(on: Node, what: Array) -> Talk:
	var t := Talk.new()
	t.lines = what
	on.add_child(t)
	return t


## The same as a scene: the camera leaves the hero to look from one point at another, and whoever speaks turns to the other.
## cast: name -> the figure who answers to it; every other name is the hero's own. on_line(i) may stage something.
static func stage(what: Array, cast: Dictionary, from: Vector3, to: Vector3, on_line := Callable(), ease_in := 0.9) -> Talk:
	Game.hud.hush()
	Game.hud.visible = false
	Game.camera.show_from(from, to, ease_in)
	var p := Game.player
	var mid := Vector3.ZERO
	for m: Node3D in cast.values(): mid += m.global_position / cast.size()
	if not cast.is_empty(): p.face = atan2(mid.x - p.global_position.x, mid.z - p.global_position.z)
	var t := open(Game.hud.get_parent(), what)
	t.process_mode = Node.PROCESS_MODE_PAUSABLE
	var line := func(i: int) -> void:
		var who: Node3D = cast.get(what[i][0], p.model)
		if who != p.model:
			var d := p.global_position - who.global_position
			who.create_tween().tween_property(who, "rotation:y", who.rotation.y + angle_difference(who.rotation.y, atan2(d.x, d.z)), 0.3)
		if on_line.is_valid(): on_line.call(i)
	t.spoke.connect(line)
	line.call(0)
	return t


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	theme = Ui.theme()
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", Ui.sb(Color(0.035, 0.025, 0.035, 0.88), Color(Ui.EMBER, 0.45), 1, 10, 20))
	_panel.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	_panel.add_child(v)
	_who = Ui.label("", 18, Ui.GOLD, Ui.face)
	v.add_child(_who)
	_what = Ui.label("", 24, Color(0.96, 0.91, 0.83), Ui.body)
	_what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_what.custom_minimum_size.y = 66
	v.add_child(_what)
	_more = Ui.label("", 16, Ui.DIM, Ui.body)
	_more.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(_more)
	resized.connect(_place)
	_place()
	_next()


func _place() -> void:
	var m := Ui.safe_margins(size)
	var w := minf(860.0, size.x - maxf(m.x, 20.0) - maxf(m.z, 20.0))
	_panel.size = Vector2(w, 0)
	_panel.position = Vector2((size.x - w) * 0.5, size.y - 172.0 - maxf(m.w, 18.0))


func _next() -> void:
	at += 1
	if at >= lines.size():
		set_process(false)
		set_process_input(false)
		finished.emit()
		queue_free()
		return
	_who.text = lines[at][0]
	_who.visible = _who.text != ""
	_what.text = lines[at][1]
	_what.visible_characters = 0
	_shown = 0.0
	_age = 0.0
	if at > 0: Sfx.play("ui", -10.0)
	spoke.emit(at)


func _process(dt: float) -> void:
	_age += dt
	_shown += dt * SPEED
	_what.visible_characters = int(_shown)
	var whole := _shown >= _what.text.length()
	_more.text = ("Tap" if Controls.touch else "Press any key") if whole else " "
	_more.modulate.a = 0.55 + 0.45 * sin(_age * 4.0)


## Everything but the pause key belongs to the conversation while it lasts.
func _input(e: InputEvent) -> void:
	if e.is_action("pause"): return
	if e is InputEventMouseMotion or e is InputEventJoypadMotion or e is InputEventScreenDrag: return
	get_viewport().set_input_as_handled()
	if not e.is_pressed() or e.is_echo() or _age < 0.12: return
	if e is InputEventMouseButton and (e.device == InputEvent.DEVICE_ID_EMULATION or e.button_index > MOUSE_BUTTON_MIDDLE): return
	tap()


func tap() -> void:
	if _shown < _what.text.length(): _shown = _what.text.length()
	else: _next()
