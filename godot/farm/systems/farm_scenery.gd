## 農場的景：有顏色變化的地面和泥土小路、隨風擺動的草叢、外圍樹林、
## 石頭／樹樁／蘑菇／花，還有晚上會亮的燈籠。
## 擺放的位置（路、田、要空出來的地方、燈籠）由使用的場景設定，然後呼叫 build()。
class_name FarmScenery
extends Node3D

const P := "res://assets/farm/"
const K := "res://assets/kenney_nature/"

## 地面的 MeshInstance3D（會換成大一點的平面和地面材質）
var ground: MeshInstance3D
## 泥土小路：每段 Vector4(起點 x, 起點 z, 終點 x, 終點 z)
var paths: Array[Vector4] = []
## 田下面的土：Rect2(左上 x, 左上 z, 寬, 深)
var soil_rects: Array[Rect2] = []
## 建築前的泥地：Vector3(x, z, 半徑)
var dirt_spots: Array[Vector3] = []
## 不長草、不放道具的地方（建築、動物圈裡面也可以放）
var keep_clear: Array[Rect2] = []
## 草和道具的範圍
var area := Rect2(-30, -26, 60, 50)
## 內圈（田、動物圈那一帶）不放樹林和大道具
var inner := Rect2(-13, -11, 26, 19)
## 燈籠：Vector3(x, 0, z)，臂朝 +x
var lantern_spots: Array[Vector3] = []
@export var grass_count := 26000
@export var grass_colors: Array[Color] = [Color(0.32, 0.6, 0.24), Color(0.5, 0.72, 0.3), Color(0.78, 0.76, 0.38)]
@export var tree_color := Color(0.28, 0.5, 0.2)
@export var lantern_color := Color(1.0, 0.68, 0.35)
@export var lantern_energy := 2.8

var lanterns: Array[OmniLight3D] = []
var _lantern_mats: Array[StandardMaterial3D] = []
var _noise: NoiseTexture2D
var _tint_cache := {}
var _rng := RandomNumberGenerator.new()

func build(seed_value := 5) -> void:
	_rng.seed = seed_value
	_noise = _noise_tex(0.008, 512)
	if ground:
		_ground()
	_grass()
	_treeline()
	_props()
	_lanterns()

func _noise_tex(freq: float, size: int) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.frequency = freq
	n.fractal_octaves = 4
	var t := NoiseTexture2D.new()
	t.width = size
	t.height = size
	t.seamless = true
	t.noise = n
	return t

func _grass_params(sm: ShaderMaterial) -> void:
	sm.set_shader_parameter("grass_a", grass_colors[0])
	sm.set_shader_parameter("grass_b", grass_colors[1])
	sm.set_shader_parameter("grass_dry", grass_colors[2])
	sm.set_shader_parameter("noise", _noise)

# ---------------------------------------------------------------- 地面
func _ground() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(160, 160)
	ground.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = load("res://farm/systems/look/ground.gdshader")
	_grass_params(sm)
	var segs := PackedVector4Array()
	for s in paths.slice(0, 16):
		segs.append(s)
	sm.set_shader_parameter("paths", segs)
	sm.set_shader_parameter("path_count", segs.size())
	var soil := PackedVector4Array()
	for r in soil_rects.slice(0, 4):
		soil.append(Vector4(r.get_center().x, r.get_center().y, r.size.x / 2, r.size.y / 2))
	sm.set_shader_parameter("soil_rects", soil)
	sm.set_shader_parameter("soil_count", soil.size())
	var dirt := PackedVector4Array()
	for d in dirt_spots.slice(0, 4):
		dirt.append(Vector4(d.x, d.y, d.z, 0))
	sm.set_shader_parameter("dirt_spots", dirt)
	sm.set_shader_parameter("dirt_count", dirt.size())
	ground.material_override = sm

func path_dist(p: Vector2) -> float:
	var best := 1e9
	for s in paths:
		var a := Vector2(s.x, s.y)
		var b := Vector2(s.z, s.w)
		var ab := b - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0, 1)
		best = minf(best, p.distance_to(a + ab * t))
	return best

func _blocked(p: Vector2, margin := 0.0) -> bool:
	for r in soil_rects:
		if r.grow(margin + 0.2).has_point(p):
			return true
	for r in keep_clear:
		if r.grow(margin).has_point(p):
			return true
	return false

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
		var tip := base + Vector3(0, h, 0) + Vector3(cos(ang), 0, sin(ang)) * rng.randf_range(0.05, 0.2)
		var n := side.cross(tip - base).normalized()
		if n.y < 0:
			n = -n
		for v in [[base - side, 0.0], [base + side, 0.0], [tip, 1.0]]:
			st.set_normal(n.lerp(Vector3.UP, 0.6).normalized())
			st.set_uv(Vector2(0, v[1]))
			st.add_vertex(v[0])
	return st.commit()

