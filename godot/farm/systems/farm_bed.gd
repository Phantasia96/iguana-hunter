## 床：按 E 睡覺，結束這一天。
class_name FarmBed
extends Node3D

func _enter_tree() -> void:
	add_to_group("farm_interactable")

func _ready() -> void:
	if get_child_count() == 0:
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.2, 0.45, 2.0)
		b.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.95, 0.75, 0.78)
		b.material_override = m
		b.position.y = 0.22
		add_child(b)
	FarmMesh.add_solid(self, 0.95)

func get_interact_prompt(_player = null) -> String:
	return tr("PROMPT_SLEEP")

func get_tool_prompt(_tool_id: String, _player = null) -> String:
	return ""

func interact(_player = null) -> bool:
	FarmState.find(self).sleep()
	return true

func use_tool(_tool_id: String, _player = null) -> bool:
	return false
