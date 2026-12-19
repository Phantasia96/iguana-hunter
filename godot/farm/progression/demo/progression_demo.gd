# 增量與腐化的測試場景：買解鎖、餵改良飼料、睡覺，看動物一晚一晚變怪、狗越來越怕。
# 在編輯器裡打開 farm/progression/demo/progression_demo.tscn 按 F6。
# 截圖：godot --path . res://farm/progression/demo/progression_demo.tscn -- --shots <資料夾>
extends Node3D

const ANIMALS := [
	{id = "hen", species = "chicken"},
	{id = "cow", species = "cow"},
	{id = "pig", species = "pig"},
	{id = "sheep", species = "sheep"},
]

var p: FarmProgression
var models := {}
var tags := {}
var dog: Node3D
var dog_home := Vector3(0, 0, 2.6)
var env: Environment
var sun: DirectionalLight3D

var lbl_money: Label
var lbl_day: Label
var lbl_stage: Label
var lbl_feed: Label
var lbl_dog: Label
var lbl_night: Label
var trust_bar: ProgressBar
var shop_box: VBoxContainer
var feed_box: VBoxContainer
var btn_lang: Button
var night_msg := ""

func _ready() -> void:
	FarmI18n.ensure_loaded()
	if TranslationServer.get_locale().begins_with("zh"):
		TranslationServer.set_locale("zh_TW")
	else:
		TranslationServer.set_locale("en")
	p = FarmProgression.new()
	add_child(p)
	p.add_money(450)
	_build_world()
	for a in ANIMALS:
		p.register_animal(a.id, a.species)
	p.register_animal("dog", "dog")
	_build_ui()
	p.money_changed.connect(func(_m): _refresh())
	p.feed_changed.connect(func(_m): _refresh())
	p.animal_fed.connect(func(_i, _m): _refresh())
	p.animal_level_changed.connect(_on_level)
	_refresh()
	var args := OS.get_cmdline_user_args()
	var i := args.find("--shots")
	if i >= 0:
		_shots(args[i + 1] if i + 1 < args.size() else "/tmp")

# ───────── 3D ─────────

func _build_world() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.62, 0.8, 0.5)
	gm.roughness = 1.0
	ground.material_override = gm
	add_child(ground)
	for k in ANIMALS.size():
		var a: Dictionary = ANIMALS[k]
		var m := MutationModel.new()
		m.species = a.species
		m.position = Vector3((k - 1.5) * 2.4, 0, 0)
		add_child(m)
		_fit(m)
		models[a.id] = m
		var t := Label3D.new()
		t.position = m.position + Vector3(0, 2.3, 0)
		t.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		t.font_size = 44
		t.outline_size = 12
		t.font = load("res://fonts/NotoSansTC_900Black.ttf")
		add_child(t)
		tags[a.id] = t
	dog = MutationModel.new()
	dog.species = "dog"
	dog.position = dog_home
	add_child(dog)
	_fit(dog, 1.1)
	for prop in [["farm_barn", Vector3(-6, 0, -9), 4.0], ["farm_tree", Vector3(7, 0, -6), 3.5], ["farm_haybale", Vector3(5.5, 0, 1.5), 1.0]]:
		var path := "res://assets/farm/%s.glb" % prop[0]
		if ResourceLoader.exists(path):
			var n: Node3D = (load(path) as PackedScene).instantiate()
			n.position = prop[1]
			add_child(n)
			_fit_node(n, prop[2])
	var cam := Camera3D.new()
	cam.fov = 45
	add_child(cam)
	cam.look_at_from_position(Vector3(2.6, 5.0, 10.5), Vector3(2.6, 0.9, 0), Vector3.UP)

func _fit(m: MutationModel, h := 1.4) -> void:
	_fit_node(m.model, h)

# 把模型縮放到指定高度，腳貼地
func _fit_node(n: Node3D, h: float) -> void:
	if n == null:
		return
	var ab := _aabb(n)
	if ab.size.y <= 0.0:
		return
	var s := h / ab.size.y
	n.scale = Vector3.ONE * s
	n.position.y = -ab.position.y * s

