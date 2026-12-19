## 一塊田：自動排出 cols × rows 格 CropPlot。
## auto_water = true 時（階段 2 的自動澆水）每格每晚都當作有澆水。
class_name FarmField
extends Node3D

@export var cols := 4
@export var rows := 3
@export var spacing := 1.1
@export var auto_water := false
@export var settle_order := 10

func _enter_tree() -> void:
	add_to_group("farm_daily")
	add_to_group("farm_saveable")

func _ready() -> void:
	for z in rows:
		for x in cols:
			var p := CropPlot.new()
			p.name = "Plot_%d_%d" % [x, z]
			p.position = Vector3((x - (cols - 1) / 2.0) * spacing, 0, (z - (rows - 1) / 2.0) * spacing)
			add_child(p)

func plots() -> Array:
	return get_children().filter(func(c): return c is CropPlot)

func on_night(report: Dictionary) -> void:
	for p: CropPlot in plots():
		p.grow(report, auto_water)

func get_save_data() -> Dictionary:
	return {auto_water = auto_water, plots = plots().map(func(p): return p.get_save_data())}

func load_save_data(d: Dictionary) -> void:
	auto_water = bool(d.get("auto_water", auto_water))
	var ps := plots()
	var arr: Array = d.get("plots", [])
	for i in mini(ps.size(), arr.size()):
		ps[i].load_save_data(arr[i])
