## 可以按 E 開關的門：動物圈的柵門、小屋的門。
## 關著的時候擋人，打開時往裡面轉 95 度（門板本身還是實體）。
class_name SwingDoor
extends Node3D

signal toggled(door: SwingDoor, is_open: bool)

@export var width := 2.0
@export var kind := "gate"            ## "gate" 柵門、"door" 木門
@export var is_open := false

var pivot: Node3D
var _tween: Tween

func _enter_tree() -> void:
	add_to_group("farm_interactable")

func _ready() -> void:
	pivot = Node3D.new()
	pivot.name = "Pivot"
	pivot.position.x = -width / 2   # 鉸鍊在左邊
	add_child(pivot)
	var panel: Node3D
	if kind == "gate" and ResourceLoader.exists(FarmData.FARM + "farm_fence_gate.glb"):
		panel = (load(FarmData.FARM + "farm_fence_gate.glb") as PackedScene).instantiate()
		panel.scale.x = width / 1.7
	else:
		panel = _door_panel()
	panel.position.x = width / 2
	pivot.add_child(panel)
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	var h := 1.2 if kind == "gate" else 2.1
	bs.size = Vector3(width - 0.1, h, 0.22)
	col.shape = bs
	col.position = Vector3(width / 2, h / 2, 0)
	body.add_child(col)
	pivot.add_child(body)
	pivot.rotation.y = deg_to_rad(-95.0) if is_open else 0.0

func _door_panel() -> Node3D:
	var n := Node3D.new()
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.62, 0.42, 0.3)
	wood.roughness = 0.95
	var m := MeshInstance3D.new()
	m.mesh = FarmMesh.rounded_box(Vector3(width - 0.08, 2.0, 0.14))
	m.material_override = wood
	m.position.y = 1.02
	n.add_child(m)
	var knob := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.12
	knob.mesh = sm
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.95, 0.78, 0.4)
	knob.material_override = gold
	knob.position = Vector3(width / 2 - 0.22, 1.0, 0.1)
	n.add_child(knob)
	return n

func get_interact_prompt(_player = null) -> String:
	if kind == "door":
		return tr("PROMPT_CLOSE_DOOR") if is_open else tr("PROMPT_OPEN_DOOR")
	return tr("PROMPT_CLOSE_GATE") if is_open else tr("PROMPT_OPEN_GATE")

func get_tool_prompt(_tool_id: String, _player = null) -> String:
	return ""

func use_tool(_tool_id: String, _player = null) -> bool:
	return false

func interact(_player = null) -> bool:
	set_open(not is_open)
	return true

func set_open(v: bool, instant := false) -> void:
	is_open = v
	var target := deg_to_rad(-95.0) if v else 0.0
	if _tween:
		_tween.kill()
	if instant or not is_inside_tree():
		if pivot:
			pivot.rotation.y = target
	else:
		_tween = create_tween()
		_tween.tween_property(pivot, "rotation:y", target, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	toggled.emit(self, v)
