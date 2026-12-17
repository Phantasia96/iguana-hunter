# 可愛卡通風格：柔光材質與植物模型
class_name Cute
extends RefCounted

# 柔和的卡通光影：亮暗面之間有一條柔軟的過渡帶
const LIGHT_FN := """
void light() {
	float ndl = dot(NORMAL, LIGHT);
	float t = smoothstep(-0.15, 0.35, ndl);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * mix(0.28, 1.0, t) / PI;
}
"""

static var _foliage: Shader
static var _grass: Shader
static var _ground: Shader

# 樹冠、灌木：依高度由深到淺，邊緣有一點亮光，會隨風輕輕擺動
static func foliage_mat(y0: float, y1: float, sway: float, base := Color.WHITE, use_vcol := true) -> ShaderMaterial:
	if _foliage == null:
		_foliage = Shader.new()
		_foliage.code = """
shader_type spatial;
uniform float y0 = -1.0;
uniform float y1 = 1.5;
uniform float sway = 0.0;
uniform vec3 base : source_color = vec3(1.0);
uniform bool use_vcol = true;
varying float g;
void vertex() {
	g = smoothstep(y0, y1, VERTEX.y);
	vec3 wp = MODEL_MATRIX[3].xyz;
	VERTEX.x += sin(TIME * 1.3 + wp.x * 0.3 + wp.z * 0.2) * sway * g;
	VERTEX.z += cos(TIME * 1.1 + wp.z * 0.25) * sway * 0.6 * g;
}
void fragment() {
	vec3 c = use_vcol ? COLOR.rgb * base : base;
	ALBEDO = c * mix(0.6, 1.15, g);
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = c * rim * 0.22;
}
""" + LIGHT_FN
	var m := ShaderMaterial.new()
	m.shader = _foliage
	m.set_shader_parameter("y0", y0)
	m.set_shader_parameter("y1", y1)
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("base", base)
	m.set_shader_parameter("use_vcol", use_vcol)
	return m

# 成簇的草：UV.y 是由根到尖的高度
static func grass_mat() -> ShaderMaterial:
	if _grass == null:
		_grass = Shader.new()
		_grass.code = """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 base_col : source_color = vec3(0.3, 0.5, 0.2);
uniform vec3 tip_col : source_color = vec3(0.6, 0.85, 0.35);
varying float k;
varying vec3 wpos;
void vertex() {
	vec3 wp = MODEL_MATRIX[3].xyz;
	wpos = wp;
	k = UV.y;
	float w = sin(TIME * 1.8 + wp.x * 0.35 + wp.z * 0.2) + 0.4 * sin(TIME * 3.1 + wp.x * 0.9);
	VERTEX.x += w * 0.08 * k * k;
	VERTEX.z += cos(TIME * 1.3 + wp.z * 0.3) * 0.05 * k * k;
}
void fragment() {
	float n = sin(wpos.x * 0.15 + wpos.z * 0.05) * 0.5 + 0.5;
	vec3 tip = mix(tip_col, tip_col * vec3(1.08, 1.05, 0.8), n);
	ALBEDO = mix(base_col, tip, smoothstep(0.0, 1.0, k));
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	BACKLIGHT = vec3(0.3, 0.4, 0.15) * k;
}
""" + LIGHT_FN
	var m := ShaderMaterial.new()
	m.shader = _grass
	return m

# 地面：頂點色加上柔和的色塊變化
static func ground_mat() -> ShaderMaterial:
	if _ground == null:
		_ground = Shader.new()
		_ground.code = """
shader_type spatial;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n = sin(wpos.x * 0.31 + sin(wpos.z * 0.23) * 2.0) * sin(wpos.z * 0.27 + wpos.x * 0.05);
	float d = sin(wpos.x * 2.3) * sin(wpos.z * 2.1) * 0.5 + 0.5;
	ALBEDO = COLOR.rgb * (0.94 + n * 0.08) * (0.97 + d * 0.05);
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
}
""" + LIGHT_FN
	var m := ShaderMaterial.new()
	m.shader = _ground
	return m

# 把好幾個基本形狀合成一個網格，每個部分可以有自己的頂點色
static func merge(parts: Array) -> ArrayMesh:
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var C := PackedColorArray()
	var UVS := PackedVector2Array()
	var I := PackedInt32Array()
	for p in parts:
		var arr: Array = (p[0] as Mesh).surface_get_arrays(0)
		var xf: Transform3D = p[1]
		var col: Color = p[2]
		var base := V.size()
		var nb := xf.basis.inverse().transposed()
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		for v in verts:
			V.append(xf * v)
			C.append(col)
			UVS.append(Vector2.ZERO)
		for n in norms:
			N.append((nb * n).normalized())
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for i in idx:
			I.append(base + i)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = V
	out[Mesh.ARRAY_NORMAL] = N
	out[Mesh.ARRAY_COLOR] = C
	out[Mesh.ARRAY_TEX_UV] = UVS
	out[Mesh.ARRAY_INDEX] = I
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return mesh

static func sphere(r: float, seg := 16, rings := 10) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2
	s.radial_segments = seg
	s.rings = rings
	return s

static func cone(r: float, h: float, seg := 14) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = r
	c.height = h
	c.radial_segments = seg
	c.rings = 2
	return c

static func T(pos: Vector3, scl := Vector3.ONE, rot := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot).scaled(scl), pos)

