# 存檔、讀檔、選單流程
# godot --headless --path . -s res://farm/dread/tests/save_test.gd
extends SceneTree

var fails: Array[String] = []


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails.append(what)


func _initialize() -> void:
	run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func run() -> void:
	# 1. 玩一段：開兩區、買東西、蓋傳輸帶、領獎勵
	var a = load("res://farm/dread/chicken_proto.tscn").instantiate()
	root.add_child(a)
	await frames(3)
	a.money = 5000
	a.buy("helper")
	a.buy("helper")
	a.buy("basket")
	a.buy("machine")
	a.pool[0] = a.unlock_at(0)
	a._counts_changed()
	a.pool[1] = a.unlock_at(1)
	a._counts_changed()
	for z in range(-17, -8):
		a.place_piece(Vector3i(5, 0, z), a.P_STRAIGHT, 2)
	a.place_piece(Vector3i(5, 0, -18), a.P_BIN, 2)
	a.remove_piece(Vector3i(5, 0, -9))
	a.fed = 35
	a._check_boons()
	a.sold = 45
	a._check_sell_rewards()
	a.player.position = Vector3(2, 0, -6)
	a.play_time = 754.0
	await frames(3)
	var d: Dictionary = a.save_data()
	var text := JSON.stringify(d)
	var want := {"money": a.money, "pool": a.pool.duplicate(), "helpers": a.helpers, "pieces": a.pieces.size(),
		"stock": a.stock.duplicate(), "boon_i": a.boon_i, "sell_i": a.sell_i, "price_mult": a.price_mult,
		"basket_lv": a.basket_lv, "machine_lv": a.machine_lv, "unlocked": a.unlocked.duplicate()}
	a.queue_free()
	await frames(3)
	# 2. 新開一局，讀進來
	var b = load("res://farm/dread/chicken_proto.tscn").instantiate()
	root.add_child(b)
	await frames(3)
	b.apply_save(JSON.parse_string(text))
	await frames(3)
	check(is_equal_approx(b.money, want["money"]), "錢（%s）" % b.money)
	check(b.pool == want["pool"], "每一區剩幾隻（%s）" % str(b.pool))
	check(b.unlocked == want["unlocked"] and b.gates[1] == null and b.gates[2] == null, "打開的區和門")
	check(b.helpers == want["helpers"] and b.workers.size() == want["helpers"], "幫手（%d 個人在走）" % b.workers.size())
	check(b.pieces.size() == want["pieces"], "傳輸帶（%d 格）" % b.pieces.size())
	check(b.stock == want["stock"], "倉庫（%s）" % str(b.stock))
	check(b.boon_i == want["boon_i"] and b.sell_i == want["sell_i"] and is_equal_approx(b.price_mult, want["price_mult"]), "獎勵進度")
	check(b.basket_lv == want["basket_lv"] and b.machine_lv == want["machine_lv"], "升級")
	check(b.player.position.distance_to(Vector3(2, 0, -6)) < 0.1, "站的位置")
	check(b.banner.modulate.a < 0.05, "讀檔時不會跳出開門標題")
	b.queue_free()
	await frames(3)
	# 3. 選單：直接執行場景時才有
	var c = load("res://farm/dread/chicken_proto.tscn").instantiate()
	root.add_child(c)
	current_scene = c
	await frames(4)
	check(c.menu != null, "直接執行時有主選單")
	if c.menu != null:
		var m = c.menu
		m.delete_save()
		check(paused and m.state == "main", "一開始停在主選單")
		m._on_new_game()
		await frames(2)
		check(not paused and m.state == "play", "按新遊戲就開始玩")
		m.open_pause()
		check(paused and m.state == "pause", "Esc 暫停")
		m.close_pause()
		check(not paused and m.state == "play", "繼續")
		c.money = 123
		m.write_save()
		check(m.has_save() and is_equal_approx(float(m.read_save().get("money", 0)), 123.0), "存檔寫進去了")
		m._open_settings("pause")
		m._sliders["music"][0].value = 0.3
		check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))), 0.3), "音樂音量拉桿有作用")
		m._checks["bob"].button_pressed = false
		check(not c.hand_bob, "手部晃動可以關掉")
		m._checks["bob"].button_pressed = true
		m._sliders["music"][0].value = 0.7
		m._close_settings()
		m.delete_save()
	print("RESULT ", "PASS" if fails.is_empty() else "FAIL")
	quit(0 if fails.is_empty() else 1)
