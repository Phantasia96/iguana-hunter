# Glue between FarmPlayer and the farm systems' HUD (farm/systems/farm_hud.gd).
# The player adds this automatically when a node in group "farm_hud" exists, so farm scenes
# only need to instance res://player/player.tscn. Without a farm HUD, nothing here runs.
#   - one HUD: our prompt and hotbar go into the farm HUD (it shows seed/feed counts)
#   - Q cycles the seed slot through seeds you own
#   - while a farm panel (backpack, shop, sleep report) is open, the player stands still
class_name FarmLink
extends Node

var player: FarmPlayer
var hud: Node
var _panel_was_open := false
var _refresh := 0.0


func _ready() -> void:
	player = get_parent() as FarmPlayer
	player.hud.set_own_widgets_visible(false)
	player.held_tool_changed.connect(func(_t): _push_hotbar())
	_push_hotbar()


func _process(delta: float) -> void:
	if not is_instance_valid(hud):
		return
	var open: bool = hud.any_panel_open()
	if open != _panel_was_open:
		_panel_was_open = open
		player.set_input_enabled(not open)
		if open:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh -= delta
	if _refresh <= 0.0:
		_refresh = 0.3  # counts change when planting / feeding
		_push_hotbar()
	var parts := PackedStringArray()
	if player.target_prompt != "":
		parts.append(tr("PROMPT_KEY_E") % player.target_prompt)
	if player.target_tool_prompt != "":
		parts.append(tr("PROMPT_KEY_LMB") % player.target_tool_prompt)
	hud.set_prompt("    ".join(parts))


func _unhandled_input(e: InputEvent) -> void:
	if player.input_enabled and e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_Q:
		_cycle_seed()


func _push_hotbar() -> void:
	if is_instance_valid(hud):
		hud.set_hotbar(player.tools, player.slot)


func _cycle_seed() -> void:
	var state := get_tree().get_first_node_in_group("farm_state")
	if state == null or not ResourceLoader.exists("res://farm/systems/farm_data.gd"):
		return
	var idx := -1
	for i in player.tools.size():
		if player.tools[i].begins_with("seeds:"):
			idx = i
			break
	if idx < 0:
		return
	var data: Script = load("res://farm/systems/farm_data.gd")
	var seeds: Array = data.ITEMS.keys().filter(func(k): return k.begins_with("seeds:"))
	var cur := seeds.find(player.tools[idx])
	for i in seeds.size():
		var k: String = seeds[(cur + 1 + i) % seeds.size()]
		if state.inventory.count(k) > 0:
			var t := player.tools.duplicate()
			t[idx] = k
			player.set_tools(t)
			return
