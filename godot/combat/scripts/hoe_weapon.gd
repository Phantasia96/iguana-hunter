# 鋤頭：第一把武器。近戰、慢但穩。
# 用法：把這個節點掛在玩家的手（或身體）下面，按左鍵時呼叫 swing()。
# 打中的對象：在 "combat_target" 群組、而且有 take_hit(damage, from_pos, attacker) 方法的節點。
class_name HoeWeapon
extends Node3D

signal swung
signal hit(target: Node3D)

@export var damage := 1
@export var reach := 2.2           # 公尺
@export var arc_degrees := 110.0   # 揮擊的扇形角度
@export var windup := 0.22         # 舉起來
@export var active := 0.12         # 打下去（這段時間內判定命中）
@export var recovery := 0.38       # 收回來
## 攻擊者（通常是玩家），用來決定「前方」與擊退方向。沒設定就用父節點。
@export var wielder: Node3D

var _busy := false
var _pivot: Node3D

func _ready() -> void:
	if wielder == null:
		wielder = get_parent() as Node3D
	_build_model()

func is_busy() -> bool:
	return _busy

func swing() -> bool:
	if _busy:
		return false
	_busy = true
	swung.emit()
	var t := create_tween()
	t.tween_property(_pivot, "rotation_degrees:x", 70.0, windup).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(_pivot, "rotation_degrees:x", -75.0, active).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(_strike)
	t.tween_property(_pivot, "rotation_degrees:x", 0.0, recovery).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func(): _busy = false)
	return true

func _strike() -> void:
	var me := wielder.global_position
	var fwd := -wielder.global_transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	for n in get_tree().get_nodes_in_group("combat_target"):
		var target := n as Node3D
		if target == null or target == wielder or not target.has_method("take_hit"):
			continue
		var to := target.global_position - me
		to.y = 0
		var d := to.length()
		var r: float = reach + float(target.get("hit_radius") if target.get("hit_radius") != null else 0.5)
		if d > r:
			continue
		if d > 0.3 and rad_to_deg(fwd.angle_to(to / d)) > arc_degrees * 0.5:
			continue
		target.take_hit(damage, me, wielder)
		hit.emit(target)

# Q 版鋤頭：圓圓的木柄加一片圓角鐵片，霧面材質。
func _build_model() -> void:
	_pivot = Node3D.new()
	_pivot.name = "HoePivot"
	add_child(_pivot)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("c99a6b")
	wood.roughness = 0.9
	var blade_mat := StandardMaterial3D.new()
	blade_mat.albedo_color = Color("aeb8c2")
	blade_mat.roughness = 0.75
	var handle := MeshInstance3D.new()
	var cyl := CapsuleMesh.new()
	cyl.radius = 0.045
	cyl.height = 1.1
	handle.mesh = cyl
	handle.position = Vector3(0, 0.45, 0)
	_pivot.add_child(handle)
	var head := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.3, 0.22, 0.05)   # 一片扁扁的刀片，垂直往前下方
	head.mesh = box
	head.position = Vector3(0, 0.9, -0.16)
	head.rotation_degrees = Vector3(-20, 0, 0)
	head.material_override = blade_mat
	_pivot.add_child(head)
	var knob := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.07
	sph.height = 0.14
	knob.mesh = sph
	knob.position = Vector3(0, 0.96, 0)
	_pivot.add_child(knob)
	handle.material_override = wood
	knob.material_override = wood
