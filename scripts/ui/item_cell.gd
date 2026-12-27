class_name ItemCell
extends Button
## Inventory square: rarity frame, vector icon, +level, upgrade arrow, lock.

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
	Glyph.draw(self, item.cls if item.slot == "weapon" else item.slot, c, size.x * 0.27, Loot.COLORS[item.rarity].lightened(0.15))
	if item.plus > 0: draw_string(Ui.bold, Vector2(6, 20), "+%d" % item.plus, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
	draw_string(Ui.body, Vector2(6, size.y - 7), str(item.ilvl), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Ui.DIM)
	if better:
		var p := Vector2(size.x - 15, 15)
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -8), p + Vector2(8, 4), p + Vector2(-8, 4)]), Color(0.4, 1.0, 0.5))
	if item.fav: draw_circle(Vector2(size.x - 13, size.y - 13), 4.0, Color(1, 0.8, 0.4))
	if active: draw_rect(Rect2(8, size.y - 5, size.x - 16, 3), Ui.EMBER)
