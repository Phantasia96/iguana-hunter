# 一隻雞：assets/farm/dread_chicken.glb 的外形、骨架和動作，加上毛色、拔毛進度和特殊雞的樣子。
# 模型由 blender/farm/dread_chicken.py 產生。
extends Node3D

const SCENE := preload("res://assets/farm/dread_chicken.glb")
# 變異雞（blender/farm/dread_chicken_mutate.py）：1 眼神不對、2 長牙、3 長手、4 她。骨架和動作跟原本的一樣
const SCENES := [SCENE, preload("res://assets/farm/dread_chicken_m1.glb"), preload("res://assets/farm/dread_chicken_m2.glb"),
		preload("res://assets/farm/dread_chicken_m3.glb"), preload("res://assets/farm/dread_chicken_m4.glb")]
const SHADER := preload("res://farm/dread/chicken.gdshader")
const FLOCK_SHADER := preload("res://farm/dread/chicken_flock.gdshader")
const STROKES := preload("res://farm/dread/tex/feathers.png")

const SIZE := 0.92
const BLEND := 0.18
const LOOPS := ["idle", "peck", "walk", "run", "held", "shiver", "dangle"]

# 毛色：主色、翅膀尖和尾巴、頸羽、橫紋、出現機率
const BREEDS := [
	{"main": Color(0.96, 0.94, 0.89), "dark": Color(0.8, 0.75, 0.68), "hackle": Color(1.0, 0.97, 0.9), "bars": 0.0, "p": 0.58},
	{"main": Color(0.68, 0.35, 0.14), "dark": Color(0.1, 0.13, 0.12), "hackle": Color(0.93, 0.6, 0.22), "bars": 0.0, "p": 0.18},
	{"main": Color(0.92, 0.74, 0.44), "dark": Color(0.66, 0.42, 0.2), "hackle": Color(0.98, 0.82, 0.5), "bars": 0.0, "p": 0.1},
	{"main": Color(0.84, 0.83, 0.82), "dark": Color(0.62, 0.62, 0.64), "hackle": Color(0.92, 0.91, 0.9), "bars": 0.85, "p": 0.08},
	{"main": Color(0.17, 0.16, 0.18), "dark": Color(0.07, 0.1, 0.11), "hackle": Color(0.26, 0.24, 0.25), "bars": 0.0, "p": 0.06},
]

static var _mat: ShaderMaterial
static var _shut_mesh: Mesh
static var _open_mesh: Mesh

var rig: Node3D
var anim: AnimationPlayer
var feathers: MeshInstance3D
var naked: MeshInstance3D
var common: MeshInstance3D
var breed := 0
var mut := 0                 # 變異階段：0 正常、1 眼神不對、2 長牙、3 長手、4 她
var main_color := Color.WHITE
var plucked := false
var base_anim := "idle"
var _wait := 0.0


static func pick_breed(r: float) -> int:
	for i in BREEDS.size():
		r -= BREEDS[i]["p"]
		if r <= 0.0:
			return i
	return 0


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
		_mat.set_shader_parameter("strokes", STROKES)
	return _mat


func setup(breed_i: int, naked_now := false, mut_i := 0) -> void:
	breed = breed_i
	mut = clampi(mut_i, 0, SCENES.size() - 1)
	rig = SCENES[mut].instantiate()
	rig.scale = Vector3.ONE * SIZE
	add_child(rig)
	anim = rig.find_child("AnimationPlayer")
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for n in LOOPS:
		anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	feathers = rig.find_child("Feathers")
	common = rig.find_child("Common")
	naked = rig.find_child("Naked")
	var far := rig.find_child("Flock")      # 遠處雞群才用
	if far != null:
		far.free()
	for mi: MeshInstance3D in [feathers, common, naked]:
		mi.material_override = material()
		mi.extra_cull_margin = 0.3      # 翅膀張開會超出原本的範圍
	var b: Dictionary = BREEDS[breed]
	set_colors(b["main"], b["dark"], b["hackle"], b["bars"])
	naked.visible = false
	if naked_now:
		set_plucked()