# 蓬鬆的圓樹冠（以原點為中心，大約半徑 1.6）
static func round_canopy() -> ArrayMesh:
	var s := sphere(1.0)
	var parts := [[s, T(Vector3(0, 0.15, 0), Vector3.ONE * 1.15), Color.WHITE]]
	for i in 6:
		var a := i * TAU / 6.0 + 0.3
		parts.append([s, T(Vector3(cos(a) * 0.85, -0.15 + (i % 2) * 0.2, sin(a) * 0.85), Vector3.ONE * (0.72 + (i % 3) * 0.06)), Color.WHITE])
	parts.append([s, T(Vector3(0.1, 0.95, -0.05), Vector3.ONE * 0.78), Color.WHITE])
	parts.append([s, T(Vector3(-0.45, 0.7, 0.35), Vector3.ONE * 0.6), Color.WHITE])
	return merge(parts)

# 一層一層的圓錐樹
static func cone_canopy() -> ArrayMesh:
	var parts := []
	for i in 3:
		var r := 1.25 - i * 0.3
		parts.append([cone(r, 1.3 - i * 0.15), T(Vector3(0, i * 0.75, 0)), Color.WHITE])
		parts.append([sphere(r * 0.98, 16, 4), T(Vector3(0, i * 0.75 - 0.65, 0), Vector3(1, 0.18, 1)), Color.WHITE])
	parts.append([sphere(0.18), T(Vector3(0, 2.25, 0)), Color.WHITE])
	return merge(parts)

# 圓滾滾的灌木叢
static func bush() -> ArrayMesh:
	var s := sphere(1.0, 14, 8)
	return merge([
		[s, T(Vector3(0, 0.45, 0), Vector3(0.75, 0.62, 0.75)), Color.WHITE],
		[s, T(Vector3(0.55, 0.32, 0.15), Vector3(0.52, 0.45, 0.52)), Color.WHITE],
		[s, T(Vector3(-0.5, 0.3, -0.1), Vector3(0.55, 0.46, 0.55)), Color.WHITE],
		[s, T(Vector3(0.05, 0.3, 0.55), Vector3(0.48, 0.42, 0.48)), Color.WHITE],
	])

# 微彎的樹幹，帶兩根小枝
static func trunk(dark: Color) -> ArrayMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.16; c.bottom_radius = 0.3; c.height = 1.0; c.radial_segments = 10; c.rings = 1
	var b := CylinderMesh.new()
	b.top_radius = 0.05; b.bottom_radius = 0.1; b.height = 0.7; b.radial_segments = 6; b.rings = 1
	var root := sphere(0.34, 10, 5)
	return merge([
		[c, T(Vector3(0, 0.5, 0)), dark],
		[root, T(Vector3(0, 0.02, 0), Vector3(1, 0.35, 1)), dark],
		[b, T(Vector3(0.22, 0.78, 0), Vector3.ONE, Vector3(0, 0, -0.8)), dark],
		[b, T(Vector3(-0.18, 0.7, 0.1), Vector3.ONE, Vector3(0.3, 0, 0.75)), dark],
	])

# 一簇彎曲的草葉（UV.y 是高度）
static func grass_clump(blades := 5) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 7
	for b in blades:
		var a := r.randf() * TAU
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x)
		var off := dir * r.randf_range(0.0, 0.12)
		var h := r.randf_range(0.32, 0.5)
		var w := r.randf_range(0.045, 0.065)
		var bend := r.randf_range(0.08, 0.2)
		var segs := 3
		var prev_l := Vector3.ZERO
		var prev_r := Vector3.ZERO
		for i in segs + 1:
			var t := float(i) / segs
			var center := off + Vector3(0, t * h, 0) + dir * bend * t * t
			var ww := w * (1.0 - t * 0.85)
			var l := center - side * ww
			var rr := center + side * ww
			if i > 0:
				var n0 := (Vector3.UP * 0.7 + dir * 0.3).normalized()
				for v in [[prev_l, t - 1.0 / segs], [l, t], [prev_r, t - 1.0 / segs], [prev_r, t - 1.0 / segs], [l, t], [rr, t]]:
					st.set_normal(n0)
					st.set_uv(Vector2(0, v[1]))
					st.add_vertex(v[0])
			prev_l = l
			prev_r = rr
	return st.commit()

# 五片花瓣的小花（花瓣用白色，交給每朵花自己的顏色去染）
static func flower_petals() -> ArrayMesh:
	var s := sphere(1.0, 8, 5)
	var parts := []
	for i in 5:
		var a := i * TAU / 5.0
		parts.append([s, T(Vector3(cos(a) * 0.075, 0, sin(a) * 0.075), Vector3(0.07, 0.022, 0.045), Vector3(0, -a, 0)), Color.WHITE])
	return merge(parts)

static func flower_center() -> ArrayMesh:
	var stem := CylinderMesh.new()
	stem.top_radius = 0.012; stem.bottom_radius = 0.015; stem.height = 0.3; stem.radial_segments = 4; stem.rings = 1
	return merge([
		[sphere(0.04, 8, 5), T(Vector3(0, 0.01, 0), Vector3(1, 0.6, 1)), Color("ffd84a")],
		[stem, T(Vector3(0, -0.15, 0)), Color("5c9a3a")],
	])

# 圓圓的石頭
static func pebble() -> ArrayMesh:
	return merge([[sphere(1.0, 12, 7), T(Vector3.ZERO, Vector3(1, 0.62, 0.85)), Color.WHITE]])
