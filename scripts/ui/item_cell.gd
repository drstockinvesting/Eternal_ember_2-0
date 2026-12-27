class_name ItemCell
extends Button
## Inventory square: rarity frame, picture of the item, +level, upgrade arrow, lock.

const ART := "res://assets/gear/%s.png"

static var _art := {}          # kept loaded: drawing alone does not hold on to a texture

var item := {}
var slot := ""
var better := false
var active := false
var selected := false


static func make(it: Dictionary, px: float, s: String, sel: bool) -> ItemCell:
	var c := ItemCell.new()
	c.item = it
	c.slot = s
	c.selected = sel
	c.custom_minimum_size = Vector2(px, px)
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# a socket cut in the stone, lit by what lies in it
	var col: Color = Loot.COLORS[it.rarity] if not it.is_empty() else Ui.SEAM
	var n := Ui.sb(Color(0.05, 0.035, 0.03, 0.9).lerp(Color(col, 0.9), 0.15 if not it.is_empty() else 0.0), Color(col, 0.75) if not it.is_empty() else col, 1, 4, 4)
	if sel:
		n.border_color = Ui.LIT
		n.set_border_width_all(2)
		n.shadow_color = Color(1.0, 0.48, 0.12, 0.38)
		n.shadow_size = 7
	var h: StyleBoxFlat = n.duplicate()
	h.bg_color = n.bg_color.lightened(0.08)
	if not sel and not it.is_empty(): h.border_color = col.lightened(0.3)
	c.add_theme_stylebox_override("normal", n)
	for k in ["hover", "pressed"]: c.add_theme_stylebox_override(k, h)
	return c


## Picture of an item on its own, for the details panel.
static func picture(it: Dictionary, px: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(px, px)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var glow := Ui.sb(Color(0.05, 0.035, 0.03, 0.9).lerp(Loot.COLORS[it.rarity], 0.13), Color(Loot.COLORS[it.rarity], 0.6), 1, 4, 4)
	c.draw.connect(func() -> void:
		c.draw_style_box(glow, Rect2(Vector2.ZERO, c.size))
		paint(c, it, Rect2(Vector2.ZERO, c.size).grow(-px * 0.05)))
	return c


static func art(id: String) -> Texture2D:
	if not _art.has(id): _art[id] = load(ART % id) if ResourceLoader.exists(ART % id) else null
	return _art[id]


## Draws the gear picture with the same rarity tints the hero wears it in (Player.refresh_gear).
static func paint(ci: CanvasItem, it: Dictionary, r: Rect2) -> void:
	var id := Loot.art_id(it)
	var col: Color = Loot.COLORS[it.rarity]
	var tex := art(id)
	if tex == null:
		Glyph.draw(ci, it.cls if it.slot == "weapon" else it.slot, r.get_center(), r.size.x * 0.3, col.lightened(0.15))
		return
	var tint := Color.WHITE
	if it.rarity >= Loot.RARE and it.slot in ["weapon", "helm"]: tint = Color.WHITE.lerp(col, 0.3 if it.slot == "weapon" else 0.45)
	ci.draw_texture_rect(tex, r, false, tint)
	var accent := art(id + "_accent")
	if accent == null: return
	# gems take the rarity colour, capes are dyed with it
	if it.slot != "chest": ci.draw_texture_rect(accent, r, false, col)
	elif it.rarity >= Loot.MAGIC: ci.draw_texture_rect(accent, r, false, col.lerp(Color.WHITE, 0.25))


static func icon(id: String, col: Color) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(52, 52)
	c.draw.connect(func() -> void: Glyph.draw(c, id, Vector2(26, 28), 19, col))
	return c


func _draw() -> void:
	var c := size * 0.5
	if item.is_empty():
		Glyph.draw(self, "sword" if slot.begins_with("weapon") else slot, c, size.x * 0.24, Color(1, 1, 1, 0.1))
		return
	paint(self, item, Rect2(Vector2.ZERO, size).grow(-size.x * 0.06))
	if item.plus > 0: _tag(Vector2(6, 20), "+%d" % item.plus, 17, Color.WHITE)
	_tag(Vector2(6, size.y - 7), str(item.ilvl), 14, Ui.TEXT)
	if better:
		var p := Vector2(size.x - 15, 15)
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -12), p + Vector2(12, 6.5), p + Vector2(-12, 6.5)]), Color(0.03, 0.02, 0.02, 0.85))
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -8), p + Vector2(8, 4), p + Vector2(-8, 4)]), Color(0.4, 1.0, 0.5))
	if item.fav:
		draw_circle(Vector2(size.x - 13, size.y - 13), 6.5, Color(0.03, 0.02, 0.02, 0.85))
		draw_circle(Vector2(size.x - 13, size.y - 13), 4.0, Color(1, 0.8, 0.4))
	if active: draw_rect(Rect2(8, size.y - 5, size.x - 16, 3), Ui.EMBER)


## Small text that stays readable on top of the picture.
func _tag(at: Vector2, text: String, px: int, col: Color) -> void:
	draw_string_outline(Ui.bold, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(0.03, 0.02, 0.02, 0.9))
	draw_string(Ui.bold, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
