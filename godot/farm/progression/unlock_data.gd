# 解鎖清單（第一版：階段 1–2，加上第一種改良飼料）。
# 只有資料，沒有邏輯。要調價格、加新東西就改這裡。
# name / desc 是翻譯鍵，文字在 farm/i18n/progression.csv。
class_name UnlockData
extends RefCounted

# kind：
#   building  建築（雞舍、豬圈…），農場系統依 id 決定要不要顯示
#   field     田地 / 作物
#   upgrade   自動化或數值升級
#   item      可以重複買的消耗品（例如改良飼料）
# requires：要先解鎖的其他 id
# start：開局就有
const LIST := [
	# ── 階段 1 起步 ──
	{id = "chicken_coop", stage = 1, kind = "building", cost = 0, start = true},
	{id = "field_1", stage = 1, kind = "field", cost = 0, start = true},
	{id = "crop_carrot", stage = 1, kind = "field", cost = 0, start = true},
	{id = "crop_turnip", stage = 1, kind = "field", cost = 40, requires = ["field_1"]},
	{id = "chicken_2", stage = 1, kind = "building", cost = 60, requires = ["chicken_coop"]},
	{id = "field_2", stage = 1, kind = "field", cost = 80, requires = ["field_1"]},
	{id = "egg_basket", stage = 1, kind = "upgrade", cost = 120, requires = ["chicken_coop"]},
	# ── 階段 2 擴張 ──
	{id = "pig_pen", stage = 2, kind = "building", cost = 250},
	{id = "sheep_pen", stage = 2, kind = "building", cost = 300},
	{id = "field_3", stage = 2, kind = "field", cost = 200, requires = ["field_2"]},
	{id = "field_4", stage = 2, kind = "field", cost = 350, requires = ["field_3"]},
	{id = "feed_trough", stage = 2, kind = "upgrade", cost = 180, requires = ["pig_pen"]},
	{id = "auto_sprinkler", stage = 2, kind = "upgrade", cost = 500, requires = ["field_3"]},
	# 地窖鑰匙：設計上屬於階段 4，第一版先放在階段 2 尾巴，讓玩家看得到第一隻動物變怪。
	{id = "cellar_key", stage = 2, kind = "upgrade", cost = 400, requires = ["pig_pen"]},
	{id = "improved_feed", stage = 2, kind = "item", cost = 30, requires = ["cellar_key"]},
]

# 階段 N 要解鎖幾樣「階段 N-1 的東西（不含開局就有的）」才會打開
const STAGE_GATE := {2: 3}

const MAX_STAGE := 2

static func get_def(id: String) -> Dictionary:
	for d in LIST:
		if d.id == id:
			return d
	return {}

static func name_key(id: String) -> String:
	return "UNLOCK_%s" % id.to_upper()

static func desc_key(id: String) -> String:
	return "UNLOCK_%s_DESC" % id.to_upper()
