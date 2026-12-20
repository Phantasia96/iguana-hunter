## 農場介面：左上時間與錢、下方提示和工具列、右上小訊息、
## Tab 背包、商店、睡覺結算畫面。F2 切換中英文（測試用）。
## 主角線可以呼叫 set_prompt() / set_hotbar() 顯示自己的狀態。
class_name FarmHUD
extends CanvasLayer

const CREAM := Color(1.0, 0.97, 0.9, 0.94)
const BROWN := Color(0.4, 0.27, 0.2)
const PINK := Color(0.96, 0.62, 0.66)

var state: FarmState
var time_label: Label
var money_label: Label
var prompt_label: Label
var hotbar_box: HBoxContainer
var toast_box: VBoxContainer
var inv_panel: PanelContainer
var inv_list: GridContainer
var shop_panel: PanelContainer
var shop_list: VBoxContainer
var report_panel: PanelContainer
var report_label: RichTextLabel
var fade: ColorRect
var _hotbar: Array = []
var _selected := 0
var _last_report := {}

func _enter_tree() -> void:
	add_to_group("farm_hud")

func _ready() -> void:
	state = FarmState.find(self)
	_build()
	state.money_changed.connect(func(_m): _update_top())
	state.clock.time_changed.connect(func(_m): _update_top())
	state.toast.connect(show_toast)
	state.inventory.changed.connect(func(_k, _c): if inv_panel.visible: _fill_inventory())
	state.day_started.connect(_on_day_started)
	_update_top()

func _process(_d: float) -> void:
	_update_top()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_TAB:
				toggle_inventory()
				get_viewport().set_input_as_handled()
			KEY_ESCAPE:
				close_panels()
			KEY_F2:
				TranslationServer.set_locale("en" if TranslationServer.get_locale().begins_with("zh") else "zh_TW")

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and state:
		_update_top()
		set_hotbar(_hotbar, _selected)
		if inv_panel.visible: _fill_inventory()
		if shop_panel.visible: _fill_shop()
		if report_panel.visible: _show_report(_last_report)

func any_panel_open() -> bool:
	return inv_panel.visible or shop_panel.visible or report_panel.visible

# ---------- 公開給其他系統用 ----------

func set_prompt(text: String) -> void:
	prompt_label.text = text
	prompt_label.get_parent().visible = text != ""

func set_hotbar(tools: Array, selected: int) -> void:
	_hotbar = tools
	_selected = selected
	for c in hotbar_box.get_children():
		c.queue_free()
	for i in tools.size():
		var p := _panel(PINK.lightened(0.5) if i == selected else CREAM, 14)
		p.custom_minimum_size = Vector2(150, 0)
		var l := Label.new()
		var t: String = tools[i]
		var n := tr("TOOL_" + t.to_upper()) if not ":" in t else FarmData.display_name(t)
		if ":" in t:
			n += " ×%d" % state.inventory.count_base(t)
		l.text = "%d  %s" % [i + 1, n]
		l.add_theme_color_override("font_color", BROWN)
		l.add_theme_font_size_override("font_size", 20)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		p.add_child(l)
		hotbar_box.add_child(p)

func show_toast(text: String) -> void:
	var p := _panel(CREAM, 12)
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", BROWN)
	l.add_theme_font_size_override("font_size", 20)
	p.add_child(l)
	toast_box.add_child(p)
	while toast_box.get_child_count() > 5:
		toast_box.get_child(0).free()
	var tw := p.create_tween()
	tw.tween_interval(2.5)
	tw.tween_property(p, "modulate:a", 0.0, 0.6)
	tw.tween_callback(p.queue_free)

func toggle_inventory() -> void:
	var show := not inv_panel.visible
	close_panels()
	inv_panel.visible = show
	if show:
		_fill_inventory()

func open_shop() -> void:
	close_panels()
	shop_panel.visible = true
	_fill_shop()

func close_panels() -> void:
	inv_panel.visible = false
	shop_panel.visible = false
	report_panel.visible = false

# ---------- 內部 ----------

func _update_top() -> void:
	time_label.text = tr("HUD_DAY") % state.clock.day + "   " + state.clock.time_text()
	money_label.text = "$ %d" % state.money

func _fill_inventory() -> void:
	for c in inv_list.get_children():
		c.queue_free()
	var keys := state.inventory.keys_sorted()
	if keys.is_empty():
		inv_list.add_child(_label(tr("INV_EMPTY"), 22))
	for k in keys:
		var ic := TextureRect.new()
		ic.texture = FarmIcons.icon(k)
		ic.custom_minimum_size = Vector2(36, 36)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		inv_list.add_child(ic)
		inv_list.add_child(_label(FarmData.display_name(k), 22))
		inv_list.add_child(_label("×%d" % state.inventory.count(k), 22))
		var price := FarmData.sell_price(k)
		inv_list.add_child(_label(("$%d" % price) if FarmData.is_shippable(k) else "", 22))

func _fill_shop() -> void:
	for c in shop_list.get_children():
		c.queue_free()
	for k in state.shop_items:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var n := _label(FarmData.display_name(k), 22)
		n.custom_minimum_size.x = 260
		row.add_child(n)
		row.add_child(_label("$%d" % FarmData.item(k).get("buy", 0), 22))
		for amount in [1, 10]:
			var b := Button.new()
			b.text = tr("SHOP_BUY") % amount
			b.add_theme_font_size_override("font_size", 20)
			b.pressed.connect(func(): state.buy(k, amount))
			row.add_child(b)
		shop_list.add_child(row)
	# 其他系統（例如 farm/progression 的農場升級）可以在商店裡加自己的一區
	for sec in get_tree().get_nodes_in_group("farm_shop_section"):
		if sec.has_method("fill_shop"):
			sec.fill_shop(shop_list, self)

