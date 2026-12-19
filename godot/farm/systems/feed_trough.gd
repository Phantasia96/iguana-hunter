## 食槽：放在 FarmPen 底下。拿飼料對它用（左鍵），整個圈裡還沒吃的動物都會吃到。
## 多出來的飼料留在槽裡（最多每隻一份），隔天早上自動餵。
class_name FeedTrough
extends Node3D

var stock: Array[String] = []         ## 槽裡的飼料 id
var _hay: Node3D

func _enter_tree() -> void:
	add_to_group("farm_interactable")
	add_to_group("farm_daily")

func _ready() -> void:
	_build()
	_refresh()
	FarmMesh.add_solid(self, 0.95)

func pen() -> FarmPen:
	return get_parent() as FarmPen

func capacity() -> int:
	return maxi(1, pen().animals().size()) if pen() else 4

func get_interact_prompt(_player = null) -> String:
	return ""

func get_tool_prompt(tool_id: String, _player = null) -> String:
	if tool_id.begins_with("feed:"):
		return tr("PROMPT_FILL_TROUGH") % FarmData.display_name(tool_id)
	return ""

func interact(_player = null) -> bool:
	return false

func use_tool(tool_id: String, _player = null) -> bool:
	if not tool_id.begins_with("feed:"):
		return false
	var st := FarmState.find(self)
	var want := (pen().hungry_animals().size() if pen() else 0) + (capacity() - stock.size())
	var poured := 0
	while poured < want:
		var key := st.inventory.take_one_of(tool_id)
		if key == "":
			break
		fill(FarmData.base_id(key))
		poured += 1
	if poured == 0:
		st.say(tr("TOAST_NO_ITEM") % FarmData.display_name(tool_id) if st.inventory.count_base(tool_id) == 0 else tr("TOAST_TROUGH_FULL"))
		return false
	st.say(tr("TOAST_POURED") % [FarmData.display_name(tool_id), poured])
	return true

## 放一份飼料：先餵還沒吃的動物，沒有的話留在槽裡
func fill(item_id: String) -> void:
	var hungry := pen().hungry_animals() if pen() else []
	if hungry.size() > 0:
		(hungry[0] as FarmAnimal).feed(item_id)
	elif stock.size() < capacity():
		stock.append(item_id)
	_refresh()

func on_morning(_report: Dictionary) -> void:
	if not pen():
		return
	for a: FarmAnimal in pen().hungry_animals():
		if stock.is_empty():
			break
		a.feed(stock.pop_front())
	_refresh()

func _refresh() -> void:
	if _hay:
		_hay.visible = stock.size() > 0
		_hay.scale.y = 0.4 + 0.6 * float(stock.size()) / capacity()

func _build() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.72, 0.5, 0.34)
	wood.roughness = 0.95
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.55, 0.37, 0.25)
	dark.roughness = 0.95
	# 圓潤的木槽：外框 + 內側
	for spec in [[Vector3(0, 0.22, 0), Vector3(1.6, 0.36, 0.6), wood], [Vector3(0, 0.3, 0), Vector3(1.4, 0.3, 0.42), dark]]:
		var m := MeshInstance3D.new()
		m.mesh = FarmMesh.rounded_box(spec[1])
		m.material_override = spec[2]
		m.position = spec[0]
		add_child(m)
	for x in [-0.6, 0.6]:
		var leg := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.08
		cm.bottom_radius = 0.1
		cm.height = 0.12
		leg.mesh = cm
		leg.material_override = wood
		leg.position = Vector3(x, 0.06, 0)
		add_child(leg)
	_hay = MeshInstance3D.new()
	var hm: Mesh = FarmMesh.rounded_box(Vector3(1.3, 0.16, 0.36))
	(_hay as MeshInstance3D).mesh = hm
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(0.93, 0.83, 0.42)
	hmat.roughness = 1.0
	(_hay as MeshInstance3D).material_override = hmat
	_hay.position.y = 0.42
	add_child(_hay)

func get_save_data() -> Dictionary:
	return {stock = stock.duplicate()}

func load_save_data(d: Dictionary) -> void:
	stock.clear()
	for s in d.get("stock", []):
		stock.append(str(s))
	_refresh()
