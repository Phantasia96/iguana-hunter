# 《外婆的配方》新方向原型：第一人稱、偏暗、增量收成。
# 一個核心動作（拔起田裡的東西）→ 工具 → 稻草人自動化 → 肥料（價值↑ 變異↑）→ 地窖越挖越深。
# 全部用程式生成，不依賴其他工作線；農場系統（存檔、腐化、戰鬥）之後再接回來。
extends Node3D

const FIELD_W := 12
const FIELD_H := 8
const SPACING := 0.9
const FIELD_ORIGIN := Vector3(-4.95, 0.0, -3.15)
const REACH := 4.2
const CELLAR_POS := Vector3(8.6, 0.0, 1.2)
const MAX_DEPTH := 5
const MAX_GROW := 8
const STEPS := 14
const HOLE_NEAR := 0.9   # 洞口在地窖本地 z 的範圍：-0.9 到 2.1
const HOLE_FAR := 2.1
const SCARECROW_SLOTS := [
	Vector3(-6.1, 0, -1.0), Vector3(6.1, 0, -2.6), Vector3(-1.4, 0, -4.4),
	Vector3(2.8, 0, 4.4), Vector3(-6.1, 0, 3.4), Vector3(6.1, 0, 2.2),
]

const NOTES := {
	"start": "外婆的筆記：田裡的東西晚上長得比較快。不要在天黑後數它們。",
	"mutant": "外婆的筆記：如果有一顆在動，先拔那一顆。",
	"scarecrow": "外婆的筆記：稻草人不是我做的。",
	"depth1": "地窖的門是從裡面鎖上的。",
	"depth2": "它們不是被拔起來的，是被交下去的。",
	"depth3": "她說，只要每天餵飽它，它就不會上來。",
	"depth4": "樓梯比房子還長。",
	"depth5": "歡迎回家。",
}

class Crop:
	var root: Node3D
	var bulb: MeshInstance3D
	var leaves: Node3D
	var pos: Vector3
	var grow := 1.0
	var mutated := false
	var busy := false
	var phase := 0.0

# 遊戲數值
var money := 0.0
var lifetime := 0.0
var tool_lv := 0          # 0 手、1 鐮刀、2 長柄鐮、3 收割鉤
var fert_lv := 0          # 外婆的肥料：價值↑、變異↑
var grow_lv := 0          # 生長速度
var scarecrows := 0
var depth := 0
var tension := 0.0        # 0–1，畫面越來越不對勁
var earn_log: Array = []  # [時間, 金額]，算每秒收入
var seen_notes := {}

var crops: Array[Crop] = []
var scarecrow_nodes: Array[Node3D] = []
var scarecrow_timers: Array[float] = []

# 節點
var player: CharacterBody3D
var can_jump := false
const JUMP_V := 4.8          # 大約跳 1.15 公尺高：過得了傳輸帶和矮圍欄，過不了 2 公尺的牆
var cam: Camera3D
var yaw := 0.0
var pitch := 0.0
var viewmodel: Node3D
var tool_holder: Node3D
var lantern_light: OmniLight3D
var swing_t := 0.0
var tool_rest_pos := Vector3(0.3, -0.34, -0.5)
var tool_rest_rot := Vector3.ZERO
var swing_cd := 0.0
var env: Environment
var moon: DirectionalLight3D
var post_mat: ShaderMaterial
var house_light: OmniLight3D
var house_window: MeshInstance3D
var cellar_glow: OmniLight3D
var cellar_doors: Array[Node3D] = []
var cellar_pit: Node3D
var cellar_cover: MeshInstance3D
var cellar_node: Node3D
var hole_lid: StaticBody3D
var ending := false
var fade: ColorRect
var end_label: Label
var cellar_heart: Node3D
var mother_eyes: Array[Node3D] = []
var mother_head: Node3D
var cellar_chains: Node3D
var aim_ring: MeshInstance3D

# 材質
var m_bulb: StandardMaterial3D
var m_bulb_mut: StandardMaterial3D
var m_leaf: StandardMaterial3D
var m_wood: StandardMaterial3D
var m_wood_dark: StandardMaterial3D
var m_burlap: StandardMaterial3D
var m_soil: StandardMaterial3D
var m_stone: StandardMaterial3D
var m_metal: StandardMaterial3D
var m_eye: StandardMaterial3D
var m_flesh: StandardMaterial3D
var m_ground: StandardMaterial3D
var m_grass: StandardMaterial3D

# 介面
var hud: CanvasLayer
var money_label: Label
var rate_label: Label
var depth_label: Label
var prompt_label: Label
var note_label: Label
var ledger: Control
var ledger_rows := {}
var ledger_ids: Array = ["tool", "scarecrow", "fert", "grow", "dig"]
var ending_text := "外婆：「歡迎回家。」\n\n\n試玩版到這裡結束"
var note_tween: Tween
var crosshair: ColorRect
var help_label: Label

var shots_mode := false
var has_field := true   # 雞的版本沒有田
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.seed = 7
	shots_mode = "--shots" in OS.get_cmdline_user_args()
	_make_materials()
	_build_environment()
	_build_ground()
	_build_field()
	_build_field_fence()
	_build_surroundings()
	_build_cellar()
	_build_player()
	_build_hud()
	_refresh_ledger()
	if not shots_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	show_note("start")
	if shots_mode:
		var shots := Node.new()
		shots.set_script(load("res://farm/dread/dread_shots.gd"))
		add_child(shots)


# ───────────────────────── 材質

func _noise_tex(freq: float, c0: Color, c1: Color, as_normal := false, seed_v := 1) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.seed = seed_v
	n.frequency = freq
	n.fractal_octaves = 5
	var t := NoiseTexture2D.new()
	t.width = 512
	t.height = 512
	t.seamless = true
	t.noise = n
	if as_normal:
		t.as_normal_map = true
		t.bump_strength = 6.0
	else:
		var g := Gradient.new()
		g.set_color(0, c0)
		g.set_color(1, c1)
		t.color_ramp = g
	return t


