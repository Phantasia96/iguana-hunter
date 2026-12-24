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
		check(p.basket == 1 and p.held == null, "8 plucks puts it in the basket")
		p.debug_pose(p.MACHINE_POS + Vector3(-2.0, 0, 0), 0.0, 0.0)
	if frame == 8:
		p.interact()
		check(p.money > 0.99 and p.sold == 1, "machine pays for it")
		p.money = 10000
		check(p.buy("basket") and p.buy("pluck") and p.buy("helper"), "buy upgrades")
		check(not p.buy("belt"), "belt can't reach a locked zone")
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
		check(p.chickens.size() == 10 + 30, "30 real chickens appear in the run")
		check(p.buy("belt", true) and p.belt_lv == 1, "belt reaches the run")
		# 投入口
		p.basket = 3
		p.debug_pose(p.BIN_POS[1] + Vector3(0, 0, 1.0), 0.0, 0.0)
	if frame == 14:
		var sold_before: int = p.sold
		p.interact()
		check(p.sold == sold_before + 3, "the run's bin sells the basket")
		# 直接打開到四樓，試走樓梯
		for k in range(2, 6):
			p._unlock(k)
		check(p.gates[3] == null, "stair barriers removed")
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
		# 快轉：給一條很快的產線、接到最上面，全部送進通道
		for k in 5:
			p.buy("belt", true)
		p.buy("route", true)
		for i in 5:
			p.buy("line", true)
		p.line_mult = 2000.0
	if frame > 520 and frame < 3000 and p.finished and p.depth >= p.MAX_DEPTH and not p.ending:
		check(p.remaining == 0, "count reaches 0")
		check(p.event_i == p.EVENTS.size(), "all strange events happened")
		check(p.boon_i == p.BOONS.size(), "all feeding boons happened")
		check(p.cellar_pit.visible, "cellar opens after the last chicken")
		p.debug_pose(Vector3(2.0, -4.1, 1.2), PI * 0.5, 0.0)
		frame = 4000
	if frame == 4010:
		check(p._near_heart(), "can reach the mother")
		p.interact()
		check(p.ending and "餵了她" in p.ending_text, "ending mentions how many were fed")
		print("RESULT ", "PASS" if fails.is_empty() else "FAIL")
		quit(0 if fails.is_empty() else 1)
	if frame == 3000:
		check(false, "finished within time")
		quit(1)
	return false