func _ready() -> void:
	anim.play(base_anim)
	anim.seek(randf() * anim.current_animation_length, true)


func set_colors(main: Color, dark: Color, hackle: Color, bars := 0.0) -> void:
	main_color = main
	feathers.set_instance_shader_parameter("main_col", main)
	feathers.set_instance_shader_parameter("dark_col", dark)
	feathers.set_instance_shader_parameter("hackle_col", hackle)
	feathers.set_instance_shader_parameter("bars", bars)


# 拔毛進度 0 到 1：羽毛一塊一塊消失，露出底下的皮膚
func set_pluck(k: float) -> void:
	naked.visible = k > 0.0
	feathers.visible = k < 1.0
	feathers.set_instance_shader_parameter("pluck", k)


func set_plucked() -> void:
	plucked = true
	set_pluck(1.0)


# 肚皮上那隻眼睛：先閉著，再睜開（閉著的樣子借第 1 階段的皮膚）
func belly_eye(open: bool) -> void:
	if mut != 2:
		return
	if _open_mesh == null:
		_open_mesh = naked.mesh
	if _shut_mesh == null:
		var tmp := SCENES[1].instantiate() as Node
		_shut_mesh = (tmp.find_child("Naked") as MeshInstance3D).mesh
		tmp.free()
	naked.mesh = _open_mesh if open else _shut_mesh


func make_gold() -> void:
	set_colors(Color(1.0, 0.76, 0.2), Color(0.85, 0.5, 0.08), Color(1.0, 0.86, 0.4))
	feathers.set_instance_shader_parameter("metal", 1.0)


func make_muddy() -> void:
	common.set_instance_shader_parameter("mud", 1.0)


# 一直做的動作
func play(n: String, blend := BLEND, speed := 1.0) -> void:
	base_anim = n
	if not is_node_ready() or (_busy() and anim.current_animation != "stare"):
		return          # 先讓單次動作做完，再接回來
	if n == "stare" and anim.assigned_animation == "stare":
		return
	if anim.current_animation != n:
		anim.play(n, blend)
	anim.speed_scale = speed


# 做一次的動作（驚跳、被拔一下），做完回到原本的動作
func once(n: String, blend := 0.06) -> void:
	if not is_node_ready():
		return
	anim.stop(true)
	anim.play(n, blend)
	anim.speed_scale = 1.0
	_wait = 0.0


func _cast(m: MeshInstance3D, on: bool) -> void:
	var v := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if m.cast_shadow != v:
		m.cast_shadow = v


func _busy() -> bool:
	return anim.current_animation != "" and not anim.current_animation in LOOPS \
			and anim.current_animation_position < anim.current_animation_length


func is_busy() -> bool:
	return _busy()


# 近的雞每一格都更新，遠的隔幾格才更新一次，看不到的不更新
func _process(delta: float) -> void:
	_wait += delta
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		var d := cam.global_position - global_position
		var gap := 0.0
		if absf(d.y) > 3.0 or d.length_squared() > 1600.0:
			gap = 0.5
		elif d.length_squared() > 196.0:
			gap = 0.09
		elif d.length_squared() > 49.0:
			gap = 0.03
		if _wait < gap:
			return
		# 遠的雞影子只有一點點大，不值得再畫兩遍；腳和眼睛的影子只有貼近才看得出來
		_cast(feathers, d.length_squared() < 256.0)
		_cast(common, d.length_squared() < 64.0)
	anim.advance(_wait)
	_wait = 0.0
	# 單次動作做完：接回原本的動作（盯著人看的動作停在最後一格，不重來）
	if anim.current_animation == "" and not (base_anim == "stare" and anim.assigned_animation == "stare"):
		anim.play(base_anim, BLEND)


# ───────────────────────── 雞群：把動作算成貼圖

const FLOCK_CLIPS := {"idle": 40, "peck": 24, "run": 12}


