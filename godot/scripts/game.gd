# 遊戲狀態、經濟計算、存檔
extends Node

const SAVE_PATH := "user://save.json"
const UN := ["", "萬", "億", "兆", "京", "垓", "秭", "穰", "溝", "澗", "正", "載"]

var s: Dictionary = {}
var m: Dictionary = {}

const VER := 2

func fresh() -> Dictionary:
	return {
		ver=VER, m=0.0, tot=0.0, removed=0.0, clicks=0, gold=0, giant=0, sells=0, fulls=0, big=0.0,
		hand=[], truck={n=0.0, v=0.0}, lv={}, area=0, ach={}, t=Time.get_unix_time_from_system(),
		opt={snd=1, hq=1, sens=1.0, vol=0.8},
		story={}, log=[], tips={}, done=0, play=0.0, endless=0,
	}

func _ready() -> void:
	s = fresh()
	load_game()
	calc()

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var o = JSON.parse_string(f.get_as_text())
	if not (o is Dictionary):
		return
	var base = fresh()
	if int(o.get("ver", 1)) != VER:
		# 舊版存檔的玩法不同，只保留設定
		if o.get("opt") is Dictionary:
			for k in base.opt:
				if o.opt.has(k):
					base.opt[k] = o.opt[k]
		s = base
		return
	for k in o:
		base[k] = o[k]
	var opt = fresh().opt
	for k in base.opt:
		opt[k] = base.opt[k]
	base.opt = opt
	for k in ["clicks", "gold", "giant", "sells", "fulls", "area", "done", "endless"]:
		base[k] = int(base[k])
	base.area = clampi(base.area, 0, D.AREAS.size() - 1)
	s = base

func save_game() -> void:
	s.t = Time.get_unix_time_from_system()
	var f = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(s))

func wipe() -> void:
	var opt = s.opt
	s = fresh()
	s.opt = opt
	save_game()
	calc()

# ---------- 升級 ----------
func lv(id: String) -> int:
	return int(s.lv.get(id, 0))

func cost(u: Dictionary) -> float:
	return u.c0 * pow(u.k, lv(u.id))

func maxed(u: Dictionary) -> bool:
	return lv(u.id) >= u.max

func buy(u: Dictionary) -> bool:
	if maxed(u) or s.m < cost(u):
		return false
	s.m -= cost(u)
	s.lv[u.id] = lv(u.id) + 1
	calc()
	return true

func calc() -> void:
	var r = {}
	r.hand = 3 + 2 * lv("hand")                     # 手上可以拿幾隻（一群算一隻）
	r.speed = 1.0 + 0.1 * lv("spd")
	r.net = 1 + lv("net")                            # 一次揮網最多抓幾隻
	r.reach = 3.6 + 0.35 * lv("net")
	r.truck = floorf(20.0 * pow(1.8, lv("truck")))   # 貨車可以裝幾隻
	r.price = pow(1.25, lv("price")) * D.AREAS[s.area].b * (1.0 + 0.02 * s.ach.size())
	r.cap = 22 + 4 * lv("bait") + 2 * lv("dogs")     # 場上綠鬣蜥上限
	r.spawn = 1.3 * (1.0 + 0.25 * lv("bait")) + 0.15 * lv("dogs")
	r.auto = lv("auto") > 0
	r.dogs = lv("dogs")
	r.dspeed = 5.0 * (1.0 + 0.12 * lv("dspd"))
	r.carry = 1 + lv("carry")
	r.sniff = 22.0 + 8.0 * lv("nose")
	r.dcd = 1.6 * pow(0.8, lv("nose"))
	r.group = D.GROUP[mini(lv("group"), D.GROUP.size() - 1)]
	r.group0 = D.GROUP[maxi(0, mini(lv("group"), D.GROUP.size() - 1) - 1)]
	r.gold = 1.0
	m = r

func unlocked(ty: Dictionary) -> bool:
	return ty.req == "" or lv(ty.req) > 0

func best_type() -> Dictionary:
	var b = D.TYPES[0]
	for t in D.TYPES:
		if unlocked(t):
			b = t
	return b

# 一隻（或一群）綠鬣蜥賣多少錢
func value(ty: Dictionary, n: float, gold: bool) -> float:
	if gold:
		return best_type().v * maxf(n, 1.0) * 40.0 * m.price
	return ty.v * n * m.price

func hand_n() -> float:
	var t = 0.0
	for h in s.hand:
		t += float(h.n)
	return t

