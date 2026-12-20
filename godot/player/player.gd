# Third-person farm player: movement, interact (E), tool use (left click), tool slots (1–5).
#
# How other systems hook in (see player/README.md):
#   - Interactables: put the node in group "farm_interactable" and give it
#       get_interact_prompt(player) -> String   (translated text; "" = not now)
#       interact(player)                         (E key)
#       use_tool(tool_id: String, player) -> bool (left click, optional)
#       get_tool_prompt(tool_id, player) -> String (left-click hint, optional; a node with
#                                                   only this and use_tool is targetable too)
#   - Signals below for anything else (ground hoeing, combat, menus, sounds).
class_name FarmPlayer
extends CharacterBody3D

signal interacted(target: Node3D)
## target may be null (clicked on nothing). ground_point is just in front of the feet.
signal tool_used(tool_id: String, target: Node3D, ground_point: Vector3)
signal held_tool_changed(tool_id: String)
signal target_changed(target: Node3D, prompt: String)
signal menu_requested
signal view_changed(first_person: bool)

const GROUP_INTERACTABLE := "farm_interactable"
const LONG_TOOLS := ["hoe", "pitchfork"]
# Carry pose: lean away from the big chibi head (z) and slightly back (x) so the blade isn't in front of the face.
const LONG_TOOL_CARRY := Vector3(-0.15, 0.0, 0.6)
# Swing pose: shaft continues along the arm, blade leading, so the arc stays outside the head.
const LONG_TOOL_CARRY_SLIDE := -0.32  # hold further up the shaft so the head stays below the face
const LONG_TOOL_SWING := Vector3(PI + 0.3, 0.0, 0.12)  # past PI so the flip goes behind the back, not past the face

@export var walk_speed := 3.2
@export var run_speed := 6.0
@export var acceleration := 14.0
@export var turn_speed := 12.0
@export var jump_velocity := 4.6
@export var interact_range := 2.6
## How far in front of the feet the player "aims" when picking a target (a farm tile is ~1 m).
@export var aim_reach := 1.1
## Tool ids for slots 1–5. Farm systems can replace these with set_tools().
@export var tools: Array[String] = ["hand", "hoe", "watering_can", "seeds:carrot", "feed:hay"]

var held_tool: String = "hand"
var slot := 0
var input_enabled := true
var target: Node3D = null
var target_prompt := ""  ## E prompt of the current target ("" = E does nothing)
var target_tool_prompt := ""  ## left-click prompt from get_tool_prompt(held_tool, player)

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _anim: AnimationPlayer
var _oneshot := 0.0  # seconds left of interact/use_tool animation
var _tool_node: Node3D = null
var _tool_long := false

@onready var model: Node3D = $Model
@onready var camera_rig: PlayerCameraRig = $CameraRig
@onready var hud: PlayerHud = $Hud
@onready var tool_socket: Node3D = $Model.find_child("ToolSocket", true, false)


func _ready() -> void:
	add_to_group("player")
	PlayerInput.ensure_actions()
	PlayerI18n.load_translations()
	_anim = model.find_child("AnimationPlayer", true, false)
	if _anim:
		for n in ["idle", "walk", "run"]:
			if _anim.has_animation(n):
				_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		_anim.play("idle")
	select_slot(0)
	_link_farm_hud.call_deferred()
	_build_target_ring()


func _link_farm_hud() -> void:
	var farm_hud := get_tree().get_first_node_in_group("farm_hud")
	if farm_hud and not has_node("FarmLink"):
		var link := FarmLink.new()
		link.name = "FarmLink"
		link.hud = farm_hud
		add_child(link)


# Soft ring on the ground under the current target.
var _ring: MeshInstance3D

func _build_target_ring() -> void:
	_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.42
	tm.outer_radius = 0.56
	_ring.mesh = tm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 0.88, 0.45, 0.9)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring.material_override = m
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.top_level = true
	_ring.visible = false
	add_child(_ring)


func _update_ring() -> void:
	if _ring == null:
		return
	_ring.visible = target != null
	if target:
		var scr: Script = target.get_script()
		var r := 0.75 if scr and scr.get_global_name() == "CropPlot" else 1.1
		var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.006) * 0.08
		_ring.global_position = Vector3(target.global_position.x, global_position.y + 0.04, target.global_position.z)
		_ring.scale = Vector3(r * pulse, 0.15, r * pulse)


# ---------- public API ----------

