# 主選單、暫停選單、設定、自動存檔（雞版本）
# 由 chicken_proto.gd 在直接執行場景時建立；測試和截圖時不會有。
extends CanvasLayer

const SAVE_PATH := "user://chicken_save.json"
const SETTINGS_PATH := "user://chicken_settings.cfg"
const AUTOSAVE_EVERY := 30.0
const FONT_BOLD := "res://fonts/NotoSansTC_900Black.ttf"
const BROWN := Color(0.29, 0.15, 0.06)
const BROWN_SOFT := Color(0.42, 0.26, 0.13)

const RES_AUTO := 0.45        # 解析度滑桿最左邊 = 自動

# 「新遊戲」會重新載入場景；這個旗子讓重新載入後直接開始，不再停在主選單
static var start_fresh := false

var game: Node
var state := "main"          # main / play / pause / ending
var fresh := true            # 這個場景還沒開始玩過（新遊戲不用重新載入）
var autosave_t := 0.0
var settings := {
	"master": 0.8, "music": 0.7, "sfx": 0.9, "sens": 1.0,
	"fullscreen": false, "bob": true, "low": false, "fps": false,
	"res": RES_AUTO, "paint": 0.0,
}

var dim: ColorRect
var title_box: Control
var main_box: VBoxContainer
var pause_box: Control
var settings_box: Control
var confirm_box: Control
var end_box: Control
var continue_btn: Button
var continue_info: Label
var endings_label: Label
var settings_back_to := "main"
var toast: Label
var fps_label: Label
var fps_t := 0.0
var _sliders := {}
var _checks := {}


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().set_auto_accept_quit(false)
	_load_settings()
	_build()
	_apply_settings()
	if start_fresh:
		start_fresh = false
		_start_play()
	else:
		_show_main()


# ───────────────────────── 存檔

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func read_save() -> Dictionary:
	if not has_save():
		return {}
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}


func write_save() -> void:
	if game.ending or fresh and state == "main":
		return
	var d: Dictionary = game.save_data()
	var tmp := SAVE_PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(d))
	f.close()
	# 先寫到暫存檔再換掉，存到一半當機也不會壞掉
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(SAVE_PATH))


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if state == "play" or state == "pause":
			write_save()
		get_tree().quit()


func _process(delta: float) -> void:
	fps_t -= delta
	if fps_label.visible and fps_t <= 0.0:
		fps_t = 0.5
		var sz := Vector2i(Vector2(get_window().size) * get_viewport().scaling_3d_scale)
		fps_label.text = "%d FPS　3D %d×%d" % [Engine.get_frames_per_second(), sz.x, sz.y]
	if state == "main" or get_tree().paused and fresh:
		game.menu_audio(delta)
	if state == "play" and not game.ending:
		autosave_t += delta
		if autosave_t >= AUTOSAVE_EVERY:
			autosave_t = 0.0
			write_save()
			_toast("已自動存檔")
	elif state == "main":
		# 主選單的背景：鏡頭慢慢左右看
		var now := Time.get_ticks_msec() / 1000.0
		game.player.rotation.y = -0.35 + sin(now * 0.08) * 0.35
		game.cam.rotation.x = -0.05


# ───────────────────────── 介面

func _font() -> Font:
	return load(FONT_BOLD)


func _tex(n: String) -> Texture2D:
	return game._tex("ui/" + n)


func _box(n: String, margin: float, content: float) -> StyleBoxTexture:
	return game._ui_box(n, margin, content)


