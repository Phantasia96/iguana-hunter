# 增量與腐化系統（金錢、解鎖、每隻動物的隱藏腐化點數、夜間升級、狗的信任度、結局）。
#
# 用法：把它加成自動載入（Autoload），名字叫 Progression：
#   專案 → 專案設定 → 全域 → 自動載入 → 路徑選 res://farm/progression/farm_progression.gd，名稱 Progression
# 其他系統只要呼叫下面「對外介面」的函式、接訊號就好，不用知道裡面怎麼算。
#
# 對外介面（給其他工作線用）：
#   金錢    money、add_money(n)、spend(n) -> bool、can_afford(n)
#   解鎖    is_unlocked(id)、can_unlock(id)、unlock(id) -> bool、available_unlocks()、stage
#   飼料    improved_feed（庫存數）、buy_improved_feed(n)
#   動物    register_animal(id, species)、remove_animal(id)、get_level(id)
#           feed_improved(id) -> bool        手上拿著單獨餵一隻（會扣飼料）
#           apply_feed(id)                   已經吃了，只加點數（不扣飼料）
#           feed_trough(ids) -> int          倒進食槽，整欄一起吃（回傳吃到幾隻）
#           value_multiplier(id)             產品價值倍率，產出時乘上去
#           purify(id)                       淨化（戰鬥線用），降一級並清掉點數
#   夜晚    resolve_night() -> Dictionary    睡覺結算時呼叫一次，回傳誰變了
#   狗      dog_trust（0–100）、dog_mood()、dog_joins_boss()、add_dog_trust(n)
#   結局    farm_corruption()（0–4 的平均等級）、environment_level()、ending()
#   存檔    to_dict()、from_dict(d)
class_name FarmProgression
extends Node

signal money_changed(money: int)
signal unlocked(id: String)
signal stage_changed(stage: int)
signal feed_changed(count: int)
signal animal_fed(id: String, multiplier: float)
signal animal_level_changed(id: String, species: String, level: int)
signal night_resolved(report: Dictionary)
signal dog_trust_changed(trust: float)

const SPECIES := ["chicken", "cow", "pig", "sheep"]
const MAX_LEVEL := 3            # 第一版模型做到 3 級，4 級（恐怖）之後再開
const LEVEL_MULT := [1.0, 1.5, 2.0, 3.0, 5.0]   # 設計文件的產量加成表
const FEED_BONUS := 0.25        # 每吃一次改良飼料，當下產品價值 +25%
const POINTS_PER_LEVEL := 2     # 每升一級會「用掉」幾點
const ROLL_SPAN := 4.0          # 多出幾點時升級機率接近滿（農場裡每隻每天最多吃一次）
const ROLL_MAX := 0.95
const START_MONEY := 50
const START_TRUST := 80.0
const TRUST_FOLLOW := 0.5       # 狗的信任度每晚往目標值靠近一半，所以反應會慢一拍

# 接上農場系統之後，錢和飼料庫存放在對方那邊（見 farm_bridge.gd）；沒接的話用自己的。
var wallet: Object = null       # 需要 money、add_money(n)、spend_money(n) -> bool
var inventory: Object = null    # 需要 count(item)、add(item, n)
const FEED_ITEM := "feed:improved"

var _money := START_MONEY
var money: int:
	get: return int(wallet.money) if wallet else _money
var _feed := 0
var improved_feed: int:
	get: return int(inventory.count(FEED_ITEM)) if inventory else _feed
var stage := 1
var dog_trust := START_TRUST
var day := 1
var _unlocked := {}
# 動物資料：id -> {species, points, level, fed_today}
var animals := {}
var rng := RandomNumberGenerator.new()

func _init() -> void:
	reset()

func _ready() -> void:
	FarmI18n.ensure_loaded()

func reset() -> void:
	_money = START_MONEY
	stage = 1
	_feed = 0
	dog_trust = START_TRUST
	day = 1
	animals.clear()
	_unlocked.clear()
	for d in UnlockData.LIST:
		if d.get("start", false):
			_unlocked[d.id] = true
	rng.randomize()

# ───────── 金錢 ─────────

func add_money(n: int) -> void:
	if wallet:
		wallet.add_money(n)
	else:
		_money += n
	money_changed.emit(money)

func can_afford(n: int) -> bool:
	return money >= n

func spend(n: int) -> bool:
	if money < n:
		return false
	if wallet:
		if not wallet.spend_money(n):
			return false
	else:
		_money -= n
	money_changed.emit(money)
	return true

# ───────── 解鎖 ─────────

