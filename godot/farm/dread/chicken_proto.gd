# 《外婆的配方》原型：10 萬隻雞。
# 抓雞 → 拔毛 → 放進背簍 → 送進加工機換錢，或丟進通道（錢少，但會發生「好事」）。
# 錢拿去升級手勁、背簍、僱幫手、蓋產線。數字從 100,000 一路減到 0，
# 中途會有怪事；雞抓完以後，通道還在叫，地窖的鎖鏈斷了，下面是一直被餵的母體。
# 共用 dread_proto.gd 的環境、主角、地窖、母體和介面；拔作物版還在原本的場景。
extends "res://farm/dread/dread_proto.gd"

const TOTAL := 100000
const N_REAL := 34                   # 院子裡真的在走的雞
const FLOCK_N := 4500                # 遠處雞群的點數，跟著計數器變少
const YARD := Rect2(-9.0, -13.0, 14.0, 10.0)
const PASTURE := Rect2(-12.0, -52.0, 40.0, 36.0)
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
	var node: Node3D
	var head: Node3D
	var waddle: Node3D
	var target := Vector3.ZERO
	var speed := 0.6
	var peck := 0.0

var remaining := TOTAL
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
var flock: MultiMesh
var flock_total := 0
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
	ledger_ids = ["pluck", "basket", "helper", "line", "machine", "route"]
	_make_materials()
	_make_chicken_materials()
	_build_environment()
	_build_ground()
	_build_surroundings()
	_daytime_colors()
	_build_cellar()
	_build_feeding_pipe()
	_build_yard()
	_build_flock()
	_build_machine()
	_build_chute()
	_build_player()
	player.position = Vector3(-1.0, 0, 1.5)
	tool_rest_pos = Vector3(0.2, -0.42, -0.62)
	tool_rest_rot = Vector3(0.2, 0, 0)
	yaw = 0.0
	pitch = -0.18
	_build_hud()
	_build_chicken_hud()
	_refresh_ledger()
	for i in N_REAL:
		_spawn_chicken(true)
	if not shots_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if shots_mode:
		var shots := Node.new()
		shots.set_script(load("res://farm/dread/chicken_shots.gd"))
		add_child(shots)


# ───────────────────────── 外觀