func _label(text: String, size: int, col: Color, bold := false, outline := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if bold:
		l.add_theme_font_override("font", _font())
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", Color(0.2, 0.11, 0.04))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _button(text: String, style: String, cb: Callable, w := 380.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, 64)
	b.add_theme_font_size_override("font_size", 26)
	b.add_theme_font_override("font", _font())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		b.add_theme_color_override(c, Color(1, 1, 0.96))
	b.add_theme_constant_override("outline_size", 9)
	b.add_theme_color_override("font_outline_color", Color(0.2, 0.12, 0.05, 0.9))
	game._set_btn_style(b, style)
	b.pressed.connect(func():
		game.sfx("ui_click", -4.0, 0.03)
		cb.call())
	b.mouse_entered.connect(func(): b.scale = Vector2.ONE * 1.03)
	b.mouse_exited.connect(func(): b.scale = Vector2.ONE)
	b.resized.connect(func(): b.pivot_offset = b.size * 0.5)
	return b


func _panel(w: float, h: float) -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_CENTER)
	c.custom_minimum_size = Vector2(w, h)
	c.size = Vector2(w, h)
	c.position = -Vector2(w, h) * 0.5
	var bg := NinePatchRect.new()
	bg.texture = _tex("panel")
	for side in ["patch_margin_left", "patch_margin_right", "patch_margin_top", "patch_margin_bottom"]:
		bg.set(side, 70)
	bg.size = Vector2(w, h)
	c.add_child(bg)
	return c


func _ribbon(parent: Control, text: String, w: float) -> void:
	var rib := TextureRect.new()
	rib.texture = _tex("ribbon")
	rib.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rib.size = Vector2(minf(w * 0.8, 600), 125)
	rib.position = Vector2((w - rib.size.x) * 0.5, -62)
	rib.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rib)
	var t := _label(text, 40, Color(1, 0.98, 0.9), true, 12)
	t.size = Vector2(rib.size.x, 76)
	t.position = Vector2(0, 12)
	rib.add_child(t)


func _centered(c: Control) -> void:
	# 放在畫面正中央的容器
	var holder := CenterContainer.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	holder.add_child(c)
	c.set_meta("holder", holder)


func _show(c: Control, on: bool) -> void:
	c.get_meta("holder").visible = on


