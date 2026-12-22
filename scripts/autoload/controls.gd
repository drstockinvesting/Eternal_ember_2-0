extends Node
## Single input layer. Keyboard/mouse, gamepad and touch all end up as the same InputMap actions,
## so gameplay code never asks what device it is on.

signal device_changed

const KEYS := {
	"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT], "move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
	"light": [KEY_J], "heavy": [KEY_K], "dodge": [KEY_SHIFT], "guard": [KEY_CTRL, KEY_L], "jump": [KEY_SPACE], "lock": [KEY_TAB],
	"swap": [KEY_Q], "skill1": [KEY_1], "skill2": [KEY_2], "ember": [KEY_R], "flask": [KEY_F], "interact": [KEY_E], "menu": [KEY_I, KEY_C], "pause": [KEY_ESCAPE],
}
const PAD := {
	"light": JOY_BUTTON_X, "heavy": JOY_BUTTON_Y, "dodge": JOY_BUTTON_B, "jump": JOY_BUTTON_A, "guard": JOY_BUTTON_LEFT_SHOULDER, "swap": JOY_BUTTON_RIGHT_SHOULDER,
	"lock": JOY_BUTTON_RIGHT_STICK, "ember": JOY_BUTTON_LEFT_STICK, "flask": JOY_BUTTON_DPAD_UP, "interact": JOY_BUTTON_DPAD_DOWN, "menu": JOY_BUTTON_BACK, "pause": JOY_BUTTON_START,
}
var touch := false            ## true once a touchscreen is in use
var pad := false
var _touch_ms := -10000       ## last touch event; browsers and Windows echo touches as real mouse events
var touch_move := Vector2.ZERO
var look := Vector2.ZERO      ## accumulated look delta (radians), consumed by the camera each frame
var gameplay := false:        ## mouse capture + action gating
	set(v):
		gameplay = v
		_apply_mouse()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	touch = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	for a: String in KEYS:
		if not InputMap.has_action(a):
			InputMap.add_action(a, 0.25)
		for k: Key in KEYS[a]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(a, e)
	for a: String in PAD:
		var e := InputEventJoypadButton.new()
		e.button_index = PAD[a]
		e.device = -1
		InputMap.action_add_event(a, e)
	for d: Array in [["move_left", JOY_AXIS_LEFT_X, -1.0], ["move_right", JOY_AXIS_LEFT_X, 1.0], ["move_up", JOY_AXIS_LEFT_Y, -1.0], ["move_down", JOY_AXIS_LEFT_Y, 1.0],
			["skill1", JOY_AXIS_TRIGGER_LEFT, 1.0], ["skill2", JOY_AXIS_TRIGGER_RIGHT, 1.0]]:
		var e := InputEventJoypadMotion.new()
		e.axis = d[1]
		e.axis_value = d[2]
		e.device = -1
		InputMap.action_add_event(d[0], e)
	_sync_mouse_actions()


## Touch emulates mouse clicks so menus work; unbind mouse attacks then or every tap would swing.
func _sync_mouse_actions() -> void:
	for m: Array in [["light", MOUSE_BUTTON_LEFT], ["heavy", MOUSE_BUTTON_RIGHT], ["lock", MOUSE_BUTTON_MIDDLE]]:
		var e := InputEventMouseButton.new()
		e.button_index = m[1]
		if touch: InputMap.action_erase_event(m[0], e)
		elif not InputMap.action_has_event(m[0], e): InputMap.action_add_event(m[0], e)


func touch_held() -> bool:
	return Game.hud != null and Game.hud.has_touches()


func _apply_mouse() -> void:
	if DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if gameplay and not touch else Input.MOUSE_MODE_VISIBLE


func _input(event: InputEvent) -> void:
	var was := [touch, pad]
	if event is InputEventScreenTouch or event is InputEventScreenDrag: _touch_ms = Time.get_ticks_msec()
	if event is InputEventScreenTouch:
		touch = true
		pad = false
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		touch = false
		pad = true
	elif event is InputEventKey or (event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and event.relative.length() > 2.0
			and not touch_held() and Time.get_ticks_msec() - _touch_ms > 1000):
		if not OS.has_feature("mobile"):
			touch = false
		pad = false
	if was != [touch, pad]:
		if was[0] and Game.hud: Game.hud.release_touches()
		_apply_mouse()
		_sync_mouse_actions()
		Game.apply_settings()
		device_changed.emit()
	if event is InputEventMouseMotion and gameplay and not touch and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look += event.relative * 0.0026 * Game.setting("sens")


func _process(dt: float) -> void:
	if gameplay and pad:
		var v := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
		if v.length() > 0.15:
			look += v * v.length() * 3.4 * dt * Game.setting("sens")


func move_vector() -> Vector2:
	if touch_move != Vector2.ZERO:
		return touch_move
	return Input.get_vector("move_left", "move_right", "move_up", "move_down", 0.2)


func take_look() -> Vector2:
	var l := look
	look = Vector2.ZERO
	return l


func hint(action: String) -> String:
	if touch:
		return ""
	if pad:
		return {"interact": "D-Down", "menu": "Back", "flask": "D-Up"}.get(action, action)
	var k: Array = KEYS.get(action, [])
	return OS.get_keycode_string(k[0]) if k.size() > 0 else action
