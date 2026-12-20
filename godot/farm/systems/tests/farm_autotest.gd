## 農場系統自動測試：跑幾天流程、檢查數字、存讀檔，並截圖。
## godot --path . res://farm/systems/demo/farm_systems_demo.tscn -- --farmtest <截圖資料夾>
extends Node

var demo
var out := "/tmp/farmshots"
var cam: Camera3D
var fails := 0

func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1

func shot(name: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + name + ".png")
	print("SHOT ", name)

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func look(from: Vector3, at: Vector3) -> void:
	cam.position = from
	cam.look_at(at)
	cam.make_current()

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--farmtest")
	if i >= 0 and i + 1 < args.size():
		out = args[i + 1]
	DirAccess.make_dir_recursive_absolute(out)
	demo = get_parent()
	await get_tree().process_frame
	run()

func run() -> void:
	var st: FarmState = demo.state
	st.save_path = "user://farm_test_save.json"
	st.delete_save()
	st.clock.paused = true
	TranslationServer.set_locale("zh_TW")
	cam = Camera3D.new()
	cam.fov = 50
	demo.add_child(cam)
	await wait(1.0)

	# --- 第 1 天早上：全景 ---
	st.clock.minutes = 8 * 60
	look(Vector3(1, 15, 17), Vector3(1, 0, -2))
	await wait(0.5)
	await shot("01_overview_morning")

	# --- 主角拿鋤頭站在田邊：看得到田格、手上的工具、目標光圈 ---
	var pl = demo.player
	pl.position = Vector3(-6.0, 0, 2.7)
	pl.yaw = 0.35
	pl._select(1)
	pl.cam.make_current()
	await wait(0.6)
	check(pl.target is CropPlot, "鋤頭對準田格")
	await shot("00_hoe_at_field")
	pl._select(2)
	pl._do_swing()
	await wait(0.15)
	await shot("00b_watering_can_swing")
	pl._select(0)

	# --- 碰撞：往穀倉走會被擋住、往雞舍圍欄走會被擋住 ---
	pl.yaw = 0.0
	pl.position = Vector3(-2.5, 0, -9)
	Input.action_press("ui_up")
	await wait(2.0)
	Input.action_release("ui_up")
	check(pl.position.z > -13.5, "撞到穀倉停下（z=%.1f）" % pl.position.z)
	pl.position = Vector3(4.5, 0, 0)
	Input.action_press("ui_up")
	await wait(1.5)
	Input.action_release("ui_up")
	check(pl.position.z > -2.3, "撞到雞舍圍欄停下（z=%.1f）" % pl.position.z)
	var cgate: SwingDoor = demo.pens.chicken.gate
	check(cgate != null and not cgate.is_open, "雞舍柵門一開始是關的")
	pl.position = Vector3(cgate.global_position.x, 0, 0)
	Input.action_press("ui_up")
	await wait(1.2)
	Input.action_release("ui_up")
	check(pl.position.z > -2.3, "柵門關著時進不去（z=%.1f）" % pl.position.z)
	check(cgate.get_interact_prompt() != "", "柵門有開門提示")
	cgate.interact()
	await wait(0.5)
	pl.position = Vector3(cgate.global_position.x, 0, 0)
	Input.action_press("ui_up")
	await wait(1.2)
	Input.action_release("ui_up")
	check(pl.position.z < -2.5, "打開柵門走得進雞舍（z=%.1f）" % pl.position.z)
	cgate.interact()
	check(not cgate.is_open, "再按一次關上柵門")

	# --- 小屋：門關著擋人、開門走進去、屋頂隱藏、床在裡面 ---
	var house: FarmHouse = demo.house
	var hp := house.global_position
	pl.position = hp + Vector3(0, 0, 3.6)
	pl.yaw = 0.0
	await wait(0.3)
	pl.cam.make_current()
	await wait(0.4)
	await shot("11_house_outside")
	Input.action_press("ui_up")
	await wait(1.0)
	Input.action_release("ui_up")
	check(pl.position.z > hp.z + 2.0, "門關著進不了小屋（z=%.1f）" % pl.position.z)
	house.door.interact()
	await wait(0.5)
	Input.action_press("ui_up")
	await wait(1.4)
	Input.action_release("ui_up")
	await wait(0.3)
	check(pl.position.z < hp.z + 1.5, "開門走進小屋（z=%.1f）" % pl.position.z)
	check(house.is_player_inside() and house.get_node("Roof").visible and house.get_node("Front").visible, "進屋後牆和屋頂都還在")
	check(house.bed.global_position.distance_to(pl.global_position) < 3.5, "床在屋裡、走得到")
	pl.position = hp + Vector3(0.8, 0, 1.0)
	pl.yaw = 0.5
	await wait(0.8)
	check(house.faded_parts().size() == 0, "屋內鏡頭不穿牆，牆不用淡出（%d 片）" % house.faded_parts().size())
	await shot("12_house_inside")
	look(hp + Vector3(-7.0, 2.0, 2.0), pl.global_position + Vector3(0, 0.9, 0))
	await wait(0.8)
	check(house.faded_parts().size() > 0, "屋外擋住鏡頭的牆變半透明（%d 片）" % house.faded_parts().size())
	await shot("12b_house_wall_fade")
	pl.cam.make_current()
	pl.position = Vector3(0, 0, 3)
	await wait(0.3)
	check(not house.is_player_inside(), "出屋後屋頂顯示")
	house.door.set_open(false, true)

	# --- 商店看得出來 ---
	look(Vector3(-6.5, 4.0, 13.5), Vector3(-13.3, 2.2, 7.2))
	await wait(0.3)
	await shot("13_shop_stall")
	pl.position = Vector3(0, 0, 3)

	# --- 種田 ---
	var plots: Array = demo.field.plots()
	var p0: CropPlot = plots[0]
	check(p0.get_tool_prompt("hoe") != "", "草地可以翻土")
	for k in 6:
		plots[k].use_tool("hoe")
	for k in 4:
		check(plots[k].use_tool("seeds:carrot"), "種紅蘿蔔 %d" % k)
	check(plots[4].use_tool("seeds:turnip"), "種蕪菁")
	check(st.inventory.count("seeds:carrot") == 2, "紅蘿蔔種子剩 2")
	for k in 3:
		plots[k].use_tool("watering_can")
	check(plots[0].watered and not plots[3].watered, "澆水狀態正確")

	# --- 餵動物：用食槽整欄一起餵 ---
	var chick_pen: FarmPen = demo.pens.chicken
	var hay_before := st.inventory.count("feed:hay")
	var fed_signals := [0]
	for a: FarmAnimal in chick_pen.animals():
		a.fed.connect(func(_a, _id): fed_signals[0] += 1)
	check(chick_pen.trough().use_tool("feed:hay"), "倒乾草進食槽")
	check(chick_pen.hungry_animals().is_empty(), "雞全部吃到")
	check(fed_signals[0] == 3, "fed 訊號發了 3 次")
	check(st.inventory.count("feed:hay") == hay_before - 6, "乾草用掉 6（3 隻吃 + 3 份留槽）")
	# 豬手餵一隻
	var pig: FarmAnimal = demo.pens.pig.animals()[0]
	check(pig.use_tool("feed:hay"), "手餵豬")
	pig.interact()
	check(pig.petted_today, "摸豬")
	demo.player.position = Vector3(-4.5, 0, 2.4)
	demo.player.yaw = 0.9
	await wait(0.3)
	look(Vector3(-3, 5.5, 7.5), Vector3(-3, 0, -1))
	await shot("02_day1_field_and_pens")

	# --- 傍晚、晚上光影 ---
	st.clock.minutes = 18 * 60 + 20
	look(Vector3(1, 15, 17), Vector3(1, 0, -2))
	await wait(0.4)
	await shot("03_sunset")
	st.clock.minutes = 22 * 60
	await wait(0.4)
	await shot("04_night")

	# --- 睡覺結算 ---
	var report := st.sleep()
	check(st.clock.day == 2, "睡覺後到第 2 天")
	check(report.grown == 3, "澆水的 3 格長大了（實際 %d）" % report.grown)
	check(report.produced.get("egg", 0) == 3, "雞產了 3 顆蛋")
	check(report.hungry.size() == 3, "沒餵的豬 1 隻、羊 2 隻餓肚子（實際 %d）" % report.hungry.size())
	check(chick_pen.hungry_animals().is_empty(), "早上食槽剩下的乾草自動餵雞")
	check(chick_pen.trough().stock.is_empty(), "食槽用完")
	look(Vector3(1, 15, 17), Vector3(1, 0, -2))
	await wait(1.6)
	await shot("05_sleep_report")
	demo.hud.close_panels()

	# --- 第 2~4 天：每天澆水、餵食、收蛋、出貨 ---
	var eggs := 0
	for day in 3:
		st.clock.minutes = 9 * 60
		for p: CropPlot in plots:
			if p.state == CropPlot.PLANTED:
				p.use_tool("watering_can")
		for pen in demo.pens.values():
			pen.trough().use_tool("feed:hay")
			for a: FarmAnimal in pen.animals():
				if a.product_ready != "":
					a.interact()
					eggs += 1
				a.interact()
		if day == 1:
			# 改良飼料：模擬腐化線把一隻雞的倍率和等級調高
			var c: FarmAnimal = chick_pen.animals()[0]
			c.value_mult = 1.5
			c.corruption_level = 2
		if day < 2:
			st.inventory.add("feed:hay", 10)
			st.sleep()
	check(eggs >= 6, "收到產品（%d 個）" % eggs)
	check(plots[0].is_ready(), "紅蘿蔔 3 天後成熟")
	check(not plots[4].is_ready(), "蕪菁還沒熟（要 4 天）")

	st.clock.minutes = 10 * 60
	demo.hud.close_panels()
	await wait(1.6)
	look(Vector3(-5, 4.5, 6), Vector3(-6, 0, 0))
	await shot("06_crops_grown")

	# 收成
	var carrots_before := st.inventory.count("carrot")
	for p: CropPlot in plots:
		if p.is_ready():
			p.interact()
	# 第 1 天只澆了前 3 格，第 4 格紅蘿蔔晚一天熟
	check(st.inventory.count("carrot") == carrots_before + 3, "收成 3 根紅蘿蔔")
	check(not plots[3].is_ready(), "第 1 天沒澆水的那格晚一天")
	check(plots[0].state == CropPlot.TILLED, "收成後變回翻好的土")

	# 背包（中文）
	demo.hud.toggle_inventory()
	await wait(0.3)
	await shot("08_inventory_zh")
	demo.hud.close_panels()

	# 出貨
	var value := 0
	for k in st.inventory.items:
		if FarmData.is_shippable(k):
			value += FarmData.sell_price(k) * st.inventory.count(k)
	check(demo.bin.interact(), "放進出貨箱")
	check(demo.bin.pending_value() == value, "出貨箱金額 $%d" % value)
	var money_before := st.money
	var r2 := st.sleep()
	check(st.money == money_before + value, "睡覺後拿到 $%d（現在 $%d）" % [value, st.money])
	check(r2.income == value, "結算畫面收入正確")
	demo.hud.close_panels()
	st.clock.minutes = 9 * 60
	await wait(1.6)
	look(Vector3(5, 6.5, 4.5), Vector3(5, 0.3, -2.5))
	await shot("07_animals_products")

	# 商店（英文）
	TranslationServer.set_locale("en")
	check(st.buy("seeds:turnip", 2), "買蕪菁種子")
	demo.hud.open_shop()
	look(Vector3(1, 15, 17), Vector3(1, 0, -2))
	await wait(0.3)
	await shot("09_shop_en")
	demo.hud.close_panels()
	demo.hud.toggle_inventory()
	await wait(0.3)
	await shot("10_inventory_en")
	demo.hud.close_panels()
	TranslationServer.set_locale("zh_TW")

	# --- 存檔、讀檔 ---
	st.clock.minutes = 11 * 60
	plots[7].use_tool("hoe")
	var before := JSON.stringify(_strip(st.get_save_data()))
	st.save_game()
	# 把狀態弄亂再讀回來
	st.money = 1
	st.inventory.clear()
	for p: CropPlot in plots:
		p.load_save_data({})
	chick_pen.load_save_data({animals = []})
	check(chick_pen.animals().is_empty(), "清空雞舍")
	check(st.load_game(), "讀檔")
	await get_tree().process_frame
	var after := JSON.stringify(_strip(st.get_save_data()))
	check(before == after, "存讀檔後狀態一樣")
	check(chick_pen.animals().size() == 3, "雞讀回 3 隻")
	var c0: FarmAnimal = chick_pen.animals()[0]
	check(c0.corruption_level == 2 and is_equal_approx(c0.value_mult, 1.5), "腐化欄位讀回來")
	if before != after:
		print(before)
		print(after)

	# --- 凌晨 2 點昏倒 ---
	st.clock.paused = false
	st.clock.minutes = 25 * 60 + 59
	st.clock.advance(2.0)
	await wait(0.2)
	check(st.clock.day == 6, "凌晨 2 點自動昏倒換日（第 %d 天）" % st.clock.day)
	st.clock.paused = true
	demo.hud.close_panels()
	st.delete_save()
	print("FARMTEST DONE fails=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)

## 動物位置會一直動，比對時拿掉
func _strip(d: Dictionary) -> Dictionary:
	for k in d.nodes:
		if d.nodes[k].has("animals"):
			for a in d.nodes[k].animals:
				a.erase("x")
				a.erase("z")
	return d
