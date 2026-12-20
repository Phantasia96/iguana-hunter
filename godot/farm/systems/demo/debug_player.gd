## 測試用的簡單主角（只在 demo 場景用，正式主角在 player/ 那條線）。
## WASD 移動、滑鼠右鍵拖曳轉鏡頭、E 互動、左鍵用工具、1~5 換工具、Q 換種子、Tab 背包。
extends CharacterBody3D

var tools: Array = ["hand", "hoe", "watering_can", "seeds:carrot", "feed:hay"]
var slot := 0
var held_tool := "hand"
var yaw := 0.0
var cam: Camera3D
var hud: FarmHUD
var target: Node3D
var hand: Node3D            ## 右手，工具掛在這裡
var tool_model: Node3D
var ring: MeshInstance3D    ## 面前目標腳下的光圈
var _swing := 0.0

func _ready() -> void:
	add_to_group("player")
	var col := CollisionShape3D.new()
	var cs := CapsuleShape3D.new()
	cs.radius = 0.3
	cs.height = 1.2
	col.shape = cs
	col.position.y = 0.6
	add_child(col)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.75, 0.95)
	var body := MeshInstance3D.new()
	var bm := CapsuleMesh.new()
	bm.radius = 0.28
	bm.height = 0.8
	body.mesh = bm
	body.material_override = mat
	body.position.y = 0.4
	add_child(body)
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.32
	hm.height = 0.64
	head.mesh = hm
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(1.0, 0.86, 0.76)
	head.material_override = skin
	head.position.y = 1.05
	add_child(head)
	# 兩隻小手
	for side in [-1, 1]:
		var h := MeshInstance3D.new()
		var hs := SphereMesh.new()
		hs.radius = 0.11
		hs.height = 0.22
		h.mesh = hs
		h.material_override = skin
		h.position = Vector3(0.36 * side, 0.45, -0.08)
		add_child(h)
		if side == 1:
			hand = h
	ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.42
	tm.outer_radius = 0.6
	ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(1, 0.85, 0.3, 0.95)
	rm.emission_enabled = true
	rm.emission = Color(1, 0.9, 0.5)
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = rm
	ring.top_level = true
	ring.scale = Vector3(1, 0.15, 1)
	add_child(ring)
	cam = Camera3D.new()
	cam.fov = 55
	add_child(cam)
	_place_cam()
	hud = get_tree().get_first_node_in_group("farm_hud")
	_select(0)

var cam_dist := 3.0          ## 鏡頭距離，滾輪調整（1.8 ~ 7 公尺）

func _place_cam() -> void:
	# 肩膀後方的近距離視角；靠近動物時再推近一點
	var d := cam_dist
	if target is FarmAnimal:
		d *= 0.8
	_cur_dist = lerpf(_cur_dist, d, 0.1)
	var side := Vector3(cos(yaw), 0, -sin(yaw)) * 0.45
	cam.position = Vector3(sin(yaw) * _cur_dist, 0.9 + _cur_dist * 0.45, cos(yaw) * _cur_dist) + side
	# 跟正式主角一樣：鏡頭被牆擋住時拉到牆前面（像 SpringArm）
	if is_inside_tree():
		var pivot := global_position + Vector3(0, 1.4, 0)
		var want := global_transform * cam.position
		var q := PhysicsRayQueryParameters3D.create(pivot, want)
		q.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit:
			cam.global_position = hit.position + (pivot - want).normalized() * 0.25
	cam.look_at(global_position + Vector3(0, 0.9, 0) + side * 1.2 if is_inside_tree() else Vector3.ZERO)

var _cur_dist := 3.0

func _select(i: int) -> void:
	slot = clampi(i, 0, tools.size() - 1)
	held_tool = tools[slot]
	if hud:
		hud.set_hotbar(tools, slot)
	_show_tool()

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m

