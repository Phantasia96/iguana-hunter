# Interact prompt + tool hotbar (1–5). Built in code so it has no art dependencies yet.
class_name PlayerHud
extends CanvasLayer

@export var player_path: NodePath = ^".."

var _player: FarmPlayer
var _prompt: Label
var _hint: Label
var _crosshair: Label
var _slots: Array[PanelContainer] = []
var _slot_labels: Array[Label] = []


func _ready() -> void:
	PlayerI18n.load_translations()  # children are ready before the player, so load here too
	_player = get_node(player_path)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_prompt = _label(26)
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.offset_top = -190; _prompt.offset_bottom = -150
	_prompt.offset_left = -300; _prompt.offset_right = 300
	root.add_child(_prompt)

	_hint = _label(22)
	_hint.text = "PLAYER_CLICK_TO_PLAY"
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_hint.offset_left = -300; _hint.offset_right = 300
	root.add_child(_hint)

	_crosshair = _label(26)
	_crosshair.text = "•"
	_crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_crosshair.offset_left = -20; _crosshair.offset_right = 20
	_crosshair.offset_top = -20; _crosshair.offset_bottom = 20
	_crosshair.visible = false
	root.add_child(_crosshair)

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.offset_top = -110; bar.offset_bottom = -24
	root.add_child(bar)
	_bar = bar
	for i in 5:
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(120, 80)
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		var num := _label(16); num.text = str(i + 1); num.modulate = Color(1, 1, 1, 0.7)
		var name := _label(18); name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(num); v.add_child(name)
		p.add_child(v)
		bar.add_child(p)
		_slots.append(p); _slot_labels.append(name)

	_player.target_changed.connect(_on_target)
	_player.view_changed.connect(func(fp): _crosshair.visible = fp)
	_player.held_tool_changed.connect(func(_t): _refresh_slots())
	_refresh_slots()
	_on_target(null, "")


var _bar: HBoxContainer

## Hide our prompt + hotbar when another HUD (e.g. the farm HUD) shows them instead.
func set_own_widgets_visible(on: bool) -> void:
	_own_visible = on
	_bar.visible = on
	_on_target(_player.target, _player.target_prompt)

var _own_visible := true


func _process(_d: float) -> void:
	_hint.visible = Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and _player.input_enabled


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _player:
		_refresh_slots()
		_on_target(_player.target, _player.target_prompt)


func _on_target(_t: Node3D, prompt: String) -> void:
	var lines: PackedStringArray = []
	if prompt != "":
		lines.append(tr("PLAYER_PROMPT") % prompt)
	if _player.target_tool_prompt != "":
		lines.append(tr("PLAYER_TOOL_PROMPT") % _player.target_tool_prompt)
	_prompt.text = "    ".join(lines)
	_prompt.visible = _own_visible and not lines.is_empty()


func _refresh_slots() -> void:
	for i in _slots.size():
		var id: String = _player.tools[i] if i < _player.tools.size() else ""
		_slot_labels[i].text = tr(PlayerI18n.tool_key(id if id != "" else "hand"))
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(14)
		sb.bg_color = Color(1, 0.96, 0.86, 0.92) if i == _player.slot else Color(0.2, 0.17, 0.15, 0.55)
		sb.border_color = Color(0.95, 0.65, 0.4)
		sb.set_border_width_all(4 if i == _player.slot else 0)
		_slots[i].add_theme_stylebox_override("panel", sb)
		_slot_labels[i].modulate = Color(0.3, 0.22, 0.18) if i == _player.slot else Color.WHITE


func _label(size: int) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0.15, 0.1, 0.08))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