func _mat(albedo: Color, rough := 0.9, noise_freq := 0.0, c1 := Color.BLACK, uv := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	if noise_freq > 0.0:
		m.albedo_color = Color.WHITE
		m.albedo_texture = _noise_tex(noise_freq, albedo, c1, false, rng.randi())
		m.normal_enabled = true
		m.normal_texture = _noise_tex(noise_freq * 2.0, Color.BLACK, Color.WHITE, true, rng.randi())
		m.uv1_scale = Vector3(uv, uv, uv)
		m.uv1_triplanar = true
	return m


func _make_materials() -> void:
	m_bulb = _mat(Color(0.62, 0.56, 0.47), 0.55, 0.08, Color(0.42, 0.33, 0.28), 2.0)
	m_bulb.rim_enabled = true
	m_bulb.rim = 0.4
	m_bulb.subsurf_scatter_enabled = true
	m_bulb.subsurf_scatter_strength = 0.4
	m_bulb_mut = _mat(Color(0.42, 0.2, 0.18), 0.35, 0.12, Color(0.16, 0.04, 0.05), 2.0)
	m_bulb_mut.emission_enabled = true
	m_bulb_mut.emission = Color(0.7, 0.04, 0.02)
	m_bulb_mut.emission_energy_multiplier = 0.6
	m_bulb_mut.emission_texture = _noise_tex(0.18, Color.BLACK, Color.WHITE, false, 99)
	m_leaf = _mat(Color(0.2, 0.23, 0.13), 0.8)
	m_leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
	m_wood = _mat(Color(0.25, 0.19, 0.14), 0.95, 0.04, Color(0.11, 0.08, 0.06), 1.5)
	m_wood_dark = _mat(Color(0.12, 0.09, 0.07), 0.95, 0.05, Color(0.05, 0.04, 0.03), 1.5)
	m_burlap = _mat(Color(0.36, 0.3, 0.2), 1.0, 0.3, Color(0.17, 0.13, 0.09), 3.0)
	m_soil = _mat(Color(0.2, 0.15, 0.11), 0.85, 0.06, Color(0.08, 0.06, 0.045), 0.6)
	m_stone = _mat(Color(0.3, 0.3, 0.29), 0.95, 0.07, Color(0.1, 0.1, 0.1), 1.0)
	m_metal = _mat(Color(0.32, 0.3, 0.28), 0.45)
	m_metal.metallic = 0.8
	m_eye = StandardMaterial3D.new()
	m_eye.albedo_color = Color(0, 0, 0)
	m_eye.emission_enabled = true
	m_eye.emission = Color(1.0, 0.55, 0.2)
	m_eye.emission_energy_multiplier = 2.5
	m_flesh = _mat(Color(0.22, 0.04, 0.045), 0.25, 0.1, Color(0.05, 0.0, 0.01), 3.0)
	m_flesh.emission_enabled = true
	m_flesh.emission = Color(1.0, 0.1, 0.05)
	m_flesh.emission_energy_multiplier = 0.6
	m_flesh.emission_texture = _noise_tex(0.2, Color.BLACK, Color.WHITE, false, 5)


# ───────────────────────── 場景

func _mi(mesh: Mesh, mat: Material, parent: Node, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


func _collider(size: Vector3, pos: Vector3, parent: Node3D, rot := Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation = rot
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	parent.add_child(body)
	return body


# 看得到、也撞得到的石塊
func _solid(size: Vector3, pos: Vector3, parent: Node3D, mat: Material) -> MeshInstance3D:
	_collider(size, pos, parent)
	return _mi(_box(size), mat, parent, pos)


func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _cyl(r_top: float, r_bot: float, h: float, seg := 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


func _sphere(r: float, seg := 16) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = seg / 2
	return s


func _build_environment() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.02, 0.025, 0.04)
	sm.sky_horizon_color = Color(0.11, 0.12, 0.13)
	sm.ground_bottom_color = Color(0.01, 0.01, 0.01)
	sm.ground_horizon_color = Color(0.05, 0.055, 0.06)
	sm.sun_angle_max = 1.0
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.2, 0.23, 0.3)
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.5
	env.ssao_enabled = true
	env.ssao_intensity = 2.5
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.05
	env.fog_enabled = true
	env.fog_light_color = Color(0.1, 0.11, 0.12)
	env.fog_density = 0.03
	env.fog_sky_affect = 0.85
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.03
	env.volumetric_fog_albedo = Color(0.55, 0.6, 0.62)
	env.volumetric_fog_length = 40.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.72
	env.adjustment_contrast = 1.08
	we.environment = env
	add_child(we)

	moon = DirectionalLight3D.new()
	moon.light_color = Color(0.55, 0.65, 0.85)
	moon.light_energy = 0.55
	moon.shadow_enabled = true
	moon.rotation_degrees = Vector3(-38, -35, 0)
	moon.light_volumetric_fog_energy = 0.6
	add_child(moon)


func _build_ground() -> void:
	# 地面留一個洞給地窖（x 7.7–9.5、z 0.15–2.25）
	var g := _mat(Color(0.09, 0.1, 0.06), 1.0, 0.05, Color(0.035, 0.035, 0.025), 0.15)
	m_ground = g
	# 地窖的洞（地窖節點轉了 -90°：它的 z 往世界的 -x）
	var hole := Rect2(CELLAR_POS.x - HOLE_FAR, CELLAR_POS.z - 1.05, HOLE_FAR + HOLE_NEAR, 2.1)
	var big := Rect2(-80, -80, 160, 160)
	var parts := [
		Rect2(big.position.x, big.position.y, big.size.x, hole.position.y - big.position.y),
		Rect2(big.position.x, hole.end.y, big.size.x, big.end.y - hole.end.y),
		Rect2(big.position.x, hole.position.y, hole.position.x - big.position.x, hole.size.y),
		Rect2(hole.end.x, hole.position.y, big.end.x - hole.end.x, hole.size.y),
	]
	for r: Rect2 in parts:
		var pm := PlaneMesh.new()
		pm.size = r.size
		_mi(pm, g, self, Vector3(r.get_center().x, 0, r.get_center().y))
		_collider(Vector3(r.size.x, 0.15, r.size.y), Vector3(r.get_center().x, -0.075, r.get_center().y), self)
	# 地窖門打開前，洞口是封住的
	hole_lid = _collider(Vector3(hole.size.x, 0.2, hole.size.y), Vector3(hole.get_center().x, -0.1, hole.get_center().y), self)
	# 田：一塊比較濕、比較黑的泥地，加上一條條田埂
	var center := FIELD_ORIGIN + Vector3((FIELD_W - 1) * SPACING * 0.5, 0.015, (FIELD_H - 1) * SPACING * 0.5)
	if has_field:
		_build_field_soil(center)
	_build_grass(center)


func _build_field_soil(center: Vector3) -> void:
	var fp := PlaneMesh.new()
	fp.size = Vector2(FIELD_W * SPACING + 1.2, FIELD_H * SPACING + 1.2)
	_mi(fp, m_soil, self, center)
	for z in FIELD_H:
		var ridge := _mi(_cyl(0.22, 0.22, FIELD_W * SPACING + 0.4, 8), m_soil, self,
			FIELD_ORIGIN + Vector3((FIELD_W - 1) * SPACING * 0.5, 0.0, z * SPACING),
			Vector3(0, 0, PI * 0.5), Vector3(1, 1, 0.55))
		ridge.scale = Vector3(0.5, 1, 1)


func _build_grass(center: Vector3) -> void:
	# 草：一叢叢深色的草葉
	var blade := _blade_mesh()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = blade
	var n := 14000
	mm.instance_count = n
	var placed := 0
	for i in n:
		var a := rng.randf() * TAU
		var r := 1.0 + sqrt(rng.randf()) * 34.0
		var pos := Vector3(cos(a) * r, 0, sin(a) * r)
		if has_field and absf(pos.x - center.x) < 6.3 and absf(pos.z - center.z) < 4.4:
			pos.x += signf(pos.x - center.x + 0.01) * 7.0
		if pos.x > CELLAR_POS.x - HOLE_FAR - 0.8 and pos.x < CELLAR_POS.x + HOLE_NEAR + 0.8 and absf(pos.z - CELLAR_POS.z) < 1.9:
			continue
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.3, 0.75))
		b = b.rotated(Vector3(1, 0, 0), rng.randf_range(-0.25, 0.25))
		mm.set_instance_transform(placed, Transform3D(b, pos))
		var k := rng.randf()
		mm.set_instance_color(placed, Color(0.07, 0.08, 0.05).lerp(Color(0.15, 0.14, 0.09), k))
		placed += 1
	mm.visible_instance_count = placed
	var gm := StandardMaterial3D.new()
	m_grass = gm
	gm.vertex_color_use_as_albedo = true
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	gm.roughness = 1.0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = gm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _blade_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var a := k * TAU / 3.0
		var d := Vector3(cos(a), 0, sin(a)) * 0.05
		var tip := Vector3(cos(a) * 0.12, 0.55, sin(a) * 0.12)
		st.set_normal(Vector3.UP)
		st.add_vertex(-d)
		st.add_vertex(d)
		st.add_vertex(tip)
	st.generate_normals()
	return st.commit()


func _build_field() -> void:
	var bulb_mesh := _sphere(0.16, 14)
	var leaf_mesh := _box(Vector3(0.09, 0.5, 0.012))
	for x in FIELD_W:
		for z in FIELD_H:
			var c := Crop.new()
			c.pos = FIELD_ORIGIN + Vector3(x * SPACING + rng.randf_range(-0.08, 0.08), 0.0, z * SPACING + rng.randf_range(-0.06, 0.06))
			c.root = Node3D.new()
			c.root.position = c.pos
			c.root.rotation.y = rng.randf() * TAU
			add_child(c.root)
			c.bulb = _mi(bulb_mesh, m_bulb, c.root, Vector3(0, 0.06, 0), Vector3.ZERO, Vector3(1.0, 1.25, 1.0))
			c.leaves = Node3D.new()
			c.root.add_child(c.leaves)
			for l in 6:
				var pivot := Node3D.new()
				pivot.position = Vector3(0, 0.2, 0)
				pivot.rotation = Vector3(0, l * TAU / 6.0 + rng.randf_range(-0.3, 0.3), 0)
				c.leaves.add_child(pivot)
				var lf := _mi(leaf_mesh, m_leaf, pivot, Vector3.ZERO, Vector3(rng.randf_range(0.35, 0.9), 0, 0))
				lf.position = lf.basis.y * 0.25
			c.grow = rng.randf_range(0.6, 1.0)
			c.phase = rng.randf() * TAU
			crops.append(c)
			_apply_crop_visual(c)
	aim_ring = MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.95
	tor.outer_radius = 1.0
	aim_ring.mesh = tor
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color(0.9, 0.85, 0.7, 0.25)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.render_priority = 110
	aim_ring.material_override = rm
	aim_ring.visible = false
	add_child(aim_ring)


func _apply_crop_visual(c: Crop) -> void:
	var g := clampf(c.grow, 0.0, 1.0)
	c.root.scale = Vector3.ONE * lerpf(0.25, 1.0, g)
	c.bulb.position.y = lerpf(-0.12, 0.04, g)
	c.bulb.material_override = m_bulb_mut if c.mutated else m_bulb