func _part(parent: Node3D, mesh: Mesh, c: Color, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = _mat(c)
	m.position = pos
	m.rotation_degrees = rot
	parent.add_child(m)
	return m

## 手上的工具（簡單的 Q 版形狀，正式版用主角線的模型）
func _show_tool() -> void:
	if tool_model:
		tool_model.queue_free()
		tool_model = null
	if not hand:
		return
	var t := Node3D.new()
	var wood := Color(0.72, 0.5, 0.32)
	if held_tool == "hoe":
		var stick := CylinderMesh.new()
		stick.top_radius = 0.035; stick.bottom_radius = 0.035; stick.height = 0.9
		_part(t, stick, wood, Vector3(0, 0.3, 0))
		_part(t, FarmMesh.rounded_box(Vector3(0.28, 0.06, 0.14)), Color(0.75, 0.78, 0.82), Vector3(0, 0.72, -0.1), Vector3(0, 90, 0))
	elif held_tool == "watering_can":
		var body := CylinderMesh.new()
		body.top_radius = 0.13; body.bottom_radius = 0.15; body.height = 0.24
		_part(t, body, Color(0.55, 0.75, 0.9), Vector3(0, 0, -0.1))
		var spout := CylinderMesh.new()
		spout.top_radius = 0.03; spout.bottom_radius = 0.04; spout.height = 0.26
		_part(t, spout, Color(0.5, 0.7, 0.88), Vector3(0, 0.06, -0.3), Vector3(-55, 0, 0))
	elif held_tool.begins_with("seeds:"):
		var bag := SphereMesh.new()
		bag.radius = 0.13; bag.height = 0.3
		_part(t, bag, FarmData.item(held_tool).get("color", Color.WHITE), Vector3(0, 0.05, -0.05))
	elif held_tool.begins_with("feed:"):
		_part(t, FarmMesh.rounded_box(Vector3(0.32, 0.18, 0.2)), FarmData.item(held_tool).get("color", Color.WHITE), Vector3(0, 0.05, -0.08))
	else:
		t.free()
		return
	hand.add_child(t)
	tool_model = t

func _do_swing() -> void:
	_swing = 0.35

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode >= KEY_1 and e.keycode <= KEY_5:
			_select(e.keycode - KEY_1)
		elif e.keycode == KEY_Q:
			_cycle_seed()
		elif e.keycode == KEY_E and target:
			target.interact(self)
			_do_swing()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		_do_swing()
		if target:
			target.use_tool(held_tool, self)
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		cam_dist = clampf(cam_dist + (-0.4 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 0.4), 1.8, 7.0)
	elif e is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		yaw -= e.relative.x * 0.01

func _cycle_seed() -> void:
	var st := FarmState.find(self)
	var seeds := FarmData.ITEMS.keys().filter(func(k): return k.begins_with("seeds:"))
	var cur := seeds.find(tools[3])
	for i in seeds.size():
		var k: String = seeds[(cur + 1 + i) % seeds.size()]
		if st.inventory.count(k) > 0:
			tools[3] = k
			break
	_select(slot)

func _physics_process(delta: float) -> void:
	var inp := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if Input.is_key_pressed(KEY_A): inp.x -= 1
	if Input.is_key_pressed(KEY_D): inp.x += 1
	if Input.is_key_pressed(KEY_W): inp.y -= 1
	if Input.is_key_pressed(KEY_S): inp.y += 1
	inp = inp.limit_length(1.0)
	var dir := Vector3(inp.x, 0, inp.y).rotated(Vector3.UP, yaw)
	var spd := 6.0 if Input.is_key_pressed(KEY_SHIFT) else 3.5
	velocity = dir * spd + Vector3.DOWN * 2.0
	move_and_slide()
	if dir.length() > 0.1:
		rotation.y = 0
	_place_cam()
	_find_target()
	# 揮動工具
	_swing = maxf(_swing - delta, 0.0)
	if hand:
		hand.rotation.x = -sin(_swing / 0.35 * PI) * 1.4
	if hud:
		hud.set_hotbar(tools, slot)

## 找面前 2.2 公尺內、現在有事可做的東西
func _find_target() -> void:
	target = null
	var best := 2.2
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	for n: Node3D in get_tree().get_nodes_in_group("farm_interactable"):
		var d := n.global_position - global_position
		d.y = 0
		var dist := d.length()
		if dist < best and (dist < 0.8 or d.normalized().dot(fwd) > 0.2):
			if n.get_interact_prompt(self) != "" or n.get_tool_prompt(held_tool, self) != "":
				best = dist
				target = n
	if hud:
		var parts := PackedStringArray()
		if target:
			var a: String = target.get_interact_prompt(self)
			var b: String = target.get_tool_prompt(held_tool, self)
			if a != "": parts.append(tr("PROMPT_KEY_E") % a)
			if b != "": parts.append(tr("PROMPT_KEY_LMB") % b)
		hud.set_prompt("    ".join(parts))
	ring.visible = target != null
	if target:
		ring.global_position = Vector3(target.global_position.x, 0.04, target.global_position.z)
		var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.006) * 0.08
		var r := 0.75 if target is CropPlot else 1.2
		ring.scale = Vector3(r * pulse, 0.15, r * pulse)
