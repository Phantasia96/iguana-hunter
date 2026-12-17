# 介面：數據列、管理選單、對話、小知識、結局、設定
class_name UI
extends CanvasLayer

signal bought                      # 買了升級
signal sell_pressed
signal started
signal menu_changed
signal end_continue
signal new_game
signal quality_changed

const LIME := Color("9be15d")
const GOLDC := Color("f3c534")
const INK := Color("eef6e6")
const MUT := Color("a9c49f")
const PAN := Color(0.063, 0.157, 0.094, 0.93)
const PAN2 := Color("1c4128")
const LINE := Color("2e5c3a")
const ACC := Color("ff8a2b")

var font_r: FontFile
var font_b: FontFile
var theme_: Theme
var root: Control

var lbl := {}
var prog_bar: ProgressBar
var cross: Control
var title_ov: Control
var pause_ov: Control
var menu_ov: Control
var menu_list: VBoxContainer
var menu_tabs: Array = []
var tab := "player"
var prompt_lbl: Label
var dlg: PanelContainer
var dlg_name: Label
var dlg_text: Label
var dlg_ava: Label
var dlg_ava_bg: PanelContainer
var veil: ColorRect
var veil_text: Label
var tip_box: PanelContainer
var tip_t: Label
var tip_x: Label
var tip_timer := 0.0
var toast_box: VBoxContainer
var end_ov: Control
var end_grid: GridContainer
var set_ov: Control
var set_btn := {}
var sig := ""

var dq: Dictionary = {}     # 目前播放中的對話
var menu_open := false
var settings_open := false
var end_open := false

func _ready() -> void:
	font_r = load("res://fonts/NotoSansTC_400Regular.ttf")
	font_b = load("res://fonts/NotoSansTC_900Black.ttf")
	_make_theme()
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = theme_
	add_child(root)
	_build_hud()
	_build_menu()
	_build_dialog()
	_build_tip()
	_build_end()
	_build_settings()
	_build_title()
	toast_box = VBoxContainer.new()
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	toast_box.position = Vector2(-434, 14)
	toast_box.custom_minimum_size = Vector2(420, 0)
	root.add_child(toast_box)

# ---------- 樣式 ----------
func sbox(bg: Color, radius := 14, border := Color(0, 0, 0, 0), bw := 0, pad := 12) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_content_margin_all(pad)
	return s

func _make_theme() -> void:
	theme_ = Theme.new()
	theme_.default_font = font_r
	theme_.default_font_size = 17
	theme_.set_color("font_color", "Label", INK)
	theme_.set_stylebox("panel", "PanelContainer", sbox(PAN, 14, LINE, 1, 12))
	var bn = sbox(PAN2, 10, LINE, 1, 10)
	var bh = sbox(PAN2.lightened(0.08), 10, LIME, 1, 10)
	var bd = sbox(PAN2, 10, LINE, 1, 10)
	bd.bg_color.a = 0.5
	theme_.set_stylebox("normal", "Button", bn)
	theme_.set_stylebox("hover", "Button", bh)
	theme_.set_stylebox("pressed", "Button", bh)
	theme_.set_stylebox("disabled", "Button", bd)
	theme_.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme_.set_color("font_color", "Button", INK)
	theme_.set_color("font_hover_color", "Button", INK)
	theme_.set_color("font_pressed_color", "Button", INK)
	theme_.set_color("font_disabled_color", "Button", MUT)
	var bg = sbox(Color(1, 1, 1, 0.15), 5, Color(0, 0, 0, 0), 0, 0)
	var fg = sbox(ACC, 5, Color(0, 0, 0, 0), 0, 0)
	theme_.set_stylebox("background", "ProgressBar", bg)
	theme_.set_stylebox("fill", "ProgressBar", fg)