func _aabb(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var inv := root.global_transform.affine_inverse()
	for v in root.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (inv * (v as MeshInstance3D).global_transform) * (v as MeshInstance3D).get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out

func _on_level(id: String, _sp: String, lv: int) -> void:
	if models.has(id):
		models[id].level = lv
		_fit(models[id])

func _process(_dt: float) -> void:
	# 狗：信任越低站得越遠，逃走就不見
	var mood := p.dog_mood()
	dog.visible = mood != "gone"
	var back := {happy = 0.0, wary = 3.0, scared = 7.0, gone = 12.0}[mood] as float
	dog.position = dog.position.lerp(dog_home + Vector3(back * 0.6, 0, back * -0.4), 0.1)

# ───────── UI ─────────

func _build_ui() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	var panel := PanelContainer.new()
	panel.anchor_left = 1; panel.anchor_right = 1; panel.anchor_bottom = 1
	panel.offset_left = -430; panel.offset_right = -16; panel.offset_top = 16; panel.offset_bottom = -16
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 0.97, 0.9, 0.93)
	sb.set_corner_radius_all(18)
	sb.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", sb)
	cl.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 6)
	scroll.add_child(vb)
	var top := HBoxContainer.new()
	vb.add_child(top)
	lbl_money = _label(top, 26)
	lbl_money.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_lang = Button.new()
	btn_lang.pressed.connect(_toggle_lang)
	top.add_child(btn_lang)
	lbl_day = _label(vb, 18)
	lbl_stage = _label(vb, 18)
	_label(vb, 22).text = "UI_SHOP"
	shop_box = VBoxContainer.new()
	vb.add_child(shop_box)
	vb.add_child(HSeparator.new())
	lbl_feed = _label(vb, 20)
	feed_box = VBoxContainer.new()
	vb.add_child(feed_box)
	var sleep := Button.new()
	sleep.text = "UI_SLEEP"
	sleep.add_theme_font_size_override("font_size", 22)
	sleep.pressed.connect(_sleep)
	vb.add_child(sleep)
	vb.add_child(HSeparator.new())
	lbl_dog = _label(vb, 18)
	trust_bar = ProgressBar.new()
	trust_bar.show_percentage = false
	trust_bar.custom_minimum_size.y = 14
	vb.add_child(trust_bar)
	lbl_night = _label(vb, 17)
	lbl_night.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _label(parent: Control, size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(0.3, 0.22, 0.16))
	parent.add_child(l)
	return l

func _refresh() -> void:
	lbl_money.text = FarmI18n.f("UI_MONEY", p.money)
	lbl_day.text = FarmI18n.f("UI_DAY", p.day)
	var st := tr("STAGE_%d" % p.stage)
	if p.items_to_next_stage() > 0:
		st += "　" + FarmI18n.f("UI_NEXT_STAGE", p.items_to_next_stage())
	lbl_stage.text = st
	btn_lang.text = tr("UI_LANGUAGE")
	for c in shop_box.get_children():
		c.queue_free()
	for d in UnlockData.LIST:
		if d.stage > p.stage or (d.kind != "item" and p.is_unlocked(d.id)) or d.get("start", false):
			continue
		var row := HBoxContainer.new()
		var name := Label.new()
		name.text = "%s  $%d" % [tr(UnlockData.name_key(d.id)), d.cost]
		name.tooltip_text = tr(UnlockData.desc_key(d.id))
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name.add_theme_font_size_override("font_size", 17)
		name.add_theme_color_override("font_color", Color(0.3, 0.22, 0.16))
		row.add_child(name)
		var b := Button.new()
		var id: String = d.id
		if d.kind == "item":
			b.text = tr("UI_BUY")
			b.disabled = not p.is_visible_in_shop(id) or not p.can_afford(d.cost)
			if not p.is_visible_in_shop(id):
				b.text = tr("UI_LOCKED")
			b.pressed.connect(func(): p.buy_improved_feed(1))
		else:
			b.text = tr("UI_BUY") if p.can_unlock(id) or p.is_visible_in_shop(id) and _reqs_ok(d) else tr("UI_LOCKED")
			b.disabled = not p.can_unlock(id)
			b.pressed.connect(func(): p.unlock(id); _refresh())
		row.add_child(b)
		shop_box.add_child(row)
	lbl_feed.text = FarmI18n.f("UI_FEED_COUNT", p.improved_feed)
	for c in feed_box.get_children():
		c.queue_free()
	var feed_ok := p.is_unlocked("cellar_key")
	feed_box.visible = feed_ok
	lbl_feed.visible = feed_ok
	for a in ANIMALS:
		var row := HBoxContainer.new()
		var l := Label.new()
		l.text = "%s　%s" % [tr("SPECIES_" + a.species.to_upper()), FarmI18n.f("UI_VALUE", "%.2f" % p.value_multiplier(a.id))]
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.add_theme_font_size_override("font_size", 17)
		l.add_theme_color_override("font_color", Color(0.3, 0.22, 0.16))
		row.add_child(l)
		var b := Button.new()
		b.text = tr("UI_FEED_ONE")
		b.disabled = p.improved_feed <= 0
		var id: String = a.id
		b.pressed.connect(func(): p.feed_improved(id))
		row.add_child(b)
		feed_box.add_child(row)
	var tb := Button.new()
	tb.text = tr("UI_FEED_TROUGH")
	tb.disabled = p.improved_feed <= 0 or not p.is_unlocked("feed_trough")
	tb.pressed.connect(func(): p.feed_trough(ANIMALS.map(func(a): return a.id)))
	feed_box.add_child(tb)
	lbl_dog.text = FarmI18n.f("UI_DOG_TRUST", roundi(p.dog_trust)) + "　" + tr("DOG_" + p.dog_mood().to_upper())
	trust_bar.value = p.dog_trust
	lbl_night.text = night_msg
	for a in ANIMALS:
		var lv := p.get_level(a.id)
		var t: Label3D = tags[a.id]
		t.text = "%s · %s" % [tr("SPECIES_" + a.species.to_upper()), tr("LEVEL_%d" % lv)]
		t.modulate = [Color(1, 1, 1), Color(1, 0.9, 0.6), Color(1, 0.65, 0.4), Color(1, 0.35, 0.35)][lv]
	_apply_env()

