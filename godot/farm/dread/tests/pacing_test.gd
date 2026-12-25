# 第 3 輪：節奏相關的規則
# godot --headless --path . -s res://farm/dread/tests/pacing_test.gd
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
	var tot := 0
	for v in p.ZONE_POOL:
		tot += v
	check(tot == 100000, "各區加起來還是 10 萬隻（%d）" % tot)
	check(p.ZONE_POOL[1] < p.ZONE_POOL[2] and p.ZONE_POOL[4] < p.ZONE_POOL[5], "第二區變小、越後面越大")
	# 開到雞寮一樓
	p.pool[0] = p.unlock_at(0)
	p._counts_changed()
	p.pool[1] = p.unlock_at(1)
	p._counts_changed()
	p.money = 1e9
	p.buy("line")
	# 投入口：越多越貴、最多 8 個
	var c0: float = p.piece_cost(p.P_BIN)
	p.place_piece(Vector3i(5, 0, -18), p.P_BIN, 2)
	for z in range(-17, -8):
		p.place_piece(Vector3i(5, 0, z), p.P_STRAIGHT, 2)
	p.place_piece(Vector3i(5, 0, -8), p.P_LEFT, 1)
	p.place_piece(Vector3i(6, 0, -8), p.P_STRAIGHT, 1)
	p.place_piece(Vector3i(7, 0, -8), p.P_STRAIGHT, 1)
	check(p.piece_cost(p.P_BIN) == c0 * 3.0, "第二個投入口貴三倍（%s → %s）" % [c0, p.piece_cost(p.P_BIN)])
	var r1: float = p.auto_rate()
	# 第二個投入口從旁邊併進同一條線
	p.place_piece(Vector3i(4, 0, -17), p.P_BIN, 1)
	check(p.auto_rate() > r1 * 1.9, "兩個投入口，產線兩倍（%.1f → %.1f）" % [r1, p.auto_rate()])
	var placed := 2
	for x in range(-8, 0):
		if p.place_piece(Vector3i(x, 0, -19), p.P_BIN, 2):
			placed += 1
	check(placed == p.MAX_BINS and p.bin_count() == p.MAX_BINS, "投入口最多 %d 個（放了 %d）" % [p.MAX_BINS, placed])
	# 特殊雞：幫手不抓，親手抓
	p.calm = true
	p.spawn_special("gold", 2)
	var g = p.chickens.back()
	check(g.special == "gold", "金雞出現了")
	var w := {"where": "yard", "node": p.player, "zone": 0}
	var claimed_gold := false
	for i in 20:
		if p._pick_target({"where": "yard", "node": p.player, "zone": 0, "path": [], "target": null}):
			pass
	check(not g.claimed, "幫手不會去抓金雞")
	p.debug_pose(g.node.position + Vector3(0, 0, 1.2), 0.0, -0.75)
	g.speed = 0.0
	await frames(1)
	p.held = null
	p.basket = 0
	var aimed = p._aimed_chicken()
	check(aimed == g, "準心對到金雞")
	check(p.grab() and p.held_special == "gold", "抓起金雞")
	for i in 9:
		p.pluck()
	check(not p.held_naked, "金雞要拔 10 下，不會因為手勁變少")
	p.pluck()
	check(p.held_naked and p.basket_specials == ["gold"], "拔光了")
	var m0: float = p.money
	p.deliver(false)
	check(p.money - m0 >= 50.0 * p.price(), "賣金雞給一大筆錢（+%s）" % p.fmt(p.money - m0))
	# 尖叫雞：兩倍速
	p.spawn_special("scream", 2)
	var s = p.chickens.back()
	p.debug_pose(s.node.position + Vector3(0, 0, 1.2), 0.0, -0.75)
	s.speed = 0.0
	s.target = s.node.position
	await frames(1)
	p.debug_pose(s.node.position + Vector3(0, 0, 1.2), 0.0, -0.75)
	var r0: float = p.per_bin_rate()
	if p.grab():
		for i in 8:
			p.pluck()
		p.deliver(false)
	check(p.frenzy_t > 0.0 and p.per_bin_rate() == r0 * 2.0, "尖叫雞送出去後產線兩倍速")
	# 紅泥雞：丟進通道算 200 隻
	p.spawn_special("mud", 2)
	var m = p.chickens.back()
	m.speed = 0.0
	m.target = m.node.position
	p.debug_pose(m.node.position + Vector3(0, 0, 1.2), 0.0, -0.75)
	await frames(1)
	p.debug_pose(m.node.position + Vector3(0, 0, 1.2), 0.0, -0.75)
	var f0: int = p.fed
	if p.grab():
		for i in 6:
			p.pluck()
		p.deliver(true)
	check(p.fed - f0 >= 200, "紅泥雞丟進通道算 200 隻（+%d）" % (p.fed - f0))
	# 怪事：第一件很早
	check(p.EVENTS[0][0] >= 99900, "第一件怪事在抓幾十隻之內就會發生")
	p.queue_free()
	await frames(2)
	# 舊存檔（第 1 版）換算
	var q = await fresh()
	q.apply_save({"money": 777.0, "pool": [10, 90, 9000, 20000, 30000, 40000], "unlocked": [true, true, true, false, false, false],
		"event_i": 2, "helpers": 1, "pieces": [], "pos": [0, 0, 0]})
	check(q.migrated, "認得出是舊版存檔")
	check(q.pool[1] == 40 and q.pool[2] == 4500 and q.pool[5] == 50000, "各區照比例換算（%s）" % str(q.pool))
	check(q.unlocked[2] and not q.unlocked[3], "打開的區不變")
	check(is_equal_approx(q.money, 777.0) and q.helpers == 1, "錢和幫手保留")
	var left := 0
	for v in q.pool:
		left += v
	var expect := 0
	while expect < q.EVENTS.size() and left <= q.EVENTS[expect][0]:
		expect += 1
	check(q.event_i == expect, "怪事進度照新的清單重算（%d）" % q.event_i)
	print("RESULT ", "PASS" if fails.is_empty() else "FAIL")
	quit(0 if fails.is_empty() else 1)