func label(t: String, size := 17, col := INK, bold := false) -> Label:
	var l = Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if bold:
		l.add_theme_font_override("font", font_b)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func button(t: String, cb: Callable, primary := false) -> Button:
	var b = Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 44)
	if primary:
		b.add_theme_stylebox_override("normal", sbox(ACC, 12, Color(0, 0, 0, 0), 0, 12))
		b.add_theme_stylebox_override("hover", sbox(ACC.lightened(0.1), 12, Color(0, 0, 0, 0), 0, 12))
		b.add_theme_stylebox_override("pressed", sbox(ACC.darkened(0.1), 12, Color(0, 0, 0, 0), 0, 12))
		b.add_theme_color_override("font_color", Color("2b1200"))
		b.add_theme_color_override("font_hover_color", Color("2b1200"))
		b.add_theme_font_override("font", font_b)
	b.pressed.connect(cb)
	return b

func panel(bg := PAN) -> PanelContainer:
	var p = PanelContainer.new()
	p.add_theme_stylebox_override("panel", sbox(bg, 14, LINE, 1, 12))
	return p

func overlay(alpha := 0.6) -> ColorRect:
	var c = ColorRect.new()
	c.color = Color(0.024, 0.07, 0.04, alpha)
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.visible = false
	root.add_child(c)
	return c

func center(parent: Control, child: Control) -> void:
	var cc = CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(child)
	parent.add_child(cc)

# ---------- 畫面上方的數據 ----------
func _stat(parent: Control, key: String, title: String, big := false) -> void:
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	v.add_child(label(title, 13, MUT))
	var b = label("0", 30 if big else 21, GOLDC if big else INK, true)
	v.add_child(b)
	lbl[key] = b
	parent.add_child(v)

func _build_hud() -> void:
	var top = HBoxContainer.new()
	top.position = Vector2(14, 14)
	top.add_theme_constant_override("separation", 10)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	var p1 = panel()
	var v1 = VBoxContainer.new()
	v1.add_theme_constant_override("separation", -4)
	v1.add_child(label("綠鬣蜥獵人", 26, LIME, true))
	lbl.where = label("", 14, MUT)
	v1.add_child(lbl.where)
	p1.add_child(v1)
	top.add_child(p1)
	var p2 = panel()
	var h2 = HBoxContainer.new()
	h2.add_theme_constant_override("separation", 26)
	_stat(h2, "m", "金錢", true)
	_stat(h2, "h", "手上")
	_stat(h2, "t", "貨車")
	_stat(h2, "p", "收購價")
	p2.add_child(h2)
	top.add_child(p2)
	var p3 = panel()
	var v3 = VBoxContainer.new()
	v3.custom_minimum_size = Vector2(230, 0)
	lbl.pname = label("目標：移除 100 萬隻", 13, MUT)
	v3.add_child(lbl.pname)
	lbl.pnum = label("0", 21, INK, true)
	v3.add_child(lbl.pnum)
	prog_bar = ProgressBar.new()
	prog_bar.show_percentage = false
	prog_bar.custom_minimum_size = Vector2(0, 8)
	prog_bar.max_value = 1.0
	prog_bar.step = 0.0001
	v3.add_child(prog_bar)
	p3.add_child(v3)
	top.add_child(p3)
	for p in [p1, p2, p3]:
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var keys = label("[W][A][S][D] 移動　[Shift] 衝刺　[Space] 跳　[左鍵] 揮網　[F] 出售貨車　[Tab] 選單　[Esc] 暫停", 14, Color(1, 1, 1, 0.9))
	keys.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	keys.add_theme_constant_override("outline_size", 5)
	keys.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	keys.position = Vector2(14, -36)
	root.add_child(keys)
	prompt_lbl = label("", 22, Color.WHITE, true)
	prompt_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	prompt_lbl.add_theme_constant_override("outline_size", 8)
	prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_lbl.anchor_left = 0.0; prompt_lbl.anchor_right = 1.0
	prompt_lbl.offset_left = 0; prompt_lbl.offset_right = 0
	prompt_lbl.offset_top = -130; prompt_lbl.offset_bottom = -90
	prompt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(prompt_lbl)
	cross = Control.new()
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for r in [Rect2(-1, -9, 2, 18), Rect2(-9, -1, 18, 2)]:
		var c = ColorRect.new()
		c.color = Color(1, 1, 1, 0.9)
		c.position = r.position
		c.size = r.size
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cross.add_child(c)
	root.add_child(cross)