func _reqs_ok(d: Dictionary) -> bool:
	for r in d.get("requires", []):
		if not p.is_unlocked(r):
			return false
	return true

# 環境跟著平均腐化變：霧變多、天空變紅
func _apply_env() -> void:
	var lv := p.environment_level()
	var sky: Color = [Color(0.6, 0.82, 1.0), Color(0.68, 0.74, 0.82), Color(0.62, 0.55, 0.6), Color(0.55, 0.2, 0.2)][lv]
	env.background_color = sky
	env.ambient_light_color = sky.lerp(Color.WHITE, 0.5)
	env.fog_light_color = sky
	env.fog_density = [0.004, 0.02, 0.035, 0.05][lv]
	sun.light_color = [Color(1, 0.97, 0.9), Color(0.95, 0.93, 0.9), Color(0.85, 0.8, 0.85), Color(1, 0.6, 0.5)][lv]

func _sleep() -> void:
	var r := p.resolve_night()
	if r.changed.is_empty():
		night_msg = tr("NIGHT_NOTHING")
	else:
		var names := []
		for c in r.changed:
			names.append("%s → %s" % [tr("SPECIES_" + c.species.to_upper()), tr("LEVEL_%d" % c.level)])
		night_msg = tr("NIGHT_CHANGED") + "\n" + "、".join(names)
	_refresh()

func _toggle_lang() -> void:
	TranslationServer.set_locale("en" if TranslationServer.get_locale().begins_with("zh") else "zh_TW")
	_refresh()

# ───────── 自動截圖 ─────────

func _shot(dir: String, name: String) -> void:
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name])
	print("SHOT ", name)

func _shots(dir: String) -> void:
	p.rng.seed = 3
	TranslationServer.set_locale("zh_TW")
	_refresh()
	await _shot(dir, "p1_start")
	for id in ["crop_turnip", "chicken_2", "field_2", "pig_pen", "cellar_key"]:
		p.add_money(UnlockData.get_def(id).cost)
		p.unlock(id)
	p.add_money(180)
	p.unlock("feed_trough")
	p.add_money(300)
	p.buy_improved_feed(10)
	p.feed_trough(["hen", "cow", "pig", "sheep"])
	p.feed_improved("hen")
	p.feed_improved("hen")
	_refresh()
	await _shot(dir, "p2_fed")
	# 貪心餵了幾天
	for n in 4:
		p.add_money(200)
		p.buy_improved_feed(5)
		p.feed_trough(["hen", "cow", "pig", "sheep"])
		p.feed_improved("hen")
		p.feed_improved("pig")
		_sleep()
	await _shot(dir, "p3_days")
	for n in 6:
		p.add_money(200)
		p.buy_improved_feed(5)
		p.feed_trough(["hen", "cow", "pig", "sheep"])
		p.feed_improved("cow")
		_sleep()
	await _shot(dir, "p4_mutated")
	_toggle_lang()
	await _shot(dir, "p5_english")
	get_tree().quit()