# 回傳 [ArrayMesh, ShaderMaterial]。parent 要已經在場景裡，算完就把暫時的雞拿掉。
static func make_flock(parent: Node) -> Array:
	var root := SCENE.instantiate()
	parent.add_child(root)
	var ap: AnimationPlayer = root.find_child("AnimationPlayer")
	var sk: Skeleton3D = root.find_child("Skeleton3D")
	var src: MeshInstance3D = root.find_child("Flock")
	var arr: Array = src.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var n := verts.size()
	var per := bones.size() / n
	var total := 0
	for c in FLOCK_CLIPS:
		total += FLOCK_CLIPS[c]
	var data := PackedFloat32Array()
	data.resize(n * total * 2 * 4)
	var mat := ShaderMaterial.new()
	mat.shader = FLOCK_SHADER
	mat.set_shader_parameter("strokes", STROKES)
	var row := 0
	var skin := src.skin
	for c: String in FLOCK_CLIPS:
		var frames: int = FLOCK_CLIPS[c]
		var sec := ap.get_animation(c).length
		mat.set_shader_parameter("clip_" + c, Vector4(row, frames, sec, 0))
		ap.play(c)
		for f in frames:
			ap.seek(sec * f / frames, true)
			var xf: Array[Transform3D] = []
			for b in skin.get_bind_count():
				var bi := skin.get_bind_bone(b)
				if bi < 0:
					bi = sk.find_bone(skin.get_bind_name(b))
				xf.append(sk.get_bone_global_pose(bi) * skin.get_bind_pose(b))
			var pi := row * n * 4
			var ni := (row + total) * n * 4
			for v in n:
				var p := Vector3.ZERO
				var nn := Vector3.ZERO
				for j in per:
					var w := weights[v * per + j]
					if w > 0.0:
						var t := xf[bones[v * per + j]]
						p += (t * verts[v]) * w
						nn += (t.basis * norms[v]) * w
				p *= SIZE
				data[pi] = p.x
				data[pi + 1] = p.y
				data[pi + 2] = p.z
				data[ni] = nn.x
				data[ni + 1] = nn.y
				data[ni + 2] = nn.z
				pi += 4
				ni += 4
			row += 1
	var img := Image.create_from_data(n, total * 2, false, Image.FORMAT_RGBAF, data.to_byte_array())
	img.convert(Image.FORMAT_RGBAH)
	mat.set_shader_parameter("poses", ImageTexture.create_from_image(img))
	mat.set_shader_parameter("total_frames", total)
	# 雞群的網格只留位置、法線、顏色和三角形；位置會被貼圖蓋掉
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = norms
	out[Mesh.ARRAY_COLOR] = arr[Mesh.ARRAY_COLOR]
	out[Mesh.ARRAY_INDEX] = arr[Mesh.ARRAY_INDEX]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	mesh.custom_aabb = AABB(Vector3(-0.6, -0.1, -0.6), Vector3(1.2, 1.0, 1.2))
	parent.remove_child(root)
	root.free()
	return [mesh, mat]


# 簡化的雞群網格：靠在一起、顏色一樣的頂點併成一個，縮成一條線的三角形丟掉。
# 頂點編號不變，所以動作貼圖照樣能用。
static func lite_mesh(full: ArrayMesh, cell := 0.12) -> ArrayMesh:
	var arr := full.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var rep := {}
	var to := PackedInt32Array()
	to.resize(verts.size())
	for i in verts.size():
		var key := [(verts[i] / cell).round(), Vector4(cols[i].r, cols[i].g, cols[i].b, cols[i].a).snappedf(0.125)]
		if not rep.has(key):
			rep[key] = i
		to[i] = rep[key]
	var out := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		var a := verts[to[idx[t]]]
		var b := verts[to[idx[t + 1]]]
		var c := verts[to[idx[t + 2]]]
		if (b - a).cross(c - a).length_squared() > 1e-12:
			out.append_array([to[idx[t]], to[idx[t + 1]], to[idx[t + 2]]])
	arr[Mesh.ARRAY_INDEX] = out
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.custom_aabb = full.custom_aabb
	return mesh
