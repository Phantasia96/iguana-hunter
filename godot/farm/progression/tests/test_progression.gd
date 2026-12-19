# 自動測試：godot --headless --path . -s res://farm/progression/tests/test_progression.gd
extends SceneTree

var fails := 0

func check(ok: bool, what: String) -> void:
	if ok:
		print("  ok   ", what)
	else:
		fails += 1
		print("  FAIL ", what)

class FakeWallet:
	var money := 1000
	func add_money(n): money += n
	func spend_money(n):
		if money < n: return false
		money -= n
		return true

class FakeInv:
	var items := {}
	func count(i): return items.get(i, 0)
	func add(i, n): items[i] = count(i) + n
	func remove(i, n): items[i] = count(i) - n

func _init() -> void:
	var p := FarmProgression.new()
	p.rng.seed = 42

	print("解鎖")
	check(p.is_unlocked("chicken_coop") and p.is_unlocked("field_1"), "開局有雞舍和菜田")
	check(not p.unlock("pig_pen"), "階段 2 的東西一開始買不了")
	check(not p.unlock("field_2"), "錢不夠買不了")
	p.add_money(1000)
	check(p.unlock("crop_turnip") and p.unlock("field_2"), "買得起就能解鎖")
	check(p.stage == 1 and p.items_to_next_stage() == 1, "還差 1 樣進階段 2")
	check(p.unlock("chicken_2") and p.stage == 2, "買滿 3 樣進階段 2")
	check(not p.buy_improved_feed(), "還沒拿到地窖鑰匙買不了改良飼料")
	check(p.unlock("pig_pen") and p.unlock("cellar_key"), "豬圈、地窖鑰匙")
	p.add_money(600)
	check(p.buy_improved_feed(20) and p.improved_feed == 20, "買 20 份改良飼料")

	print("腐化")
	for id in ["hen", "cow", "pig", "sheep"]:
		p.register_animal(id, "chicken" if id == "hen" else id)
	p.register_animal("dog", "dog")
	check(not p.feed_improved("dog"), "狗不能被改良")
	check(p.feed_improved("hen") and is_equal_approx(p.value_multiplier("hen"), 1.25), "吃一次價值馬上 ×1.25")
	check(p.get_level("hen") == 0, "外觀當下不變")
	check(p.feed_trough(["cow", "pig", "sheep", "dog"]) == 3 and p.improved_feed == 18, "食槽一份餵整欄（狗不吃）")
	check(p.level_up_chance("hen") < 0.05, "吃一次幾乎不會變")
	for i in 5:
		p.feed_improved("hen")
	check(p.level_up_chance("hen") > 0.9, "吃 6 次今晚幾乎一定變")
	var leveled := false
	for n in 10:
		var r := p.resolve_night()
		if p.get_level("hen") >= 1:
			leveled = true
			break
	check(leveled, "雞在幾晚內升到 1 級")
	check(p.get_level("dog") == 0, "狗永遠 0 級")
	check(p.value_multiplier("hen") >= 1.5 and p.value_multiplier("hen") <= 2.0, "1 級價值在 ×1.5–2 之間")

	print("機率曲線（同一隻餵 N 次後，當晚升級機率）")
	var q := FarmProgression.new()
	q.register_animal("a", "cow")
	q._feed = 99
	for n in 7:
		print("    %d 次 → %d%%" % [n, roundi(q.level_up_chance("a") * 100)])
		q.feed_improved("a")

	print("淨化")
	var lv := p.get_level("hen")
	check(p.purify("hen") and p.get_level("hen") == lv - 1, "淨化降一級")

	print("狗與結局")
	var good := FarmProgression.new()
	good.register_animal("c", "cow")
	for n in 5: good.resolve_night()
	check(good.dog_mood() == "happy" and good.ending() == "warm", "不改良：狗開心、溫馨結局")
	var bad := FarmProgression.new()
	bad.rng.seed = 7
	bad._feed = 999
	for id in ["a", "b", "c"]:
		bad.register_animal(id, "pig")
	var days := 0
	while bad.dog_mood() != "gone" and days < 60:
		bad.feed_trough(["a", "b", "c"])
		bad.feed_trough(["a", "b", "c"])
		bad.resolve_night()
		days += 1
	check(bad.dog_mood() == "gone" and bad.ending() == "eerie", "一直改良：狗逃走、詭異結局（第 %d 天）" % days)
	for n in 30:
		bad.feed_trough(["a", "b", "c"])
		bad.resolve_night()
	check(bad.get_level("a") == FarmProgression.MAX_LEVEL, "最多到 3 級")
	check(bad.environment_level() == 3, "環境等級跟著動物")

	print("存檔")
	var d := p.to_dict()
	var p2 := FarmProgression.new()
	p2.from_dict(JSON.parse_string(JSON.stringify(d)))
	check(p2.money == p.money and p2.stage == 2 and p2.is_unlocked("cellar_key"), "錢、階段、解鎖還原")
	check(p2.get_level("hen") == p.get_level("hen") and p2.animals.hen.points == p.animals.hen.points, "動物腐化還原")

	print("接上農場系統的錢包和背包")
	var w := FarmProgression.new()
	w.wallet = FakeWallet.new()
	w.inventory = FakeInv.new()
	check(w.money == 1000, "錢從錢包讀")
	w.unlock("crop_turnip"); w.unlock("field_2"); w.unlock("chicken_2"); w.unlock("pig_pen"); w.unlock("cellar_key")
	check(w.buy_improved_feed(2) and w.inventory.count(FarmProgression.FEED_ITEM) == 2, "飼料放進背包")
	check(w.wallet.money == 1000 - 40 - 80 - 60 - 250 - 400 - 60, "錢從錢包扣")

	print("翻譯")
	FarmI18n.ensure_loaded()
	TranslationServer.set_locale("zh_TW")
	check(FarmI18n.f("UI_MONEY", 5) == "金錢：5", "中文")
	TranslationServer.set_locale("en")
	check(FarmI18n.f("UNLOCK_PIG_PEN") == "Pig Pen", "英文")

	for o in [p, p2, q, good, bad, w]:
		o.free()
	print("FAILS: ", fails)
	quit(1 if fails > 0 else 0)
