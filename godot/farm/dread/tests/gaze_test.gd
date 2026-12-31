# 樓層規則：四樓「牠們都在看那個東西」
# godot --headless --path . -s res://farm/dread/tests/gaze_test.gd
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
	var p = load("res://farm/dread/chicken_proto.tscn").instantiate()
	root.add_child(p)
	await frames(3)
	for j in 5:
		p.pool[j] = p.unlock_at(j)
		p._counts_changed()
	await frames(3)
	var k: int = p.GAZE_ZONE
	check(p.unlocked[k], "四樓打開")
	check(p.gaze_node != null and p.gaze_node.visible, "四樓吊著那個東西")
	var zr: Rect2 = p.zone_rect(k)
	var y: float = p.zone_y(k)
	# 那個東西放在西邊，挑一隻在中間的擺設雞
	p.gaze_pos = Vector3(zr.position.x + 3.0, y, zr.get_center().y)
	p.gaze_t = 999.0
	p._gaze_face_flock()
	var fpos: PackedVector3Array = p.zone_flock_pos[k]
	var gone: PackedByteArray = p.zone_flock_gone[k]
	var c := Vector3(zr.get_center().x, y, zr.get_center().y)
	var fi := -1
	var bd := 1e9
	for i in p.zone_flocks[k].visible_instance_count:
		if gone[i] == 0 and fpos[i].distance_to(c) < bd:
			bd = fpos[i].distance_to(c)
			fi = i
	var fp: Vector3 = fpos[fi]
	# （無頭模式的 MultiMesh 不保存每一隻的轉向，雞群轉頭要看截圖確認）
	for ch in p.chickens.duplicate():
		if ch.zone == k:
			p._remove_real(ch)
	# 站在牠前面（牠和那個東西之間），面向牠
	p.debug_pose(fp + Vector3(-1.2, 0, 0), -PI / 2.0, -0.75)
	await frames(1)
	check(p.on_gaze_floor(), "站在四樓")
	check(p.gaze_sees_player(fp), "站在牠前面：牠看得到你")
	check(p._aimed_flock().x != k, "被看到的雞抓不起來")
	check("看著你" in p._prompt(), "提示要繞到背後（%s）" % p._prompt())
	# 站在牠背後，面向牠（也面向那個東西）
	p.debug_pose(fp + Vector3(1.2, 0, 0), PI / 2.0, -0.75)
	await frames(1)
	check(not p.gaze_sees_player(fp), "站在牠背後：牠看不到你")
	check(p._aimed_flock().x == k, "背對你的雞抓得到")
	var got: Array = p._chickens_in(p.player.global_position, Vector3(-1, 0, 0), 3.4, 0.62, 12)
	check(got.size() >= 3, "從背後揮網撈得到好幾隻（%d）" % got.size())
	var got2: Array = p._chickens_in(p.player.global_position, Vector3(1, 0, 0), 3.4, 0.62, 12)
	var bad := false
	for ch in got2:
		if p.gaze_sees_player(ch.node.global_position):
			bad = true
	check(not bad, "工具不會撈到正看著你的雞")
	# 那個東西換位置：雞群跟著轉
	p.gaze_t = 0.0
	for i in 120:
		p._update_gaze(0.05)
	check(p.gaze_pos.distance_to(Vector3(zr.position.x + 3.0, y, zr.get_center().y)) > 5.0, "過一陣子那個東西換了位置")
	# 換位置後，原本背對你的雞可能變成看著你：用新位置重算
	p.debug_pose(fp + (fp - p.gaze_pos).normalized() * 1.2, 0.0, -0.75)
	await frames(1)
	check(not p.gaze_sees_player(fp), "換位置後，站到牠和新位置的反方向就又抓得到")
	print("RESULT ", "PASS" if fails.is_empty() else "FAIL")
	quit(0 if fails.is_empty() else 1)
