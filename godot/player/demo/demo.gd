# Player test yard: flat grass, a few farm props and animals to walk up to and press E on.
extends Node3D

const FARM := "res://assets/farm/"
var I := preload("res://player/demo/demo_interactable.gd")


func _ready() -> void:
	PlayerI18n.load_translations()
	_ground()
	_prop("farm_barn", Vector3(-6, 0, -9), 0.3)
	_prop("farm_silo", Vector3(-11, 0, -8), 0.0)
	_prop("farm_windmill", Vector3(10, 0, -12), -0.4)
	_prop("farm_tree", Vector3(7, 0, -3), 0.0)
	_prop("farm_tree", Vector3(-10, 0, 3), 1.0)
	_prop("farm_haystack", Vector3(4, 0, -7), 0.4)
	for i in 6:
		_prop("farm_fence", Vector3(-3 + i * 2, 0, 9), 0.0)
	_prop("farm_fence_post", Vector3(9, 0, 9), 0.0)
	_thing("farm_fence_gate", Vector3(-5, 0, 9), 0.0, "DEMO_OPEN", "DEMO_CLOSE", false)
	_thing("farm_chicken", Vector3(1.5, 0, -2.5), 2.6, "DEMO_PET")
	_thing("farm_pig", Vector3(-2.2, 0, -3), 0.7, "DEMO_PET")
	_thing("farm_sheep", Vector3(3.5, 0, 0.5), -1.8, "DEMO_PET")
	_thing("farm_cow", Vector3(-4, 0, 0), 1.4, "DEMO_PET")
	_thing("farm_dog", Vector3(1.2, 0, 1.8), 3.6, "DEMO_PET")
	_thing("farm_crate", Vector3(0, 0, -5.5), 0.2, "DEMO_PICK_UP")
	var help := Label.new()
	help.text = "DEMO_HELP"
	help.position = Vector2(16, 12)
	help.add_theme_font_size_override("font_size", 18)
	help.add_theme_color_override("font_outline_color", Color(0.15, 0.1, 0.08))
	help.add_theme_constant_override("outline_size", 5)
	var cl := CanvasLayer.new(); cl.add_child(help); add_child(cl)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode == KEY_F1:
		TranslationServer.set_locale("en" if TranslationServer.get_locale().begins_with("zh") else "zh_TW")


func _ground() -> void:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new(); box.size = Vector3(80, 1, 80)
	col.shape = box; col.position.y = -0.5
	body.add_child(col)
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(80, 80)
	var m := StandardMaterial3D.new(); m.albedo_color = Color("9fcf7a"); m.roughness = 1.0
	pm.material = m
	mi.mesh = pm
	body.add_child(mi)
	add_child(body)


func _prop(n: String, p: Vector3, ry: float) -> Node3D:
	var s: Node3D = load(FARM + n + ".glb").instantiate()
	s.position = p; s.rotation.y = ry
	add_child(s)
	if n in ["farm_barn", "farm_silo", "farm_windmill", "farm_tree", "farm_haystack", "farm_fence", "farm_fence_post"]:
		_solid(s)
	return s


func _thing(n: String, p: Vector3, ry: float, key: String, alt := "", hop := true) -> Node3D:
	var holder := Node3D.new()
	holder.name = n.trim_prefix("farm_").capitalize()
	holder.set_script(I)
	holder.prompt_key = key
	holder.alt_prompt_key = alt
	holder.hop = hop
	holder.position = p; holder.rotation.y = ry
	holder.add_child(load(FARM + n + ".glb").instantiate())
	add_child(holder)
	return holder


# Rough box collider from the visual bounds so the player bumps into big props.
func _solid(n: Node3D) -> void:
	var aabb := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (n.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb()
		aabb = b if first else aabb.merge(b)
		first = false
	if first:
		return
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new(); box.size = aabb.size * Vector3(0.85, 1, 0.85)
	col.shape = box; col.position = aabb.get_center()
	body.add_child(col)
	n.add_child(body)
