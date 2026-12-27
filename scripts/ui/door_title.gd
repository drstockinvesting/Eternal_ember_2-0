class_name DoorTitle
extends Control
## Title screen and main menu: a sealed stone door with the ember shard set in it and the name cut into the lintel.
## Opens on "Tap to start"; a tap wakes the seal, the door parts, and the menu stands in the doorway.
## Menus owns it: it is made when the title opens and freed when play starts, so its art leaves memory.

signal menu_opened

const DIR := "res://assets/title/"
const RISE := 3.3            ## seconds from the tap to the open door
const SHOW := 0.86           ## how far through that the menu starts to appear
const HALF_NAME := 0.955     ## half the width the carved name needs, in screen heights

var quiet := false:          ## true while Settings or How to fight is open over the door
	set(v):
		quiet = v
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED if quiet else SubViewport.UPDATE_ALWAYS     # it is out of sight
		_menu.visible = _m > SHOW and not quiet
var entries: Array = []      ## [text, small text, Callable, text that asks for a second tap]

var _view := SubViewport.new()
var _pic := ColorRect.new()
var _mat := ShaderMaterial.new()
var _show := TextureRect.new()
var _tap := Label.new()
var _menu := Control.new()
var _items: Array[MenuEntry] = []
var _open := false
var _m := 0.0
var _t := 12.0
var _fit := 1.0
var _scale := 1.0
var _slow := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	_mat.shader = load("res://shaders/door_title.gdshader")
	for n: String in ["leaf.jpg", "frame.jpg", "hall.jpg", "mask.png"]:
		_mat.set_shader_parameter(n.get_basename() + "_tex", picture(DIR + n))
	# drawn into its own picture so slower phones can draw it smaller; the text stays sharp
	_pic.material = _mat
	_pic.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.add_child(_pic)
	add_child(_view)
	_show.texture = _view.get_texture()
	_show.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_show.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_show.stretch_mode = TextureRect.STRETCH_SCALE
	_show.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_show)
	_tap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tap.mouse_filter = MOUSE_FILTER_IGNORE
	_tap.modulate.a = 0.0
	add_child(_tap)
	_menu.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_menu.mouse_filter = MOUSE_FILTER_IGNORE
	_menu.visible = false
	_menu.modulate.a = 0.0
	add_child(_menu)
	get_tree().root.disable_3d = true       # nothing of the world shows behind the door
	resized.connect(_layout)
	Controls.device_changed.connect(_layout)
	_layout()


func _exit_tree() -> void:
	get_tree().root.disable_3d = false


## The art is kept as the original small files: lossy import formats would smear the packed light channels.
static func picture(path: String) -> ImageTexture:
	var b := FileAccess.get_file_as_bytes(path)
	var im := Image.new()
	var err := im.load_png_from_buffer(b) if path.ends_with(".png") else im.load_jpg_from_buffer(b)
	if err != OK:
		push_error("Menu art missing: " + path)
		im = Image.create(4, 4, false, Image.FORMAT_RGBA8)
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)


# --- text -----------------------------------------------------------------------------------
func _layout() -> void:
	if size.y < 1.0: return
	var u := size.y / 100.0                 # one hundredth of the screen height
	var safe := Ui.safe_margins(size)
	_fit = minf(1.0, size.x / size.y * 0.5 / HALF_NAME)
	_mat.set_shader_parameter("fit", _fit)
	_tap.text = "Tap to start" if Controls.touch else "Press any button"
	MenuEntry.style(_tap, 4.7 * u, 0.16, MenuEntry.TEXT)
	_tap.position = Vector2(0, size.y - maxf(12.0 * u, safe.w + 7.5 * u))
	_tap.size = Vector2(size.x, 7.0 * u)
	_build(u, safe)
	_resize_view()


func _build(u: float, safe: Vector4) -> void:
	var had := _items.find_custom(func(e: MenuEntry) -> bool: return e.has_focus())
	for c in _menu.get_children():
		_menu.remove_child(c)
		c.queue_free()
	_items.clear()
	# one column in the doorway, closer together when there are more entries or less room
	var top := (50.0 - 11.0 * _fit) * u
	var room := size.y - maxf(4.0 * u, safe.w + 1.0 * u) - top
	var k := minf(1.0, room / ((17.0 + 12.2 * (entries.size() - 1)) * u))
	for i in entries.size():
		var e := MenuEntry.new()
		e.setup(entries[i], u, i == 0, (17.0 if i == 0 else 12.2) * u * k)
		_menu.add_child(e)
		e.resized_words.connect(func() -> void: e.position.x = (size.x - e.size.x) * 0.5)
		e.position = Vector2((size.x - e.size.x) * 0.5, top)
		top += e.size.y
		_items.append(e)
	if _items.is_empty(): return
	MenuEntry.ring(_items)
	_mark(maxi(had, 0))
	if had >= 0 or (_open and not Controls.touch): _items[maxi(had, 0)].grab_focus.call_deferred()


func _mark(i: int) -> void:
	for k in _items.size(): _items[k].lit = k == i


## Entries changed (a save was erased, or the title is opened again).
func set_entries(a: Array) -> void:
	entries = a
	if is_inside_tree(): _layout()


# --- flow -----------------------------------------------------------------------------------
func open_menu(at_once := false) -> void:
	if _open: return
	_open = true
	if at_once: _m = 1.0
	else: Sfx.play("ignite", -8.0)
	if not Controls.touch and not _items.is_empty(): _items[0].grab_focus.call_deferred()
	menu_opened.emit()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and not _open:
		accept_event()
		open_menu()


func _unhandled_input(event: InputEvent) -> void:
	if _open or not is_visible_in_tree(): return
	if (event is InputEventKey or event is InputEventJoypadButton) and event.is_pressed() and not event.is_echo():
		get_viewport().set_input_as_handled()
		open_menu()


func _process(dt: float) -> void:
	_t += dt
	_m = clampf(_m + (dt / RISE if _open else 0.0), 0.0, 1.0)
	_mat.set_shader_parameter("time_s", _t)
	_mat.set_shader_parameter("menu", _m)
	_mat.set_shader_parameter("pulse", 1.0 + 0.13 * sin(_t * 1.25) + 0.05 * sin(_t * 3.7 + 1.0) + (0.5 * sin(PI * _m) if _m < 1.0 else 0.0))
	# the prompt breathes: 3.4 seconds from dark to dark
	_tap.modulate.a = move_toward(_tap.modulate.a, 0.0, dt * 4.0) if _open else (0.5 - 0.5 * cos((_t - 12.0) * TAU / 3.4)) * 0.92
	_menu.modulate.a = smoothstep(SHOW, 1.0, _m)
	_menu.visible = _m > SHOW and not quiet
	_pace(dt)


# --- drawing size: full on fast devices, smaller steps when frames run late --------------------
func _resize_view() -> void:
	var px := Vector2(get_window().size) * size / get_viewport_rect().size
	var cap: float = [1100.0, 1700.0, 2130.0][int(Game.setting("quality"))]
	var k := minf(1.0, cap / maxf(px.x, 1.0)) * _scale
	_view.size = Vector2i((px * k).round()).max(Vector2i(16, 16))
	_mat.set_shader_parameter("res", Vector2(_view.size))


func _pace(dt: float) -> void:
	_slow = clampf(_slow + (1.0 if dt > 0.022 else -0.5), 0.0, 40.0)
	if _slow >= 40.0 and _scale > 0.45 and _t > 14.0:
		_slow = 0.0
		_scale *= 0.82
		_resize_view()
