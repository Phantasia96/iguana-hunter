# 雞版本截圖：godot --path . res://farm/dread/chicken_proto.tscn -- --shots <輸出資料夾>
extends Node

var p
var out := "/tmp"


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + name + ".png")
	print("SHOT ", name)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--shots")
	if i >= 0 and args.size() > i + 1:
		out = args[i + 1]
	p = get_parent()
	get_viewport().disable_3d = "--feeding" in args
	await frames(2)
	if "--feeding" in args:
		await feeding(args[args.find("--feeding") + 1])
		get_tree().quit()
		return
	if "--faces" in args or "--film" in args:
		await new_chicken(args)
		get_tree().quit()
		return
	if "--build" in args:
		# 建造模式：已經蓋好的線，加上手上正要放的那一格
		for k in range(1, 6):
			p._unlock(k)
		p.debug_build_demo()
		p.money = 500
		p.debug_pose(Vector3(3.2, 0, -12.5), -0.5, -0.55)
		p.build_kind = p.P_RIGHT
		p.build_dir = 1
		p._build_ghost()
		p.set_building(true)
		p.buy("helper", true)
		p.buy("line", true)
		await frames(40)
		await shot("c13_build")
		get_tree().quit()
		return
	if "--special" in args:
		p.calm = true
		for k in range(1, 3):
			p._unlock(k)
		var kinds := ["gold", "scream", "mud"]
		var spots := [Vector3(5.6, 0, -24.2), Vector3(6.5, 0, -24.6), Vector3(7.4, 0, -24.2)]
		for j in 3:
			p.spawn_special(kinds[j], 2)
			var ch = p.chickens.back()
			ch.node.position = spots[j]
			ch.target = spots[j]
			ch.speed = 0.0
			ch.peck = 1000.0
			ch.node.rotation.y = PI
		p.debug_pose(Vector3(6.5, 0, -21.6), 0.0, -0.32)
		await frames(20)
		for ch in p.chickens.slice(p.chickens.size() - 3):
			ch.node.rotation.y = 0.0
		await frames(3)
		await shot("s1_specials")
		get_tree().quit()
		return
	if "--menu" in args:
		process_mode = Node.PROCESS_MODE_ALWAYS
		p.debug_pose(Vector3(-1.0, 0, 1.5), -0.35, -0.05)
		await frames(3)
		var m := CanvasLayer.new()
		m.set_script(load("res://farm/dread/chicken_menu.gd"))
		m.game = p
		p.menu = m
		p.add_child(m)
		await frames(20)
		await shot("m1_main")
		m._open_settings("main")
		await frames(4)
		await shot("m2_settings")
		m._close_settings()
		m._start_play()
		await frames(6)
		m.open_pause()
		await frames(4)
		await shot("m3_pause")
		get_tree().quit()
		return
	if "--r8" in args:
		# 第 6 輪：加工機、撈網、吸雞機、通道的手
		p.calm = true
		p.money = 30000
		for j in 4:
			p.pool[j] = p.unlock_at(j)
			p._counts_changed()
		await frames(3)
		p.basket_lv = 4
		p.fed = 1000
		p._check_boons()
		p.machine_busy_t = 30.0
		p.debug_pose(Vector3(12.8, 0, -12.2), 2.5, -0.12)
		for k in 30:
			await frames(1)
		await shot("g1_machine_front")
		p.debug_pose(Vector3(6.0, 0, -3.6), -0.72, -0.15)
		await frames(10)
		await shot("g2_machine_back")
		# 撈網：拿著、揮到一半
		p.set_tool(1)
		var ch = null
		for c in p.chickens:
			if c.zone == 2 and c.special == "":
				ch = c
				break
		p.debug_pose(ch.node.global_position + Vector3(0, 0, 3.0), 0.0, -0.18)
		await frames(10)
		await shot("g3_net_hold")
		Engine.time_scale = 0.02
		p.tool_cd = 0.0
		p._swing_net()
		p.net_anim_t = 0.62
		await frames(2)
		await shot("g4_net_swing")
		Engine.time_scale = 1.0
		await frames(5)
		for k in 60:
			p.pluck()
		# 吸雞機
		p.set_tool(2)
		var zc: Rect2 = p.zone_rect(3)
		p.debug_pose(Vector3(zc.get_center().x, p.zone_y(3), zc.get_center().y + 4.0), 0.0, -0.22)
		await frames(10)
		for k in 25:
			p._update_vacuum(1.0 / 30.0, true)
			await frames(1)
		await shot("g5_vac")
		p._update_vacuum(0.1, false)
		for k in 80:
			p.pluck()
		p.basket = 0
		# 通道的手：冒出來、合攏、拖下去
		p.set_tool(3)
		p.debug_pose(Vector3(zc.get_center().x, p.zone_y(3), zc.get_center().y + 9.0), 0.0, -0.3)
		await frames(10)
		await shot("g6_claw_hold")
		Engine.time_scale = 0.04
		p.tool_cd = 0.0
		p._claw()
		var names := ["g7_claw_rise", "g8_claw_grab", "g9_claw_drag"]
		var waits := [0.32, 0.72, 1.0]
		var t0 := Time.get_ticks_msec()
		for w in 3:
			# 遊戲時間 = 真實時間 × 0.04
			while (Time.get_ticks_msec() - t0) / 1000.0 * 0.04 < waits[w]:
				await frames(1)
			await shot(names[w])
		Engine.time_scale = 1.0
		get_tree().quit()
		return
	if "--r7" in args:
		p.calm = true
		for j in 5:
			p.pool[j] = p.unlock_at(j)
			p._counts_changed()
		await frames(3)
		p.basket_lv = 4
		p.watch_told = false
		p.gaze_told = false
		# 三樓：背對雞群站 3 秒，再轉身
		var zr: Rect2 = p.zone_rect(4)
		var c := Vector3(zr.get_center().x, p.zone_y(4), zr.get_center().y + 4.0)
		p.debug_pose(c, PI, -0.2)
		await frames(6)
		await shot("f1_watch_back")
		for step in 70:
			p._update_chickens(0.05)
		p.debug_pose(c, 0.0, -0.3)
		await frames(3)
		await shot("f2_watch_turn")
		# 四樓：那個東西＋全部盯著它的雞
		var zr5: Rect2 = p.zone_rect(5)
		p.gaze_pos = Vector3(zr5.get_center().x - 4.0, p.zone_y(5), zr5.get_center().y - 2.0)
		p.gaze_t = 999.0
		p._gaze_face_flock()
		p.debug_pose(Vector3(zr5.get_center().x + 6.0, p.zone_y(5), zr5.get_center().y + 5.0), 0.85, -0.12)
		await frames(20)
		await shot("f3_gaze")
		get_tree().quit()
		return
	if "--r6" in args or "--r6b" in args:
		var quick := "--r6b" in args
		p.calm = true
		p.money = 30000
		for j in 3:
			p.pool[j] = p.unlock_at(j)
			p._counts_changed()
		await frames(3)
		p.basket_lv = 4
		p.fed = 1000
		p._check_boons()
		p.set_tool(1)
		var ch = null
		for c in p.chickens:
			if c.zone == 2 and c.special == "":
				ch = c
				break
		p.debug_pose(ch.node.global_position + Vector3(0, 0, 2.2), 0.0, -0.3)
		await frames(10)
		p._swing_net()
		await frames(30)
		if not quick:
			await shot("t1_net")
		for k in 60:
			p.pluck()
		p.set_tool(2)
		var zc: Rect2 = p.zone_rect(3)
		p.debug_pose(Vector3(zc.get_center().x, p.zone_y(3), zc.get_center().y + 4.0), 0.0, -0.25)
		await frames(10)
		for k in (0 if quick else 50):
			p._update_vacuum(1.0 / 30.0, true)
			await frames(1)
		if not quick:
			await shot("t2_vac")
		p._update_vacuum(0.1, false)
		for k in 80:
			p.pluck()
		p.set_tool(3)
		p.debug_pose(Vector3(zc.get_center().x, p.zone_y(3), zc.get_center().y + 8.0), 0.0, -0.32)
		await frames(10)
		p.tool_cd = 0.0
		p._claw()
		await frames(5)
		await shot("t3_claw")
		await frames(40)
		if not quick:
			p.toggle_ledger()
			p._set_ledger_tab(3)
			await frames(6)
			await shot("t4_ledger_tools")
			p.toggle_ledger()
		for k in 80:
			p.pluck()
		p.basket = 0
		p.set_tool(0)
		p.line_lv = 2
		p.debug_build_demo()
		p._relink()
		await frames(10)
		for b in p.bins:
			if b["cell"].y == 1:
				var bp: Vector3 = p._piece_pos(b["cell"])
				p.debug_pose(Vector3(bp.x - 1.5, bp.y - 0.15, bp.z + 3.6), -0.35, -0.22)
				print("bin label: ", b["label"].text.replace("\n", " / "), " at ", bp)
		await frames(40)
		await shot("t5_bin")
		get_tree().quit()
		return
	if "--r5" in args:
		p.calm = true
		p.pool[0] = p.unlock_at(0)
		p._counts_changed()
		p.pool[1] = p.unlock_at(1)
		p._counts_changed()
		await frames(2)
		for x in range(4, 8):
			p.place_piece(Vector3i(x, 0, -8), p.P_STRAIGHT, 1, true)
		for z in range(-4, -5, -1):
			pass
		for z in [-4, -5, -6]:
			p.place_piece(Vector3i(10, 0, z), p.P_STRAIGHT, 0, true)
		for z in [-3, -2, -1, 0]:
			p.place_piece(Vector3i(-7, 0, z), p.P_STRAIGHT, 2, true)
		p.place_piece(Vector3i(4, 0, -7), p.P_BIN, 0, true)
		p.line_lv = 2
		p._relink()
		p.debug_pose(Vector3(5.2, 0, -3.2), -0.75, -0.42)
		await frames(40)
		await shot("r5_machine")
		p.set_building(true)
		await frames(4)
		await shot("r6_machine_build")
		p.set_building(false)
		p.debug_pose(Vector3(-4.6, 0, -2.0), 2.75, -0.55)
		await frames(20)
		await shot("r7_chute")
		get_tree().quit()
		return
	if "--r4" in args:
		p.calm = true
		p.money = 420
		p.pluck_lv = 2
		p.basket_lv = 3
		for k in 4:
			p.buy("helper", true)
		p.change_feeders(2)
		for k in 4:
			var w = p.workers[k]
			w["node"].position = Vector3(-1.0 + k * 0.8, 0, -3.2 - (k % 2) * 0.4)
			w["state"] = "hold"
			w["node"].rotation.y = PI + (k - 1.5) * 0.3
		p.debug_pose(Vector3(0.2, 0, -0.6), 0.0, -0.22)
		await frames(10)
		await shot("r1_workers_split")
		p.toggle_ledger()
		p._set_ledger_tab(0)
		await frames(6)
		await shot("r2_ledger_player")
		p._set_ledger_tab(1)
		await frames(4)
		await shot("r3_ledger_helpers")
		get_tree().quit()
		return
	if "--ui2" in args:
		p.calm = true
		p.sold = 23
		p.sell_i = 1
		p.fed = 6
		p.money = 180
		for k in 3:
			p.buy("helper", true)
		for k in 3:
			var w = p.workers[k]
			w["node"].position = Vector3(-0.6 + k * 0.9, 0, -3.2 - (k % 2) * 0.4)
			w["state"] = "hold"
			w["node"].rotation.y = PI + (k - 1) * 0.35
		p.debug_pose(Vector3(0.3, 0, -0.6), 0.0, -0.22)
		await frames(10)
		await shot("u7_hud_workers")
		p.money = 2350
		p.toggle_ledger()
		p._set_ledger_tab(1)
		await frames(6)
		await shot("u8_ledger_helpers")
		p.buy("machine", true)
		p._set_ledger_tab(2)
		await frames(4)
		await shot("u9_ledger_machine")
		p.toggle_ledger()
		get_tree().quit()
		return
	if "--ui" in args:
		p.calm = true
		# 1. 拔光的雞拿在手上
		var best = p.chickens[0]
		for ch in p.chickens:
			if ch.node.position.distance_to(Vector3(-1, 0, -5)) < best.node.position.distance_to(Vector3(-1, 0, -5)):
				best = ch
		p.debug_pose(best.node.position + Vector3(0.2, 0, 1.3), 0.1, -0.55)
		await frames(2)
		p.grab()
		for k in 8:
			p.pluck()
		p.debug_pose(p.player.position, 0.1, -0.3)
		await frames(30)
		await shot("u1_naked")
		# 2. 幫手在院子裡走來走去
		p.helper_mult = 3.0
		for k in 3:
			p.buy("helper", true)
		p.debug_pose(Vector3(-2.5, 0, 0.0), -0.25, -0.25)
		await frames(160)
		await shot("u2_workers")
		# 近看一個幫手
		var w = p.workers[0]
		w["node"].position = Vector3(0.5, 0, -3.0)
		w["state"] = "hold"
		w["node"].rotation.y = PI
		p.debug_pose(Vector3(0.5, 0, -0.8), 0.0, -0.2)
		await frames(5)
		await shot("u3_worker_close")
	if "--ui" in args or "--ui-late" in args:
		p.calm = true
		# 3. 帳本
		p.money = 2350
		p.buy("basket", true)
		p.buy("pluck", true)
		p.toggle_ledger()
		await frames(10)
		await shot("u4_ledger")
		p.toggle_ledger()
		# 4. 開門的提示
		p.debug_pose(Vector3(3.0, 0, -11.5), 0.0, -0.1)
		p._unlock(1)
		await frames(6)
		await shot("u5_unlock")
		# 5. 建造時的零件卡
		for k in range(2, 6):
			p._unlock(k)
		p.debug_build_demo()
		p.money = 500
		p.debug_pose(Vector3(3.2, 0, -12.5), -0.5, -0.55)
		await frames(10)
		p.build_kind = p.P_LEFT
		p.build_dir = 1
		p._build_ghost()
		p.set_building(true)
		await frames(20)
		await shot("u6_build")
		get_tree().quit()
		return
	if "--chickens" in args:
		p.calm = true
		p.debug_pose(Vector3(-1.2, 0, -3.6), 0.15, -0.42)
		await frames(40)
		await shot("c0_yard")
		p.debug_pose(Vector3(-1.0, 0, 0.5), 0.05, -0.12)
		await frames(20)
		await shot("c1_start")
		p.debug_pose(Vector3(0.5, 0, -12.2), 0.1, -0.16)
		await frames(20)
		await shot("c8_pasture")
		# 近看一隻的臉
		p.debug_pose(Vector3(-2.0, 0, -4.0), 0.0, -0.45)
		var poses := [Vector3(-2.0, 0, -5.0), Vector3(-1.55, 0, -5.25), Vector3(-2.5, 0, -5.4)]
		for k in 3:
			var ch = p.chickens[k]
			ch.node.position = poses[k]
			ch.node.rotation.y = [0.0, -0.5, 0.6][k] + PI
			ch.speed = 0.0
			ch.target = poses[k]
			ch.peck = 1000.0
		await frames(3)
		for k in 3:
			p.chickens[k].node.rotation.y = [0.0, -0.5, 0.6][k] + PI
			p.chickens[k].peck = 0.001
		await shot("c9_face")
		# 圍欄門還鎖著
		p.debug_pose(Vector3(3.0, 0, -14.6), 0.0, -0.1)
		await frames(10)
		await shot("c10_gate")
		# 全部打開、傳輸帶接到四樓
		for k in range(1, 6):
			p._unlock(k)
		p.debug_build_demo()
		p.buy("line", true)
		p.buy("helper", true)
		p.debug_pose(Vector3(1.0, 0, -9.0), -0.35, 0.1)
		await frames(40)
		await shot("c11_belt")
		# 雞寮二樓裡面
		p.debug_pose(Vector3(12.0, 2.42, -22.4), 0.35, -0.12)
		await frames(40)
		await shot("c12_floor2")
		get_tree().quit()
		return
	# 1. 開場：院子裡的雞、後面一大片雞群、100,000
	p.debug_pose(Vector3(-1.0, 0, 0.5), 0.05, -0.12)
	p.show_text("外婆的筆記：雞要抓完。通道每天都要餵。")
	await frames(40)
	await shot("c1_start")

	# 2. 手上抓著一隻在拔毛
	p.calm = true
	var best = p.chickens[0]
	for ch in p.chickens:
		if ch.node.position.distance_to(Vector3(-1, 0, -5)) < best.node.position.distance_to(Vector3(-1, 0, -5)):
			best = ch
	p.debug_pose(best.node.position + Vector3(0.2, 0, 1.3), 0.1, -0.55)
	await frames(2)
	p.grab()
	p.pluck()
	p.pluck()
	p.pluck()
	Engine.time_scale = 0.05
	await frames(4)
	p.debug_pose(p.player.position, 0.1, -0.35)
	await frames(3)
	await shot("c2_pluck")
	Engine.time_scale = 1.0
	for k in 6:
		p.pluck()

	# 3. 帳本
	p.money = 2350
	p.buy("basket", true)
	p.buy("pluck", true)
	p.buy("helper", true)
	p.debug_pose(Vector3(0.0, 0, 0.5), 0.0, -0.2)
	p.toggle_ledger()
	await frames(10)
	await shot("c3_ledger")
	p.toggle_ledger()

	# 4. 中期：幫手、產線、數字少了一大半
	for k in 5:
		p.buy("helper", true)
	for k in 3:
		p.buy("line", true)
	p.buy("machine", true)
	p.event_i = 4
	for k in range(1, 5):
		p._unlock(k)
	p.debug_build_demo()
	p.pool.assign([0, 0, 0, 1200, 10000, 30000])
	p._counts_changed()
	p.money = 186400
	p.basket = 3
	p.debug_pose(Vector3(2.5, 0, -2.0), -0.85, -0.1)
	await frames(50)
	await shot("c4_midgame")

	# 5. 通道：餵了很多以後
	p.fed = 12480
	p.boon_i = 5
	p.debug_pose(p.CHUTE_POS + Vector3(0.6, 0, 2.6), 0.2, -0.45)
	p.show_text("通道裡傳出雞叫聲。是從很深的地方傳上來的。")
	await frames(40)
	await shot("c5_chute")

	# 6. 全部抓完：地窖打開，下面的管子一直通到她嘴上
	p.event_i = p.EVENTS.size()
	p.pool.assign([0, 0, 0, 0, 0, 0])
	p._counts_changed()
	await frames(30)
	p.debug_pose(Vector3(4.3, -4.1, 1.5), PI * 0.5, 0.16)
	p.tool_holder.visible = false
	await frames(40)
	await shot("c6_mother")

	# 7. 結尾
	p.debug_pose(Vector3(2.0, -4.1, 1.2), PI * 0.5, -0.05)
	p.start_ending()
	await frames(60)
	await shot("c7_ending")
	get_tree().quit()