func _grass() -> void:
	var xf: Array[Transform3D] = []
	for i in grass_count:
		var p := Vector2(_rng.randf_range(area.position.x, area.end.x), _rng.randf_range(area.position.y, area.end.y))
		if path_dist(p) < 0.9 or _blocked(p):
			continue
		var big := not inner.has_point(p)
		var s := _rng.randf_range(0.22, 0.42) * (1.4 if big else 1.0)
		var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s * 1.4, s, s * 1.4))
		xf.append(Transform3D(b, Vector3(p.x, 0, p.y)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _tuft_mesh()
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	var mi := MultiMeshInstance3D.new()
	mi.name = "Grass"
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm := ShaderMaterial.new()
	sm.shader = load("res://farm/systems/look/grass.gdshader")
	_grass_params(sm)
	mi.material_override = sm
	add_child(mi)

# ---------------------------------------------------------------- 樹林、道具
func _place(path: String, pos: Vector3, height: float, rot := -1.0) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var n: Node3D = (load(path) as PackedScene).instantiate()
	add_child(n)
	n.position = pos
	n.rotation.y = _rng.randf() * TAU if rot < 0 else deg_to_rad(rot)
	var box := FarmMesh.local_aabb(n)
	if box.size.y > 0.001 and height > 0:
		n.scale = Vector3.ONE * (height / box.size.y)
	return n

## Kenney 素材偏藍綠、很亮，跟農場不合：照材質名稱重新上色
func _tint(n: Node3D, darken := 0.0) -> void:
	if n == null:
		return
	var v := _rng.randf_range(0.82, 1.15)
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var src := m.get_active_material(i) as StandardMaterial3D
			if src == null:
				continue
			var nm := src.resource_name.to_lower()
			var target: Color
			if "leaf" in nm or "grass" in nm or "plant" in nm:
				target = tree_color * v * (1.0 - darken)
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

func _treeline() -> void:
	var kinds := ["tree_pineRoundA", "tree_pineRoundC", "tree_pineRoundE", "tree_oak", "tree_default", "tree_fat",
			"tree_pineTallA_detailed", "tree_pineTallC_detailed", "tree_detailed"]
	var c := area.get_center()
	for ring in 3:
		var count := 46 + ring * 20
		for i in count:
			var a := TAU * i / count + _rng.randf() * 0.1
			var r := 28.0 + ring * 7.0 + _rng.randf() * 5.0
			var p := Vector3(c.x + cos(a) * r * 1.15, 0, c.y + sin(a) * r)
			var tree := _place(K + kinds[_rng.randi() % kinds.size()] + ".glb", p, _rng.randf_range(6.0, 10.0) + ring * 1.5)
			_tint(tree, ring * 0.12)
			if tree:
				FarmMesh.add_solid(tree, 0.85, 0.45)   # 樹幹擋人
	for i in 60:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(20.0, 26.0)
		_tint(_place(K + ["plant_bushLarge", "plant_bushDetailed", "plant_bush", "plant_bushLargeTriangle"][i % 4] + ".glb",
				Vector3(c.x + cos(a) * r * 1.15, 0, c.y + sin(a) * r), _rng.randf_range(0.9, 1.8)))

func _props() -> void:
	var spots := 0
	var tries := 0
	while spots < 70 and tries < 2000:
		tries += 1
		var p := Vector2(_rng.randf_range(-20, 20), _rng.randf_range(-18, 17)) + area.get_center()
		if path_dist(p) < 1.2 or _blocked(p, 0.8) or inner.has_point(p):
			continue
		spots += 1
		var pos := Vector3(p.x, 0, p.y)
		match spots % 7:
			0, 1:
				_tint(_place(K + ["rock_smallA", "rock_smallC", "rock_smallE", "rock_largeA"][_rng.randi() % 4] + ".glb", pos, _rng.randf_range(0.25, 0.7)))
			2:
				_tint(_place(K + ["stump_old", "stump_roundDetailed", "log"][_rng.randi() % 3] + ".glb", pos, _rng.randf_range(0.4, 0.7)))
			3:
				_place(K + ["mushroom_redGroup", "mushroom_tanGroup", "mushroom_redTall"][_rng.randi() % 3] + ".glb", pos, _rng.randf_range(0.25, 0.45))
			_:
				for k in 5:
					_place(K + ["flower_yellowA", "flower_redA", "flower_purpleB", "flower_yellowC", "flower_redC"][_rng.randi() % 5] + ".glb",
						pos + Vector3(_rng.randf_range(-0.8, 0.8), 0, _rng.randf_range(-0.8, 0.8)), _rng.randf_range(0.25, 0.4))

## 在指定位置放一個道具（場景自己決定要放什麼）
func prop(path: String, pos: Vector3, height: float, rot := -1.0, recolor := false) -> Node3D:
	var n := _place(path, pos, height, rot)
	if recolor:
		_tint(n)
	return n

# ---------------------------------------------------------------- 燈籠
func _lanterns() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.3, 0.2, 0.14)
	wood.roughness = 0.9
	for p in lantern_spots:
		var root := Node3D.new()
		root.name = "Lantern"
		root.position = p
		add_child(root)
		var post := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.12, 2.1, 0.12)
		post.mesh = bm
		post.position.y = 1.05
		post.material_override = wood
		root.add_child(post)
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
		mat.emission = lantern_color
		lamp.material_override = mat
		root.add_child(lamp)
		_lantern_mats.append(mat)
		var l := OmniLight3D.new()
		l.light_color = lantern_color
		l.omni_range = 7.5
		l.omni_attenuation = 1.4
		l.position = Vector3(0.42, 1.6, 0)
		l.shadow_enabled = true
		l.visible = false
		root.add_child(l)
		lanterns.append(l)
		var solid := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.12
		cyl.height = 2.1
		col.shape = cyl
		col.position.y = 1.05
		solid.add_child(col)
		root.add_child(solid)

func _process(_delta: float) -> void:
	if lanterns.is_empty():
		return
	var night := 0.0
	var sky := get_tree().get_first_node_in_group("farm_sky")
	if sky:
		night = maxf(sky.night, sky.extra_tension)
	var on := clampf((night - 0.15) / 0.5, 0.0, 1.0)
	var ms := Time.get_ticks_msec()
	for i in lanterns.size():
		var flick := 1.0 + sin(ms * 0.011 + i * 3.1) * 0.04 + sin(ms * 0.023 + i) * 0.03
		lanterns[i].light_energy = lantern_energy * on * flick
		lanterns[i].visible = on > 0.01
		_lantern_mats[i].emission_energy_multiplier = lerpf(0.2, 6.0, on)
