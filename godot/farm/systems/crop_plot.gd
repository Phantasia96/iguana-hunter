## 一格田：草地 → 鋤頭翻土 → 播種 → 每天澆水長大 → 成熟後按 E 收成。
class_name CropPlot
extends Node3D

signal harvested(plot: CropPlot, item_key: String, amount: int)

enum { GRASS, TILLED, PLANTED }

var state := GRASS
var crop := ""                        ## FarmData.CROPS 的 key
var days_grown := 0
var watered := false
var _soil: Node3D
var _plant: Node3D
var _plant_path := ""

static var _wet_mat: StandardMaterial3D
static var _dry_mat: StandardMaterial3D
static var _mesh: Mesh
static var _grass_mat: StandardMaterial3D
var _grass: MeshInstance3D

static func _soil_mesh() -> Mesh:
	if not _mesh:
		_mesh = FarmMesh.soft_tile(0.92, 0.16, 0.92)
	return _mesh

func _enter_tree() -> void:
	add_to_group("farm_interactable")
	add_to_group("farm_plot")

func _ready() -> void:
	if not _wet_mat:
		_dry_mat = StandardMaterial3D.new()
		_dry_mat.albedo_color = Color(0.62, 0.43, 0.3)
		_dry_mat.roughness = 1.0
		_wet_mat = StandardMaterial3D.new()
		_wet_mat.albedo_color = Color(0.36, 0.24, 0.18)
		_wet_mat.roughness = 0.75
	refresh()

func is_ready() -> bool:
	return state == PLANTED and days_grown >= int(FarmData.CROPS[crop].days)

# ---------- 互動 ----------

func get_interact_prompt(_player = null) -> String:
	if is_ready():
		return tr("PROMPT_HARVEST") % FarmData.display_name(FarmData.CROPS[crop].harvest)
	return ""

func get_tool_prompt(tool_id: String, _player = null) -> String:
	match tool_id:
		"hoe":
			return tr("PROMPT_TILL") if state == GRASS else ""
		"watering_can":
			return tr("PROMPT_WATER") if state != GRASS and not watered and not is_ready() else ""
	if tool_id.begins_with("seeds:") and state == TILLED:
		return tr("PROMPT_PLANT") % FarmData.display_name(tool_id)
	return ""

func interact(_player = null) -> bool:
	if is_ready():
		return harvest()
	return false

func use_tool(tool_id: String, _player = null) -> bool:
	var st := FarmState.find(self)
	match tool_id:
		"hoe":
			if state == GRASS:
				till()
				return true
			return false
		"watering_can":
			if state != GRASS and not watered and not is_ready():
				water()
				return true
			return false
	if tool_id.begins_with("seeds:") and state == TILLED:
		if not st.inventory.remove(tool_id):
			st.say(tr("TOAST_NO_ITEM") % FarmData.display_name(tool_id))
			return false
		plant(FarmData.ITEMS[tool_id].crop)
		return true
	return false

func till() -> void:
	state = TILLED
	refresh()

func plant(crop_id: String) -> void:
	crop = crop_id
	state = PLANTED
	days_grown = 0
	refresh()

func water() -> void:
	watered = true
	refresh()

func harvest() -> bool:
	var c: Dictionary = FarmData.CROPS[crop]
	var st := FarmState.find(self)
	st.inventory.add(c.harvest, c.amount)
	st.say(tr("TOAST_GOT_N") % [FarmData.display_name(c.harvest), c.amount])
	harvested.emit(self, c.harvest, c.amount)
	crop = ""
	state = TILLED
	days_grown = 0
	refresh()
	return true

## 晚上結算：有澆水就長一天（由 FarmField 呼叫）
func grow(report: Dictionary, auto_water := false) -> void:
	if state == PLANTED and (watered or auto_water) and not is_ready():
		days_grown += 1
		report.grown += 1
		if is_ready():
			report.ready_crops += 1
	watered = false
	refresh()

# ---------- 外觀 ----------

func refresh() -> void:
	if not is_inside_tree():
		return
	if not _grass:
		# 還沒翻土的田：淡淡的格子，讓玩家知道這裡可以種
		if not _grass_mat:
			_grass_mat = StandardMaterial3D.new()
			_grass_mat.albedo_color = Color(0.47, 0.66, 0.36)
			_grass_mat.roughness = 1.0
		_grass = MeshInstance3D.new()
		_grass.mesh = FarmMesh.soft_tile(0.92, 0.05, 0.92)
		_grass.material_override = _grass_mat
		add_child(_grass)
	_grass.visible = state == GRASS
	if state == GRASS:
		if _soil:
			_soil.visible = false
	else:
		if not _soil:
			var mi := MeshInstance3D.new()
			mi.mesh = _soil_mesh()
			mi.position.y = 0.02
			_soil = mi
			add_child(_soil)
		_soil.visible = true
		(_soil as MeshInstance3D).material_override = _wet_mat if watered else _dry_mat
	var want := ""
	if state == PLANTED:
		var c: Dictionary = FarmData.CROPS[crop]
		if is_ready():
			want = c.ready
		else:
			var stages: Array = c.stages
			want = stages[mini(stages.size() - 1, days_grown * stages.size() / int(c.days))]
	if want != _plant_path:
		if _plant:
			_plant.queue_free()
			_plant = null
		_plant_path = want
		if want != "":
			_plant = (load(FarmData.KENNEY + want + ".glb") as PackedScene).instantiate()
			_plant.position.y = 0.1
			var s := 2.0 if is_ready() else 1.4 + 0.5 * days_grown / float(FarmData.CROPS[crop].days)
			_plant.scale = Vector3.ONE * s
			add_child(_plant)

func get_save_data() -> Dictionary:
	return {s = state, c = crop, d = days_grown, w = watered}

func load_save_data(d: Dictionary) -> void:
	state = int(d.get("s", GRASS))
	crop = d.get("c", "")
	days_grown = int(d.get("d", 0))
	watered = bool(d.get("w", false))
	refresh()
