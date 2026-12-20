## 農場畫面風格（原型）：地面、草叢、樹林邊界、小道具、燈籠、天空、後處理、日夜色調。
## 加到 farm_systems_demo 底下，style 選 cozy / gloom / toon。
extends Node3D

const P := "res://assets/farm/"
const K := "res://assets/kenney_nature/"

@export var style := "cozy"

var demo: Node3D
var farm_sky: Node
var sun: DirectionalLight3D
var env: Environment
var sky_shader: ShaderMaterial
var post: ShaderMaterial
var lanterns: Array[OmniLight3D] = []
var lantern_mats: Array[StandardMaterial3D] = []
var keys: Array
var cfg: Dictionary

## 路：起點 xz、終點 xz
const PATHS := [
	Vector4(-10.5, 4.5, -2.5, 3.5), Vector4(-2.5, 3.5, 2.0, -1.5),
	Vector4(-2.5, 3.5, -1.0, -9.0), Vector4(-1.0, -9.0, -3.0, -11.5),
	Vector4(2.0, -1.5, 9.5, -1.0), Vector4(9.5, -1.0, 9.5, 0.6),
	Vector4(-2.5, 3.5, -2.0, 14.0),
]

func _ready() -> void:
	demo = get_parent()
	farm_sky = demo.get_node("Sky")
	sun = demo.get_node("Sun")
	env = (demo.get_node("Env") as WorldEnvironment).environment
	cfg = _styles()[style]
	keys = cfg.keys
	farm_sky.set_process(false)
	_ground()
	_grass()
	_treeline()
	_props()
	_lanterns()
	_sky()
	_env()
	_post()

