# 模型展示間：在 Godot 打開 showcase.tscn，按 F6（執行目前場景）
# ←/→ 或 A/D 切換模型；Q 切換動畫（待機／走路）；滑鼠左鍵拖曳旋轉；滾輪縮放；空白鍵暫停自動旋轉；Esc 離開
extends Node3D

var items := []   # 目前清單 [{id, name, node, file}]
var game_items := []
var asset_items := []
var on_assets := false
const ASSET_DIR := "res://assets/kenney_nature/"
const CUSTOM_DIR := "res://assets/custom/"
const FARM_DIR := "res://assets/farm/"
const FARM_NAMES := {farm_cow="小牛", farm_chicken="小雞", farm_pig="小豬", farm_sheep="小羊", farm_dog="小狗",
	farm_barn="穀倉", farm_silo="筒倉", farm_windmill="風車", farm_fence="圍欄（一段 2 公尺）", farm_fence_post="圍欄收尾柱",
	farm_fence_gate="柵門", farm_haybale="乾草捆", farm_haystack="乾草堆", farm_sign="木牌", farm_barrel="木桶",
	farm_crate="木箱", farm_planter="花箱", farm_daisy="雛菊", farm_grass="草叢", farm_tree="圓樹", farm_bush="灌木",
	farm_cow_c1="小牛（腐化1 微妙）", farm_cow_c2="小牛（腐化2 不對勁）", farm_cow_c3="小牛（腐化3 變異）", farm_chicken_c1="小雞（腐化1 微妙）", farm_chicken_c2="小雞（腐化2 不對勁）", farm_chicken_c3="小雞（腐化3 變異）", farm_pig_c1="小豬（腐化1 微妙）", farm_pig_c2="小豬（腐化2 不對勁）", farm_pig_c3="小豬（腐化3 變異）", farm_sheep_c1="小羊（腐化1 微妙）", farm_sheep_c2="小羊（腐化2 不對勁）", farm_sheep_c3="小羊（腐化3 變異）",
	farm_boss_mother="最終 Boss：母體（變異的外婆）", farm_boss_mother_dark="最終 Boss：母體（黑暗版）", farm_grandma="外婆",
	farm_crop_carrot_s1="紅蘿蔔（種子）", farm_crop_carrot_s2="紅蘿蔔（發芽）", farm_crop_carrot_s3="紅蘿蔔（長葉）", farm_crop_carrot_s4="紅蘿蔔（成熟）", farm_crop_grass_s1="牧草（種子）", farm_crop_grass_s2="牧草（發芽）", farm_crop_grass_s3="牧草（長葉）", farm_crop_grass_s4="牧草（成熟）", farm_crop_corn_s1="玉米（種子）", farm_crop_corn_s2="玉米（發芽）", farm_crop_corn_s3="玉米（長葉）", farm_crop_corn_s4="玉米（成熟）", farm_crop_bellherb_s1="白鈴草（種子）", farm_crop_bellherb_s2="白鈴草（發芽）", farm_crop_bellherb_s3="白鈴草（長葉）", farm_crop_bellherb_s4="白鈴草（成熟）", farm_crop_carrot_corrupt="紅蘿蔔（腐化）", farm_crop_grass_corrupt="牧草（腐化）", farm_crop_corn_corrupt="玉米（腐化）", farm_item_carrot="採收：紅蘿蔔", farm_item_hay="採收：乾草束", farm_item_corn="採收：玉米棒", farm_item_bellherb="採收：白鈴草束", farm_plot="田地", farm_plot_wet="田地（澆過水）", farm_plot_corrupt="田地（腐化）", farm_shipping_bin="出貨箱", farm_trough="食槽", farm_coop="雞舍", farm_cellar_door="地窖門", farm_tool_hoe="手持：鋤頭", farm_tool_watering_can="手持：澆水壺", farm_tool_seeds="手持：種子袋", farm_tool_feed="手持：飼料桶", farm_item_egg="產品：雞蛋", farm_item_wool="產品：羊毛", farm_item_truffle="產品：松露", farm_item_feed="道具：普通飼料", farm_item_feed_mystery="道具：外婆的改良飼料", farm_item_purifier="道具：淨化劑", farm_item_notebook="道具：外婆的筆記本", farm_pig_pen="豬圈", farm_sheep_pen="羊圈", farm_cow_shed="牛棚", farm_workshop="加工坊", farm_market_stall="市集攤位", farm_cellar_cauldron="地窖：大鍋", farm_cellar_table="地窖：實驗桌", farm_cellar_shelf="地窖：藥罐架", farm_item_milk="產品：牛奶", farm_item_cheese="加工品：起司", farm_item_yarn="加工品：毛線", farm_egg_collector="自動化：撿蛋機", farm_sprinkler="自動化：灑水器", farm_cow_c4="小牛（腐化4 恐怖）", farm_chicken_c4="小雞（腐化4 恐怖）", farm_pig_c4="小豬（腐化4 恐怖）", farm_sheep_c4="小羊（腐化4 恐怖）", farm_grandma_frail="外婆（淨化後，溫馨結局）", farm_tool_pitchfork="武器：乾草叉", farm_tool_spray_gun="武器：淨化噴霧槍", farm_tool_shock_baton="武器：改良電擊棒"}
