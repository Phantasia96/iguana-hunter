# 戰鬥和其他系統（農場、增量與腐化、存檔）之間的接點。
# 其他系統只要在遊戲開始時把這幾個 Callable 換成自己的版本，戰鬥程式就不用改。
class_name CombatHooks
extends RefCounted

# 目前有幾瓶淨化劑。() -> int
static var purifier_count: Callable = func() -> int: return _test_purifiers
# 用掉一瓶淨化劑，成功回傳 true。() -> bool
static var consume_purifier: Callable = func() -> bool:
	if _test_purifiers <= 0:
		return false
	_test_purifiers -= 1
	return true
# 動物被擊倒（消失）時呼叫，用來把素材放進背包、把動物從農場名單移除。(animal_id: String, drops: Array[String]) -> void
static var on_animal_defeated: Callable = func(_id: String, _drops: Array) -> void: pass
# 動物被淨化時呼叫，用來把那隻動物的腐化歸零。(animal_id: String) -> void
static var on_animal_purified: Callable = func(_id: String) -> void: pass
# 現在是不是晚上。() -> bool（日夜系統接上後替換）
static var is_night: Callable = func() -> bool: return _test_night

# 測試場景用的假資料
static var _test_purifiers := 2
static var _test_night := true
