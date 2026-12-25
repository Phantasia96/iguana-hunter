# 第一次玩的玩家走一遍：開場 → 抓一隻 → 走去加工機賣 → 買幫手 → 看收入 →
# 院子抓完 → 走進圍欄區 → 雞群裡的雞都抓得到 → 走進雞寮一樓。
# 全程用「按住前進鍵」走路（有碰撞），不瞬移；卡住就算失敗。
# godot --headless --path . -s res://farm/dread/tests/playtest_test.gd
extends SceneTree

var p
var fails: Array[String] = []


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails.append(what)


func _initialize() -> void:
	p = load("res://farm/dread/chicken_proto.tscn").instantiate()
	root.add_child(p)
	run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame


# 一個點一個點走過去；回傳有沒有走到
func walk(points: Array, label: String) -> bool:
	for t in points:
		var target: Vector3 = t
		var stuck := 0
		var last: Vector3 = p.player.position
		var ok := false
		for i in 1200:
			var d: Vector3 = target - p.player.position
			d.y = 0
			if d.length() < 0.35:
				ok = true
				break
			p.yaw = atan2(-d.x, -d.z)
			Input.action_press("ui_up")
			await physics_frame
			if i % 30 == 29:
				if p.player.position.distance_to(last) < 0.15:
					stuck += 1
					if stuck >= 3:
						break
				else:
					stuck = 0
				last = p.player.position
		Input.action_release("ui_up")
		if not ok:
			print("     卡在 ", p.player.position, " 要去 ", target)
			check(false, label)
			return false
	check(true, label)
	return true


func face(target: Vector3) -> void:
	var d: Vector3 = target - p.cam.global_position
	p.yaw = atan2(-d.x, -d.z)
	p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	p.player.rotation.y = p.yaw
	p.cam.rotation.x = p.pitch


# 場上「不是真的雞」的雞模型（飛來飛去的那種）
func chicken_nodes() -> int:
	var real := {}
	for ch in p.chickens:
		real[ch.node] = true
	var n := 0
	for c in p.get_children():
		if c is Node3D and c.has_node("Waddle") and not real.has(c):
			n += 1
	return n


func nearest_real() -> Variant:
	var best = null
	for ch in p.chickens:
		if ch.zone == 0 and (best == null or ch.node.position.distance_to(p.player.position) < best.node.position.distance_to(p.player.position)):
			best = ch
	return best


