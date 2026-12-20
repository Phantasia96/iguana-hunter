# Glue between FarmPlayer and the farm systems' HUD (farm/systems/farm_hud.gd).
# The player adds this automatically when a node in group "farm_hud" exists, so farm scenes
# only need to instance res://player/player.tscn. Without a farm HUD, nothing here runs.
#   - one HUD: our prompt and the 5-cell quick bar are shown by the farm HUD
#   - the quick bar holds backpack items; the player drags them in from the backpack (Tab)
#   - while a farm panel (backpack, shop, sleep report) is open the player stands still,
#     and the mouse goes back to the camera when it closes (no extra click needed)
class_name FarmLink
extends Node

const START_TOOLS := ["hoe", "watering_can"]
const DEFAULT_BAR := ["hoe", "watering_can", "seeds:carrot", "feed:hay", ""]

var player: FarmPlayer
var hud: Node
var state: Node
var _panel_was_open := false
var _mouse_was_captured := false


func _ready() -> void:
	player = get_parent() as FarmPlayer
	state = get_tree().get_first_node_in_group("farm_state")
	player.hud.set_own_widgets_visible(false)
	if state:
		for t in START_TOOLS:
			if state.inventory.count(t) == 0:
				state.inventory.add(t)
		if state.has_method("register_saveable"):
			state.register_saveable("player_quick_bar", self)
	var bar: Array[String] = []
	bar.assign(DEFAULT_BAR)
	player.set_tools(bar)
	player.select_slot(0)
	player.held_tool_changed.connect(func(_t): _push_hotbar())
	hud.hotbar_edited.connect(_on_bar_edited)
	hud.hotbar_selected.connect(func(i): player.select_slot(i))
	if state:
		state.inventory.changed.connect(func(_k, _c): _fix_empty_tool())
	_push_hotbar()


func _process(_delta: float) -> void:
	if not is_instance_valid(hud):
		return
	var open: bool = hud.any_panel_open()
	if open != _panel_was_open:
		_panel_was_open = open
		player.set_input_enabled(not open)
		if open:
			_mouse_was_captured = player.camera_rig.is_mouse_captured() or _mouse_was_captured
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif _mouse_was_captured:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			_mouse_was_captured = false
	var parts := PackedStringArray()
	if player.target_prompt != "":
		parts.append(tr("PROMPT_KEY_E") % player.target_prompt)
	if player.target_tool_prompt != "":
		parts.append(tr("PROMPT_KEY_LMB") % player.target_tool_prompt)
	hud.set_prompt("    ".join(parts))


func _on_bar_edited(t: Array) -> void:
	var bar: Array[String] = []
	for k in t:
		bar.append(str(k) if k != null else "")
	player.set_tools(bar)


# A stack that ran out (last seed planted) leaves the cell showing ×0; hands are empty meanwhile.
func _fix_empty_tool() -> void:
	var k: String = player.tools[player.slot] if player.slot < player.tools.size() else ""
	var want := k if (k != "" and state.inventory.count(k) > 0) else "hand"
	if want != player.held_tool:
		player.select_slot(player.slot)


func _push_hotbar() -> void:
	if is_instance_valid(hud):
		hud.set_hotbar(player.tools, player.slot)


# ---------- save (FarmState extra) ----------

func get_save_data() -> Dictionary:
	return {"bar": player.tools.duplicate(), "slot": player.slot}


func load_save_data(d: Dictionary) -> void:
	var bar: Array[String] = []
	for k in d.get("bar", DEFAULT_BAR):
		bar.append(str(k))
	player.set_tools(bar)
	player.select_slot(int(d.get("slot", 0)))
