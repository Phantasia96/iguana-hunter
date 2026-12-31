# 跳、傳輸帶碰撞、幫手踩過傳輸帶、加工機／通道的入口
# godot --headless --path . -s res://farm/dread/tests/move_test.gd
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


func phys(n: int) -> void:
	for i in n:
		await physics_frame


func fresh() -> Node:
	var p = load("res://farm/dread/chicken_proto.tscn").instantiate()
	root.add_child(p)
	await frames(3)
	return p


func space(on: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_SPACE
	e.physical_keycode = KEY_SPACE
	e.pressed = on
	Input.parse_input_event(e)


func open_to_coop(p) -> void:
	p.pool[0] = p.unlock_at(0)
	p._counts_changed()
	p.pool[1] = p.unlock_at(1)
	p._counts_changed()
	await frames(2)


func run() -> void:
	var p = await fresh()
	# ── 跳的高度
	p.debug_pose(Vector3(-2, 0.05, -10), 0.0, 0.0)
	await phys(20)
	var y0: float = p.player.position.y
	space(true)
	var top := y0
	for i in 60:
		await physics_frame
		top = maxf(top, p.player.position.y)
	space(false)
	await phys(90)      # 機器很忙時放開得比較晚，多等一下再看有沒有落地
	check(top - y0 > 1.0 and top - y0 < 1.4, "跳大約 1.1 公尺高（%.2f）" % (top - y0))
	check(absf(p.player.position.y - y0) < 0.05, "落回地上")
	# ── 還沒打開的圍欄區：門跳不過去
	var gz: float = p.gates[1]["body"].position.z
	p.debug_pose(Vector3(3.0, 0.05, gz + 1.5), 0.0, 0.0)
	await phys(10)
	Input.action_press("ui_up")
	space(true)
	await phys(150)
	space(false)
	Input.action_release("ui_up")
	await phys(20)
	check(p.player.position.z > gz, "還沒打開的門跳不過去（z %.2f，門 %.2f）" % [p.player.position.z, gz])
	# ── 傳輸帶有碰撞
	await open_to_coop(p)
	for x in range(-4, 1):
		p.place_piece(Vector3i(x, 0, -6), p.P_STRAIGHT, 1, true)
	p.debug_pose(Vector3(-1.5, 0.05, -3.8), 0.0, 0.0)
	await phys(10)
	Input.action_press("ui_up")
	await phys(90)
	Input.action_release("ui_up")
	check(p.player.position.z > -5.1, "走路過不了傳輸帶（z %.2f）" % p.player.position.z)
	Input.action_press("ui_up")
	space(true)
	await phys(25)
	space(false)
	await phys(80)
	Input.action_release("ui_up")
	check(p.player.position.z < -7.0, "跳得過傳輸帶（z %.2f）" % p.player.position.z)
	# 站在傳輸帶上
	p.debug_pose(Vector3(-2.5, 1.2, -5.5), 0.0, 0.0)
	await phys(60)
	check(absf(p.player.position.y - p.BELT_H) < 0.15, "可以站在傳輸帶上（y %.2f）" % p.player.position.y)
	# 腳下不能放零件
	p.debug_pose(Vector3(-6.5, 0.05, -9.5), 0.0, 0.0)
	await phys(10)
	check(not p.place_piece(Vector3i(-7, 0, -10), p.P_STRAIGHT, 0, true), "站著的格子不能放零件")
	check(p.place_piece(Vector3i(-7, 0, -12), p.P_STRAIGHT, 0, true), "旁邊的格子可以放")
	# ── 加工機：從西邊接過去，雞從那一面的入口進去
	p.place_piece(Vector3i(7, 0, -8), p.P_STRAIGHT, 1, true)
	var pc: Dictionary = p.pieces[Vector3i(7, 0, -8)]
	var last: Vector3 = pc["path"][pc["path"].size() - 1]
	var mouth: Vector3 = pc["path"][pc["path"].size() - 2]
	check(pc["dest"] == "machine", "接到加工機")
	check(absf(mouth.x - (p.MACHINE_POS.x - p.MACHINE_HALF)) < 0.1 and absf(mouth.y - p.BELT_H - 0.12) < 0.05, "雞走到西面的入口（%s）" % str(mouth))
	check(last.x > mouth.x, "然後鑽進機器裡")
	# 南邊接過去
	p.place_piece(Vector3i(9, 0, -6), p.P_STRAIGHT, 0, true)
	var pc2: Dictionary = p.pieces[Vector3i(9, 0, -6)]
	var m2: Vector3 = pc2["path"][pc2["path"].size() - 2]
	check(pc2["dest"] == "machine" and absf(m2.z - (p.MACHINE_POS.z + p.MACHINE_HALF)) < 0.1, "從南面也接得進去（%s）" % str(m2))
	# 通道
	p.place_piece(Vector3i(-7, 0, 0), p.P_STRAIGHT, 2, true)
	var pc3: Dictionary = p.pieces[Vector3i(-7, 0, 0)]
	var e3: Vector3 = pc3["path"][pc3["path"].size() - 1]
	check(pc3["dest"] == "chute" and e3.y < 0.0, "通道：順著斜槽滑進洞裡（%s）" % str(e3))
	# 建造模式標出可以接的格子
	p.set_building(true)
	check(p.sink_hints != null and p.sink_hints.get_child_count() >= 12, "建造模式標出入口（%d 個）" % (p.sink_hints.get_child_count() if p.sink_hints else 0))
	p.set_building(false)
	# ── 幫手踩過傳輸帶，照樣送得到
	for z in range(-11, -4):
		p.place_piece(Vector3i(6, 0, z), p.P_STRAIGHT, 2, true)
	p.buy("helper", true)
	p.buy("helper", true)
	var d0: int = p.worker_delivered
	var max_lift := 0.0
	for i in 5000:
		await process_frame
		for w in p.workers:
			max_lift = maxf(max_lift, w.get("lift", 0.0))
		if p.worker_delivered - d0 >= 3:
			break
	check(p.worker_delivered - d0 >= 3, "幫手照樣送到加工機（%d 隻）" % (p.worker_delivered - d0))
	check(max_lift > 0.3, "幫手走過傳輸帶時踩上去（%.2f）" % max_lift)
	# ── 存檔讀回來，線還是接著的
	var d: Dictionary = p.save_data()
	p.queue_free()
	await frames(2)
	var q = await fresh()
	q.apply_save(JSON.parse_string(JSON.stringify(d)))
	await frames(2)
	check(q.pieces[Vector3i(7, 0, -8)]["dest"] == "machine" and q.pieces[Vector3i(-7, 0, 0)]["dest"] == "chute", "存檔讀回來線還接著")
	check(q.run_walls[0].get_child(0).shape.size.y < 1.0, "圍欄區打開後四周變成矮圍欄")
	print("RESULT ", "PASS" if fails.is_empty() else "FAIL")
	quit(0 if fails.is_empty() else 1)