# ---------- 標題、暫停 ----------
func _build_title() -> void:
	title_ov = overlay(0.55)
	title_ov.visible = true
	var v = VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 16)
	var t = label("綠鬣蜥獵人", 92, LIME, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	t.add_theme_constant_override("shadow_offset_y", 6)
	v.add_child(t)
	var d = label("走進南台灣的河谷，揮網抓綠鬣蜥、裝上貨車、賣掉換裝備。目標：移除 100 萬隻。", 20, Color("e8f3df"))
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(d)
	var bx = CenterContainer.new()
	var b = button("開始遊戲", func(): started.emit(), true)
	b.custom_minimum_size = Vector2(280, 60)
	b.add_theme_font_size_override("font_size", 22)
	bx.add_child(b)
	v.add_child(bx)
	var bx2 = CenterContainer.new()
	var b2 = button("設定", open_settings)
	b2.custom_minimum_size = Vector2(160, 44)
	bx2.add_child(b2)
	v.add_child(bx2)
	center(title_ov, v)
	pause_ov = overlay(0.45)
	var pl = label("暫停中，點擊畫面繼續", 30, INK, true)
	center(pause_ov, pl)

# ---------- 管理選單 ----------
func _build_menu() -> void:
	menu_ov = overlay(0.55)
	var p = panel()
	p.custom_minimum_size = Vector2(620, 720)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	var hd = HBoxContainer.new()
	var ht = label("管理選單", 24, INK, true)
	ht.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hd.add_child(ht)
	hd.add_child(button("設定", open_settings))
	hd.add_child(button("回到遊戲（Tab）", func(): set_menu(false)))
	v.add_child(hd)
	var tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	for t in [["player", "玩家"], ["dog", "狗狗"], ["breed", "綠鬣蜥"], ["area", "地區"], ["story", "故事"], ["ach", "成就"]]:
		var b = button(t[1], func(): tab = t[0]; build_menu())
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.set_meta("t", t[0])
		tabs.add_child(b)
		menu_tabs.append(b)
	v.add_child(tabs)
	var sc = ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu_list = VBoxContainer.new()
	menu_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_list.add_theme_constant_override("separation", 8)
	sc.add_child(menu_list)
	v.add_child(sc)
	p.add_child(v)
	center(menu_ov, p)

func set_menu(on: bool) -> void:
	menu_open = on
	menu_ov.visible = on
	if on:
		build_menu()
	menu_changed.emit()

func _item(title: String, desc: Array, right: String, enabled: bool, cb = null, sub := "", cost := -1.0) -> Control:
	var b = Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 64)
	b.disabled = not enabled
	var h = HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 14; h.offset_right = -14; h.offset_top = 8; h.offset_bottom = -8
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l = VBoxContainer.new()
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_constant_override("separation", 0)
	l.add_child(label(title, 17, INK, true))
	for d in desc:
		l.add_child(label(d, 13, MUT))
	h.add_child(l)
	var r = VBoxContainer.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	if right != "":
		var rl = label(right, 18, GOLDC, true)
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		r.add_child(rl)
	if sub != "":
		var sl = label(sub, 13, MUT)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		r.add_child(sl)
	h.add_child(r)
	b.add_child(h)
	if cb:
		b.pressed.connect(cb)
	if cost >= 0.0:
		b.set_meta("c", cost)
	b.custom_minimum_size.y = 40 + 20 * desc.size()
	return b

func _sig() -> String:
	var parts = [tab, G.s.area, G.s.ach.size(), G.s.log.size(), G.s.tips.size(), G.s.done, str(G.s.lv)]
	if tab == "area":
		parts.append(int(G.s.removed / 100))
	return str(parts)

