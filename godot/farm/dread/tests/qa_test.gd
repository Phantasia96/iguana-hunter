# 品管抓到的錯：存檔不能弄丟東西、帳本和建造不能疊在一起、低畫質切得回來、提示字置中
# godot --headless --fixed-fps 60 --path . -s res://farm/dread/tests/qa_test.gd
extends SceneTree

var fails: Array[String] = []


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails.append(what)


func _initialize() -> void:
	run.call_deferred()


func fresh() -> Node:
	var p = load("res://farm/dread/chicken_proto.tscn").instantiate()
	root.add_child(p)
	for i in 3:
		await process_frame
	return p


func key(p, k: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.pressed = true
	p._input(e)


func reload(p) -> Node:
	var d = JSON.parse_string(JSON.stringify(p.save_data()))
	p.free()
	var q = await fresh()
	q.apply_save(d)
	return q


func run() -> void:
	var p = await fresh()
	for k in range(1, 4):
		p._unlock(k)
	p.basket_lv = 4
	# 1. 背簍裡的金雞、手上還沒拔完的雞
	p.spawn_special("gold", 2)
	p.grab(p.chickens.back())
	while not p.held_naked:
		p.pluck()
	p.grab(p._reals_in(3)[0])
	var before: Array = p.pool.duplicate()
	p = await reload(p)
	check(p.basket == 1 and p.basket_specials == ["gold"], "背簍裡的金雞存得下來")
	check(p.pool[0] == before[0] and p.pool[3] == before[3] + 1, "手上沒拔完的雞回到原本那一層")
	p.spawn_special("mud", 2)
	p.grab(p.chickens.back())
	p = await reload(p)
	check(p.chickens.any(func(c): return c.special == "mud"), "手上沒拔完的特殊雞讀檔後還在")
	# 2. 帳本和建造
	p.basket = 1
	p.basket_specials.clear()
	p.player.position = Vector3(7.4, 0, -7.5)
	key(p, KEY_TAB)
	key(p, KEY_B)
	key(p, KEY_E)
	check(p.ledger.visible and not p.building and p.basket == 1, "帳本開著時不會進建造、不會送貨")
	key(p, KEY_TAB)
	key(p, KEY_B)
	key(p, KEY_TAB)
	check(p.ledger.visible and not p.building, "建造時開帳本會先收起零件卡")
	key(p, KEY_TAB)
	# 3. 低畫質
	p.set_quality(true)
	await process_frame
	check(p.zone_flocks.slice(1).all(func(m): return m.mesh != p.flock_full), "低畫質的雞群都用簡化網格")
	var full: int = p.flock_full.get_faces().size()
	check(p.flock_lite.get_faces().size() < full * 0.6, "簡化網格少了四成以上的三角形")
	p.set_quality(false)
	check(p.env.ssao_enabled, "關掉低畫質後陰影細節會回來")
	# 4. 提示字置中、不超出畫面
	p.prompt_label.text = "光溜溜的一隻！拿去加工機或通道（帳本裡把背簍升級，就能一次帶好幾隻）"
	p._layout_hud()
	var mid: float = p.prompt_label.position.x + p.prompt_label.size.x * 0.5
	check(absf(mid - p.vs_w() * 0.5) < 1.0, "長的提示字也在正中間")
	# 5. 壞掉的存檔
	var d: Dictionary = p.save_data()
	d["pool"][0] = -5
	p.free()
	p = await fresh()
	p.apply_save(d)
	check(p.pool[0] == 0, "存檔裡的負數會被修正")
	# 6. 抓走的空位會在看不到的地方補回來
	p._unlock(1)
	p._unlock(2)
	p.player.position = Vector3(-1, 0, 1.5)
	for i in 300:
		p._remove_real(p._promote_flock(Vector2i(2, i)))
	p.restock_t = 0.0
	p._restock_flock(0.1)
	check(p.zone_flock_gone[2].count(1) == 0, "別的地方抓走的雞群會補回來")
	p.player.position = p.zone_flock_pos[2][0] + Vector3(0, 0, 1.0)
	await process_frame
	p._remove_real(p._promote_flock(Vector2i(2, 0)))
	p.restock_t = 0.0
	p._restock_flock(0.1)
	check(p.zone_flock_gone[2][0] == 1, "眼前的不會憑空冒出來")
	print("RESULT ", "PASS" if fails.is_empty() else "FAIL")
	quit(0 if fails.is_empty() else 1)
