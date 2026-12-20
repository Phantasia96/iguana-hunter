## 日夜光影與畫面氣氛：依時鐘轉太陽、換天空、環境光、霧和後處理。
## 白天是溫暖的繪本風（飽和、柔和陰影、雲）；入夜後漸漸變成陰鬱童話風
## （褪色、低處的霧、暗角、膠片顆粒），只剩燈籠照亮。
## 腐化系統可以設 tint / tint_amount 把天空染紅。
## 地窖、Boss 可以把 extra_tension 設成 1：鏡頭壓低，畫面也換成夜晚的陰鬱風。
class_name FarmSky
extends Node

@export var sun_path: NodePath
@export var env_path: NodePath
@export var tint := Color(0.75, 0.15, 0.12)
@export_range(0, 1) var tint_amount := 0.0
## 晚上讓主角鏡頭壓低拉近（呼叫主角的 set_camera_tension）
@export var drive_camera_tension := true
## 加暗角、顆粒、色調的全螢幕後處理
@export var post_process := true
## 其他系統（地窖、Boss）可以把它設成 1，會跟夜晚取比較大的那個
var extra_tension := 0.0
var _last_tension := -1.0

## 現在的夜晚程度（0 = 白天，1 = 深夜）。燈籠等東西讀它決定亮不亮。
var night := 0.0
## 畫面有多「陰鬱」：max(夜晚程度, extra_tension)
var mood := 0.0

var sun: DirectionalLight3D
var env: Environment
var sky_mat: ShaderMaterial
var post_mat: ShaderMaterial
var _post_quad: MeshInstance3D
var _mist: FogVolume
## 晚上跟著鏡頭的微弱補光：太暗時至少看得到主角和腳邊
var _near_light: OmniLight3D

## 時間（小時）→ 太陽色、太陽亮度、天頂、地平線、環境光亮度、夜晚程度
const KEYS := [
	[5.0,  Color(0.45, 0.5, 0.8),  0.05, Color(0.04, 0.05, 0.12), Color(0.16, 0.15, 0.24), 0.14, 1.0],
	[6.5,  Color(1.0, 0.7, 0.45),  0.9,  Color(0.42, 0.56, 0.86), Color(1.0, 0.76, 0.58), 0.35, 0.2],
	[9.0,  Color(1.0, 0.93, 0.8),  1.45, Color(0.3, 0.55, 0.92), Color(0.75, 0.86, 0.96), 0.42, 0.0],
	[15.0, Color(1.0, 0.92, 0.78), 1.45, Color(0.3, 0.55, 0.92), Color(0.75, 0.86, 0.96), 0.42, 0.0],
	[18.0, Color(1.0, 0.58, 0.3),  1.25, Color(0.38, 0.42, 0.75), Color(1.0, 0.58, 0.36), 0.36, 0.0],
	[19.5, Color(0.6, 0.42, 0.6),  0.3,  Color(0.12, 0.12, 0.26), Color(0.42, 0.26, 0.34), 0.22, 0.6],
	[21.0, Color(0.5, 0.62, 0.85), 0.45, Color(0.02, 0.03, 0.07), Color(0.08, 0.09, 0.13), 0.2, 1.0],
	[26.0, Color(0.5, 0.62, 0.85), 0.4, Color(0.01, 0.015, 0.05), Color(0.06, 0.07, 0.1), 0.17, 1.0],
]

## 白天（繪本）和陰鬱（夜晚、地窖）兩組畫面參數，依 mood 內插
const DAY_LOOK := {
	saturation = 1.12, contrast = 1.06, ssao = 1.4, fog = 0.006, vfog = 0.0, mist = 0.0,
	vignette = 0.25, grain = 0.0, shadow_tint = Color(1, 1, 1), high_tint = Color(1.0, 0.98, 0.94),
}
const GLOOM_LOOK := {
	saturation = 0.82, contrast = 1.12, ssao = 2.2, fog = 0.05, vfog = 0.035, mist = 0.22,
	vignette = 0.7, grain = 0.05, shadow_tint = Color(0.82, 0.95, 0.92), high_tint = Color(1.0, 0.95, 0.86),
}