# ───────────────────────── 新雞的近拍和影片
# 近拍：--faces breeds|naked|special|pluck|crowd|mutant|mutant1|mutant2|mutant_yard
# 影片：--film faces|yard|hand|naked|mutant，搭配 godot 的 --write-movie 檔名.avi --fixed-fps 24

func look_from(from: Vector3, to: Vector3, fov := 45.0) -> void:
	p.cam.fov = fov
	p.cam.global_position = from
	p.cam.look_at(to)


func put(k: int, pos: Vector3, yaw: float, anim: String):
	var c = p.ChickenModel.new()
	c.setup(k % p.ChickenModel.BREEDS.size())
	p.add_child(c)
	c.position = pos
	c.rotation.y = PI + yaw
	c.play(anim, 0.0)
	return c


func new_chicken(args: PackedStringArray) -> void:
	var film := "--film" in args
	var kind: String = args[args.find("--film" if film else "--faces") + 1]
	if kind == "crowd":
		# 雞寮一樓的雞群：算成貼圖的那種
		p.calm = true
		for k in range(1, 3):
			p._unlock(k)
		for n in p.get_children():
			if n is CanvasLayer:
				n.visible = false
		p.viewmodel.visible = false
		p.debug_pose(Vector3(6.5, 0, -21.6), 0.0, -0.2)
		p.cam.position.y = 0.95
		await frames(3)
		await shot("new_crowd")
		return
	var c0 := Vector3(1.0, 0, -5.6)      # 院子裡曬得到太陽的地方
	p.calm = true
	for n in p.get_children():
		if n is MultiMeshInstance3D:
			n.visible = false            # 這裡看不到雞群，關掉拍得比較快
		elif n is CanvasLayer:
			n.visible = false
	if film:
		p.set_quality(true)
		get_viewport().scaling_3d_scale = 1.0
		for ch in p.chickens:
			ch.node.visible = ch.zone == 0
	if film and kind == "mutant":
		await film_mutant()
		return
	if kind == "hand":
		await film_hand()
		return
	if kind in ["mutant1", "mutant2", "mutant3", "mutant4", "mutant_yard"]:
		await mutant_play(kind)
		return
	if kind == "yard":
		await film_yard()
		return
	p.set_process(false)
	p.viewmodel.visible = false
	for ch in p.chickens:
		ch.node.visible = ch.node.position.distance_to(c0) > 1.6 and ch.node.position.z < c0.z + 0.6
	var row := []
	match kind:
		"breeds", "faces":
			for k in 5:
				row.append(put(k, c0 + Vector3(-1.0 + k * 0.5, 0, -0.12 * (k % 2)), [0.5, 0.25, -0.05, -0.75, -0.45][k],
						["idle", "idle", "peck", "walk", "idle"][k] if film else "idle"))
			look_from(c0 + Vector3(0.0, 0.5, 2.1), c0 + Vector3(0, 0.34, 0), 48.0)
		"naked":
			for k in 4:
				var c = put(k, c0 + Vector3(-0.78 + k * 0.52, 0, -0.1 * (k % 2)), [0.45, 0.1, -0.2, -0.8][k],
						["shiver", "shiver", "idle", "run"][k])
				c.set_plucked()
				row.append(c)
			look_from(c0 + Vector3(0.0, 0.48, 1.8), c0 + Vector3(0, 0.33, 0), 48.0)
		"mutant":
			# 上排有毛、下排拔光：從左到右第 0 到第 4 階段
			for k in 10:
				var c = p.ChickenModel.new()
				c.setup(0, k >= 5, k % 5)
				p.add_child(c)
				c.position = c0 + Vector3(-1.1 + (k % 5) * 0.55, 0, 0.0 if k >= 5 else -0.9)
				c.rotation.y = PI + 0.3 - 0.12 * (k % 5)
				c.play("idle", 0.0)
			look_from(c0 + Vector3(0.0, 0.95, 2.1), c0 + Vector3(0, 0.33, -0.4), 52.0)
		"special":
			for k in 3:
				var c = put(0, c0 + Vector3(-0.6 + k * 0.6, 0, 0), 0.4 - 0.4 * k, ["idle", "run", "peck"][k])
				p._style_special(c, ["gold", "scream", "mud"][k])
			look_from(c0 + Vector3(0.0, 0.5, 1.8), c0 + Vector3(0, 0.33, 0), 48.0)
		"pluck":
			for k in 5:
				var c = put(1, c0 + Vector3(-1.0 + k * 0.5, 0, 0), 0.45 - 0.2 * k, "idle")
				c.set_pluck(k / 4.0)
			look_from(c0 + Vector3(0.0, 0.5, 2.1), c0 + Vector3(0, 0.34, 0), 48.0)
	if film:
		await frames(72)
		return
	await frames(6)
	await shot("new_" + kind)


