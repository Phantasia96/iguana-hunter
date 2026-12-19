# 整合測試：農場 demo（farm_systems_demo）＋ 腐化 ＋ 戰鬥 ＋ 正式主角。
# godot --path . res://combat/tests/farm_combat_test.tscn -- <截圖資料夾>
extends Node

var demo: Node
var dir := "user://farm_combat_shots"

func _ready() -> void:
	if not ResourceLoader.exists("res://player/player.tscn"):
		print("SKIP：還沒有 player/player.tscn")
		get_tree().quit(0)
		return
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		dir = args[0]
	DirAccess.make_dir_recursive_absolute(dir)
	demo = load("res://farm/systems/demo/farm_systems_demo.tscn").instantiate()
	add_child(demo)
	_run.call_deferred()
	get_tree().create_timer(90.0).timeout.connect(func(): print("WATCHDOG"); get_tree().quit(2))

func _run() -> void:
	TranslationServer.set_locale("zh_TW")
	await _wait(1.0)
	var ok := true
	var bridge: CombatBridge = demo.get_node("CombatBridge")
	var state: FarmState = bridge.state
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var pigs := get_tree().get_nodes_in_group("farm_animal").filter(func(a): return a.species == "pig")
	ok = _check(pigs.size() >= 2, "豬圈有 %d 隻豬" % pigs.size()) and ok
	state.inventory.add(CombatBridge.PURIFIER, 1)
	ok = _check(CombatBridge.PURIFIER in state.shop_items, "商店有賣淨化劑") and ok
	bridge.debug_corrupt_and_night("pig")
	await _wait(1.0)
	ok = _check(bridge.active.size() == pigs.size(), "晚上 3 級的豬都跑出來變成變異動物") and ok
	var pc := PlayerCombat.of(player)
	ok = _check(pc != null, "主角自動加上 PlayerCombat") and ok
	pc._invuln = 9999.0   # 測試機很慢，先讓主角無敵，最後再測昏倒
	var m1: MutatedAnimal = bridge.active[pigs[0].animal_id].mutant
	player.global_position = m1.global_position + Vector3(0, 0.2, 3.0)
	await _wait(0.4)
	await _shot("farm_1_night")
	var real := player.has_method("do_use_tool")
	if real and "hoe" in player.tools:
		player.select_slot(player.tools.find("hoe"))
	print("  held tool: ", player.get("held_tool"))
	# 打到暈倒
	for i in 16:
		if m1.state == MutatedAnimal.State.DOWNED:
			break
		player.global_position = m1.global_position + Vector3(0, 0.1, 1.3)
		if real:
			player._face_towards(m1.global_position)
			player.do_use_tool()
		else:
			m1.take_hit(1, player.global_position, player)
		await _wait(0.8)
	ok = _check(m1.state == MutatedAnimal.State.DOWNED, "用鋤頭打到暈倒") and ok
	await _wait(0.4)
	await _shot("farm_2_downed")
	m1.begin_purify(player)
	await _until(func(): return m1.state == MutatedAnimal.State.PURIFIED, 4.0)
	await _wait(0.5)
	await _shot("farm_3_purified")
	await _wait(2.0)
	ok = _check(pigs[0].visible and pigs[0].corruption_level == 0 and bridge.progression.get_level(pigs[0].animal_id) == 0, "淨化後回到圈裡、腐化歸零") and ok
	ok = _check(state.inventory.count(CombatBridge.PURIFIER) == 0, "用掉一瓶淨化劑") and ok
	# 第二隻：擊倒
	var id2: String = pigs[1].animal_id
	var m2: MutatedAnimal = bridge.active[id2].mutant
	m2.health.damage(m2.max_hp)
	await _wait(0.3)
	m2.take_hit(1, player.global_position, player)
	await _wait(1.2)
	ok = _check(state.inventory.count("mutant_hide") == 1, "擊倒後背包有變異皮") and ok
	ok = _check(not is_instance_valid(pigs[1]) and not bridge.progression.animals.has(id2), "擊倒的豬從農場移除") and ok
	await _shot("farm_4_defeated")
	# 被撞昏 = 昏倒，隔天早上回滿
	var day := state.clock.day
	pc._invuln = 0.0
	pc.health.damage(pc.max_hp)
	await _wait(0.5)
	ok = _check(state.clock.day == day + 1 and pc.health.hp == pc.max_hp, "被撞昏會昏倒到隔天、體力回滿") and ok
	ok = _check(bridge.active.is_empty(), "早上沒有變異動物在外面") and ok
	print("FARM_COMBAT_TEST ", "PASS" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)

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

func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(n + ".png"))