func _on_day_started(_day: int, report: Dictionary) -> void:
	_last_report = report
	fade.visible = true
	fade.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(0.6)
	tw.tween_property(fade, "modulate:a", 0.0, 0.8)
	tw.tween_callback(func(): fade.visible = false)
	close_panels()
	_show_report(report)

func _show_report(r: Dictionary) -> void:
	if r.is_empty():
		return
	var lines := PackedStringArray()
	lines.append("[font_size=34][b]" + (tr("REPORT_TITLE") % r.day) + "[/b][/font_size]")
	if r.passed_out:
		lines.append("[color=#c0505a]" + (tr("REPORT_PASSED_OUT") % r.fine) + "[/color]")
	lines.append(tr("REPORT_INCOME") % r.income)
	for k in r.shipped:
		lines.append("    %s ×%d   $%d" % [FarmData.display_name(k), r.shipped[k], FarmData.sell_price(k) * r.shipped[k]])
	if r.grown > 0:
		lines.append(tr("REPORT_GROWN") % r.grown)
	if r.ready_crops > 0:
		lines.append(tr("REPORT_READY") % r.ready_crops)
	for k in r.produced:
		lines.append(tr("REPORT_PRODUCED") % [FarmData.display_name(k), r.produced[k]])
	if r.hungry.size() > 0:
		lines.append("[color=#c0505a]" + (tr("REPORT_HUNGRY") % ", ".join(r.hungry)) + "[/color]")
	report_label.text = "\n".join(lines)
	report_panel.visible = true

func _label(t: String, size: int) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", BROWN)
	l.add_theme_font_size_override("font_size", size)
	return l

func _panel(col: Color, radius: int) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(10)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.border_color = Color(0.85, 0.72, 0.6)
	sb.set_border_width_all(3)
	sb.shadow_color = Color(0, 0, 0, 0.15)
	sb.shadow_size = 4
	p.add_theme_stylebox_override("panel", sb)
	return p

func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	# 左上：天數、時間、錢
	var top := _panel(CREAM, 18)
	top.position = Vector2(20, 20)
	var vb := VBoxContainer.new()
	top.add_child(vb)
	time_label = _label("", 28)
	money_label = _label("", 28)
	money_label.add_theme_color_override("font_color", Color(0.75, 0.5, 0.1))
	vb.add_child(time_label)
	vb.add_child(money_label)
	root.add_child(top)
	# 右上：小訊息
	toast_box = VBoxContainer.new()
	toast_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	toast_box.position = Vector2(-420, 20)
	toast_box.custom_minimum_size = Vector2(400, 0)
	toast_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast_box)
	# 下方：提示 + 工具列
	var bottom := VBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.position.y = -20
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.add_theme_constant_override("separation", 10)
	root.add_child(bottom)
	var pp := _panel(Color(0.3, 0.22, 0.18, 0.85), 16)
	pp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	prompt_label = _label("", 24)
	prompt_label.add_theme_color_override("font_color", Color(1, 0.97, 0.88))
	pp.add_child(prompt_label)
	pp.visible = false
	bottom.add_child(pp)
	hotbar_box = HBoxContainer.new()
	hotbar_box.add_theme_constant_override("separation", 8)
	hotbar_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bottom.add_child(hotbar_box)
	# 背包
	inv_panel = _center_panel(root, "INV_TITLE")
	inv_list = GridContainer.new()
	inv_list.columns = 4
	inv_list.add_theme_constant_override("h_separation", 18)
	inv_list.add_theme_constant_override("v_separation", 8)
	inv_panel.get_child(0).add_child(inv_list)
	# 商店
	shop_panel = _center_panel(root, "SHOP_TITLE")
	shop_list = VBoxContainer.new()
	shop_list.add_theme_constant_override("separation", 10)
	shop_panel.get_child(0).add_child(shop_list)
	# 睡覺結算
	report_panel = _center_panel(root, "")
	report_label = RichTextLabel.new()
	report_label.bbcode_enabled = true
	report_label.fit_content = true
	report_label.custom_minimum_size = Vector2(560, 0)
	report_label.add_theme_color_override("default_color", BROWN)
	report_label.add_theme_font_size_override("normal_font_size", 24)
	report_label.add_theme_font_size_override("bold_font_size", 34)
	report_panel.get_child(0).add_child(report_label)
	var ok := Button.new()
	ok.text = "OK"
	ok.add_theme_font_size_override("font_size", 24)
	ok.pressed.connect(close_panels)
	report_panel.get_child(0).add_child(ok)
	# 換日淡出
	fade = ColorRect.new()
	fade.color = Color(0.05, 0.04, 0.1)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.visible = false
	root.add_child(fade)

func _center_panel(root: Control, title_key: String) -> PanelContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	var p := _panel(CREAM, 24)
	p.visible = false
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	p.add_child(vb)
	if title_key != "":
		var t := _label(title_key, 32)  # Label 會自動翻譯 key
		t.set_meta("key", title_key)
		vb.add_child(t)
	center.add_child(p)
	return p