# 升級說明：目前 → 下一級
func _udesc(u: Dictionary) -> String:
	var l = G.lv(u.id)
	match u.id:
		"hand": return "手上可以拿 %d 隻 → %d 隻（一群算一隻）" % [3 + 2 * l, 3 + 2 * (l + 1)]
		"spd": return "移動速度 +%d%% → +%d%%" % [10 * l, 10 * (l + 1)]
		"net": return "一次揮網最多抓 %d 隻 → %d 隻，範圍變大" % [1 + l, 2 + l]
		"truck": return "貨車可以裝 %s 隻 → %s 隻" % [G.fmt(floorf(20.0 * pow(1.8, l))), G.fmt(floorf(20.0 * pow(1.8, l + 1)))]
		"price": return "收購價 ×%.2f → ×%.2f" % [pow(1.25, l), pow(1.25, l + 1)]
		"bait": return "綠鬣蜥出現得更快、場上更多（目前 %d 隻上限）" % (22 + 4 * l + 2 * G.lv("dogs"))
		"auto": return "貨車裝滿時自動出售，不用跑回來；離線時也會自動賣"
		"dogs": return "目前有 %d 隻狗狗，會自動抓綠鬣蜥送回貨車" % l
		"dspd": return "狗狗速度 +%d%% → +%d%%" % [12 * l, 12 * (l + 1)]
		"carry": return "狗狗一趟叼 %d 隻 → %d 隻再回貨車" % [1 + l, 2 + l]
		"nose": return "搜尋範圍 %d 公尺 → %d 公尺，找得更快" % [22 + 8 * l, 30 + 8 * l]
		"b1": return "開始出現成蜥，每隻 4 元"
		"b2": return "開始出現橘色雄蜥，每隻 15 元，要揮 2 下"
		"b3": return "開始出現巨蜥，每隻 60 元，要揮 3 下"
		"group": return "綠鬣蜥成群出現：一群最多 %d 隻 → %d 隻" % [D.GROUP[mini(l, 8)], D.GROUP[mini(l + 1, 8)]]
	return ""

func _upg_list(L: Array) -> void:
	for u in L:
		if u.has("need") and G.lv(u.need) <= 0:
			continue
		var l = G.lv(u.id)
		var title = u.n + ("" if u.max == 1 else "　Lv %d / %d" % [l, u.max])
		if G.maxed(u):
			menu_list.add_child(_item(title, [_udesc(u).split(" → ")[0] if u.max > 1 else _udesc(u)], "已完成", false))
			continue
		var c = G.cost(u)
		menu_list.add_child(_item(title, [_udesc(u)], G.fmt(c) + " 元", G.s.m >= c, func(): _buy(u), "", c))

