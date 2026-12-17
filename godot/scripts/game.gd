# 遊戲狀態、經濟計算、存檔
extends Node

const SAVE_PATH := "user://save.json"
const UN := ["", "萬", "億", "兆", "京", "垓", "秭", "穰", "溝", "澗", "正", "載"]

var s: Dictionary = {}
var m: Dictionary = {}

func fresh() -> Dictionary:
	return {
		m=0.0, tot=0.0, run=0.0, caught=0.0, clicks=0, gold=0, giant=0,
		h={}, up={}, area=0, ach={}, t=Time.get_unix_time_from_system(),
		opt={snd=1, hq=1, sens=1.0, vol=0.8},
		pop=3000.0, story={}, log=[], tips={}, done=0, play=0.0, endless=0,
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
	for k in o:
		base[k] = o[k]
	var opt = fresh().opt
	for k in base.opt:
		opt[k] = base.opt[k]
	base.opt = opt
	for k in ["clicks", "gold", "giant", "area", "done", "endless"]:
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

func hn(id: String) -> int:
	return int(s.h.get(id, 0))

func total_hunters() -> int:
	var n = 0
	for h in D.HUNTERS:
		n += hn(h.id)
	return n

func calc() -> void:
	var r = {clk=1.0, hunt=1.0, all=1.0, spawn=1.0, gold=1.0, max=0, trap=false, h={}}
	for u in D.UPG:
		if not s.up.has(u.id):
			continue
		for e in u.e:
			match e[0]:
				"h": r.h[e[2]] = r.h.get(e[2], 1.0) * e[1]
				"max": r.max += e[1]
				"trap": r.trap = true
				_: r[e[0]] *= e[1]
	r.bounty = D.AREAS[s.area].b * r.all * (1.0 + 0.02 * s.ach.size())
	r.type_cps = {}
	var cps = 0.0
	for h in D.HUNTERS:
		var c: float = hn(h.id) * h.r * r.h.get(h.id, 1.0) * r.hunt
		r.type_cps[h.id] = c
		cps += c
	r.cps = cps
	r.mps = cps * r.bounty
	r.click = r.bounty * r.clk + (r.mps * 0.05 if r.trap else 0.0)
	m = r

func h_rate(h: Dictionary) -> float:
	return h.r * m.h.get(h.id, 1.0) * m.hunt

func cost_n(h: Dictionary, n: int) -> float:
	return h.c * pow(1.15, hn(h.id)) * (pow(1.15, n) - 1.0) / 0.15

func max_n(h: Dictionary) -> int:
	return maxi(0, int(floor(log(s.m * 0.15 / (h.c * pow(1.15, hn(h.id))) + 1.0) / log(1.15))))

func earn(v: float) -> void:
	s.m += v
	s.tot += v
	s.run += v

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
		0: return s.caught >= 1
		1: return s.clicks >= 100
		2: return s.clicks >= 1000
		3: return s.gold >= 1
		4: return s.giant >= 10
		5: return total_hunters() >= 50
		6: return m.cps >= 100
		7: return s.tot >= 1e4
		8: return s.tot >= 1e8
		9: return s.area >= 3
		10: return s.area >= 4
		11: return s.done >= 1
		12: return s.caught >= 1e5
		13: return s.caught >= 1e8
		14: return s.tips.size() >= D.TIPS.size()
	return false

func story_ok(id: String) -> bool:
	var a: int = s.area
	var full: float = area().pop
	match id:
		"intro": return true
		"first": return s.clicks >= 1
		"hire": return s.m >= 15 and hn("vol") == 0
		"vol": return hn("vol") >= 1
		"pro": return hn("pro") >= 1
		"giant": return s.giant >= 1
		"gold": return s.gold >= 1
		"dog": return hn("dog") >= 1
		"half0": return a == 0 and s.pop <= full / 2
		"clear0": return a == 0 and s.pop < 1
		"park": return a == 1
		"night": return hn("night") >= 1
		"clear1": return a == 1 and s.pop < 1
		"orchard": return a == 2
		"drone": return hn("drone") >= 1
		"clear2": return a == 2 and s.pop < 1
		"mangrove": return a == 3
		"lab": return hn("lab") >= 1
		"clear3": return a == 3 and s.pop < 1
		"island": return a == 4
		"agency": return hn("agency") >= 1
		"half4": return a == 4 and s.pop <= full / 2
		"end": return a == D.AREAS.size() - 1 and s.pop < 1
	return false

func tip_ok(id: String) -> bool:
	var a: int = s.area
	var c: float = s.caught
	match id:
		"t1": return s.clicks >= 3
		"t2": return c >= 30
		"t3": return c >= 120
		"t4": return s.giant >= 1
		"t5": return c >= 600
		"t6": return c >= 2000
		"t7": return a >= 1 and c >= 8000
		"t8": return a >= 1 and c >= 40000
		"t9": return a >= 2 and c >= 4e5
		"t10": return a >= 2 and c >= 2e6
		"t11": return a >= 3 and c >= 3e7
		"t12": return a >= 3 and c >= 1.5e8
		"t13": return a >= 4 and c >= 3e9
		"t14": return a >= 4 and c >= 1.2e10
		"t15": return a >= 4 and c >= 2.4e10
	return false
