class_name Ending
extends Control
## The few lines after the Shatterer falls for the first time. The game stands still behind them; a tap or any key goes on.

signal finished

const LINES: Array[String] = [
	"The Shatterer falls, and the last shard goes quiet.",
	"For a hundred floors you carried what was left of the fire.",
	"Here, at the heart, the pieces know each other again.",
	"The Ember burns whole.",
	"Beyond it the dark goes on. So do you."]
const EVERY := 2.3

var _t := 0.0
var _labels: Array[Label] = []
var _go: Label
var _leaving := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	modulate.a = 0.0
	var bg := ColorRect.new()
	bg.color = Color(0.015, 0.01, 0.008, 0.94)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bg.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 20)
	box.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(box)
	for i in LINES.size():
		var whole := i == 3
		_labels.append(_line(box, LINES[i], 38 if whole else 24, Color(1.0, 0.66, 0.3) if whole else Color(0.93, 0.87, 0.78), Ui.title_font if whole else Ui.face))
	_go = _line(box, "Tap to go on" if Controls.touch else "Press any key to go on", 18, Color(0.7, 0.64, 0.56), Ui.body)


func _line(box: Control, text: String, size_: int, c: Color, font: Font) -> Label:
	var l := Ui.label(text, size_, c, font)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.modulate.a = 0.0
	box.add_child(l)
	return l


func _process(dt: float) -> void:
	_t += dt
	if _leaving:
		modulate.a -= dt * 1.6
		if modulate.a <= 0.0:
			finished.emit()
			queue_free()
		return
	modulate.a = minf(1.0, _t / 1.2)
	for i in _labels.size(): _labels[i].modulate.a = clampf((_t - 1.2 - i * EVERY) / 1.2, 0.0, 1.0)
	_go.modulate.a = clampf(_t - _all(), 0.0, 1.0)


## When the last line stands.
func _all() -> float: return 1.2 + LINES.size() * EVERY


## The first press brings up what is still missing, the next one goes on.
func _input(e: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	if not e.is_pressed() or e.is_echo() or not (e is InputEventKey or e is InputEventMouseButton or e is InputEventScreenTouch or e is InputEventJoypadButton): return
	if _t < 1.2 or _leaving: return
	if _t < _all(): _t = _all()
	elif _t > _all() + 0.5: _leaving = true