func _build_field_fence() -> void:
	# 圍籬：歪掉的木樁，幾段斷掉的橫木
	var post := _cyl(0.06, 0.07, 1.2, 6)
	var rail := _box(Vector3(0.06, 0.08, 2.0))
	var minx := FIELD_ORIGIN.x - 1.2
	var maxx := FIELD_ORIGIN.x + (FIELD_W - 1) * SPACING + 1.2
	var minz := FIELD_ORIGIN.z - 1.2
	var maxz := FIELD_ORIGIN.z + (FIELD_H - 1) * SPACING + 1.2
	var pts: Array[Vector3] = []
	var x := minx
	while x <= maxx + 0.01:
		pts.append(Vector3(x, 0, minz))
		if x < -1.0 or x > 1.5:
			pts.append(Vector3(x, 0, maxz))
		x += 2.0
	var z := minz + 2.0
	while z < maxz:
		pts.append(Vector3(minx, 0, z))
		pts.append(Vector3(maxx, 0, z))
		z += 2.0
	for p in pts:
		_mi(post, m_wood, self, p + Vector3(0, 0.55, 0), Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12)))
	for i in range(0, pts.size(), 1):
		if rng.randf() < 0.3:
			continue
		var p: Vector3 = pts[i]
		var along_x := absf(p.z - minz) < 0.01 or absf(p.z - maxz) < 0.01
		var r := _mi(rail, m_wood, self, p + (Vector3(1, 0.75, 0) if along_x else Vector3(0, 0.75, 1)))
		r.rotation = Vector3(rng.randf_range(-0.15, 0.15), (PI * 0.5 if along_x else 0.0), rng.randf_range(-0.2, 0.2))



func _build_surroundings() -> void:
	# 遠處的樹林：在霧裡只剩輪廓
	for i in 90:
		var a := rng.randf() * TAU
		var r := rng.randf_range(24, 46)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		var h := rng.randf_range(7, 14)
		if rng.randf() < 0.65:
			_mi(_cyl(0.0, rng.randf_range(1.6, 2.6), h, 7), m_wood_dark, self, p + Vector3(0, h * 0.5, 0))
		else:
			_dead_tree(p, h * 0.7)
	_dead_tree(Vector3(-9.5, 0, 5.5), 6.5)
	_dead_tree(Vector3(11.5, 0, -6.0), 7.5)

	# 外婆家：遠遠的一扇亮著的窗
	var house := Node3D.new()
	house.position = Vector3(-15, 0, -19)
	house.rotation.y = 0.5
	add_child(house)
	_mi(_box(Vector3(7, 4, 5.5)), m_wood_dark, house, Vector3(0, 2, 0))
	var roof := PrismMesh.new()
	roof.size = Vector3(7.8, 2.6, 6.2)
	_mi(roof, m_wood_dark, house, Vector3(0, 5.3, 0))
	_mi(_box(Vector3(0.6, 1.4, 0.6)), m_stone, house, Vector3(2.2, 6.2, 0.8))
	house_window = _mi(_box(Vector3(1.0, 1.1, 0.05)), null, house, Vector3(-1.6, 2.4, 2.77))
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
	_mi(_box(Vector3(1.2, 2.2, 0.08)), m_wood, house, Vector3(1.2, 1.1, 2.78))


func _dead_tree(p: Vector3, h: float) -> void:
	var t := Node3D.new()
	t.position = p
	t.rotation.y = rng.randf() * TAU
	add_child(t)
	_mi(_cyl(0.12, 0.3, h, 7), m_wood_dark, t, Vector3(0, h * 0.5, 0))
	for i in 5:
		var b := Node3D.new()
		b.position = Vector3(0, h * rng.randf_range(0.45, 0.9), 0)
		b.rotation = Vector3(rng.randf_range(0.6, 1.2), rng.randf() * TAU, 0)
		t.add_child(b)
		var L := rng.randf_range(1.2, 2.6)
		_mi(_cyl(0.02, 0.08, L, 5), m_wood_dark, b, Vector3(0, L * 0.5, 0))


func _make_scarecrow(p: Vector3) -> Node3D:
	var s := Node3D.new()
	s.position = p
	add_child(s)
	_mi(_cyl(0.06, 0.07, 2.4, 6), m_wood, s, Vector3(0, 1.2, 0))
	_mi(_cyl(0.05, 0.05, 1.7, 6), m_wood, s, Vector3(0, 1.7, 0), Vector3(0, 0, PI * 0.5))
	_mi(_box(Vector3(0.62, 0.8, 0.3)), m_burlap, s, Vector3(0, 1.45, 0), Vector3(0, 0, 0.05))
	for side in [-1.0, 1.0]:
		_mi(_cyl(0.09, 0.13, 0.6, 6), m_burlap, s, Vector3(side * 0.55, 1.68, 0), Vector3(0, 0, side * (PI * 0.5 - 0.25)))
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 2.15, 0)
	s.add_child(head)
	_mi(_sphere(0.24, 12), m_burlap, head, Vector3.ZERO, Vector3(0.15, 0, 0.12), Vector3(1, 1.15, 0.95))
	_mi(_cyl(0.18, 0.2, 0.25, 10), m_wood_dark, head, Vector3(0.02, 0.27, 0), Vector3(0, 0, 0.18))
	_mi(_cyl(0.42, 0.42, 0.03, 14), m_wood_dark, head, Vector3(0.0, 0.16, 0), Vector3(0, 0, 0.18))
	for side in [-1.0, 1.0]:
		_mi(_sphere(0.028, 8), m_eye, head, Vector3(side * 0.08, 0.03, -0.22))
	# 縫起來的嘴
	_mi(_box(Vector3(0.16, 0.012, 0.01)), m_wood_dark, head, Vector3(0, -0.09, -0.225))
	var eye_light := OmniLight3D.new()
	eye_light.light_color = Color(1.0, 0.5, 0.2)
	eye_light.light_energy = 0.8
	eye_light.omni_range = 1.4
	eye_light.position = Vector3(0, 0.03, -0.4)
	head.add_child(eye_light)
	return s


