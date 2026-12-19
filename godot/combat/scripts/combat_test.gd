# 戰鬥測試場：在 Godot 打開 combat/combat_test.tscn，按 F6。
# 自動截圖：godot --path . res://combat/combat_test.tscn -- --combat-shots <資料夾>
extends Node3D

const FARM := "res://assets/farm/"

var player: CombatTestPlayer
var animal: MutatedAnimal
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var hp_label: Label
var info_label: Label
var prompt: Label
var toast: Label
var help: Label
var title: Label
var bar: ProgressBar
var _toast_t := 0.0

func _ready() -> void:
	CombatI18n.ensure()
	TranslationServer.set_locale("zh_TW")
	_build_world()
	player = CombatTestPlayer.new()
	player.name = "Player"
	add_child(player)
	player.position = Vector3(0, 0.1, 5)
	player.fainted.connect(func(): _show_toast(tr("COMBAT_PLAYER_DOWN"), 99.0))
	_spawn_animal()
	_build_hud()
	_apply_daynight()
	var args := OS.get_cmdline_user_args()
	var i := args.find("--combat-shots")
	if i >= 0:
		_run_shots(args[i + 1] if args.size() > i + 1 else "user://combat_shots")

func _spawn_animal() -> void:
	if toast:
		toast.visible = false
		_toast_t = 0.0
	if animal:
		animal.queue_free()
	animal = MutatedAnimal.new()
	animal.name = "MutatedPig"
	animal.species = "pig"
	animal.corruption_level = 3
	add_child(animal)
	animal.global_position = Vector3(0, 0.1, -4)
	animal.purified.connect(func(a): _show_toast(tr("COMBAT_PURIFIED") % a.display_name()))
	animal.defeated.connect(func(a, drops): _show_toast(tr("COMBAT_DEFEATED") % [a.display_name(), ", ".join(drops.map(func(d): return MutatedAnimal.item_name(d)))]))
	animal.got_up.connect(func(): _show_toast(tr("COMBAT_GOT_UP")))

func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.physical_keycode:
		KEY_N:
			CombatHooks._test_night = not CombatHooks._test_night
			_apply_daynight()
		KEY_R:
			CombatHooks._test_purifiers = 2
			player.health.reset()
			player.position = Vector3(0, 0.1, 5)
			_spawn_animal()
			toast.visible = false
		KEY_L:
			TranslationServer.set_locale("en" if TranslationServer.get_locale().begins_with("zh") else "zh_TW")
			_refresh_static_text()

func _process(delta: float) -> void:
	hp_label.text = "%s  %s" % [tr("COMBAT_HP"), "♥".repeat(player.health.hp) + "♡".repeat(player.health.max_hp - player.health.hp)]
	info_label.text = "%s    %s" % [tr("COMBAT_NIGHT") if CombatHooks.is_night.call() else tr("COMBAT_DAY"), tr("COMBAT_PURIFIERS") % int(CombatHooks.purifier_count.call())]
	var near := CombatTestPlayer.find_purifiable(player, 3.0)
	bar.visible = false
	if near and near.state == MutatedAnimal.State.PURIFYING:
		prompt.text = tr("COMBAT_PURIFYING")
		bar.visible = true
		bar.value = near.purify_progress * 100.0
	elif near:
		prompt.text = tr("COMBAT_PROMPT_DOWNED") if int(CombatHooks.purifier_count.call()) > 0 else tr("COMBAT_PROMPT_NO_PURIFIER")
	else:
		prompt.text = ""
	if _toast_t > 0.0:
		_toast_t -= delta
		toast.visible = _toast_t > 0.0

func _show_toast(text: String, secs := 3.0) -> void:
	toast.text = text
	toast.visible = true
	_toast_t = secs

# ---------- 場景 ----------
func _build_world() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	var sky := Sky.new()
	sky_mat = ProceduralSkyMaterial.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := StaticBody3D.new()
	var gm := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 80)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color("a6c98a")
	gmat.roughness = 1.0
	plane.material = gmat
	gm.mesh = plane
	ground.add_child(gm)
	var gc := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	gc.shape = box
	gc.position.y = -0.5
	ground.add_child(gc)
	add_child(ground)
	_prop("farm_barn", Vector3(-9, 0, -12), 30)
	_prop("farm_silo", Vector3(-4, 0, -15), 0)
	_prop("farm_tree", Vector3(9, 0, -9), 0)
	_prop("farm_tree", Vector3(11, 0, 2), 40)
	_prop("farm_haybale", Vector3(5, 0, -3), 20)
	_prop("farm_bush", Vector3(-6, 0, 3), 0)
	for i in 10:
		_prop("farm_fence", Vector3(-10 + i * 2.0, 0, 10), 0)

func _prop(name_: String, pos: Vector3, yaw: float) -> void:
	var path := FARM + name_ + ".glb"
	if not ResourceLoader.exists(path):
		return
	var n: Node3D = load(path).instantiate()
	n.position = pos
	n.rotation_degrees.y = yaw
	add_child(n)

func _apply_daynight() -> void:
	var night: bool = CombatHooks.is_night.call()
	if night:
		sky_mat.sky_top_color = Color("1e2a4a")
		sky_mat.sky_horizon_color = Color("5a4060")
		sky_mat.ground_horizon_color = Color("5a4060")
		sky_mat.ground_bottom_color = Color("2a2a36")
		sun.light_color = Color("aab4ff")
		sun.light_energy = 0.6
		env.ambient_light_energy = 0.7
		env.fog_light_color = Color("3a2638")
		env.fog_density = 0.02
	else:
		sky_mat.sky_top_color = Color("6fa8dc")
		sky_mat.sky_horizon_color = Color("d8ecf5")
		sky_mat.ground_horizon_color = Color("d8ecf5")
		sky_mat.ground_bottom_color = Color("9ac27a")
		sun.light_color = Color("fff4e0")
		sun.light_energy = 1.0
		env.ambient_light_energy = 0.55
		env.fog_light_color = Color("d8ecf5")
		env.fog_density = 0.004

