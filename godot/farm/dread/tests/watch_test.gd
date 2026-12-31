# 樓層規則：三樓「別看牠們」
# godot --headless --path . -s res://farm/dread/tests/watch_test.gd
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
	p.calm = false
	for j in 4:
		p.pool[j] = p.unlock_at(j)
		p._counts_changed()
	await frames(3)
	check(p.unlocked[4], "三樓打開")
	var k: int = p.WATCH_ZONE
	var zr: Rect2 = p.zone_rect(k)
	var c := Vector3(zr.get_center().x, p.zone_y(k), zr.get_center().y)
	p.debug_pose(c, 0.0, 0.0)          # 面向 -z
	await frames(2)
	check(p.on_watch_floor(), "站在三樓")
	# 先把三樓真的雞全部拿走，免得干擾
	for ch in p.chickens.duplicate():
		if ch.zone == k:
			p._remove_real(ch)
	# ── 雞群是裝死的石頭
	var fpos: PackedVector3Array = p.zone_flock_pos[k]
	var gone: PackedByteArray = p.zone_flock_gone[k]
	var fi := -1
	var bestd := 1e9
	for i in p.zone_flocks[k].visible_instance_count:
		if gone[i] == 0 and fpos[i].distance_to(c) < bestd:
			bestd = fpos[i].distance_to(c)
			fi = i
	var fp: Vector3 = fpos[fi]
	p.watch_wake_t = 999.0
	p.debug_pose(fp + Vector3(0, 0, 1.2), 0.0, -0.75)
	await frames(1)
	for ch in p.chickens.duplicate():
		if ch.zone == k:
			p._remove_real(ch)
	var af: Vector2i = p._aimed_flock()
	var af2: Vector2i = p._aimed_flock(true)
	check(af.x != k, "三樓雞群抓不起來")
	check(af2.x == k and "裝死" in p._prompt(), "準心對到會提示牠在裝死（%s）" % p._prompt())
	var got: Array = p._chickens_in(p.player.global_position, Vector3.FORWARD, 4.0, PI, 20)
	var any_statue := false
	for ch in got:
		if ch.zone == k:
			any_statue = true
	check(not any_statue, "工具也撈不到裝死的雞群")
	# ── 被看著的雞不動，沒被看著的朝你爬
	p.debug_pose(c, 0.0, 0.0)
	await frames(1)
	p.watch_wake_t = 999.0
	var a = p._promote_flock(Vector2i(k, fi))
	a.node.position = c + Vector3(0, 0, -4.0)       # 前面
	var fj := 0
	while gone[fj] == 1 or fj == fi:
		fj += 1
	var b = p._promote_flock(Vector2i(k, fj))
	b.node.position = c + Vector3(0.5, 0, 5.0)      # 背後
	var a0: Vector3 = a.node.position
	var bd0: float = b.node.position.distance_to(p.player.global_position)
	for i in 20:
		p._update_chickens(0.05)
	check(a.node.position.distance_to(a0) < 0.01, "被看著的雞一動也不動")
	var bd1: float = b.node.position.distance_to(p.player.global_position)
	check(bd1 < bd0 - 1.5, "背後的雞朝你爬過來（%.1f → %.1f 公尺）" % [bd0, bd1])
	p.debug_pose(c, PI, 0.0)           # 轉身
	await frames(1)
	var b1: Vector3 = b.node.position
	for i in 10:
		p._update_chickens(0.05)
	check(b.node.position.distance_to(b1) < 0.01, "轉身看牠，牠就定住")
	check(p.can_grab_aimed() or b.node.position.distance_to(p.player.global_position) > 2.6, "定住的雞抓得到")
	# ── 背後被碰到：叼走背簍裡的雞
	p.debug_pose(c, 0.0, 0.0)
	await frames(1)
	p.basket_lv = 4
	p.basket = 5
	var pool0: int = p.pool[k]
	b.node.position = c + Vector3(0, 0, 1.5)
	p.watch_steal_cd = 0.0
	p.watch_grace = 0.0
	for i in 30:
		p._update_chickens(0.05)
	check(p.basket == 5, "剛爬到背後還不會叼（給你轉身的時間）")
	for i in 40:
		p._update_chickens(0.05)
	check(p.basket == 4 and p.pool[k] == pool0 + 1, "在背後蹲太久：叼走背簍一隻、雞放回三樓（背簍 %d）" % p.basket)
	var bb: Vector3 = b.node.position - p.player.global_position
	check(bb.z > 0.5, "牠們聚在你正背後（%s）" % str(bb))
	# ── 背對一陣子，背後的擺設活過來
	p.watch_wake_t = 0.0
	var before := 0
	for ch in p.chickens:
		if ch.zone == k:
			before += 1
	for i in 60:
		p._update_chickens(0.05)
	var after := 0
	var behind_ok := true
	for ch in p.chickens:
		if ch.zone == k:
			after += 1
	check(after >= before + 8, "背對 3 秒，背後的雞活過來（%d → %d 隻）" % [before, after])
	# ── 其他樓層不受影响
	p.debug_pose(Vector3(c.x, p.zone_y(3), c.z), 0.0, 0.0)
	await frames(1)
	check(not p.on_watch_floor(), "二樓不算三樓")
	var ch2 = null
	for ch in p.chickens:
		if ch.zone == 3:
			ch2 = ch
			break
	var p2: Vector3 = ch2.node.position
	ch2.target = p2 + Vector3(3, 0, 0)
	ch2.peck = 0.0
	for i in 20:
		p._update_chickens(0.05)
	check(ch2.node.position.distance_to(p2) > 0.1, "二樓的雞照常走動")
	print("RESULT ", "PASS" if fails.is_empty() else "FAIL")
	quit(0 if fails.is_empty() else 1)
