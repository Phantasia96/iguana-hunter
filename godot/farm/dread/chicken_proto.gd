# 《外婆的配方》原型：10 萬隻雞。
# 抓雞 → 拔毛 → 放進背簍 → 送進加工機換錢，或丟進通道（錢少，但會發生「好事」）。
# 錢拿去升級手勁、背簍、僱幫手、蓋產線。數字從 100,000 一路減到 0，
# 中途會有怪事；雞抓完以後，通道還在叫，地窖的鎖鏈斷了，下面是一直被餵的母體。
# 共用 dread_proto.gd 的環境、主角、地窖、母體和介面；拔作物版還在原本的場景。
extends "res://farm/dread/dread_proto.gd"

const TOTAL := 100000
const YARD := Rect2(-9.0, -13.0, 14.0, 10.0)
const PASTURE := Rect2(-12.0, -52.0, 40.0, 36.0)
# 大雞寮：四層的木棚，正面朝院子（世界座標 x -10..26、z -45..-21）
const COOP := Rect2(-10.0, -45.0, 36.0, 24.0)
const TIER_H := 2.4
const TIERS := 4
const RUN_Z := Vector2(-20.6, -16.4)    # 雞寮前面的圍欄區
const TEX_DIR := "res://farm/dread/tex/"

# ───── 區域：一區抓到只剩一成，下一區就打開；越後面離加工機越遠
const ZONE_NAMES := ["院子", "雞寮前的圍欄", "雞寮一樓", "雞寮二樓", "雞寮三樓", "雞寮四樓"]
const ZONE_POOL := [100, 900, 9000, 20000, 30000, 40000]     # 加起來 10 萬
const ZONE_REAL := [100, 30, 30, 30, 30, 30]                  # 真的在走、抓得到的雞
const ZONE_FLOCK := [0, 900, 2200, 1900, 1800, 1700]          # 遠看的雞群點數
const UNLOCK_LEFT := 0.1
const UNLOCK_TEXT := [
	"",
	"院子的雞快抓完了。雞寮前的圍欄門打開了。",
	"雞寮的大門打開了。裡面比外面看起來還要大。",
	"通往二樓的木板拆掉了。",
	"通往三樓的木板拆掉了。樓上很吵。",
	"四樓的木板拆掉了。最上面那層的雞，全都朝著同一個方向。",
]
const LANE_X := [-9.0, -7.4, -5.8]       # 雞寮裡三道樓梯（往二、三、四樓），都在左邊靠前
const RAMP_Z := Vector2(-22.6, -28.6)    # 樓梯從前面往後爬
const RUN_GATE_X := Vector2(2.0, 4.0)
const DOOR_X := Vector2(5.0, 8.0)        # 雞寮大門（一樓正面的一格）
# 傳輸帶的路線：加工機 → 院子邊 → 圍欄 → 雞寮門口 → 升降機往上
const BELT_PATH := [Vector3(8.4, 0, -7.7), Vector3(5.4, 0, -8.6), Vector3(5.0, 0, -17.6),
	Vector3(8.0, 0, -23.6), Vector3(8.0, 2.4, -23.6), Vector3(8.0, 4.8, -23.6), Vector3(8.0, 7.2, -23.6)]
const BIN_POS := [Vector3.ZERO, Vector3(5.0, 0, -18.6), Vector3(9.3, 0, -23.6),
	Vector3(9.3, 2.4, -23.6), Vector3(9.3, 4.8, -23.6), Vector3(9.3, 7.2, -23.6)]
const BELT_COSTS := [120.0, 800.0, 5000.0, 25000.0, 120000.0]
const MACHINE_POS := Vector3(9.5, 0, -7.5)
const CHUTE_POS := Vector3(-6.5, 0, 2.5)
const BELT_START := Vector3(5.4, 0, -8.6)
const BELT_END := Vector3(8.4, 0, -7.7)
const HELPER_SLOTS := [
	Vector3(5.8, 0, -4.2), Vector3(5.8, 0, -11.0), Vector3(-9.6, 0, -6.0), Vector3(-9.6, 0, -11.0),
	Vector3(-3.0, 0, -13.6), Vector3(1.5, 0, -13.6), Vector3(5.8, 0, -6.4), Vector3(-9.6, 0, -8.5),
]
const LINE_RATES := [0.0, 3.0, 12.0, 40.0, 120.0, 350.0]
const PLUCK_CLICKS := [8, 6, 4, 2, 1]
const BASKET_SIZES := [1, 3, 8, 20, 50]
const HELPER_RATE := 0.4

# 計數器到這些數字時發生的怪事
const EVENTS := [
	[99000, "", "外婆的筆記：雞要抓完。通道每天都要餵。"],
	[85000, "vanish", "早上數的時候少了 337 隻。圍欄沒有破。"],
	[65000, "", "通道裡傳出雞叫聲。是從很深的地方傳上來的。"],
	[45000, "grow", "數字變多了。新來的雞，腳上沾著紅色的泥。"],
	[25000, "stare", "幫手們停下來，一起看著通道。"],
	[10000, "", "外婆家的燈熄了。"],
]
# 丟進通道累積到這些數量時，第二天會有「好事」
const BOONS := [
	[20, "price", "隔天早上，雞變肥了。（售價 +20%）"],
	[100, "line", "加工機自己轉得更快了。（產線 +20%）"],
	[500, "helper", "幫手們不再需要休息。（幫手 +30%）"],
	[2000, "calm", "雞不再逃了，牠們自己走向你。（抓得更遠）"],
	[8000, "price", "外婆的筆記：她吃飽的時候很安靜。（售價 +20%）"],
	[30000, "line", "通道的蓋子晚上會自己打開。（產線 +30%）"],
]

class Chicken:
	var zone := 0
	var node: Node3D
	var head: Node3D
	var waddle: Node3D
	var target := Vector3.ZERO
	var speed := 0.6
	var peck := 0.0

var remaining := TOTAL
var pool: Array[int] = []
var unlocked: Array[bool] = []
var belt_lv := 0
var gates: Array = []                 # gates[k]：擋住第 k 區的門（Dictionary），打開後是 null
var zone_flocks: Array = []           # 每一區自己的雞群 MultiMesh
var flock_mat: ShaderMaterial
var belt_parts: Array = []            # belt_parts[k]：接到第 k 區的那段傳輸帶和投入口
var fed := 0
var sold := 0
var pluck_lv := 0
var basket_lv := 0
var helpers := 0
var line_lv := 0
var machine_lv := 0
var to_chute := false                # 幫手和產線送去哪裡
var price_mult := 1.0
var line_mult := 1.0
var helper_mult := 1.0
var calm := false
var basket := 0
var held: Node3D = null
var pluck_progress := 0
var pluck_cd := 0.0
var auto_acc := 0.0
var fly_cd := 0.0
var event_i := 0
var boon_i := 0
var stare_t := 0.0
var finished := false
var daylight := 1.0                  # 1 = 白天，一切正常；雞抓完、找到母體時才變成 0
var work_lights: Array[OmniLight3D] = []
var work_glass: Array[StandardMaterial3D] = []

var chickens: Array[Chicken] = []
var helper_nodes: Array[Node3D] = []
var belt_items: Array[Node3D] = []
var machine_lamp: OmniLight3D
var chute_glow: OmniLight3D
var m_feather: StandardMaterial3D
var m_skin_raw: StandardMaterial3D
var m_comb: StandardMaterial3D
var m_beak: StandardMaterial3D
var m_rust: StandardMaterial3D
var m_coat: StandardMaterial3D

var count_label: Label
var count_caption: Label
var basket_label: Label


func _ready() -> void:
	rng.seed = 11
	has_field = false
	shots_mode = "--shots" in OS.get_cmdline_user_args()
	ledger_ids = ["pluck", "basket", "helper", "belt", "line", "machine", "route"]
	for k in ZONE_POOL.size():
		pool.append(ZONE_POOL[k])
		unlocked.append(k == 0)
		gates.append(null)
	_make_materials()
	_restyle_materials()
	_make_chicken_materials()
	_build_environment()
	_build_ground()
	_build_surroundings()
	_daytime_colors()
	_build_cellar()
	_build_feeding_pipe()
	_build_yard()
	_build_big_coop()
	_build_flock()
	_build_belts()
	_build_machine()
	_build_chute()
	_build_player()
	player.position = Vector3(-1.0, 0, 1.5)
	tool_rest_pos = Vector3(0.2, -0.42, -0.62)
	tool_rest_rot = Vector3(0.2, 0, 0)
	yaw = 0.0
	pitch = -0.18
	_build_hud()
	post_mat.shader = load("res://farm/dread/paint_post.gdshader")
	post_mat.set_shader_parameter("brush", 1.0)
	_build_chicken_hud()
	_refresh_ledger()
	_refill_real()
	if not shots_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if shots_mode:
		var shots := Node.new()
		shots.set_script(load("res://farm/dread/chicken_shots.gd"))
		add_child(shots)


# ───────────────────────── 外觀

# ───────────────────────── 畫風
# 手繪感：貼圖是 tex/make_textures.py 畫出來的（木板、掉漆、秋天的草地），
# 再加上 paint_post.gdshader 的筆刷濾鏡和午後的暖光。

var _tex_cache := {}
var _mat_cache := {}
var m_teal: StandardMaterial3D
var m_redwood: StandardMaterial3D
var m_whitewood: StandardMaterial3D
var m_sheet: StandardMaterial3D
var m_wire: StandardMaterial3D
var m_bark: StandardMaterial3D
var m_straw: StandardMaterial3D


func _tex(tex_name: String) -> Texture2D:
	if _tex_cache.has(tex_name):
		return _tex_cache[tex_name]
	var path := TEX_DIR + tex_name + ".png"
	var t: Texture2D
	if ResourceLoader.exists(path):
		t = load(path)
	else:
		# 還沒被編輯器匯入時，直接讀 png
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		img.generate_mipmaps()
		t = ImageTexture.create_from_image(img)
	_tex_cache[tex_name] = t
	return t