func _enter_tree() -> void:
	add_to_group("farm_sky")

func _ready() -> void:
	sun = get_node_or_null(sun_path)
	var we: WorldEnvironment = get_node_or_null(env_path)
	if we:
		env = we.environment
	if env and sky_mat == null:
		_setup_env()
	if sun:
		sun.shadow_enabled = true
		sun.shadow_blur = 1.5
		sun.light_angular_distance = 1.5
		sun.directional_shadow_max_distance = 45
	if post_process and _post_quad == null:
		_setup_post()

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

func _setup_env() -> void:
	# 環境光用顏色（比天空反射穩定，相容模式也一樣）
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.background_mode = Environment.BG_SKY
	if env.sky == null:
		env.sky = Sky.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://farm/systems/look/sky.gdshader")
	sky_mat.set_shader_parameter("noise", _noise_tex(0.006, 1024))
	env.sky.sky_material = sky_mat
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_power = 1.6
	env.ssil_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 0.9
	env.adjustment_enabled = true
	env.fog_enabled = true
	env.fog_sky_affect = 0.15
	# 體積霧（只有 Forward+ 有，相容模式會自動忽略）
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0
	env.volumetric_fog_length = 40
	env.volumetric_fog_detail_spread = 2.0
	env.volumetric_fog_ambient_inject = 0.4
	# 晚上貼地的霧
	_mist = FogVolume.new()
	_mist.name = "GroundMist"
	_mist.size = Vector3(90, 2.5, 90)
	_mist.position.y = 0.6
	var fm := FogMaterial.new()
	fm.density = 0.0
	fm.edge_fade = 0.6
	fm.albedo = Color(0.7, 0.75, 0.8)
	_mist.material = fm
	add_child.call_deferred(_mist)

func _setup_post() -> void:
	post_mat = ShaderMaterial.new()
	post_mat.shader = load("res://farm/systems/look/post.gdshader")
	# 先畫後處理，再畫半透明的東西（名牌、提示光圈、特效），不然會被蓋掉
	post_mat.render_priority = Material.RENDER_PRIORITY_MIN
	_post_quad = MeshInstance3D.new()
	_post_quad.name = "PostQuad"
	var qm := QuadMesh.new()
	qm.size = Vector2(2, 2)
	_post_quad.mesh = qm
	_post_quad.material_override = post_mat
	_post_quad.extra_cull_margin = 16384
	_post_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_post_quad.top_level = true
	add_child.call_deferred(_post_quad)
	_near_light = OmniLight3D.new()
	_near_light.name = "NearLight"
	_near_light.light_color = Color(0.7, 0.78, 1.0)
	_near_light.omni_range = 6.0
	_near_light.omni_attenuation = 1.6
	_near_light.light_specular = 0.0
	_near_light.top_level = true
	_near_light.visible = false
	add_child.call_deferred(_near_light)

func _process(_delta: float) -> void:
	var st := FarmState.find(self)
	if st and st.clock:
		apply(st.clock.minutes / 60.0)
		if drive_camera_tension:
			_update_tension(st.clock.minutes / 60.0)
	if _post_quad and _post_quad.is_inside_tree():
		var cam := get_viewport().get_camera_3d()
		if cam:
			_post_quad.global_transform = cam.global_transform.translated_local(Vector3(0, 0, -1))
			if _near_light and _near_light.is_inside_tree():
				_near_light.global_position = cam.global_position + Vector3.UP * 0.8
				_near_light.light_energy = mood * 0.5
				_near_light.visible = mood > 0.05

## 19 點開始變緊張，21 點最緊張；早上 6 點恢復
func night_tension(h: float) -> float:
	return clampf((h - 19.0) / 2.0, 0.0, 1.0)

