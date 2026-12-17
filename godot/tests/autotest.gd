# 自動測試：godot --path . -- --autotest <輸出資料夾>
extends Node

var main
var out := "/tmp"

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + name + ".png")
	print("SHOT ", name)

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func skip_dialogs() -> void:
	for i in 10:
		if main.ui.dialog_active():
			main.ui.skip_dialog()
			await wait(0.1)

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 1:
		out = args[1]
	main = get_parent()
	if not ("--quick" in args):
		G.s.opt.hq = 0
		main.world.set_quality(false)
		main.world.grass_mm_inst.multimesh.visible_instance_count = 3000
	await wait(1.5)
	await shot("t0_title")
	main._on_start()
	await wait(0.8)
	await shot("t1_intro")
	await skip_dialogs()
	main.pl.yaw = PI * 0.6
	main.pl.pitch = 0.0
	await wait(1.0)
	await shot("t2_world")
	if "--quick" in args:
		main.pl.yaw = PI * 1.1; main.pl.pitch = -0.15
		await wait(0.8)
		await shot("t2b_world")
		main.pl.y += 8; main.pl.pitch = -0.4; main.pl.yaw = PI * 0.3
		main.pl.vy = 0
		await wait(0.05)
		await shot("t2c_high")
		get_tree().quit()
		return
	# 走到綠鬣蜥旁邊揮網
	var caught0 = G.s.clicks
	for i in 6:
		var live = main.igs.filter(func(e): return e.cap < 0 and not e.dead)
		if live.is_empty():
			break
		var e = live[0]
		e.flee = 0.0; e.pause = 5.0
		main.pl.x = e.x + 1.6; main.pl.z = e.z
		main.pl.yaw = PI / 2; main.pl.pitch = -0.6
		main.swing()
		await wait(0.6)
		await skip_dialogs()
	print("CLICKS ", G.s.clicks - caught0)
	var e2 = main.igs.filter(func(e): return e.cap < 0 and not e.dead)[0]
	e2.pause = 30.0; e2.flee = 0.0
	main.pl.x = e2.x + 2.6; main.pl.z = e2.z + 0.4; main.pl.yaw = PI / 2 - 0.15; main.pl.pitch = -0.35
	main.started = false
	await wait(0.5)
	await shot("t3_iguana")
	main.started = true
	G.s.m = 5e9
	for i in D.HUNTERS.size():
		for j in 6:
			main.ui.amt = 1
			main.ui._buy_h(i)
	await wait(0.5)
	await skip_dialogs()
	main.ui.set_menu(true)
	await wait(0.3)
	await shot("t4_menu")
	main.ui.set_menu(false)
	await wait(5.0)
	await skip_dialogs()
	main.pl.yaw = PI * 0.15; main.pl.pitch = -0.12
	await wait(1.0)
	var st = []
	for u in main.units:
		st.append(u.type + ":" + u.state)
	print("UNITS ", " ".join(st))
	print("MPS ", G.fmt(G.m.mps))
	await shot("t5_hunters")
	# 跑完所有地區
	for a in 5:
		G.s.pop = 0.0
		for k in 6:
			await wait(0.6)
			await skip_dialogs()
		print("AREA ", G.s.area, " ", G.area().n, " end=", main.ui.end_open)
		if a == 3:
			await shot("t6_island")
	await wait(1.0)
	await shot("t7_end")
	print("LOG ", G.s.log)
	print("DONE")
	get_tree().quit()