# 把一份（n 隻、總價 v）放上貨車，回傳放不下的剩餘 {n, v}
func load_truck(n: float, v: float) -> Dictionary:
	var room = maxf(0.0, m.truck - float(s.truck.n))
	var put = minf(room, n)
	if put <= 0:
		return {n=n, v=v}
	var per = v / n
	s.truck.n = float(s.truck.n) + put
	s.truck.v = float(s.truck.v) + per * put
	return {n=n - put, v=per * (n - put)}

func truck_full() -> bool:
	return float(s.truck.n) >= m.truck - 0.5

func sell() -> float:
	var v = float(s.truck.v)
	if float(s.truck.n) <= 0:
		return 0.0
	if truck_full():
		s.fulls += 1
	s.sells += 1
	s.removed += float(s.truck.n)
	s.m += v
	s.tot += v
	s.truck = {n=0.0, v=0.0}
	return v

func goal_frac() -> float:
	return clampf(s.removed / D.GOAL, 0.0, 1.0)

func area() -> Dictionary:
	return D.AREAS[s.area]

func fmt(n: float) -> String:
	if is_nan(n) or is_inf(n):
		return "∞"
	if n < 1e4:
		if n < 100 and fmod(n, 1.0) != 0.0:
			return "%.1f" % n
		return _commas(int(floor(n)))
	var i = mini(int(floor(log(n) / log(10.0) / 4.0 + 1e-9)), UN.size() - 1)
	var v = n / pow(10.0, 4 * i)
	if v < 10:
		return "%.2f%s" % [v, UN[i]]
	if v < 100:
		return "%.1f%s" % [v, UN[i]]
	return "%d%s" % [int(v), UN[i]]

func _commas(n: int) -> String:
	var t = str(n)
	var out = ""
	while t.length() > 3:
		out = "," + t.substr(t.length() - 3) + out
		t = t.substr(0, t.length() - 3)
	return t + out

func fmt_time(sec: float) -> String:
	var h = int(sec / 3600.0)
	var mi = int(fmod(sec, 3600.0) / 60.0)
	return ("%d 小時 " % h if h > 0 else "") + "%d 分" % mi

# ---------- 條件 ----------
func ach_ok(i: int) -> bool:
	match i:
		0: return s.clicks >= 1
		1: return s.sells >= 1
		2: return s.fulls >= 1
		3: return s.clicks >= 500
		4: return s.gold >= 1
		5: return s.giant >= 10
		6: return lv("dogs") >= 10
		7: return s.big >= 25
		8: return s.tot >= 1e4
		9: return s.tot >= 1e6
		10: return s.area >= 3
		11: return s.area >= 4
		12: return s.removed >= 1e5
		13: return s.removed >= 1e6
		14: return s.tips.size() >= D.TIPS.size()
	return false

func _at(i: int) -> float:
	return D.AREAS[i].at

func story_ok(id: String) -> bool:
	var a: int = s.area
	var r: float = s.removed
	match id:
		"intro": return true
		"first": return s.clicks >= 1
		"truck": return s.clicks >= 3 or hand_n() >= m.hand
		"sold": return s.sells >= 1
		"shop": return s.sells >= 2 and s.lv.is_empty()
		"adult": return lv("b1") >= 1
		"giant": return s.giant >= 1
		"gold": return s.gold >= 1
		"dog": return lv("dogs") >= 1
		"pack": return lv("dogs") >= 5
		"half0": return a == 0 and r >= _at(1) / 2
		"clear0": return a == 0 and r >= _at(1)
		"park": return a == 1
		"group": return lv("group") >= 1
		"clear1": return a == 1 and r >= _at(2)
		"orchard": return a == 2
		"auto": return lv("auto") >= 1
		"clear2": return a == 2 and r >= _at(3)
		"mangrove": return a == 3
		"bigtruck": return lv("truck") >= 15
		"clear3": return a == 3 and r >= _at(4)
		"island": return a == 4
		"half4": return a == 4 and r >= 700000
		"end": return a == D.AREAS.size() - 1 and r >= D.GOAL
	return false

func tip_ok(id: String) -> bool:
	var r: float = s.removed
	match id:
		"t1": return s.clicks >= 3
		"t2": return r >= 20
		"t3": return r >= 60
		"t4": return s.giant >= 1
		"t5": return r >= 300
		"t6": return r >= 1000
		"t7": return r >= 3000
		"t8": return r >= 8000
		"t9": return r >= 20000
		"t10": return r >= 40000
		"t11": return r >= 80000
		"t12": return r >= 150000
		"t13": return r >= 300000
		"t14": return r >= 500000
		"t15": return r >= 800000
	return false