func build_menu() -> void:
	sig = _sig()
	for b in menu_tabs:
		var on: bool = b.get_meta("t") == tab
		b.add_theme_stylebox_override("normal", sbox(LIME if on else PAN2, 10, LINE, 1, 10))
		b.add_theme_color_override("font_color", Color("13300f") if on else INK)
	for c in menu_list.get_children():
		c.queue_free()
	match tab:
		"player":
			menu_list.add_child(label("阿德師的裝備店：讓你抓得更多、跑得更快、賣得更好", 14, MUT))
			_upg_list(D.PUP)
		"dog":
			menu_list.add_child(label("阿傑的訓犬場：狗狗會自己抓綠鬣蜥，送回貨車", 14, MUT))
			var L = [D.DUP[0]]
			if G.lv("dogs") > 0:
				L = D.DUP
			_upg_list(L)
		"breed":
			menu_list.add_child(label("小芸的研究室：解鎖更值錢的綠鬣蜥，讓牠們成群出現", 14, MUT))
			for t in D.TYPES:
				var ok = G.unlocked(t)
				if ok:
					menu_list.add_child(_item(t.n + "　已出現", ["每隻 %s 元（含目前收購價倍率 %s 元）" % [G.fmt(t.v), G.fmt(t.v * G.m.price)]], "", false))
			for u in D.BUP:
				if u.id.begins_with("b") and G.lv(u.id) > 0:
					continue
				if u.id == "b2" and G.lv("b1") == 0:
					continue
				if u.id == "b3" and G.lv("b2") == 0:
					continue
				_upg_list([u])
		"area":
			for i in D.AREAS.size():
				var a = D.AREAS[i]
				if i < G.s.area:
					menu_list.add_child(_item(a.n + "　已完成", ["收購價 ×%s" % G.fmt(a.b)], "", false))
				elif i == G.s.area:
					var nx = D.AREAS[i + 1].at if i + 1 < D.AREAS.size() else D.GOAL
					menu_list.add_child(_item(a.n + "　進行中", ["收購價 ×%s" % G.fmt(a.b), "累計移除 %s / %s 隻後前往下一站" % [G.fmt(G.s.removed), G.fmt(nx)]], "", true))
				else:
					menu_list.add_child(_item("？？？", ["累計移除 %s 隻後解鎖" % G.fmt(a.at)], "", false))
		"story":
			menu_list.add_child(label("劇情", 14, MUT))
			if G.s.log.is_empty():
				menu_list.add_child(label("還沒有任何劇情。", 15, MUT))
			var lg: Array = G.s.log.duplicate()
			lg.reverse()
			for id in lg:
				for st in D.STORY:
					if st.id == id:
						var first: Array = st.l[0]
						menu_list.add_child(_item(st.t, [D.CH[first[0]].n + "：" + str(first[1]).substr(0, 30) + "…"], "", true, func(): set_menu(false); say(st.l), "重看"))
			var got = []
			for tp in D.TIPS:
				if G.s.tips.has(tp.id):
					got.append(tp)
			menu_list.add_child(label("綠鬣蜥小知識 %d / %d" % [got.size(), D.TIPS.size()], 14, MUT))
			for tp in got:
				var p = panel(PAN2)
				var v = VBoxContainer.new()
				v.add_child(label(tp.t, 17, INK, true))
				var x = label(tp.x, 14, MUT)
				x.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				v.add_child(x)
				p.add_child(v)
				menu_list.add_child(p)
		"ach":
			menu_list.add_child(label("已達成 %d / %d，每個成就讓收購價 +2%%" % [G.s.ach.size(), D.ACH.size()], 14, MUT))
			var gr = GridContainer.new()
			gr.columns = 2
			gr.add_theme_constant_override("h_separation", 8)
			gr.add_theme_constant_override("v_separation", 8)
			for i in D.ACH.size():
				var got: bool = G.s.ach.has(str(i))
				var p = panel(PAN2)
				p.add_theme_stylebox_override("panel", sbox(PAN2, 10, GOLDC if got else LINE, 1, 10))
				p.custom_minimum_size = Vector2(270, 0)
				var v = VBoxContainer.new()
				v.add_child(label(D.ACH[i].n, 16, GOLDC if got else MUT, true))
				v.add_child(label(D.ACH[i].d, 13, INK if got else MUT))
				p.add_child(v)
				gr.add_child(p)
			menu_list.add_child(gr)

func _buy(u: Dictionary) -> void:
	if not G.buy(u):
		return
	bought.emit()
	toast("購得「%s」" % u.n + ("" if u.max == 1 else " Lv %d" % G.lv(u.id)))
	build_menu()

func prompt(t: String) -> void:
	if prompt_lbl.text != t:
		prompt_lbl.text = t

