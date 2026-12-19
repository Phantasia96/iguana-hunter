# 用正式主角（player/player.tscn）測戰鬥。要等 farm-player 合併進來後才跑得動。
# godot --path . res://combat/tests/real_player_test.tscn -- <截圖資料夾>
extends Node3D

func _ready() -> void:
	if not ResourceLoader.exists("res://player/player.tscn"):
		print("SKIP：還沒有 player/player.tscn")
		get_tree().quit(0)
		return
	CombatI18n.ensure()
	TranslationServer.set_locale("zh_TW")
	var dir := "user://combat_real_shots"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		dir = args[0]
	DirAccess.make_dir_recursive_absolute(dir)
	_world()
	var player: CharacterBody3D = load("res://player/player.tscn").instantiate()
	add_child(player)
	player.global_position = Vector3(0, 0.1, 3)
	var tools: Array[String] = ["hand", "hoe"]
	player.set_tools(tools)
	player.select_slot(1)
	var pc := PlayerCombat.new()
	player.add_child(pc)
	CombatHooks._test_night = true
	CombatHooks._test_purifiers = 1
	var pig := MutatedAnimal.new()
	add_child(pig)
	pig.global_position = Vector3(0, 0.1, -3)
	player.set_camera_tension(1.0)
	var ok := true
	# 被撞會扣血
	await _until(func(): return pc.health.hp < pc.max_hp, 8.0)
	ok = _check(pc.health.hp < pc.max_hp, "變異小豬撞到正式主角會扣血") and ok
	await _shot(dir, "real_1_hit")
	# 鋤頭左鍵打到暈倒
	for i in 16:
		if pig.state == MutatedAnimal.State.DOWNED:
			break
		player.global_position = pig.global_position + Vector3(0, 0, 1.3)
		player._face_towards(pig.global_position)
		player.do_use_tool()
		await _wait(0.8)
	ok = _check(pig.state == MutatedAnimal.State.DOWNED, "正式主角用鋤頭能打到暈倒") and ok
	await _wait(0.5)
	player.global_position = pig.global_position + Vector3(0, 0, 1.5)
	player._face_towards(pig.global_position)
	await _wait(0.3)
	ok = _check(player.target == pig and player.target_prompt != "", "暈倒時主角看得到 [E] 淨化 提示") and ok
	await _shot(dir, "real_2_downed")
	player.do_interact()
	await _until(func(): return pig.state == MutatedAnimal.State.PURIFIED, 4.0)
	ok = _check(pig.state == MutatedAnimal.State.PURIFIED, "按 E 淨化成功") and ok
	await _wait(0.6)
	await _shot(dir, "real_3_purified")
	print("COMBAT_REAL_TEST ", "PASS" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)

func _world() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("2a2a40")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8090b0")
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := StaticBody3D.new()
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("6f8a66")
	pm.material = m
	mi.mesh = pm
	ground.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(60, 1, 60)
	cs.shape = bs
	cs.position.y = -0.5
	ground.add_child(cs)
	add_child(ground)

func _check(c: bool, what: String) -> bool:
	print(("  ✓ " if c else "  ✗ ") + what)
	return c

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _until(cond: Callable, timeout: float) -> void:
	var t := 0.0
	while not cond.call() and t < timeout:
		await get_tree().process_frame
		t += get_process_delta_time()

func _shot(dir: String, n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(n + ".png"))