func _pmat(tex_name: String, tint := Color.WHITE, uv := 1.0, world := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex(tex_name)
	m.albedo_color = tint
	m.roughness = 0.92
	m.uv1_triplanar = true
	m.uv1_world_triplanar = world
	m.uv1_scale = Vector3(uv, uv, uv)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func _restyle_materials() -> void:
	m_wood = _pmat("wood_planks", Color(1.0, 0.95, 0.9), 0.6)
	m_wood_dark = _pmat("wood_planks_dark", Color(0.9, 0.82, 0.75), 0.6)
	m_teal = _pmat("wood_teal", Color.WHITE, 0.5)
	m_redwood = _pmat("wood_red", Color.WHITE, 0.5)
	m_whitewood = _pmat("wood_white", Color.WHITE, 0.5)
	m_sheet = _pmat("metal_sheet", Color.WHITE, 0.3)
	m_sheet.metallic = 0.35
	m_sheet.roughness = 0.6
	m_bark = _mat(Color(0.3, 0.24, 0.19), 0.95, 0.06, Color(0.16, 0.12, 0.1), 1.5)
	m_straw = _pmat("dirt_painted", Color(1.0, 0.9, 0.62), 0.18, true)
	m_wire = StandardMaterial3D.new()
	m_wire.albedo_texture = _tex("wire")
	m_wire.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m_wire.alpha_scissor_threshold = 0.4
	m_wire.cull_mode = BaseMaterial3D.CULL_DISABLED
	m_wire.metallic = 0.5
	m_wire.roughness = 0.5
	m_wire.uv1_scale = Vector3(2.9 / 0.45, 2.0 / 0.45, 1)   # 一格雞網 2.9×2.0 公尺，每 0.45 公尺重複


# 一片隨機的舊木板：大多是原木色，偶爾是褪色的藍綠、白、紅漆
func _board_mat() -> StandardMaterial3D:
	var r := rng.randf()
	if r < 0.62:
		return m_wood
	if r < 0.74:
		return m_wood_dark
	if r < 0.86:
		return m_teal
	if r < 0.94:
		return m_whitewood
	return m_redwood


# 白天看起來要像一座普通的農場：秋天午後，草地有綠有黃
func _daytime_colors() -> void:
	m_ground.albedo_texture = _tex("grass_painted")
	m_ground.albedo_color = Color(0.95, 0.95, 0.9)
	m_ground.normal_enabled = false
	m_ground.uv1_world_triplanar = true
	m_ground.uv1_scale = Vector3.ONE * 0.07
	m_grass.vertex_color_use_as_albedo = false
	m_grass.albedo_texture = _tex("grass_painted")
	m_grass.albedo_color = Color(1.0, 1.0, 0.85)
	m_grass.uv1_triplanar = true
	m_grass.uv1_world_triplanar = true
	m_grass.uv1_scale = Vector3.ONE * 0.07


func _foliage_mat(col: Color) -> StandardMaterial3D:
	var key := col.to_html()
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := _pmat("foliage", col, 0.9)
	m.backlight_enabled = true
	m.backlight = col.darkened(0.4)
	_mat_cache[key] = m
	return m


const LEAF_COLORS := [
	Color(0.98, 0.55, 0.2), Color(0.9, 0.35, 0.15), Color(0.98, 0.75, 0.28),
	Color(0.8, 0.45, 0.18), Color(0.55, 0.6, 0.25), Color(0.38, 0.48, 0.22),
]


func _autumn_tree(p: Vector3, h: float, col: Color) -> void:
	var t := Node3D.new()
	t.position = p
	t.rotation.y = rng.randf() * TAU
	add_child(t)
	_mi(_cyl(h * 0.025, h * 0.045, h * 0.62, 7), m_bark, t, Vector3(0, h * 0.31, 0), Vector3(rng.randf_range(-0.06, 0.06), 0, rng.randf_range(-0.06, 0.06)))
	var fm := _foliage_mat(col)
	var fm2 := _foliage_mat(col.lerp(LEAF_COLORS[rng.randi() % LEAF_COLORS.size()], 0.35))
	for k in 7:
		var r := h * rng.randf_range(0.15, 0.24)
		var off := Vector3(rng.randf_range(-1, 1) * h * 0.2, h * rng.randf_range(0.55, 0.86), rng.randf_range(-1, 1) * h * 0.2)
		_mi(_sphere(r, 10), fm if k % 3 else fm2, t, off, Vector3(rng.randf() * 3.0, rng.randf() * 3.0, 0), Vector3(1.0, rng.randf_range(0.7, 0.95), rng.randf_range(0.85, 1.1)))
	# 掉在地上的葉子
	var leaves := PlaneMesh.new()
	leaves.size = Vector2(h * 0.7, h * 0.7)
	var lm := _foliage_mat(col.darkened(0.15))
	_mi(leaves, lm, t, Vector3(0, 0.02, 0))


func _in_coop_zone(p: Vector3, margin: float) -> bool:
	return p.x > COOP.position.x - margin and p.x < COOP.end.x + margin and p.z > COOP.position.y - margin and p.z < RUN_Z.y + margin


# 高高的木板圍籬（院子後面的背景）
func _plank_fence(a: Vector3, b: Vector3) -> void:
	var d := b - a
	var n := int(ceil(d.length() / 2.4))
	for i in n:
		var p := a + d * ((i + 0.5) / n)
		var panel := _mi(_box(Vector3(0.08, rng.randf_range(1.8, 2.05), d.length() / n - 0.03)), m_wood_dark if rng.randf() < 0.7 else m_wood, self, p + Vector3(0, 0.95, 0))
		panel.look_at(panel.position + Vector3(d.z, 0, -d.x), Vector3.UP)
		panel.rotation.z = rng.randf_range(-0.03, 0.03)
		panel.rotation.x = rng.randf_range(-0.02, 0.02)
		var post := _mi(_box(Vector3(0.14, 2.15, 0.14)), m_wood_dark, self, a + d * (float(i) / n) + Vector3(0, 1.05, 0))
		post.rotation.y = panel.rotation.y
	var c := _collider(Vector3(0.3, 2.2, d.length()), (a + b) * 0.5 + Vector3(0, 1.1, 0), self)
	c.look_at(c.position + d, Vector3.UP)


func _build_surroundings() -> void:
	# 秋天的樹林：橘、紅、黃，夾一些還綠的
	for i in 110:
		var a := rng.randf() * TAU
		var r := rng.randf_range(20, 48)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		if _in_coop_zone(p, 3.0):
			continue
		if p.distance_to(Vector3(-15, 0, -19)) < 7.0:
			continue
		_autumn_tree(p, rng.randf_range(8, 14), LEAF_COLORS[rng.randi() % LEAF_COLORS.size()])
	for tp in [Vector3(-12.5, 0, 6.5), Vector3(13.5, 0, 6.0), Vector3(-17.0, 0, -6.0), Vector3(18.5, 0, -12.0), Vector3(30.0, 0, -30.0), Vector3(-14.0, 0, -40.0)]:
		_autumn_tree(tp, rng.randf_range(9, 12), LEAF_COLORS[rng.randi() % 4])
	# 院子後面的高木板圍籬
	_plank_fence(Vector3(-14, 0, 9.5), Vector3(16, 0, 9.5))
	_plank_fence(Vector3(16, 0, 9.5), Vector3(16, 0, -18.5))
	_plank_fence(Vector3(-13.5, 0, 9.5), Vector3(-13.5, 0, -12.5))

	# 外婆家：漆都褪了的木板屋，有門廊；遠遠的一扇窗
	var house := Node3D.new()
	house.position = Vector3(-15, 0, -19)
	house.rotation.y = 0.5
	add_child(house)
	_mi(_box(Vector3(7, 4, 5.5)), m_whitewood, house, Vector3(0, 2, 0))
	_mi(_box(Vector3(7.2, 0.5, 5.7)), m_stone, house, Vector3(0, 0.2, 0))
	var roof := PrismMesh.new()
	roof.size = Vector3(7.8, 2.6, 6.2)
	_mi(roof, _pmat("wood_planks_dark", Color(0.55, 0.38, 0.33), 0.6), house, Vector3(0, 5.3, 0))
	_mi(_box(Vector3(0.6, 1.4, 0.6)), m_stone, house, Vector3(2.2, 6.2, 0.8))
	# 門廊
	_mi(_box(Vector3(4.0, 0.15, 1.6)), m_wood, house, Vector3(0.6, 0.45, 3.5))
	for px in [-1.3, 2.5]:
		_mi(_box(Vector3(0.15, 2.6, 0.15)), m_whitewood, house, Vector3(px, 1.8, 4.2))
	_mi(_box(Vector3(4.2, 0.12, 1.8)), m_redwood, house, Vector3(0.6, 3.15, 3.55), Vector3(0.15, 0, 0))
	house_window = _mi(_box(Vector3(1.0, 1.1, 0.05)), null, house, Vector3(-1.6, 2.4, 2.77))
	for fy in [-0.6, 0.6]:
		_mi(_box(Vector3(1.25, 0.1, 0.1)), m_teal, house, Vector3(-1.6, 2.4 + fy, 2.8))
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.1, 0.06, 0.02)
	wm.emission_enabled = true
	wm.emission = Color(1.0, 0.62, 0.3)
	wm.emission_energy_multiplier = 3.0
	house_window.material_override = wm
	house_light = OmniLight3D.new()
	house_light.light_color = Color(1.0, 0.6, 0.3)
	house_light.light_energy = 2.0
	house_light.omni_range = 6.0
	house_light.position = Vector3(-1.6, 2.4, 3.6)
	house.add_child(house_light)
	_mi(_box(Vector3(1.2, 2.2, 0.08)), m_redwood, house, Vector3(1.2, 1.1, 2.78))


func _make_chicken_materials() -> void:
	m_feather = _mat(Color(0.68, 0.64, 0.56), 0.95, 0.35, Color(0.42, 0.37, 0.3), 5.0)
	m_skin_raw = _mat(Color(0.82, 0.62, 0.55), 0.45, 0.3, Color(0.62, 0.42, 0.38), 6.0)
	m_skin_raw.subsurf_scatter_enabled = true
	m_skin_raw.subsurf_scatter_strength = 0.5
	m_comb = _mat(Color(0.55, 0.06, 0.05), 0.5)
	m_beak = _mat(Color(0.75, 0.55, 0.2), 0.6)
	m_rust = _mat(Color(0.3, 0.17, 0.1), 0.7, 0.15, Color(0.12, 0.08, 0.06), 2.0)
	m_rust.metallic = 0.4
	m_coat = _mat(Color(0.16, 0.17, 0.14), 0.6, 0.2, Color(0.08, 0.09, 0.07), 3.0)


# 毛色：[主色, 翅膀尾巴的顏色, 出現機率]；大多是白雞
const PALETTES := [
	[Color(0.93, 0.91, 0.86), Color(0.85, 0.83, 0.78), 0.65],   # 白
	[Color(0.62, 0.36, 0.16), Color(0.45, 0.24, 0.1), 0.2],     # 褐
	[Color(0.85, 0.7, 0.45), Color(0.72, 0.56, 0.32), 0.1],     # 米黃
	[Color(0.12, 0.11, 0.1), Color(0.07, 0.07, 0.07), 0.05],    # 黑
]
var _palette_mats := {}
var _eye_white: StandardMaterial3D
var _eye_rim: StandardMaterial3D


func _pick_palette() -> int:
	var r := rng.randf()
	for i in PALETTES.size():
		r -= PALETTES[i][2]
		if r <= 0.0:
			return i
	return 0


func _feather_mats(i: int) -> Array:
	if not _palette_mats.has(i):
		var main: Color = PALETTES[i][0]
		var dark: Color = PALETTES[i][1]
		# 手繪感的羽毛：筆觸貼圖染上毛色
		var a := _pmat("feathers", main, 5.0)
		var b := _pmat("feathers", dark, 5.0)
		a.roughness = 0.85
		b.roughness = 0.85
		b.cull_mode = BaseMaterial3D.CULL_DISABLED
		_palette_mats[i] = [a, b]
	return _palette_mats[i]