func set_tools(ids: Array[String]) -> void:
	tools = ids
	select_slot(clampi(slot, 0, maxi(tools.size() - 1, 0)))


func select_slot(i: int) -> void:
	if i < 0 or i >= tools.size():
		return
	slot = i
	held_tool = tools[i] if tools[i] != "" else "hand"  # an empty quick-bar cell = bare hands
	if held_tool != "hand" and not _has_item(held_tool):
		held_tool = "hand"  # used up (e.g. the last seed): bare hands until restocked
	_show_tool_model(held_tool)
	held_tool_changed.emit(held_tool)


# Inside a farm (FarmState present) a quick-bar item only works while the backpack has it.
func _has_item(key: String) -> bool:
	var st := get_tree().get_first_node_in_group("farm_state") if is_inside_tree() else null
	return st == null or st.inventory.count(key) > 0


## Shows res://assets/farm/farm_tool_<id>.glb in the right hand if that file exists
## ("watering_can" -> farm_tool_watering_can.glb, "seeds:carrot" -> farm_tool_seeds.glb).
func _show_tool_model(tool_id: String) -> void:
	if tool_socket == null:
		return
	for c in tool_socket.get_children():
		c.queue_free()
	_tool_node = null
	_tool_long = false
	var path := "res://assets/farm/farm_tool_%s.glb" % tool_id.get_slice(":", 0)
	if tool_id != "hand" and ResourceLoader.exists(path):
		var m: Node3D = load(path).instantiate()
		# Long-handled tools lean out and forward so they clear the big chibi head.
		_tool_long = tool_id.get_slice(":", 0) in LONG_TOOLS
		m.rotation = LONG_TOOL_CARRY if _tool_long else Vector3.ZERO
		if _tool_long:
			m.position = m.quaternion * Vector3(0, LONG_TOOL_CARRY_SLIDE, 0)
		tool_socket.add_child(m)
		_tool_node = m
		var ap := m.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap and ap.has_animation("idle"):
			ap.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
			ap.play("idle")


## Turn off movement and buttons (menus, dialogue, cutscenes). The camera keeps working.
func set_input_enabled(on: bool) -> void:
	input_enabled = on
	camera_rig.input_enabled = on


## Switch between the over-the-shoulder camera and first person (V key).
## In first person the body faces where the camera looks, so attacks follow the crosshair.
func set_first_person(on: bool) -> void:
	camera_rig.set_first_person(on)
	var head := model.find_child("Head", true, false)
	if head:
		for mi in head.find_children("*", "GeometryInstance3D", true, false):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if on:
		model.rotation.y = camera_rig.yaw + PI
	view_changed.emit(on)


func is_first_person() -> bool:
	return camera_rig.first_person


## Camera mood: 0 = normal day, 1 = night / cellar / boss (lower, closer, narrower).
func set_camera_tension(t: float) -> void:
	camera_rig.set_tension(t)


func play_oneshot(anim_name: String) -> void:
	if _anim and _anim.has_animation(anim_name):
		_anim.stop()
		_anim.play(anim_name, 0.08)
		_oneshot = _anim.get_animation(anim_name).length


## Point in front of the player's feet, e.g. the soil tile a hoe would hit.
func ground_point() -> Vector3:
	return global_position + facing() * aim_reach


func facing() -> Vector3:
	return model.global_transform.basis.z.normalized()


# ---------- input ----------

func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event.is_action_pressed("toggle_view"):
		set_first_person(not camera_rig.first_person)
		return
	if event.is_action_pressed("open_menu"):
		menu_requested.emit()
		return
	for i in 5:
		if event.is_action_pressed("tool_%d" % (i + 1)):
			select_slot(i)
			return
	if event is InputEventMouseButton and event.pressed and tools.size() > 0:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			select_slot((slot + 1) % tools.size())
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			select_slot((slot - 1 + tools.size()) % tools.size())
			return
	if event.is_action_pressed("interact"):
		do_interact()
	elif event.is_action_pressed("use_tool") and camera_rig.is_mouse_captured():
		do_use_tool()


func do_interact() -> void:
	if target == null or target_prompt == "":
		return
	_face_towards(target.global_position)
	play_oneshot("interact")
	camera_rig.focus()
	target.interact(self)
	interacted.emit(target)


func do_use_tool() -> void:
	if _oneshot > 0.0:
		return
	var t := target if (target and target.has_method("use_tool")) else null
	if t:
		_face_towards(t.global_position)
	play_oneshot("interact" if held_tool == "hand" else "use_tool")
	if t:
		t.use_tool(held_tool, self)
	tool_used.emit(held_tool, t, ground_point())


