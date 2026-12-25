# 第 4 輪：玩家升級 5 級、連續抓雞、幫手分工、沒解鎖的東西不先出現
# godot --headless --path . -s res://farm/dread/tests/round4_test.gd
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


func fresh() -> Node:
	var p = load("res://farm/dread/chicken_proto.tscn").instantiate()
	root.add_child(p)
	await frames(3)
	return p


func run() -> void:
	var p = await fresh()
	# ── 5 級
	check(p.PLUCK_CLICKS.size() == 6 and p.BASKET_SIZES.size() == 6, "手勁、背簍各 5 級")
	check(p.LEDGER_MAX["pluck"] == 5 and p.LEDGER_MAX["basket"] == 5, "升級卡顯示 x / 5")
	check(p.PLUCK_CLICKS[p.AUTOGRAB_NEED_PLUCK] == 4, "連續抓雞要手勁到 4 下")
	# ── 還沒解鎖的東西不先出現
	check(not ("B 蓋傳輸帶" in p.help_text()), "一開始右下角沒有 B 蓋傳輸帶")
	p.basket_lv = 1
	p.basket = p.basket_size()
	check(not ("傳輸帶" in p._prompt()), "背簍滿了的提示不提傳輸帶（%s）" % p._prompt())
	p.basket = 0
	p.basket_lv = 0
	for b in p.BOONS:
		if b[1] in p.BELT_BOONS:
			check(not ("傳輸帶" in p.boon_label(b) or "投入口" in p.boon_label(b) or "產線" in p.boon_label(b)), "獎勵文字先不講：" + b[3])
	# 早早猛餵：傳輸帶獎勵寄放，解鎖時才給
	p.fed = 700
	p._check_boons()
	var st: int = p.stock[p.P_STRAIGHT]
	check(st == 0 and p.boon_owed.size() == 1, "解鎖前餵到 600：零件先寄放（倉庫 %d、寄放 %d）" % [st, p.boon_owed.size()])
	check(p.pluck_lv == 1, "150 隻的獎勵是手勁免費升一級（%d）" % p.pluck_lv)
	p.pool[0] = p.unlock_at(0)
	p._counts_changed()
	p.pool[1] = p.unlock_at(1)
	p._counts_changed()
	await frames(2)
	check(p.unlocked[2], "雞寮一樓打開")
	check(p.stock[p.P_STRAIGHT] == 12 and p.stock[p.P_BIN] == 2 and p.boon_owed.is_empty(), "打開後寄放的零件才給（%s）" % str(p.stock))
	check("B 蓋傳輸帶" in p.help_text(), "打開後右下角才有 B 蓋傳輸帶")
	# ── 連續抓雞
	check(not p.buy("autograb"), "條件沒到買不了連續抓雞")
	p.money = 1e7
	while p.pluck_lv < 3:
		p.buy("pluck")
	while p.basket_lv < 3:
		p.buy("basket")
	check(p.autograb_ok() and p.buy("autograb"), "手勁 4 下＋背簍第 3 級後買得到")
	# 抓附近最近的普通雞，特殊雞跳過
	var ch = null
	for c in p.chickens:
		if c.zone == 2:
			ch = c
			break
	p.debug_pose(ch.node.global_position + Vector3(0, 0, 1.5), 0.0, 0.0)
	await frames(1)
	var t = p._autograb_target()
	check(t != null and t.special == "", "找得到附近的普通雞")
	var sp = p.spawn_special("gold", 2)
	var s_ch = p.chickens.back()
	s_ch.node.global_position = p.player.global_position + Vector3(0.3, 0, 0.3)
	s_ch.speed = 0.0
	s_ch.target = s_ch.node.position
	await frames(1)
	t = p._autograb_target()
	check(t != null and t.special == "", "特殊雞不會被自動抓")
	# ── 幫手分工
	for i in 3:
		p.buy("helper")
	check(p.feeders() == 0, "新雇的幫手先送加工機")
	p.change_feeders(2)
	check(p.feeders() == 2, "可以派 2 個去投餵")
	var feed_mat_ok := true
	for w in p.workers:
		var mi: MeshInstance3D = w["node"].get_meta("bands")[0]
		if w["feed"] != (mi.material_override != p._worker_mats()["band"]):
			feed_mat_ok = false
	check(feed_mat_ok, "投餵的幫手領巾顏色不一樣")
	p.buy("helper")
	check(p.feeders() == 2, "再雇一個，投餵人數不變")
	p.change_feeders(-5)
	check(p.feeders() == 0, "減到 0 就停")
	p.change_feeders(2)
	var nw: int = p.workers.size()
	var d: Dictionary = p.save_data()
	p.queue_free()
	await frames(2)
	var q = await fresh()
	q.apply_save(JSON.parse_string(JSON.stringify(d)))
	await frames(2)
	check(q.feeders() == 2 and q.workers.size() == nw, "分工存檔讀回來（%d / %d）" % [q.feeders(), q.workers.size()])
	check(q.autograb_lv == 1 and q.pluck_lv == 3 and q.basket_lv == 3, "升級等級存檔讀回來")
	q.queue_free()
	await frames(2)
	# ── 舊存檔（第 2 版）
	var o = await fresh()
	o.apply_save({"v": 2, "money": 50.0, "pool": [0, 300, 4500, 15000, 30000, 50000], "unlocked": [true, true, false, false, false, false],
		"pluck_lv": 2, "basket_lv": 4, "helpers": 3, "to_chute": true, "fed": 100, "boon_i": 3, "pieces": [], "pos": [0, 0, 0]})
	await frames(2)
	check(o.migrated, "認得出是舊存檔")
	check(o.PLUCK_CLICKS[o.pluck_lv] == 4 and o.basket_size() == 50, "舊等級換到新表、不變差（%d 下、%d 隻）" % [o.PLUCK_CLICKS[o.pluck_lv], o.basket_size()])
	check(o.feeders() == 3, "舊的「全部送通道」換成 3 個都投餵")
	check(o.boon_i == 3, "投餵獎勵進度接上（不重複給）")
	o.fed = 150
	o._check_boons()
	check(o.boon_i == 4 and o.PLUCK_CLICKS[o.pluck_lv] == 2, "下一個獎勵照新表給（手勁再升一級）")
	print("RESULT ", "PASS" if fails.is_empty() else "FAIL")
	quit(0 if fails.is_empty() else 1)
