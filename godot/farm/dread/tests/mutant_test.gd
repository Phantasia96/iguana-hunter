# 變異第 1 到第 4 階段：什麼時候出現、一定遇得到、咬手、拔光才發現、存檔
# godot --headless --path . -s res://farm/dread/tests/mutant_test.gd
extends SceneTree

var fails: Array[String] = []
var p


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails.append(what)


func _initialize() -> void:
	run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func share(n: int) -> Array:
	var c := [0, 0, 0, 0, 0]
	for i in n:
		c[p.roll_mut()] += 1
	return c


# 親手抓一隻、拔光，回傳點了幾下
func catch_and_pluck() -> int:
	p.basket = 0
	if not p.grab(p.chickens[0]):
		return -1
	var n := 0
	while not p.held_naked and n < 50:
		p.pluck()
		n += 1
	return n


func run() -> void:
	p = load("res://farm/dread/chicken_proto.tscn").instantiate()
	root.add_child(p)
	await frames(3)
	check(share(300) == [300, 0, 0, 0, 0] and p.mut_due() == 0, "一開始全部正常")
	check(catch_and_pluck() == 8 and p.held.mut == 0, "正常雞拔 8 下")
	# 餵到第 1 階段：下一隻一定是
	p.fed = p.MUT_FED[1]
	check(catch_and_pluck() == 8 and p.held.mut == 1, "餵 50 隻後，下一隻親手抓的一定是第 1 階段")
	check(p.mut_seen == 1 and p.reveal_t > 2.0 and "縫" in p.note_label.text, "拔光才發現，停下來讓你看")
	check(p.mut_due() == 0, "之後照機率")
	var c := share(4000)
	check(c[2] == 0 and absf(c[1] / 4000.0 - 0.18) < 0.03, "第 1 階段約 18%%（%s）" % str(c))
	# 第 2 階段：咬手、多拔一下、眼睛先閉後開
	p.fed = p.MUT_FED[2]
	check(p.grab(p.chickens[0]) == false, "背簍滿了不能抓")
	check(catch_and_pluck() == 9 and p.held.mut == 2 and p.bit, "第 2 階段會咬手，要拔 9 下")
	var shut = p.held.naked.mesh
	await create_timer(1.1).timeout
	check(p.held.naked.mesh != shut and p.held.naked.mesh == p.held._open_mesh, "肚皮上的眼睛先閉著再睜開")
	check(p.mut_seen == 2, "記得看過第 2 階段")
	c = share(4000)
	check(absf(c[1] / 4000.0 - 0.14) < 0.03 and absf(c[2] / 4000.0 - 0.14) < 0.03, "兩階段各約 14%%（%s）" % str(c))
	# 第 3 階段：把毛搶回去
	p.fed = p.MUT_FED[3]
	check(catch_and_pluck() == 10 and p.held.mut == 3 and p.bit, "第 3 階段把兩把毛搶回去，要拔 10 下")
	check(p.mut_seen == 3 and "手" in p.note_label.text, "第 3 階段的說明")
	# 第 4 階段：自己也在拔，之後每隻說一句話
	p.fed = p.MUT_FED[4]
	check(catch_and_pluck() == 4 and p.held.mut == 4, "第 4 階段幫你拔，只要 4 下")
	check(p.mut_seen == 4 and p.mut_due() == 0 and "外婆的臉" in p.note_label.text, "第 4 階段的說明")
	p.basket = 0
	p.chickens[0].mut = 4
	catch_and_pluck()
	check(p.note_label.text.begins_with("外婆：「"), "之後每一隻都說一句話（%s）" % p.note_label.text)
	p.pluck_lv = p.PLUCK_CLICKS.size() - 1
	for m in [3, 4]:
		p.chickens[0].mut = m
		var k := catch_and_pluck()
		check(k >= 1 and k <= 3 and p.held_naked, "手勁滿級時第 %d 階段也拔得完（%d 下）" % [m, k])
	p.pluck_lv = 0
	c = share(6000)
	check(absf(c[3] / 6000.0 - 0.08) < 0.02 and absf(c[4] / 6000.0 - 0.03) < 0.015, "第 3、4 階段約 8%%、3%%（%s）" % str(c))
	p.spawn_special("gold", 0)
	check(p.chickens.back().mut == 0, "特殊雞不變異")
	p._remove_real(p.chickens.back())
	# 變異的雞不逃，轉過來盯著你；怪事裡全部的雞也要面向你
	var ch = p.Chicken.new()
	ch.mut = 1
	ch.node = p._make_chicken(false, 1)
	p.add_child(ch.node)
	p.chickens.append(ch)
	ch.node.position = Vector3(1, 0, -5)
	p.debug_pose(Vector3(1.0, 0, -3.8), 0.0, -0.4)
	for i in 60:
		p._update_chickens(0.1)
	var to: Vector3 = p.player.global_position - ch.node.global_position
	to.y = 0
	check(ch.node.position.distance_to(Vector3(1, 0, -5)) < 0.01, "變異的雞不逃")
	check((-ch.node.global_basis.z).dot(to.normalized()) > 0.95, "變異的雞面向你")
	# 長手的慢慢走到你旁邊
	ch.mut = 3
	ch.node.position.z = -8.0
	p.debug_pose(Vector3(1.0, 0, -4.0), 0.0, -0.4)
	for i in 100:
		p._update_chickens(0.1)
	var gap: float = Vector2(ch.node.position.x - p.player.position.x, ch.node.position.z - p.player.position.z).length()
	check(gap > 1.3 and gap < 1.7, "長手的走到你旁邊停下來（%.2f 公尺）" % gap)
	p.watch_t = 5.0
	for i in 30:
		p._update_chickens(0.1)
	var ok := true
	for x in p.chickens:
		var d: Vector3 = p.player.global_position - x.node.global_position
		d.y = 0
		ok = ok and (-x.node.global_basis.z).dot(d.normalized()) > 0.9
	check(ok, "「同時轉過頭來看你」時，每一隻都面向你")
	# 用工具一次抓一批：最深的那隻拿在前面
	p.held.queue_free()
	p.held = null
	p.held_naked = false
	p.basket = 0
	var got: Array = p.chickens.slice(0, 3)
	for g in got:
		g.mut = 0
	got[1].mut = 2
	p._take_bundle(got, 0.5)
	check(p.held.mut == 2 and p.held_extra_muts == [0, 0], "一批裡變異最深的在最前面")
	check(p.clicks_needed() == int(ceil(8 * 2.0)) + 1, "一批裡有咬人的，多拔一下")
	# 存檔
	var d: Dictionary = JSON.parse_string(JSON.stringify(p.save_data()))
	p.queue_free()
	await frames(2)
	p = load("res://farm/dread/chicken_proto.tscn").instantiate()
	root.add_child(p)
	await frames(3)
	p.apply_save(d)
	check(p.mut_seen == 4 and p.mut_due() == 0, "讀檔後不會重複第一次的演出")
	# 舊存檔（已經餵很多）：先遇到第 1 階段，再遇到第 2 階段
	p.mut_seen = 0
	check(p.mut_due() == 1, "舊存檔從第 1 階段開始遇到")
	# 都不餵：抓滿 1,000 隻以後偶爾有第 1 階段
	p.fed = 0
	p.remaining = p.TOTAL - p.MUT_CAUGHT
	c = share(4000)
	check(p.mut_stage() == 1 and c[2] == 0 and c[1] > 120 and c[1] < 380, "都不餵也會遇到第 1 階段，但很少（%s）" % str(c))
	print("RESULT ", "PASS" if fails.is_empty() else "FAIL")
	quit(0 if fails.is_empty() else 1)