func _build_cellar() -> void:
	var c := Node3D.new()
	c.position = CELLAR_POS
	c.rotation.y = -PI * 0.5
	add_child(c)
	# 石框、斜斜貼著地面的兩扇木門
	var mid := (HOLE_FAR - HOLE_NEAR) * 0.5
	var span := HOLE_FAR + HOLE_NEAR
	_mi(_box(Vector3(2.4, 0.35, 0.3)), m_stone, c, Vector3(0, 0.12, -HOLE_NEAR - 0.1))
	_mi(_box(Vector3(2.4, 0.35, 0.3)), m_stone, c, Vector3(0, 0.12, HOLE_FAR + 0.1))
	_mi(_box(Vector3(0.3, 0.35, span + 0.5)), m_stone, c, Vector3(-1.2, 0.12, mid))
	_mi(_box(Vector3(0.3, 0.35, span + 0.5)), m_stone, c, Vector3(1.2, 0.12, mid))
	for side in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.position = Vector3(side * 1.05, 0.32, mid)
		c.add_child(hinge)
		var leaf := Node3D.new()
		hinge.add_child(leaf)
		for k in 4:
			_mi(_box(Vector3(0.24, 0.06, span - 0.1)), m_wood, leaf, Vector3(-side * (0.14 + k * 0.26), 0, 0),
				Vector3(0, 0, rng.randf_range(-0.03, 0.03)))
		for bz in [-1.0, 0.0, 1.0]:
			_mi(_box(Vector3(1.0, 0.07, 0.12)), m_wood_dark, leaf, Vector3(-side * 0.53, 0.05, bz))
		cellar_doors.append(hinge)
	# 鎖鏈
	cellar_chains = Node3D.new()
	c.add_child(cellar_chains)
	var link := TorusMesh.new()
	link.inner_radius = 0.035
	link.outer_radius = 0.06
	for k in 9:
		_mi(link, m_metal, cellar_chains, Vector3(-0.5 + k * 0.12, 0.42, mid + 0.15 * sin(k)),
			Vector3(PI * 0.5 * (k % 2), 0, 0))
	_mi(_box(Vector3(0.18, 0.22, 0.08)), m_metal, cellar_chains, Vector3(0.1, 0.36, mid))
	# 下面：樓梯、會跳動的東西
	var black := StandardMaterial3D.new()
	black.albedo_color = Color.BLACK
	cellar_cover = _mi(_box(Vector3(2.1, 0.02, span)), black, c, Vector3(0, 0.02, mid))
	cellar_pit = Node3D.new()
	c.add_child(cellar_pit)
	cellar_node = c
	# 樓梯：14 階往田的底下走
	for k in STEPS:
		_mi(_box(Vector3(1.6, 0.18, 0.5)), m_stone, cellar_pit, Vector3(0, -0.2 - k * 0.3, -0.6 + k * 0.32))
	# 走路用的斜坡（看不到）
	var top := Vector3(0, -0.11, -0.6)
	var bottom := Vector3(0, -0.2 - (STEPS - 1) * 0.3 + 0.09, -0.6 + (STEPS - 1) * 0.32)
	var along := bottom - top
	var ang := atan2(-along.y, along.z)
	_collider(Vector3(1.6, 0.1, along.length() + 0.5), (top + bottom) * 0.5 + Vector3(0, -0.05, 0), cellar_pit, Vector3(ang, 0, 0))
	# 樓梯間：兩邊牆、後牆、天花板
	for side in [-1.0, 1.0]:
		_solid(Vector3(0.2, 4.3, 4.8), Vector3(side * 0.95, -2.15, 1.4), cellar_pit, m_stone)
	_solid(Vector3(2.1, 4.3, 0.2), Vector3(0, -2.15, -1.0), cellar_pit, m_stone)
	_mi(_box(Vector3(2.1, 0.15, 3.8 - HOLE_FAR)), m_stone, cellar_pit, Vector3(0, -0.09, (3.8 + HOLE_FAR) * 0.5))
	# 底下的房間：就在田的正下方
	_solid(Vector3(5.2, 0.2, 6.6), Vector3(0, -4.2, 6.8), cellar_pit, m_stone)
	_mi(_box(Vector3(5.2, 0.2, 6.6)), m_stone, cellar_pit, Vector3(0, -1.1, 6.8))
	for side in [-1.0, 1.0]:
		_solid(Vector3(0.2, 3.2, 6.6), Vector3(side * 2.5, -2.6, 6.8), cellar_pit, m_stone)
		_solid(Vector3(1.55, 3.2, 0.2), Vector3(side * 1.72, -2.6, 3.7), cellar_pit, m_stone)
	_mi(_box(Vector3(2.1, 1.2, 0.2)), m_stone, cellar_pit, Vector3(0, -0.6, 3.7))
	_solid(Vector3(5.2, 3.2, 0.2), Vector3(0, -2.6, 10.0), cellar_pit, m_stone)
	# 母體：外婆的上半身長在一大團肉上，房間的另一頭
	cellar_heart = _build_mother(cellar_pit, Vector3(0, -4.1, 8.6))
	_collider(Vector3(3.2, 2.2, 2.4), Vector3(0, -3.0, 8.6), cellar_pit)
	for k in 14:
		var a := rng.randf() * TAU
		var L := rng.randf_range(2.0, 3.5)
		var root := _mi(_cyl(0.02, 0.08, L, 6), m_flesh, cellar_pit,
			Vector3(cos(a) * 1.6, -3.1 + absf(sin(a)) * 1.2, 9.2))
		root.rotation = Vector3(rng.randf_range(-1.2, 1.2), rng.randf() * TAU, rng.randf_range(-1.4, 1.4))
	# 爬上樓梯的根
	for k in 9:
		var L := rng.randf_range(1.5, 3.2)
		var root := _mi(_cyl(0.015, 0.06, L, 6), m_flesh, cellar_pit,
			Vector3(rng.randf_range(-0.6, 0.6), -3.6 + rng.randf() * 1.4, 3.4 - rng.randf() * 1.6))
		root.rotation = Vector3(-0.9 + rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.4, 0.4))
	# 一張對著它的椅子、桌上一本筆記和一根蠟燭：有人每天坐在這裡
	var chair := Node3D.new()
	chair.position = Vector3(0.9, -4.1, 6.1)
	chair.rotation.y = 0.25
	cellar_pit.add_child(chair)
	_mi(_box(Vector3(0.5, 0.05, 0.5)), m_wood, chair, Vector3(0, 0.46, 0))
	_mi(_box(Vector3(0.5, 0.6, 0.05)), m_wood, chair, Vector3(0, 0.78, -0.24))
	for lx in [-0.22, 0.22]:
		for lz in [-0.22, 0.22]:
			_mi(_box(Vector3(0.04, 0.46, 0.04)), m_wood, chair, Vector3(lx, 0.23, lz))
	var table := Node3D.new()
	table.position = Vector3(-1.4, -4.1, 6.0)
	cellar_pit.add_child(table)
	_mi(_box(Vector3(0.8, 0.05, 0.6)), m_wood_dark, table, Vector3(0, 0.72, 0))
	for lx in [-0.35, 0.35]:
		for lz in [-0.25, 0.25]:
			_mi(_box(Vector3(0.05, 0.72, 0.05)), m_wood_dark, table, Vector3(lx, 0.36, lz))
	var paper := _mat(Color(0.6, 0.55, 0.45), 1.0)
	_mi(_box(Vector3(0.3, 0.04, 0.22)), paper, table, Vector3(0.1, 0.77, 0), Vector3(0, 0.3, 0))
	var wax := StandardMaterial3D.new()
	wax.albedo_color = Color(0.8, 0.75, 0.65)
	wax.emission_enabled = true
	wax.emission = Color(1.0, 0.7, 0.4)
	wax.emission_energy_multiplier = 0.3
	_mi(_cyl(0.025, 0.025, 0.14, 8), wax, table, Vector3(-0.25, 0.82, 0.1))
	var candle := OmniLight3D.new()
	candle.light_color = Color(1.0, 0.65, 0.35)
	candle.light_energy = 0.8
	candle.omni_range = 3.0
	candle.position = Vector3(-0.25, 0.98, 0.1)
	table.add_child(candle)
	var pit_light := OmniLight3D.new()
	pit_light.light_color = Color(1.0, 0.15, 0.08)
	pit_light.light_energy = 0.7
	pit_light.omni_range = 7.0
	pit_light.position = Vector3(0, -1.4, 1.0)
	cellar_pit.add_child(pit_light)
	var room_light := OmniLight3D.new()
	room_light.light_color = Color(1.0, 0.12, 0.06)
	room_light.light_energy = 0.45
	room_light.omni_range = 6.0
	room_light.position = Vector3(0, -2.0, 6.6)
	cellar_pit.add_child(room_light)
	cellar_pit.visible = false
	cellar_glow = OmniLight3D.new()
	cellar_glow.light_color = Color(1.0, 0.12, 0.06)
	cellar_glow.light_energy = 0.6
	cellar_glow.omni_range = 3.0
	cellar_glow.position = Vector3(0, 0.05, 0)
	cellar_glow.light_volumetric_fog_energy = 3.0
	c.add_child(cellar_glow)


