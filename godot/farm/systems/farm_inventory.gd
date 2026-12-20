## 背包：物品 key -> 數量。key 的格式見 FarmData.make_key。
class_name FarmInventory
extends RefCounted

signal changed(key: String, count: int)

var items: Dictionary = {}
## Backpack grid: which key sits in which cell ("" = empty). Players can drag stacks around.
const SLOTS := 24
var slots: Array[String] = []


func _init() -> void:
	slots.resize(SLOTS)
	slots.fill("")


## Put every stack in a cell (new ones go to the first empty cell) and clear cells of empty stacks.
func sync_slots() -> void:
	for i in slots.size():
		if slots[i] != "" and count(slots[i]) <= 0:
			slots[i] = ""
	for k in keys_sorted():
		if not k in slots:
			var free := slots.find("")
			if free < 0:
				slots.append(k)  # more stacks than cells: grow rather than lose one
			else:
				slots[free] = k


## Swap two backpack cells.
func move_slot(from: int, to: int) -> void:
	if from == to or from < 0 or to < 0 or from >= slots.size() or to >= slots.size():
		return
	var t := slots[to]
	slots[to] = slots[from]
	slots[from] = t
	changed.emit("", 0)

func count(key: String) -> int:
	return items.get(key, 0)

## 同一種物品（不分改良倍率）的總數
func count_base(id: String) -> int:
	var n := 0
	for k in items:
		if FarmData.base_id(k) == id:
			n += items[k]
	return n

func add(key: String, amount: int = 1) -> void:
	if amount <= 0:
		return
	items[key] = count(key) + amount
	sync_slots()
	changed.emit(key, items[key])

func remove(key: String, amount: int = 1) -> bool:
	if count(key) < amount:
		return false
	items[key] -= amount
	if items[key] <= 0:
		items.erase(key)
		sync_slots()
	changed.emit(key, count(key))
	return true

## 拿走一個指定種類的物品（不管倍率），回傳拿到的 key；沒有就回傳 ""
func take_one_of(id: String) -> String:
	for k in items.keys():
		if FarmData.base_id(k) == id:
			remove(k)
			return k
	return ""

func keys_sorted() -> Array:
	var ks := items.keys()
	ks.sort()
	return ks

func clear() -> void:
	items.clear()
	slots.fill("")
	changed.emit("", 0)

## Cell layout, saved separately so the items format stays as it was.
func get_slot_data() -> Array:
	return slots.duplicate()

func load_slot_data(a: Array) -> void:
	slots.fill("")
	for i in mini(a.size(), slots.size()):
		slots[i] = str(a[i])
	sync_slots()
	changed.emit("", 0)

func get_save_data() -> Dictionary:
	return items.duplicate()

func load_save_data(d: Dictionary) -> void:
	items.clear()
	for k in d:
		items[k] = int(d[k])
	slots.fill("")
	sync_slots()
	changed.emit("", 0)