# ---------------------------------------------------------------- 風格表
## 時間 → 太陽色、太陽亮度、天頂、地平線、環境光亮度、夜晚程度(0~1)
func _styles() -> Dictionary:
	return {
		cozy = {
			keys = [
				[5.0,  Color(0.45, 0.5, 0.8), 0.05, Color(0.06, 0.08, 0.2), Color(0.2, 0.18, 0.32), 0.18, 1.0],
				[6.5,  Color(1.0, 0.7, 0.45), 0.9, Color(0.42, 0.56, 0.86), Color(1.0, 0.76, 0.58), 0.35, 0.2],
				[9.0,  Color(1.0, 0.93, 0.8), 1.45, Color(0.3, 0.55, 0.92), Color(0.75, 0.86, 0.96), 0.42, 0.0],
				[15.0, Color(1.0, 0.92, 0.78), 1.45, Color(0.3, 0.55, 0.92), Color(0.75, 0.86, 0.96), 0.42, 0.0],
				[18.0, Color(1.0, 0.58, 0.3), 1.25, Color(0.38, 0.42, 0.75), Color(1.0, 0.58, 0.36), 0.36, 0.0],
				[19.5, Color(0.65, 0.45, 0.7), 0.3, Color(0.14, 0.14, 0.36), Color(0.5, 0.3, 0.42), 0.25, 0.6],
				[21.0, Color(0.45, 0.58, 1.0), 0.35, Color(0.02, 0.04, 0.12), Color(0.08, 0.1, 0.22), 0.17, 1.0],
				[26.0, Color(0.45, 0.58, 1.0), 0.3, Color(0.01, 0.02, 0.08), Color(0.05, 0.06, 0.15), 0.14, 1.0],
			],
			tree = Color(0.28, 0.5, 0.2),
			grass = [Color(0.32, 0.6, 0.24), Color(0.5, 0.72, 0.3), Color(0.78, 0.76, 0.38)],
			saturation = 1.12, contrast = 1.06, glow = 0.55, ssao = 1.4, ssil = true,
			fog_day = 0.006, fog_night = 0.035, vfog_day = 0.0, vfog_night = 0.025,
			vignette = 0.25, grain = 0.0, outline = 0.0,
			shadow_tint = Color(1, 1, 1), high_tint = Color(1.0, 0.98, 0.94),
			lantern = Color(1.0, 0.68, 0.35), lantern_e = 2.6, clouds = 0.75, cloud_col = Color(1, 1, 1),
		},
		gloom = {
			keys = [
				[5.0,  Color(0.4, 0.45, 0.6), 0.04, Color(0.05, 0.06, 0.1), Color(0.14, 0.15, 0.18), 0.12, 1.0],
				[6.5,  Color(0.95, 0.75, 0.55), 0.7, Color(0.42, 0.5, 0.6), Color(0.8, 0.72, 0.62), 0.3, 0.2],
				[9.0,  Color(0.95, 0.92, 0.82), 1.1, Color(0.45, 0.56, 0.66), Color(0.78, 0.8, 0.78), 0.38, 0.0],
				[15.0, Color(0.95, 0.9, 0.8), 1.1, Color(0.45, 0.56, 0.66), Color(0.78, 0.8, 0.78), 0.38, 0.0],
				[18.0, Color(0.95, 0.55, 0.35), 1.05, Color(0.38, 0.38, 0.46), Color(0.88, 0.58, 0.42), 0.34, 0.1],
				[19.5, Color(0.5, 0.35, 0.45), 0.2, Color(0.1, 0.09, 0.14), Color(0.3, 0.2, 0.24), 0.16, 0.7],
				[21.0, Color(0.45, 0.55, 0.7), 0.2, Color(0.015, 0.02, 0.03), Color(0.05, 0.06, 0.07), 0.09, 1.0],
				[26.0, Color(0.45, 0.55, 0.7), 0.16, Color(0.01, 0.012, 0.02), Color(0.03, 0.035, 0.045), 0.04, 1.0],
			],
			tree = Color(0.18, 0.3, 0.2),
			grass = [Color(0.26, 0.42, 0.2), Color(0.42, 0.5, 0.26), Color(0.6, 0.56, 0.36)],
			saturation = 0.78, contrast = 1.14, glow = 0.45, ssao = 2.2, ssil = false,
			fog_day = 0.014, fog_night = 0.06, vfog_day = 0.006, vfog_night = 0.045,
			vignette = 0.6, grain = 0.05, outline = 0.0,
			shadow_tint = Color(0.82, 0.95, 0.92), high_tint = Color(1.0, 0.95, 0.86),
			lantern = Color(1.0, 0.78, 0.4), lantern_e = 3.2, clouds = 1.0, cloud_col = Color(0.78, 0.8, 0.82),
		},
		toon = {
			keys = [
				[5.0,  Color(0.5, 0.5, 0.9), 0.05, Color(0.08, 0.06, 0.25), Color(0.3, 0.18, 0.42), 0.22, 1.0],
				[6.5,  Color(1.0, 0.75, 0.5), 1.0, Color(0.35, 0.6, 0.95), Color(1.0, 0.8, 0.6), 0.45, 0.2],
				[9.0,  Color(1.0, 0.96, 0.85), 1.6, Color(0.2, 0.55, 1.0), Color(0.68, 0.88, 1.0), 0.5, 0.0],
				[15.0, Color(1.0, 0.96, 0.85), 1.6, Color(0.2, 0.55, 1.0), Color(0.68, 0.88, 1.0), 0.5, 0.0],
				[18.0, Color(1.0, 0.62, 0.38), 1.3, Color(0.36, 0.45, 0.88), Color(1.0, 0.64, 0.45), 0.45, 0.0],
				[19.5, Color(0.7, 0.4, 0.85), 0.35, Color(0.12, 0.08, 0.38), Color(0.55, 0.22, 0.5), 0.3, 0.6],
				[21.0, Color(0.4, 0.75, 1.0), 0.35, Color(0.03, 0.03, 0.14), Color(0.1, 0.06, 0.22), 0.16, 1.0],
				[26.0, Color(0.4, 0.75, 1.0), 0.3, Color(0.02, 0.02, 0.1), Color(0.08, 0.05, 0.18), 0.14, 1.0],
			],
			tree = Color(0.2, 0.55, 0.28),
			grass = [Color(0.26, 0.62, 0.3), Color(0.45, 0.78, 0.32), Color(0.85, 0.82, 0.35)],
			saturation = 1.18, contrast = 1.1, glow = 0.6, ssao = 1.0, ssil = false,
			fog_day = 0.004, fog_night = 0.03, vfog_day = 0.0, vfog_night = 0.0,
			vignette = 0.2, grain = 0.0, outline = 1.0,
			shadow_tint = Color(0.85, 0.85, 1.05), high_tint = Color(1, 1, 1),
			lantern = Color(1.0, 0.55, 0.25), lantern_e = 3.0, clouds = 0.9, cloud_col = Color(1, 1, 1),
		},
	}