func _build() -> void:
	dim = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.03, 0.02, 0.45)
	add_child(dim)

	# 主選單：左邊大標題，右邊木牌按鈕
	title_box = Control.new()
	title_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title_box)
	var title := _label("十萬隻雞", 120, Color(1.0, 0.88, 0.45), true, 26)
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.position = Vector2(-500, 70)
	title.size = Vector2(1000, 160)
	title_box.add_child(title)
	var sub := _label("外婆說：雞要全部抓完。通道要一直餵。", 26, Color(1, 0.96, 0.88), false, 8)
	sub.set_anchors_preset(Control.PRESET_CENTER_TOP)
	sub.position = Vector2(-500, 230)
	sub.size = Vector2(1000, 40)
	title_box.add_child(sub)
	endings_label = _label("", 20, Color(1, 0.88, 0.6), true, 8)
	endings_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	endings_label.position = Vector2(-500, 272)
	endings_label.size = Vector2(1000, 32)
	title_box.add_child(endings_label)

	var mp := _panel(500, 470)
	_centered(mp)
	mp.get_meta("holder").offset_top = 150
	main_box = VBoxContainer.new()
	main_box.add_theme_constant_override("separation", 14)
	main_box.position = Vector2(60, 50)
	main_box.size = Vector2(380, 380)
	mp.add_child(main_box)
	continue_btn = _button("繼續遊戲", "green", _on_continue)
	main_box.add_child(continue_btn)
	continue_info = _label("", 16, Color(1, 0.95, 0.85), true, 6)
	main_box.add_child(continue_info)
	main_box.add_child(_button("新遊戲", "gold", _on_new_game))
	main_box.add_child(_button("設定", "gray", func(): _open_settings("main")))
	main_box.add_child(_button("離開遊戲", "red", func(): get_tree().quit()))
	main_box.set_meta("panel", mp)

	# 暫停
	var pp := _panel(500, 520)
	_centered(pp)
	_ribbon(pp, "暫停", 500)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 16)
	pv.position = Vector2(60, 90)
	pv.size = Vector2(380, 400)
	pp.add_child(pv)
	pv.add_child(_button("繼續", "green", close_pause))
	pv.add_child(_button("設定", "gray", func(): _open_settings("pause")))
	pv.add_child(_button("存檔，回主選單", "gold", _on_to_main))
	pv.add_child(_button("存檔，離開遊戲", "red", func():
		write_save()
		get_tree().quit()))
	pause_box = pp

	# 設定
	var sp := _panel(760, 770)
	_centered(sp)
	_ribbon(sp, "設定", 760)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 6)
	sv.position = Vector2(70, 74)
	sv.size = Vector2(620, 670)
	sp.add_child(sv)
	_slider_row(sv, "master", "總音量", 0.0, 1.0)
	_slider_row(sv, "music", "音樂", 0.0, 1.0)
	_slider_row(sv, "sfx", "音效", 0.0, 1.0)
	_slider_row(sv, "sens", "滑鼠靈敏度", 0.3, 2.5)
	_slider_row(sv, "res", "3D 解析度", RES_AUTO, 1.0)
	_slider_row(sv, "paint", "油畫筆刷", 0.0, 1.0)
	_check_row(sv, "fullscreen", "全螢幕")
	_check_row(sv, "bob", "手部晃動（會頭暈可以關掉）")
	_check_row(sv, "low", "低畫質（電腦跑不動時打開）")
	_check_row(sv, "fps", "顯示幀率")
	var keys := _label("", 16, Color(1, 0.93, 0.8), true, 6)
	keys_label = keys
	keys.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	keys.custom_minimum_size = Vector2(620, 0)
	sv.add_child(keys)
	var back := _button("好了", "green", _close_settings, 300)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sv.add_child(back)
	settings_box = sp

	# 新遊戲確認
	var cp := _panel(620, 360)
	_centered(cp)
	_ribbon(cp, "重新開始？", 620)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 18)
	cv.position = Vector2(60, 90)
	cv.size = Vector2(500, 250)
	cp.add_child(cv)
	var warn := _label("現在的存檔會被蓋掉，沒辦法復原。", 22, Color(1, 0.95, 0.85), true, 8)
	cv.add_child(warn)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	cv.add_child(row)
	row.add_child(_button("重新開始", "red", _really_new_game, 230))
	row.add_child(_button("算了", "gray", func():
		_show(confirm_box, false)
		_show(main_box.get_meta("panel"), true), 230))
	confirm_box = cp

	# 結局之後
	end_box = VBoxContainer.new()
	end_box.add_theme_constant_override("separation", 12)
	end_box.add_child(_button("回主選單", "gold", func():
		state = "main"
		get_tree().paused = false
		get_tree().reload_current_scene()))
	end_box.add_child(_button("離開遊戲", "gray", func(): get_tree().quit()))
	_centered(end_box)
	end_box.get_meta("holder").offset_top = 520

	fps_label = _label("", 16, Color(1, 1, 0.8), true, 6)
	fps_label.position = Vector2(8, 2)
	fps_label.visible = false
	add_child(fps_label)

	toast = _label("", 18, Color(1, 0.96, 0.85), true, 6)
	toast.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	toast.position = Vector2(-324, -200)
	toast.size = Vector2(300, 30)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	toast.modulate.a = 0.0
	add_child(toast)

	for c in [pause_box, settings_box, confirm_box, end_box]:
		_show(c, false)


