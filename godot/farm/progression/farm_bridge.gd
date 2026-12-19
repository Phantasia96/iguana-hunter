# 把 Progression 接到農場系統（farm/systems/）上。
# 放一個這個節點到農場場景裡就好，它會自己找：
#   群組 "farm_state"  的 FarmState：錢、背包、night_settle 訊號、存檔
#   群組 "farm_animal" 的 FarmAnimal：fed 訊號、corruption_points / corruption_level / value_mult
# 找不到就什麼都不做，所以單獨跑也不會壞。
class_name FarmBridge
extends Node

const SAVE_KEY := "progression"
# 第 2、3、4 塊田蓋在第一塊田的哪裡（相對位置）
const FIELD_OFFSETS := {field_2 = Vector3(0, 0, -4.4), field_3 = Vector3(0, 0, 4.4), field_4 = Vector3(-6.5, 0, -4.4)}
const BROWN := Color(0.4, 0.27, 0.2)

var progression: FarmProgression
var farm_state: Node
var _dog_mood := ""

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
	if farm_state:
		add_to_group("farm_shop_section")
		_grant_existing()
		_apply_all()
		progression.unlocked.connect(_on_unlocked)
		progression.stage_changed.connect(_on_stage)
		progression.night_resolved.connect(_on_night_report)
		if farm_state.has_signal("day_started"):
			farm_state.day_started.connect(_on_day_started)
		_dog_mood = progression.dog_mood()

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
	if farm_state:
		_grant_existing()
		_apply_all()
		_dog_mood = progression.dog_mood()

# ───────── 解鎖在農場裡的效果 ─────────

func _say(text: String) -> void:
	if farm_state and farm_state.has_method("say"):
		farm_state.say(text)

func _pens(species: String) -> Array:
	return get_tree().get_nodes_in_group("farm_pen").filter(func(p): return p.species == species)

func _fields() -> Array:
	return get_tree().get_nodes_in_group("farm_daily").filter(func(n): return n is FarmField)

# 場景裡本來就蓋好的東西直接算已解鎖（不花錢）
func _grant_existing() -> void:
	if not _pens("pig").is_empty():
		progression.grant("pig_pen")
	if not _pens("sheep").is_empty():
		progression.grant("sheep_pen")
	for p in get_tree().get_nodes_in_group("farm_pen"):
		if p.has_method("trough") and p.trough() != null:
			progression.grant("feed_trough")
			break

# 開場或讀檔後，把已解鎖的效果套一遍（可以重複呼叫）
func _apply_all() -> void:
	if not progression.is_unlocked("crop_turnip"):
		farm_state.shop_items.erase("seeds:turnip")
	for d in UnlockData.LIST:
		if progression.is_unlocked(d.id):
			_apply(d.id, false)

func _on_unlocked(id: String) -> void:
	_apply(id, true)
	_say(FarmI18n.f("TOAST_UNLOCKED", tr(UnlockData.name_key(id))))

func _on_stage(stage: int) -> void:
	_say(FarmI18n.f("TOAST_STAGE", tr("STAGE_%d" % stage)))

func _apply(id: String, fresh: bool) -> void:
	match id:
		"crop_turnip":
			if not "seeds:turnip" in farm_state.shop_items:
				farm_state.shop_items.insert(mini(1, farm_state.shop_items.size()), "seeds:turnip")
		"field_2", "field_3", "field_4":
			_spawn_field(id)
		"chicken_2":
			# 只在剛買的時候加；讀檔時雞已經在雞舍的存檔裡
			if fresh:
				for p in _pens("chicken"):
					p.add_animal("chicken")
					break
		"auto_sprinkler":
			for f in _fields():
				f.auto_water = true
		"cellar_key":
			var item: Dictionary = FarmData.ITEMS.get(FarmProgression.FEED_ITEM, {})
			item.buy = UnlockData.get_def("improved_feed").cost
			if not FarmProgression.FEED_ITEM in farm_state.shop_items:
				farm_state.shop_items.append(FarmProgression.FEED_ITEM)

func _spawn_field(id: String) -> void:
	var fields := _fields()
	if fields.is_empty():
		return
	var first: FarmField = fields[0]
	var parent := first.get_parent()
	var node_name := "Field_" + id.get_slice("_", 1)
	if parent.has_node(node_name):
		return
	var f := FarmField.new()
	f.name = node_name
	f.cols = first.cols
	f.rows = first.rows
	f.auto_water = progression.is_unlocked("auto_sprinkler")
	f.position = first.position + FIELD_OFFSETS[id]
	parent.add_child(f)

# 撿蛋籃：每天早上自動把雞蛋收進背包
func _on_day_started(_day: int, _report: Dictionary) -> void:
	if not progression.is_unlocked("egg_basket"):
		return
	for p in _pens("chicken"):
		for a in p.animals():
			if a.product_ready != "":
				a.collect()

func _on_night_report(r: Dictionary) -> void:
	if not r.changed.is_empty():
		_say(tr("NIGHT_CHANGED"))
	var mood := progression.dog_mood()
	if mood != _dog_mood:
		_dog_mood = mood
		_say(tr("DOG_" + mood.to_upper()))

# ───────── 商店裡的「農場升級」區（FarmHUD 開商店時呼叫）─────────

func fill_shop(list: VBoxContainer, hud: Node) -> void:
	list.add_child(HSeparator.new())
	var title := _shop_label(tr("UI_UPGRADES_TITLE"), 28)
	list.add_child(title)
	var st := tr("STAGE_%d" % progression.stage)
	if progression.items_to_next_stage() > 0:
		st += "　" + FarmI18n.f("UI_NEXT_STAGE", progression.items_to_next_stage())
	list.add_child(_shop_label(st, 20))
	for d in progression.available_unlocks():
		if d.kind == "item":
			continue
		var id: String = d.id
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var n := _shop_label(tr(UnlockData.name_key(id)), 22)
		n.custom_minimum_size.x = 260
		n.tooltip_text = tr(UnlockData.desc_key(id))
		n.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(n)
		row.add_child(_shop_label("$%d" % d.cost, 22))
		var b := Button.new()
		var reqs_ok := true
		for r in d.get("requires", []):
			reqs_ok = reqs_ok and progression.is_unlocked(r)
		b.text = tr("UI_BUY") if reqs_ok else tr("UI_LOCKED")
		b.disabled = not progression.can_unlock(id)
		b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(func():
			if progression.unlock(id):
				hud.open_shop())
		row.add_child(b)
		var desc := _shop_label(tr(UnlockData.desc_key(id)), 16)
		desc.modulate.a = 0.7
		row.add_child(desc)
		list.add_child(row)
	if OS.is_debug_build():
		var cheat := Button.new()
		cheat.text = tr("UI_DEBUG_MONEY")
		cheat.flat = true
		cheat.pressed.connect(func():
			progression.add_money(1000)
			hud.open_shop())
		list.add_child(cheat)

func _shop_label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", BROWN)
	l.add_theme_font_size_override("font_size", size)
	return l