# 走近雞群把牠們嚇跑
func film_yard() -> void:
	p.viewmodel.visible = false
	p.player.set_physics_process(false)
	p.debug_pose(Vector3(1.6, 0, -4.2), 0.2, -0.06)
	p.cam.position.y = 0.62      # 鏡頭放低，跟雞差不多高
	p.cam.fov = 60.0
	for f in 100:
		if f == 22:
			p.calm = false
		if f >= 22:
			p.player.position += Vector3(-0.2, 0, -1.0).normalized() * 0.055
		await frames(1)


# 遊戲照跑，但中間的畫面不畫，最後兩格才畫（沒有顯示卡時快很多）
func skip(n: int) -> void:
	get_viewport().disable_3d = true
	await frames(maxi(n - 2, 0))
	get_viewport().disable_3d = false
	await frames(2)


# 實際玩起來的變異雞：mutant1、mutant2 在手上拔光，mutant_yard 在院子裡盯著你
# 搭配 godot 的 --fixed-fps 10，等待的時間才不會因為軟體算圖而拖很久
func mutant_play(kind: String) -> void:
	for n in p.get_children():
		if n is CanvasLayer:
			n.visible = true
	p.set_quality(true)
	get_viewport().scaling_3d_scale = 1.0
	p.fed = p.MUT_FED[4]
	p.boon_i = 5
	if kind == "mutant_yard":
		p.mut_seen = 4
		p.debug_pose(Vector3(1.0, 0, -3.0), 0.0, -0.3)
		for i in 7:
			var ch = p.Chicken.new()
			ch.mut = 1 + i % 4
			ch.node = p._make_chicken(false, ch.mut)
			p.add_child(ch.node)
			ch.node.position = Vector3(-0.6 + 0.55 * i, 0, -4.9 - 0.4 * (i % 3))
			p.chickens.append(ch)
		await skip(26)
		await shot("mut_yard")
		p.watch_t = 4.0
		await skip(18)
		await shot("mut_turn")
		return
	var m := int(kind.right(1))
	p.mut_seen = m - 1
	p.debug_pose(Vector3(1.0, 0, -3.6), 0.0, -0.4)
	await skip(2)
	p.grab(p.chickens[0])
	await skip(3)
	await shot("mut%d_a_held" % m)
	while not p.held_naked:
		p.pluck()
		if p.bit and p.pluck_progress * 2 <= p.clicks_needed() + 1:
			await skip(3)
			await shot("mut%d_b_bite" % m)
	await skip(6)
	await shot("mut%d_c_shut" % m)
	await skip(7)
	await shot("mut%d_d_open" % m)