# 不花錢直接給（例如場景裡本來就蓋好的豬圈）
func grant(id: String) -> void:
	if UnlockData.get_def(id).is_empty() or is_unlocked(id):
		return
	_unlocked[id] = true
	unlocked.emit(id)
	_check_stage()

func is_unlocked(id: String) -> bool:
	return _unlocked.has(id)

func can_unlock(id: String) -> bool:
	var d := UnlockData.get_def(id)
	if d.is_empty() or d.kind == "item" or is_unlocked(id):
		return false
	return _requirements_met(d) and money >= d.cost

# 這個東西有沒有出現在商店清單（不管買不買得起）
func is_visible_in_shop(id: String) -> bool:
	var d := UnlockData.get_def(id)
	if d.is_empty() or d.stage > stage:
		return false
	if d.kind == "item":
		return _requirements_met(d)
	return not is_unlocked(id)

func unlock(id: String) -> bool:
	if not can_unlock(id):
		return false
	var d := UnlockData.get_def(id)
	spend(d.cost)
	_unlocked[id] = true
	unlocked.emit(id)
	_check_stage()
	return true

func available_unlocks() -> Array:
	var out := []
	for d in UnlockData.LIST:
		if is_visible_in_shop(d.id):
			out.append(d)
	return out

func _requirements_met(d: Dictionary) -> bool:
	if d.stage > stage:
		return false
	for r in d.get("requires", []):
		if not is_unlocked(r):
			return false
	return true

func _check_stage() -> void:
	while stage < UnlockData.MAX_STAGE:
		var need: int = UnlockData.STAGE_GATE.get(stage + 1, 0)
		var have := 0
		for d in UnlockData.LIST:
			if d.stage == stage and not d.get("start", false) and is_unlocked(d.id):
				have += 1
		if have < need:
			return
		stage += 1
		stage_changed.emit(stage)

# 下一階段還差幾樣（給 UI 顯示「再解鎖 N 樣就能擴張」）
func items_to_next_stage() -> int:
	if stage >= UnlockData.MAX_STAGE:
		return 0
	var need: int = UnlockData.STAGE_GATE.get(stage + 1, 0)
	var have := 0
	for d in UnlockData.LIST:
		if d.stage == stage and not d.get("start", false) and is_unlocked(d.id):
			have += 1
	return maxi(0, need - have)

# ───────── 改良飼料 ─────────

func buy_improved_feed(n := 1) -> bool:
	var d := UnlockData.get_def("improved_feed")
	if not _requirements_met(d) or not spend(d.cost * n):
		return false
	_change_feed(n)
	return true

func _change_feed(n: int) -> void:
	if inventory:
		if n > 0:
			inventory.add(FEED_ITEM, n)
		else:
			inventory.remove(FEED_ITEM, -n)
	else:
		_feed += n
	feed_changed.emit(improved_feed)

# ───────── 動物與腐化 ─────────

func register_animal(id: String, species: String) -> void:
	if not animals.has(id):
		animals[id] = {species = species, points = 0, level = 0, fed_today = 0}

func remove_animal(id: String) -> void:
	animals.erase(id)

func get_level(id: String) -> int:
	return animals[id].level if animals.has(id) else 0

func get_species(id: String) -> String:
	return animals[id].species if animals.has(id) else ""

# 單獨餵一隻。狗不能被改良（它是玩家的良心）。
func feed_improved(id: String) -> bool:
	if improved_feed <= 0 or not _can_corrupt(id):
		return false
	_change_feed(-1)
	apply_feed(id)
	return true

# 倒一份飼料進食槽，整欄的動物都吃到。
func feed_trough(ids: Array) -> int:
	var eaters := ids.filter(func(i): return _can_corrupt(i))
	if improved_feed <= 0 or eaters.is_empty():
		return 0
	_change_feed(-1)
	for i in eaters:
		apply_feed(i)
	return eaters.size()

func _can_corrupt(id: String) -> bool:
	return animals.has(id) and animals[id].species in SPECIES

# 動物已經吃下去了（飼料已經從別處扣掉），只加點數。農場系統的 fed 訊號走這裡。
func apply_feed(id: String) -> void:
	if not _can_corrupt(id):
		return
	var a: Dictionary = animals[id]
	a.points += 1
	a.fed_today += 1
	animal_fed.emit(id, value_multiplier(id))

# 產品價值倍率：外觀還沒變，但數字馬上跳上去。
func value_multiplier(id: String) -> float:
	if not animals.has(id):
		return 1.0
	var a: Dictionary = animals[id]
	var by_points: float = 1.0 + FEED_BONUS * a.points
	# 點數加成最多到「下一級」的倍率，要真的變了才會更高
	var cap: float = LEVEL_MULT[mini(a.level + 1, MAX_LEVEL)]
	return maxf(LEVEL_MULT[a.level], minf(by_points, cap))

