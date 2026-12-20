## One square cell in the backpack grid or the quick bar. Supports drag and drop.
## The HUD decides what a drop means (FarmHUD._on_slot_drop).
class_name ItemSlot
extends PanelContainer

signal dropped(target: ItemSlot, data: Dictionary)
signal clicked(slot: ItemSlot, button: int)

var area := "bag"   ## "bag" or "bar"
var index := 0
var key := ""       ## inventory key, "" = empty

var _icon: Control
var _count: Label
var _num: Label
var _name: Label


func setup(p_area: String, p_index: int, size_px: float, show_name: bool) -> void:
	area = p_area
	index = p_index
	custom_minimum_size = Vector2(size_px, size_px + (22 if show_name else 0))
	mouse_filter = Control.MOUSE_FILTER_STOP
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	_icon = Control.new()
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.position = Vector2(size_px * 0.12, size_px * 0.1)
	_icon.size = Vector2(size_px * 0.76, size_px * 0.76) - Vector2(12, 12)
	box.add_child(_icon)
	_count = _mk_label(16)
	_count.position = Vector2(size_px - 60, 0)
	_count.size = Vector2(40, 22)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(_count)
	if area == "bar":
		_num = _mk_label(16)
		_num.position = Vector2(-6, -8)
		_num.text = str(index + 1)
		box.add_child(_num)
	if show_name:
		_name = _mk_label(15)
		_name.position = Vector2(-8, size_px - 12)
		_name.size = Vector2(size_px, 22)
		_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_name.clip_text = true
		box.add_child(_name)


func show_item(k: String, amount: int, selected: bool, style: StyleBox, label: String, icon: Variant) -> void:
	key = k
	add_theme_stylebox_override("panel", style)
	for c in _icon.get_children():
		c.queue_free()
	_count.text = ""
	if _name:
		_name.text = label
	tooltip_text = label
	if k == "":
		return
	var faded := amount <= 0
	if icon is Texture2D:
		var tr_ := TextureRect.new()
		tr_.texture = icon
		tr_.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr_.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr_.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr_.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_icon.add_child(tr_)
	else:
		var p := Panel.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = icon if icon is Color else Color.WHITE
		sb.set_corner_radius_all(12)
		sb.border_color = Color(0.4, 0.27, 0.2, 0.5)
		sb.set_border_width_all(2)
		p.add_theme_stylebox_override("panel", sb)
		p.set_anchors_preset(Control.PRESET_FULL_RECT)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_icon.add_child(p)
	_icon.modulate.a = 0.35 if faded else 1.0
	if amount > 1 or faded:
		_count.text = "×%d" % amount


func _mk_label(size: int) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(0.4, 0.27, 0.2))
	l.add_theme_color_override("font_outline_color", Color(1, 0.97, 0.9))
	l.add_theme_constant_override("outline_size", 4)
	return l


func _get_drag_data(_at: Vector2) -> Variant:
	if key == "":
		return null
	var prev := duplicate(0) as Control
	prev.modulate.a = 0.8
	var holder := Control.new()
	holder.add_child(prev)
	prev.position = -custom_minimum_size * 0.5
	set_drag_preview(holder)
	return {"farm_item": true, "area": area, "index": index, "key": key}


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.get("farm_item", false)


func _drop_data(_at: Vector2, data: Variant) -> void:
	dropped.emit(self, data)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		clicked.emit(self, e.button_index)