func _slider_row(parent: Control, key: String, text: String, lo: float, hi: float) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	parent.add_child(row)
	var l := _label(text, 22, Color(1, 0.96, 0.86), true, 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.custom_minimum_size = Vector2(170, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.custom_minimum_size = Vector2(330, 40)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color(0.55, 0.85, 0.35)
	grab.set_corner_radius_all(6)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.25, 0.14, 0.06)
	track.set_corner_radius_all(6)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", grab)
	s.add_theme_stylebox_override("grabber_area_highlight", grab)
	row.add_child(s)
	var v := _label("", 20, Color(1, 0.96, 0.86), true, 6)
	v.custom_minimum_size = Vector2(80, 0)
	row.add_child(v)
	s.value_changed.connect(func(x: float):
		settings[key] = x
		v.text = _slider_text(key, x)
		_apply_settings())
	_sliders[key] = [s, v]


func _slider_text(key: String, x: float) -> String:
	if key == "sens":
		return "×%.2f" % x
	if key == "res" and x <= RES_AUTO + 0.01:
		return "自動"
	return "%d%%" % roundi(x * 100)


func _check_row(parent: Control, key: String, text: String) -> void:
	var c := CheckBox.new()
	c.text = "  " + text
	c.add_theme_font_size_override("font_size", 22)
	c.add_theme_font_override("font", _font())
	for col in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		c.add_theme_color_override(col, Color(1, 0.96, 0.86))
	c.add_theme_constant_override("outline_size", 8)
	c.add_theme_color_override("font_outline_color", Color(0.2, 0.11, 0.04))
	c.toggled.connect(func(on: bool):
		settings[key] = on
		_apply_settings()
		_save_settings())
	parent.add_child(c)
	_checks[key] = c


# ───────────────────────── 設定

func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) != OK:
		return
	for k in settings:
		settings[k] = cf.get_value("settings", k, settings[k])


func _save_settings() -> void:
	var cf := ConfigFile.new()
	for k in settings:
		cf.set_value("settings", k, settings[k])
	cf.save(SETTINGS_PATH)


func _apply_settings() -> void:
	for pair in [["Master", "master"], ["Music", "music"], ["SFX", "sfx"]]:
		var i := AudioServer.get_bus_index(pair[0])
		if i >= 0:
			AudioServer.set_bus_volume_db(i, linear_to_db(maxf(float(settings[pair[1]]), 0.0001)))
	game.mouse_sens = 0.0025 * float(settings["sens"])
	game.hand_bob = bool(settings["bob"])
	game.paint_amount = float(settings["paint"])
	game.post_mat.set_shader_parameter("paint", game.paint_amount)
	var rs := float(settings["res"])
	game.render_scale = 0.0 if rs <= RES_AUTO + 0.01 else rs
	game.apply_render_scale()
	fps_label.visible = bool(settings["fps"])
	if game.low_quality != bool(settings["low"]):
		game.set_quality(bool(settings["low"]))
	# 只在全螢幕開關真的變了才動視窗：最大化的視窗不會因為調音量就縮回去
	var is_full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	if is_full != bool(settings["fullscreen"]) and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if settings["fullscreen"] else DisplayServer.WINDOW_MODE_WINDOWED)


func _sync_settings_ui() -> void:
	for k in _sliders:
		_sliders[k][0].set_value_no_signal(float(settings[k]))
		_sliders[k][1].text = _slider_text(k, float(settings[k]))
	for k in _checks:
		_checks[k].set_pressed_no_signal(bool(settings[k]))


# ───────────────────────── 流程

