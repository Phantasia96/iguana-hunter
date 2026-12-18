# 測試用的簡易玩家：只為了在 combat_test.tscn 裡試打。
# 正式的主角和操作由「主角與操作」工作線負責，接戰鬥只需要：
#   1. 主角加入 "player" 群組，並有 take_hit(damage, from_pos, attacker) 方法（被打時扣血、擊退）。
#   2. 拿鋤頭時左鍵呼叫 HoeWeapon.swing()。
#   3. 按住 E 時對附近暈倒的變異動物呼叫 begin_purify(self)，放開時呼叫 cancel_purify()。
#      找最近的可淨化動物可以用 CombatTestPlayer.find_purifiable(self)。
class_name CombatTestPlayer
extends CharacterBody3D

signal fainted

@export var walk_speed := 4.0
@export var run_speed := 7.0
@export var max_hp := 5

var health: CombatHealth
var hoe: HoeWeapon
var cam_yaw := 0.0
var cam_pitch := -0.35
var cam_dist := 6.0
var camera: Camera3D
var controls_enabled := true
var _invuln := 0.0
var _knock := Vector3.ZERO
var _purifying: MutatedAnimal
var _body: Node3D

func _ready() -> void:
	add_to_group("player")
	health = CombatHealth.new()
	health.name = "Health"
	health.max_hp = max_hp
	add_child(health)
	health.depleted.connect(func(): fainted.emit())
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.3
	col.shape = cap
	col.position.y = 0.65
	add_child(col)
	_body = _build_chibi()
	add_child(_body)
	hoe = HoeWeapon.new()
	hoe.name = "Hoe"
	hoe.wielder = self
	hoe.position = Vector3(0.42, 0.45, -0.1)
	_body.add_child(hoe)
	camera = Camera3D.new()
	camera.fov = 60
	add_child(camera)
	camera.top_level = true

static func find_purifiable(from: Node3D, max_dist := 2.5) -> MutatedAnimal:
	var best: MutatedAnimal = null
	var best_d := max_dist
	for a in from.get_tree().get_nodes_in_group("mutated_animal"):
		var m := a as MutatedAnimal
		if m and m.can_be_purified():
			var d := m.global_position.distance_to(from.global_position)
			if d < best_d:
				best_d = d
				best = m
	return best

func take_hit(amount: int, from_pos: Vector3, _attacker: Node3D = null) -> void:
	if _invuln > 0.0 or health.is_dead():
		return
	_invuln = 1.0
	var away := global_position - from_pos
	away.y = 0
	_knock = away.normalized() * 9.0
	velocity.y = 4.0
	health.damage(amount)

func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled:
		return
	if event is InputEventMouseMotion and (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED):
		cam_yaw -= event.relative.x * 0.005
		cam_pitch = clamp(cam_pitch - event.relative.y * 0.004, -1.2, 0.3)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_face_camera_forward()
			hoe.swing()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam_dist = max(cam_dist - 0.5, 3.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam_dist = min(cam_dist + 0.5, 12.0)

func _physics_process(delta: float) -> void:
	_invuln = max(_invuln - delta, 0.0)
	if _body:
		_body.visible = _invuln <= 0.0 or int(_invuln * 12.0) % 2 == 0
	var input := Vector2.ZERO
	if controls_enabled and not health.is_dead():
		input = Vector2(
			float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
		_handle_purify_key()
	var basis_y := Basis(Vector3.UP, cam_yaw)
	var dir := basis_y * Vector3(input.x, 0, input.y)
	if dir.length() > 1.0:
		dir = dir.normalized()
	var spd := run_speed if Input.is_physical_key_pressed(KEY_SHIFT) else walk_speed
	if _purifying or hoe.is_busy():
		spd *= 0.3
	var want := dir * spd + _knock
	_knock = _knock.move_toward(Vector3.ZERO, 30.0 * delta)
	velocity.x = want.x
	velocity.z = want.z
	velocity.y = velocity.y - 20.0 * delta if not is_on_floor() else max(velocity.y, 0.0)
	if dir.length() > 0.1 and not hoe.is_busy():
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), clamp(12.0 * delta, 0.0, 1.0))
	move_and_slide()
	_update_camera()

func _handle_purify_key() -> void:
	var holding := Input.is_physical_key_pressed(KEY_E)
	if holding and _purifying == null:
		var a := find_purifiable(self)
		if a and a.begin_purify(self):
			_purifying = a
	elif _purifying and (not holding or _purifying.state != MutatedAnimal.State.PURIFYING):
		_purifying.cancel_purify()
		_purifying = null

func _face_camera_forward() -> void:
	# 揮擊時轉向最近的敵人（在前方 120° 內），比較好打中
	var best: Node3D = null
	var best_d := 3.5
	var fwd := -global_transform.basis.z
	for n in get_tree().get_nodes_in_group("combat_target"):
		var t := n as Node3D
		var to := t.global_position - global_position
		to.y = 0
		if to.length() < best_d and fwd.angle_to(to) < deg_to_rad(80):
			best_d = to.length()
			best = t
	if best:
		var to := best.global_position - global_position
		rotation.y = atan2(-to.x, -to.z)

func _update_camera() -> void:
	var off := Basis(Vector3.UP, cam_yaw) * Basis(Vector3.RIGHT, cam_pitch) * Vector3(0, 0, cam_dist)
	camera.global_position = global_position + Vector3(0, 1.2, 0) + off
	camera.look_at(global_position + Vector3(0, 1.0, 0))

# 臨時的 Q 版主角：大頭小身體。正式模型由模型庫工作線提供。
func _build_chibi() -> Node3D:
	var root := Node3D.new()
	root.name = "Body"
	var skin := _mat("f6d2b8")
	var shirt := _mat("8fb8de")
	var pants := _mat("7a6a5a")
	var hair := _mat("6b4a35")
	_part(root, _sphere(0.32), Vector3(0, 0.55, 0), shirt, Vector3(1, 1.1, 0.9))
	_part(root, _sphere(0.42), Vector3(0, 1.15, 0), skin)
	_part(root, _sphere(0.44), Vector3(0, 1.27, 0.05), hair, Vector3(1, 0.8, 1))
	for x in [-0.14, 0.14]:
		_part(root, _sphere(0.12), Vector3(x, 0.18, 0), pants, Vector3(1, 1.4, 1))
		_part(root, _sphere(0.055), Vector3(x, 1.15, -0.38), _mat("2b2b33"))
		_part(root, _sphere(0.06), Vector3(x * 1.7, 1.05, -0.34), _mat("f4a6a6"), Vector3(1, 0.6, 0.4))
	return root

func _part(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, scl := Vector3.ONE) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.scale = scl
	parent.add_child(m)

func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	return s

func _mat(hex: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.roughness = 0.9
	return m
