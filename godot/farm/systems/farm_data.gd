## 農場系統的靜態資料：物品、作物、動物。
## 其他工作線可以在遊戲開始時往這些字典裡加東西（例如新的改良飼料）。
class_name FarmData
extends RefCounted

const KENNEY := "res://assets/kenney_nature/"
const FARM := "res://assets/farm/"

## kind: product（可出貨）、seed、feed、tool
## sell: 出貨價格；buy: 商店價格（0 = 不賣）
static var ITEMS := {
	"egg":          {name = "ITEM_EGG", kind = "product", sell = 25, color = Color(0.98, 0.93, 0.80)},
	"egg_large":    {name = "ITEM_EGG_LARGE", kind = "product", sell = 45, color = Color(1.0, 0.86, 0.6)},
	"milk":         {name = "ITEM_MILK", kind = "product", sell = 60, color = Color(0.97, 0.97, 0.95)},
	"milk_large":   {name = "ITEM_MILK_LARGE", kind = "product", sell = 100, color = Color(1.0, 0.95, 0.82)},
	"wool":         {name = "ITEM_WOOL", kind = "product", sell = 120, color = Color(0.95, 0.92, 0.9)},
	"wool_fine":    {name = "ITEM_WOOL_FINE", kind = "product", sell = 200, color = Color(1.0, 0.9, 0.95)},
	"truffle":      {name = "ITEM_TRUFFLE", kind = "product", sell = 200, color = Color(0.45, 0.35, 0.3)},
	"carrot":       {name = "ITEM_CARROT", kind = "product", sell = 45, color = Color(1.0, 0.6, 0.3)},
	"turnip":       {name = "ITEM_TURNIP", kind = "product", sell = 70, color = Color(0.95, 0.85, 0.95)},
	"wheat":        {name = "ITEM_WHEAT", kind = "product", sell = 30, color = Color(0.95, 0.85, 0.5)},
	"pumpkin":      {name = "ITEM_PUMPKIN", kind = "product", sell = 180, color = Color(1.0, 0.65, 0.3)},
	"seeds:carrot": {name = "ITEM_SEEDS_CARROT", kind = "seed", buy = 20, crop = "carrot", color = Color(1.0, 0.7, 0.45)},
	"seeds:turnip": {name = "ITEM_SEEDS_TURNIP", kind = "seed", buy = 30, crop = "turnip", color = Color(0.9, 0.8, 0.95)},
	"seeds:wheat":  {name = "ITEM_SEEDS_WHEAT", kind = "seed", buy = 10, crop = "wheat", color = Color(0.95, 0.88, 0.6)},
	"seeds:pumpkin":{name = "ITEM_SEEDS_PUMPKIN", kind = "seed", buy = 80, crop = "pumpkin", color = Color(1.0, 0.7, 0.4)},
	## 工具也放在背包裡，才能拖到快速欄（不能賣、不會用完）
	"hoe":          {name = "TOOL_HOE", kind = "tool", color = Color(0.72, 0.5, 0.32)},
	"watering_can": {name = "TOOL_WATERING_CAN", kind = "tool", color = Color(0.55, 0.75, 0.9)},
	"feed:hay":     {name = "ITEM_HAY", kind = "feed", buy = 10, color = Color(0.9, 0.82, 0.45)},
	## 外婆的改良飼料：腐化系統（farm/progression）會監聽 fed 訊號處理它
	"feed:improved":{name = "ITEM_FEED_IMPROVED", kind = "feed", buy = 0, color = Color(0.7, 0.55, 0.85)},
}

## days: 澆水幾天後可收成；stages: 生長中的模型（依比例切換），ready: 成熟模型
static var CROPS := {
	"carrot":  {days = 3, harvest = "carrot", amount = 1, stages = ["crops_leafsStageA"], ready = "crop_carrot"},
	"turnip":  {days = 4, harvest = "turnip", amount = 1, stages = ["crops_leafsStageA", "crops_leafsStageB"], ready = "crop_turnip"},
	"wheat":   {days = 2, harvest = "wheat", amount = 2, stages = ["crops_wheatStageA"], ready = "crops_wheatStageB"},
	"pumpkin": {days = 6, harvest = "pumpkin", amount = 1, stages = ["crops_leafsStageA", "crops_leafsStageB"], ready = "crop_pumpkin"},
}

## interval: 吃飽幾天產一次；good: 好感度達 good_hearts 時改產這個
static var ANIMALS := {
	"chicken": {name = "ANIMAL_CHICKEN", model = "farm_chicken", product = "egg", good = "egg_large", interval = 1, buy = 300, speed = 0.9, scale = 0.8},
	"pig":     {name = "ANIMAL_PIG", model = "farm_pig", product = "truffle", good = "truffle", interval = 2, buy = 900, speed = 0.7, scale = 1.0},
	"sheep":   {name = "ANIMAL_SHEEP", model = "farm_sheep", product = "wool", good = "wool_fine", interval = 3, buy = 800, speed = 0.6, scale = 1.0},
	"dog":     {name = "ANIMAL_DOG", model = "farm_dog", product = "", good = "", interval = 0, buy = 0, speed = 1.1, scale = 0.9},
	"cow":     {name = "ANIMAL_COW", model = "farm_cow", product = "milk", good = "milk_large", interval = 1, buy = 1500, speed = 0.5, scale = 1.0},
}

const GOOD_HEARTS := 6
const MAX_HEARTS := 10

## 物品堆疊的 key：一般是 "egg"；改良過、價值變高的產品是 "egg*1.5"
static func make_key(id: String, mult: float = 1.0) -> String:
	if is_equal_approx(mult, 1.0):
		return id
	return "%s*%s" % [id, snappedf(mult, 0.01)]

static func base_id(key: String) -> String:
	return key.get_slice("*", 0)

static func key_mult(key: String) -> float:
	return float(key.get_slice("*", 1)) if "*" in key else 1.0

static func item(key: String) -> Dictionary:
	return ITEMS.get(base_id(key), {})

static func sell_price(key: String) -> int:
	return int(round(item(key).get("sell", 0) * key_mult(key)))

static func is_shippable(key: String) -> bool:
	return item(key).get("kind", "") == "product"

static func display_name(key: String) -> String:
	var n := TranslationServer.translate(item(key).get("name", key))
	var m := key_mult(key)
	if not is_equal_approx(m, 1.0):
		n += " ×%s" % snappedf(m, 0.01)
	return n