# 今晚升一級的機率。點數越高越容易；前幾次幾乎沒事。
func level_up_chance(id: String) -> float:
	var a: Dictionary = animals[id]
	if a.level >= MAX_LEVEL:
		return 0.0
	var extra: float = a.points - POINTS_PER_LEVEL * a.level
	if extra <= 0:
		return 0.0
	return minf(ROLL_MAX, pow(extra / ROLL_SPAN, 2.0))

# 睡覺時呼叫一次。回傳 {day, changed: [{id, species, level}], dog_trust, dog_mood}
func resolve_night() -> Dictionary:
	var changed := []
	for id in animals.keys():
		var a: Dictionary = animals[id]
		a.fed_today = 0
		if not _can_corrupt(id):
			continue
		if rng.randf() < level_up_chance(id):
			a.level += 1
			changed.append({id = id, species = a.species, level = a.level})
			animal_level_changed.emit(id, a.species, a.level)
	_update_dog_trust()
	day += 1
	var report := {day = day, changed = changed, dog_trust = dog_trust, dog_mood = dog_mood()}
	night_resolved.emit(report)
	return report

# 淨化一隻：降一級，點數退回到那一級的起點。
func purify(id: String) -> bool:
	if not _can_corrupt(id):
		return false
	var a: Dictionary = animals[id]
	if a.level == 0 and a.points == 0:
		return false
	a.level = maxi(0, a.level - 1)
	a.points = POINTS_PER_LEVEL * a.level
	animal_level_changed.emit(id, a.species, a.level)
	return true

# ───────── 狗與結局 ─────────

# 全農場平均腐化（0–4，含還沒顯現的點數）
func farm_corruption() -> float:
	var total := 0.0
	var n := 0
	for id in animals:
		if not _can_corrupt(id):
			continue
		var a: Dictionary = animals[id]
		total += a.level + clampf((a.points - POINTS_PER_LEVEL * a.level) / float(POINTS_PER_LEVEL), 0.0, 0.99)
		n += 1
	return total / n if n > 0 else 0.0

# 環境用的腐化等級（霧、天空顏色），看已經顯現的平均等級
func environment_level() -> int:
	var total := 0
	var n := 0
	for id in animals:
		if _can_corrupt(id):
			total += animals[id].level
			n += 1
	return roundi(float(total) / n) if n > 0 else 0

func dog_trust_target() -> float:
	return clampf(100.0 - farm_corruption() * 35.0, 0.0, 100.0)

func _update_dog_trust() -> void:
	dog_trust = lerpf(dog_trust, dog_trust_target(), TRUST_FOLLOW)
	dog_trust_changed.emit(dog_trust)

# 撫摸、餵狗之類的小加分，但不能超過目標值太多（腐化高時摸再多也沒用）
func add_dog_trust(n: float) -> void:
	dog_trust = clampf(dog_trust + n, 0.0, minf(100.0, dog_trust_target() + 10.0))
	dog_trust_changed.emit(dog_trust)

# happy 親近、wary 保持距離、scared 不肯靠近、gone 已經逃走
func dog_mood() -> String:
	if dog_trust >= 60.0:
		return "happy"
	if dog_trust >= 35.0:
		return "wary"
	if dog_trust >= 15.0:
		return "scared"
	return "gone"

func dog_joins_boss() -> bool:
	return dog_trust >= 50.0

# warm 溫馨結局、eerie 詭異結局
func ending() -> String:
	return "warm" if dog_joins_boss() else "eerie"

# ───────── 存檔 ─────────

func to_dict() -> Dictionary:
	return {
		money = _money, stage = stage, improved_feed = _feed,
		dog_trust = dog_trust, day = day,
		unlocked = _unlocked.keys(), animals = animals.duplicate(true),
	}

func from_dict(d: Dictionary) -> void:
	reset()
	if not wallet:
		_money = int(d.get("money", START_MONEY))
	stage = int(d.get("stage", 1))
	if not inventory:
		_feed = int(d.get("improved_feed", 0))
	dog_trust = float(d.get("dog_trust", START_TRUST))
	day = int(d.get("day", 1))
	for id in d.get("unlocked", []):
		_unlocked[id] = true
	for id in d.get("animals", {}):
		var a: Dictionary = d.animals[id]
		animals[id] = {species = a.species, points = int(a.points), level = int(a.level), fed_today = 0}

# 農場系統的存檔介面（FarmState.register_saveable 用）
func get_save_data() -> Dictionary:
	return to_dict()

func load_save_data(d: Dictionary) -> void:
	from_dict(d)
