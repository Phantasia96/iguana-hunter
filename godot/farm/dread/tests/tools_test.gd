# 第 5 輪：新的抓雞工具（撈網、吸雞機、通道的手）、批次拔毛、新價格、投入口說明
# godot --headless --path . -s res://farm/dread/tests/tools_test.gd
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


func open_zone(p, k: int) -> void:
	for j in k:
		if not p.unlocked[j + 1]:
			p.pool[j] = p.unlock_at(j)
			p._counts_changed()
	await frames(2)


func near_chicken(p, k: int):
	for c in p.chickens:
		if c.zone == k and c.special == "":
			return c
	return null


func pluck_all(p) -> void:
	var n := 0
	while p.held != null and not p.held_naked and n < 500:
		p.pluck()
		n += 1


func run() -> void:
	var p = await fresh()
	# ── 價格
	check(p.cost("helper") == 30.0 and p.cost("autograb") == 60000.0 and p.SELL_BONUS == 0.6, "新價格表生效")
	# ── 一開始只有徒手：沒有工具列、沒有工具分頁、按 2 沒反應
	check(p.tools_owned() == 1 and not p.toolbar.visible, "一開始只有徒手，工具列不出現")
	p._refresh_ledger()
	var tools_tab: Button = p.ledger_tab_btns[3]
	check(not tools_tab.visible, "升級畫面的工具分頁先藏起來")
	p.set_tool(1)
	check(p.tool == 0, "沒拿到撈網按 2 沒反應")
	check(not ("換工具" in p.help_text()), "右下角先不寫換工具")
	# ── 雞寮一樓打開：拿到撈網
	await open_zone(p, 2)
	check(p.tool_owned(1) and p.tool == 1, "雞寮一樓打開就拿到撈網，直接換上")
	p._refresh_ledger()
	check(p.toolbar.visible and tools_tab.visible, "有兩種工具後工具列和工具分頁才出現")
	check("換工具" in p.help_text(), "右下角加上換工具")
	check(p.gear != null, "手上看得到撈網")
	# ── 撈網：一次撈好幾隻，一起拔
	p.money = 1e7
	while p.basket_lv < 5:
		p.buy("basket")
	var ch = near_chicken(p, 2)
	p.debug_pose(ch.node.global_position + Vector3(0, 0, 1.2), 0.0, 0.0)
	await frames(1)
	var sp_before := 0
	p.spawn_special("gold", 2)
	var s_ch = p.chickens.back()
	s_ch.node.global_position = p.player.global_position + Vector3(0, 0, -0.8)
	s_ch.speed = 0.0
	s_ch.target = s_ch.node.position
	await frames(1)
	var left0: int = p.remaining
	p.use()
	check(p.held != null and p.held_n >= 2 and p.held_n <= p.NET_N[0], "揮一下撈到好幾隻（%d 隻）" % p.held_n)
	check(p.held_special == "" and is_instance_valid(s_ch.node) and s_ch in p.chickens, "特殊雞不會被撈網撈走")
	check(left0 - p.remaining == p.held_n, "剩下的雞數少了撈到的數量")
	var single: int = p.PLUCK_CLICKS[p.pluck_lv]
	var want := int(ceil(single * (1.0 + (p.held_n - 1) * p.NET_K[0])))
	check(p.clicks_needed() == want and want < single * p.held_n, "一起拔比一隻一隻拔省（%d 下，原本 %d 下）" % [want, single * p.held_n])
	var n_held: int = p.held_n
	var b0: int = p.basket
	pluck_all(p)
	check(p.held_naked and p.basket == b0 + n_held, "拔完整批都進背簍（%d）" % p.basket)
	# 背簍快滿：撈網只撈得到放得下的數量
	p.basket = p.basket_size() - 2
	p.tool_cd = 0.0
	ch = near_chicken(p, 2)
	p.debug_pose(ch.node.global_position + Vector3(0, 0, 1.2), 0.0, 0.0)
	await frames(1)
	p.use()
	check(p.held_n <= 2, "背簍只剩 2 格就只撈 2 隻（%d）" % p.held_n)
	pluck_all(p)
	p.basket = 0
	# 徒手還是抓得到特殊雞
	p.set_tool(0)
	check(p.gear == null, "換回徒手")
	# ── 雞寮二樓打開：吸雞機
	await open_zone(p, 3)
	check(p.tool_owned(2) and p.tool == 2, "雞寮二樓打開就拿到吸雞機")
	ch = near_chicken(p, 3)
	p.debug_pose(ch.node.global_position + Vector3(0, 0.0, 1.5), 0.0, 0.0)
	await frames(1)
	var t := 0.0
	while not p.vac_locked and t < 20.0:
		p._update_vacuum(0.05, true)
		t += 0.05
		if not p.bundle_open and p.held != null and not p.held_naked:
			pluck_all(p)   # 吸滿一批：拔完再吸
	check(p.vac_locked and t < p.VAC_TIME[0] + 0.3, "按住吸 %.1f 秒會過熱" % t)
	check(p.held != null, "吸到雞了（手上 %d 隻）" % p.held_n)
	p._update_vacuum(0.05, false)
	check(not p.bundle_open, "放開左鍵或過熱，這一批就收口可以拔")
	var ok_pluck: bool = p.held_naked or p.clicks_needed() > 0
	pluck_all(p)
	check(ok_pluck and p.held_naked, "吸到的那批可以一起拔完")
	t = 0.0
	while p.vac_locked and t < 10.0:
		p._update_vacuum(0.1, false)
		t += 0.1
	check(not p.vac_locked, "放著 %.1f 秒冷卻好" % t)
	# ── 通道的手：投餵 1000 隻的獎勵
	p.fed = 1000
	p._check_boons()
	check(p.claw_owned and p.tool_owned(3), "投餵 1000 隻拿到通道的手")
	p.set_tool(3)
	p.basket = 0
	var zc: Rect2 = p.zone_rect(3)
	var cpos := Vector3(zc.get_center().x, p.zone_y(3), zc.get_center().y)
	p.debug_pose(cpos, 0.0, -1.45)
	await frames(1)
	p.tool_cd = 0.0
	p.use()
	check(p.held != null and p.held_n >= 6, "通道的手一次抓一大把（%d 隻）" % p.held_n)
	check(p.tool_cd > 1.0 and p.claw_uses == 1, "用完要等一陣子")
	pluck_all(p)
	# ── 存檔讀回
	var d: Dictionary = JSON.parse_string(JSON.stringify(p.save_data()))
	p.buy("net")
	p.queue_free()
	await frames(2)
	var q = await fresh()
	q.apply_save(d)
	await frames(2)
	check(q.claw_owned and q.tool == 3 and q.claw_uses == 1, "工具和通道的手存檔讀回來")
	q.queue_free()
	await frames(2)
	# ── 舊存檔（第 3 版）：已經過了 1000 隻獎勵的補給通道的手，已買的升級保留
	var o = await fresh()
	o.apply_save({"v": 3, "money": 50.0, "pool": [0, 0, 4000, 15000, 30000, 50000], "unlocked": [true, true, true, false, false, false],
		"pluck_lv": 4, "basket_lv": 4, "autograb_lv": 2, "helpers": 5, "worker_speed_lv": 3, "fed": 1200, "boon_i": 7, "price_mult": 1.3,
		"pieces": [], "pos": [0, 0, 0]})
	await frames(2)
	check(o.claw_owned and o.migrated, "舊存檔過了 1000 隻：補給通道的手")
	check(o.pluck_lv == 4 and o.basket_lv == 4 and o.autograb_lv == 2 and o.helpers == 5 and o.worker_speed_lv == 3, "舊存檔已買的升級全部保留")
	check(absf(o.price_mult - 1.3) < 0.001, "舊存檔拿過的售價加成保留")
	check(o.tool_owned(1) and o.tool == 0, "舊存檔一樓已開：有撈網，手上還是徒手")
	o.queue_free()
	await frames(2)
	# ── 投入口說清楚
	var b = await fresh()
	await open_zone(b, 4)
	b.line_lv = 2
	b.debug_build_demo()
	await frames(2)
	var lbl_ok := true
	var any_floor := false
	for bin in b.bins:
		b._bin_label(bin)
		var txt: String = bin["label"].text
		if bin["dest"] != "" and bin["zone"] > 0:
			any_floor = true
			if not ("收：" in txt and "每秒收" in txt):
				lbl_ok = false
				print("   牌子：", txt.replace("\n", " / "))
	check(any_floor and lbl_ok, "投入口牌子寫收哪一層、每秒幾隻")
	check("不會收雞" in b.PIECE_HELP[b.P_LIFT] and "唯一會自動收雞" in b.PIECE_HELP[b.P_BIN], "零件卡寫清楚：只有投入口會收雞")
	b._refresh_ledger()
	check("只有投入口會收雞" in b.ledger_rows["line"][1].text, "產線卡寫清楚")
	# 升降機不會自己收雞：只有升降機和傳輸帶接到加工機，雞數不變
	var c = await fresh()
	await open_zone(c, 4)
	c.line_lv = 3
	c.place_piece(Vector3i(7, 1, -25), c.P_LIFT, 0, true)
	c.place_piece(Vector3i(7, 0, -25), c.P_STRAIGHT, 1, true)
	var before: Array = c.pool.duplicate()
	for i in 120:
		c._run_automation(0.05)
	check(c.pool == before, "升降機和傳輸帶不會自己收雞")
	print("RESULT ", "PASS" if fails.is_empty() else "FAIL")
	quit(0 if fails.is_empty() else 1)