var anim_name := "idle"
var player: AnimationPlayer
var idx := 0
var yaw := 0.6
var pitch := -0.25
var dist := 6.0
var auto := true
var dragging := false
var cam: Camera3D
var stand: Node3D
var title: Label
var info: Label

func _ready() -> void:
	Models.init()
	_env()
	stand = Node3D.new()
	add_child(stand)
	cam = Camera3D.new()
	cam.fov = 45
	add_child(cam)
	for id in Models.NAMES.keys():
		var path = Models.SCENE_DIR + id + ".tscn"
		items.append({id=id, name=Models.NAMES[id], file=path if ResourceLoader.exists(path) else "（程式產生：scripts/models.gd）"})
	for p in _plants():
		items.append(p)
	game_items = items
	asset_items = _assets()
	_ui()
	_show(0)

func _env() -> void:
	var we = WorldEnvironment.new()
	var env = Environment.new()
	var sky = Sky.new()
	var sm = ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("6fa8dc"); sm.sky_horizon_color = Color("d8ecf5")
	sm.ground_horizon_color = Color("d8ecf5"); sm.ground_bottom_color = Color("9ac27a")
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	we.environment = env
	add_child(we)
	var sun = DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.7, 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40
	add_child(sun)
	var disc = CylinderMesh.new()
	disc.top_radius = 4; disc.bottom_radius = 4.2; disc.height = 0.3; disc.radial_segments = 48
	var dm = MeshInstance3D.new()
	dm.mesh = disc
	dm.position.y = -0.15
	var gm = StandardMaterial3D.new()
	gm.albedo_color = Color("6fae45")
	gm.roughness = 1.0
	dm.material_override = gm
	add_child(dm)

