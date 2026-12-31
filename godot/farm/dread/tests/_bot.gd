extends SceneTree
func _initialize() -> void:
	run.call_deferred()
func frames(n: int) -> void:
	for i in n:
		await process_frame
func catch_loop(p, k: int, wait_s: float, secs: float) -> Array:
	var zr: Rect2 = p.zone_rect(k)
	var c := Vector3(zr.get_center().x, p.zone_y(k), zr.get_center().y)
	p.debug_pose(c, 0.0, -0.35)
	var t := 0.0
	var caught := 0
	var stolen0: int = p.watch_steals
	var dt := 0.05
	while t < secs:
		# 背對 wait_s 秒
		if k == p.WATCH_ZONE and wait_s > 0.0:
			p.debug_pose(p.player.global_position, p.yaw + PI, -0.35)
			var w := 0.0
			while w < wait_s:
				p._update_chickens(dt); w += dt; t += dt
			p.debug_pose(p.player.global_position, p.yaw + PI, -0.35)
		# 揮網直到撈不到
		for s in 6:
			p.tool_cd = 0.0
			p.basket = 0
			# 像真人一樣：轉向最近那一堆
			var bestc = null
			var bd := 4.5
			for ch in p.chickens:
				if ch.zone == k and ch.special == "":
					var dd: float = ch.node.global_position.distance_to(p.player.global_position)
					if dd < bd:
						bd = dd
						bestc = ch
			if bestc != null:
				var dv: Vector3 = bestc.node.global_position - p.player.global_position
				p.debug_pose(p.player.global_position, atan2(-dv.x, -dv.z), -0.35)
			var b0: int = p.remaining
			p._swing_net()
			var n: int = b0 - p.remaining
			if n <= 0:
				break
			caught += n
			# 拔毛時間：點擊數 × 0.18 秒＋揮網 0.8
			var tt: float = p.clicks_needed() * 0.18 + 0.8
			while p.held != null and not p.held_naked:
				p.pluck()
			var w2 := 0.0
			while w2 < tt:
				p._update_chickens(dt); w2 += dt; t += dt
		p._update_chickens(dt); t += dt
	return [caught / secs * 60.0, p.watch_steals - stolen0]
func run() -> void:
	var p = load("res://farm/dread/chicken_proto.tscn").instantiate()
	root.add_child(p)
	await frames(3)
	p.calm = true
	for j in 4:
		p.pool[j] = p.unlock_at(j)
		p._counts_changed()
	await frames(2)
	p.net_lv = 3
	p.pluck_lv = 4
	p.basket_lv = 4
	p.tool = 1
	p.watch_told = true      # 跳過第一次上三樓的 45 秒寬限，量真正會被叼的情況
	var r3 = catch_loop(p, 3, 0.0, 60.0)
	print("2F normal net: %.0f /min" % r3[0])
	for w in [1.5, 3.0, 5.0, 8.0]:
		var r = catch_loop(p, 4, w, 60.0)
		print("3F wait %.1fs: %.0f /min, stolen %d" % [w, r[0], r[1]])
	quit()
