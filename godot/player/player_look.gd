# Hair style and colours for the player model. Works in the editor too (@tool), so
# changing these in the Inspector updates the 3D view right away.
@tool
class_name PlayerLook
extends Node

const HAIR_STYLES := ["Short", "Bob", "Ponytail", "Buns"]
## Palettes for a character creator. Index into these, or set any Color directly.
const HAIR_COLORS := [Color("7a5440"), Color("3b2c2a"), Color("d9a45b"), Color("c4664f"), Color("e9e1d6"), Color("8a7fc4")]
const OUTFIT_COLORS := [Color("8fb1d9"), Color("e89a9a"), Color("9fcf9a"), Color("f2cf7a"), Color("b59ad6"), Color("f2e6c9")]

@export_enum("Short", "Bob", "Ponytail", "Buns") var hair_style := "Short":
	set(v): hair_style = v; _apply()
@export var hair_color := Color("7a5440"):
	set(v): hair_color = v; _apply()
@export var shirt_color := Color("f2e6c9"):
	set(v): shirt_color = v; _apply()
@export var overalls_color := Color("8fb1d9"):
	set(v): overalls_color = v; _apply()
@export var shoes_color := Color("8a5f48"):
	set(v): shoes_color = v; _apply()
## The imported farm_player.glb instance.
@export var model_path: NodePath = ^"../Model"

var _mats := {}


func _ready() -> void:
	_apply()


func to_dict() -> Dictionary:
	return {"hair_style": hair_style, "hair_color": hair_color.to_html(false),
		"shirt_color": shirt_color.to_html(false), "overalls_color": overalls_color.to_html(false),
		"shoes_color": shoes_color.to_html(false)}


func from_dict(d: Dictionary) -> void:
	hair_style = d.get("hair_style", hair_style)
	hair_color = Color(d.get("hair_color", hair_color.to_html(false)))
	shirt_color = Color(d.get("shirt_color", shirt_color.to_html(false)))
	overalls_color = Color(d.get("overalls_color", overalls_color.to_html(false)))
	shoes_color = Color(d.get("shoes_color", shoes_color.to_html(false)))


func _apply() -> void:
	if not is_inside_tree():
		return
	var model := get_node_or_null(model_path)
	if model == null:
		return
	for s in HAIR_STYLES:
		var n := model.find_child("Hair_" + s, true, false) as Node3D
		if n:
			n.visible = (s == hair_style)
	var colors := {"Hair": hair_color, "Shirt": shirt_color, "Overalls": overalls_color, "Shoes": shoes_color}
	_recolor(model, colors)


func _recolor(n: Node, colors: Dictionary) -> void:
	if n is MeshInstance3D and n.mesh:
		for i in n.mesh.get_surface_count():
			var base: Material = n.mesh.surface_get_material(i)
			if base and colors.has(base.resource_name):
				n.set_surface_override_material(i, _slot_material(base, colors[base.resource_name]))
	for c in n.get_children():
		_recolor(c, colors)


# One shared material per slot, so every hair mesh uses the same instance.
func _slot_material(base: Material, col: Color) -> Material:
	var key: String = base.resource_name
	if not _mats.has(key):
		_mats[key] = base.duplicate()
	var m: BaseMaterial3D = _mats[key]
	m.albedo_color = col
	return m