# 憨憨的雞：胖胖的身體、大大的眼白配小瞳孔、嘴巴張開、紅色大雞冠、粗粗的橘腳
func _make_chicken(plucked := false) -> Node3D:
	var c := Node3D.new()
	var pal := _feather_mats(_pick_palette())
	var fm: StandardMaterial3D = m_skin_raw if plucked else pal[0]
	var dm: StandardMaterial3D = pal[1]
	var skin: Array = []
	var waddle := Node3D.new()   # 走路時整隻左右搖
	waddle.name = "Waddle"
	c.add_child(waddle)
	# 腳：粗粗的橘色腿和大腳掌
	for side in [-1.0, 1.0]:
		_mi(_cyl(0.018, 0.02, 0.12, 8), m_beak, c, Vector3(side * 0.06, 0.07, 0.0))
		for t in 3:
			var toe := _mi(_box(Vector3(0.022, 0.012, 0.075)), m_beak, c, Vector3(side * 0.06, 0.006, 0.0), Vector3(0, (t - 1) * 0.5, 0))
			toe.position += toe.basis.z * -0.035
	# 身體：一顆胖胖的蛋，胸口往前凸
	skin.append(_mi(_sphere(0.17, 18), fm, waddle, Vector3(0, 0.28, 0.0), Vector3(-0.1, 0, 0), Vector3(1.0, 1.08, 1.05)))
	skin.append(_mi(_sphere(0.12, 14), fm, waddle, Vector3(0, 0.3, -0.08)))
	# 頭和身體連在一起，粗脖子
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 0.5, -0.06)
	waddle.add_child(head)
	skin.append(_mi(_cyl(0.075, 0.11, 0.16, 12), fm, waddle, Vector3(0, 0.41, -0.05)))
	skin.append(_mi(_sphere(0.085, 14), fm, head, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.05, 1.0)))
	# 大眼睛：眼白往外凸，瞳孔小小的，有時候兩邊不太對稱
	# 眼白微微自己發亮、外面一圈深色的邊，畫面變成筆刷感以後還是看得出凸凸的眼睛
	if _eye_white == null:
		_eye_white = _mat(Color(0.98, 0.98, 0.96), 0.3)
		_eye_white.emission_enabled = true
		_eye_white.emission = Color(1, 1, 0.97)
		_eye_white.emission_energy_multiplier = 0.25
		_eye_rim = _mat(Color(0.12, 0.08, 0.06), 0.8)
	for side in [-1.0, 1.0]:
		var e := Vector3(side * 0.05, 0.025, -0.06)
		_mi(_sphere(0.035, 12), _eye_white, head, e)
		_mi(_sphere(0.0365, 12), _eye_rim, head, e + Vector3(side * 0.002, 0, 0.007))
		var look := Vector3(rng.randf_range(-0.008, 0.008), rng.randf_range(-0.006, 0.008), -0.027)
		_mi(_sphere(0.012, 8), _black(), head, e + look * 1.1 + Vector3(side * 0.007, 0, 0))
	# 張開的嘴：上下兩片
	_mi(_cyl(0.0, 0.03, 0.065, 8), m_beak, head, Vector3(0, -0.005, -0.105), Vector3(-PI * 0.5 + 0.25, 0, 0), Vector3(1.0, 1.0, 0.75))
	_mi(_cyl(0.0, 0.024, 0.05, 8), m_beak, head, Vector3(0, -0.035, -0.095), Vector3(-PI * 0.5 - 0.35, 0, 0), Vector3(1.0, 1.0, 0.7))
	_mi(_sphere(0.012, 6), m_comb, head, Vector3(0, -0.022, -0.1))
	# 雞冠（三瓣）和下巴的肉垂
	for k in 3:
		_mi(_sphere(0.034 - absf(k - 1) * 0.006, 10), m_comb, head, Vector3(0, 0.085 + (0.012 if k == 1 else 0.0), -0.04 + k * 0.035), Vector3(0.3 * (k - 1), 0, 0), Vector3(0.55, 1.25, 0.9))
	for side in [-1.0, 1.0]:
		_mi(_sphere(0.02, 8), m_comb, head, Vector3(side * 0.012, -0.075, -0.075), Vector3.ZERO, Vector3(0.7, 1.4, 0.8))
	var feathers := Node3D.new()
	feathers.name = "Feathers"
	waddle.add_child(feathers)
	# 圓圓的翅膀稍微張開、短短翹起來的尾巴
	for side in [-1.0, 1.0]:
		_mi(_sphere(0.1, 12), dm, feathers, Vector3(side * 0.165, 0.29, 0.02), Vector3(-0.15, 0, side * 0.35), Vector3(0.3, 0.75, 1.0))
	for k in 3:
		_mi(_sphere(0.05, 10), dm, feathers, Vector3((k - 1) * 0.045, 0.42, 0.15), Vector3(-0.4, 0, (k - 1) * 0.4), Vector3(0.5, 1.4, 0.6))
	feathers.visible = not plucked
	c.set_meta("skin", skin)
	return c


var _dark_m: StandardMaterial3D
func _dark_feather() -> StandardMaterial3D:
	if _dark_m == null:
		_dark_m = _mat(Color(0.2, 0.17, 0.13), 0.9)
		_dark_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _dark_m


var _black_mat: StandardMaterial3D
func _black() -> StandardMaterial3D:
	if _black_mat == null:
		_black_mat = StandardMaterial3D.new()
		_black_mat.albedo_color = Color(0.02, 0.02, 0.02)
	return _black_mat


func _set_plucked(c: Node3D) -> void:
	for mi in c.get_meta("skin"):
		mi.material_override = m_skin_raw
	c.get_node("Waddle/Feathers").visible = false


func _fence_line(a: Vector3, b: Vector3) -> void:
	var post := _cyl(0.06, 0.07, 1.1, 6)
	var d := b - a
	var n := int(d.length() / 2.0)
	for i in n + 1:
		var p := a + d * (float(i) / maxf(n, 1))
		_mi(post, m_wood, self, p + Vector3(0, 0.5, 0), Vector3(rng.randf_range(-0.1, 0.1), 0, rng.randf_range(-0.1, 0.1)))
		if i < n and rng.randf() > 0.15:
			var r := _mi(_box(Vector3(0.06, 0.08, d.length() / n)), m_wood, self, p + d / n * 0.5 + Vector3(0, 0.7, 0))
			r.look_at(r.position + d, Vector3.UP)
			r.rotation.z = rng.randf_range(-0.08, 0.08)
			var r2 := _mi(_box(Vector3(0.06, 0.08, d.length() / n)), m_wood, self, p + d / n * 0.5 + Vector3(0, 0.3, 0))
			r2.rotation = r.rotation


func _build_yard() -> void:
	var y := YARD
	var dirt := _pmat("dirt_painted", Color(0.95, 0.9, 0.85), 0.12, true)
	var pm := PlaneMesh.new()
	pm.size = y.size
	_mi(pm, dirt, self, Vector3(y.get_center().x, 0.01, y.get_center().y))
	# 院子的圍籬，南邊留個口
	_fence_line(Vector3(y.position.x, 0, y.position.y), Vector3(y.end.x, 0, y.position.y))
	_fence_line(Vector3(y.position.x, 0, y.position.y), Vector3(y.position.x, 0, y.end.y))
	_fence_line(Vector3(y.end.x, 0, y.position.y), Vector3(y.end.x, 0, y.end.y))
	_fence_line(Vector3(y.position.x, 0, y.end.y), Vector3(-3.0, 0, y.end.y))
	_fence_line(Vector3(1.0, 0, y.end.y), Vector3(y.end.x, 0, y.end.y))
	# 雞寮前面圍欄區的圍籬（擋住大群雞），中間有一扇門，院子抓完才打開
	var fz := RUN_Z.y
	_fence_line(Vector3(COOP.position.x, 0, fz), Vector3(RUN_GATE_X.x, 0, fz))
	_fence_line(Vector3(RUN_GATE_X.y, 0, fz), Vector3(COOP.end.x, 0, fz))
	_wall(Vector2(COOP.position.x, fz), Vector2(RUN_GATE_X.x, fz), 2.0)
	_wall(Vector2(RUN_GATE_X.y, fz), Vector2(COOP.end.x, fz), 2.0)
	for side in [COOP.position.x, COOP.end.x]:
		_fence_line(Vector3(side, 0, fz), Vector3(side, 0, COOP.end.y))
		_wall(Vector2(side, fz), Vector2(side, COOP.end.y), 2.0)
	var gate := Node3D.new()
	gate.position = Vector3(RUN_GATE_X.x, 0, fz)
	add_child(gate)
	var w := RUN_GATE_X.y - RUN_GATE_X.x
	for yy in [0.3, 0.7, 1.05]:
		_mi(_box(Vector3(w - 0.1, 0.12, 0.05)), m_teal, gate, Vector3(w * 0.5, yy, 0))
	var brace := _mi(_box(Vector3(0.08, 0.1, 2.0)), m_wood, gate, Vector3(w * 0.5, 0.68, 0), Vector3(0, PI * 0.5, 0.36))
	brace.rotation = Vector3(0, PI * 0.5, 0.0)
	brace.rotate_object_local(Vector3.RIGHT, 0.35)
	_mi(_box(Vector3(0.1, 1.3, 0.1)), m_wood, gate, Vector3(0.05, 0.65, 0))
	gates[1] = {"body": _collider(Vector3(w, 2.0, 0.3), gate.position + Vector3(w * 0.5, 1.0, 0), self),
		"swing": [[gate, -1.7]], "drop": [], "pos": gate.position + Vector3(w * 0.5, 0, 0.6)}
	var run := PlaneMesh.new()
	run.size = Vector2(COOP.size.x, RUN_Z.y - COOP.end.y)
	_mi(run, dirt, self, Vector3(COOP.get_center().x, 0.012, (RUN_Z.x + RUN_Z.y) * 0.5 - 0.2))
	# 雞舍
	var coop := Node3D.new()
	coop.position = Vector3(-6.6, 0, -10.8)
	coop.rotation.y = 0.2
	add_child(coop)
	_mi(_box(Vector3(2.6, 1.5, 1.8)), m_wood, coop, Vector3(0, 0.95, 0))
	var roof := PrismMesh.new()
	roof.size = Vector3(3.0, 0.8, 2.2)
	_mi(roof, m_sheet, coop, Vector3(0, 2.1, 0))
	_mi(_box(Vector3(0.5, 0.5, 0.05)), _black(), coop, Vector3(0.5, 0.55, 0.91))
	_mi(_box(Vector3(0.6, 1.1, 0.05)), m_teal, coop, Vector3(-0.6, 0.75, 0.92), Vector3(0, 0, 0.04))
	_mi(_box(Vector3(0.25, 0.05, 1.6)), m_wood, coop, Vector3(0.5, 0.3, 1.5), Vector3(0.45, 0, 0))
	for k in 4:
		_mi(_cyl(0.05, 0.05, 0.25, 6), m_wood, coop, Vector3(-1.2 + k * 0.8, 0.12, 0.7))
	# 院子的工作燈
	for lp in [Vector3(5.3, 0, -3.1), Vector3(-9.2, 0, -3.1), Vector3(5.5, 0, -9.6), Vector3(-2.0, 0, -13.3)]:
		_work_light(lp)
	# 飼料袋和水槽
	_mi(_box(Vector3(1.6, 0.25, 0.4)), m_metal, self, Vector3(-1.5, 0.13, -6.0))
	for k in 3:
		_mi(_box(Vector3(0.5, 0.7, 0.3)), m_burlap, self, Vector3(3.8 + k * 0.1, 0.35, -3.6 - k * 0.45), Vector3(0, k * 0.4, 0.08))


# 雞寮大門：兩片褪色的藍綠木門，一樓抓完前是關著的
func _build_coop_door(fz: float) -> void:
	var w := (DOOR_X.y - DOOR_X.x) * 0.5
	var swing := []
	for side in [0, 1]:
		var hinge := Node3D.new()
		hinge.position = Vector3(DOOR_X.x if side == 0 else DOOR_X.y, 0, fz + 0.3)
		add_child(hinge)
		var dir := 1.0 if side == 0 else -1.0
		var leaf := _mi(_box(Vector3(w - 0.04, 2.2, 0.08)), m_teal, hinge, Vector3(dir * w * 0.5, 1.12, 0))
		leaf.rotation.z = 0.0
		for yy in [0.4, 1.8]:
			_mi(_box(Vector3(w - 0.1, 0.14, 0.05)), m_wood, hinge, Vector3(dir * w * 0.5, yy, 0.07))
		_mi(_box(Vector3(0.1, 0.14, 1.9)), m_wood, hinge, Vector3(dir * w * 0.5, 1.1, 0.07), Vector3(0, PI * 0.5, 0)).rotate_object_local(Vector3.RIGHT, dir * 0.6)
		swing.append([hinge, dir * 1.9])
	var x := (DOOR_X.x + DOOR_X.y) * 0.5
	gates[2] = {"body": _collider(Vector3(DOOR_X.y - DOOR_X.x, 2.3, 0.3), Vector3(x, 1.15, fz + 0.3), self),
		"swing": swing, "drop": [], "pos": Vector3(x, 0, fz + 1.0)}


