# 試玩回饋：4K 解析度、選單音樂、雞群盯著看的演出、獎勵文字
# godot --headless --fixed-fps 60 --path . -s res://farm/dread/tests/feedback_test.gd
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


func lin(p: Node) -> float:
	return db_to_linear(p.volume_db)


func run() -> void:
	var p = load("res://farm/dread/chicken_proto.tscn").instantiate()
	root.add_child(p)
	current_scene = p
	await frames(4)
	# 畫面
	check(is_equal_approx(p.auto_scale(1080.0), 1.0), "1080p 用原本的解析度")
	check(is_equal_approx(p.auto_scale(2160.0), 1440.0 / 2160.0), "4K 的 3D 用 1440 條線再放大")
	check(p.paint_amount == 0.0, "油畫濾鏡預設關閉")
	p.menu.settings["res"] = 0.8
	p.menu._apply_settings()
	check(is_equal_approx(p.get_viewport().scaling_3d_scale, 0.8), "設定裡可以調 3D 解析度")
	p.menu.settings["res"] = p.menu.RES_AUTO
	p.menu._apply_settings()
	# 選單音樂
	var t_menu := Time.get_ticks_msec()
	while lin(p.mus_day) < 0.41 and Time.get_ticks_msec() - t_menu < 15000:
		await process_frame
	var menu_vol := lin(p.mus_day)
	check(paused and menu_vol > 0.35, "主選單有音樂（%.2f）" % menu_vol)
	p.menu._start_play()
	var last := menu_vol
	var jump := 0.0
	var go: float = p.play_time + 4.0
	while p.play_time < go:
		await process_frame
		jump = maxf(jump, absf(lin(p.mus_day) - last))
		last = lin(p.mus_day)
	check(jump < 0.02 and last > menu_vol, "進遊戲時音量慢慢上去（每格最多變 %.3f）" % jump)
	# 雞群一起看過來
	p.watch_t = 4.0
	var worst := 0
	var stop: float = p.play_time + 2.5
	while p.play_time < stop:
		var t0 := Time.get_ticks_usec()
		p._process(0.0)
		worst = maxi(worst, Time.get_ticks_usec() - t0)
		await process_frame
	print("     看過來那幾秒，每格的程式最久 %.1f 毫秒" % (worst / 1000.0))
	check(p.hush > 0.99 and lin(p.loop_heart) > 0.6, "聽得到心跳")
	check(lin(p.mus_day) > 0.15 and p.mus_day.pitch_scale < 0.8, "音樂沒有停，變慢變低")
	check(float(p.flock_mat.get_shader_parameter("stare")) > 0.99, "遠處的雞群也轉過來")
	# 看遊戲時間，不數格數：沒加 --fixed-fps 時一格的長度不一定
	var end: float = p.play_time + 7.0
	while p.play_time < end:
		await process_frame
	check(p.hush == 0.0 and lin(p.loop_heart) < 0.01 and lin(p.mus_day) > 0.5, "結束後恢復原狀")
	check(is_equal_approx(p.cam.fov, 68.0), "視角恢復")
	# 投餵獎勵：餵到就立刻生效
	var m0: float = p.price_mult
	p.fed = 10
	p._check_boons()
	check(p.price_mult > m0, "投餵獎勵當下就生效")
	for b in p.BOONS:
		check(not ("隔天" in b[4] or "晚上" in b[4]), "獎勵文字沒有提到隔天：" + b[3])
	print("RESULT ", "PASS" if fails.is_empty() else "FAIL %s" % [fails])
	quit(0 if fails.is_empty() else 1)