# ---------- 對話 ----------
func _build_dialog() -> void:
	veil = overlay(0.92)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	veil.gui_input.connect(_click_adv)
	veil_text = label("", 30, INK)
	veil_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	veil_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	veil_text.custom_minimum_size = Vector2(760, 160)
	veil_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	center(veil, veil_text)
	var vh = label("點擊或按空白鍵繼續", 14, MUT)
	vh.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	vh.position = Vector2(-70, -48)
	veil.add_child(vh)
	var vs = button("跳過", skip_dialog)
	vs.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	vs.position = Vector2(-100, 18)
	vs.custom_minimum_size = Vector2(80, 44)
	veil.add_child(vs)

	dlg = PanelContainer.new()
	dlg.add_theme_stylebox_override("panel", sbox(Color(0.055, 0.133, 0.086, 0.96), 16, LIME, 2, 18))
	dlg.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dlg.custom_minimum_size = Vector2(780, 150)
	dlg.position = Vector2(-390, -180)
	dlg.visible = false
	dlg.mouse_filter = Control.MOUSE_FILTER_STOP
	dlg.gui_input.connect(_click_adv)
	var h = HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dlg_ava_bg = PanelContainer.new()
	dlg_ava_bg.custom_minimum_size = Vector2(72, 72)
	dlg_ava_bg.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	dlg_ava_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dlg_ava = label("", 30, Color.WHITE, true)
	dlg_ava.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dlg_ava.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dlg_ava_bg.add_child(dlg_ava)
	h.add_child(dlg_ava_bg)
	var v = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dlg_name = label("", 16, LIME, true)
	v.add_child(dlg_name)
	dlg_text = label("", 19, INK)
	dlg_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dlg_text.custom_minimum_size = Vector2(0, 66)
	v.add_child(dlg_text)
	var hint = label("點擊或按空白鍵繼續 ▸", 13, MUT)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(hint)
	h.add_child(v)
	dlg.add_child(h)
	root.add_child(dlg)
	var ds = button("跳過", skip_dialog)
	ds.custom_minimum_size = Vector2(80, 40)
	ds.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	ds.position = Vector2(310, -232)
	ds.visible = false
	ds.name = "dlg_skip"
	root.add_child(ds)

func dialog_active() -> bool:
	return not dq.is_empty()

func say(lines: Array, done := Callable()) -> void:
	dq = {lines=lines, i=0, done=done, shown=0.0}
	_show_line()
	menu_changed.emit()

func _show_line() -> void:
	var ln: Array = dq.lines[dq.i]
	var nar: bool = ln[0] == "nar"
	veil.visible = nar
	dlg.visible = not nar
	root.get_node("dlg_skip").visible = not nar
	var c = D.CH[ln[0]]
	var lab = veil_text if nar else dlg_text
	lab.text = ln[1]
	lab.visible_characters = 0
	dq.shown = 0.0
	dq.lab = lab
	if not nar:
		dlg_name.text = c.n
		dlg_ava.text = c.ch
		dlg_ava_bg.add_theme_stylebox_override("panel", sbox(c.c, 36, Color.WHITE, 3, 0))
	get_parent().sfx.play("type")

func advance() -> void:
	if dq.is_empty():
		return
	var lab: Label = dq.lab
	if lab.visible_characters >= 0 and lab.visible_characters < lab.text.length():
		lab.visible_characters = -1
		return
	dq.i += 1
	if dq.i >= dq.lines.size():
		_close_dialog()
	else:
		_show_line()

func skip_dialog() -> void:
	if not dq.is_empty():
		_close_dialog()

func _close_dialog() -> void:
	var done: Callable = dq.done
	dq = {}
	veil.visible = false
	dlg.visible = false
	root.get_node("dlg_skip").visible = false
	menu_changed.emit()
	if done.is_valid():
		done.call()