func _show_main() -> void:
	state = "main"
	get_tree().paused = true
	game.hud.visible = false
	dim.visible = true
	title_box.visible = true
	_show(main_box.get_meta("panel"), true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var d := read_save()
	var seen := seen_endings()
	endings_label.text = "" if seen.is_empty() else "看過的結局 %d／3：%s" % [seen.size(), "、".join(seen.map(func(k: String) -> String: return ENDINGS.NAMES[k]))]
	continue_btn.visible = not d.is_empty()
	continue_info.visible = not d.is_empty()
	game.viewmodel.visible = false
	# 沒有存檔時木牌短一點
	var mp: Control = main_box.get_meta("panel")
	var h := 470.0 if not d.is_empty() else 330.0
	mp.custom_minimum_size.y = h
	mp.size.y = h
	mp.get_child(0).size.y = h
	if not d.is_empty():
		var pl: Array = d.get("pool", [])
		var left := 0
		for v in pl:
			left += int(v)
		var pct := (1.0 - float(left) / float(game.TOTAL)) * 100.0
		var mins := int(float(d.get("play_time", 0.0)) / 60.0)
		continue_info.text = "完成 %.1f%%　・　玩了 %d 分鐘" % [pct, mins]


func _start_play() -> void:
	state = "play"
	fresh = false
	get_tree().paused = false
	game.hud.visible = true
	game.viewmodel.visible = true
	dim.visible = false
	title_box.visible = false
	for c in [main_box.get_meta("panel"), pause_box, settings_box, confirm_box, end_box]:
		_show(c, false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	autosave_t = 0.0


func _on_continue() -> void:
	var d := read_save()
	if d.is_empty():
		return
	if not fresh:
		# 玩到一半回主選單再按繼續：重新載入場景再讀
		get_tree().paused = false
		get_tree().reload_current_scene()
		return
	game.apply_save(d)
	_start_play()
	if game.migrated:
		game.show_text("這是舊版的存檔。各區的雞數換過了，已經照你的完成度換算好，錢和升級都保留。")
		write_save()
	else:
		_toast("讀取存檔")


func _on_new_game() -> void:
	if has_save():
		_show(main_box.get_meta("panel"), false)
		_show(confirm_box, true)
	else:
		_really_new_game()


func _really_new_game() -> void:
	delete_save()
	if fresh:
		_start_play()
	else:
		start_fresh = true
		get_tree().paused = false
		get_tree().reload_current_scene()


func open_pause() -> void:
	if state != "play":
		return
	state = "pause"
	get_tree().paused = true
	dim.visible = true
	_show(pause_box, true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	game.sfx("ledger_open", -6.0, 0.0)


func close_pause() -> void:
	if state != "pause":
		return
	_save_settings()
	state = "play"
	get_tree().paused = false
	dim.visible = false
	_show(pause_box, false)
	_show(settings_box, false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_to_main() -> void:
	write_save()
	fresh = false
	get_tree().paused = false
	get_tree().reload_current_scene()


var keys_label: Label


func _open_settings(from: String) -> void:
	settings_back_to = from
	if keys_label and is_instance_valid(game):
		keys_label.text = game.help_text().replace("・", "　") + "　Esc 暫停"
	_sync_settings_ui()
	_show(settings_box, true)
	_show(pause_box, false)
	_show(main_box.get_meta("panel"), false)


func _close_settings() -> void:
	_save_settings()
	_show(settings_box, false)
	if settings_back_to == "pause":
		_show(pause_box, true)
	else:
		_show(main_box.get_meta("panel"), true)


const ENDINGS := preload("res://farm/dread/endings.gd")
const ENDINGS_PATH := "user://chicken_endings.cfg"


# 看過哪些結局（跟存檔分開，重新開始也留著）
func seen_endings() -> Array:
	var cf := ConfigFile.new()
	cf.load(ENDINGS_PATH)
	return ENDINGS.ORDER.filter(func(k: String) -> bool: return cf.get_value("seen", k, false))


func on_ending(kind: String) -> void:
	var cf := ConfigFile.new()
	cf.load(ENDINGS_PATH)
	cf.set_value("seen", kind, true)
	cf.save(ENDINGS_PATH)
	# 結局：遊戲破關了，存檔清掉；黑畫面出現文字之後給回主選單的按鈕
	state = "ending"
	delete_save()
	get_tree().create_timer(14.0).timeout.connect(func():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_show(end_box, true))


func _input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE):
		return
	match state:
		"pause":
			if settings_box.get_meta("holder").visible:
				_close_settings()
			else:
				close_pause()
			get_viewport().set_input_as_handled()
		"main":
			if settings_box.get_meta("holder").visible:
				_close_settings()
				get_viewport().set_input_as_handled()


func _toast(text: String) -> void:
	toast.text = text
	var t := create_tween()
	t.tween_property(toast, "modulate:a", 1.0, 0.3)
	t.tween_interval(1.5)
	t.tween_property(toast, "modulate:a", 0.0, 0.6)