func _update_tension(h: float) -> void:
	var t := maxf(night_tension(h), extra_tension)
	if absf(t - _last_tension) < 0.01:
		return
	_last_tension = t
	for p in get_tree().get_nodes_in_group("player"):
		if p.has_method("set_camera_tension"):
			p.set_camera_tension(t)

func apply(h: float) -> void:
	var a: Array = KEYS[0]
	var b: Array = KEYS[KEYS.size() - 1]
	if h <= KEYS[0][0]:
		b = a
	for i in KEYS.size() - 1:
		if h >= KEYS[i][0] and h <= KEYS[i + 1][0]:
			a = KEYS[i]
			b = KEYS[i + 1]
			break
	var t: float = 0.0 if a == b else (h - a[0]) / (b[0] - a[0])
	var sun_col: Color = (a[1] as Color).lerp(b[1], t)
	var top: Color = (a[3] as Color).lerp(b[3], t)
	var hor: Color = (a[4] as Color).lerp(b[4], t)
	night = lerpf(a[6], b[6], t)
	mood = maxf(night, extra_tension)
	sun_col = sun_col.lerp(tint, tint_amount * 0.6)
	top = top.lerp(tint * 0.5, tint_amount)
	hor = hor.lerp(tint, tint_amount)
	if sun:
		sun.light_color = sun_col
		sun.light_energy = lerpf(a[2], b[2], t)
		# 6 點從東邊升起、12 點最高、18 點半西沉；晚上改成月光從高處斜照
		var day_t := clampf((h - 6.0) / 12.5, 0.0, 1.0)
		var elev := sin(day_t * PI) * 55.0 + 8.0
		var yaw := lerpf(-110.0, 110.0, day_t)
		if h > 19.5:
			elev = 38.0
			yaw = 150.0
		sun.rotation_degrees = Vector3(-elev, yaw, 0)
	if sky_mat:
		sky_mat.set_shader_parameter("top_color", top)
		sky_mat.set_shader_parameter("horizon_color", hor)
		sky_mat.set_shader_parameter("night", night)
	var m := mood
	if env:
		env.ambient_light_color = top.lerp(hor, 0.55).lerp(Color(0.85, 0.85, 0.85), 0.25)
		env.ambient_light_energy = lerpf(a[5], b[5], t)
		env.fog_light_color = hor.lerp(top, 0.3)
		env.fog_density = lerpf(DAY_LOOK.fog, GLOOM_LOOK.fog, m)
		env.volumetric_fog_density = lerpf(DAY_LOOK.vfog, GLOOM_LOOK.vfog, m)
		env.volumetric_fog_albedo = hor.lerp(Color(0.6, 0.65, 0.7), 0.5)
		env.adjustment_saturation = lerpf(DAY_LOOK.saturation, GLOOM_LOOK.saturation, m)
		env.adjustment_contrast = lerpf(DAY_LOOK.contrast, GLOOM_LOOK.contrast, m)
		env.ssao_intensity = lerpf(DAY_LOOK.ssao, GLOOM_LOOK.ssao, m)
	if _mist:
		(_mist.material as FogMaterial).density = lerpf(DAY_LOOK.mist, GLOOM_LOOK.mist, m)
	if post_mat:
		post_mat.set_shader_parameter("vignette", lerpf(DAY_LOOK.vignette, GLOOM_LOOK.vignette, m))
		post_mat.set_shader_parameter("grain", lerpf(DAY_LOOK.grain, GLOOM_LOOK.grain, m))
		post_mat.set_shader_parameter("shadow_tint", (DAY_LOOK.shadow_tint as Color).lerp(GLOOM_LOOK.shadow_tint, m))
		post_mat.set_shader_parameter("high_tint", (DAY_LOOK.high_tint as Color).lerp(GLOOM_LOOK.high_tint, m))
