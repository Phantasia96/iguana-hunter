# Example interactable for the player demo. Real ones live in the farm systems module.
extends Node3D

@export var prompt_key := "DEMO_PET"
@export var alt_prompt_key := ""  ## shown after interacting once (e.g. Open -> Close)
@export var hop := true

var _toggled := false
var _t := 0.0
var _base_y := 0.0


func _ready() -> void:
	add_to_group("farm_interactable")
	_base_y = position.y
	var ap := find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap and ap.has_animation("idle"):
		ap.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
		ap.play("idle")


func get_interact_prompt(_player) -> String:
	return tr(alt_prompt_key if _toggled and alt_prompt_key != "" else prompt_key)


func interact(_player) -> void:
	if alt_prompt_key != "":
		_toggled = not _toggled
		var ap := find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap and ap.has_animation("open"):
			if _toggled: ap.play("open")
			else: ap.play_backwards("open")
	if hop:
		_t = 0.5


func get_tool_prompt(tool_id: String, _player) -> String:
	return tr("DEMO_FEED") if tool_id.begins_with("feed") and prompt_key == "DEMO_PET" else ""


func use_tool(tool_id: String, _player) -> bool:
	print("demo: used ", tool_id, " on ", name)
	return false


func _process(delta: float) -> void:
	if _t > 0.0:
		_t = maxf(_t - delta, 0.0)
		position.y = _base_y + sin((0.5 - _t) / 0.5 * PI) * 0.35
