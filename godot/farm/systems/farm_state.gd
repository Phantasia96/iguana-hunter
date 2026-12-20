## 農場的中心：時鐘、錢、背包、睡覺結算、存檔。
## 場景裡放一個就好（在 group "farm_state"），其他節點用 FarmState.find(self) 拿到它。
##
## 每天結算的順序（sleep() 時）：
##   1. night_settle(day)       ← 腐化系統可以在這裡擲機率
##   2. group "farm_daily" 的 on_night(report)   出貨箱結算、作物生長、動物產出
##   3. 時鐘換到隔天 6:00
##   4. group "farm_daily" 的 on_morning(report) 食槽自動餵剩下的飼料
##   5. day_started(day, report) ← 介面顯示結算畫面
##   6. 自動存檔
class_name FarmState
extends Node

signal money_changed(money: int)
signal night_settle(day: int)
signal day_started(day: int, report: Dictionary)
signal toast(text: String)            ## 給介面顯示的小訊息（已翻譯）

const SAVE_PATH := "user://farm_save.json"
const TRANSLATIONS := ["res://farm/systems/i18n/farm_systems.en.translation",
	"res://farm/systems/i18n/farm_systems.zh_TW.translation"]

@export var start_money := 500
@export var autosave := true
@export var save_path := SAVE_PATH

var money := 0
## 商店賣的東西（物品 key）。增量系統解鎖時往裡面加。
var shop_items: Array[String] = ["seeds:carrot", "seeds:turnip", "feed:hay"]
var inventory := FarmInventory.new()
var clock: FarmClock
var _saveables := {}                  ## key -> Object（get_save_data / load_save_data）
var _sleeping := false

static func find(from: Node) -> FarmState:
	return from.get_tree().get_first_node_in_group("farm_state") as FarmState

static func load_translations() -> void:
	for p in TRANSLATIONS:
		if ResourceLoader.exists(p):
			var t: Translation = load(p)
			if not TranslationServer.get_translation_object(t.locale) or TranslationServer.get_translation_object(t.locale).get_message("HUD_DAY") == &"":
				TranslationServer.add_translation(t)

func _enter_tree() -> void:
	add_to_group("farm_state")
	load_translations()

func _ready() -> void:
	money = start_money
	clock = get_node_or_null("Clock")
	if clock == null:
		clock = FarmClock.new()
		clock.name = "Clock"
		add_child(clock)
	clock.pass_out.connect(func(): sleep(true))
	get_tree().node_added.connect(_on_node_added)
	for p in get_tree().get_nodes_in_group("player"):
		_hook_player(p)

# ---------- 主角左鍵沒有對準東西時，用腳前的地點找目標 ----------

func _on_node_added(n: Node) -> void:
	if n.has_signal("tool_used"):
		_hook_player.call_deferred(n)

func _hook_player(p: Node) -> void:
	if p.has_signal("tool_used") and not p.tool_used.is_connected(_on_player_tool_used):
		p.tool_used.connect(_on_player_tool_used.bind(p))

func _on_player_tool_used(tool_id: String, target: Node3D, ground_point: Vector3, player: Node) -> void:
	if target != null:
		return
	var t := find_tool_target(tool_id, ground_point, player)
	if t:
		t.use_tool(tool_id, player)

## 離 point 最近、現在可以用這個工具的東西（1.3 公尺內）
func find_tool_target(tool_id: String, point: Vector3, player = null, radius := 1.3) -> Node3D:
	var best: Node3D = null
	var best_d := radius
	for n: Node3D in get_tree().get_nodes_in_group("farm_interactable"):
		if not n.has_method("get_tool_prompt"):
			continue
		var d := Vector2(n.global_position.x - point.x, n.global_position.z - point.z).length()
		if d < best_d and n.get_tool_prompt(tool_id, player) != "":
			best = n
			best_d = d
	return best

# ---------- 錢 ----------

