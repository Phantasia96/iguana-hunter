# 把 Progression 接到農場系統（farm/systems/）上。
# 放一個這個節點到農場場景裡就好，它會自己找：
#   群組 "farm_state"  的 FarmState：錢、背包、night_settle 訊號、存檔
#   群組 "farm_animal" 的 FarmAnimal：fed 訊號、corruption_points / corruption_level / value_mult
# 找不到就什麼都不做，所以單獨跑也不會壞。
class_name FarmBridge
extends Node

const SAVE_KEY := "progression"

var progression: FarmProgression
var farm_state: Node

func _ready() -> void:
	progression = FarmBridge.get_progression(get_tree())
	get_tree().node_added.connect(_on_node_added)
	_hook_farm_state.call_deferred()

func _hook_farm_state() -> void:
	farm_state = get_tree().get_first_node_in_group("farm_state")
	if farm_state:
		progression.wallet = farm_state
		if "inventory" in farm_state and farm_state.inventory:
			progression.inventory = farm_state.inventory
		if farm_state.has_signal("night_settle"):
			farm_state.night_settle.connect(_on_night_settle)
		if farm_state.has_method("register_saveable"):
			farm_state.register_saveable(SAVE_KEY, self)
	for a in get_tree().get_nodes_in_group("farm_animal"):
		_hook_animal(a)

func _on_node_added(n: Node) -> void:
	# 新生的動物：等它進群組後再接
	if n.has_signal("fed"):
		(func(): if n.is_in_group("farm_animal"): _hook_animal(n)).call_deferred()

# 取得 Progression；沒設自動載入的話自動建一個掛在根節點下
static func get_progression(tree: SceneTree) -> FarmProgression:
	var p = tree.root.get_node_or_null("Progression")
	if p == null:
		p = FarmProgression.new()
		p.name = "Progression"
		tree.root.add_child.call_deferred(p)
	return p

static func animal_id(a: Node) -> String:
	var v = a.get("animal_id")
	return str(v) if v != null and str(v) != "" else str(a.get_path())

func _hook_animal(a: Node) -> void:
	var id := animal_id(a)
	progression.register_animal(id, str(a.get("species")))
	if not a.fed.is_connected(_on_fed):
		a.fed.connect(_on_fed)
	_sync(a)

func _on_fed(a: Node, item_id: String) -> void:
	if item_id == FarmProgression.FEED_ITEM:
		progression.apply_feed(animal_id(a))
		_sync(a)

func _on_night_settle(_day: int) -> void:
	progression.resolve_night()
	for a in get_tree().get_nodes_in_group("farm_animal"):
		_sync(a)

# 把隱藏點數、等級、價值倍率寫回動物身上（設定 corruption_level 會讓對方換模型）
func _sync(a: Node) -> void:
	var id := animal_id(a)
	if not progression.animals.has(id):
		return
	var d: Dictionary = progression.animals[id]
	if "corruption_points" in a:
		a.corruption_points = float(d.points)
	if "corruption_level" in a and a.corruption_level != d.level:
		a.corruption_level = d.level
	if "value_mult" in a:
		a.value_mult = progression.value_multiplier(id)

# 存檔交給 FarmState
func get_save_data() -> Dictionary:
	return progression.to_dict()

func load_save_data(d: Dictionary) -> void:
	progression.from_dict(d)
	for a in get_tree().get_nodes_in_group("farm_animal"):
		_hook_animal(a)