# 白天看起來要像一座普通的農場：草地是綠的，遠處的樹是深綠的松樹
func _daytime_colors() -> void:
	var ramp: Gradient = m_ground.albedo_texture.color_ramp
	ramp.set_color(0, Color(0.2, 0.25, 0.1))
	ramp.set_color(1, Color(0.09, 0.12, 0.05))
	m_grass.albedo_color = Color(0.7, 0.9, 0.5)
	var pine := _mat(Color(0.1, 0.2, 0.08), 0.95, 0.2, Color(0.04, 0.09, 0.03), 2.0)
	for ch in get_children():
		if ch is MeshInstance3D and ch.mesh is CylinderMesh and ch.mesh.top_radius == 0.0:
			ch.material_override = pine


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
		var a := _mat(main, 0.8, 0.5, main.darkened(0.12), 3.0)
		var b := _mat(dark, 0.8, 0.5, dark.darkened(0.15), 3.0)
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
	var eye_white := _mat(Color(0.97, 0.97, 0.95), 0.3)
	for side in [-1.0, 1.0]:
		var e := Vector3(side * 0.05, 0.025, -0.06)
		_mi(_sphere(0.032, 12), eye_white, head, e)
		var look := Vector3(rng.randf_range(-0.008, 0.008), rng.randf_range(-0.006, 0.008), -0.027)
		_mi(_sphere(0.011, 8), _black(), head, e + look + Vector3(side * 0.006, 0, 0))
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
	var dirt := _mat(Color(0.17, 0.13, 0.1), 1.0, 0.08, Color(0.07, 0.05, 0.04), 0.4)
	var pm := PlaneMesh.new()
	pm.size = y.size
	_mi(pm, dirt, self, Vector3(y.get_center().x, 0.01, y.get_center().y))
	# 院子的圍籬，南邊留個口
	_fence_line(Vector3(y.position.x, 0, y.position.y), Vector3(y.end.x, 0, y.position.y))
	_fence_line(Vector3(y.position.x, 0, y.position.y), Vector3(y.position.x, 0, y.end.y))
	_fence_line(Vector3(y.end.x, 0, y.position.y), Vector3(y.end.x, 0, y.end.y))
	_fence_line(Vector3(y.position.x, 0, y.end.y), Vector3(-3.0, 0, y.end.y))
	_fence_line(Vector3(1.0, 0, y.end.y), Vector3(y.end.x, 0, y.end.y))
	# 大牧場的圍籬
	_fence_line(Vector3(PASTURE.position.x, 0, PASTURE.end.y), Vector3(PASTURE.end.x, 0, PASTURE.end.y))
	# 雞舍
	var coop := Node3D.new()
	coop.position = Vector3(-6.6, 0, -10.8)
	coop.rotation.y = 0.2
	add_child(coop)
	_mi(_box(Vector3(2.6, 1.5, 1.8)), m_wood_dark, coop, Vector3(0, 0.95, 0))
	var roof := PrismMesh.new()
	roof.size = Vector3(3.0, 0.8, 2.2)
	_mi(roof, m_wood, coop, Vector3(0, 2.1, 0))
	_mi(_box(Vector3(0.5, 0.5, 0.05)), _black(), coop, Vector3(0.5, 0.55, 0.91))
	for k in 4:
		_mi(_cyl(0.05, 0.05, 0.25, 6), m_wood, coop, Vector3(-1.2 + k * 0.8, 0.12, 0.7))
	# 院子的工作燈
	for lp in [Vector3(5.3, 0, -3.1), Vector3(-9.2, 0, -3.1), Vector3(5.5, 0, -9.6), Vector3(-2.0, 0, -13.3)]:
		_work_light(lp)
	# 飼料袋和水槽
	_mi(_box(Vector3(1.6, 0.25, 0.4)), m_metal, self, Vector3(-1.5, 0.13, -6.0))
	for k in 3:
		_mi(_box(Vector3(0.5, 0.7, 0.3)), m_burlap, self, Vector3(3.8 + k * 0.1, 0.35, -3.6 - k * 0.45), Vector3(0, k * 0.4, 0.08))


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
	st.append_from(_sphere(0.17, 10), 0, Transform3D(Basis.from_euler(Vector3(-0.1, 0, 0)).scaled(Vector3(1.0, 1.08, 1.05)), Vector3(0, 0.28, 0)))
	st.append_from(_cyl(0.075, 0.11, 0.16, 8), 0, Transform3D(Basis(), Vector3(0, 0.41, -0.05)))
	st.append_from(_sphere(0.085, 8), 0, Transform3D(Basis(), Vector3(0, 0.5, -0.06)))
	st.append_from(_sphere(0.05, 6), 0, Transform3D(Basis.from_euler(Vector3(-0.4, 0, 0)).scaled(Vector3(0.6, 1.4, 0.6)), Vector3(0, 0.42, 0.15)))
	st.append_from(_cyl(0.018, 0.018, 0.12, 4), 0, Transform3D(Basis(), Vector3(0.06, 0.07, 0)))
	st.append_from(_cyl(0.018, 0.018, 0.12, 4), 0, Transform3D(Basis(), Vector3(-0.06, 0.07, 0)))
	var mesh := st.commit()
	flock = MultiMesh.new()
	flock.transform_format = MultiMesh.TRANSFORM_3D
	flock.use_colors = true
	flock.mesh = mesh
	flock.instance_count = FLOCK_N
	# 一群一群聚在一起，中間留空地；圍籬邊擠得最多
	var centers: Array[Vector3] = []
	for k in 70:
		centers.append(Vector3(rng.randf_range(PASTURE.position.x, PASTURE.end.x), 0, rng.randf_range(PASTURE.position.y, PASTURE.end.y - 1.0)))
	for k in 14:
		centers.append(Vector3(rng.randf_range(PASTURE.position.x + 2, PASTURE.end.x - 2), 0, PASTURE.end.y - rng.randf_range(0.8, 2.5)))
	var pts: Array[Vector3] = []
	while pts.size() < FLOCK_N:
		var c := centers[rng.randi() % centers.size()]
		var p := c + Vector3(rng.randfn(0.0, 1.8), 0, rng.randfn(0.0, 1.4))
		if not PASTURE.grow(-0.3).has_point(Vector2(p.x, p.z)):
			continue
		if p.distance_to(Vector3(-15, 0, -19)) < 6.0:
			continue
		pts.append(p)
	# 先畫遠的；數量減少時，靠圍籬的先空出來
	pts.sort_custom(func(a, b): return a.z < b.z)
	for i in FLOCK_N:
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.88, 1.12))
		flock.set_instance_transform(i, Transform3D(b, pts[i]))
		var main: Color = PALETTES[_pick_palette()][0]
		flock.set_instance_color(i, main.darkened(rng.randf_range(0.0, 0.25)))
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_back;
varying vec3 col;
void vertex() {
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
	var fm := ShaderMaterial.new()
	fm.shader = sh
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = flock
	mmi.material_override = fm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	flock_total = FLOCK_N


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
	for k in 8:
		var c := _make_chicken(true)
		c.scale = Vector3.ONE * 0.8
		add_child(c)
		c.visible = false
		belt_items.append(c)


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

func _spawn_chicken(anywhere: bool) -> void:
	var ch := Chicken.new()
	ch.node = _make_chicken()
	ch.head = ch.node.get_node("Waddle/Head")
	ch.waddle = ch.node.get_node("Waddle")
	add_child(ch.node)
	if anywhere:
		ch.node.position = _yard_point()
	else:
		# 從北邊的圍籬走進來
		ch.node.position = Vector3(rng.randf_range(YARD.position.x + 0.5, YARD.end.x - 0.5), 0, YARD.position.y + 0.3)
	ch.target = _yard_point()
	ch.speed = rng.randf_range(0.4, 0.8)
	ch.peck = rng.randf() * 3.0
	ch.node.rotation.y = rng.randf() * TAU
	chickens.append(ch)


func _yard_point() -> Vector3:
	return Vector3(rng.randf_range(YARD.position.x + 0.5, YARD.end.x - 0.5), 0, rng.randf_range(YARD.position.y + 0.5, YARD.end.y - 0.5))


func _update_chickens(delta: float) -> void:
	for ch in chickens:
		var n := ch.node
		var to := ch.target - n.position
		var away := n.position - player.position
		away.y = 0
		if not calm and away.length() < 1.6 and player.position.y > -0.5:
			to = away.normalized() * 2.0
			ch.peck = 0.0
		if to.length() < 0.2:
			ch.target = _yard_point()
			ch.peck = rng.randf_range(1.0, 3.5)
		if ch.peck > 0.0:
			ch.waddle.rotation.z = move_toward(ch.waddle.rotation.z, 0.0, delta)
			ch.peck -= delta
			ch.head.rotation.x = -0.6 * maxf(0.0, sin(ch.peck * 9.0))
			continue
		ch.head.rotation.x = 0.0
		var v := to.normalized() * ch.speed * (2.2 if to.length() > 1.9 else 1.0)
		n.position += v * delta
		n.position.x = clampf(n.position.x, YARD.position.x + 0.3, YARD.end.x - 0.3)
		n.position.z = clampf(n.position.z, YARD.position.y + 0.3, YARD.end.y - 0.3)
		n.rotation.y = lerp_angle(n.rotation.y, atan2(-v.x, -v.z), delta * 6.0)
		var tt := Time.get_ticks_msec() / 1000.0 * 11.0 + n.position.x * 3.0
		n.position.y = absf(sin(tt)) * 0.03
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


func _refill_real() -> void:
	var flock_left := remaining - chickens.size()
	while chickens.size() < N_REAL and flock_left > 0:
		_spawn_chicken(false)
		flock_left -= 1
	# 雞群的點跟著數字少
	var f := clampf(float(remaining - chickens.size()) / float(TOTAL - N_REAL), 0.0, 1.0)
	flock.visible_instance_count = int(ceil(f * flock_total))


func grab() -> bool:
	if held != null or basket >= basket_size() or remaining <= 0:
		return false
	var ch := _aimed_chicken()
	if ch == null:
		return false
	_remove_real(ch)
	remaining -= 1
	held = _make_chicken()
	held.scale = Vector3.ONE * 0.55
	held.position = Vector3(-0.02, -0.06, -0.02)
	held.rotation = Vector3(0.15, PI * 0.62, 0.25)
	tool_holder.add_child(held)
	pluck_progress = 0
	swing_t = 1.0
	_refill_real()
	_check_events()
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

func auto_rate() -> float:
	if stare_t > 0.0:
		return 0.0
	return helpers * HELPER_RATE * helper_mult + LINE_RATES[line_lv] * line_mult


func _run_automation(delta: float) -> void:
	var rate := auto_rate()
	auto_acc += rate * delta
	var k := mini(int(auto_acc), remaining)
	if k > 0:
		auto_acc -= k
		remaining -= k
		# 外面雞群不夠了，就從院子裡抓
		while remaining < chickens.size():
			_remove_real(chickens[0])
		if to_chute:
			_feed(k)
		else:
			sold += k
			earn(k * price())
		_refill_real()
		_check_events()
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
	# 輸送帶
	var belt: Node3D = get_node("Belt")
	belt.visible = line_lv > 0
	var speed := 0.0 if stare_t > 0.0 else 0.3 + line_lv * 0.25
	for i in belt_items.size():
		var c := belt_items[i]
		c.visible = line_lv > 0 and remaining > 0
		var f := fmod(now * speed / BELT_START.distance_to(BELT_END) + float(i) / belt_items.size(), 1.0)
		c.position = BELT_START.lerp(BELT_END, f) + Vector3(0, 0.66, 0)
		c.look_at(c.position + (BELT_END - BELT_START), Vector3.UP)


func _check_events() -> void:
	while event_i < EVENTS.size() and remaining <= EVENTS[event_i][0]:
		var e: Array = EVENTS[event_i]
		event_i += 1
		match e[1]:
			"vanish":
				remaining = maxi(0, remaining - 337)
			"grow":
				remaining += 600
			"stare":
				stare_t = 6.0
		show_text(e[2])
		_refill_real()
	if remaining <= 0 and not finished:
		_finish()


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
	return -1.0


func buy(id: String, free := false) -> bool:
	var c := cost(id)
	if c < 0 or (not free and money < c):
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
	_refresh_ledger()
	return true


func _refresh_ledger() -> void:
	var info := {
		"pluck": ["手勁 Lv.%d" % pluck_lv, "拔一隻要點 %d 下" % PLUCK_CLICKS[pluck_lv]],
		"basket": ["背簍 %d 隻" % basket_size(), "一次帶更多去送"],
		"helper": ["幫手 ×%d" % helpers, "每人每秒處理 %.1f 隻。沒有人看過他們的臉。" % (HELPER_RATE * helper_mult)],
		"line": ["產線 Lv.%d" % line_lv, "每秒 %s 隻" % fmt(LINE_RATES[mini(line_lv + 1, 5)] * line_mult) if line_lv < 5 else "已經是最快了"],
		"machine": ["加工機 Lv.%d" % machine_lv, "每隻 $%.2f（丟通道只有三成）" % price()],
		"route": ["幫手和產線送去：" + ("通道" if to_chute else "加工機"), "按一下切換"],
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
	if basket > 0 and _near(MACHINE_POS, 3.0):
		return "[E] 送進加工機（%d 隻，+$%s）" % [basket, fmt(basket * price())]
	if basket > 0 and _near(CHUTE_POS, 2.4):
		return "[E] 丟進通道（%d 隻）" % basket
	if finished and depth >= MAX_DEPTH and _near_cellar():
		return "往下走"
	if held != null:
		return "[左鍵] 拔毛  %d / %d" % [pluck_progress, PLUCK_CLICKS[pluck_lv]]
	if remaining > 0 and basket >= basket_size():
		return "背簍滿了，拿去加工機或通道"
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
	count_caption.text = "隻雞" if remaining > 0 else "隻雞　　通道還在叫"
	basket_label.text = ("背簍  %d / %d" % [basket, basket_size()]) if (basket > 0 or held != null) else ""
	depth_label.text = ("通道  已餵 %s" % _commas(fed)) if fed > 0 else ""
	var r := auto_rate()
	if r > 0:
		rate_label.text += ("　" if rate_label.text != "" else "") + "每秒處理 %s 隻" % fmt(r)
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
	sm.sky_top_color = Color(0.02, 0.025, 0.04).lerp(Color(0.3, 0.48, 0.78), d)
	sm.sky_horizon_color = Color(0.11, 0.12, 0.13).lerp(Color(0.72, 0.77, 0.82), d)
	sm.ground_horizon_color = Color(0.05, 0.055, 0.06).lerp(Color(0.5, 0.52, 0.5), d)
	sm.ground_bottom_color = Color(0.01, 0.01, 0.01).lerp(Color(0.2, 0.2, 0.18), d)
	env.ambient_light_color = Color(0.2, 0.23, 0.3).lerp(Color(0.55, 0.6, 0.68), d)
	env.tonemap_exposure = lerpf(1.5, 1.0, d)
	env.fog_light_color = env.fog_light_color.lerp(Color(0.62, 0.68, 0.75), d)
	env.fog_density = lerpf(0.03, 0.006, d)
	env.volumetric_fog_density = lerpf(env.volumetric_fog_density, 0.0, d)
	env.volumetric_fog_enabled = d < 0.98
	env.adjustment_saturation = lerpf(0.72, 1.0, d)
	env.glow_intensity = lerpf(0.9, 0.3, d)
	moon.light_color = moon.light_color.lerp(Color(1.0, 0.94, 0.82), d)
	moon.light_energy = lerpf(0.55, 2.4, d)
	moon.rotation_degrees = Vector3(lerpf(-38, -50, d), -35, 0)
	post_mat.set_shader_parameter("vignette", lerpf(0.9 + tension * 0.8, 0.35, d))
	post_mat.set_shader_parameter("grain", lerpf(0.06 + tension * 0.03, 0.012, d))
	post_mat.set_shader_parameter("shadow_tint", Color(0.85, 0.95, 1.0).lerp(Color.WHITE, d))
	post_mat.set_shader_parameter("high_tint", Color(1.05, 1.0, 0.9).lerp(Color.WHITE, d))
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
