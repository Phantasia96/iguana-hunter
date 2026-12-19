# 在真正的農場場景裡跑一輪：開商店買升級、拿地窖鑰匙、買改良飼料倒進食槽、睡覺，直到動物變到 3 級。
# godot --path . res://farm/progression/tests/farm_shop_test.tscn -- --shots <截圖資料夾>
extends Node

var out := "/tmp"
var fails := 0
var farm: Node
var state: FarmState
var prog: FarmProgression
var hud: FarmHUD

func check(ok: bool, what: String) -> void:
	print("  ok   " if ok else "  FAIL ", what)
	if not ok:
		fails += 1

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func shot(name: String) -> void:
	await wait(0.4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("SHOT ", name)

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--shots")
	if i >= 0 and i + 1 < args.size():
		out = args[i + 1]
	TranslationServer.set_locale("zh_TW")
	farm = (load("res://farm/systems/demo/farm_systems_demo.tscn") as PackedScene).instantiate()
	add_child(farm)
	await wait(1.0)
	state = FarmState.find(self)
	state.autosave = false
	prog = get_node("/root/Progression")
	hud = get_tree().get_first_node_in_group("farm_hud")
	check(prog.money == state.money, "錢用農場的")
	check(prog.is_unlocked("pig_pen") and prog.is_unlocked("feed_trough"), "場景裡已有的豬圈、食槽算已解鎖")
	check(not "seeds:turnip" in state.shop_items, "蕪菁種子要先解鎖")
	hud.open_shop()
	await shot("s1_shop_start")
	for id in ["crop_turnip", "chicken_2", "field_2"]:
		check(prog.unlock(id), "買 " + id)
	check("seeds:turnip" in state.shop_items, "商店開始賣蕪菁種子")
	check(prog.stage == 2, "進入階段 2")
	check(farm.has_node("Field_2"), "第二塊田蓋好了")
	check(farm.get_node("ChickenPen").animals().size() == 4, "雞舍多一隻雞")
	state.add_money(1000)
	check(prog.unlock("cellar_key"), "買地窖鑰匙")
	check(FarmProgression.FEED_ITEM in state.shop_items, "商店開始賣改良飼料")
	hud.open_shop()
	await shot("s2_shop_cellar")
	hud.close_panels()
	var troughs := get_tree().get_nodes_in_group("farm_pen").filter(func(p): return p.species != "dog")
	var days := 0
	var max_level := 0
	while max_level < 3 and days < 25:
		state.add_money(300)
		state.buy(FarmProgression.FEED_ITEM, 8)
		for pen in troughs:
			pen.trough().use_tool(FarmProgression.FEED_ITEM)
		state.sleep()
		days += 1
		for a in get_tree().get_nodes_in_group("farm_animal"):
			max_level = maxi(max_level, a.corruption_level)
		if days == 4:
			hud.close_panels()
			await shot("s3_day_%d" % days)
	print("    %d 天後最高等級 %d，狗：%s（%d）" % [days, max_level, prog.dog_mood(), roundi(prog.dog_trust)])
	check(max_level == 3, "動物能變到 3 級")
	var dog := get_tree().get_nodes_in_group("farm_animal").filter(func(a): return a.species == "dog")
	check(dog.size() == 1 and dog[0].corruption_level == 0, "狗沒有被改良")
	hud.close_panels()
	# 白天看動物（晚上 3 級的會跑出圈變成會攻擊的）
	var cam := Camera3D.new()
	farm.add_child(cam)
	cam.look_at_from_position(Vector3(5.5, 4.5, 6.5), Vector3(6.5, 0.4, -2.5), Vector3.UP)
	cam.make_current()
	await wait(2.5)
	await shot("s4_mutated")
	print("FAILS: ", fails)
	get_tree().quit(1 if fails > 0 else 0)
