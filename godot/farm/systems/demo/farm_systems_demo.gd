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
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_density = 0.0015
	env.fog_sky_affect = 0.3
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60
	add_child(sun)
	# 草地
	var ground := StaticBody3D.new()
	var gm := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 120)
	gm.mesh = pm
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.56, 0.78, 0.45)
	gmat.roughness = 1.0
	gm.material_override = gmat
	ground.add_child(gm)
	var gc := CollisionShape3D.new()
	var ws := WorldBoundaryShape3D.new()
	gc.shape = ws
	ground.add_child(gc)
	add_child(ground)
	# 場景裝飾
	_model(P + "farm_barn.glb", Vector3(-3, 0, -13), 0, 1.0)
	_model(P + "farm_silo.glb", Vector3(3.5, 0, -14), 0, 1.0)
	_model(P + "farm_windmill.glb", Vector3(-15, 0, -12), 30, 1.0)
	for p in [Vector3(-16, 0, 2), Vector3(-14, 0, 9), Vector3(16, 0, -10), Vector3(18, 0, 6), Vector3(12, 0, 12), Vector3(-9, 0, 13)]:
		_model(P + "farm_tree.glb", p, randf() * 360, randf_range(0.9, 1.3), true, 0.35)
	for i in 40:
		var p := Vector3(randf_range(-20, 20), 0, randf_range(-12, 14))
		if absf(p.x) < 14 and p.z > -9 and p.z < 9:
			continue
		_model(P + ("farm_daisy.glb" if i % 3 == 0 else "farm_grass.glb"), p, randf() * 360, randf_range(0.8, 1.2), false)
	_model(P + "farm_haystack.glb", Vector3(5, 0, -10), 20, 1.0)
	_model(P + "farm_haybale.glb", Vector3(-6.5, 0, -9), 10, 1.0)

func _build_farm() -> void:
	field = FarmField.new()
	field.name = "Field"
	field.cols = 5
	field.rows = 3
	field.position = Vector3(-7, 0, 0)
	add_child(field)
	for spec in [["ChickenPen", "chicken", Vector3(2, 0, -4), Vector2(6, 4), 3, 2],
			["PigPen", "pig", Vector3(9.5, 0, -4), Vector2(5, 4), 2, 3],
			["SheepPen", "sheep", Vector3(9.5, 0, 3.5), Vector2(5, 5), 2, 3]]:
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
		trough.position = Vector3(0, 0, -pen.size.y / 2 + 0.7)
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
	shop.position = Vector3(-10.5, 0, 4.5)
	add_child(shop)
	var bed := FarmBed.new()
	bed.name = "Bed"
	bed.position = Vector3(-0.5, 0, -9)
	add_child(bed)
