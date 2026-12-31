# 測試 10 萬隻雞版本的整輪流程：
# 抓、拔毛、送加工機、丟通道、升級、自動化把數字減到 0、怪事和好處都有發生、
# 地窖打開、走下去、觸發結尾。
# godot --headless --path . -s res://farm/dread/tests/chicken_test.gd
extends SceneTree

var p
var frame := 0
var fails: Array[String] = []


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails.append(what)


func _initialize() -> void:
	p = load("res://farm/dread/chicken_proto.tscn").instantiate()
	root.add_child(p)


func aim_at_nearest() -> void:
	var best = null
	for ch in p.chickens:
		if best == null or ch.node.position.distance_to(p.player.position) < best.node.position.distance_to(p.player.position):
			best = ch
	# 站到雞旁邊、看著牠（測試時讓雞不要跑）
	p.calm = true
	var pos: Vector3 = best.node.position + Vector3(0, 0, 1.2)
	p.debug_pose(pos, 0.0, -0.75)


func catch_one() -> bool:
	aim_at_nearest()
	if not p.grab():
		return false
	for i in 8:
		p.pluck()
	p.basket = 0
	return true


var walk_from := Vector3.ZERO


func _process(_d: float) -> bool:
	frame += 1
	if frame == 3:
		check(p.remaining == 100000, "starts at 100,000")
		check(p.chickens.size() == 100, "100 real chickens in the yard")
		check(p.gates[1] != null and not p.unlocked[1], "the run gate starts locked")
		aim_at_nearest()
	if frame == 6:
		check(p.grab(), "grab a chicken")
		check(p.remaining == 99999, "count drops to 99,999")
		check(p.chickens.size() == 99, "the yard does not refill")
		for i in 8:
			p.pluck()
		check(p.basket == 1 and p.held != null and p.held_naked, "8 plucks: the naked chicken stays in hand and counts as basket")
		check(not p.grab(), "basket of 1 is full: can't grab another")
		p.debug_pose(p.MACHINE_POS + Vector3(-2.0, 0, 0), 0.0, 0.0)
	if frame == 8:
		p.interact()
		check(p.money > 0.99 and p.sold == 1, "machine pays for it")
		check(p.held == null, "the naked chicken leaves the hand")
		p.money = 10000
		check(p.buy("basket") and p.buy("pluck"), "buy upgrades")
		aim_at_nearest()
	if frame == 10:
		p.grab()
		for i in 8:
			p.pluck()
		p.debug_pose(p.CHUTE_POS + Vector3(0, 0, -1.5), 0.0, 0.0)
	if frame == 12:
		var before: float = p.money
		p.interact()
		check(p.fed == 1 and p.money > before, "chute takes it and pays a little")
		# 院子抓到剩 10 隻
		var guard := 0
		while p.pool[0] > 11 and guard < 200:
			catch_one()
			guard += 1
		check(not p.unlocked[1], "still locked with 11 left")
		catch_one()
		check(p.unlocked[1] and p.gates[1] == null, "catching 90 opens the run gate")
		check(p.chickens.size() == 10 + p.ZONE_REAL[1], "real chickens appear in the run")
		# 自己蓋：投入口 → 直的 → 轉彎 → 加工機
		var m0: float = p.money
		check(p.place_piece(Vector3i(5, 0, -18), p.P_BIN, 2), "place a bin")
		check(p.money == m0 - 40.0, "a bin costs $40")
		check(p.bins.size() == 1 and p.bins[0]["dest"] == "", "a lone bin is not connected")
		check(not p._reachable(1), "helpers can't reach the run without a belt")
		for z in range(-17, -8):
			p.place_piece(Vector3i(5, 0, z), p.P_STRAIGHT, 2)
		p.place_piece(Vector3i(5, 0, -8), p.P_RIGHT, 1)
		check(p.bins[0]["dest"] == "", "a wrong turn breaks the line")
		var m1: float = p.money
		check(p.remove_piece(Vector3i(5, 0, -8)) and p.money == m1 and p.stock[p.P_RIGHT] == 1, "removing puts the piece in storage")
		check(p.place_piece(Vector3i(5, 0, -8), p.P_RIGHT, 1) and p.money == m1 and p.stock[p.P_RIGHT] == 0, "placing from storage is free")
		p.remove_piece(Vector3i(5, 0, -8))
		p.place_piece(Vector3i(5, 0, -8), p.P_LEFT, 1)
		p.place_piece(Vector3i(6, 0, -8), p.P_STRAIGHT, 1)
		p.place_piece(Vector3i(7, 0, -8), p.P_STRAIGHT, 1)
		check(p.bins[0]["dest"] == "machine", "the line reaches the machine")
		check(p.bins[0]["zone"] == 1 and p._reachable(1), "helpers can now reach the run")
		check(not p.place_piece(Vector3i(5, 0, -12), p.P_STRAIGHT, 2), "can't build on an occupied cell")
		check(not p.place_piece(Vector3i(0, 1, 0), p.P_STRAIGHT, 2), "can't build upstairs outside the coop")
		# 投入口
		p.basket = 3
		p.debug_pose(Vector3(5.5, 0, -16.6), 0.0, 0.0)
	if frame == 14:
		var sold_before: int = p.sold
		p.interact()
		check(p.sold == sold_before + 3, "the run's bin sells the basket")
		check(p.belt_flow.size() > 0, "chickens ride the belt")
		# 直接打開到四樓，試走樓梯
		for k in range(2, 6):
			p._unlock(k)
		check(p.gates[3] == null, "stair barriers removed")
		# 幫手：自己走去抓、拔毛、送貨（測試時走快一點）
		p.helper_mult = 6.0
		p.buy("helper", true)
		p.buy("helper", true)
		walk_from = Vector3(p.LANE_X[0], 0.05, p.RAMP_Z.x + 0.8)
		p.debug_pose(walk_from, 0.0, 0.0)
		Input.action_press("ui_up")
	if frame == 14 + 500:
		Input.action_release("ui_up")
		print("     player after stairs: ", p.player.position)
		for i in p.player.get_slide_collision_count():
			var col = p.player.get_slide_collision(i)
			print("     hit ", col.get_collider(), " at ", col.get_position(), " n ", col.get_normal(), " shape pos ", col.get_collider().global_position)
		check(p.player.position.y > 2.2, "can walk up the stairs to the second floor")
		print("     worker states: ", p.workers.map(func(w): return w["state"] + "@" + str(w["where"]) + " pos " + str(w["node"].position) + " path " + str(w["path"]) + " zone " + str(w["zone"])), " delivered ", p.worker_delivered)
		# 樓上的投入口：升降機往下，併進一樓那條線
		p.place_piece(Vector3i(7, 1, -25), p.P_BIN, 1, true)
		p.place_piece(Vector3i(8, 1, -25), p.P_LIFT, 2, true)
		for z in range(-25, -8):
			p.place_piece(Vector3i(8, 0, z), p.P_STRAIGHT, 2, true)
		p.place_piece(Vector3i(9, 0, -24), p.P_BIN, 3, true)
		var ok_all := true
		for b in p.bins:
			ok_all = ok_all and b["dest"] == "machine"
		check(ok_all and p.bins.size() == 3, "lift and side-merge both reach the machine")
		check(p._reachable(2) and p._reachable(3) and not p._reachable(4), "only zones with a connected bin are reachable")
		# 三樓、四樓也接上，然後快轉
		p.place_piece(Vector3i(10, 2, -25), p.P_BIN, 1, true)
		p.place_piece(Vector3i(11, 2, -25), p.P_LIFT, 2, true)
		p.place_piece(Vector3i(11, 1, -25), p.P_LIFT, 2, true)
		p.place_piece(Vector3i(12, 3, -25), p.P_BIN, 3, true)
		p.place_piece(Vector3i(11, 3, -25), p.P_LIFT, 2, true)
		# 這條一路拉到通道（餵外婆）
		for z in range(-25, 2):
			p.place_piece(Vector3i(11, 0, z), p.P_STRAIGHT, 2, true)
		p.place_piece(Vector3i(11, 0, 2), p.P_RIGHT, 3, true)
		for x in range(-5, 11):
			p.place_piece(Vector3i(x, 0, 2), p.P_STRAIGHT, 3, true)
		check(p._reachable(4) and p._reachable(5), "upper floors reach down through stacked lifts")
		var to_chute := 0
		for b in p.bins:
			if b["dest"] == "chute":
				to_chute += 1
		check(to_chute == 2, "a long belt can end at the chute")
		p.buy("route", true)
		for i in 5:
			p.buy("line", true)
		p.line_mult = 2000.0
	if frame > 520 and frame < 8000 and p.finished and (p.depth >= p.MAX_DEPTH or p.endings.table != null) and not p.ending:
		check(p.remaining == 0, "count reaches 0")
		check(p.worker_delivered > 0, "helpers walk, catch, pluck and deliver on their own (%d)" % p.worker_delivered)
		check(p.event_i == p.EVENTS.size(), "all strange events happened")
		check(p.boon_i == p.BOONS.size(), "all feeding boons happened")
		check(p.sell_i > 0, "selling milestones paid out (%d)" % p.sell_i)
		if p.endings.kind() == "home":      # 餵得夠多：地窖不開，外婆擺好飯桌
			check(p.depth < p.MAX_DEPTH, "well fed: the cellar stays shut and the table is set")
			var tp: Vector3 = p.endings.table.to_global(Vector3(0, 0, 1.5))
			p.debug_pose(tp, 0.0, 0.0)
		else:
			check(p.cellar_pit.visible, "cellar opens after the last chicken")
			p.debug_pose(Vector3(2.0, -4.1, 1.2), PI * 0.5, 0.0)
		frame = 9000
	if frame == 9010:
		check(p.endings.near_table() if p.endings.kind() == "home" else p._near_heart(), "can reach grandma")
		if not p.ending:
			p.interact()
		check(p.ending, "the ending starts (%s)" % p.endings.kind())
		print("RESULT ", "PASS" if fails.is_empty() else "FAIL")
		quit(0 if fails.is_empty() else 1)
	if frame == 8000:
		print("     finished ", p.finished, " remaining ", p.remaining, " fed ", p.fed, " sold ", p.sold, " kind ", p.endings.kind())
		print("     pools ", p.pool, " workers ", p.workers.map(func(w): return w["state"] + "@" + str(w["where"]) + " zone " + str(w["zone"]) + " path " + str(w["path"].size())))
		check(false, "finished within time")
		quit(1)
	return false