func add_money(amount: int) -> void:
	money += amount
	money_changed.emit(money)

func spend_money(amount: int) -> bool:
	if money < amount:
		return false
	money -= amount
	money_changed.emit(money)
	return true

func buy(item_key: String, amount: int = 1) -> bool:
	var price: int = FarmData.item(item_key).get("buy", 0) * amount
	if price <= 0 or not spend_money(price):
		say(tr("TOAST_NOT_ENOUGH_MONEY"))
		return false
	inventory.add(item_key, amount)
	say(tr("TOAST_BOUGHT") % [FarmData.display_name(item_key), amount])
	return true

func say(text: String) -> void:
	toast.emit(text)

# ---------- 睡覺與結算 ----------

## passed_out = 凌晨 2 點昏倒（隔天少一點錢當作醫藥費）
func sleep(passed_out := false) -> Dictionary:
	if _sleeping:
		return {}
	_sleeping = true
	var day := clock.day
	var report := {day = day, income = 0, shipped = {}, grown = 0, ready_crops = 0,
		produced = {}, hungry = [], passed_out = passed_out, fine = 0}
	night_settle.emit(day)
	for n in _daily_nodes():
		if n.has_method("on_night"):
			n.on_night(report)
	if passed_out:
		report.fine = mini(money / 10, 100)
		money -= report.fine
	money_changed.emit(money)
	clock.start_new_day()
	for n in _daily_nodes():
		if n.has_method("on_morning"):
			n.on_morning(report)
	day_started.emit(clock.day, report)
	if autosave:
		save_game()
	_sleeping = false
	return report

func _daily_nodes() -> Array:
	var arr := get_tree().get_nodes_in_group("farm_daily")
	arr.sort_custom(func(a, b): return a.get("settle_order") if a.get("settle_order") != null else 0 \
		< (b.get("settle_order") if b.get("settle_order") != null else 0))
	return arr

# ---------- 存檔 ----------

func register_saveable(key: String, obj: Object) -> void:
	_saveables[key] = obj

func _scene_key(n: Node) -> String:
	var root := owner if owner else get_parent()
	return str(root.get_path_to(n))

func get_save_data() -> Dictionary:
	var d := {version = 1, money = money, shop = shop_items.duplicate(), clock = clock.get_save_data(),
		inventory = inventory.get_save_data(), inventory_slots = inventory.get_slot_data(), nodes = {}, extra = {}}
	for n in get_tree().get_nodes_in_group("farm_saveable"):
		d.nodes[_scene_key(n)] = n.get_save_data()
	for k in _saveables:
		if is_instance_valid(_saveables[k]):
			d.extra[k] = _saveables[k].get_save_data()
	return d

func load_save_data(d: Dictionary) -> void:
	money = int(d.get("money", start_money))
	clock.load_save_data(d.get("clock", {}))
	if d.has("shop"):
		shop_items.clear()
		for k in d.shop:
			shop_items.append(str(k))
	inventory.load_save_data(d.get("inventory", {}))
	if d.has("inventory_slots"):
		inventory.load_slot_data(d.inventory_slots)
	var nodes: Dictionary = d.get("nodes", {})
	for n in get_tree().get_nodes_in_group("farm_saveable"):
		var k := _scene_key(n)
		if nodes.has(k):
			n.load_save_data(nodes[k])
	var extra: Dictionary = d.get("extra", {})
	for k in _saveables:
		if extra.has(k) and is_instance_valid(_saveables[k]):
			_saveables[k].load_save_data(extra[k])
	money_changed.emit(money)
	clock.time_changed.emit(int(clock.minutes))

func save_game() -> void:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(get_save_data(), "\t"))

func has_save() -> bool:
	return FileAccess.file_exists(save_path)

func load_game() -> bool:
	if not has_save():
		return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if typeof(d) != TYPE_DICTIONARY:
		return false
	load_save_data(d)
	return true

func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