# 往上一層的木板樓梯；樓梯口釘了木板，前一層抓完才拆掉
func _build_stair(k: int) -> void:
	var lx: float = LANE_X[k - 1]
	var y0 := (k - 1) * TIER_H
	var run := RAMP_Z.x - RAMP_Z.y
	var L := sqrt(run * run + TIER_H * TIER_H)
	var ang := atan2(TIER_H, run)
	var mid := Vector3(lx, y0 + TIER_H * 0.5, (RAMP_Z.x + RAMP_Z.y) * 0.5)
	var ramp := _mi(_box(Vector3(1.2, 0.08, L)), m_wood, self, mid, Vector3(ang, 0, 0))
	ramp.position.y -= 0.04
	_collider(Vector3(1.2, 0.1, L + 0.2), mid - Vector3(0, 0.05, 0), self, Vector3(ang, 0, 0))
	for sl in 12:
		var t := (sl + 0.5) / 12.0
		_mi(_box(Vector3(1.2, 0.05, 0.08)), m_wood_dark, self, Vector3(lx, y0 + t * TIER_H + 0.02, RAMP_Z.x - t * run))
	for side in [-1.0, 1.0]:
		_mi(_box(Vector3(0.06, 0.08, L)), m_wood, self, mid + Vector3(side * 0.62, 0.9, 0), Vector3(ang, 0, 0))
		for t in [0.05, 0.5, 0.95]:
			_mi(_box(Vector3(0.06, 0.95, 0.06)), m_wood_dark, self, Vector3(lx + side * 0.62, y0 + t * TIER_H + 0.45, RAMP_Z.x - t * run))
	# 樓梯口的木板（打叉）
	var bar := Node3D.new()
	bar.position = Vector3(lx, y0, RAMP_Z.x + 0.35)
	add_child(bar)
	var drops := []
	for r in [0.6, -0.6]:
		drops.append(_mi(_box(Vector3(1.6, 0.16, 0.05)), _board_mat(), bar, Vector3(0, 0.85, 0), Vector3(0, 0, r)))
	drops.append(_mi(_box(Vector3(1.4, 0.18, 0.05)), m_wood, bar, Vector3(0, 1.4, 0.03), Vector3(0, 0, 0.05)))
	drops.append(_mi(_box(Vector3(1.4, 0.18, 0.05)), m_wood, bar, Vector3(0, 0.35, 0.03), Vector3(0, 0, -0.04)))
	gates[k + 2] = {"body": _collider(Vector3(1.4, 2.0, 0.2), bar.position + Vector3(0, 1.0, 0), self),
		"swing": [], "drop": drops, "pos": bar.position + Vector3(0, 0, 0.8)}


func _unlock(k: int) -> void:
	if unlocked[k]:
		return
	unlocked[k] = true
	var g = gates[k]
	gates[k] = null
	if g != null:
		g["body"].queue_free()
		for sw in g["swing"]:
			var t := create_tween()
			t.tween_property(sw[0], "rotation:y", sw[1], 0.01 if shots_mode else 1.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		for i in g["drop"].size():
			var d: Node3D = g["drop"][i]
			var t := create_tween()
			t.tween_interval(0.0 if shots_mode else i * 0.15)
			t.set_parallel(true)
			t.tween_property(d, "position", d.position + Vector3(rng.randf_range(-0.6, 0.6), -0.3 - d.position.y + 0.04, rng.randf_range(0.3, 0.9)), 0.01 if shots_mode else 0.5).set_ease(Tween.EASE_IN)
			t.tween_property(d, "rotation", Vector3(PI * 0.5, rng.randf_range(-1, 1), 0), 0.01 if shots_mode else 0.5)
	show_text(UNLOCK_TEXT[k])
	_refill_real()
	_refresh_ledger()


func _check_unlocks() -> void:
	for k in range(1, ZONE_POOL.size()):
		if not unlocked[k] and unlocked[k - 1] and pool[k - 1] <= unlock_at(k - 1):
			_unlock(k)


func unlock_at(k: int) -> int:
	return int(ceil(ZONE_POOL[k] * UNLOCK_LEFT))


func zone_rect(k: int) -> Rect2:
	if k == 0:
		return YARD.grow(-0.5)
	if k == 1:
		return Rect2(COOP.position.x + 0.5, RUN_Z.x + 0.2, COOP.size.x - 1.0, RUN_Z.y - RUN_Z.x - 0.6)
	# 雞寮裡面：左邊留給樓梯
	return Rect2(-4.6, COOP.position.y + 0.5, COOP.end.x - 0.5 + 4.6, COOP.size.y - 1.4)


func zone_y(k: int) -> float:
	return 0.0 if k <= 2 else (k - 2) * TIER_H


func _zone_point(k: int) -> Vector3:
	var r := zone_rect(k)
	return Vector3(rng.randf_range(r.position.x, r.end.x), zone_y(k), rng.randf_range(r.position.y, r.end.y))


# 四層樓高的破木棚：正面是雞網和矮木板，側面和後面是一片片有縫的舊木板，
# 陽光從板縫和屋頂的破洞透進去。一層 TIER_H 公尺，裡面擠滿了雞。
func _build_big_coop() -> void:
	var c := COOP
	var top := TIER_H * TIERS
	var fz := c.end.y                     # 正面的 z
	var bz := c.position.y
	var cx := c.get_center().x
	var cz := c.get_center().y
	# 地上鋪稻草；每層的樓板
	var floor0 := PlaneMesh.new()
	floor0.size = c.size
	_mi(floor0, m_straw, self, Vector3(cx, 0.015, cz))
	var straw_top := _pmat("dirt_painted", Color(1.0, 0.88, 0.6), 0.25, true)
	for k in range(1, TIERS):
		var y := k * TIER_H
		# 樓板（留一個樓梯口），人可以走在上面
		var hole := Rect2(LANE_X[k - 1] - 0.75, RAMP_Z.y - 0.3, 1.5, RAMP_Z.x - RAMP_Z.y + 0.7)
		var pieces := [
			Rect2(c.position.x, c.position.y, c.size.x, hole.position.y - c.position.y),
			Rect2(c.position.x, hole.end.y, c.size.x, c.end.y - hole.end.y),
			Rect2(c.position.x, hole.position.y, hole.position.x - c.position.x, hole.size.y),
			Rect2(hole.end.x, hole.position.y, c.end.x - hole.end.x, hole.size.y),
		]
		for r: Rect2 in pieces:
			if r.size.x < 0.01 or r.size.y < 0.01:
				continue
			var pc := Vector3(r.get_center().x, y - 0.08, r.get_center().y)
			_mi(_box(Vector3(r.size.x, 0.16, r.size.y)), m_wood_dark, self, pc)
			_collider(Vector3(r.size.x, 0.16, r.size.y), pc, self)
			var sp := PlaneMesh.new()
			sp.size = r.size - Vector2(0.05, 0.05)
			_mi(sp, straw_top, self, Vector3(pc.x, y + 0.005, pc.z))
		# 樓板的邊樑
		_mi(_box(Vector3(c.size.x + 0.3, 0.3, 0.22)), m_wood, self, Vector3(cx, y - 0.1, fz + 0.05))
		# 樓梯：從下一層的前面往後爬上來
		_build_stair(k)
	# 柱子：正面每 3 公尺一根，裡面兩排
	var bays := int(c.size.x / 3.0)
	for i in bays + 1:
		var x := c.position.x + i * c.size.x / bays
		_mi(_box(Vector3(0.26, top + 0.4, 0.26)), m_wood, self, Vector3(x, (top + 0.4) * 0.5, fz + 0.1), Vector3(0, 0, rng.randf_range(-0.012, 0.012)))
		if i % 2 == 0:
			for zz in [cz + 4.0, cz - 4.0]:
				_mi(_box(Vector3(0.22, top, 0.22)), m_wood_dark, self, Vector3(x, top * 0.5, zz))
	# 正面：每格下面一排矮木板、上面雞網；有幾格網子破了
	for k in TIERS:
		var y := k * TIER_H
		for i in bays:
			var x0 := c.position.x + i * c.size.x / bays
			var w := c.size.x / bays
			if k == 0 and absf(x0 - DOOR_X.x) < 0.1:
				continue   # 大門那一格
			var kick := _mi(_box(Vector3(w - 0.1, 0.2, 0.06)), _board_mat(), self, Vector3(x0 + w * 0.5, y + 0.1, fz + 0.2))
			kick.rotation.z = rng.randf_range(-0.03, 0.03)
			if rng.randf() < 0.88:
				var q := QuadMesh.new()
				q.size = Vector2(w - 0.1, TIER_H - 0.4)
				var wire := _mi(q, m_wire, self, Vector3(x0 + w * 0.5, y + 0.2 + (TIER_H - 0.4) * 0.5, fz + 0.22))
				wire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# 釘上去補洞的板子
			if rng.randf() < 0.18:
				var patch := _mi(_box(Vector3(rng.randf_range(0.6, 1.4), 0.22, 0.05)), _board_mat(), self,
					Vector3(x0 + rng.randf_range(0.5, w - 0.5), y + rng.randf_range(0.9, 1.9), fz + 0.25))
				patch.rotation.z = rng.randf_range(-0.5, 0.5)
	# 正面擋人：留一個大門
	_wall(Vector2(c.position.x, fz + 0.2), Vector2(DOOR_X.x, fz + 0.2), top)
	_wall(Vector2(DOOR_X.y, fz + 0.2), Vector2(c.end.x, fz + 0.2), top)
	_wall(Vector2(DOOR_X.x, fz + 0.2), Vector2(DOOR_X.y, fz + 0.2), top - 2.3, 2.3)
	_build_coop_door(fz)
	# 側面、後面：一片一片直立的舊木板，板縫透光；少數幾片掉了
	var walls := [
		[Vector3(c.position.x, 0, fz), Vector3(c.position.x, 0, bz)],
		[Vector3(c.end.x, 0, fz), Vector3(c.end.x, 0, bz)],
		[Vector3(c.position.x, 0, bz), Vector3(c.end.x, 0, bz)],
	]
	for wl in walls:
		var a: Vector3 = wl[0]
		var b: Vector3 = wl[1]
		var d := b - a
		var n := int(d.length() / 0.34)
		var run_mat := _board_mat()
		for i in n:
			if rng.randf() < 0.2:
				run_mat = _board_mat()
			if rng.randf() < 0.05:
				continue
			var p := a + d * ((i + 0.5) / n)
			var h := top + rng.randf_range(-0.25, 0.1)
			var bd := _mi(_box(Vector3(0.05, h, 0.3)), run_mat, self, p + Vector3(0, h * 0.5, 0))
			bd.look_at(bd.position + Vector3(d.z, 0, -d.x), Vector3.UP)
			bd.rotate_object_local(Vector3.FORWARD, rng.randf_range(-0.01, 0.01))
		_collider(Vector3(0.3, top, d.length()), (a + b) * 0.5 + Vector3(0, top * 0.5, 0), self).look_at((a + b) * 0.5 + Vector3(0, top * 0.5, 0) + d, Vector3.UP)
		# 外面加幾條橫的補強木條
		for yy in [1.2, top * 0.5, top - 0.8]:
			var rail := _mi(_box(Vector3(0.08, 0.18, d.length())), m_wood, self, (a + b) * 0.5 + Vector3(0, yy, 0))
			rail.look_at(rail.position + d, Vector3.UP)
			rail.translate_object_local(Vector3(0.08 if wl != walls[0] else -0.08, 0, 0))
	# 東邊的牆釘了幾片鐵皮
	for k in 4:
		var sh := _mi(_box(Vector3(0.03, rng.randf_range(1.6, 2.4), rng.randf_range(1.8, 3.0))), m_sheet, self,
			Vector3(c.end.x + 0.12, rng.randf_range(1.5, top - 1.5), rng.randf_range(bz + 3, fz - 3)))
		sh.rotation.x = rng.randf_range(-0.08, 0.08)
	# 屋頂：兩面斜的，一段段鐵皮和木板拼起來，段跟段之間有縫
	var rise := 4.6
	var half := c.size.y * 0.5 + 1.0
	var slope := atan2(rise, half)
	var slab_len := sqrt(half * half + rise * rise)
	var segs := 7
	for side in [-1.0, 1.0]:
		for i in segs:
			var sw := (c.size.x + 1.6) / segs
			var x := c.position.x - 0.8 + (i + 0.5) * sw
			var m := m_sheet if (i + int(side > 0)) % 2 == 0 else m_wood_dark
			var slab := _mi(_box(Vector3(sw - rng.randf_range(0.08, 0.35), 0.08, slab_len)), m, self,
				Vector3(x, top + rise * 0.5 + 0.1, cz + side * half * 0.5))
			slab.rotation.x = side * slope
			slab.rotation.z = rng.randf_range(-0.015, 0.015)
	_mi(_box(Vector3(c.size.x + 1.8, 0.3, 0.4)), m_wood, self, Vector3(cx, top + rise + 0.15, cz))
	# 兩頭的山牆
	for gx in [c.position.x, c.end.x]:
		var gable := PrismMesh.new()
		gable.size = Vector3(c.size.y, rise, 0.12)
		_mi(gable, m_wood_dark, self, Vector3(gx, top + rise * 0.5, cz), Vector3(0, PI * 0.5, 0))
	# 正面的斜坡道，雞從一層走到另一層
	for k in TIERS - 1:
		var x0 := c.position.x + 4.0 + k * 9.0
		var y0 := k * TIER_H
		var ramp := _mi(_box(Vector3(4.2, 0.06, 0.7)), m_wood, self, Vector3(x0 + 2.0, y0 + TIER_H * 0.5 + 0.15, fz + 0.75))
		ramp.rotation.z = atan2(TIER_H, 4.0)
		for sl in 8:
			var t := (sl + 0.5) / 8.0
			_mi(_box(Vector3(0.05, 0.05, 0.7)), m_wood_dark, self,
				Vector3(x0 + t * 4.0, y0 + t * TIER_H + 0.21, fz + 0.75))
		_mi(_box(Vector3(0.12, y0 + TIER_H * 0.5 + 0.2, 0.12)), m_wood_dark, self, Vector3(x0 + 2.0, (y0 + TIER_H * 0.5) * 0.5, fz + 1.05))
	# 招牌
	var sign_board := _mi(_box(Vector3(6.0, 1.3, 0.1)), m_teal, self, Vector3(cx, top - 0.7, fz + 0.4))
	sign_board.rotation.z = 0.02
	var lbl := Label3D.new()
	lbl.text = "雞　寮"
	lbl.font = load("res://fonts/NotoSansTC_900Black.ttf")
	lbl.font_size = 160
	lbl.pixel_size = 0.005
	lbl.modulate = Color(0.95, 0.92, 0.84)
	lbl.outline_size = 0
	lbl.shaded = true
	lbl.position = Vector3(cx, top - 0.7, fz + 0.46)
	lbl.rotation.z = 0.02
	add_child(lbl)


# 看不見的牆（只擋人）
func _wall(a: Vector2, b: Vector2, h: float, y0 := 0.0) -> StaticBody3D:
	var d := b - a
	var c := _collider(Vector3(0.3, h, d.length()), Vector3((a.x + b.x) * 0.5, y0 + h * 0.5, (a.y + b.y) * 0.5), self)
	c.rotation.y = atan2(d.x, d.y)
	return c


func _work_light(p: Vector3) -> void:
	_mi(_cyl(0.05, 0.07, 2.6, 6), m_wood, self, p + Vector3(0, 1.3, 0))
	_mi(_box(Vector3(0.6, 0.05, 0.05)), m_wood, self, p + Vector3(0.25, 2.5, 0))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.3, 0.2, 0.1)
	glass.emission_enabled = true
	glass.emission = Color(1.0, 0.62, 0.3)
	glass.emission_energy_multiplier = 2.5
	_mi(_cyl(0.07, 0.09, 0.18, 8), glass, self, p + Vector3(0.5, 2.3, 0))
	work_glass.append(glass)
	var l := OmniLight3D.new()
	work_lights.append(l)
	l.light_color = Color(1.0, 0.62, 0.32)
	l.light_energy = 1.8
	l.omni_range = 8.0
	l.omni_attenuation = 1.3
	l.position = p + Vector3(0.5, 2.15, 0)
	add_child(l)


