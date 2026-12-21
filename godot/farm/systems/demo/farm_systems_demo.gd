## 農場系統測試場景：田、雞舍、豬圈、羊圈、出貨箱、商店、床，全部用程式擺好。
## 直接按 F6 執行這個場景就能玩。自動測試：
##   godot --path . res://farm/systems/demo/farm_systems_demo.tscn -- --farmtest <截圖資料夾>
extends Node3D

const P := FarmData.FARM

var state: FarmState
var hud: FarmHUD
var player: CharacterBody3D
var field: FarmField
var pens := {}
var bin: ShippingBin
var house: FarmHouse

func _ready() -> void:
	randomize()
	_build_world()
	state = FarmState.new()
	state.name = "FarmState"
	add_child(state)
	hud = FarmHUD.new()
	hud.name = "HUD"
	add_child(hud)
	var sky := FarmSky.new()
	sky.name = "Sky"
	add_child(sky)
	sky.sun_path = sky.get_path_to($Sun)
	sky.env_path = sky.get_path_to($Env)
	sky._ready()
	_build_farm()
	# 增量與腐化（farm/progression）、戰鬥（combat/）接上農場。
	# 農場系統自己的自動測試會直接改腐化欄位，所以 --farmtest 時不接。
	if not "--farmtest" in OS.get_cmdline_user_args():
		var fb := FarmBridge.new()
		fb.name = "FarmBridge"
		add_child(fb)
		var cb := CombatBridge.new()
		cb.name = "CombatBridge"
		add_child(cb)
	# 有正式主角（player/ 那條線合併後）就用正式的，沒有就用測試小人
	if ResourceLoader.exists("res://player/player.tscn") and not "--farmtest" in OS.get_cmdline_user_args():
		player = (load("res://player/player.tscn") as PackedScene).instantiate()
	else:
		player = CharacterBody3D.new()
		player.set_script(load("res://farm/systems/demo/debug_player.gd"))
	player.name = "Player"
	player.position = Vector3(0, 0, 3)
	add_child(player)
	state.inventory.add("seeds:carrot", 6)
	state.inventory.add("seeds:turnip", 3)
	state.inventory.add("feed:hay", 12)
	if "--farmtest" in OS.get_cmdline_user_args():
		var t := Node.new()
		t.set_script(load("res://farm/systems/tests/farm_autotest.gd"))
		add_child(t)

func _model(path: String, pos: Vector3, rot_deg := 0.0, s := 1.0, solid := true, trunk := 0.0) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var n: Node3D = (load(path) as PackedScene).instantiate()
	n.position = pos
	n.rotation_degrees.y = rot_deg
	n.scale = Vector3.ONE * s
	add_child(n)
	if solid:
		FarmMesh.add_solid(n, 0.85, trunk)
	return n

func _build_world() -> void:
	var we := WorldEnvironment.new()
	we.name = "Env"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	# 霧、調色、後處理都由 FarmSky 設定
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	add_child(sun)
	# 草地
	var ground := StaticBody3D.new()
	var gm := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 120)
	gm.mesh = pm
	ground.add_child(gm)
	var gc := CollisionShape3D.new()
	var ws := WorldBoundaryShape3D.new()
	gc.shape = ws
	ground.add_child(gc)
	add_child(ground)
	# 場景裝飾
	# 大建築放大，跟主角比起來才有份量
	_model(P + "farm_barn.glb", Vector3(-2.5, 0, -16.5), 0, 1.6)
	_model(P + "farm_silo.glb", Vector3(4.5, 0, -17.5), 0, 1.7)
	_model(P + "farm_windmill.glb", Vector3(-19, 0, -14), 30, 1.8)
	for p in [Vector3(-16, 0, 2), Vector3(-17.5, 0, 11), Vector3(18, 0, -10), Vector3(19, 0, 7), Vector3(12, 0, 13), Vector3(-9, 0, 13)]:
		_model(P + "farm_tree.glb", p, randf() * 360, randf_range(0.9, 1.3), true, 0.35)
	for i in 40:
		var p := Vector3(randf_range(-20, 20), 0, randf_range(-12, 14))
		if absf(p.x) < 14 and p.z > -9 and p.z < 9:
			continue
		if Rect2(-15, -13.5, 8, 6.5).has_point(Vector2(p.x, p.z)) or Rect2(-15.5, 5, 4, 4.5).has_point(Vector2(p.x, p.z)):
			continue   # 小屋、商店裡不要長花
		_model(P + ("farm_daisy.glb" if i % 3 == 0 else "farm_grass.glb"), p, randf() * 360, randf_range(0.8, 1.2), false)
	_model(P + "farm_haystack.glb", Vector3(6, 0, -11), 20, 1.0)
	_model(P + "farm_haybale.glb", Vector3(-6.5, 0, -9), 10, 1.0)
	_build_scenery(gm)