# 樹、灌木、花是在 scripts/cute.gd 用程式產生的，這裡只供觀看
func _plants() -> Array:
	var out = []
	var trunk = Cute.trunk(Color("7a5034"))
	trunk.surface_set_material(0, Cute.foliage_mat(0.0, 1.2, 0.0, Color.WHITE))
	for kind in ["round", "cone"]:
		var g = Node3D.new()
		var t = MeshInstance3D.new(); t.mesh = trunk; t.scale = Vector3(1, 2.2, 1)
		g.add_child(t)
		var c = MeshInstance3D.new()
		if kind == "round":
			c.mesh = Cute.round_canopy()
			c.mesh.surface_set_material(0, Cute.foliage_mat(-1.0, 1.6, 0.06, Color("5cb84a")))
			c.position.y = 3.0
		else:
			c.mesh = Cute.cone_canopy()
			c.mesh.surface_set_material(0, Cute.foliage_mat(-0.6, 2.2, 0.04, Color("3f8f4a")))
			c.position.y = 2.2
		g.add_child(c)
		out.append({id="", name="圓樹" if kind == "round" else "圓錐樹", node=g, file="（程式產生：scripts/cute.gd）"})
	var b = MeshInstance3D.new()
	b.mesh = Cute.bush()
	b.mesh.surface_set_material(0, Cute.foliage_mat(0.0, 1.0, 0.03, Color("4fa64a")))
	out.append({id="", name="灌木叢", node=b, file="（程式產生：scripts/cute.gd）"})
	var f = Node3D.new()
	var pm = Cute.flower_petals(); pm.surface_set_material(0, Cute.foliage_mat(-0.1, 0.1, 0.0, Color("ffd84a")))
	var cm = Cute.flower_center(); cm.surface_set_material(0, Cute.foliage_mat(-0.3, 0.05, 0.0))
	var p1 = MeshInstance3D.new(); p1.mesh = pm
	var c1 = MeshInstance3D.new(); c1.mesh = cm
	f.add_child(p1); f.add_child(c1)
	f.scale = Vector3.ONE * 3
	out.append({id="", name="小花", node=f, file="（程式產生：scripts/cute.gd）"})
	return out

# 下載的免費素材（Kenney Nature Kit，CC0）
func _assets() -> Array:
	var out = []
	for dir in [FARM_DIR, CUSTOM_DIR, ASSET_DIR]:
		var d = DirAccess.open(dir)
		if d == null:
			continue
		var names = []
		for f in d.get_files():
			if f.ends_with(".glb"):
				names.append(f)
		names.sort()
		for f in names:
			out.append({id="", asset=dir + f, name=FARM_NAMES.get(f.get_basename(), f.get_basename()), file=dir + f})
	return out

func _ui() -> void:
	var cl = CanvasLayer.new()
	add_child(cl)
	var panel = PanelContainer.new()
	panel.position = Vector2(24, 24)
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.14, 0.1, 0.85)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 18; sb.content_margin_right = 18; sb.content_margin_top = 12; sb.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", sb)
	cl.add_child(panel)
	var vb = VBoxContainer.new()
	panel.add_child(vb)
	title = Label.new()
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color("9be36a"))
	vb.add_child(title)
	info = Label.new()
	info.add_theme_font_size_override("font_size", 17)
	vb.add_child(info)
	var help = Label.new()
	help.text = "Tab 切換 遊戲模型／素材庫　｜　←/→ 或 A/D 切換　｜　Q 切換動畫　｜　左鍵拖曳旋轉　｜　滾輪縮放　｜　空白鍵 暫停旋轉　｜　Esc 離開"
	help.add_theme_font_size_override("font_size", 18)
	help.add_theme_color_override("font_outline_color", Color.BLACK)
	help.add_theme_constant_override("outline_size", 6)
	help.anchor_top = 1; help.anchor_bottom = 1
	help.position = Vector2(24, -48)
	cl.add_child(help)