# 母體：一團肉、肚子上一圈長牙的嘴、嵌在肉裡的眼珠；上面長出外婆的上半身：
# 圓眼鏡發著光、長長的灰白頭髮、張開的嘴，兩隻細長的手往前撐在地上。
func _build_mother(parent: Node3D, pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	var skin := _mat(Color(0.5, 0.45, 0.44), 0.65, 0.15, Color(0.3, 0.25, 0.26), 4.0)
	skin.subsurf_scatter_enabled = true
	skin.subsurf_scatter_strength = 0.3
	var shawl := _mat(Color(0.2, 0.13, 0.13), 1.0, 0.4, Color(0.08, 0.05, 0.05), 5.0)
	var hair := _mat(Color(0.62, 0.6, 0.58), 0.8)
	hair.cull_mode = BaseMaterial3D.CULL_DISABLED
	var bone := _mat(Color(0.78, 0.72, 0.6), 0.5)
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.02, 0.0, 0.0)
	var eyeball := _mat(Color(0.85, 0.82, 0.75), 0.25)
	var lens := StandardMaterial3D.new()
	lens.albedo_color = Color(0.9, 0.85, 0.6)
	lens.emission_enabled = true
	lens.emission = Color(1.0, 0.85, 0.55)
	lens.emission_energy_multiplier = 0.7
	var rim := _mat(Color(0.25, 0.17, 0.1), 0.5)
	rim.metallic = 0.6

	# 肉團
	_mi(_sphere(1.3, 28), m_flesh, root, Vector3(0, 0.95, 0), Vector3.ZERO, Vector3(1.35, 0.78, 1.0))
	for k in 12:
		var a := rng.randf() * TAU
		_mi(_sphere(rng.randf_range(0.25, 0.5), 14), m_flesh, root,
			Vector3(cos(a) * 1.3, rng.randf_range(0.3, 1.3), sin(a) * 0.9 + 0.2))
	# 肚子上的嘴
	_mi(_sphere(0.5, 20), black, root, Vector3(0, 0.78, -1.1), Vector3.ZERO, Vector3(1.7, 0.34, 0.5))
	for i in 11:
		var x := -0.72 + i * 0.144
		var zf := -1.3 * sqrt(maxf(0.0, 1.0 - pow(x / 1.75, 2.0))) + 0.08
		var L := rng.randf_range(0.18, 0.3)
		_mi(_cyl(0.0, 0.045, L, 6), bone, root, Vector3(x, 0.92 - L * 0.4, zf), Vector3(PI, 0, 0))
		_mi(_cyl(0.0, 0.04, L * 0.8, 6), bone, root, Vector3(x + 0.07, 0.64 + L * 0.3, zf + 0.02))
	# 嵌在肉裡的眼珠，會一直看著你
	for p in [Vector3(-0.95, 1.2, -0.75), Vector3(0.85, 1.35, -0.8), Vector3(-0.45, 1.55, -0.95), Vector3(1.15, 0.8, -0.6), Vector3(-1.2, 0.65, -0.45), Vector3(0.4, 1.5, -0.98)]:
		var e := Node3D.new()
		e.position = p
		root.add_child(e)
		var r := rng.randf_range(0.08, 0.13)
		_mi(_sphere(r, 14), eyeball, e)
		_mi(_sphere(r * 0.45, 10), black, e, Vector3(0, 0, -r * 0.75), Vector3.ZERO, Vector3(1, 1, 0.5))
		mother_eyes.append(e)

	# 外婆的上半身：駝著背往前傾
	var torso := Node3D.new()
	torso.position = Vector3(0, 1.55, -0.1)
	torso.rotation.x = -0.5
	root.add_child(torso)
	var body := CapsuleMesh.new()
	body.radius = 0.36
	body.height = 1.15
	_mi(body, shawl, torso, Vector3(0, 0.45, 0), Vector3.ZERO, Vector3(1.15, 1, 0.85))
	var head := Node3D.new()
	head.position = Vector3(0, 1.12, -0.05)
	head.rotation.x = 0.4
	torso.add_child(head)
	mother_head = head
	_mi(_sphere(0.23, 20), skin, head, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.15, 1.0))
	# 鼻子、凹下去的臉頰
	_mi(_cyl(0.0, 0.04, 0.12, 8), skin, head, Vector3(0, 0.0, -0.23), Vector3(-PI * 0.5 + 0.3, 0, 0))
	# 圓眼鏡（發光）
	for side in [-1.0, 1.0]:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.075
		ring.outer_radius = 0.09
		_mi(ring, rim, head, Vector3(side * 0.095, 0.05, -0.215), Vector3(PI * 0.5, 0, 0))
		_mi(_cyl(0.077, 0.077, 0.006, 16), lens, head, Vector3(side * 0.095, 0.05, -0.218), Vector3(PI * 0.5, 0, 0))
		_mi(_box(Vector3(0.1, 0.012, 0.012)), rim, head, Vector3(side * 0.22, 0.06, -0.15), Vector3(0, side * 0.9, 0))
	_mi(_box(Vector3(0.04, 0.012, 0.012)), rim, head, Vector3(0, 0.07, -0.225))
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.8, 0.5)
	glow.light_energy = 0.25
	glow.omni_range = 0.8
	glow.position = Vector3(0, 0.05, -0.4)
	head.add_child(glow)
	# 張開的嘴和兩顆尖牙
	_mi(_sphere(0.07, 12), black, head, Vector3(0, -0.14, -0.19), Vector3.ZERO, Vector3(1.1, 1.6, 0.6))
	for side in [-1.0, 1.0]:
		_mi(_cyl(0.0, 0.016, 0.09, 6), bone, head, Vector3(side * 0.04, -0.07, -0.215), Vector3(PI, 0, 0))
	# 頭髮：頭頂的髮髻，和一大把垂下來蓋住臉兩邊的灰白長髮
	_mi(_sphere(0.11, 12), hair, head, Vector3(0, 0.24, 0.08))
	_mi(_sphere(0.235, 18), hair, head, Vector3(0, 0.04, 0.03), Vector3.ZERO, Vector3(1.02, 1.12, 1.0))
	for k in 46:
		var a := lerpf(-PI * 0.95, PI * 0.95, rng.randf())
		var start := Vector3(sin(a) * 0.22, 0.16, -cos(a) * 0.2 + 0.03)
		if absf(a) < 0.5:
			continue
		var L := rng.randf_range(0.55, 1.2)
		var strand := Node3D.new()
		strand.position = start
		# 頭往前傾，讓頭髮在世界裡大致往下垂
		strand.rotation = Vector3(rng.randf_range(0.0, 0.35), 0, rng.randf_range(-0.12, 0.12) + sin(a) * 0.15)
		head.add_child(strand)
		_mi(_box(Vector3(0.012, L, 0.005)), hair, strand, Vector3(0, -L * 0.5, 0))
	# 兩隻細長的手：肩膀抬高、手肘往外、手掌撐在地上往你這邊伸
	for side in [-1.0, 1.0]:
		var shoulder := torso.transform * Vector3(side * 0.34, 0.75, 0)
		var elbow := Vector3(side * 1.35, 1.75, -1.0)
		var hand := Vector3(side * 0.85, 0.06, -2.2)
		_limb(root, shoulder, elbow, 0.07, 0.05, skin)
		_limb(root, elbow, hand, 0.05, 0.035, skin)
		_mi(_sphere(0.06, 10), skin, root, elbow)
		var palm := _mi(_box(Vector3(0.12, 0.03, 0.14)), skin, root, hand)
		palm.rotation.y = side * 0.3
		for f in 4:
			var tip := hand + Vector3(side * (-0.06 + f * 0.04) + side * 0.02, -0.03, -0.2 - absf(f - 1.5) * -0.02)
			_limb(root, hand + Vector3(side * (-0.05 + f * 0.035), 0, -0.05), tip, 0.012, 0.008, skin)
	# 正面的冷光：讓輪廓看得清楚；嘴裡透出紅光
	var fill := OmniLight3D.new()
	fill.light_color = Color(0.55, 0.65, 0.9)
	fill.light_energy = 0.5
	fill.omni_range = 3.2
	fill.position = Vector3(0.5, 2.9, -1.6)
	root.add_child(fill)
	var maw := OmniLight3D.new()
	maw.light_color = Color(1.0, 0.15, 0.06)
	maw.light_energy = 0.8
	maw.omni_range = 2.2
	maw.position = Vector3(0, 0.8, -1.5)
	root.add_child(maw)
	return root


# 從 a 到 b 的一段圓柱（手臂、手指用）
func _limb(parent: Node3D, a: Vector3, b: Vector3, r_a: float, r_b: float, mat: Material) -> void:
	var d := b - a
	var mi := _mi(_cyl(r_b, r_a, d.length(), 8), mat, parent, (a + b) * 0.5)
	var up := d.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	mi.basis = Basis(side, up, side.cross(up))


func _build_player() -> void:
	player = CharacterBody3D.new()
	player.position = Vector3(0.3, 0, 6.8)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.7
	col.shape = cap
	col.position.y = 0.85
	player.add_child(col)
	add_child(player)
	player.floor_max_angle = deg_to_rad(50)

	cam = Camera3D.new()
	cam.position.y = 1.62
	cam.fov = 68
	cam.near = 0.03
	player.add_child(cam)
	yaw = PI
	pitch = -0.32

	viewmodel = Node3D.new()
	cam.add_child(viewmodel)
	# 左手：煤油燈
	var lantern := Node3D.new()
	lantern.position = Vector3(-0.42, -0.42, -0.72)
	lantern.scale = Vector3.ONE * 0.8
	viewmodel.add_child(lantern)
	_mi(_cyl(0.07, 0.08, 0.03, 10), m_metal, lantern, Vector3(0, 0.1, 0))
	_mi(_cyl(0.08, 0.08, 0.03, 10), m_metal, lantern, Vector3(0, -0.1, 0))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.3, 0.2, 0.1)
	glass.emission_enabled = true
	glass.emission = Color(1.0, 0.6, 0.25)
	glass.emission_energy_multiplier = 1.6
	_mi(_cyl(0.06, 0.06, 0.17, 10), glass, lantern)
	for k in 4:
		var a := k * TAU / 4.0
		_mi(_box(Vector3(0.012, 0.2, 0.012)), m_metal, lantern, Vector3(cos(a) * 0.07, 0, sin(a) * 0.07))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.85
	_mi(ring, m_metal, lantern, Vector3(0, 0.19, 0), Vector3(0, 0, PI * 0.5), Vector3.ONE * 0.06)
	lantern_light = OmniLight3D.new()
	lantern_light.light_color = Color(1.0, 0.68, 0.38)
	lantern_light.light_energy = 3.0
	lantern_light.omni_range = 9.0
	lantern_light.omni_attenuation = 1.4
	lantern_light.shadow_enabled = true
	lantern_light.light_volumetric_fog_energy = 0.6
	lantern_light.position = Vector3(0.05, 0.05, -0.15)
	lantern.add_child(lantern_light)
	# 右手：工具
	# 煤油燈照到右手的一點光
	var fill := OmniLight3D.new()
	fill.light_color = Color(1.0, 0.68, 0.4)
	fill.light_energy = 0.5
	fill.omni_range = 0.9
	fill.position = Vector3(0.05, -0.2, -0.45)
	viewmodel.add_child(fill)
	tool_holder = Node3D.new()
	tool_holder.position = Vector3(0.34, -0.36, -0.55)
	viewmodel.add_child(tool_holder)
	_rebuild_tool()


