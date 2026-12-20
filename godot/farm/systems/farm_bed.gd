## 床：按 E 睡覺，結束這一天。
class_name FarmBed
extends Node3D

func _enter_tree() -> void:
	add_to_group("farm_interactable")

func _part(mesh: Mesh, c: Color, pos: Vector3) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.roughness = 0.95
	m.material_override = mat
	m.position = pos
	add_child(m)

func _ready() -> void:
	if get_child_count() == 0:
		# Q 版木床：床架、床墊、粉紅被子、枕頭（床頭朝 -z）
		_part(_box(1.1, 0.3, 2.0), Color(0.62, 0.42, 0.3), Vector3(0, 0.2, 0))
		_part(_box(1.2, 0.9, 0.16), Color(0.62, 0.42, 0.3), Vector3(0, 0.45, -1.0))
		_part(_box(1.0, 0.18, 1.85), Color(0.98, 0.96, 0.92), Vector3(0, 0.44, 0))
		_part(_box(1.04, 0.12, 1.2), Color(0.93, 0.62, 0.68), Vector3(0, 0.55, 0.32))
		_part(FarmMesh.rounded_box(Vector3(0.7, 0.16, 0.36)), Color(1, 1, 1), Vector3(0, 0.6, -0.68))
	FarmMesh.add_solid(self, 0.95)

func _box(x: float, y: float, z: float) -> Mesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b

func get_interact_prompt(_player = null) -> String:
	return tr("PROMPT_SLEEP")

func get_tool_prompt(_tool_id: String, _player = null) -> String:
	return ""

func interact(_player = null) -> bool:
	FarmState.find(self).sleep()
	return true

func use_tool(_tool_id: String, _player = null) -> bool:
	return false