# ---------------------------------------------------------------- 地面
func _noise_tex(freq: float, size := 512) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.frequency = freq
	n.fractal_octaves = 4
	var t := NoiseTexture2D.new()
	t.width = size
	t.height = size
	t.seamless = true
	t.noise = n
	return t

func _ground() -> void:
	var gm: MeshInstance3D = null
	for c in demo.get_children():
		if c is StaticBody3D and c.get_child_count() > 0 and c.get_child(0) is MeshInstance3D:
			gm = c.get_child(0)
			break
	var pm := PlaneMesh.new()
	pm.size = Vector2(160, 160)
	pm.subdivide_width = 1
	gm.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = load("res://tools/look/ground.gdshader")
	var g: Array = cfg.grass
	sm.set_shader_parameter("grass_a", g[0])
	sm.set_shader_parameter("grass_b", g[1])
	sm.set_shader_parameter("grass_dry", g[2])
	sm.set_shader_parameter("noise", _noise_tex(0.008))
	var segs := PackedVector4Array(PATHS)
	sm.set_shader_parameter("paths", segs)
	sm.set_shader_parameter("path_count", PATHS.size())
	gm.material_override = sm

func _path_dist(p: Vector2) -> float:
	var best := 1e9
	for s: Vector4 in PATHS:
		var a := Vector2(s.x, s.y)
		var b := Vector2(s.z, s.w)
		var ab := b - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0, 1)
		best = minf(best, p.distance_to(a + ab * t))
	return best

# ---------------------------------------------------------------- 草叢
func _tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for b in 7:
		var ang := rng.randf() * TAU
		var r := rng.randf() * 0.12
		var base := Vector3(cos(ang) * r, 0, sin(ang) * r)
		var side := Vector3(cos(ang + PI / 2), 0, sin(ang + PI / 2)) * 0.035
		var h := rng.randf_range(0.55, 1.0)
		var lean := Vector3(cos(ang), 0, sin(ang)) * rng.randf_range(0.05, 0.2)
		var tip := base + Vector3(0, h, 0) + lean
		var n := side.cross(tip - base).normalized()
		if n.y < 0: n = -n
		for v in [[base - side, 0.0], [base + side, 0.0], [tip, 1.0]]:
			st.set_normal(n.lerp(Vector3.UP, 0.6).normalized())
			st.set_uv(Vector2(0, v[1]))
			st.add_vertex(v[0])
	return st.commit()

func _grass() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _tuft_mesh()
	var xf: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 26000:
		var p := Vector2(rng.randf_range(-30, 30), rng.randf_range(-26, 24))
		if _path_dist(p) < 0.9: continue
		if p.x > -10.3 and p.x < -3.7 and p.y > -2.2 and p.y < 2.2: continue
		if p.x > -6 and p.x < 6 and p.y > -17 and p.y < -10.5: continue  # 穀倉、筒倉
		if p.distance_to(Vector2(-15, -12)) < 2.5: continue
		var s := rng.randf_range(0.22, 0.42) * (1.4 if absf(p.x) > 14 or p.y < -12 or p.y > 11 else 1.0)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s * 1.4, s, s * 1.4))
		xf.append(Transform3D(b, Vector3(p.x, 0, p.y)))
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm := ShaderMaterial.new()
	sm.shader = load("res://tools/look/grass.gdshader")
	var g: Array = cfg.grass
	sm.set_shader_parameter("grass_a", g[0])
	sm.set_shader_parameter("grass_b", g[1])
	sm.set_shader_parameter("grass_dry", g[2])
	sm.set_shader_parameter("noise", _noise_tex(0.008))
	mi.material_override = sm
	add_child(mi)

