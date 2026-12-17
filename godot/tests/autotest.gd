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
	# 走到綠鬣蜥旁邊揮網，直到手上滿了
	for i in 8:
		var live = main.igs.filter(func(e): return e.cap < 0 and not e.dead)
		if live.is_empty() or G.s.hand.size() >= G.m.hand:
			break
		var e = live[0]
		e.flee = 0.0; e.pause = 5.0
		main.pl.x = e.x + 1.6; main.pl.z = e.z
		main.pl.yaw = PI / 2; main.pl.pitch = -0.6
		main.swing()
		await wait(0.6)
		await skip_dialogs()
	print("HAND ", G.s.hand.size(), "/", G.m.hand, " clicks=", G.s.clicks)
	var e2 = main.igs.filter(func(e): return e.cap < 0 and not e.dead)[0]
	e2.pause = 30.0; e2.flee = 0.0
	main.pl.x = e2.x + 2.6; main.pl.z = e2.z + 0.4; main.pl.yaw = PI / 2 - 0.15; main.pl.pitch = -0.35
	main.started = false
	await wait(0.5)
	await shot("t3_iguana")
	main.started = true
	# 回貨車卸貨、出售
	main.pl.x = main.TX - 3.0; main.pl.z = main.TZ - 3.5; main.pl.yaw = atan2(-(main.TX - main.pl.x), -(main.TZ - main.pl.z)); main.pl.pitch = -0.15
	await wait(0.6)
	print("TRUCK ", G.s.truck, " hand=", G.s.hand.size())
	await shot("t3b_truck")
	main.try_sell()
	await wait(0.6)
	await skip_dialogs()
	print("SOLD money=", G.s.m, " removed=", G.s.removed)
	# 買升級
	G.s.m = 1e9
	for id in ["dogs", "dogs", "dogs", "dogs", "dogs", "dogs", "carry", "carry", "b1", "b2", "b3", "group", "group", "group", "hand", "net", "net", "truck", "truck"]:
		G.buy(D.upg(id))
	main.sync_dogs()
	await wait(0.5)
	await skip_dialogs()
	main.ui.tab = "player"
	main.ui.set_menu(true)
	await wait(0.3)
	await shot("t4_menu")
	main.ui.tab = "dog"
	main.ui.build_menu()
	await wait(0.3)
	await shot("t4b_menu_dog")
	main.ui.tab = "breed"
	main.ui.build_menu()
	await wait(0.3)
	await shot("t4c_menu_breed")
	main.ui.set_menu(false)
	for k in 12:
		await wait(1.0)
		await skip_dialogs()
	var dg = main.dogs[0]
	main.started = false
	main.pl.x = dg.x - 5; main.pl.z = dg.z - 4; main.pl.yaw = atan2(-(dg.x - main.pl.x), -(dg.z - main.pl.z)); main.pl.pitch = -0.3
	await wait(1.0)
	var st = []
	for u in main.dogs:
		st.append(u.state + ":" + str(u.load.size()))
	print("DOGS ", " ".join(st), " truck=", G.s.truck.n)
	await shot("t5_dogs")
	main.started = true
	print("DOG0 ", dg.x, ",", dg.z, " truck ", main.TX, ",", main.TZ)
	var gs = main.igs.filter(func(e): return e.cap < 0 and not e.dead and e.n > 1)
	if gs.size() > 0:
		var g = gs[0]
		g.pause = 30.0; g.flee = 0.0
		main.started = false
		main.pl.x = g.x - 4; main.pl.z = g.z - 3; main.pl.yaw = atan2(-(g.x - main.pl.x), -(g.z - main.pl.z)); main.pl.pitch = -0.3
	await wait(1.0)
	await shot("t5b_groups")
	main.started = true
	# 跑完所有地區
	for a in 5:
		G.s.removed = (D.AREAS[a + 1].at if a + 1 < D.AREAS.size() else D.GOAL) + 1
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