# ---------- per frame ----------

func _physics_process(delta: float) -> void:
	var dir := Vector3.ZERO
	var running := false
	if input_enabled:
		var v := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		var yaw := camera_rig.yaw
		dir = Vector3(v.x, 0, v.y).rotated(Vector3.UP, yaw)
		running = Input.is_action_pressed("run")
		if Input.is_action_just_pressed("jump") and is_on_floor():
			velocity.y = jump_velocity

	var busy := _oneshot > 0.0
	var speed := (run_speed if running else walk_speed) * (0.35 if busy else 1.0)
	var want := dir * speed
	var h := Vector3(velocity.x, 0, velocity.z).move_toward(want, acceleration * delta)
	velocity.x = h.x
	velocity.z = h.z
	if not is_on_floor():
		velocity.y -= _gravity * delta
	move_and_slide()

	if camera_rig.first_person:
		model.rotation.y = camera_rig.yaw + PI  # body follows the view
	elif dir.length() > 0.05:
		var ang := atan2(dir.x, dir.z)
		model.rotation.y = lerp_angle(model.rotation.y, ang, 1.0 - exp(-turn_speed * delta))

	_oneshot = maxf(_oneshot - delta, 0.0)
	_update_tool_pose(delta)
	_update_anim(h.length(), running)
	_update_target()
	_update_ring()


func _update_anim(spd: float, running: bool) -> void:
	if _anim == null or _oneshot > 0.0:
		return
	var want := "idle"
	if spd > 0.3:
		want = "run" if running and spd > walk_speed + 0.3 else "walk"
	if _anim.current_animation != want:
		_anim.play(want, 0.15)
	if want == "walk":
		_anim.speed_scale = clampf(spd / walk_speed, 0.6, 1.3)
	elif want == "run":
		_anim.speed_scale = clampf(spd / run_speed, 0.7, 1.2)
	else:
		_anim.speed_scale = 1.0


func _update_tool_pose(delta: float) -> void:
	if _tool_node == null or not _tool_long:
		return
	var swinging := _oneshot > 0.12 and _anim and _anim.current_animation == "use_tool"
	var want := Quaternion.from_euler(LONG_TOOL_SWING if swinging else LONG_TOOL_CARRY)
	var k := 1.0 - exp(-30.0 * delta)
	_tool_node.quaternion = _tool_node.quaternion.slerp(want, k)
	var want_pos := Vector3.ZERO if swinging else want * Vector3(0, LONG_TOOL_CARRY_SLIDE, 0)
	_tool_node.position = _tool_node.position.lerp(want_pos, k)


func _update_target() -> void:
	var best: Node3D = null
	var best_score := INF
	var best_prompt := ""
	var best_tool_prompt := ""
	var me := global_position
	var fwd := facing()
	var aim := me + fwd * aim_reach
	for n in get_tree().get_nodes_in_group(GROUP_INTERACTABLE):
		var node := n as Node3D
		if node == null or not node.is_visible_in_tree():
			continue
		var d := node.global_position - me
		d.y = 0
		var dist := d.length()
		if dist > interact_range:
			continue
		var dot := fwd.dot(d / dist) if dist > 0.01 else 1.0
		if dot < 0.0 and dist > 1.2:
			continue  # behind us and not right next to us
		# Score by distance to the spot just in front of the feet, so the tile you face wins
		# over one beside you (same spot FarmState uses for ground clicks).
		var a := node.global_position - aim
		a.y = 0
		var score := a.length()
		if score >= best_score:
			continue
		var p: String = node.get_interact_prompt(self) if node.has_method("get_interact_prompt") and node.has_method("interact") else ""
		var tp: String = node.get_tool_prompt(held_tool, self) if node.has_method("get_tool_prompt") else ""
		if p == "" and tp == "":
			continue
		best = node
		best_score = score
		best_prompt = p
		best_tool_prompt = tp
	if best != target or best_prompt != target_prompt or best_tool_prompt != target_tool_prompt:
		target = best
		target_prompt = best_prompt
		target_tool_prompt = best_tool_prompt
		target_changed.emit(target, target_prompt)


func _face_towards(p: Vector3) -> void:
	if camera_rig.first_person:
		return  # aim stays where the player looks
	var d := p - global_position
	if Vector2(d.x, d.z).length() > 0.05:
		model.rotation.y = atan2(d.x, d.z)
