# 河谷世界：地形、水、樹、草地、天空與光影（單位：公尺）
class_name World
extends Node3D

const WS := 240.0
const RES := 200
const HALF := 100.0
const WATER := -0.8

var trees: Array = []          # [{x, z, r}]
var terrain: MeshInstance3D
var water: MeshInstance3D
var grass_mat: ShaderMaterial
var env: Environment
var sky_mat: ProceduralSkyMaterial
var sun: DirectionalLight3D
var clouds: Array = []
var area_props: Node3D
var _seed := 20261216

static func smooth(a: float, b: float, x: float) -> float:
	var t = clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

static func riv_z(x: float) -> float:
	return sin(x * 0.025) * 16.0 + sin(x * 0.061 + 1.0) * 5.0

static func river_d(x: float, z: float) -> float:
	return absf(z - riv_z(x))

static func h_at(x: float, z: float) -> float:
	var h = 1.1 + sin(x * 0.045) * 0.9 + cos(z * 0.05) * 0.8 + sin((x + z) * 0.09) * 0.35 + sin(x * 0.17 + z * 0.13) * 0.15
	var bank = smooth(4.0, 11.0, river_d(x, z))
	h = h * bank + (-2.2) * (1.0 - bank)
	var r = maxf(absf(x), absf(z))
	if r > 78.0:
		h += minf((r - 78.0) * (r - 78.0) * 0.012, 22.0)
	return h

static func ground_y(x: float, z: float) -> float:
	return maxf(h_at(x, z), WATER - 0.5)

func rng() -> float:
	_seed = (_seed * 16807) % 2147483647
	return float(_seed - 1) / 2147483646.0

func build() -> void:
	_build_env()
	_build_terrain()
	_build_water()
	_build_mountains()
	_build_trees()
	_build_rocks()
	_build_props()
	_build_grass()
	_build_flowers_reeds()
	_build_clouds()
	area_props = Node3D.new()
	add_child(area_props)

func _build_env() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky = Sky.new()
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sun_angle_max = 30
	sky_mat.sun_curve = 0.1
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.05
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6
	env.ssil_enabled = false
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 70.0
	env.fog_depth_end = 260.0
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.05
	var we = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_energy = 1.35
	sun.light_color = Color("fff0d6")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_blur = 1.2
	sun.rotation_degrees = Vector3(-48, 32, 0)
	add_child(sun)

func set_quality(hq: bool) -> void:
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0 if hq else 45.0
	env.ssao_enabled = hq
	env.glow_enabled = hq
	if grass_mm_inst:
		grass_mm_inst.multimesh.visible_instance_count = -1 if hq else int(grass_mm_inst.multimesh.instance_count * 0.4)

func _build_terrain() -> void:
	terrain = MeshInstance3D.new()
	terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(terrain)

func _terrain_mesh(A: Dictionary) -> ArrayMesh:
	var n = RES + 1
	var verts = PackedVector3Array(); verts.resize(n * n)
	var norms = PackedVector3Array(); norms.resize(n * n)
	var cols = PackedColorArray(); cols.resize(n * n)
	var isl: bool = A.d == "island"
	var g1: Color = A.grass
	var g2: Color = A.grass2
	var sand = Color("f0dcaa") if isl else Color("b9a77a")
	var mud = Color("6e5f45")
	var rockc = Color("7a8a6a")
	var step = WS / RES
	for iz in n:
		for ix in n:
			var x = -WS / 2 + ix * step
			var z = -WS / 2 + iz * step
			var y = h_at(x, z)
			var i = iz * n + ix
			verts[i] = Vector3(x, y, z)
			var e = 0.5
			norms[i] = Vector3(h_at(x - e, z) - h_at(x + e, z), 2.0 * e, h_at(x, z - e) - h_at(x, z + e)).normalized()
			var nz = (sin(x * 0.21 + z * 0.07) + sin(z * 0.17 - x * 0.11)) * 0.25 + 0.5
			var c = g1.lerp(g2, nz)
			if isl:
				c = c.lerp(sand, 0.75)
			c = c.lerp(sand, 1.0 - smooth(5.0, 9.0, river_d(x, z)))
			if y < WATER - 0.2:
				c = mud
			if y > 6.0:
				c = c.lerp(rockc, smooth(6.0, 14.0, y))
			cols[i] = c
	var idx = PackedInt32Array(); idx.resize(RES * RES * 6)
	var k = 0
	for iz in RES:
		for ix in RES:
			var a = iz * n + ix
			var b = a + 1
			var c2 = a + n
			var d = c2 + 1
			idx[k] = a; idx[k + 1] = b; idx[k + 2] = c2
			idx[k + 3] = b; idx[k + 4] = d; idx[k + 5] = c2
			k += 6
	var arr = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, Cute.ground_mat())
	return mesh