# 影片：第 3、4 階段各拔一隻（--fixed-fps 12）
func film_mutant() -> void:
	for n in p.get_children():
		if n is CanvasLayer:
			n.visible = true
	p.fed = p.MUT_FED[4]
	p.boon_i = 5
	p.debug_pose(Vector3(1.0, 0, -3.6), 0.0, -0.4)
	for m in range(2, 4):      # 第 3、4 階段；要拍前兩個就改這裡
		p.mut_seen = m
		await frames(3)
		p.basket = 0
		p.grab(p.chickens[m * 7])
		await frames(8)
		while not p.held_naked:
			p.pluck()
			await frames(4 if p.bit and p.pluck_progress == 5 else 2)
		await frames(26)


# 抓一隻、拔到光
func film_hand() -> void:
	p.debug_pose(Vector3(1.0, 0, -3.6), 0.0, -0.4)
	await frames(6)
	var best = p.chickens[0]
	for ch in p.chickens:
		if ch.node.position.distance_to(p.player.position) < best.node.position.distance_to(p.player.position):
			best = ch
	p.grab(best)
	await frames(20)
	while p.held != null and not p.held_naked:
		p.pluck()
		await frames(8)
	await frames(44)


# 餵洞和結局：--feeding sort|raid|eaten|home（搭配 --fixed-fps 10；加 --film 就連續拍）
func feeding(kind: String) -> void:
	var film := "--film" in OS.get_cmdline_user_args()      # 搭配 --write-movie 和 --fixed-fps 12
	p.set_quality(true)
	get_viewport().scaling_3d_scale = 1.0
	p.helpers = 0
	for n in p.get_children():
		if n is MultiMeshInstance3D:
			n.visible = false            # 雞寮裡的雞群關掉，拍得比較快
	for i in 5:
		p.buy("helper", true)
	p.boon_i = 6
	match kind:
		"sort":
			p.fed = 3400
			p.sold = 9000
			p.basket_lv = 3
			p.basket = 12
			p.basket_muts = [3, 2, 0, 0]
			p.debug_pose(p.MACHINE_POS + Vector3(-2.4, 0, 0.6), -PI * 0.5, -0.1)
			await skip(6)
			await shot("feed_sort_machine")
			p.debug_pose(p.CHUTE_POS + Vector3(0.4, 0, 2.2), 0.1, -0.35)
			await skip(6)
			await shot("feed_sort_chute")
		"text_eaten", "text_again", "text_home":      # 結局文字和按鈕
			p.menu = CanvasLayer.new()
			p.menu.set_script(load("res://farm/dread/chicken_menu.gd"))
			p.menu.game = p
			p.menu.start_fresh = true
			p.add_child(p.menu)
			p.endings.locked = kind.trim_prefix("text_")
			if p.endings.locked == "home":
				p.endings._build_table()
			p.fed = 60000
			p.start_ending()
			await skip(200)
			await shot("end_" + kind)
		"raid":
			p.sold = 9000
			p.event_i = 4
			p.pool[5] -= 9000
			p._counts_changed()
			p.debug_pose(Vector3(0.0, 0, 1.0), 0.0, -0.2)
			p.hunger.hunger = 0.999
			if film:
				await skip(3)
				p.hunger.hunger = 0.999
				await frames(66)
				return
			await skip(16)
			p.hunger._grab_one()
			await skip(3)
			await shot("feed_raid")
		"eaten", "home":
			p.fed = 60000 if kind == "home" else 0
			p.sold = 40000
			p.event_i = p.EVENTS.size()
			p.boon_i = p.BOONS.size()
			p.pool.assign([0, 0, 0, 0, 0, 0])
			p._counts_changed()
			p._check_events()
			await skip(10)
			p.banner.visible = false
			p.banner_sub.visible = false
			if kind == "home":
				p.debug_pose(p.endings.table.to_global(Vector3(0.6, 0, 3.4)), 0.0, -0.1)
				p.yaw = p.endings.table.rotation.y + 0.15
				await skip(8)
				if film:
					await frames(20)
					p.start_ending()
					await frames(165)
					return
				await shot("end_home_a")
				p.start_ending()
				await skip(58)
				await shot("end_home_b")
			else:
				p.debug_pose(Vector3(3.6, -4.1, 1.5), PI * 0.5, 0.05)
				await skip(8)
				if film:
					await frames(20)
					p.start_ending()
					await frames(80)
					return
				await shot("end_eaten_a")
				p.start_ending()
				await skip(16)
				await shot("end_eaten_b")