# ---------- 小知識 ----------
func _build_tip() -> void:
	tip_box = PanelContainer.new()
	tip_box.add_theme_stylebox_override("panel", sbox(Color("f6fbef"), 14, LIME, 0, 16))
	tip_box.position = Vector2(14, 120)
	tip_box.custom_minimum_size = Vector2(380, 0)
	tip_box.visible = false
	var v = VBoxContainer.new()
	var hh = HBoxContainer.new()
	var ht = label("綠鬣蜥小知識", 13, Color("4a7a3a"), true)
	ht.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hh.add_child(ht)
	hh.add_child(label("[Tab] 可在故事分頁複習", 12, Color("6a8a5a")))
	v.add_child(hh)
	tip_t = label("", 20, Color("12301a"), true)
	v.add_child(tip_t)
	tip_x = label("", 16, Color("12301a"))
	tip_x.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_x.custom_minimum_size = Vector2(348, 0)
	v.add_child(tip_x)
	tip_box.add_child(v)
	root.add_child(tip_box)

func show_tip(tp: Dictionary) -> void:
	tip_t.text = tp.t
	tip_x.text = tp.x
	tip_box.visible = true
	tip_box.reset_size()
	tip_timer = 16.0
	get_parent().sfx.play("tip")

func tip_visible() -> bool:
	return tip_box.visible

# ---------- 提示訊息 ----------
func toast(t: String) -> void:
	var p = PanelContainer.new()
	p.add_theme_stylebox_override("panel", sbox(Color("f6fbef"), 10, ACC, 0, 12))
	var l = label(t, 16, Color("12301a"))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.add_child(p)
	get_tree().create_timer(3.8).timeout.connect(p.queue_free)

# ---------- 結局 ----------
func _build_end() -> void:
	end_ov = overlay(0.85)
	var p = panel(Color("15321f"))
	p.custom_minimum_size = Vector2(520, 0)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.add_child(label("全劇終", 40, GOLDC, true))
	var d = label("一百萬隻綠鬣蜥都移除了。河岸、公園、果園、紅樹林和離島，都恢復了原本的樣子。", 16, INK)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(480, 0)
	v.add_child(d)
	end_grid = GridContainer.new()
	end_grid.columns = 2
	end_grid.add_theme_constant_override("h_separation", 8)
	end_grid.add_theme_constant_override("v_separation", 8)
	v.add_child(end_grid)
	v.add_child(button("繼續自由遊玩", func(): end_continue.emit(), true))
	v.add_child(button("開始新遊戲", func(): new_game.emit()))
	p.add_child(v)
	center(end_ov, p)

func show_end() -> void:
	for c in end_grid.get_children():
		c.queue_free()
	var rows = [["遊玩時間", G.fmt_time(G.s.play)], ["總共移除", G.fmt(G.s.removed) + " 隻"], ["親手揮網抓到", G.fmt(G.s.clicks) + " 次"], ["出售貨車", "%d 車" % G.s.sells], ["金色綠鬣蜥", "%d 隻" % G.s.gold], ["狗狗", "%d 隻" % G.lv("dogs")]]
	for r in rows:
		var p = panel(PAN2)
		p.custom_minimum_size = Vector2(236, 0)
		var v = VBoxContainer.new()
		v.add_child(label(r[0], 13, MUT))
		v.add_child(label(r[1], 20, INK, true))
		p.add_child(v)
		end_grid.add_child(p)
	end_open = true
	end_ov.visible = true
	menu_changed.emit()

func hide_end() -> void:
	end_open = false
	end_ov.visible = false
	menu_changed.emit()