# ---------- 介面 ----------
func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	title = _label(layer, 22, Vector2(24, 16))
	hp_label = _label(layer, 30, Vector2(24, 52))
	hp_label.add_theme_color_override("font_color", Color("ff8a8a"))
	info_label = _label(layer, 22, Vector2(24, 96))
	prompt = _label(layer, 30, Vector2.ZERO)
	prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.offset_top = -170; prompt.offset_bottom = -120
	prompt.offset_left = -600; prompt.offset_right = 600
	bar = ProgressBar.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bar.offset_top = -115; bar.offset_bottom = -95
	bar.offset_left = -160; bar.offset_right = 160
	bar.show_percentage = false
	layer.add_child(bar)
	toast = _label(layer, 34, Vector2.ZERO)
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.offset_top = 150; toast.offset_left = -700; toast.offset_right = 700
	toast.add_theme_color_override("font_color", Color("fff2b0"))
	toast.visible = false
	help = _label(layer, 18, Vector2.ZERO)
	help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	help.offset_top = -40; help.offset_left = 24
	_refresh_static_text()

func _refresh_static_text() -> void:
	title.text = tr("COMBAT_TITLE")
	help.text = tr("COMBAT_HELP")

func _label(parent: Node, size: int, pos: Vector2) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 8)
	parent.add_child(l)
	return l

# ---------- 自動截圖與檢查（給預覽用） ----------
func _run_shots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	player.controls_enabled = false
	var ok := true
	# 1. 白天：小豬不會攻擊
	CombatHooks._test_night = false
	_apply_daynight()
	player.cam_yaw = 0.5
	await _wait(1.5)
	ok = _check(animal.state == MutatedAnimal.State.CALM, "白天不攻擊") and ok
	await _shot(dir, "1_day_calm")
	# 2. 夜晚：靠近、預告、衝撞
	CombatHooks._test_night = true
	_apply_daynight()
	animal.global_position = Vector3(0, 0.1, -4)
	player.global_position = Vector3(0, 0.1, 3)
	player.rotation.y = 0
	player.cam_yaw = 1.2
	player.cam_dist = 5.0
	var hp0 := player.health.hp
	await _wait_until(func(): return animal.state == MutatedAnimal.State.WINDUP, 6.0)
	await _wait(0.4)
	await _shot(dir, "2_night_windup")
	await _wait_until(func(): return player.health.hp < hp0, 3.0)
	ok = _check(player.health.hp < hp0, "夜晚衝撞會扣玩家血") and ok
	# 3. 用鋤頭打到暈倒
	for i in 12:
		if animal.state == MutatedAnimal.State.DOWNED:
			break
		player.global_position = animal.global_position + Vector3(0, 0, 1.4)
		player.rotation.y = 0
		player.hoe.swing()
		await _wait(0.8)
	ok = _check(animal.state == MutatedAnimal.State.DOWNED, "打四下會暈倒") and ok
	player.cam_yaw = 1.0
	player.cam_dist = 4.5
	await _wait(0.5)
	await _shot(dir, "3_downed_choice")
	# 4. 淨化
	var a := animal
	ok = _check(a.begin_purify(player), "可以開始淨化") and ok
	await _wait(1.2)
	await _shot(dir, "4_purifying")
	await _wait_until(func(): return a.state == MutatedAnimal.State.PURIFIED, 3.0)
	ok = _check(a.state == MutatedAnimal.State.PURIFIED and CombatHooks._test_purifiers == 1, "淨化成功並用掉一瓶") and ok
	await _wait(0.8)
	await _shot(dir, "5_purified")
	# 5. 另一隻：擊倒（英文介面）
	TranslationServer.set_locale("en")
	_refresh_static_text()
	_spawn_animal()
	animal.global_position = Vector3(0, 0.1, 0)
	player.global_position = Vector3(0, 0.1, 1.4)
	player.health.reset()
	await _wait(0.1)
	animal.health.damage(animal.max_hp)
	await _wait(0.6)
	await _shot(dir, "6_downed_en")
	var got := []
	animal.defeated.connect(func(_a, d): got.append_array(d))
	player.hoe.swing()
	await _wait(0.5)
	ok = _check(animal.state == MutatedAnimal.State.DEFEATED and got.size() == 1, "暈倒時再打 = 擊倒並掉素材") and ok
	await _shot(dir, "7_defeated_en")
	# 6. 暈倒太久會自己站起來
	_spawn_animal()
	animal.downed_time = 0.5
	await _wait(0.1)
	animal.health.damage(animal.max_hp)
	await _wait(0.9)
	ok = _check(animal.state != MutatedAnimal.State.DOWNED and animal.health.hp == 2, "沒處理會自己站起來（半血）") and ok
	print("COMBAT_TEST ", "PASS" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)

func _check(cond: bool, what: String) -> bool:
	print(("  ✓ " if cond else "  ✗ ") + what)
	return cond

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _wait_until(cond: Callable, timeout: float) -> void:
	var t := 0.0
	while not cond.call() and t < timeout:
		await get_tree().process_frame
		t += get_process_delta_time()

func _shot(dir: String, name_: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir.path_join(name_ + ".png"))
	print("  shot ", name_)