# ---------------------------------------------------------------- 樹林邊界、道具
func _place(path: String, pos: Vector3, height: float, rot := -1.0) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var n: Node3D = (load(path) as PackedScene).instantiate()
	add_child(n)
	n.position = pos
	n.rotation.y = randf() * TAU if rot < 0 else deg_to_rad(rot)
	var box := FarmMesh.local_aabb(n)
	if box.size.y > 0.001 and height > 0:
		n.scale = Vector3.ONE * (height / box.size.y)
	return n

func _treeline() -> void:
	seed(5)
	var kinds := ["tree_pineRoundA", "tree_pineRoundC", "tree_pineRoundE", "tree_oak", "tree_default", "tree_fat",
			"tree_pineTallA_detailed", "tree_pineTallC_detailed", "tree_detailed"]
	if style == "gloom":
		kinds = ["tree_pineTallA_detailed", "tree_pineTallB_detailed", "tree_pineTallD_detailed", "tree_oak_dark",
				"tree_default_dark", "tree_detailed_dark", "tree_pineRoundE", "tree_thin_dark"]
	for ring in 3:
		var count := 46 + ring * 20
		for i in count:
			var a := TAU * i / count + randf() * 0.1
			var r := 28.0 + ring * 7.0 + randf() * 5.0
			var p := Vector3(cos(a) * r * 1.15, 0, sin(a) * r)
			var t := _place(K + kinds[randi() % kinds.size()] + ".glb", p, randf_range(6.0, 10.0) + ring * 1.5)
			_tint(t, cfg.tree, 0.55 + ring * 0.1)
	# 邊界的灌木
	for i in 60:
		var a := randf() * TAU
		var r := randf_range(19.0, 24.0)
		_tint(_place(K + ["plant_bushLarge", "plant_bushDetailed", "plant_bush", "plant_bushLargeTriangle"][i % 4] + ".glb",
				Vector3(cos(a) * r * 1.15, 0, sin(a) * r), randf_range(0.9, 1.8)), cfg.tree, 0.4)

func _props() -> void:
	seed(9)
	# 石頭、樹樁、蘑菇、花
	var spots := 0
	while spots < 70:
		var p := Vector2(randf_range(-20, 20), randf_range(-18, 17))
		if _path_dist(p) < 1.2: continue
		if absf(p.x) < 13 and p.y > -11 and p.y < 8: continue
		spots += 1
		var pos := Vector3(p.x, 0, p.y)
		match spots % 7:
			0, 1: _tint(_place(K + ["rock_smallA", "rock_smallC", "rock_smallE", "rock_largeA"][randi() % 4] + ".glb", pos, randf_range(0.25, 0.7)), Color(0.5, 0.47, 0.42), 0.6)
			2: _tint(_place(K + ["stump_old", "stump_roundDetailed", "log"][randi() % 3] + ".glb", pos, randf_range(0.4, 0.7)), cfg.tree, 0.5)
			3: _place(K + ["mushroom_redGroup", "mushroom_tanGroup", "mushroom_redTall"][randi() % 3] + ".glb", pos, randf_range(0.25, 0.45))
			_: for k in 5:
				_place(K + ["flower_yellowA", "flower_redA", "flower_purpleB", "flower_yellowC", "flower_redC"][randi() % 5] + ".glb",
					pos + Vector3(randf_range(-0.8, 0.8), 0, randf_range(-0.8, 0.8)), randf_range(0.25, 0.4))
	# 穀倉旁邊的木頭、木桶、南瓜
	_tint(_place(K + "log_stackLarge.glb", Vector3(-7.2, 0, -12.5), 1.1, 90), cfg.tree, 0.5)
	_place(P + "farm_barrel.glb", Vector3(0.2, 0, -10.8), 0.9)
	_place(P + "farm_barrel.glb", Vector3(0.9, 0, -11.3), 0.9)
	_place(K + "crop_pumpkin.glb", Vector3(-5.8, 0, -10.4), 0.5)
	_place(K + "crop_pumpkin.glb", Vector3(-6.4, 0, -10.0), 0.4)
	_place(P + "farm_sign.glb", Vector3(-3.6, 0, 6.5), 1.2, 160)

