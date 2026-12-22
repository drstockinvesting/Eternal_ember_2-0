class_name TouchControls
extends Control
## Multi-touch controls for mobile. Left thumb: virtual stick. Right thumb:
## action buttons. Dragging anywhere else on the right half turns the camera.
## Buttons press the same InputMap actions as keyboard and gamepad.

const STICK_RADIUS := 90.0
const BUTTON_RADIUS := 52.0

var stick_center := Vector2.ZERO
var stick_knob := Vector2.ZERO
var stick_finger := -1
var look_finger := -1
var look_last := Vector2.ZERO
var finger_buttons := {}  # finger index -> action
var buttons: Array[Dictionary] = []  # {action, label, offset(from bottom-right), color}
var force_visible := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	buttons = [
		{"action": "attack_light", "label": "L", "offset": Vector2(-250, -110), "color": Color(0.9, 0.9, 0.9)},
		{"action": "attack_heavy", "label": "H", "offset": Vector2(-140, -210), "color": Color(1.0, 0.45, 0.2)},
		{"action": "dodge", "label": "Roll", "offset": Vector2(-120, -90), "color": Color(0.4, 0.8, 1.0)},
		{"action": "block", "label": "Guard", "offset": Vector2(-360, -80), "color": Color(0.5, 0.9, 0.6)},
		{"action": "skill", "label": "Nova", "offset": Vector2(-260, -250), "color": Color(1.0, 0.7, 0.1)},
		{"action": "lock_on", "label": "Lock", "offset": Vector2(-90, -320), "color": Color(1.0, 0.3, 0.3)},
	]
	visible = force_visible or DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	_reset_stick()


func _reset_stick() -> void:
	stick_center = Vector2(170, size.y - 170)
	stick_knob = stick_center


func _button_pos(b: Dictionary) -> Vector2:
	return size + (b["offset"] as Vector2)


func _input(event: InputEvent) -> void:
	if not visible or not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var local := (make_input_local(event) as InputEventScreenTouch).position
		if event.pressed:
			_on_press(event.index, local)
		else:
			_on_release(event.index)
	elif event is InputEventScreenDrag:
		var local := (make_input_local(event) as InputEventScreenDrag).position
		_on_drag(event.index, local)


func _on_press(index: int, pos: Vector2) -> void:
	for b in buttons:
		if pos.distance_to(_button_pos(b)) <= BUTTON_RADIUS * 1.15:
			finger_buttons[index] = b["action"]
			Input.action_press(b["action"])
			queue_redraw()
			get_viewport().set_input_as_handled()
			return
	if pos.x < size.x * 0.45 and stick_finger == -1:
		stick_finger = index
		stick_center = pos
		stick_knob = pos
		queue_redraw()
	elif look_finger == -1:
		look_finger = index
		look_last = pos


func _on_release(index: int) -> void:
	if finger_buttons.has(index):
		Input.action_release(finger_buttons[index])
		finger_buttons.erase(index)
	if index == stick_finger:
		stick_finger = -1
		_set_move(Vector2.ZERO)
		_reset_stick()
	if index == look_finger:
		look_finger = -1
	queue_redraw()


func _on_drag(index: int, pos: Vector2) -> void:
	if index == stick_finger:
		var off := (pos - stick_center).limit_length(STICK_RADIUS)
		stick_knob = stick_center + off
		_set_move(off / STICK_RADIUS)
		queue_redraw()
	elif index == look_finger:
		Events.touch_look.emit(pos - look_last)
		look_last = pos


func _set_move(v: Vector2) -> void:
	_axis("move_left", "move_right", v.x)
	_axis("move_forward", "move_back", v.y)


func _axis(neg: String, pos: String, value: float) -> void:
	if value < -0.1:
		Input.action_press(neg, -value)
		Input.action_release(pos)
	elif value > 0.1:
		Input.action_press(pos, value)
		Input.action_release(neg)
	else:
		Input.action_release(neg)
		Input.action_release(pos)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and stick_finger == -1:
		_reset_stick()


func _draw() -> void:
	draw_circle(stick_center, STICK_RADIUS, Color(1, 1, 1, 0.08))
	draw_arc(stick_center, STICK_RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.3), 3.0)
	draw_circle(stick_knob, 38.0, Color(1, 1, 1, 0.35))
	var font := get_theme_default_font()
	for b in buttons:
		var p := _button_pos(b)
		var held := finger_buttons.values().has(b["action"])
		var c: Color = b["color"]
		draw_circle(p, BUTTON_RADIUS, Color(c.r, c.g, c.b, 0.45 if held else 0.2))
		draw_arc(p, BUTTON_RADIUS, 0, TAU, 40, Color(c.r, c.g, c.b, 0.8), 3.0)
		var text: String = b["label"]
		var fs := 22
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
		draw_string(font, p + Vector2(-tw * 0.5, fs * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.9))