func _rebuild_tool() -> void:
	for ch in tool_holder.get_children():
		ch.queue_free()
	var glove := _mat(Color(0.2, 0.15, 0.11), 0.9, 0.3, Color(0.1, 0.07, 0.05), 4.0)
	var blade_mat := _mat(Color(0.72, 0.7, 0.66), 0.3, 0.25, Color(0.4, 0.36, 0.32), 6.0)
	blade_mat.metallic = 0.35
	blade_mat.rim_enabled = true
	blade_mat.rim = 0.6
	blade_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rust := _mat(Color(0.36, 0.2, 0.12), 0.6, 0.3, Color(0.12, 0.06, 0.04), 6.0)
	rust.metallic = 0.25
	rust.rim_enabled = true
	rust.rim = 0.5
	rust.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wrap := _mat(Color(0.24, 0.2, 0.15), 1.0, 0.5, Color(0.1, 0.08, 0.06), 8.0)
	# 每種農具在畫面上擺的位置（位置、角度、握把長度）
	match tool_lv:
		0:
			tool_rest_pos = Vector3(0.3, -0.34, -0.5)
			tool_rest_rot = Vector3(0.9, 0, 0)
		1:
			tool_rest_pos = Vector3(0.3, -0.34, -0.55)
			tool_rest_rot = Vector3(-0.15, 0.2, 0.2)
		2:
			tool_rest_pos = Vector3(0.4, -0.62, -0.62)
			tool_rest_rot = Vector3(-0.3, 0.2, 0.3)
		3:
			tool_rest_pos = Vector3(0.3, -0.34, -0.55)
			tool_rest_rot = Vector3(-0.15, 0.2, 0.2)
	# 手套（握拳）
	var fist := _mi(_sphere(0.05, 12), glove, tool_holder, Vector3(0, 0.03, 0), Vector3.ZERO, Vector3(1.0, 1.25, 1.1))
	_mi(_cyl(0.045, 0.05, 0.2, 10), glove, tool_holder, Vector3(0.02, -0.08, 0.05), Vector3(0.5, 0, -0.2))
	if tool_lv == 0:
		fist.scale = Vector3(1.2, 1.4, 1.5)
		return
	var handle_len: float = [0.0, 0.3, 0.85, 0.34][tool_lv]
	var handle := _mi(_cyl(0.017, 0.021, handle_len, 10), m_wood, tool_holder, Vector3(0, handle_len * 0.5 - 0.05, 0))
	# 握把纏布
	_mi(_cyl(0.024, 0.024, 0.12, 10), wrap, handle, Vector3(0, -handle_len * 0.5 + 0.09, 0))
	var top := Node3D.new()
	top.position = Vector3(0, handle_len - 0.05, 0)
	tool_holder.add_child(top)
	_mi(_cyl(0.024, 0.02, 0.03, 10), m_metal, top, Vector3(0, -0.01, 0))
	match tool_lv:
		1:
			# 鐮刀：一彎月牙
			_mi(_crescent(0.13, 0.05, PI * 1.05, 0.006), blade_mat, top, Vector3(0, 0.0, 0))
		2:
			# 長柄鐮：長木桿、大刀片朝外
			_mi(_crescent(0.22, 0.06, PI * 0.8, 0.008), blade_mat, top, Vector3(0, 0, 0), Vector3(0, 0, 0.5))
			_mi(_cyl(0.012, 0.012, 0.16, 8), m_wood, tool_holder, Vector3(0.0, handle_len * 0.45, 0.05), Vector3(PI * 0.5, 0, 0))
		3:
			# 收割鉤：生鏽、有鋸齒的兩片刀
			_mi(_crescent(0.15, 0.05, PI * 1.15, 0.007, 7), rust, top)
			_mi(_crescent(0.08, 0.03, PI * 0.9, 0.006, 5), rust, top, Vector3(0, 0.02, 0.01), Vector3(0, PI, 0.4))


# 月牙形刀片，在 XY 平面上，從 (0, 0) 往上彎到左邊；teeth > 0 時內側有鋸齒
func _crescent(r: float, width: float, arc: float, thick: float, teeth := 0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 28
	var c := Vector2(-r, 0)
	var outer: Array[Vector2] = []
	var inner: Array[Vector2] = []
	for i in n + 1:
		var t := float(i) / n
		var a := t * arc
		var dir := Vector2(cos(a), sin(a))
		var w := width * (1.0 - t) * (0.55 + 0.45 * sin(minf(t * 3.0, 1.0) * PI * 0.5)) + 0.002
		if teeth > 0 and t > 0.1 and t < 0.9 and i % 2 == 0:
			w += width * 0.35
		outer.append(c + dir * r)
		inner.append(c + dir * (r - w))
	var h := thick * 0.5
	for i in n:
		var o0 := outer[i]
		var o1 := outer[i + 1]
		var i0 := inner[i]
		var i1 := inner[i + 1]
		for z in [h, -h]:
			st.add_vertex(Vector3(o0.x, o0.y, z))
			st.add_vertex(Vector3(i0.x, i0.y, z))
			st.add_vertex(Vector3(o1.x, o1.y, z))
			st.add_vertex(Vector3(i0.x, i0.y, z))
			st.add_vertex(Vector3(i1.x, i1.y, z))
			st.add_vertex(Vector3(o1.x, o1.y, z))
		# 刀背
		st.add_vertex(Vector3(o0.x, o0.y, h))
		st.add_vertex(Vector3(o1.x, o1.y, h))
		st.add_vertex(Vector3(o0.x, o0.y, -h))
		st.add_vertex(Vector3(o1.x, o1.y, h))
		st.add_vertex(Vector3(o1.x, o1.y, -h))
		st.add_vertex(Vector3(o0.x, o0.y, -h))
	st.generate_normals()
	return st.commit()


# ───────────────────────── 介面

func _build_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	# 後處理（沿用農場的暗角＋顆粒 shader）
	var pq := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2, 2)
	pq.mesh = qm
	pq.extra_cull_margin = 16384.0
	post_mat = ShaderMaterial.new()
	post_mat.shader = load("res://farm/systems/look/post.gdshader")
	post_mat.set_shader_parameter("vignette", 0.9)
	post_mat.set_shader_parameter("grain", 0.07)
	post_mat.set_shader_parameter("shadow_tint", Color(0.85, 0.95, 1.0))
	post_mat.set_shader_parameter("high_tint", Color(1.05, 1.0, 0.9))
	pq.material_override = post_mat
	cam.add_child(pq)
	pq.position.z = -0.1

	var font_bold := load("res://fonts/NotoSansTC_900Black.ttf")
	money_label = _label(42, Color(0.92, 0.88, 0.78))
	money_label.add_theme_font_override("font", font_bold)
	money_label.position = Vector2(36, 26)
	rate_label = _label(18, Color(0.6, 0.58, 0.52))
	rate_label.position = Vector2(38, 84)
	depth_label = _label(18, Color(0.7, 0.35, 0.3))
	depth_label.size = Vector2(230, 30)
	depth_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var dot := ColorRect.new()
	dot.color = Color(0.9, 0.88, 0.8, 0.7)
	dot.size = Vector2(4, 4)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(dot)
	crosshair = dot

	prompt_label = _label(20, Color(0.85, 0.82, 0.74))
	prompt_label.size = Vector2(600, 30)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	note_label = _label(22, Color(0.82, 0.78, 0.68))
	note_label.size = Vector2(900, 40)
	note_label.modulate.a = 0.0

	var help := _label(14, Color(0.45, 0.44, 0.4))
	help_label = help
	help.size = Vector2(440, 20)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	help.text = "WASD 移動・按住左鍵 拔・Tab 帳本・E 地窖"

	_build_ledger()
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(fade)
	end_label = _label(30, Color(0.8, 0.74, 0.62))
	end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_label.modulate.a = 0.0


func _label(size: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	hud.add_child(l)
	return l


func _build_ledger() -> void:
	ledger = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.06, 0.05, 0.94)
	sb.border_color = Color(0.36, 0.3, 0.22)
	sb.set_border_width_all(2)
	sb.set_content_margin_all(28)
	ledger.add_theme_stylebox_override("panel", sb)
	ledger.custom_minimum_size = Vector2(720, 0)
	hud.add_child(ledger)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	ledger.add_child(vb)
	var title := Label.new()
	title.text = "外婆的帳本"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.85, 0.78, 0.62))
	title.add_theme_font_override("font", load("res://fonts/NotoSansTC_900Black.ttf"))
	vb.add_child(title)
	for id in ledger_ids:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var txt := VBoxContainer.new()
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var name_l := Label.new()
		name_l.add_theme_font_size_override("font_size", 21)
		name_l.add_theme_color_override("font_color", Color(0.88, 0.84, 0.74))
		var desc_l := Label.new()
		desc_l.add_theme_font_size_override("font_size", 15)
		desc_l.add_theme_color_override("font_color", Color(0.55, 0.52, 0.46))
		txt.add_child(name_l)
		txt.add_child(desc_l)
		row.add_child(txt)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(150, 44)
		btn.add_theme_font_size_override("font_size", 18)
		var bs := StyleBoxFlat.new()
		bs.bg_color = Color(0.18, 0.13, 0.09)
		bs.border_color = Color(0.45, 0.35, 0.22)
		bs.set_border_width_all(1)
		btn.add_theme_stylebox_override("normal", bs)
		var bh := bs.duplicate()
		bh.bg_color = Color(0.28, 0.18, 0.11)
		btn.add_theme_stylebox_override("hover", bh)
		var bd := bs.duplicate()
		bd.bg_color = Color(0.1, 0.09, 0.08)
		bd.border_color = Color(0.22, 0.2, 0.18)
		btn.add_theme_stylebox_override("disabled", bd)
		btn.pressed.connect(buy.bind(id))
		row.add_child(btn)
		vb.add_child(row)
		ledger_rows[id] = [name_l, desc_l, btn]
	ledger.visible = false