func _build_flock() -> void:
	# 遠處的雞群：簡化過的雞（身體、脖子、頭、尾巴），毛色混著，頭會一下一下低下去啄
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(_sphere(0.17, 8), 0, Transform3D(Basis.from_euler(Vector3(-0.1, 0, 0)).scaled(Vector3(1.0, 1.08, 1.05)), Vector3(0, 0.28, 0)))
	st.append_from(_cyl(0.075, 0.11, 0.16, 8), 0, Transform3D(Basis(), Vector3(0, 0.41, -0.05)))
	st.append_from(_sphere(0.085, 6), 0, Transform3D(Basis(), Vector3(0, 0.5, -0.06)))
	st.append_from(_sphere(0.05, 6), 0, Transform3D(Basis.from_euler(Vector3(-0.4, 0, 0)).scaled(Vector3(0.6, 1.4, 0.6)), Vector3(0, 0.42, 0.15)))
	st.append_from(_cyl(0.018, 0.018, 0.12, 4), 0, Transform3D(Basis(), Vector3(0.06, 0.07, 0)))
	st.append_from(_cyl(0.018, 0.018, 0.12, 4), 0, Transform3D(Basis(), Vector3(-0.06, 0.07, 0)))
	var mesh := st.commit()
	# 每一區一個雞群：雞寮每一層靠正面的地方最多（從外面看得到），前面的圍欄區一團一團的。
	# 數量跟著那一區剩下的雞變少。
	zone_flocks.append(null)
	var mmis: Array[MultiMeshInstance3D] = []
	for k in range(1, ZONE_POOL.size()):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = ZONE_FLOCK[k]
		var r := zone_rect(k)
		var centers: Array[Vector3] = []
		for j in 30:
			centers.append(Vector3(rng.randf_range(r.position.x, r.end.x), 0, rng.randf_range(r.position.y, r.end.y)))
		for i in ZONE_FLOCK[k]:
			var p: Vector3
			if k == 1:
				while true:
					var cc := centers[rng.randi() % centers.size()]
					p = cc + Vector3(rng.randfn(0.0, 1.8), 0, rng.randfn(0.0, 0.9))
					if r.has_point(Vector2(p.x, p.z)):
						break
			else:
				var z := r.end.y - absf(rng.randfn(0.0, 6.0))
				if z < r.position.y:
					z = rng.randf_range(r.position.y, r.end.y)
				p = Vector3(rng.randf_range(r.position.x, r.end.x), 0, z)
			p.y = zone_y(k) + 0.01
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.88, 1.12))
			mm.set_instance_transform(i, Transform3D(b, p))
			var main: Color = PALETTES[_pick_palette()][0]
			mm.set_instance_color(i, main.darkened(rng.randf_range(0.0, 0.25)))
		zone_flocks.append(mm)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		mmis.append(mmi)
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_back;
uniform vec3 player_pos = vec3(0.0, -100.0, 0.0);
varying vec3 col;
void vertex() {
	// 走進雞群時，附近的雞往旁邊讓開
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 aw = o - player_pos;
	aw.y = 0.0;
	float dd = length(aw);
	if (dd < 1.3 && abs(o.y - player_pos.y) < 1.2) {
		vec3 push = aw / max(dd, 0.001) * (1.3 - dd);
		VERTEX += inverse(mat3(MODEL_MATRIX)) * push;
	}
	// 有的在走、有的低頭啄；每隻的節奏不一樣
	float ph = float(INSTANCE_ID) * 1.731;
	float peck = clamp(sin(TIME * 1.1 + ph) * 2.0 - 1.0, 0.0, 1.0) * (0.5 + 0.5 * sin(TIME * 7.0 + ph));
	float h = smoothstep(0.38, 0.55, VERTEX.y) * step(VERTEX.z, -0.01);
	VERTEX.x += sin(TIME * 9.0 + ph) * 0.02 * smoothstep(0.1, 0.5, VERTEX.y);
	VERTEX.y -= peck * 0.2 * h;
	VERTEX.z -= peck * 0.06 * h;
	col = COLOR.rgb;
}
void fragment() {
	ALBEDO = col;
	ROUGHNESS = 0.95;
}
"""
	flock_mat = ShaderMaterial.new()
	flock_mat.shader = sh
	for mmi in mmis:
		mmi.material_override = flock_mat


func _build_machine() -> void:
	var m := Node3D.new()
	m.position = MACHINE_POS
	m.rotation.y = -0.3
	add_child(m)
	_solid(Vector3(1.8, 1.7, 1.5), Vector3(0, 0.85, 0), m, m_rust)
	var hopper := CylinderMesh.new()
	hopper.top_radius = 0.9
	hopper.bottom_radius = 0.4
	hopper.height = 0.7
	hopper.radial_segments = 4
	_mi(hopper, m_rust, m, Vector3(-0.2, 2.05, 0), Vector3(0, PI * 0.25, 0))
	_mi(_cyl(0.15, 0.15, 1.6, 10), m_metal, m, Vector3(0.6, 2.4, 0.4))
	for k in 3:
		var gear := TorusMesh.new()
		gear.inner_radius = 0.12
		gear.outer_radius = 0.22
		_mi(gear, m_metal, m, Vector3(0.92, 0.6 + k * 0.4, -0.3 + k * 0.2), Vector3(0, 0, PI * 0.5))
	_mi(_box(Vector3(0.5, 0.06, 0.6)), m_metal, m, Vector3(-1.1, 0.75, 0), Vector3(0, 0, 0.3))
	# 錶和紅燈
	_mi(_cyl(0.12, 0.12, 0.04, 14), _mat(Color(0.8, 0.78, 0.7), 0.4), m, Vector3(0.3, 1.3, -0.77), Vector3(PI * 0.5, 0, 0))
	var lamp_m := StandardMaterial3D.new()
	lamp_m.albedo_color = Color(0.3, 0.05, 0.03)
	lamp_m.emission_enabled = true
	lamp_m.emission = Color(1.0, 0.25, 0.1)
	lamp_m.emission_energy_multiplier = 2.0
	_mi(_sphere(0.07, 10), lamp_m, m, Vector3(-0.4, 1.45, -0.77))
	machine_lamp = OmniLight3D.new()
	machine_lamp.light_color = Color(1.0, 0.5, 0.25)
	machine_lamp.light_energy = 2.2
	machine_lamp.omni_range = 4.5
	machine_lamp.position = Vector3(-0.2, 1.6, -1.2)
	m.add_child(machine_lamp)
	var sign := Label3D.new()
	sign.text = "加工機"
	sign.font_size = 64
	sign.pixel_size = 0.004
	sign.modulate = Color(0.75, 0.68, 0.55)
	sign.position = Vector3(0, 1.75, -0.76)
	sign.rotation.y = PI
	m.add_child(sign)
	# 輸送帶：從院子邊到加工機
	var d := BELT_END - BELT_START
	var belt := Node3D.new()
	belt.position = (BELT_START + BELT_END) * 0.5
	add_child(belt)
	belt.look_at(belt.position + d, Vector3.UP)
	_mi(_box(Vector3(0.7, 0.08, d.length())), _mat(Color(0.08, 0.08, 0.08), 0.8), belt, Vector3(0, 0.62, 0))
	for k in int(d.length() / 0.5):
		_mi(_cyl(0.05, 0.05, 0.75, 8), m_metal, belt, Vector3(0, 0.55, -d.length() * 0.5 + k * 0.5), Vector3(0, 0, PI * 0.5))
	for side in [-1.0, 1.0]:
		for k in 3:
			_mi(_box(Vector3(0.05, 0.6, 0.05)), m_metal, belt, Vector3(side * 0.32, 0.3, -d.length() * 0.5 + k * d.length() * 0.5))
	belt.visible = false
	belt.name = "Belt"
	for k in 28:
		var c := _make_chicken(true)
		c.scale = Vector3.ONE * 0.8
		add_child(c)
		c.visible = false
		belt_items.append(c)


# 傳輸帶：一段一段買，接到哪一區，那一區就有投入口；幫手和產線也只拿得到接上的地方的雞
func _build_belts() -> void:
	belt_parts.append(null)
	for k in range(1, ZONE_POOL.size()):
		var a: Vector3 = BELT_PATH[k]
		var b: Vector3 = BELT_PATH[k + 1]
		var seg := Node3D.new()
		add_child(seg)
		if absf(a.y - b.y) < 0.01:
			_belt_segment(seg, a, b)
		else:
			# 升降機：一根直的鐵架，木板一格一格往下送
			var h := b.y - a.y
			for cx in [-0.4, 0.4]:
				for cz in [-0.4, 0.4]:
					_mi(_box(Vector3(0.07, h + 0.9, 0.07)), m_rust, seg, Vector3(a.x + cx, a.y + (h + 0.9) * 0.5, a.z + cz))
			for yy in int(h / 0.5):
				_mi(_box(Vector3(0.85, 0.05, 0.85)), m_metal, seg, Vector3(a.x, a.y + 0.6 + yy * 0.5, a.z))
		var bin := Node3D.new()
		bin.position = BIN_POS[k]
		add_child(bin)
		_mi(_box(Vector3(0.9, 0.75, 0.9)), m_wood, bin, Vector3(0, 0.38, 0))
		_mi(_box(Vector3(0.95, 0.1, 0.95)), m_teal, bin, Vector3(0, 0.78, 0))
		var lbl := Label3D.new()
		lbl.text = "投入口"
		lbl.font_size = 56
		lbl.pixel_size = 0.004
		lbl.modulate = Color(0.95, 0.9, 0.78)
		lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		lbl.position = Vector3(0, 1.15, 0)
		bin.add_child(lbl)
		seg.visible = false
		bin.visible = false
		belt_parts.append([seg, bin])


func _belt_segment(parent: Node3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var belt := Node3D.new()
	belt.position = (a + b) * 0.5
	parent.add_child(belt)
	belt.look_at(belt.position + d, Vector3.UP)
	_mi(_box(Vector3(0.7, 0.08, d.length())), _mat(Color(0.08, 0.08, 0.08), 0.8), belt, Vector3(0, 0.62, 0))
	for k in int(d.length() / 0.6):
		_mi(_cyl(0.05, 0.05, 0.75, 8), m_metal, belt, Vector3(0, 0.55, -d.length() * 0.5 + k * 0.6), Vector3(0, 0, PI * 0.5))
	for side in [-1.0, 1.0]:
		for k in int(d.length() / 2.5) + 1:
			_mi(_box(Vector3(0.05, 0.6, 0.05)), m_metal, belt, Vector3(side * 0.32, 0.3, -d.length() * 0.5 + k * 2.5))


func _build_chute() -> void:
	var c := Node3D.new()
	c.position = CHUTE_POS
	c.rotation.y = 0.4
	add_child(c)
	for side in [-1.0, 1.0]:
		_mi(_box(Vector3(1.5, 0.25, 0.18)), m_stone, c, Vector3(0, 0.1, side * 0.66))
		_mi(_box(Vector3(0.18, 0.25, 1.5)), m_stone, c, Vector3(side * 0.66, 0.1, 0))
	_mi(_box(Vector3(1.15, 0.02, 1.15)), _black(), c, Vector3(0, 0.02, 0))
	# 半開的鐵柵
	var grate := Node3D.new()
	grate.position = Vector3(-0.57, 0.22, 0)
	grate.rotation.z = 1.1
	c.add_child(grate)
	for k in 6:
		_mi(_box(Vector3(1.1, 0.03, 0.03)), m_rust, grate, Vector3(0.55, 0, -0.5 + k * 0.2))
	_mi(_box(Vector3(0.03, 0.03, 1.1)), m_rust, grate, Vector3(1.05, 0, 0))
	# 往地下去的管子
	_mi(_cyl(0.25, 0.25, 1.0, 12), m_rust, c, Vector3(0.95, 0.15, 0.4), Vector3(0, 0, 1.2))
	var sign := Label3D.new()
	sign.text = "通道"
	sign.font_size = 64
	sign.pixel_size = 0.004
	sign.modulate = Color(0.7, 0.3, 0.25)
	sign.position = Vector3(0, 0.9, -0.9)
	sign.rotation.y = PI
	c.add_child(sign)
	_mi(_cyl(0.03, 0.035, 1.0, 6), m_wood, c, Vector3(0, 0.45, -0.95))
	_mi(_box(Vector3(0.5, 0.22, 0.03)), m_wood, c, Vector3(0, 0.9, -0.93))
	chute_glow = OmniLight3D.new()
	chute_glow.light_color = Color(1.0, 0.15, 0.06)
	chute_glow.light_energy = 0.6
	chute_glow.omni_range = 2.2
	chute_glow.position = Vector3(0, 0.15, 0)
	chute_glow.light_volumetric_fog_energy = 2.0
	c.add_child(chute_glow)
	# 掉在洞邊的羽毛
	for k in 14:
		var a := rng.randf() * TAU
		_mi(_box(Vector3(0.05, 0.005, 0.1)), m_feather, c, Vector3(cos(a), 0.03, sin(a)) * rng.randf_range(0.8, 1.5), Vector3(0, rng.randf() * TAU, 0))


# 地窖的天花板上多一根管子，從通道一路通到母體的嘴上面
func _build_feeding_pipe() -> void:
	# 從天花板斜斜伸下來，開口對著肚子上的嘴（避開外婆的臉）
	_mi(_cyl(0.2, 0.2, 1.4, 12), m_rust, cellar_pit, Vector3(-1.15, -1.75, 7.2), Vector3(0, 0, -0.55))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.18
	ring.outer_radius = 0.26
	_mi(ring, m_rust, cellar_pit, Vector3(-0.8, -2.35, 7.2), Vector3(0, 0, -0.55))
	for k in 30:
		_mi(_box(Vector3(0.05, 0.005, 0.1)), m_feather, cellar_pit,
			Vector3(rng.randf_range(-1.2, 1.2), -4.09, rng.randf_range(6.2, 7.4)), Vector3(0, rng.randf() * TAU, 0))
	for k in 12:
		_mi(_cyl(0.012, 0.012, rng.randf_range(0.08, 0.18), 5), _mat(Color(0.8, 0.76, 0.66), 0.6), cellar_pit,
			Vector3(rng.randf_range(-1.0, 1.0), -4.07, rng.randf_range(6.4, 7.4)), Vector3(PI * 0.5, rng.randf() * TAU, 0))


func _make_helper(p: Vector3) -> Node3D:
	# 幫手：穿雨衣、頭套著麻袋，看不到臉
	var h := Node3D.new()
	h.position = p
	add_child(h)
	var body := Node3D.new()
	body.name = "Body"
	h.add_child(body)
	var coat := CapsuleMesh.new()
	coat.radius = 0.26
	coat.height = 1.3
	_mi(coat, m_coat, body, Vector3(0, 0.75, 0))
	_mi(_sphere(0.17, 12), m_burlap, body, Vector3(0, 1.55, 0), Vector3.ZERO, Vector3(1, 1.15, 1))
	_mi(_cyl(0.18, 0.19, 0.04, 10), m_burlap, body, Vector3(0, 1.43, 0))
	for side in [-1.0, 1.0]:
		_mi(_cyl(0.05, 0.06, 0.7, 6), m_coat, body, Vector3(side * 0.3, 0.95, -0.12), Vector3(0.5, 0, side * 0.15))
	h.rotation.y = rng.randf() * TAU
	return h


func _build_chicken_hud() -> void:
	var font_bold := load("res://fonts/NotoSansTC_900Black.ttf")
	count_label = _label(54, Color(0.9, 0.86, 0.76))
	count_label.add_theme_font_override("font", font_bold)
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_label.size = Vector2(500, 70)
	count_caption = _label(16, Color(0.6, 0.56, 0.5))
	count_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_caption.size = Vector2(500, 24)
	count_caption.text = "隻雞"
	basket_label = _label(20, Color(0.82, 0.78, 0.68))
	basket_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	basket_label.size = Vector2(400, 30)
	help_label.text = "WASD 移動・左鍵 抓／拔毛・E 送出・Tab 帳本"


func _layout_hud() -> void:
	super._layout_hud()
	var vs := get_viewport().get_visible_rect().size
	count_label.position = Vector2(vs.x * 0.5 - 250, 18)
	count_caption.position = Vector2(vs.x * 0.5 - 250, 84)
	basket_label.position = Vector2(vs.x * 0.5 - 200, vs.y - 70)


# ───────────────────────── 雞

func _spawn_chicken(k: int) -> void:
	var ch := Chicken.new()
	ch.zone = k
	ch.node = _make_chicken()
	ch.head = ch.node.get_node("Waddle/Head")
	ch.waddle = ch.node.get_node("Waddle")
	add_child(ch.node)
	ch.node.position = _zone_point(k)
	ch.target = _zone_point(k)
	ch.speed = rng.randf_range(0.4, 0.8)
	ch.peck = rng.randf() * 3.0
	ch.node.rotation.y = rng.randf() * TAU
	chickens.append(ch)


func _update_chickens(delta: float) -> void:
	for ch in chickens:
		var n := ch.node
		var to := ch.target - n.position
		var away := n.position - player.position
		away.y = 0
		if not calm and away.length() < 1.6 and absf(player.position.y - zone_y(ch.zone)) < 1.0:
			to = away.normalized() * 2.0
			ch.peck = 0.0
		if to.length() < 0.2:
			ch.target = _zone_point(ch.zone)
			ch.peck = rng.randf_range(1.0, 3.5)
		if ch.peck > 0.0:
			ch.waddle.rotation.z = move_toward(ch.waddle.rotation.z, 0.0, delta)
			ch.peck -= delta
			ch.head.rotation.x = -0.6 * maxf(0.0, sin(ch.peck * 9.0))
			continue
		ch.head.rotation.x = 0.0
		var v := to.normalized() * ch.speed * (2.2 if to.length() > 1.9 else 1.0)
		n.position += v * delta
		var zr := zone_rect(ch.zone)
		n.position.x = clampf(n.position.x, zr.position.x, zr.end.x)
		n.position.z = clampf(n.position.z, zr.position.y, zr.end.y)
		n.rotation.y = lerp_angle(n.rotation.y, atan2(-v.x, -v.z), delta * 6.0)
		var tt := Time.get_ticks_msec() / 1000.0 * 11.0 + n.position.x * 3.0
		n.position.y = zone_y(ch.zone) + absf(sin(tt)) * 0.03
		ch.waddle.rotation.z = sin(tt) * 0.18


func _aimed_chicken() -> Chicken:
	var from := cam.global_position
	var fwd := -cam.global_basis.z
	var reach := 3.4 if calm else 2.6
	var best: Chicken = null
	var best_a := 0.3
	for ch in chickens:
		var d := ch.node.global_position + Vector3(0, 0.3, 0) - from
		if d.length() > reach:
			continue
		var a := fwd.angle_to(d.normalized())
		if a < best_a:
			best_a = a
			best = ch
	return best


func _remove_real(ch: Chicken) -> void:
	chickens.erase(ch)
	ch.node.queue_free()


func _reals_in(k: int) -> Array[Chicken]:
	var out: Array[Chicken] = []
	for ch in chickens:
		if ch.zone == k:
			out.append(ch)
	return out


# 數字一變就呼叫：真的雞補齊或拿掉、雞群點數、解鎖、怪事
func _counts_changed() -> void:
	var tot := 0
	for v in pool:
		tot += v
	remaining = tot
	_check_unlocks()
	_refill_real()
	_check_events()


func _refill_real() -> void:
	for k in ZONE_POOL.size():
		var reals := _reals_in(k)
		var have := reals.size()
		while have > pool[k]:
			_remove_real(reals[have - 1])
			have -= 1
		if unlocked[k]:
			while have < mini(ZONE_REAL[k], pool[k]):
				_spawn_chicken(k)
				have += 1
		if k > 0:
			var f := clampf(float(pool[k] - ZONE_REAL[k]) / float(ZONE_POOL[k] - ZONE_REAL[k]), 0.0, 1.0)
			zone_flocks[k].visible_instance_count = int(ceil(f * ZONE_FLOCK[k]))


func grab() -> bool:
	if held != null or basket >= basket_size() or remaining <= 0:
		return false
	var ch := _aimed_chicken()
	if ch == null:
		return false
	_remove_real(ch)
	pool[ch.zone] -= 1
	held = _make_chicken()
	held.scale = Vector3.ONE * 0.55
	held.position = Vector3(-0.02, -0.06, -0.02)
	held.rotation = Vector3(0.15, PI * 0.62, 0.25)
	tool_holder.add_child(held)
	pluck_progress = 0
	swing_t = 1.0
	_counts_changed()
	return true


func pluck() -> void:
	if held == null:
		return
	pluck_progress += 1
	swing_t = 0.6
	_feather_burst(held.global_position, 10 + 4 * pluck_lv)
	if pluck_progress >= PLUCK_CLICKS[pluck_lv]:
		_set_plucked(held)
		var h := held
		held = null
		basket += 1
		var t := create_tween()
		t.tween_property(h, "position", h.position + Vector3(0.2, -0.3, 0.2), 0.25)
		t.tween_callback(h.queue_free)


func _feather_burst(p: Vector3, n: int) -> void:
	var fx := CPUParticles3D.new()
	fx.one_shot = true
	fx.amount = n
	fx.lifetime = 1.6
	fx.explosiveness = 0.9
	var q := QuadMesh.new()
	q.size = Vector2(0.018, 0.03)
	fx.mesh = q
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.85, 0.82, 0.75)
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	fx.material_override = fm
	fx.direction = Vector3(0, 1, 0)
	fx.spread = 180.0
	fx.initial_velocity_min = 0.6
	fx.initial_velocity_max = 1.8
	fx.gravity = Vector3(0, -0.9, 0)
	fx.damping_min = 1.5
	fx.damping_max = 3.0
	fx.angular_velocity_min = -300
	fx.angular_velocity_max = 300
	add_child(fx)
	fx.global_position = p
	fx.emitting = true
	get_tree().create_timer(2.5).timeout.connect(fx.queue_free)


func price() -> float:
	return pow(1.5, machine_lv) * price_mult


func _near(p: Vector3, r: float) -> bool:
	return Vector2(player.position.x - p.x, player.position.z - p.z).length() < r and player.position.y > -0.5


func deliver(into_chute: bool) -> void:
	if basket <= 0:
		return
	var n := basket
	basket = 0
	if into_chute:
		_feed(n)
		_fly_to(CHUTE_POS, n)
	else:
		sold += n
		earn(n * price())
		_popup(MACHINE_POS + Vector3(0, 2.2, 0), n * price(), false)
		_fly_to(MACHINE_POS + Vector3(0, 1.8, 0), n)


# 放上傳輸帶：照帳本裡的設定送去加工機或通道
func deliver_bin(k: int) -> void:
	if basket <= 0:
		return
	var n := basket
	basket = 0
	if to_chute:
		_feed(n)
	else:
		sold += n
		earn(n * price())
		_popup(BIN_POS[k] + Vector3(0, 1.6, 0), n * price(), false)
	_fly_to(BIN_POS[k] + Vector3(0, 0.8, 0), n)


func _bin_near() -> int:
	for k in range(1, belt_lv + 1):
		var b: Vector3 = BIN_POS[k]
		if Vector2(player.position.x - b.x, player.position.z - b.z).length() < 2.0 and absf(player.position.y - b.y) < 1.0:
			return k
	return 0


func _gate_near() -> int:
	for k in range(1, ZONE_POOL.size()):
		if gates[k] == null:
			continue
		var g: Vector3 = gates[k]["pos"]
		if Vector2(player.position.x - g.x, player.position.z - g.z).length() < 2.2 and absf(player.position.y - g.y) < 1.0:
			return k
	return 0


func _feed(n: int) -> void:
	fed += n
	earn(n * price() * 0.3)
	_check_boons()


func _fly_to(dest: Vector3, n: int) -> void:
	for k in mini(n, 5):
		var c := _make_chicken(true)
		c.scale = Vector3.ONE * 0.8
		add_child(c)
		c.global_position = cam.global_position + (-cam.global_basis.z) * 0.6 + Vector3(0, -0.4, 0)
		var t := create_tween()
		t.tween_interval(k * 0.08)
		t.tween_property(c, "global_position", dest, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_callback(c.queue_free)


func basket_size() -> int:
	return BASKET_SIZES[basket_lv]


# ───────────────────────── 自動化

func _reachable(k: int) -> bool:
	return unlocked[k] and k <= belt_lv


func auto_has_chickens() -> bool:
	for k in ZONE_POOL.size():
		if _reachable(k) and pool[k] > 0:
			return true
	return false


# 幫手和產線從接得到的地方拿雞，越裡面的先拿
func _auto_take(n: int) -> int:
	var got := 0
	for k in range(ZONE_POOL.size() - 1, -1, -1):
		if got >= n:
			break
		if not _reachable(k):
			continue
		var t := mini(n - got, pool[k])
		pool[k] -= t
		got += t
	return got


func auto_rate() -> float:
	if stare_t > 0.0 or not auto_has_chickens():
		return 0.0
	return helpers * HELPER_RATE * helper_mult + LINE_RATES[line_lv] * line_mult


func _run_automation(delta: float) -> void:
	var rate := auto_rate()
	auto_acc += rate * delta
	if rate <= 0.0:
		auto_acc = 0.0
	var want := int(auto_acc)
	if want > 0:
		auto_acc -= want
		var k := _auto_take(want)
		if k > 0:
			if to_chute:
				_feed(k)
			else:
				sold += k
				earn(k * price())
			_counts_changed()
	# 幫手的動作：彎腰撿、偶爾丟一隻出去
	var now := Time.get_ticks_msec() / 1000.0
	for i in helper_nodes.size():
		var h := helper_nodes[i]
		var body: Node3D = h.get_node("Body")
		if stare_t > 0.0:
			var to := CHUTE_POS - h.position
			h.rotation.y = lerp_angle(h.rotation.y, atan2(-to.x, -to.z), delta * 3.0)
			body.rotation.x = 0.0
		else:
			body.rotation.x = 0.35 * maxf(0.0, sin(now * 2.2 + i * 1.7))
	fly_cd -= delta
	if rate > 0.0 and fly_cd <= 0.0 and helper_nodes.size() > 0 and remaining > 0:
		fly_cd = maxf(0.25, 1.5 / maxf(rate, 0.5))
		var h := helper_nodes[rng.randi() % helper_nodes.size()]
		var c := _make_chicken(true)
		c.scale = Vector3.ONE * 0.8
		add_child(c)
		c.position = h.position + Vector3(0, 1.0, 0)
		var dest := CHUTE_POS if to_chute else MACHINE_POS + Vector3(0, 1.8, 0)
		var mid := (c.position + dest) * 0.5 + Vector3(0, 3.0, 0)
		var t := create_tween()
		t.tween_property(c, "position", mid, 0.5).set_ease(Tween.EASE_OUT)
		t.tween_property(c, "position", dest, 0.5).set_ease(Tween.EASE_IN)
		t.tween_callback(c.queue_free)
	# 傳輸帶：從最遠的投入口一路送到加工機
	var path: Array = [BELT_PATH[0], BELT_PATH[1]]
	for k in range(1, belt_lv + 1):
		path.append(BELT_PATH[k + 1])
	path.reverse()
	var lens: Array[float] = []
	var total := 0.0
	for i in path.size() - 1:
		var l: float = (path[i] as Vector3).distance_to(path[i + 1])
		lens.append(l)
		total += l
	var belt: Node3D = get_node("Belt")
	var on := line_lv > 0 or belt_lv > 0
	belt.visible = on
	for k in range(1, belt_parts.size()):
		belt_parts[k][0].visible = k <= belt_lv
		belt_parts[k][1].visible = k <= belt_lv
	var speed := 0.0 if stare_t > 0.0 else 0.6 + line_lv * 0.3
	var n_show := mini(belt_items.size(), int(total / 0.9))
	for i in belt_items.size():
		var c := belt_items[i]
		c.visible = on and remaining > 0 and i < n_show
		if not c.visible:
			continue
		var dist := fmod(now * speed + total * float(i) / n_show, total)
		var j := 0
		while j < lens.size() - 1 and dist > lens[j]:
			dist -= lens[j]
			j += 1
		var a: Vector3 = path[j]
		var b: Vector3 = path[j + 1]
		c.position = a.lerp(b, clampf(dist / lens[j], 0.0, 1.0)) + Vector3(0, 0.66, 0)
		var dir := b - a
		dir.y = 0.0
		if dir.length() > 0.01:
			c.look_at(c.position + dir, Vector3.UP)


func _check_events() -> void:
	while event_i < EVENTS.size() and remaining <= EVENTS[event_i][0]:
		var e: Array = EVENTS[event_i]
		event_i += 1
		match e[1]:
			"vanish":
				var k := _deepest_with(337)
				pool[k] = maxi(0, pool[k] - 337)
			"grow":
				pool[_deepest_with(0)] += 600
			"stare":
				stare_t = 6.0
		show_text(e[2])
		var tot := 0
		for v in pool:
			tot += v
		remaining = tot
		_refill_real()
	if remaining <= 0 and not finished:
		_finish()


func _deepest_with(n: int) -> int:
	for k in range(ZONE_POOL.size() - 1, -1, -1):
		if pool[k] >= maxi(n, 1):
			return k
	return 0


func _check_boons() -> void:
	while boon_i < BOONS.size() and fed >= BOONS[boon_i][0]:
		var b: Array = BOONS[boon_i]
		boon_i += 1
		match b[1]:
			"price":
				price_mult *= 1.2
			"line":
				line_mult *= 1.2 if boon_i < BOONS.size() else 1.3
			"helper":
				helper_mult *= 1.3
			"calm":
				calm = true
		show_text(b[2])


func _finish() -> void:
	finished = true
	remaining = 0
	for k in pool.size():
		pool[k] = 0
	show_text("雞都抓完了。通道還在叫。")
	var t := create_tween()
	# 太陽一下子就沉下去了
	t.tween_property(self, "daylight", 0.35, 0.01 if shots_mode else 6.0).set_trans(Tween.TRANS_SINE)
	t.tween_interval(0.01 if shots_mode else 1.0)
	t.tween_callback(_break_chains)


func _break_chains() -> void:
	var t := create_tween()
	t.tween_property(self, "daylight", 0.0, 0.01 if shots_mode else 3.0)
	depth = MAX_DEPTH
	_open_cellar()
	show_text("地窖的鎖鏈斷了。")


# ───────────────────────── 帳本

func cost(id: String) -> float:
	match id:
		"pluck":
			return -1.0 if pluck_lv >= 4 else [10.0, 50.0, 250.0, 1200.0][pluck_lv]
		"basket":
			return -1.0 if basket_lv >= 4 else [15.0, 80.0, 400.0, 2000.0][basket_lv]
		"helper":
			return -1.0 if helpers >= HELPER_SLOTS.size() else 30.0 * pow(1.7, helpers)
		"line":
			return -1.0 if line_lv >= 5 else [200.0, 2000.0, 15000.0, 80000.0, 400000.0][line_lv]
		"machine":
			return 40.0 * pow(2.5, machine_lv)
		"route":
			return 0.0
		"belt":
			return -1.0 if belt_lv >= BELT_COSTS.size() else BELT_COSTS[belt_lv]
	return -1.0


func buy(id: String, free := false) -> bool:
	var c := cost(id)
	if c < 0 or (not free and money < c):
		return false
	if id == "belt" and not unlocked[belt_lv + 1]:
		return false
	if not free:
		money -= c
	match id:
		"pluck":
			pluck_lv += 1
		"basket":
			basket_lv += 1
		"helper":
			helper_nodes.append(_make_helper(HELPER_SLOTS[helpers]))
			helpers += 1
		"line":
			line_lv += 1
		"machine":
			machine_lv += 1
		"route":
			to_chute = not to_chute
		"belt":
			belt_lv += 1
			show_text("傳輸帶接到%s了。" % ZONE_NAMES[belt_lv])
	_refresh_ledger()
	return true


func _refresh_ledger() -> void:
	var info := {
		"pluck": ["手勁 Lv.%d" % pluck_lv, "拔一隻要點 %d 下" % PLUCK_CLICKS[pluck_lv]],
		"basket": ["背簍 %d 隻" % basket_size(), "一次帶更多去送"],
		"helper": ["幫手 ×%d" % helpers, "每人每秒處理 %.1f 隻。沒有人看過他們的臉。" % (HELPER_RATE * helper_mult)],
		"line": ["產線 Lv.%d" % line_lv, "每秒 %s 隻" % fmt(LINE_RATES[mini(line_lv + 1, 5)] * line_mult) if line_lv < 5 else "已經是最快了"],
		"machine": ["加工機 Lv.%d" % machine_lv, "每隻 $%.2f（丟通道只有三成）" % price()],
		"route": ["幫手、產線、投入口送去：" + ("通道" if to_chute else "加工機"), "按一下切換"],
		"belt": ["傳輸帶 → %s" % ZONE_NAMES[belt_lv], ("接到「%s」：那裡會有投入口，幫手和產線也拿得到那裡的雞" % ZONE_NAMES[belt_lv + 1]) if belt_lv < BELT_COSTS.size() else "已經接到最上面了"],
	}
	for id in ledger_rows:
		var r: Array = ledger_rows[id]
		r[0].text = info[id][0]
		r[1].text = info[id][1]
		var c := cost(id)
		if id == "route":
			r[2].text = "切換"
			r[2].disabled = false
			continue
		if id == "belt" and belt_lv < BELT_COSTS.size() and not unlocked[belt_lv + 1]:
			r[2].text = "還沒打開"
			r[2].disabled = true
			continue
		r[2].text = ("$ " + fmt(c)) if c >= 0 else "—"
		r[2].disabled = c < 0 or money < c


# ───────────────────────── 每格

func _input(e: InputEvent) -> void:
	if ending:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= e.relative.x * 0.0025
		pitch = clampf(pitch - e.relative.y * 0.0025, -1.4, 1.3)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_TAB:
				toggle_ledger()
			KEY_E:
				interact()
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif e is InputEventMouseButton and e.pressed and not ledger.visible:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif e.button_index == MOUSE_BUTTON_LEFT:
			use()


func use() -> void:
	if held != null:
		pluck()
	else:
		grab()


func interact() -> void:
	if _near_heart() and not ending:
		start_ending()
	elif _bin_near() > 0:
		deliver_bin(_bin_near())
	elif _near(MACHINE_POS, 3.0):
		deliver(false)
	elif _near(CHUTE_POS, 2.4):
		deliver(true)


func _prompt() -> String:
	if ending:
		return ""
	if _near_heart():
		return "[E] 握住她的手"
	if player.position.y < -1.0:
		return ""
	if basket > 0 and _bin_near() > 0:
		return "[E] 放上傳輸帶（%d 隻 → %s）" % [basket, "通道" if to_chute else "加工機"]
	var g := _gate_near()
	if g > 0:
		return "鎖著：%s還剩 %s 隻，抓到剩 %s 隻就會打開" % [ZONE_NAMES[g - 1], _commas(pool[g - 1]), _commas(unlock_at(g - 1))]
	if basket > 0 and _near(MACHINE_POS, 3.0):
		return "[E] 送進加工機（%d 隻，+$%s）" % [basket, fmt(basket * price())]
	if basket > 0 and _near(CHUTE_POS, 2.4):
		return "[E] 丟進通道（%d 隻）" % basket
	if finished and depth >= MAX_DEPTH and _near_cellar():
		return "往下走"
	if held != null:
		return "[左鍵] 拔毛  %d / %d" % [pluck_progress, PLUCK_CLICKS[pluck_lv]]
	if remaining > 0 and basket >= basket_size():
		return "背簍滿了，拿去加工機、通道或傳輸帶的投入口"
	if remaining > 0 and _aimed_chicken() != null:
		return "[左鍵] 抓"
	return ""


func _process(delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	_update_chickens(delta)
	_run_automation(delta)
	stare_t = maxf(0.0, stare_t - delta)

	# 按住左鍵：連續拔毛
	pluck_cd -= delta
	if held != null and not ledger.visible and not ending and not shots_mode \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and pluck_cd <= 0.0:
		pluck_cd = 0.18
		pluck()
	swing_t = maxf(0.0, swing_t - delta * 5.0)
	tool_holder.position = tool_rest_pos + Vector3(0, swing_t * 0.03, 0)
	tool_holder.rotation = tool_rest_rot + Vector3(0, 0, sin(swing_t * 20.0) * 0.15 * swing_t)
	viewmodel.position = Vector3(0, sin(now * 1.7) * 0.006, 0)

	prompt_label.text = _prompt()
	_layout_hud()
	_update_money_labels()
	count_label.text = _commas(remaining)
	var cur := 0
	for k in ZONE_POOL.size():
		if unlocked[k]:
			cur = k
	count_caption.text = ("隻雞　・　%s剩 %s" % [ZONE_NAMES[cur], _commas(pool[cur])]) if remaining > 0 else "隻雞　　通道還在叫"
	basket_label.text = ("背簍  %d / %d" % [basket, basket_size()]) if (basket > 0 or held != null) else ""
	depth_label.text = ("通道  已餵 %s" % _commas(fed)) if fed > 0 else ""
	var r := auto_rate()
	if r > 0:
		rate_label.text += ("　" if rate_label.text != "" else "") + "每秒處理 %s 隻" % fmt(r)
	elif (helpers > 0 or line_lv > 0) and remaining > 0 and stare_t <= 0.0:
		rate_label.text += ("　" if rate_label.text != "" else "") + "幫手沒雞可拿：傳輸帶要接到有雞的地方"
	flock_mat.set_shader_parameter("player_pos", player.global_position)
	if ledger.visible:
		_refresh_ledger()

	# 抓得越多、餵得越多，越不對勁；外婆家的燈和地窖的光跟著進度
	var progress := 1.0 - float(remaining) / TOTAL
	if not finished:
		depth = clampi(int(progress * 5.0), 0, MAX_DEPTH - 1)
		if remaining <= 10000:
			depth = 4
	var target_t := clampf(0.1 + progress * 0.6 + minf(fed / 20000.0, 1.0) * 0.3, 0.0, 1.0)
	tension = target_t if shots_mode else move_toward(tension, target_t, delta * 0.05)
	chute_glow.light_energy = 0.4 + minf(fed / 5000.0, 1.0) * 1.2 + pow(maxf(0.0, sin(now * 3.2)), 8.0) * 0.6
	_apply_tension(now)


# 白天：藍天、太陽、幾乎沒有霧，煤油燈收起來，看起來就是一座普通的養雞場
func _apply_tension(now: float) -> void:
	super._apply_tension(now)
	var d := daylight
	var night := 1.0 - d
	var sm: ProceduralSkyMaterial = env.sky.sky_material
	# 白天是秋天的午後：太陽低、金黃色，遠處有一點暖暖的霧，光從雞寮的板縫透進去
	sm.sky_top_color = Color(0.02, 0.025, 0.04).lerp(Color(0.4, 0.56, 0.78), d)
	sm.sky_horizon_color = Color(0.11, 0.12, 0.13).lerp(Color(0.96, 0.86, 0.7), d)
	sm.ground_horizon_color = Color(0.05, 0.055, 0.06).lerp(Color(0.62, 0.52, 0.4), d)
	sm.ground_bottom_color = Color(0.01, 0.01, 0.01).lerp(Color(0.25, 0.2, 0.15), d)
	env.ambient_light_color = Color(0.2, 0.23, 0.3).lerp(Color(0.62, 0.58, 0.6), d)
	env.tonemap_exposure = lerpf(1.5, 1.05, d)
	env.fog_light_color = env.fog_light_color.lerp(Color(0.95, 0.82, 0.62), d)
	env.fog_density = lerpf(0.03, 0.0035, d)
	env.fog_sky_affect = lerpf(0.85, 0.25, d)
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = lerpf(env.volumetric_fog_density, 0.0018, d)
	env.volumetric_fog_albedo = Color(0.55, 0.6, 0.62).lerp(Color(1.0, 0.9, 0.75), d)
	env.adjustment_saturation = lerpf(0.72, 1.12, d)
	env.adjustment_contrast = lerpf(1.08, 1.04, d)
	env.glow_intensity = lerpf(0.9, 0.55, d)
	env.glow_bloom = lerpf(0.05, 0.12, d)
	moon.light_color = moon.light_color.lerp(Color(1.0, 0.8, 0.56), d)
	moon.light_energy = lerpf(0.55, 2.9, d)
	moon.light_volumetric_fog_energy = lerpf(0.6, 3.0, d)
	moon.shadow_blur = lerpf(1.0, 1.8, d)
	moon.rotation_degrees = Vector3(lerpf(-38, -30, d), -35, 0)
	post_mat.set_shader_parameter("vignette", lerpf(0.9 + tension * 0.8, 0.45, d))
	post_mat.set_shader_parameter("grain", lerpf(0.06 + tension * 0.03, 0.01, d))
	post_mat.set_shader_parameter("shadow_tint", Color(0.85, 0.95, 1.0).lerp(Color.WHITE, d))
	post_mat.set_shader_parameter("high_tint", Color(1.05, 1.0, 0.9).lerp(Color.WHITE, d))
	post_mat.set_shader_parameter("warmth", d)
	# 地窖裡換回原本的色調：AgX 會把母體的暗紅洗成粉紅；筆刷感也收一點，讓她看得清楚
	env.tonemap_mode = Environment.TONE_MAPPER_AGX if d > 0.5 else Environment.TONE_MAPPER_ACES
	post_mat.set_shader_parameter("paint", lerpf(0.35, 1.0, d))
	lantern_light.get_parent().visible = d < 0.5
	for l in work_lights:
		l.light_energy = 1.8 * night
	for g in work_glass:
		g.emission_energy_multiplier = 2.5 * night
	machine_lamp.light_energy = lerpf(2.2, 0.4, d)
	house_light.visible = house_light.visible and d < 0.5
	if d > 0.5:
		house_window.material_override.emission_energy_multiplier = 0.0
	chute_glow.light_energy *= lerpf(1.0, 0.25, d)
	cellar_glow.light_energy *= lerpf(1.0, 0.1, d)


func _commas(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out


func start_ending() -> void:
	if fed <= 0:
		ending_text = "她一隻都沒有吃到。\n她還是在等你。\n\n\n試玩版到這裡結束"
	else:
		ending_text = "外婆：「謝謝你餵我。」\n你一共餵了她 %s 隻雞。\n\n\n試玩版到這裡結束" % _commas(fed)
	super.start_ending()
	note_label.text = "她的手是溫的。管子裡還在往下掉羽毛。"