## Kenney 素材偏藍綠、很亮，跟農場不合：照材質名稱重新上色
func _tint(n: Node3D, col: Color, amt: float) -> void:
	if n == null:
		return
	var v := randf_range(0.82, 1.15)
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var src := m.get_active_material(i) as StandardMaterial3D
			if src == null:
				continue
			var nm := src.resource_name.to_lower()
			var target: Color
			if "leaf" in nm or "grass" in nm or "plant" in nm:
				target = col * v * lerpf(1.0, 0.75, amt - 0.5)
			elif "wood" in nm or "bark" in nm:
				target = Color(0.34, 0.24, 0.17) * v
			elif "stone" in nm or "rock" in nm:
				target = Color(0.5, 0.48, 0.44) * v
			else:
				continue
			var key := "%s|%s" % [nm, target.to_html()]
			if not _tint_cache.has(key):
				var mat := src.duplicate() as StandardMaterial3D
				mat.albedo_color = target
				mat.roughness = 0.95
				_tint_cache[key] = mat
			m.set_surface_override_material(i, _tint_cache[key])

var _tint_cache := {}

# ---------------------------------------------------------------- 燈籠
func _lanterns() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.3, 0.2, 0.14)
	wood.roughness = 0.9
	for p in [Vector3(-1.6, 0, -10.2), Vector3(5.8, 0, -1.6), Vector3(-3.8, 0, 4.6), Vector3(-9.2, 0, 6.0), Vector3(12.2, 0, 0.8)]:
		var root := Node3D.new()
		root.position = p
		add_child(root)
		var post_m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.12, 2.1, 0.12)
		post_m.mesh = bm
		post_m.position.y = 1.05
		post_m.material_override = wood
		root.add_child(post_m)
		var arm := MeshInstance3D.new()
		var am := BoxMesh.new()
		am.size = Vector3(0.5, 0.08, 0.08)
		arm.mesh = am
		arm.position = Vector3(0.22, 2.0, 0)
		arm.material_override = wood
		root.add_child(arm)
		var lamp := MeshInstance3D.new()
		var lm := CylinderMesh.new()
		lm.top_radius = 0.1
		lm.bottom_radius = 0.13
		lm.height = 0.28
		lamp.mesh = lm
		lamp.position = Vector3(0.42, 1.78, 0)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1, 0.85, 0.6)
		mat.emission_enabled = true
		mat.emission = cfg.lantern
		lamp.material_override = mat
		root.add_child(lamp)
		lantern_mats.append(mat)
		var l := OmniLight3D.new()
		l.light_color = cfg.lantern
		l.omni_range = 7.5
		l.omni_attenuation = 1.4
		l.position = Vector3(0.42, 1.6, 0)
		l.shadow_enabled = true
		root.add_child(l)
		lanterns.append(l)

# ---------------------------------------------------------------- 天空、環境
func _sky() -> void:
	sky_shader = ShaderMaterial.new()
	sky_shader.shader = load("res://tools/look/sky.gdshader")
	sky_shader.set_shader_parameter("noise", _noise_tex(0.006, 1024))
	sky_shader.set_shader_parameter("cloud_amount", cfg.clouds)
	sky_shader.set_shader_parameter("cloud_color", cfg.cloud_col)
	env.sky.sky_material = sky_shader

func _env() -> void:
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_AGX if style != "toon" else Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = cfg.ssao
	env.ssao_power = 1.6
	env.ssil_enabled = cfg.ssil
	env.glow_enabled = true
	env.glow_intensity = cfg.glow
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 0.9
	env.adjustment_enabled = true
	env.adjustment_saturation = cfg.saturation
	env.adjustment_contrast = cfg.contrast
	env.fog_enabled = true
	env.fog_sky_affect = 0.15
	env.volumetric_fog_enabled = cfg.vfog_night > 0
	env.volumetric_fog_length = 40
	env.volumetric_fog_detail_spread = 2.0
	env.volumetric_fog_ambient_inject = 0.4
	sun.shadow_blur = 1.5
	sun.light_angular_distance = 1.5
	sun.directional_shadow_max_distance = 45
	if cfg.vfog_night > 0:
		# 低處的霧：只在地面附近
		var fv := FogVolume.new()
		fv.size = Vector3(90, 2.5, 90)
		fv.position.y = 0.6
		fv.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
		var fm := FogMaterial.new()
		fm.density = 0.0
		fm.edge_fade = 0.6
		fv.material = fm
		fv.name = "GroundMist"
		add_child(fv)