func _refresh_ledger() -> void:
	var tool_names := ["空手", "鐮刀", "長柄鐮", "收割鉤"]
	var info := {
		"tool": ["農具：" + tool_names[tool_lv], "一次拔更多" if tool_lv < 3 else "已經是最好的了"],
		"scarecrow": ["稻草人 ×%d" % scarecrows, "會自己收成。收下來的東西，往土裡拉。"],
		"fert": ["外婆的肥料 Lv.%d" % fert_lv, "價值 ×%.2f・變異機率 %d%%" % [value_mult(), int(mut_chance() * 100)]],
		"grow": ["夜裡生長 Lv.%d" % grow_lv, "每 %.1f 秒長好一次" % regrow_time() if grow_lv < MAX_GROW else "已經長得不能再快了"],
		"dig": ["挖地窖  %d / %d" % [depth, MAX_DEPTH], "下面有聲音。" if depth < MAX_DEPTH else "門已經開了。下去吧。"],
	}
	for id in ledger_rows:
		var r: Array = ledger_rows[id]
		r[0].text = info[id][0]
		r[1].text = info[id][1]
		var c := cost(id)
		r[2].text = ("$ " + fmt(c)) if c >= 0 else "—"
		r[2].disabled = c < 0 or money < c


# ───────────────────────── 數值

func fmt(v: float) -> String:
	var units := ["", "K", "M", "B", "T", "Qa"]
	var i := 0
	while v >= 1000.0 and i < units.size() - 1:
		v /= 1000.0
		i += 1
	if i == 0:
		return str(int(v))
	return ("%.2f" % v) + units[i]


func value_mult() -> float:
	return pow(1.4, fert_lv) * (1.0 + depth * 0.2)


func mut_chance() -> float:
	return minf(0.05 * fert_lv + 0.04 * depth, 0.6)


func regrow_time() -> float:
	return 6.0 * pow(0.8, grow_lv)


func tool_radius() -> float:
	return [0.0, 0.75, 1.35, 2.0][tool_lv]


func cost(id: String) -> float:
	match id:
		"tool":
			return [30.0, 600.0, 9000.0, -1.0][tool_lv]
		"scarecrow":
			return -1.0 if scarecrows >= SCARECROW_SLOTS.size() else 150.0 * pow(2.6, scarecrows)
		"fert":
			return 80.0 * pow(2.7, fert_lv)
		"grow":
			return -1.0 if grow_lv >= MAX_GROW else 60.0 * pow(2.4, grow_lv)
		"dig":
			return -1.0 if depth >= MAX_DEPTH else [500.0, 3000.0, 12000.0, 40000.0, 120000.0][depth]
	return -1.0


func buy(id: String, free := false) -> bool:
	var c := cost(id)
	if c < 0 or (not free and money < c):
		return false
	if not free:
		money -= c
	match id:
		"tool":
			tool_lv += 1
			_rebuild_tool()
		"scarecrow":
			var s := _make_scarecrow(SCARECROW_SLOTS[scarecrows])
			scarecrow_nodes.append(s)
			scarecrow_timers.append(rng.randf())
			scarecrows += 1
			if scarecrows == 1:
				show_note("scarecrow")
		"fert":
			fert_lv += 1
		"grow":
			grow_lv += 1
		"dig":
			depth += 1
			show_note("depth%d" % depth)
			_shake(0.25 + depth * 0.08)
			if depth >= MAX_DEPTH:
				_open_cellar()
	_refresh_ledger()
	return true


func earn(amount: float) -> void:
	money += amount
	lifetime += amount
	earn_log.append([Time.get_ticks_msec() / 1000.0, amount])


# ───────────────────────── 收成

func _aim_point() -> Variant:
	var from := cam.global_position
	var dir := -cam.global_basis.z
	if dir.y > -0.02:
		return null
	var t := -from.y / dir.y
	if t > REACH:
		return null
	return from + dir * t


func _targets(p: Vector3) -> Array[Crop]:
	var out: Array[Crop] = []
	var r := tool_radius()
	var best: Crop = null
	var best_d := 0.55
	for c in crops:
		if c.busy or c.grow < 1.0:
			continue
		var d := Vector2(c.pos.x - p.x, c.pos.z - p.z).length()
		if r > 0.0:
			if d <= r:
				out.append(c)
		elif d < best_d:
			best_d = d
			best = c
	if r <= 0.0 and best:
		out.append(best)
	# 變異的先拔
	out.sort_custom(func(a, b): return a.mutated and not b.mutated)
	return out


