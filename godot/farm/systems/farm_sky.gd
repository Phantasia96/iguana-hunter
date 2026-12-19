## 日夜光影：依時鐘轉太陽、換天空和環境光顏色。
## 腐化系統可以設 tint / tint_amount 把天空染紅。
class_name FarmSky
extends Node

@export var sun_path: NodePath
@export var env_path: NodePath
@export var tint := Color(0.75, 0.15, 0.12)
@export_range(0, 1) var tint_amount := 0.0
## 晚上讓主角鏡頭壓低拉近（呼叫主角的 set_camera_tension）
@export var drive_camera_tension := true
## 其他系統（地窖、Boss）可以把它設成 1，會跟夜晚取比較大的那個
var extra_tension := 0.0
var _last_tension := -1.0

var sun: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial

## 時間（小時）→ 太陽顏色、亮度、天空頂色、地平線色、環境光亮度
const KEYS := [
	[5.0,  Color(0.45, 0.5, 0.8),  0.05, Color(0.10, 0.12, 0.28), Color(0.25, 0.22, 0.38), 0.3],
	[6.5,  Color(1.0, 0.72, 0.5),  0.55,  Color(0.45, 0.58, 0.85), Color(1.0, 0.78, 0.62), 0.35],
	[9.0,  Color(1.0, 0.95, 0.86), 0.85, Color(0.38, 0.62, 0.95), Color(0.78, 0.88, 0.98), 0.4],
	[15.0, Color(1.0, 0.95, 0.86), 0.85, Color(0.38, 0.62, 0.95), Color(0.78, 0.88, 0.98), 0.4],
	[18.0, Color(1.0, 0.62, 0.4),  0.6,  Color(0.42, 0.45, 0.78), Color(1.0, 0.62, 0.45), 0.35],
	[19.5, Color(0.6, 0.5, 0.8),   0.25, Color(0.16, 0.18, 0.42), Color(0.55, 0.38, 0.52), 0.4],
	[21.0, Color(0.5, 0.6, 0.95),  0.12, Color(0.05, 0.07, 0.18), Color(0.14, 0.16, 0.3), 0.35],
	[26.0, Color(0.5, 0.6, 0.95),  0.1,  Color(0.03, 0.04, 0.12), Color(0.1, 0.11, 0.22), 0.3],
]

func _ready() -> void:
	sun = get_node_or_null(sun_path)
	var we: WorldEnvironment = get_node_or_null(env_path)
	if we:
		env = we.environment
		if env:
			# 環境光用顏色（比天空反射穩定，相容模式也一樣）
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		if env and env.sky and env.sky.sky_material is ProceduralSkyMaterial:
			sky_mat = env.sky.sky_material

func _process(_delta: float) -> void:
	var st := FarmState.find(self)
	if st and st.clock:
		apply(st.clock.minutes / 60.0)
		if drive_camera_tension:
			_update_tension(st.clock.minutes / 60.0)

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
	var sun_col: Color = a[1].lerp(b[1], t)
	var top: Color = a[3].lerp(b[3], t)
	var hor: Color = a[4].lerp(b[4], t)
	sun_col = sun_col.lerp(tint, tint_amount * 0.6)
	top = top.lerp(tint * 0.5, tint_amount)
	hor = hor.lerp(tint, tint_amount)
	if sun:
		sun.light_color = sun_col
		sun.light_energy = lerpf(a[2], b[2], t)
		# 6 點從東邊升起、12 點最高、18 點西沉；晚上改成月光從高處斜照
		var day_t := clampf((h - 6.0) / 12.0, 0.0, 1.0)
		var elev := sin(day_t * PI) * 62.0 + 10.0
		if h > 19.5:
			elev = 50.0
		sun.rotation_degrees = Vector3(-elev, lerpf(-100.0, 100.0, day_t) if h <= 19.5 else 30.0, 0)
	if sky_mat:
		sky_mat.sky_top_color = top
		sky_mat.sky_horizon_color = hor
		sky_mat.ground_horizon_color = hor
		sky_mat.ground_bottom_color = hor.darkened(0.5)
	if env:
		env.ambient_light_color = top.lerp(hor, 0.5).lerp(Color(0.8, 0.85, 0.9), 0.3)
		env.ambient_light_energy = lerpf(a[5], b[5], t)
		env.fog_light_color = hor.darkened(0.2)
