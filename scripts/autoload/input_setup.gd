extends Node
## Registers every input action in code so keyboard/mouse, gamepad and
## touch all feed the same action names. Touch controls press these
## same actions (see scripts/ui/touch_controls.gd).

const DEADZONE := 0.2


func _enter_tree() -> void:
	# Movement
	_axis("move_left", [KEY_A, KEY_LEFT], JOY_AXIS_LEFT_X, -1.0)
	_axis("move_right", [KEY_D, KEY_RIGHT], JOY_AXIS_LEFT_X, 1.0)
	_axis("move_forward", [KEY_W, KEY_UP], JOY_AXIS_LEFT_Y, -1.0)
	_axis("move_back", [KEY_S, KEY_DOWN], JOY_AXIS_LEFT_Y, 1.0)
	# Camera (gamepad right stick; mouse handled in camera rig)
	_axis("look_left", [], JOY_AXIS_RIGHT_X, -1.0)
	_axis("look_right", [], JOY_AXIS_RIGHT_X, 1.0)
	_axis("look_up", [], JOY_AXIS_RIGHT_Y, -1.0)
	_axis("look_down", [], JOY_AXIS_RIGHT_Y, 1.0)
	# Combat
	_button("attack_light", [KEY_J], [MOUSE_BUTTON_LEFT], [JOY_BUTTON_X])
	_button("attack_heavy", [KEY_K], [MOUSE_BUTTON_RIGHT], [JOY_BUTTON_Y])
	_button("dodge", [KEY_SPACE], [], [JOY_BUTTON_A])
	_button("block", [KEY_SHIFT, KEY_L], [], [JOY_BUTTON_LEFT_SHOULDER])
	_button("skill", [KEY_E], [], [JOY_BUTTON_RIGHT_SHOULDER])
	_button("lock_on", [KEY_F], [MOUSE_BUTTON_MIDDLE], [JOY_BUTTON_RIGHT_STICK])
	_button("lock_next", [KEY_Q], [], [JOY_BUTTON_DPAD_RIGHT])
	# Menus
	_button("inventory", [KEY_I, KEY_TAB], [], [JOY_BUTTON_BACK])
	_button("pause", [KEY_ESCAPE, KEY_P], [], [JOY_BUTTON_START])


func _ensure(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, DEADZONE)


func _button(action: String, keys: Array, mouse: Array, joy: Array) -> void:
	_ensure(action)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)
	# On phones, touches are also turned into mouse clicks for the UI, so mouse
	# buttons must not trigger attacks there.
	if OS.has_feature("mobile"):
		mouse = []
	for m in mouse:
		var e := InputEventMouseButton.new()
		e.button_index = m
		InputMap.action_add_event(action, e)
	for j in joy:
		var e := InputEventJoypadButton.new()
		e.button_index = j
		InputMap.action_add_event(action, e)


func _axis(action: String, keys: Array, axis: int, value: float) -> void:
	_ensure(action)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)
	var j := InputEventJoypadMotion.new()
	j.axis = axis
	j.axis_value = value
	InputMap.action_add_event(action, j)