func harvest(c: Crop, by_scarecrow := false) -> float:
	c.busy = true
	var v := (5.0 if c.mutated else 1.0) * value_mult()
	earn(v)
	_popup(c.pos + Vector3(0, 0.7, 0), v, c.mutated)
	var t := create_tween()
	if by_scarecrow:
		# 稻草人收的：往土裡拉下去
		t.tween_property(c.root, "position:y", -0.6, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	else:
		t.tween_property(c.root, "position", c.pos + Vector3(rng.randf_range(-0.2, 0.2), 0.9, 0), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(c.root, "rotation:x", rng.randf_range(-1.2, 1.2), 0.25)
		t.tween_property(c.root, "scale", Vector3.ONE * 0.01, 0.15)
	t.tween_callback(_reset_crop.bind(c))
	if c.mutated and not seen_notes.has("mutant"):
		show_note("mutant")
	return v


func _reset_crop(c: Crop) -> void:
	c.root.position = c.pos
	c.root.rotation.x = 0.0
	c.grow = 0.0
	c.mutated = rng.randf() < mut_chance()
	c.busy = false
	_apply_crop_visual(c)


func _popup(p: Vector3, v: float, red: bool) -> void:
	if player.position.y < -1.0:
		return
	var l := Label3D.new()
	l.text = "+$" + fmt(v)
	l.font_size = 72 if red else 54
	l.pixel_size = 0.0035
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.modulate = Color(0.95, 0.3, 0.25) if red else Color(0.92, 0.86, 0.7)
	l.outline_size = 10
	l.outline_modulate = Color(0, 0, 0, 0.8)
	l.font = load("res://fonts/NotoSansTC_900Black.ttf")
	l.render_priority = 120
	l.outline_render_priority = 119
	l.position = p
	add_child(l)
	var t := create_tween()
	t.tween_property(l, "position:y", p.y + 0.8, 0.9).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.3)
	t.tween_callback(l.queue_free)


func swing() -> void:
	var p = _aim_point()
	if p == null:
		return
	var ts := _targets(p)
	if ts.is_empty():
		return
	for c in ts:
		harvest(c)
	swing_t = 1.0


# ───────────────────────── 每格

# 用 _input：滑鼠鎖定時游標停在畫面中間，不能讓介面先把事件吃掉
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
				if _near_heart() and not ending:
					start_ending()
				elif _near_cellar() and depth < MAX_DEPTH:
					buy("dig")
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif e is InputEventMouseButton and e.pressed and not ledger.visible:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func toggle_ledger() -> void:
	ledger.visible = not ledger.visible
	_refresh_ledger()
	if not shots_mode:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if ledger.visible else Input.MOUSE_MODE_CAPTURED


func _near_heart() -> bool:
	if depth < MAX_DEPTH or player.position.y > -3.0:
		return false
	var hp := cellar_heart.global_position
	return Vector2(player.position.x - hp.x, player.position.z - hp.z).length() < 2.9


func _near_cellar() -> bool:
	return Vector2(player.position.x - CELLAR_POS.x, player.position.z - CELLAR_POS.z).length() < 3.2


func _physics_process(delta: float) -> void:
	player.rotation.y = yaw
	cam.rotation.x = pitch
	var dir := Vector3.ZERO
	if not ledger.visible and not ending:
		var inp := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
		if Input.is_key_pressed(KEY_A): inp.x -= 1
		if Input.is_key_pressed(KEY_D): inp.x += 1
		if Input.is_key_pressed(KEY_W): inp.y -= 1
		if Input.is_key_pressed(KEY_S): inp.y += 1
		inp = inp.limit_length(1.0)
		dir = (player.global_basis * Vector3(inp.x, 0, inp.y))
	var speed := 5.5 if Input.is_key_pressed(KEY_SHIFT) else 3.2
	player.velocity.x = dir.x * speed
	player.velocity.z = dir.z * speed
	player.velocity.y = 0.0 if player.is_on_floor() else player.velocity.y - 9.8 * delta
	# 跳（只有雞版打開；作物版維持原樣）
	if can_jump and player.is_on_floor() and Input.is_key_pressed(KEY_SPACE) and not ledger.visible and not ending:
		player.velocity.y = JUMP_V
	player.move_and_slide()


func _process(delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	# 作物生長
	var rt := regrow_time()
	for c in crops:
		if c.busy:
			continue
		if c.grow < 1.0:
			c.grow = minf(1.0, c.grow + delta / rt)
			_apply_crop_visual(c)
		elif c.mutated:
			# 變異的會抽動
			c.phase += delta * 9.0
			c.root.rotation.z = sin(c.phase) * 0.06 * (0.5 + 0.5 * sin(c.phase * 0.31))
	m_bulb_mut.emission_energy_multiplier = 0.15 + 0.35 * pow(0.5 + 0.5 * sin(now * 3.2), 6.0)

	# 收成（按住左鍵）
	swing_cd -= delta
	var interval := 0.32 - tool_lv * 0.04
	if not ledger.visible and not ending and not shots_mode and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and swing_cd <= 0.0:
		swing_cd = interval
		swing()
	swing_t = maxf(0.0, swing_t - delta * 5.0)
	# 揮的時候：往左下劃過去
	tool_holder.position = tool_rest_pos + Vector3(-swing_t * 0.18, -swing_t * 0.06, -swing_t * 0.05)
	tool_holder.rotation = tool_rest_rot + Vector3(-swing_t * 0.7, swing_t * 0.3, swing_t * 0.9)
	viewmodel.position = Vector3(0, sin(now * 1.7) * 0.006, 0)

	# 稻草人：慢慢轉頭看你；時間到就把附近熟的東西拉進土裡
	for i in scarecrow_nodes.size():
		var s := scarecrow_nodes[i]
		var head: Node3D = s.get_node("Head")
		var to := player.global_position - s.global_position
		var want := atan2(-to.x, -to.z)
		head.rotation.y = lerp_angle(head.rotation.y, want, delta * 0.4)
		scarecrow_timers[i] -= delta
		if scarecrow_timers[i] <= 0.0:
			scarecrow_timers[i] = 1.6
			var best: Crop = null
			var bd := 4.5
			for c in crops:
				if c.busy or c.grow < 1.0:
					continue
				var d := Vector2(c.pos.x - s.position.x, c.pos.z - s.position.z).length()
				if d < bd:
					bd = d
					best = c
			if best:
				harvest(best, true)

	# 瞄準提示
	var p = _aim_point()
	var prompt := ""
	if ending:
		prompt = ""
		aim_ring.visible = false
	elif _near_heart():
		prompt = "[E] 握住她的手"
		aim_ring.visible = false
	elif player.position.y < -1.0:
		aim_ring.visible = false
	elif _near_cellar():
		prompt = "[E] 往下挖  $" + fmt(cost("dig")) if depth < MAX_DEPTH else "往下走"
		aim_ring.visible = false
	elif p != null:
		var ts := _targets(p)
		if tool_radius() > 0.0:
			aim_ring.visible = true
			aim_ring.position = Vector3(p.x, 0.05, p.z)
			aim_ring.scale = Vector3.ONE * tool_radius()
		if not ts.is_empty():
			prompt = "[左鍵] 拔起" + ("  ×%d" % ts.size() if ts.size() > 1 else "")
	else:
		aim_ring.visible = false
	prompt_label.text = prompt

	_layout_hud()
	_update_money_labels()
	depth_label.text = "地窖  " + "■".repeat(depth) + "□".repeat(MAX_DEPTH - depth)
	if ledger.visible:
		_refresh_ledger()

	# 越深越不對勁
	var mut_share := 0.0
	for c in crops:
		if c.mutated:
			mut_share += 1.0
	mut_share /= crops.size()
	var target_t := clampf(depth / float(MAX_DEPTH) * 0.8 + mut_share * 0.6, 0.0, 1.0)
	tension = target_t if shots_mode else move_toward(tension, target_t, delta * 0.1)
	_apply_tension(now)


# 介面（直接按畫面大小擺）
func _layout_hud() -> void:
	var vs := get_viewport().get_visible_rect().size
	crosshair.position = vs * 0.5 - Vector2(2, 2)
	prompt_label.position = Vector2(vs.x * 0.5 - 300, vs.y * 0.5 + 60)
	note_label.position = Vector2(40, vs.y - 100)
	help_label.position = Vector2(vs.x - 470, vs.y - 36)
	depth_label.position = Vector2(vs.x - 260, 34)
	ledger.position = (vs - ledger.size) * 0.5
	fade.size = vs
	end_label.size = Vector2(vs.x, 200)
	end_label.position = Vector2(0, vs.y * 0.5 - 100)


func _update_money_labels() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	while earn_log.size() > 0 and now - earn_log[0][0] > 30.0:
		earn_log.pop_front()
	var sum := 0.0
	for e in earn_log:
		sum += e[1]
	money_label.text = "$ " + fmt(money)
	# 最近 30 秒的平均；小於 10 時顯示小數（不然幫手剛開始的收入會被捨成 0）
	var r := sum / 30.0
	rate_label.text = ("每秒 $%s" % (("%.2f" % r) if r < 10.0 else fmt(r))) if sum > 0 else ""


func _apply_tension(now: float) -> void:
	env.volumetric_fog_albedo = Color(0.55, 0.6, 0.62).lerp(Color(0.62, 0.36, 0.33), tension)
	env.fog_light_color = Color(0.1, 0.11, 0.12).lerp(Color(0.13, 0.05, 0.045), tension)
	env.volumetric_fog_density = 0.03 + tension * 0.015
	moon.light_color = Color(0.55, 0.65, 0.85).lerp(Color(0.75, 0.45, 0.42), tension)
	post_mat.set_shader_parameter("vignette", 0.9 + tension * 0.8)
	post_mat.set_shader_parameter("grain", 0.06 + tension * 0.03)
	# 煤油燈會閃
	var fl := 0.92 + 0.08 * sin(now * 13.0) * sin(now * 7.3)
	if tension > 0.5 and fmod(now, 7.0) < 0.12:
		fl *= 0.2
	lantern_light.light_energy = 3.0 * fl
	# 外婆家的燈，深度 3 以後就熄了
	var lit := depth < 3
	house_light.visible = lit
	house_window.material_override.emission_energy_multiplier = 3.0 if lit else 0.0
	# 地窖的紅光：每挖深一層就更亮、跳得更明顯
	var beat := pow(maxf(0.0, sin(now * 3.2)), 8.0)
	var d := mini(depth, 3)
	cellar_glow.light_energy = 0.3 + d * 0.4 + beat * (0.2 + d * 0.3)
	cellar_glow.omni_range = 2.5 + d * 0.6
	if depth >= MAX_DEPTH:
		cellar_glow.light_energy = 0.5 + beat * 0.6
		cellar_glow.omni_range = 4.0
	if depth >= MAX_DEPTH:
		for e in mother_eyes:
			e.look_at(cam.global_position, Vector3.UP)
	if depth >= MAX_DEPTH and not ending:
		cellar_heart.scale = Vector3.ONE * (1.0 + beat * 0.025)
		m_flesh.emission_energy_multiplier = 0.05 + beat * 0.35


func _shake(amount: float) -> void:
	var t := create_tween()
	for i in 6:
		t.tween_property(viewmodel, "rotation", Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), 0) * amount * 0.08, 0.04)
	t.tween_property(viewmodel, "rotation", Vector3.ZERO, 0.1)


func _open_cellar() -> void:
	cellar_pit.visible = true
	cellar_cover.visible = false
	hole_lid.queue_free()
	cellar_chains.visible = false
	cellar_glow.position = Vector3(0, -0.9, 2.4)
	for i in cellar_doors.size():
		var side := -1.0 if i == 0 else 1.0
		var t := create_tween()
		t.tween_property(cellar_doors[i], "rotation:z", side * -1.9, 1.6 if not shots_mode else 0.01).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


# 試玩版結尾：手放上去，它停止跳動，然後畫面變黑
func start_ending() -> void:
	ending = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	note_label.text = "她的手是溫的。她一直在等你。"
	note_label.modulate.a = 1.0
	var t := create_tween()
	t.tween_property(cellar_heart, "scale", Vector3.ONE * 1.08, 2.5).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(self, "pitch", 0.15, 2.5)
	t.tween_property(fade, "color:a", 1.0, 2.5)
	t.tween_callback(func(): end_label.text = ending_text)
	t.tween_property(end_label, "modulate:a", 1.0, 2.0)


func show_note(key: String) -> void:
	if not NOTES.has(key):
		return
	seen_notes[key] = true
	show_text(NOTES[key])


func show_text(text: String) -> void:
	note_label.text = text
	if shots_mode:
		note_label.modulate.a = 1.0
		return
	if note_tween:
		note_tween.kill()
	note_tween = create_tween()
	note_label.modulate.a = 0.0
	note_tween.tween_property(note_label, "modulate:a", 1.0, 0.8)
	note_tween.tween_interval(6.0)
	note_tween.tween_property(note_label, "modulate:a", 0.0, 1.5)


# ───────────────────────── 截圖用

func debug_pose(pos: Vector3, yaw_v: float, pitch_v: float) -> void:
	player.position = pos
	yaw = yaw_v
	pitch = pitch_v
	player.rotation.y = yaw
	cam.rotation.x = pitch
