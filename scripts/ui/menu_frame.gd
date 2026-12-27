class_name MenuFrame
extends ColorRect
## The stone doorway around every in-game menu, built from the same stone and lights as the title screen.
## Menus sets the rectangles; the shader draws them.

const DIR := "res://assets/menu/"
const JAMB := 34.0

static var _art := {}          ## small, so it stays loaded once a menu has been opened

var _mat := ShaderMaterial.new()
var _t := 40.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_mat.shader = load("res://shaders/menu_frame.gdshader")
	for n: String in ["stone", "hall"]:
		if not _art.has(n): _art[n] = DoorTitle.picture(DIR + n + ".jpg")
		_mat.set_shader_parameter(n + "_tex", _art[n])
	material = _mat


## `door` is the opening the menu stands in. With a wall it runs off the bottom of the screen, without one it stands on a step.
func shape(lintel: Rect2, door: Rect2, wall: bool, hush: float) -> void:
	var v := get_viewport_rect().size
	_mat.set_shader_parameter("size", v)
	_mat.set_shader_parameter("lintel", _corners(lintel))
	_mat.set_shader_parameter("door", _corners(door))
	_mat.set_shader_parameter("jamb", JAMB)
	_mat.set_shader_parameter("sill", 0.0 if wall else 18.0)
	_mat.set_shader_parameter("wall", 1.0 if wall else 0.0)
	_mat.set_shader_parameter("hush", hush)


## Where the glowing name is, so its light falls on the stone around it.
func name_at(mid: Vector2, wide: float, tall: float) -> void:
	_mat.set_shader_parameter("name_at", Vector4(mid.x, mid.y, wide * 0.5, tall * 0.35))


func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	_t += dt
	_mat.set_shader_parameter("time_s", _t)


static func _corners(r: Rect2) -> Vector4:
	return Vector4(r.position.x, r.position.y, r.end.x, r.end.y)
