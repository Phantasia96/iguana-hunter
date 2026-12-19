## 背包：物品 key -> 數量。key 的格式見 FarmData.make_key。
class_name FarmInventory
extends RefCounted

signal changed(key: String, count: int)

var items: Dictionary = {}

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
	changed.emit(key, items[key])

func remove(key: String, amount: int = 1) -> bool:
	if count(key) < amount:
		return false
	items[key] -= amount
	if items[key] <= 0:
		items.erase(key)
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
	changed.emit("", 0)

func get_save_data() -> Dictionary:
	return items.duplicate()

func load_save_data(d: Dictionary) -> void:
	items.clear()
	for k in d:
		items[k] = int(d[k])
	changed.emit("", 0)