## 地面材質、小路、草叢、樹林邊界、小道具、燈籠（farm_scenery.gd）
func _build_scenery(gm: MeshInstance3D) -> void:
	var sc := FarmScenery.new()
	sc.name = "Scenery"
	sc.ground = gm
	# 商店 → 出貨箱 → 動物圈；出貨箱 → 床、穀倉；往南出農場
	sc.paths = [
		Vector4(-11.8, 7.2, -3.0, 7.2), Vector4(-3.0, 7.2, -2.5, 3.5),
		Vector4(-2.5, 3.5, 3.0, -1.0), Vector4(3.0, -1.0, 11.5, -0.8), Vector4(11.5, -0.8, 11.5, 0.8),
		Vector4(-2.5, 3.5, -1.0, -9.0), Vector4(-1.0, -9.0, -2.5, -11.6), Vector4(-3.0, 7.2, -2.0, 18.0),
		# 小屋門口
		Vector4(-1.0, -9.0, -6.5, -7.6), Vector4(-6.5, -7.6, -11.0, -7.3),
	]
	# 主田和之後解鎖的田（farm_bridge.gd 的 FIELD_OFFSETS）
	for c in [Vector2(-7, 0), Vector2(-7, -4.4), Vector2(-7, 4.4), Vector2(-13.5, -4.4)]:
		sc.soil_rects.append(Rect2(c - Vector2(3.1, 2.0), Vector2(6.2, 4.0)))
	sc.dirt_spots = [Vector3(-1.0, -11.5, 4.0), Vector3(-12.2, 7.2, 1.8)]
	# 穀倉＋筒倉、風車、小屋、商店附近不要放雜物
	sc.keep_clear = [Rect2(-7, -22, 15, 10.5), Rect2(-22, -17, 6, 6), Rect2(-15, -13.5, 8, 6.5), Rect2(-15.5, 5, 4, 4.5),
		Rect2(-1.2, -7.8, 8.4, 6.6), Rect2(7.6, -7.8, 7.8, 6.6), Rect2(7.6, 0.6, 7.8, 7.6)]   # 三個動物圈
	sc.lantern_spots = [Vector3(-1.6, 0, -10.2), Vector3(7.3, 0, -1.0), Vector3(-3.8, 0, 4.6), Vector3(-9.2, 0, 7.9), Vector3(13.6, 0, -0.2), Vector3(-7.4, 0, -6.6)]
	add_child(sc)
	sc.build()
	# 穀倉旁邊的木頭、木桶、南瓜，路口的牌子
	sc.prop(FarmScenery.K + "log_stackLarge.glb", Vector3(-7.4, 0, -14.5), 1.1, 90, true)
	sc.prop(P + "farm_barrel.glb", Vector3(1.4, 0, -12.0), 0.9)
	sc.prop(P + "farm_barrel.glb", Vector3(2.1, 0, -12.5), 0.9)
	sc.prop(FarmScenery.K + "crop_pumpkin.glb", Vector3(-6.0, 0, -11.6), 0.5)
	sc.prop(FarmScenery.K + "crop_pumpkin.glb", Vector3(-6.6, 0, -11.2), 0.4)
	sc.prop(P + "farm_sign.glb", Vector3(-3.9, 0, 8.4), 1.2, 160)

func _build_farm() -> void:
	field = FarmField.new()
	field.name = "Field"
	field.cols = 5
	field.rows = 3
	field.position = Vector3(-7, 0, 0)
	add_child(field)
	# 圈放大一點，動物走得開、主角進去也不會卡
	for spec in [["ChickenPen", "chicken", Vector3(3, 0, -4.5), Vector2(7.5, 5.5), 3, 2],
			["PigPen", "pig", Vector3(11.5, 0, -4.5), Vector2(7, 5.5), 2, 2],     # 門朝南，對著小路
			["SheepPen", "sheep", Vector3(11.5, 0, 4.2), Vector2(7, 6.4), 2, 0]]:  # 門朝北，對著小路
		var pen := FarmPen.new()
		pen.name = spec[0]
		pen.species = spec[1]
		pen.position = spec[2]
		pen.size = spec[3]
		pen.start_count = spec[4]
		pen.gate_side = spec[5]
		add_child(pen)
		var trough := FeedTrough.new()
		trough.name = "Trough"
		# 食槽放在柵門的對面，開門時不會撞到
		trough.position = Vector3(0, 0, (pen.size.y / 2 - 0.7) * (1 if pen.gate_side == 0 else -1))
		pen.add_child(trough)
		pens[spec[1]] = pen
	# 狗在外面自由走動（不會被改良）
	var yard := FarmPen.new()
	yard.name = "Yard"
	yard.species = "dog"
	yard.size = Vector2(8, 6)
	yard.position = Vector3(0, 0, 5)
	yard.start_count = 1
	yard.build_fence = false
	add_child(yard)
	bin = ShippingBin.new()
	bin.name = "ShippingBin"
	bin.position = Vector3(-2.5, 0, 3.5)
	add_child(bin)
	var shop := ShopStand.new()
	shop.name = "Shop"
	shop.position = Vector3(-13.3, 0, 7.2)
	shop.rotation_degrees.y = 90   # 攤子正面朝東，對著小路
	add_child(shop)
	# 主角的小屋：床在裡面，門朝南
	house = FarmHouse.new()
	house.name = "House"
	house.position = Vector3(-11.0, 0, -10.2)
	add_child(house)