# ---------- 設定 ----------
func _build_settings() -> void:
	set_ov = overlay(0.6)
	set_ov.z_index = 5
	var p = panel(Color("15321f"))
	p.custom_minimum_size = Vector2(440, 0)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.add_child(label("設定", 26, INK, true))
	var rows = [["snd", "音效"], ["hq", "高畫質（陰影、環境光遮蔽、泛光）"]]
	for r in rows:
		var h = HBoxContainer.new()
		var l = label(r[1], 16)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		var b = button("", _toggle_opt.bind(r[0]))
		b.custom_minimum_size = Vector2(90, 44)
		h.add_child(b)
		set_btn[r[0]] = b
		v.add_child(h)
	for r in [["sens", "滑鼠靈敏度", 0.3, 2.5], ["vol", "音量", 0.0, 1.0]]:
		var h = HBoxContainer.new()
		var l = label(r[1], 16)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		var sl = HSlider.new()
		sl.min_value = r[2]; sl.max_value = r[3]; sl.step = 0.05
		sl.custom_minimum_size = Vector2(200, 30)
		sl.focus_mode = Control.FOCUS_NONE
		sl.value_changed.connect(func(x): G.s.opt[r[0]] = x)
		h.add_child(sl)
		set_btn[r[0]] = sl
		v.add_child(h)
	var hint = label("進度會自動儲存。離開時獵人仍會繼續工作（最多 8 小時，效率減半）。", 13, MUT)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(400, 0)
	v.add_child(hint)
	wipe_btn = button("清除所有存檔", _wipe)
	v.add_child(wipe_btn)
	v.add_child(button("結束遊戲", func(): get_parent().quit_game()))
	v.add_child(button("關閉", close_settings, true))
	p.add_child(v)
	center(set_ov, p)

var wipe_btn: Button

func _toggle_opt(k: String) -> void:
	G.s.opt[k] = 0 if G.s.opt[k] else 1
	_set_labels()
	if k == "hq":
		quality_changed.emit()

func _wipe() -> void:
	if wipe_btn.has_meta("arm"):
		close_settings()
		new_game.emit()
		return
	wipe_btn.set_meta("arm", 1)
	wipe_btn.text = "再按一次，確定清除全部"
	get_tree().create_timer(4.0).timeout.connect(_unarm)

func _unarm() -> void:
	if is_instance_valid(wipe_btn) and wipe_btn.has_meta("arm"):
		wipe_btn.remove_meta("arm")
		wipe_btn.text = "清除所有存檔"

func _click_adv(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		advance()

func _set_labels() -> void:
	set_btn.snd.text = "開" if G.s.opt.snd else "關"
	set_btn.hq.text = "開" if G.s.opt.hq else "關"
	set_btn.sens.set_value_no_signal(float(G.s.opt.sens))
	set_btn.vol.set_value_no_signal(float(G.s.opt.get("vol", 0.8)))

func open_settings() -> void:
	_set_labels()
	settings_open = true
	set_ov.visible = true
	menu_changed.emit()

func close_settings() -> void:
	settings_open = false
	set_ov.visible = false
	menu_changed.emit()

# ---------- 每幀更新 ----------
func refresh(force := false) -> void:
	lbl.m.text = G.fmt(G.s.m)
	lbl.h.text = "%d / %d" % [G.s.hand.size(), G.m.hand]
	lbl.h.add_theme_color_override("font_color", ACC if G.s.hand.size() >= G.m.hand else INK)
	lbl.t.text = "%s / %s" % [G.fmt(float(G.s.truck.n)), G.fmt(G.m.truck)]
	lbl.t.add_theme_color_override("font_color", ACC if G.truck_full() else INK)
	lbl.p.text = "×" + G.fmt(G.m.price)
	var A = G.area()
	lbl.where.text = A.n
	lbl.pname.text = "目標：移除 100 萬隻" if not G.s.endless else "自由遊玩"
	lbl.pnum.text = "%s / 100萬" % G.fmt(G.s.removed)
	prog_bar.value = G.goal_frac()
	if menu_open:
		if force or _sig() != sig:
			build_menu()
		else:
			for b in menu_list.get_children():
				if b is Button and b.has_meta("c"):
					b.disabled = G.s.m < float(b.get_meta("c"))

func _process(dt: float) -> void:
	if not dq.is_empty():
		var lab: Label = dq.lab
		if lab.visible_characters >= 0:
			dq.shown += dt * 36.0
			lab.visible_characters = int(dq.shown)
			if lab.visible_characters >= lab.text.length():
				lab.visible_characters = -1
	if tip_box.visible:
		tip_timer -= dt
		if tip_timer <= 0:
			tip_box.visible = false