func _show(i: int) -> void:
	idx = wrapi(i, 0, items.size())
	for c in stand.get_children():
		stand.remove_child(c)
		if not _is_plant(c):
			c.queue_free()
	var it = items[idx]
	var n: Node3D
	if it.has("node"):
		n = it.node
	elif it.has("asset"):
		n = (load(it.asset) as PackedScene).instantiate()
	else:
		n = Models.make(it.id)
	stand.add_child(n)
	player = null
	var aps = n.find_children("*", "AnimationPlayer", true, false)
	if aps.size() > 0:
		player = aps[0]
		_play()
	if n.has_node("Beam"):
		n.get_node("Beam").visible = false
	stand.scale = Vector3.ONE
	n.position = Vector3.ZERO
	var ab = _aabb(stand)
	var size = maxf(ab.size.x, maxf(ab.size.y, ab.size.z))
	n.position = Vector3(-ab.get_center().x, -ab.position.y, -ab.get_center().z)
	stand.scale = Vector3.ONE * (3.0 / maxf(size, 0.01))
	dist = 7.5
	title.text = "%s%s　(%d / %d)" % ["素材：" if on_assets else "", it.name, idx + 1, items.size()]
	if it.has("asset"):
		var src = "自訂模型"
		if it.file.begins_with(ASSET_DIR):
			src = "Kenney Nature Kit（CC0，可免費商用）"
		elif it.file.begins_with(FARM_DIR):
			src = "農場Q版模型（Blender 程式產生：blender/farm/）"
		info.text = "檔案：%s\n%s" % [it.file, src]
		if player:
			info.text += "\n動畫：%s（按 Q 切換）" % ", ".join(player.get_animation_list())
	elif it.id != "":
		info.text = "檔案：%s\n在左下「檔案系統」雙擊這個檔案就能編輯" % it.file
	else:
		info.text = it.file + "\n只能觀看，要改形狀請跟 Claude 說"

# 播放目前選的動畫（沒有就播第一個），並設成循環
func _play() -> void:
	var names = player.get_animation_list()
	if names.is_empty():
		return
	if not anim_name in names:
		anim_name = names[0]
	player.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
	player.play(anim_name)

func _is_plant(n: Node) -> bool:
	for it in game_items:
		if it.has("node") and it.node == n:
			return true
	return false

func _aabb(root: Node3D) -> AABB:
	var out = AABB()
	var first = true
	var inv = root.global_transform.affine_inverse()
	for v in root.find_children("*", "MeshInstance3D", true, false):
		if not (v as Node3D).is_visible_in_tree():
			continue
		var b = (inv * (v as MeshInstance3D).global_transform) * (v as MeshInstance3D).get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_RIGHT, KEY_D: _show(idx + 1)
			KEY_LEFT, KEY_A: _show(idx - 1)
			KEY_SPACE: auto = not auto
			KEY_Q:
				if player:
					var names = player.get_animation_list()
					anim_name = names[(names.find(anim_name) + 1) % names.size()]
					_play()
			KEY_TAB:
				if asset_items.size() > 0:
					on_assets = not on_assets
					items = asset_items if on_assets else game_items
					_show(0)
			KEY_ESCAPE: get_tree().quit()
	elif ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			dragging = ev.pressed
		elif ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			dist = maxf(3.0, dist * 0.9)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dist = minf(20.0, dist * 1.1)
	elif ev is InputEventMouseMotion and dragging:
		yaw -= ev.relative.x * 0.008
		pitch = clampf(pitch - ev.relative.y * 0.006, -1.3, 0.3)

func _process(dt: float) -> void:
	if auto and not dragging:
		yaw += dt * 0.5
	var target = Vector3(0, 1.4, 0)
	cam.position = target + Vector3(cos(pitch) * sin(yaw), -sin(pitch), cos(pitch) * cos(yaw)) * dist
	cam.look_at(target)

func _exit_tree() -> void:
	for it in game_items:
		if it.has("node") and is_instance_valid(it.node) and not it.node.is_inside_tree():
			it.node.free()

# 測試用：godot --path . res://showcase.tscn -- --shots /tmp/dir
func _enter_tree() -> void:
	var a = OS.get_cmdline_user_args()
	var k = a.find("--shots")
	if k >= 0 and k + 1 < a.size():
		_shots.call_deferred(a[k + 1])

func _shots(dir: String) -> void:
	auto = false
	if "--assets" in OS.get_cmdline_user_args():
		on_assets = true
		items = asset_items.filter(func(it): return it.file.begins_with(CUSTOM_DIR) or it.file.begins_with(FARM_DIR))
	DirAccess.make_dir_recursive_absolute(dir)
	for i in items.size():
		_show(i)
		for f in 6:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s/m%02d.png" % [dir, i])
	get_tree().quit()
