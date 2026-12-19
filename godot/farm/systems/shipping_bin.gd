## 出貨箱：按 E 把背包裡所有產品放進去，晚上睡覺時結算成錢。
class_name ShippingBin
extends Node3D

signal shipped(items: Dictionary)

@export var settle_order := 0
@export var price_mult := 1.0         ## 市集攤位之類的加價（增量系統可以改）

var pending: Dictionary = {}          ## 物品 key -> 數量
var _label: Label3D

func _enter_tree() -> void:
	add_to_group("farm_interactable")
	add_to_group("farm_daily")
	add_to_group("farm_saveable")
	add_to_group("shipping_bin")

func _ready() -> void:
	var crate: Node3D = (load(FarmData.FARM + "farm_crate.glb") as PackedScene).instantiate()
	crate.scale = Vector3.ONE * 1.3
	add_child(crate)
	FarmMesh.add_solid(self, 0.95)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 56
	_label.outline_size = 14
	_label.modulate = Color(1, 0.97, 0.85)
	_label.outline_modulate = Color(0.35, 0.24, 0.18)
	_label.position.y = 1.6
	add_child(_label)
	_refresh()

func pending_value() -> int:
	var v := 0
	for k in pending:
		v += FarmData.sell_price(k) * pending[k]
	return int(round(v * price_mult))

func get_interact_prompt(_player = null) -> String:
	var st := FarmState.find(self)
	for k in st.inventory.items:
		if FarmData.is_shippable(k):
			return tr("PROMPT_SHIP")
	return ""

func get_tool_prompt(_tool_id: String, _player = null) -> String:
	return ""

func interact(_player = null) -> bool:
	var st := FarmState.find(self)
	var moved := {}
	for k in st.inventory.items.keys():
		if FarmData.is_shippable(k):
			var n := st.inventory.count(k)
			st.inventory.remove(k, n)
			pending[k] = pending.get(k, 0) + n
			moved[k] = n
	if moved.is_empty():
		return false
	var total := 0
	for k in moved:
		total += moved[k]
	st.say(tr("TOAST_SHIPPED") % [total, pending_value()])
	shipped.emit(moved)
	_refresh()
	return true

func use_tool(_tool_id: String, _player = null) -> bool:
	return false

func on_night(report: Dictionary) -> void:
	if pending.is_empty():
		return
	var st := FarmState.find(self)
	var v := pending_value()
	st.money += v   # money_changed 由 FarmState 在結算後統一發
	report.income += v
	for k in pending:
		report.shipped[k] = report.shipped.get(k, 0) + pending[k]
	pending.clear()
	_refresh()

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		_refresh()

func _refresh() -> void:
	if _label:
		_label.text = ("$%d" % pending_value()) if not pending.is_empty() else tr("LABEL_SHIPPING_BIN")

func get_save_data() -> Dictionary:
	return {pending = pending.duplicate()}

func load_save_data(d: Dictionary) -> void:
	pending.clear()
	var p: Dictionary = d.get("pending", {})
	for k in p:
		pending[k] = int(p[k])
	_refresh()