func run() -> void:
	await frames(5)
	p.calm = true   # 測試時雞不要跑
	# 聲音都載得進來
	var missing := []
	for n in ["cluck_0", "buk_0", "squawk", "pluck_0", "pluck_done", "step_grass_0", "step_wood_0", "coin", "machine_sell",
			"chute_feed", "gate_open", "ui_click", "ui_buy", "ui_denied", "ledger_open", "belt_place", "belt_remove",
			"unlock", "reward", "stinger", "loop_machine", "loop_chute", "loop_flock", "amb_day", "amb_dark", "music_day", "music_dark"]:
		if p._snd(n) == null:
			missing.append(n)
	check(missing.is_empty(), "聲音都載得進來（缺 %s）" % str(missing))
	check(p.mus_day.playing and p.amb_day.playing, "白天的配樂和環境音在播")
	# 1. 走進院子抓一隻
	var ch = nearest_real()
	await walk([Vector3(-1, 0, -2.0), ch.node.position + Vector3(0, 0, 1.3)], "走進院子到雞旁邊")
	face(ch.node.position + Vector3(0, 0.3, 0))
	await frames(2)
	check("抓" in p._prompt(), "看著雞時有「抓」的提示（%s）" % p._prompt())
	check(p.grab(), "抓得起來")
	for i in 8:
		p.pluck()
	check(p.held_naked and p.basket == 1, "拔光的雞拿在手上")
	check("加工機" in p._prompt(), "拔光以後有告訴你拿去哪裡（%s）" % p._prompt())
	# 2. 走去加工機賣（從院子東邊的口出去）
	await walk([Vector3(3.5, 0, -7.6), Vector3(6.2, 0, -7.6), Vector3(7.6, 0, -7.5)], "從院子走到加工機")
	check("加工機" in p._prompt(), "加工機旁邊有提示（%s）" % p._prompt())
	var flying_before: int = chicken_nodes()
	p.interact()
	await frames(1)
	var added: int = chicken_nodes() - flying_before - 1   # 手上那隻飛過去（算 1 隻）
	check(p.money > 0.0 and p.sold == 1, "賣掉了")
	check(added <= 0, "賣一隻雞不會多變出一隻雞（多了 %d 個節點）" % added)
	check(p.held == null, "手空了")
	# 3. 買一個幫手，等一下，左上角每秒收入不是 0
	p.money = 100
	check(p.buy("helper"), "買得起第一個幫手")
	for i in 40:
		await frames(60)
		if p.worker_delivered >= 1:
			break
	await frames(30)
	check(p.worker_delivered >= 1, "幫手送了雞（%d）" % p.worker_delivered)
	var rt: String = p.rate_label.text
	check(rt != "" and rt != "每秒 $0" and rt != "每秒 $0.00", "左上角看得到每秒收入（%s）" % rt)
	# 4. 院子抓完：圍欄區打開，有大標題
	p.pool[0] = p.unlock_at(0)
	p._counts_changed()
	await frames(5)
	check(p.unlocked[1], "圍欄區打開了")
	check("打開了" in p.banner.text and p.banner.modulate.a > 0.1, "有大標題（%s）" % p.banner.text)
	# 5. 走進圍欄區（從院子北邊的口、穿過門）
	await walk([Vector3(6.0, 0, -7.6), Vector3(3.5, 0, -7.6), Vector3(3.0, 0, -11.5), Vector3(3.0, 0, -14.5), Vector3(3.0, 0, -17.2)], "從院子走進圍欄區")
	# 6. 圍欄區裡看得到的雞，每一隻都抓得到
	var mm: MultiMesh = p.zone_flocks[1]
	var tried := 0
	var got := 0
	var miss := []
	for i in mini(mm.visible_instance_count, 600):
		if p.zone_flock_gone[1][i] == 1:
			continue
		var fp: Vector3 = p.zone_flock_pos[1][i]
		if fp.distance_to(p.player.position) > 4.0:
			continue
		tried += 1
		var stand: Vector3 = fp + (p.player.position - fp).normalized() * 1.2
		p.debug_pose(Vector3(stand.x, 0, stand.z), 0.0, 0.0)
		face(fp + Vector3(0, 0.3, 0))
		p.held = null
		p.held_naked = false
		p.basket = 0
		if p.grab():
			got += 1
		else:
			miss.append(fp)
		if tried >= 25:
			break
	check(tried > 5 and got == tried, "圍欄區雞群裡的雞都抓得到（%d / %d）" % [got, tried])
	if not miss.is_empty():
		print("     抓不到：", miss.slice(0, 5))
	# 7. 雞寮一樓：開門、走進去
	p.held = null
	p.basket = 0
	p.pool[1] = p.unlock_at(1)
	p._counts_changed()
	await frames(5)
	check(p.unlocked[2], "雞寮一樓打開了")
	p.debug_pose(Vector3(3.0, 0, -17.5), 0.0, 0.0)
	await frames(2)
	await walk([Vector3(6.5, 0, -19.5), Vector3(6.5, 0, -22.8), Vector3(6.5, 0, -25.0)], "從圍欄區走進雞寮一樓")
	# 8. 圍欄都有碰撞：從院子裡往西邊、南邊的圍欄直直走，不會穿出去
	p.debug_pose(Vector3(-6, 0, -8), 0.0, 0.0)
	await frames(2)
	await walk_blocked(Vector3(-12, 0, -8), "院子西邊的圍欄擋得住")
	p.debug_pose(Vector3(-6, 0, -5), 0.0, 0.0)
	await walk_blocked(Vector3(-6, 0, 0), "院子南邊的圍欄擋得住")
	p.debug_pose(Vector3(-2, 0, -18.5), 0.0, 0.0)
	await walk_blocked(Vector3(-2, 0, -14.0), "圍欄區南邊的圍欄擋得住")
	print("RESULT ", "PASS" if fails.is_empty() else "FAIL")
	quit(0 if fails.is_empty() else 1)


func walk_blocked(target: Vector3, label: String) -> void:
	for i in 300:
		var d: Vector3 = target - p.player.position
		d.y = 0
		p.yaw = atan2(-d.x, -d.z)
		Input.action_press("ui_up")
		await physics_frame
	Input.action_release("ui_up")
	check(p.player.position.distance_to(target) > 1.0, label + "（停在 %s）" % p.player.position)
