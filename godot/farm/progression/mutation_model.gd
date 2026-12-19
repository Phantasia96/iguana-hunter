# 依腐化等級換模型的小元件：farm_<species>.glb → farm_<species>_c1/c2/c3.glb。
# 農場系統的 FarmAnimal 已經自己會換；這個給展示場景、戰鬥或其他只需要「顯示一隻動物」的地方用。
class_name MutationModel
extends Node3D

const DIR := "res://assets/farm/"

@export var species := "chicken":
	set(v):
		species = v
		_rebuild()
@export_range(0, 3) var level := 0:
	set(v):
		level = v
		_rebuild()

var model: Node3D

static func path_for(sp: String, lv: int) -> String:
	if lv > 0:
		var p := "%sfarm_%s_c%d.glb" % [DIR, sp, lv]
		if ResourceLoader.exists(p):
			return p
	return "%sfarm_%s.glb" % [DIR, sp]

func _ready() -> void:
	_rebuild()

func _rebuild() -> void:
	if not is_inside_tree():
		return
	if model:
		model.queue_free()
		model = null
	var p := path_for(species, level)
	if not ResourceLoader.exists(p):
		return
	model = (load(p) as PackedScene).instantiate()
	add_child(model)
	var aps := model.find_children("*", "AnimationPlayer", true, false)
	if aps.size() > 0:
		var ap: AnimationPlayer = aps[0]
		var names := ap.get_animation_list()
		var pick := "idle" if "idle" in names else (names[0] if names.size() > 0 else "")
		if pick != "":
			ap.get_animation(pick).loop_mode = Animation.LOOP_LINEAR
			ap.play(pick)