func _build_water() -> void:
	var pm = PlaneMesh.new()
	pm.size = Vector2(WS, WS)
	pm.subdivide_width = 60
	pm.subdivide_depth = 60
	water = MeshInstance3D.new()
	water.mesh = pm
	water.position.y = WATER
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh = Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 col : source_color = vec3(0.24, 0.58, 0.72);
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(w.x * 0.6 + TIME * 1.5) * 0.05 + cos(w.z * 1.3 + TIME) * 0.035;
}
void fragment() {
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float rip = sin(w.x * 2.1 + TIME * 2.0) * sin(w.z * 1.7 - TIME * 1.4);
	NORMAL = normalize(NORMAL + vec3(rip * 0.08, 0.0, rip * 0.06));
	ALBEDO = col;
	ALPHA = 0.82;
	ROUGHNESS = 0.06;
	METALLIC = 0.15;
	SPECULAR = 0.7;
}
"""
	var m = ShaderMaterial.new()
	m.shader = sh
	water.material_override = m
	add_child(water)

func _build_mountains() -> void:
	var mat = Models.mat(Color("7fa58a"), {rough=1.0})
	for i in 46:
		var a = float(i) / 46.0 * TAU + rng() * 0.1
		var r = 240.0 + rng() * 80.0
		var hh = 18.0 + rng() * 30.0
		var cm = CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 40.0 + rng() * 40.0
		cm.height = hh
		cm.radial_segments = 7
		cm.rings = 1
		var m = Models.mi(cm, mat, Vector3.ONE, Vector3(cos(a) * r, hh / 2 - 6, sin(a) * r), false)
		m.rotation.y = rng() * 3
		add_child(m)

func _mm(mesh: Mesh, count: int, colors := false) -> MultiMeshInstance3D:
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.mesh = mesh
	mm.instance_count = count
	var inst = MultiMeshInstance3D.new()
	inst.multimesh = mm
	add_child(inst)
	return inst

var leaf_mms: Array = []       # [[MultiMesh, 種類]]
var bush_mm: MultiMesh
var petal_mm: MultiMesh
var grass_mm_inst: MultiMeshInstance3D

func _place_ok(x: float, z: float) -> bool:
	return river_d(x, z) >= 9 and Vector2(x, z - riv_z(0) - 14).length() >= 10

func _build_trees() -> void:
	var trunk_mesh := Cute.trunk(Color("7a5034"))
	trunk_mesh.surface_set_material(0, Cute.foliage_mat(0.0, 1.2, 0.0, Color(1, 1, 1)))
	var round_mesh := Cute.round_canopy()
	round_mesh.surface_set_material(0, Cute.foliage_mat(-1.0, 1.6, 0.06))
	var cone_mesh := Cute.cone_canopy()
	cone_mesh.surface_set_material(0, Cute.foliage_mat(-0.6, 2.2, 0.04))
	var spots: Array = []
	var k := 0
	while spots.size() < 160 and k < 6000:
		k += 1
		var x := rng() * 180 - 90
		var z := rng() * 180 - 90
		if not _place_ok(x, z):
			continue
		var close := false
		for sp in spots:
			if Vector2(sp[0] - x, sp[1] - z).length() < 4.0:
				close = true
				break
		if close:
			continue
		spots.append([x, z, 0.85 + rng() * 0.6, 1 if rng() < 0.28 else 0])
	var rounds := spots.filter(func(t): return t[3] == 0)
	var cones := spots.filter(func(t): return t[3] == 1)
	var ti := _mm(trunk_mesh, spots.size())
	var ri := _mm(round_mesh, rounds.size(), true)
	var ci := _mm(cone_mesh, cones.size(), true)
	leaf_mms = [[ri.multimesh, 0], [ci.multimesh, 1]]
	var ir := 0
	var ic := 0
	for i in spots.size():
		var x: float = spots[i][0]
		var z: float = spots[i][1]
		var s: float = spots[i][2]
		var kind: int = spots[i][3]
		var y := h_at(x, z) - 0.1
		trees.append({x=x, z=z, r=0.42 * s})
		var th := 2.3 * s if kind == 0 else 1.2 * s
		var tb := Basis(Vector3.UP, rng() * 6).scaled(Vector3(s, th, s))
		ti.multimesh.set_instance_transform(i, Transform3D(tb, Vector3(x, y, z)))
		var lb := Basis(Vector3.UP, rng() * 6).scaled(Vector3.ONE * s * (1.25 if kind == 0 else 1.15))
		if kind == 0:
			ri.multimesh.set_instance_transform(ir, Transform3D(lb, Vector3(x, y + th + 1.0 * s, z)))
			ri.multimesh.set_instance_color(ir, Color.WHITE)
			ir += 1
		else:
			ci.multimesh.set_instance_transform(ic, Transform3D(lb, Vector3(x, y + th + 0.55 * s, z)))
			ci.multimesh.set_instance_color(ic, Color.WHITE)
			ic += 1
	# 灌木叢
	var bm := Cute.bush()
	bm.surface_set_material(0, Cute.foliage_mat(0.0, 1.0, 0.03))
	var bpos: Array = []
	k = 0
	while bpos.size() < 260 and k < 4000:
		k += 1
		var x := rng() * 180 - 90
		var z := rng() * 180 - 90
		if river_d(x, z) < 6.5 or Vector2(x, z - riv_z(0) - 14).length() < 6:
			continue
		bpos.append(Vector3(x, h_at(x, z) - 0.05, z))
	var bi := _mm(bm, bpos.size(), true)
	bush_mm = bi.multimesh
	for i in bpos.size():
		var s := 0.7 + rng() * 0.7
		bush_mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng() * 6).scaled(Vector3.ONE * s), bpos[i]))
		bush_mm.set_instance_color(i, Color.WHITE)

func _build_rocks() -> void:
	var pm := Cute.pebble()
	pm.surface_set_material(0, Cute.foliage_mat(-0.6, 0.6, 0.0, Color("a9a79c")))
	var ri := _mm(pm, 150)
	for i in 150:
		var x := rng() * 180 - 90
		var z := rng() * 180 - 90
		var s := 0.2 + pow(rng(), 2) * 1.2
		var b := Basis.from_euler(Vector3(rng() * 0.3, rng() * 6, rng() * 0.3)).scaled(Vector3.ONE * s)
		ri.multimesh.set_instance_transform(i, Transform3D(b, Vector3(x, h_at(x, z) + s * 0.1, z)))

# Kenney Nature Kit（CC0）的點綴物件：石頭、樹樁、圓木、蘑菇
const KN := "res://assets/kenney_nature/"
const PROPS := [
	["rock_largeB", 2.2, 1.1, 10], ["rock_largeC", 2.2, 1.1, 10], ["rock_largeD", 2.2, 1.1, 8],
	["rock_tallB", 2.0, 0.8, 6], ["rock_tallE", 2.0, 0.8, 6],
	["stone_largeA", 2.0, 0.9, 6], ["stone_largeC", 2.0, 0.9, 6],
	["stump_round", 2.4, 0.6, 12], ["stump_old", 2.4, 0.6, 10], ["stump_oldTall", 2.4, 0.6, 6],
	["log", 2.4, 0.0, 10], ["log_large", 2.4, 0.0, 6], ["log_stack", 2.4, 0.9, 4],
	["mushroom_red", 4.0, 0.0, 26], ["mushroom_redGroup", 4.0, 0.0, 20], ["mushroom_redTall", 4.0, 0.0, 12],
	["mushroom_tan", 4.0, 0.0, 18], ["mushroom_tanTall", 4.0, 0.0, 10],
]
var props_root: Node3D

func _place_prop(name: String, pos: Vector3, scl: float, rot: float) -> Node3D:
	var ps = load(KN + name + ".glb") as PackedScene
	if ps == null:
		return null
	var n = ps.instantiate() as Node3D
	n.position = pos
	n.rotation.y = rot
	n.scale = Vector3.ONE * scl
	props_root.add_child(n)
	return n

func _build_props() -> void:
	props_root = Node3D.new()
	add_child(props_root)
	if not DirAccess.dir_exists_absolute(KN):
		return
	for P in PROPS:
		for i in P[3]:
			for k in 12:
				var x := rng() * 176 - 88
				var z := rng() * 176 - 88
				if h_at(x, z) < WATER + 0.4 or absf(z - riv_z(x)) < 9:
					continue
				if Vector2(x - 6, z - (riv_z(6) + 17)).length() < 12:
					continue
				var sc: float = P[1] * (0.8 + rng() * 0.5)
				_place_prop(P[0], Vector3(x, h_at(x, z) - 0.05, z), sc, rng() * TAU)
				if P[2] > 0:
					trees.append({x=x, z=z, r=P[2] * sc / P[1]})
				break
	# 貨車旁邊的小營地
	var tx := 6.0
	var tz := riv_z(6) + 17.0
	var camp = [["tent_detailedOpen", 3.0, Vector2(-6.5, 4.5), 2.6, 1.6], ["campfire_stones", 2.2, Vector2(-3.2, 6.5), 0.0, 0.0],
		["log", 2.2, Vector2(-1.4, 7.4), 1.2, 0.0], ["log", 2.2, Vector2(-4.6, 8.2), 0.2, 0.0], ["sign", 2.4, Vector2(4.2, -3.2), 0.8, 0.0]]
	for c in camp:
		var x: float = tx + c[2].x
		var z: float = tz + c[2].y
		_place_prop(c[0], Vector3(x, h_at(x, z) - 0.05, z), c[1], c[3])
		if c[4] > 0:
			trees.append({x=x, z=z, r=c[4]})

func _build_grass() -> void:
	var clump := Cute.grass_clump(5)
	grass_mat = Cute.grass_mat()
	clump.surface_set_material(0, grass_mat)
	var GN := 36000
	var xs: Array = []
	var i := 0
	while xs.size() < GN and i < GN * 2:
		i += 1
		var x := rng() * 200 - 100
		var z := rng() * 200 - 100
		var h := h_at(x, z)
		if h < WATER + 0.15 or river_d(x, z) < 5:
			continue
		xs.append(Vector3(x, h - 0.02, z))
	grass_mm_inst = _mm(clump, xs.size())
	grass_mm_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for j in xs.size():
		var s := 0.8 + rng() * 0.7
		var b := Basis(Vector3.UP, rng() * TAU).scaled(Vector3(s, s * (0.75 + rng() * 0.6), s))
		grass_mm_inst.multimesh.set_instance_transform(j, Transform3D(b, xs[j]))

func _build_flowers_reeds() -> void:
	var pm := Cute.flower_petals()
	pm.surface_set_material(0, Cute.foliage_mat(-0.1, 0.1, 0.0))
	var cm := Cute.flower_center()
	cm.surface_set_material(0, Cute.foliage_mat(-0.3, 0.05, 0.0))
	var FC := [Color("fff36b"), Color.WHITE, Color("ff9cc0"), Color("c9a6ff"), Color("ffb066"), Color("8fd3ff")]
	var NF := 2600
	var pi := _mm(pm, NF, true)
	var ci := _mm(cm, NF)
	petal_mm = pi.multimesh
	for i in NF:
		var x := rng() * 190 - 95
		var z := rng() * 190 - 95
		var h := h_at(x, z)
		# 花會一叢一叢地長
		if i % 4 != 0 and i > 0:
			var p0: Vector3 = ci.multimesh.get_instance_transform(i - 1).origin
			if p0.y > -40:
				x = p0.x + rng() * 1.6 - 0.8
				z = p0.z + rng() * 1.6 - 0.8
				h = h_at(x, z)
		var ok := not (h < WATER + 0.2 or river_d(x, z) < 6)
		var s := 0.9 + rng() * 0.6
		var xf := Transform3D(Basis(Vector3.UP, rng() * 6).scaled(Vector3.ONE * s), Vector3(x, h + 0.3 * s, z) if ok else Vector3(0, -50, 0))
		pi.multimesh.set_instance_transform(i, xf)
		ci.multimesh.set_instance_transform(i, xf)
		pi.multimesh.set_instance_color(i, FC[(i / 4) % FC.size()])
	var rm := CylinderMesh.new()
	rm.top_radius = 0.02; rm.bottom_radius = 0.035; rm.height = 1.0; rm.radial_segments = 5; rm.rings = 1
	rm.material = Cute.foliage_mat(-0.5, 0.5, 0.05, Color("7fa548"), false)
	var tip := CylinderMesh.new()
	tip.top_radius = 0.05; tip.bottom_radius = 0.05; tip.height = 0.25; tip.radial_segments = 6; tip.rings = 1
	tip.material = Cute.foliage_mat(-0.2, 0.2, 0.0, Color("8a5a32"), false)
	var ri := _mm(rm, 1500)
	var tpi := _mm(tip, 1500)
	for i in 1500:
		var x := rng() * 200 - 100
		var side := -1.0 if rng() < 0.5 else 1.0
		var z := riv_z(x) + side * (4.5 + rng() * 3.5)
		var sy := 1.1 + rng() * 1.1
		var b := Basis.from_euler(Vector3(rng() * 0.2 - 0.1, 0, rng() * 0.2 - 0.1))
		var base := Vector3(x, h_at(x, z) - 0.1, z)
		ri.multimesh.set_instance_transform(i, Transform3D(b.scaled(Vector3(1, sy, 1)), base + b * Vector3(0, sy * 0.5, 0)))
		tpi.multimesh.set_instance_transform(i, Transform3D(b, base + b * Vector3(0, sy + 0.05, 0)) if i % 3 == 0 else Transform3D(Basis(), Vector3(0, -50, 0)))

func _build_clouds() -> void:
	var cm = Models.mat(Color(1, 1, 1), {rough=1.0, emit=Color(0.55, 0.55, 0.58)})
	for i in 18:
		var c = Node3D.new()
		for j in 5:
			var b = Models.mi(Models.SPHL, cm, Vector3(8 + rng() * 6, 3 + rng() * 2, 6 + rng() * 4), Vector3(j * 7 - 14, rng() * 3, rng() * 6), false)
			c.add_child(b)
		c.position = Vector3(rng() * 400 - 200, 70 + rng() * 25, rng() * 400 - 200)
		c.set_meta("v", 0.6 + rng() * 0.8)
		add_child(c)
		clouds.append(c)

func update(dt: float, focus: Vector3) -> void:
	for c in clouds:
		c.position.x += dt * float(c.get_meta("v"))
		if c.position.x > 250:
			c.position.x = -250

func apply_area(A: Dictionary) -> void:
	terrain.mesh = _terrain_mesh(A)
	var isl: bool = A.d == "island"
	var sky: Color = A.sky
	sky_mat.sky_top_color = sky.darkened(0.25)
	sky_mat.sky_horizon_color = sky.lerp(Color.WHITE, 0.55)
	sky_mat.ground_bottom_color = Color("3d5a32")
	sky_mat.ground_horizon_color = sky.lerp(Color.WHITE, 0.55)
	env.fog_light_color = sky.lerp(Color.WHITE, 0.5)
	(water.material_override as ShaderMaterial).set_shader_parameter("col", A.water)
	var rs = _seed
	_seed = 777 + D.AREAS.find(A) * 31
	var leaf: Color = Color("4fae5c") if isl else A.leaf
	leaf = leaf.lightened(0.12)
	for pair in leaf_mms:
		var mm: MultiMesh = pair[0]
		for i in mm.instance_count:
			var lc := leaf
			if pair[1] == 1:
				lc = lc.darkened(0.12)
				lc.h += 0.02
			lc.h = fposmod(lc.h + (rng() - 0.5) * 0.05, 1.0)
			lc.v = clampf(lc.v + (rng() - 0.5) * 0.14, 0, 1)
			if pair[1] == 0 and rng() < 0.08 and not isl:
				lc = Color("f2c94c") if rng() < 0.5 else Color("e98a5a")
			mm.set_instance_color(i, lc)
	for i in bush_mm.instance_count:
		var bc: Color = (A.grass2 as Color).lerp(leaf, 0.5)
		bc.v = clampf(bc.v + (rng() - 0.5) * 0.12, 0, 1)
		bush_mm.set_instance_color(i, bc)
	_seed = rs
	var g: Color = A.grass
	grass_mat.set_shader_parameter("tip_col", g.lightened(0.18))
	grass_mat.set_shader_parameter("base_col", (A.grass2 as Color).darkened(0.18))
	_area_props(A)

func _area_props(A: Dictionary) -> void:
	for c in area_props.get_children():
		c.queue_free()
	var cz = riv_z(0) + 14
	match A.d:
		"park":
			var wood = Models.mat(Color("8a5a32"))
			var iron = Models.mat(Color("3b3f45"), {metal=0.6, rough=0.4})
			for p in [Vector2(-6, cz + 6), Vector2(5, cz + 8), Vector2(14, cz - 2)]:
				var g = Node3D.new()
				g.position = Vector3(p.x, h_at(p.x, p.y), p.y)
				g.add_child(Models.box(2.2, 0.12, 0.6, wood, Vector3(0, 0.55, 0)))
				g.add_child(Models.box(2.2, 0.5, 0.1, wood, Vector3(0, 0.85, -0.3)))
				for k in [-1, 1]:
					g.add_child(Models.box(0.1, 0.55, 0.5, iron, Vector3(k, 0.27, 0)))
				area_props.add_child(g)
			for i in 8:
				var x = -30.0 + i * 9
				var z = riv_z(x) + 9
				var y = h_at(x, z)
				area_props.add_child(Models.cyl(0.08, 3.4, iron, Vector3(x, y + 1.7, z)))
				area_props.add_child(Models.sph(0.25, Models.mat(Color("fff6c0"), {emit=Color("fff0a0"), emit_e=2.0}), Vector3(x, y + 3.5, z)))
		"orchard":
			var fruit = Models.mat(Color("f39a2c"), {rough=0.5})
			var lf = Models.mat(Color("4a8a3a"))
			for r in 3:
				for i in 7:
					var x = -18.0 + i * 6 + r * 2
					var z = cz - 4 + r * 6
					if river_d(x, z) < 8:
						continue
					var y = h_at(x, z)
					var t = Node3D.new()
					t.position = Vector3(x, y, z)
					t.add_child(Models.cyl(0.15, 1.8, Models.mat(Color("7a5232")), Vector3(0, 0.9, 0)))
					var crown = Models.sph(1.3, lf, Vector3(0, 2.3, 0), true)
					t.add_child(crown)
					for f in 6:
						var a = f * 1.05
						t.add_child(Models.sph(0.16, fruit, Vector3(cos(a) * 1.1, 1.9 + (f % 2) * 0.6, sin(a) * 1.1), true))
					area_props.add_child(t)
		"mangrove":
			var root = Models.mat(Color("5a4630"))
			var crownm = Models.mat(Color("2a6a3a"))
			for i in 24:
				var x = -60.0 + i * 5
				var z = riv_z(x) + (-6.0 if i % 2 else 6.0)
				var g = Node3D.new()
				g.position = Vector3(x, WATER, z)
				for j in 5:
					var r = Models.cyl(0.06, 1.8, root, Vector3(cos(j * 1.3) * 0.5, 0.4, sin(j * 1.3) * 0.5))
					r.rotation = Vector3(sin(j * 1.3) * 0.5, 0, -cos(j * 1.3) * 0.5)
					g.add_child(r)
				var c = Models.sph(1.4, crownm, Vector3(0, 2.0, 0), true)
				c.scale.y = 0.9
				g.add_child(c)
				area_props.add_child(g)
		"island":
			for i in 14:
				var x = -40.0 + i * 6
				var z = cz + 10 + (i % 3) * 4
				_palm(Vector3(x, h_at(x, z), z), 1.0 + (i % 4) * 0.12)

func _palm(p: Vector3, s: float) -> void:
	var g = Node3D.new()
	g.position = p
	g.scale = Vector3.ONE * s
	var tm = Models.mat(Color("8f6c3c"))
	var px = 0.0
	var py = 0.0
	for i in 6:
		var seg = Models.cyl(0.2 - i * 0.015, 0.75, tm, Vector3(px, py + 0.37, 0))
		seg.rotation.z = -0.08 * i
		g.add_child(seg)
		px += 0.06 * i
		py += 0.72
	var lm = Models.mat(Color("2f9a4f"), {double=true})
	for a in 7:
		var f = Node3D.new()
		f.position = Vector3(px, py, 0)
		f.rotation.y = a * 0.9
		var leaf = Models.box(2.2, 0.06, 0.5, lm, Vector3(1, 0, 0))
		leaf.rotation.z = -0.35
		f.add_child(leaf)
		g.add_child(f)
	area_props.add_child(g)