func _post() -> void:
	var cam_parent := Node3D.new()
	add_child(cam_parent)
	post = ShaderMaterial.new()
	post.shader = load("res://tools/look/post.gdshader")
	post.set_shader_parameter("vignette", cfg.vignette)
	post.set_shader_parameter("grain", cfg.grain)
	post.set_shader_parameter("outline", cfg.outline)
	post.set_shader_parameter("shadow_tint", cfg.shadow_tint)
	post.set_shader_parameter("high_tint", cfg.high_tint)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2, 2)
	q.mesh = qm
	q.material_override = post
	q.extra_cull_margin = 16384
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.name = "PostQuad"
	add_child(q)

# ---------------------------------------------------------------- 每格
func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var q: Node3D = get_node_or_null("PostQuad")
	if cam and q:
		q.global_transform = cam.global_transform.translated_local(Vector3(0, 0, -1))
	var st := FarmState.find(self)
	if st and st.clock:
		var h: float = st.clock.minutes / 60.0
		apply(h)
		if farm_sky.has_method("_update_tension"):
			farm_sky._update_tension(h)

func apply(h: float) -> void:
	var a: Array = keys[0]
	var b: Array = keys[keys.size() - 1]
	if h <= keys[0][0]:
		b = a
	for i in keys.size() - 1:
		if h >= keys[i][0] and h <= keys[i + 1][0]:
			a = keys[i]
			b = keys[i + 1]
			break
	var t: float = 0.0 if a == b else (h - a[0]) / (b[0] - a[0])
	var tint: Color = farm_sky.tint
	var ta: float = farm_sky.tint_amount
	var sun_col: Color = (a[1] as Color).lerp(b[1], t).lerp(tint, ta * 0.6)
	var top: Color = (a[3] as Color).lerp(b[3], t).lerp(tint * 0.5, ta)
	var hor: Color = (a[4] as Color).lerp(b[4], t).lerp(tint, ta)
	var night: float = lerpf(a[6], b[6], t)
	sun.light_color = sun_col
	sun.light_energy = lerpf(a[2], b[2], t)
	var day_t := clampf((h - 6.0) / 12.5, 0.0, 1.0)
	var elev := sin(day_t * PI) * 55.0 + 8.0
	var yaw := lerpf(-110.0, 110.0, day_t)
	if h > 19.5:
		elev = 38.0
		yaw = 150.0
	sun.rotation_degrees = Vector3(-elev, yaw, 0)
	sky_shader.set_shader_parameter("top_color", top)
	sky_shader.set_shader_parameter("horizon_color", hor)
	sky_shader.set_shader_parameter("night", night)
	env.ambient_light_color = top.lerp(hor, 0.55).lerp(Color(0.85, 0.85, 0.85), 0.25)
	env.ambient_light_energy = lerpf(a[5], b[5], t)
	env.fog_light_color = hor.lerp(top, 0.3)
	env.fog_density = lerpf(cfg.fog_day, cfg.fog_night, night)
	if env.volumetric_fog_enabled:
		env.volumetric_fog_density = lerpf(cfg.vfog_day, cfg.vfog_night, night)
		env.volumetric_fog_albedo = hor.lerp(Color(0.6, 0.65, 0.7), 0.5)
		var fv: FogVolume = get_node_or_null("GroundMist")
		if fv:
			(fv.material as FogMaterial).density = lerpf(0.02, 0.25, night)
			(fv.material as FogMaterial).albedo = Color(0.7, 0.75, 0.8)
	var on := clampf((night - 0.15) / 0.5, 0.0, 1.0)
	for i in lanterns.size():
		var flick := 1.0 + sin(Time.get_ticks_msec() * 0.011 + i * 3.1) * 0.04
		lanterns[i].light_energy = cfg.lantern_e * on * flick
		lanterns[i].visible = on > 0.01
		lantern_mats[i].emission_energy_multiplier = lerpf(0.2, 6.0, on)
	post.set_shader_parameter("night", night)
