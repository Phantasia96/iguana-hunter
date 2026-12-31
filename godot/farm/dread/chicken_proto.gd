# 《外婆的配方》原型：10 萬隻雞。
# 抓雞 → 拔毛 → 放進背簍 → 送進加工機換錢，或丟進通道（錢少，但會發生「好事」）。
# 錢拿去升級手勁、背簍、僱幫手、蓋產線。數字從 100,000 一路減到 0，
# 中途會有怪事；雞抓完以後，通道還在叫，地窖的鎖鏈斷了，下面是一直被餵的母體。
# 共用 dread_proto.gd 的環境、主角、地窖、母體和介面；拔作物版還在原本的場景。
extends "res://farm/dread/dread_proto.gd"

const TOTAL := 100000
const YARD := Rect2(-9.0, -13.0, 14.0, 10.0)
const PASTURE := Rect2(-12.0, -52.0, 40.0, 36.0)
# 大雞寮：四層的木棚，正面朝院子（世界座標 x -10..26、z -45..-21）
const COOP := Rect2(-10.0, -45.0, 36.0, 24.0)
const TIER_H := 2.4
const TIERS := 4
const RUN_Z := Vector2(-20.6, -16.4)    # 雞寮前面的圍欄區
const TEX_DIR := "res://farm/dread/tex/"

# ───── 區域：一區抓到只剩一成，下一區就打開；越後面離加工機越遠
const ZONE_NAMES := ["院子", "雞寮前的圍欄", "雞寮一樓", "雞寮二樓", "雞寮三樓", "雞寮四樓"]
# 第 3 輪重排節奏：第二區縮短，越後面越大（用 tools/pacing_sim.py 估過，一輪大約 60–90 分鐘）
const ZONE_POOL := [100, 400, 4500, 15000, 30000, 50000]      # 加起來 10 萬
const OLD_ZONE_POOL := [100, 900, 9000, 20000, 30000, 40000]  # 第 1 版存檔用的（讀舊檔時換算）
const SAVE_VERSION := 4
const ZONE_REAL := [100, 45, 45, 35, 35, 35]                  # 真的在走、抓得到的雞
const ZONE_FLOCK := [0, 500, 2200, 1900, 1800, 1700]          # 遠看的雞群點數
const UNLOCK_LEFT := 0.1
const UNLOCK_TEXT := [
	"",
	"院子的雞快抓完了。雞寮前的圍欄門打開了。",
	"雞寮的大門打開了。裡面比外面看起來還要大。",
	"通往二樓的木板拆掉了。",
	"通往三樓的木板拆掉了。樓上很安靜，安靜到聽得見你背後的腳步聲。",
	"四樓的木板拆掉了。最上面那層的雞，全都朝著同一個方向。那裡吊著什麼東西。",
]
const LANE_X := [-9.0, -7.4, -5.8]       # 雞寮裡三道樓梯（往二、三、四樓），都在左邊靠前
const RAMP_Z := Vector2(-22.6, -28.6)    # 樓梯從前面往後爬
const RUN_GATE_X := Vector2(2.0, 4.0)
const YARD_NORTH_GAP := Vector2(1.6, 4.4)   # 院子北邊的出口（x）
const YARD_EAST_GAP := Vector2(-9.4, -5.8)  # 院子東邊的出口（z），出去就是加工機
const DOOR_X := Vector2(5.0, 8.0)        # 雞寮大門（一樓正面的一格）
# 傳輸帶：玩家自己一格一格蓋（1 公尺一格），一格一個價錢
enum { P_STRAIGHT, P_LEFT, P_RIGHT, P_LIFT, P_BIN }
const PIECE_NAMES := ["直的", "左彎", "右彎", "升降機（往下一層）", "投入口"]
const PIECE_COST := [6.0, 6.0, 6.0, 60.0, 40.0]
const DIRS := [Vector3i(0, 0, -1), Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(-1, 0, 0)]   # 北東南西
const BELT_H := 0.55          # 皮帶面的高度
const BELT_SPEED := 2.2       # 雞在皮帶上走的速度（公尺／秒）
const BUILD_REACH := 7.0


const MACHINE_POS := Vector3(9.5, 0, -7.5)
const CHUTE_POS := Vector3(-6.5, 0, 2.5)
const HELPER_SLOTS := [
	Vector3(5.8, 0, -4.2), Vector3(5.8, 0, -11.0), Vector3(-9.6, 0, -6.0), Vector3(-9.6, 0, -11.0),
	Vector3(-3.0, 0, -13.6), Vector3(1.5, 0, -13.6), Vector3(5.8, 0, -6.4), Vector3(-9.6, 0, -8.5),
]
const LINE_RATES := [0.0, 1.0, 2.0, 3.0, 4.0, 5.5]   # 每個接好的投入口，每秒送幾隻
const MAX_BINS := 8
const BIN_BASE := 40.0
const PLUCK_CLICKS := [8, 6, 5, 4, 2, 1]          # 手勁 5 級
const BASKET_SIZES := [1, 3, 6, 12, 25, 50]       # 背簍 5 級
# 價格大致跟著完成度走（tools/pacing_sim2.py 算的）：隨時都有下一個東西可以買，約 80% 才接近全滿
const PLUCK_COST := [10.0, 60.0, 450.0, 12000.0, 150000.0]
const BASKET_COST := [15.0, 120.0, 900.0, 18000.0, 200000.0]
const HELPER_COST := [30.0, 50.0, 150.0, 600.0, 6000.0, 50000.0, 180000.0, 400000.0]
const WORKER_COST := [80.0, 1500.0, 40000.0, 250000.0]
# 連續抓雞：手勁升到 4 下、背簍升到第 3 級才能買。按住左鍵，拔完自動抓這個範圍內最近的下一隻
const AUTOGRAB_RANGE := [0.0, 3.5, 6.0, 9.0]
const AUTOGRAB_COST := [60000.0, 170000.0, 300000.0]
const AUTOGRAB_NEED_PLUCK := 3                    # PLUCK_CLICKS[3] = 4 下
const AUTOGRAB_NEED_BASKET := 3
# 第 2 版以前的手勁／背簍等級換到新的 5 級表（只升不降）
const OLD_PLUCK_MAP := [0, 1, 3, 4, 5]
const OLD_BASKET_MAP := [0, 1, 3, 4, 5]
const HELPER_RATE := 0.4

# 計數器到這些數字時發生的怪事
# 計數器（剩下幾隻）到這些數字時發生怪事。照節奏模擬，大約每 6–10 分鐘一件，
# 第一件在開始後 4 分鐘左右。每一件都要看得到或聽得到，不只是一行字。
const EVENTS := [
	[99960, "turn", "院子裡的雞同時轉過頭來看你。"],
	[99700, "chute", "通道裡傳出雞叫聲。是從很深的地方傳上來的。"],
	[98000, "dim", "太陽好像暗了一下。"],
	[90000, "vanish", "再數一次，少了 337 隻。圍欄沒有破。"],
	[74000, "grow", "數字變多了。新來的雞，腳上沾著紅色的泥。"],
	[55000, "stare", "幫手們停下來，一起看著通道。"],
	[35000, "feathers", "加工機吐出一團紅色的羽毛。"],
	[12000, "lights", "外婆家的燈亮了。白天不該開燈的。"],
]
# 投餵獎勵：丟進通道累積到這些數量時拿到（永久的加成或免費的機具）。
# [數量, 種類, 數值, 獎勵說明, 通道那邊傳來的話]
const BOONS := [
	[10, "price", 0.05, "售價 +5%", "通道裡傳出咕咕聲。你手上的雞忽然變重了一點。"],
	[30, "helper", 1, "免費多一個幫手", "院子裡多了一個戴草帽的人。沒有人雇他。"],
	[80, "price", 0.05, "售價 +5%", "雞的羽毛變得特別亮。"],
	[150, "pluck_up", 1, "手勁免費升一級", "手上的繭變厚了。拔毛不再會痛。"],
	[300, "speed", 0.3, "幫手快 30%", "幫手們不再需要休息。"],
	[600, "stock_kit", 12, "倉庫 +12 格傳輸帶、+2 個投入口", "倉庫門口多了一捆傳輸帶和兩個投入口，上面還是濕的，裡面有抓痕。"],
	[1000, "claw", 0, "新工具：通道的手", "通道裡伸出一隻手，停在你旁邊，等你叫它。外婆的筆記：她吃飽的時候很安靜。"],
	[2000, "calm", 0, "雞不再逃，自己走向你", "雞不再逃了，牠們自己走向你。"],
	[4000, "line", 0.2, "產線 +20%", "加工機自己轉得更快了。"],
	[8000, "price", 0.2, "售價 +20%", "通道的蓋子會自己打開了。"],
	[15000, "stock_lift", 3, "倉庫 +3 台升降機", "倉庫裡多了三台升降機。沒有人搬它們進來。"],
	[30000, "line", 0.3, "產線 +30%", "通道在唱歌。"],
]
# 要等傳輸帶解鎖（雞寮一樓打開）才用得到的獎勵：之前就餵到了的話先寄放，解鎖時一起給
const BELT_BOONS := ["stock", "stock_bin", "stock_kit", "stock_lift", "line"]
# 出售獎勵：賣給加工機累積到這些數量時，額外給一筆錢（這個數量 × 現在的售價 × 0.6）
const SELL_REWARDS := [10, 40, 100, 250, 600, 1500, 4000, 10000, 25000, 60000]
const SELL_BONUS := 0.6

class Chicken:
	var zone := 0
	var claimed := false
	var special := ""                 # 特殊雞："gold" 金雞、"scream" 尖叫雞、"mud" 紅泥雞
	var mut := 0                      # 變異階段（見「變異」那一段）
	var life := 0.0
	var node: ChickenModel
	var scared := false               # 正在逃
	var target := Vector3.ZERO
	var speed := 0.6
	var peck := 0.0                  # 還要站著多久
	var pecking := false             # 站著的時候是在啄地還是發呆

var remaining := TOTAL
var pool: Array[int] = []
var unlocked: Array[bool] = []
var pieces := {}                      # Vector3i 格子 → {"kind", "dir", "node"}
var bins: Array = []                  # 投入口：{"cell", "path", "dest", "zone", "label", "acc"}
var building := false
var build_kind := P_STRAIGHT
var build_dir := 0
var ghost: Node3D
var ghost_mat: StandardMaterial3D
var belt_flow: Array = []             # 皮帶上走的雞：{"node", "path", "t", "len"}
var gates: Array = []                 # gates[k]：擋住第 k 區的門（Dictionary），打開後是 null
var zone_flocks: Array = []           # 每一區自己的雞群 MultiMesh
var zone_flock_pos: Array = []        # 每一區雞群每一隻的位置（找準心對到哪一隻用）
var zone_flock_gone: Array = []       # 被抓走的那幾隻（PackedByteArray，1 = 不見了）
var flock_mat: ShaderMaterial
var flock_full: ArrayMesh             # 雞群的完整網格
var flock_lite: ArrayMesh             # 遠處、別層樓、低畫質用的簡化網格
var flock_far: ArrayMesh              # 別的樓層用的，更省
var zone_mmis: Array = []
var fed := 0
var sold := 0
var pluck_lv := 0
var basket_lv := 0
var autograb_lv := 0
var autograb_cd := 0.0
var helpers := 0
var line_lv := 0
var machine_lv := 0
var price_mult := 1.0
var line_mult := 1.0
var helper_mult := 1.0
var calm := false
var basket := 0
var basket_muts := [0, 0, 0, 0]       # 背簍裡第 1 到第 4 階段的變異雞各幾隻
var hunger: Node                      # 她餓不餓（hunger.gd）
var endings: Node                     # 三個結局（endings.gd）
var held: ChickenModel = null
var held_naked := false               # 手上那隻已經拔光了（算在背簍裡，拿在手上給你看）
var pluck_progress := 0
var pluck_cd := 0.0
var auto_acc := 0.0
var fly_cd := 0.0
var event_i := 0
var boon_i := 0
var sell_i := 0
var frenzy_t := 0.0
var special_cd := 45.0
var held_special := ""
var basket_specials: Array = []                   # 尖叫雞給的：幫手和產線兩倍速
var stock := [0, 0, 0, 0, 0]          # 倉庫裡的傳輸帶零件（拆下來的、獎勵拿到的）
var stare_t := 0.0
var watch_t := 0.0                    # 怪事：雞同時轉頭看你
var chute_flare := 0.0
var machine_cough := 0.0
var house_lit := false
var finished := false
var daylight := 1.0                  # 1 = 白天，一切正常；雞抓完、找到母體時才變成 0
var work_lights: Array[OmniLight3D] = []
var work_glass: Array[StandardMaterial3D] = []

var chickens: Array[Chicken] = []
var helper_nodes: Array[Node3D] = []
var workers: Array = []               # 每個幫手：{"node", "body", "legs", "arms", "state", ...}
var worker_speed_lv := 0
var worker_delivered := 0
var machine_lamp: OmniLight3D
var chute_glow: OmniLight3D
var m_feather: StandardMaterial3D
var m_comb: StandardMaterial3D
var m_beak: StandardMaterial3D
var m_rust: StandardMaterial3D
var m_coat: StandardMaterial3D

var count_label: Label
var count_caption: Label
var basket_label: Label


func _ready() -> void:
	rng.seed = 11
	has_field = false
	can_jump = true
	shots_mode = "--shots" in OS.get_cmdline_user_args()
	ledger_ids = ["pluck", "basket", "autograb", "helper", "worker", "machine", "line", "route", "net", "vac", "claw"]
	for k in ZONE_POOL.size():
		pool.append(ZONE_POOL[k])
		unlocked.append(k == 0)
		gates.append(null)
	hunger = Hunger.new()
	endings = Endings.new()
	for n in [hunger, endings]:
		n.g = self
		add_child(n)
	_make_materials()
	_restyle_materials()
	_make_chicken_materials()
	_build_environment()
	_build_ground()
	_build_surroundings()
	_daytime_colors()
	_build_cellar()
	_build_feeding_pipe()
	_build_yard()
	_build_big_coop()
	_build_flock()
	_build_ghost()
	_build_machine()
	_build_chute()
	_build_player()
	player.position = Vector3(-1.0, 0, 1.5)
	tool_rest_pos = Vector3(0.2, -0.42, -0.62)
	tool_rest_rot = Vector3(0.2, 0, 0)
	yaw = 0.0
	pitch = -0.18
	_build_hud()
	post_mat.shader = load("res://farm/dread/paint_post.gdshader")
	post_mat.set_shader_parameter("brush", 1.0)
	_build_chicken_hud()
	_build_toolbar()
	_build_audio()
	_refresh_ledger()
	_refill_real()
	if not shots_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if shots_mode:
		var shots := Node.new()
		shots.set_script(load("res://farm/dread/chicken_shots.gd"))
		add_child(shots)
	get_window().size_changed.connect(apply_render_scale)
	set_quality(low_quality)
	_apply_tension(0.0)     # 主選單一開始就暫停，不先套用白天，背景會是一片漆黑的晚上
	_setup_menu.call_deferred()


# ───────────────────────── 選單、存檔、設定
# 主選單和暫停選單在 chicken_menu.gd。只有直接執行這個場景時才有選單和存檔（測試、截圖時沒有）。

var menu: Node = null
var loading := false                  # 讀檔中：不跳標題、不出聲
var migrated := false                 # 剛讀進來的是舊版存檔（已換算）
var play_time := 0.0
var mouse_sens := 0.0025
var hand_bob := true
var low_quality := false


func _setup_menu() -> void:
	if shots_mode or get_tree().current_scene != self:
		return
	menu = CanvasLayer.new()
	menu.set_script(load("res://farm/dread/chicken_menu.gd"))
	menu.game = self
	add_child(menu)


# 存檔：遊戲進度全部變成一個 Dictionary（存成 JSON）
func save_data() -> Dictionary:
	var pcs := []
	for c in pieces:
		pcs.append([c.x, c.y, c.z, pieces[c]["kind"], pieces[c]["dir"]])
	var pl := pool.duplicate()
	if held != null and not held_naked:
		pl[held_zone] += held_n   # 還沒拔完的那一批放回原本那一區
	return {
		"v": SAVE_VERSION, "money": money, "pool": pl, "unlocked": unlocked.duplicate(), "fed": fed, "sold": sold,
		"pluck_lv": pluck_lv, "basket_lv": basket_lv, "autograb_lv": autograb_lv, "helpers": helpers, "worker_speed_lv": worker_speed_lv,
		"line_lv": line_lv, "machine_lv": machine_lv, "feeders": feeders(),
		"price_mult": price_mult, "line_mult": line_mult, "helper_mult": helper_mult, "calm": calm,
		"basket": basket, "event_i": event_i, "boon_i": boon_i, "sell_i": sell_i, "stock": stock.duplicate(), "boon_owed": boon_owed.duplicate(),
		"pieces": pcs, "pos": [player.position.x, player.position.y, player.position.z], "yaw": yaw,
		"finished": finished, "tension": tension, "play_time": play_time,
		"mut_seen": mut_seen, "basket_muts": basket_muts.duplicate(), "her": hunger.save(), "ending_kind": endings.locked, "net_lv": net_lv, "vac_lv": vac_lv, "claw_lv": claw_lv, "claw_owned": claw_owned, "claw_uses": claw_uses, "tool": tool,
		"watch_told": watch_told, "watch_steals": watch_steals, "gaze_told": gaze_told,
		"basket_specials": basket_specials.duplicate(), "held_special": held_special if held != null and not held_naked else "",
	}


func apply_save(d: Dictionary) -> void:
	loading = true
	money = float(d.get("money", 0.0))
	var pl: Array = d.get("pool", [])
	var ver := int(d.get("v", 1))
	migrated = false
	for k in mini(pl.size(), pool.size()):
		if ver < 2:
			# 第 1 版的區域大小不一樣：照每一區「還剩幾成」換算，完成度大致不變
			pool[k] = int(round(float(pl[k]) / OLD_ZONE_POOL[k] * ZONE_POOL[k]))
			migrated = true
		else:
			pool[k] = maxi(0, int(pl[k]))
	fed = int(d.get("fed", 0))
	sold = int(d.get("sold", 0))
	pluck_lv = int(d.get("pluck_lv", 0))
	basket_lv = int(d.get("basket_lv", 0))
	if ver < 3:
		# 手勁、背簍從 4 級改成 5 級：換到效果不比原本差的那一級
		pluck_lv = OLD_PLUCK_MAP[clampi(pluck_lv, 0, 4)]
		basket_lv = OLD_BASKET_MAP[clampi(basket_lv, 0, 4)]
		migrated = true
	pluck_lv = clampi(pluck_lv, 0, PLUCK_CLICKS.size() - 1)
	basket_lv = clampi(basket_lv, 0, BASKET_SIZES.size() - 1)
	autograb_lv = clampi(int(d.get("autograb_lv", 0)), 0, AUTOGRAB_RANGE.size() - 1)
	worker_speed_lv = int(d.get("worker_speed_lv", 0))
	line_lv = int(d.get("line_lv", 0))
	machine_lv = int(d.get("machine_lv", 0))
	price_mult = float(d.get("price_mult", 1.0))
	line_mult = float(d.get("line_mult", 1.0))
	helper_mult = float(d.get("helper_mult", 1.0))
	calm = bool(d.get("calm", false))
	basket = int(d.get("basket", 0))
	var bm: Array = d.get("basket_muts", [0, 0])
	for i in basket_muts.size():      # 舊存檔只有前兩個階段
		basket_muts[i] = int(bm[i]) if i < bm.size() else 0
	hunger.restore(d.get("her", {}))
	var ek := str(d.get("ending_kind", ""))
	endings.locked = ek if ek in endings.ORDER else ""
	event_i = int(d.get("event_i", 0))
	mut_seen = clampi(int(d.get("mut_seen", 0)), 0, MUT_LINES.size() - 1)
	if ver < 2:
		# 怪事的清單換過了：已經過了的就算發生過，不再補放
		var left := 0
		for v in pool:
			left += v
		event_i = 0
		while event_i < EVENTS.size() and left <= EVENTS[event_i][0]:
			event_i += 1
	boon_i = clampi(int(d.get("boon_i", 0)), 0, BOONS.size())
	boon_owed.clear()
	for i in d.get("boon_owed", []):
		boon_owed.append(int(i))
	sell_i = int(d.get("sell_i", 0))
	net_lv = clampi(int(d.get("net_lv", 0)), 0, 5)
	vac_lv = clampi(int(d.get("vac_lv", 0)), 0, 5)
	claw_lv = clampi(int(d.get("claw_lv", 0)), 0, 5)
	claw_uses = int(d.get("claw_uses", 0))
	watch_told = bool(d.get("watch_told", false))
	watch_steals = int(d.get("watch_steals", 0))
	gaze_told = bool(d.get("gaze_told", false))
	# 第 4 版以前，投餵 1000 隻的獎勵是「售價 +10%」：已經拿過的人保留加成，另外補給通道的手
	claw_owned = bool(d.get("claw_owned", false)) or (ver < 4 and boon_i > _boon_index("claw"))
	if ver < 4 and boon_i > _boon_index("claw"):
		migrated = true
	var st: Array = d.get("stock", [])
	for k in mini(st.size(), stock.size()):
		stock[k] = int(st[k])
	play_time = float(d.get("play_time", 0.0))
	var ul: Array = d.get("unlocked", [])
	for k in range(1, mini(ul.size(), unlocked.size())):
		if bool(ul[k]):
			_unlock(k)
	for i in mini(int(d.get("helpers", 0)), HELPER_SLOTS.size()):
		_add_worker(HELPER_SLOTS[i])
		helpers += 1
	# 舊版只有「全部送去哪裡」一個開關：開著通道就是全部幫手去投餵
	set_feeders(int(d.get("feeders", workers.size() if bool(d.get("to_chute", false)) else 0)))
	for pc in d.get("pieces", []):
		place_piece(Vector3i(int(pc[0]), int(pc[1]), int(pc[2])), int(pc[3]), int(pc[4]), true)
	var pos: Array = d.get("pos", [])
	if pos.size() == 3:
		player.position = Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
		# 舊存檔的傳輸帶沒有碰撞，人可能剛好站在格子裡：抬到皮帶上面，免得卡進去
		var lv := cell_level(player.position.y + 0.3)
		if pieces.has(Vector3i(floori(player.position.x), lv, floori(player.position.z))) and player.position.y < lv * TIER_H + BELT_H:
			player.position.y = lv * TIER_H + BELT_H + 0.05
	yaw = float(d.get("yaw", 0.0))
	tension = float(d.get("tension", 0.0))
	tool = int(d.get("tool", 0))
	if not tool_owned(tool):
		tool = 0
	_rebuild_gear()
	_refresh_toolbar()
	_counts_changed()
	if bool(d.get("finished", false)) and not finished:
		_finish()
	basket_specials.clear()
	for sp in d.get("basket_specials", []):
		if SPECIALS.has(sp) and basket_specials.size() < basket:
			basket_specials.append(sp)
	# 存檔時手上那隻特殊雞還沒拔完：放回牠那一區，讀檔後再抓一次
	var hs := str(d.get("held_special", ""))
	if SPECIALS.has(hs) and not finished:
		for k in range(ZONE_POOL.size() - 1, 0, -1):
			if unlocked[k] and pool[k] > 1:
				spawn_special(hs, k)
				break
	_refresh_ledger()
	loading = false


var render_scale := 0.0               # 3D 畫面的解析度比例，0 = 自動
var paint_amount := 0.0               # 筆刷濾鏡的強度（設定裡調）
const AUTO_LINES := 1440.0            # 自動：3D 最多畫到這麼多條線，更高的螢幕再放大（文字和介面不受影響）


func set_quality(low: bool) -> void:
	low_quality = low
	env.volumetric_fog_enabled = not low
	env.ssao_enabled = not low
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 40.0 if low else 70.0
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	var vp := get_viewport()
	vp.msaa_3d = Viewport.MSAA_DISABLED if low else Viewport.MSAA_2X
	# FXAA 會把整張畫面抹糊，換成只修邊緣的 SMAA
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if low else Viewport.SCREEN_SPACE_AA_SMAA
	apply_render_scale()
	for l in work_lights:
		l.shadow_enabled = not low


func auto_scale(lines: float) -> float:
	return clampf(AUTO_LINES / maxf(lines, 1.0), 0.5, 1.0)


func apply_render_scale() -> void:
	if not is_inside_tree():
		return
	var vp := get_viewport()
	var v := render_scale if render_scale > 0.0 else auto_scale(float(get_window().size.y))
	if low_quality:
		v = minf(v, 0.75)
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if v < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.fsr_sharpness = 0.2
	vp.mesh_lod_threshold = 2.0
	vp.scaling_3d_scale = v


# ───────────────────────── 外觀

# ───────────────────────── 畫風
# 手繪感：貼圖是 tex/make_textures.py 畫出來的（木板、掉漆、秋天的草地），
# 再加上 paint_post.gdshader 的筆刷濾鏡和午後的暖光。

var _tex_cache := {}
var _mat_cache := {}
var m_teal: StandardMaterial3D
var m_redwood: StandardMaterial3D
var m_whitewood: StandardMaterial3D
var m_sheet: StandardMaterial3D
var m_wire: StandardMaterial3D
var m_bark: StandardMaterial3D
var m_straw: StandardMaterial3D


func _tex(tex_name: String) -> Texture2D:
	if _tex_cache.has(tex_name):
		return _tex_cache[tex_name]
	var path := TEX_DIR + tex_name + ".png"
	var t: Texture2D
	if ResourceLoader.exists(path):
		t = load(path)
	else:
		# 還沒被編輯器匯入時，直接讀 png
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		img.generate_mipmaps()
		t = ImageTexture.create_from_image(img)
	_tex_cache[tex_name] = t
	return t


func _pmat(tex_name: String, tint := Color.WHITE, uv := 1.0, world := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex(tex_name)
	m.albedo_color = tint
	m.roughness = 0.92
	m.uv1_triplanar = true
	m.uv1_world_triplanar = world
	m.uv1_scale = Vector3(uv, uv, uv)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func _restyle_materials() -> void:
	m_wood = _pmat("wood_planks", Color(1.0, 0.95, 0.9), 0.6)
	m_wood_dark = _pmat("wood_planks_dark", Color(0.9, 0.82, 0.75), 0.6)
	m_teal = _pmat("wood_teal", Color.WHITE, 0.5)
	m_redwood = _pmat("wood_red", Color.WHITE, 0.5)
	m_whitewood = _pmat("wood_white", Color.WHITE, 0.5)
	m_sheet = _pmat("metal_sheet", Color.WHITE, 0.3)
	m_sheet.metallic = 0.35
	m_sheet.roughness = 0.6
	m_bark = _mat(Color(0.3, 0.24, 0.19), 0.95, 0.06, Color(0.16, 0.12, 0.1), 1.5)
	m_straw = _pmat("dirt_painted", Color(1.0, 0.9, 0.62), 0.18, true)
	m_wire = StandardMaterial3D.new()
	m_wire.albedo_texture = _tex("wire")
	m_wire.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m_wire.alpha_scissor_threshold = 0.4
	m_wire.cull_mode = BaseMaterial3D.CULL_DISABLED
	m_wire.metallic = 0.5
	m_wire.roughness = 0.5
	m_wire.uv1_scale = Vector3(2.9 / 0.45, 2.0 / 0.45, 1)   # 一格雞網 2.9×2.0 公尺，每 0.45 公尺重複


# 一片隨機的舊木板：大多是原木色，偶爾是褪色的藍綠、白、紅漆
func _board_mat() -> StandardMaterial3D:
	var r := rng.randf()
	if r < 0.62:
		return m_wood
	if r < 0.74:
		return m_wood_dark
	if r < 0.86:
		return m_teal
	if r < 0.94:
		return m_whitewood
	return m_redwood


# 白天看起來要像一座普通的農場：秋天午後，草地有綠有黃
func _daytime_colors() -> void:
	m_ground.albedo_texture = _tex("grass_painted")
	m_ground.albedo_color = Color(0.95, 0.95, 0.9)
	m_ground.normal_enabled = false
	m_ground.uv1_world_triplanar = true
	m_ground.uv1_scale = Vector3.ONE * 0.07
	m_grass.vertex_color_use_as_albedo = false
	m_grass.albedo_texture = _tex("grass_painted")
	m_grass.albedo_color = Color(1.0, 1.0, 0.85)
	m_grass.uv1_triplanar = true
	m_grass.uv1_world_triplanar = true
	m_grass.uv1_scale = Vector3.ONE * 0.07


func _foliage_mat(col: Color) -> StandardMaterial3D:
	var key := col.to_html()
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := _pmat("foliage", col, 0.9)
	m.backlight_enabled = true
	m.backlight = col.darkened(0.4)
	_mat_cache[key] = m
	return m


const LEAF_COLORS := [
	Color(0.98, 0.55, 0.2), Color(0.9, 0.35, 0.15), Color(0.98, 0.75, 0.28),
	Color(0.8, 0.45, 0.18), Color(0.55, 0.6, 0.25), Color(0.38, 0.48, 0.22),
]


func _autumn_tree(p: Vector3, h: float, col: Color) -> void:
	var t := Node3D.new()
	t.position = p
	t.rotation.y = rng.randf() * TAU
	add_child(t)
	_mi(_cyl(h * 0.025, h * 0.045, h * 0.62, 7), m_bark, t, Vector3(0, h * 0.31, 0), Vector3(rng.randf_range(-0.06, 0.06), 0, rng.randf_range(-0.06, 0.06)))
	var fm := _foliage_mat(col)
	var fm2 := _foliage_mat(col.lerp(LEAF_COLORS[rng.randi() % LEAF_COLORS.size()], 0.35))
	for k in 7:
		var r := h * rng.randf_range(0.15, 0.24)
		var off := Vector3(rng.randf_range(-1, 1) * h * 0.2, h * rng.randf_range(0.55, 0.86), rng.randf_range(-1, 1) * h * 0.2)
		_mi(_sphere(r, 10), fm if k % 3 else fm2, t, off, Vector3(rng.randf() * 3.0, rng.randf() * 3.0, 0), Vector3(1.0, rng.randf_range(0.7, 0.95), rng.randf_range(0.85, 1.1)))
	# 掉在地上的葉子
	var leaves := PlaneMesh.new()
	leaves.size = Vector2(h * 0.7, h * 0.7)
	var lm := _foliage_mat(col.darkened(0.15))
	_mi(leaves, lm, t, Vector3(0, 0.02, 0))


func _in_coop_zone(p: Vector3, margin: float) -> bool:
	return p.x > COOP.position.x - margin and p.x < COOP.end.x + margin and p.z > COOP.position.y - margin and p.z < RUN_Z.y + margin


# 高高的木板圍籬（院子後面的背景）
func _plank_fence(a: Vector3, b: Vector3) -> void:
	var d := b - a
	var n := int(ceil(d.length() / 2.4))
	for i in n:
		var p := a + d * ((i + 0.5) / n)
		var panel := _mi(_box(Vector3(0.08, rng.randf_range(1.8, 2.05), d.length() / n - 0.03)), m_wood_dark if rng.randf() < 0.7 else m_wood, self, p + Vector3(0, 0.95, 0))
		panel.look_at(panel.position + Vector3(d.z, 0, -d.x), Vector3.UP)
		panel.rotation.z = rng.randf_range(-0.03, 0.03)
		panel.rotation.x = rng.randf_range(-0.02, 0.02)
		var post := _mi(_box(Vector3(0.14, 2.15, 0.14)), m_wood_dark, self, a + d * (float(i) / n) + Vector3(0, 1.05, 0))
		post.rotation.y = panel.rotation.y
	var c := _collider(Vector3(0.3, 2.2, d.length()), (a + b) * 0.5 + Vector3(0, 1.1, 0), self)
	c.look_at(c.position + d, Vector3.UP)


func _build_surroundings() -> void:
	# 秋天的樹林：橘、紅、黃，夾一些還綠的
	for i in 110:
		var a := rng.randf() * TAU
		var r := rng.randf_range(20, 48)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		if _in_coop_zone(p, 3.0):
			continue
		if p.distance_to(Vector3(-15, 0, -19)) < 7.0:
			continue
		_autumn_tree(p, rng.randf_range(8, 14), LEAF_COLORS[rng.randi() % LEAF_COLORS.size()])
	for tp in [Vector3(-12.5, 0, 6.5), Vector3(13.5, 0, 6.0), Vector3(-17.0, 0, -6.0), Vector3(18.5, 0, -12.0), Vector3(30.0, 0, -30.0), Vector3(-14.0, 0, -40.0)]:
		_autumn_tree(tp, rng.randf_range(9, 12), LEAF_COLORS[rng.randi() % 4])
	# 院子後面的高木板圍籬
	_plank_fence(Vector3(-14, 0, 9.5), Vector3(16, 0, 9.5))
	_plank_fence(Vector3(16, 0, 9.5), Vector3(16, 0, -18.5))
	_plank_fence(Vector3(-13.5, 0, 9.5), Vector3(-13.5, 0, -12.5))

	# 外婆家：漆都褪了的木板屋，有門廊；遠遠的一扇窗
	var house := Node3D.new()
	house.position = Vector3(-15, 0, -19)
	house.rotation.y = 0.5
	add_child(house)
	_mi(_box(Vector3(7, 4, 5.5)), m_whitewood, house, Vector3(0, 2, 0))
	_mi(_box(Vector3(7.2, 0.5, 5.7)), m_stone, house, Vector3(0, 0.2, 0))
	var roof := PrismMesh.new()
	roof.size = Vector3(7.8, 2.6, 6.2)
	_mi(roof, _pmat("wood_planks_dark", Color(0.55, 0.38, 0.33), 0.6), house, Vector3(0, 5.3, 0))
	_mi(_box(Vector3(0.6, 1.4, 0.6)), m_stone, house, Vector3(2.2, 6.2, 0.8))
	# 門廊
	_mi(_box(Vector3(4.0, 0.15, 1.6)), m_wood, house, Vector3(0.6, 0.45, 3.5))
	for px in [-1.3, 2.5]:
		_mi(_box(Vector3(0.15, 2.6, 0.15)), m_whitewood, house, Vector3(px, 1.8, 4.2))
	_mi(_box(Vector3(4.2, 0.12, 1.8)), m_redwood, house, Vector3(0.6, 3.15, 3.55), Vector3(0.15, 0, 0))
	house_window = _mi(_box(Vector3(1.0, 1.1, 0.05)), null, house, Vector3(-1.6, 2.4, 2.77))
	for fy in [-0.6, 0.6]:
		_mi(_box(Vector3(1.25, 0.1, 0.1)), m_teal, house, Vector3(-1.6, 2.4 + fy, 2.8))
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.1, 0.06, 0.02)
	wm.emission_enabled = true
	wm.emission = Color(1.0, 0.62, 0.3)
	wm.emission_energy_multiplier = 3.0
	house_window.material_override = wm
	house_light = OmniLight3D.new()
	house_light.light_color = Color(1.0, 0.6, 0.3)
	house_light.light_energy = 2.0
	house_light.omni_range = 6.0
	house_light.position = Vector3(-1.6, 2.4, 3.6)
	house.add_child(house_light)
	_mi(_box(Vector3(1.2, 2.2, 0.08)), m_redwood, house, Vector3(1.2, 1.1, 2.78))


func _make_chicken_materials() -> void:
	m_feather = _mat(Color(0.68, 0.64, 0.56), 0.95, 0.35, Color(0.42, 0.37, 0.3), 5.0)
	m_comb = _mat(Color(0.55, 0.06, 0.05), 0.5)
	m_beak = _mat(Color(0.75, 0.55, 0.2), 0.6)
	m_rust = _mat(Color(0.3, 0.17, 0.1), 0.7, 0.15, Color(0.12, 0.08, 0.06), 2.0)
	m_rust.metallic = 0.4
	m_coat = _mat(Color(0.16, 0.17, 0.14), 0.6, 0.2, Color(0.08, 0.09, 0.07), 3.0)


# 雞的外形、骨架和動作都在 chicken_model.gd（面向 -Z，腳底在 y = 0）
const ChickenModel := preload("res://farm/dread/chicken_model.gd")
const Hunger := preload("res://farm/dread/hunger.gd")
const Endings := preload("res://farm/dread/endings.gd")


func _make_chicken(plucked := false, mut := 0, breed := -1) -> ChickenModel:
	var c := ChickenModel.new()
	c.setup(breed if breed >= 0 else ChickenModel.pick_breed(rng.randf()), plucked, mut)
	return c


var _black_mat: StandardMaterial3D
func _black() -> StandardMaterial3D:
	if _black_mat == null:
		_black_mat = StandardMaterial3D.new()
		_black_mat.albedo_color = Color(0.02, 0.02, 0.02)
	return _black_mat


const LOW_FENCE_H := 0.95     # 矮圍欄的碰撞高度：跳得過去
const WORLD_EDGE := 70.0
var run_walls: Array = []      # 圍欄區四周的高牆：圍欄區打開後降成矮圍欄


func _fence_line(a: Vector3, b: Vector3) -> void:
	_wall(Vector2(a.x, a.z), Vector2(b.x, b.z), LOW_FENCE_H)
	var post := _cyl(0.06, 0.07, 1.1, 6)
	var d := b - a
	var n := int(d.length() / 2.0)
	for i in n + 1:
		var p := a + d * (float(i) / maxf(n, 1))
		_mi(post, m_wood, self, p + Vector3(0, 0.5, 0), Vector3(rng.randf_range(-0.1, 0.1), 0, rng.randf_range(-0.1, 0.1)))
		# 每一格都畫橫木（以前有一成五的機率空著，看起來像出入口，其實有碰撞走不過去）
		if i < n:
			var r := _mi(_box(Vector3(0.06, 0.08, d.length() / n)), m_wood, self, p + d / n * 0.5 + Vector3(0, 0.7, 0))
			r.look_at(r.position + d, Vector3.UP)
			r.rotation.z = rng.randf_range(-0.08, 0.08)
			var r2 := _mi(_box(Vector3(0.06, 0.08, d.length() / n)), m_wood, self, p + d / n * 0.5 + Vector3(0, 0.3, 0))
			r2.rotation = r.rotation


func _build_yard() -> void:
	var y := YARD
	var dirt := _pmat("dirt_painted", Color(0.95, 0.9, 0.85), 0.12, true)
	var pm := PlaneMesh.new()
	pm.size = y.size
	_mi(pm, dirt, self, Vector3(y.get_center().x, 0.01, y.get_center().y))
	# 院子的圍籬，南邊留個口
	# 北邊留口通往雞寮，東邊留口通往加工機，南邊留口通往通道
	_fence_line(Vector3(y.position.x, 0, y.position.y), Vector3(YARD_NORTH_GAP.x, 0, y.position.y))
	_fence_line(Vector3(YARD_NORTH_GAP.y, 0, y.position.y), Vector3(y.end.x, 0, y.position.y))
	_fence_line(Vector3(y.position.x, 0, y.position.y), Vector3(y.position.x, 0, y.end.y))
	_fence_line(Vector3(y.end.x, 0, y.position.y), Vector3(y.end.x, 0, YARD_EAST_GAP.x))
	_fence_line(Vector3(y.end.x, 0, YARD_EAST_GAP.y), Vector3(y.end.x, 0, y.end.y))
	_fence_line(Vector3(y.position.x, 0, y.end.y), Vector3(-3.0, 0, y.end.y))
	_fence_line(Vector3(1.0, 0, y.end.y), Vector3(y.end.x, 0, y.end.y))
	# 雞寮前面圍欄區的圍籬（擋住大群雞），中間有一扇門，院子抓完才打開
	var fz := RUN_Z.y
	_fence_line(Vector3(COOP.position.x, 0, fz), Vector3(RUN_GATE_X.x, 0, fz))
	_fence_line(Vector3(RUN_GATE_X.y, 0, fz), Vector3(COOP.end.x, 0, fz))
	run_walls.append(_wall(Vector2(COOP.position.x, fz), Vector2(RUN_GATE_X.x, fz), 2.0))
	run_walls.append(_wall(Vector2(RUN_GATE_X.y, fz), Vector2(COOP.end.x, fz), 2.0))
	for side in [COOP.position.x, COOP.end.x]:
		_fence_line(Vector3(side, 0, fz), Vector3(side, 0, COOP.end.y))
		run_walls.append(_wall(Vector2(side, fz), Vector2(side, COOP.end.y), 2.0))
	# 地圖外圍：看不見的高牆，跳不出去
	for k in 4:
		var e := WORLD_EDGE
		var pts := [Vector2(-e, -e), Vector2(e, -e), Vector2(e, e), Vector2(-e, e)]
		_wall(pts[k], pts[(k + 1) % 4], 6.0)
	var gate := Node3D.new()
	gate.position = Vector3(RUN_GATE_X.x, 0, fz)
	add_child(gate)
	var w := RUN_GATE_X.y - RUN_GATE_X.x
	for yy in [0.3, 0.7, 1.05]:
		_mi(_box(Vector3(w - 0.1, 0.12, 0.05)), m_teal, gate, Vector3(w * 0.5, yy, 0))
	var brace := _mi(_box(Vector3(0.08, 0.1, 2.0)), m_wood, gate, Vector3(w * 0.5, 0.68, 0), Vector3(0, PI * 0.5, 0.36))
	brace.rotation = Vector3(0, PI * 0.5, 0.0)
	brace.rotate_object_local(Vector3.RIGHT, 0.35)
	_mi(_box(Vector3(0.1, 1.3, 0.1)), m_wood, gate, Vector3(0.05, 0.65, 0))
	gates[1] = {"body": _collider(Vector3(w, 2.0, 0.3), gate.position + Vector3(w * 0.5, 1.0, 0), self),
		"swing": [[gate, -1.7]], "drop": [], "pos": gate.position + Vector3(w * 0.5, 0, 0.6)}
	var run := PlaneMesh.new()
	run.size = Vector2(COOP.size.x, RUN_Z.y - COOP.end.y)
	_mi(run, dirt, self, Vector3(COOP.get_center().x, 0.012, (RUN_Z.x + RUN_Z.y) * 0.5 - 0.2))
	# 雞舍
	var coop := Node3D.new()
	coop.position = Vector3(-6.6, 0, -10.8)
	coop.rotation.y = 0.2
	add_child(coop)
	_mi(_box(Vector3(2.6, 1.5, 1.8)), m_wood, coop, Vector3(0, 0.95, 0))
	var roof := PrismMesh.new()
	roof.size = Vector3(3.0, 0.8, 2.2)
	_mi(roof, m_sheet, coop, Vector3(0, 2.1, 0))
	_mi(_box(Vector3(0.5, 0.5, 0.05)), _black(), coop, Vector3(0.5, 0.55, 0.91))
	_mi(_box(Vector3(0.6, 1.1, 0.05)), m_teal, coop, Vector3(-0.6, 0.75, 0.92), Vector3(0, 0, 0.04))
	_mi(_box(Vector3(0.25, 0.05, 1.6)), m_wood, coop, Vector3(0.5, 0.3, 1.5), Vector3(0.45, 0, 0))
	for k in 4:
		_mi(_cyl(0.05, 0.05, 0.25, 6), m_wood, coop, Vector3(-1.2 + k * 0.8, 0.12, 0.7))
	# 院子的工作燈
	for lp in [Vector3(5.3, 0, -3.1), Vector3(-9.2, 0, -3.1), Vector3(5.5, 0, -9.6), Vector3(-2.0, 0, -13.3)]:
		_work_light(lp)
	# 飼料袋和水槽
	_mi(_box(Vector3(1.6, 0.25, 0.4)), m_metal, self, Vector3(-1.5, 0.13, -6.0))
	for k in 3:
		_mi(_box(Vector3(0.5, 0.7, 0.3)), m_burlap, self, Vector3(3.8 + k * 0.1, 0.35, -3.6 - k * 0.45), Vector3(0, k * 0.4, 0.08))


# 雞寮大門：兩片褪色的藍綠木門，一樓抓完前是關著的
func _build_coop_door(fz: float) -> void:
	var w := (DOOR_X.y - DOOR_X.x) * 0.5
	var swing := []
	for side in [0, 1]:
		var hinge := Node3D.new()
		hinge.position = Vector3(DOOR_X.x if side == 0 else DOOR_X.y, 0, fz + 0.3)
		add_child(hinge)
		var dir := 1.0 if side == 0 else -1.0
		var leaf := _mi(_box(Vector3(w - 0.04, 2.2, 0.08)), m_teal, hinge, Vector3(dir * w * 0.5, 1.12, 0))
		leaf.rotation.z = 0.0
		for yy in [0.4, 1.8]:
			_mi(_box(Vector3(w - 0.1, 0.14, 0.05)), m_wood, hinge, Vector3(dir * w * 0.5, yy, 0.07))
		_mi(_box(Vector3(0.1, 0.14, 1.9)), m_wood, hinge, Vector3(dir * w * 0.5, 1.1, 0.07), Vector3(0, PI * 0.5, 0)).rotate_object_local(Vector3.RIGHT, dir * 0.6)
		swing.append([hinge, dir * 1.9])
	var x := (DOOR_X.x + DOOR_X.y) * 0.5
	gates[2] = {"body": _collider(Vector3(DOOR_X.y - DOOR_X.x, 2.3, 0.3), Vector3(x, 1.15, fz + 0.3), self),
		"swing": swing, "drop": [], "pos": Vector3(x, 0, fz + 1.0)}


# 往上一層的木板樓梯；樓梯口釘了木板，前一層抓完才拆掉
func _build_stair(k: int) -> void:
	var lx: float = LANE_X[k - 1]
	var y0 := (k - 1) * TIER_H
	var run := RAMP_Z.x - RAMP_Z.y
	var L := sqrt(run * run + TIER_H * TIER_H)
	var ang := atan2(TIER_H, run)
	var mid := Vector3(lx, y0 + TIER_H * 0.5, (RAMP_Z.x + RAMP_Z.y) * 0.5)
	var ramp := _mi(_box(Vector3(1.2, 0.08, L)), m_wood, self, mid, Vector3(ang, 0, 0))
	ramp.position.y -= 0.04
	_collider(Vector3(1.2, 0.1, L + 0.2), mid - Vector3(0, 0.05, 0), self, Vector3(ang, 0, 0))
	for sl in 12:
		var t := (sl + 0.5) / 12.0
		_mi(_box(Vector3(1.2, 0.05, 0.08)), m_wood_dark, self, Vector3(lx, y0 + t * TIER_H + 0.02, RAMP_Z.x - t * run))
	for side in [-1.0, 1.0]:
		_mi(_box(Vector3(0.06, 0.08, L)), m_wood, self, mid + Vector3(side * 0.62, 0.9, 0), Vector3(ang, 0, 0))
		for t in [0.05, 0.5, 0.95]:
			_mi(_box(Vector3(0.06, 0.95, 0.06)), m_wood_dark, self, Vector3(lx + side * 0.62, y0 + t * TIER_H + 0.45, RAMP_Z.x - t * run))
	# 樓梯口的木板（打叉）
	var bar := Node3D.new()
	bar.position = Vector3(lx, y0, RAMP_Z.x + 0.35)
	add_child(bar)
	var drops := []
	for r in [0.6, -0.6]:
		drops.append(_mi(_box(Vector3(1.6, 0.16, 0.05)), _board_mat(), bar, Vector3(0, 0.85, 0), Vector3(0, 0, r)))
	drops.append(_mi(_box(Vector3(1.4, 0.18, 0.05)), m_wood, bar, Vector3(0, 1.4, 0.03), Vector3(0, 0, 0.05)))
	drops.append(_mi(_box(Vector3(1.4, 0.18, 0.05)), m_wood, bar, Vector3(0, 0.35, 0.03), Vector3(0, 0, -0.04)))
	gates[k + 2] = {"body": _collider(Vector3(1.4, 2.0, 0.2), bar.position + Vector3(0, 1.0, 0), self),
		"swing": [], "drop": drops, "pos": bar.position + Vector3(0, 0, 0.8)}


func _unlock(k: int) -> void:
	if unlocked[k]:
		return
	unlocked[k] = true
	if k == 1:
		# 圍欄區打開了：四周的圍欄變成跳得過去的矮圍欄
		for wb in run_walls:
			var cs: CollisionShape3D = wb.get_child(0)
			var bs: BoxShape3D = cs.shape
			wb.position.y = LOW_FENCE_H * 0.5
			bs.size.y = LOW_FENCE_H
	if k == 2 and not boon_owed.is_empty():
		_grant_owed_boons.call_deferred()
	var g = gates[k]
	gates[k] = null
	sfx("unlock", -4.0, 0.0)
	if g != null:
		sfx_at("gate_open", g["pos"] + Vector3(0, 1.0, 0), -4.0, 0.05)
		g["body"].queue_free()
		for sw in g["swing"]:
			var t := create_tween()
			t.tween_property(sw[0], "rotation:y", sw[1], 0.01 if shots_mode else 1.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		for i in g["drop"].size():
			var d: Node3D = g["drop"][i]
			var t := create_tween()
			t.tween_interval(0.0 if shots_mode else i * 0.15)
			t.set_parallel(true)
			t.tween_property(d, "position", d.position + Vector3(rng.randf_range(-0.6, 0.6), -0.3 - d.position.y + 0.04, rng.randf_range(0.3, 0.9)), 0.01 if shots_mode else 0.5).set_ease(Tween.EASE_IN)
			t.tween_property(d, "rotation", Vector3(PI * 0.5, rng.randf_range(-1, 1), 0), 0.01 if shots_mode else 0.5)
	if loading:
		_refill_real()
		return
	show_text(UNLOCK_TEXT[k])
	if k == 2 or k == 3:
		# 每開一個大區就給一種新工具
		var ti := k - 1
		show_banner("%s 打開了！新工具：%s" % [ZONE_NAMES[k], TOOL_NAMES[ti]],
			("按 %d 拿出%s（1 換回徒手）。" % [ti + 1, TOOL_NAMES[ti]]) + ("也可以按 B 蓋傳輸帶了" if k == 2 else "按住左鍵吸，會過熱"))
		set_tool(ti)
		_refresh_toolbar()
		_refresh_ledger()
	else:
		show_banner("%s 打開了！" % ZONE_NAMES[k], "往那邊走，裡面還有更多雞")
	if g != null:
		var mk := Label3D.new()
		mk.text = "▼ 打開了"
		mk.font_size = 90
		mk.pixel_size = 0.006
		mk.modulate = Color(1.0, 0.86, 0.4)
		mk.outline_size = 16
		mk.outline_modulate = Color(0.25, 0.14, 0.05)
		mk.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		mk.no_depth_test = true
		mk.render_priority = 120
		mk.outline_render_priority = 119
		mk.position = g["pos"] + Vector3(0, 2.6, 0)
		add_child(mk)
		var t := create_tween().set_loops(12)
		t.tween_property(mk, "position:y", mk.position.y + 0.3, 0.6).set_trans(Tween.TRANS_SINE)
		t.tween_property(mk, "position:y", mk.position.y, 0.6).set_trans(Tween.TRANS_SINE)
		t.finished.connect(mk.queue_free)
	_refill_real()
	_refresh_ledger()


func _check_unlocks() -> void:
	for k in range(1, ZONE_POOL.size()):
		if not unlocked[k] and unlocked[k - 1] and pool[k - 1] <= unlock_at(k - 1):
			_unlock(k)


func unlock_at(k: int) -> int:
	return int(ceil(ZONE_POOL[k] * UNLOCK_LEFT))


func zone_rect(k: int) -> Rect2:
	if k == 0:
		return YARD.grow(-0.5)
	if k == 1:
		return Rect2(COOP.position.x + 0.5, RUN_Z.x + 0.2, COOP.size.x - 1.0, RUN_Z.y - RUN_Z.x - 0.6)
	# 雞寮裡面：左邊留給樓梯
	return Rect2(-4.6, COOP.position.y + 0.5, COOP.end.x - 0.5 + 4.6, COOP.size.y - 1.4)


func zone_y(k: int) -> float:
	return 0.0 if k <= 2 else (k - 2) * TIER_H


func _zone_point(k: int) -> Vector3:
	var r := zone_rect(k)
	var z := rng.randf_range(r.position.y, r.end.y)
	if k >= 2:
		# 雞寮裡：大多待在靠正面的地方，走進門就看得到
		z = maxf(r.end.y - absf(rng.randfn(0.0, 6.0)), r.position.y)
	return Vector3(rng.randf_range(r.position.x, r.end.x), zone_y(k), z)


# 四層樓高的破木棚：正面是雞網和矮木板，側面和後面是一片片有縫的舊木板，
# 陽光從板縫和屋頂的破洞透進去。一層 TIER_H 公尺，裡面擠滿了雞。
func _build_big_coop() -> void:
	var c := COOP
	var top := TIER_H * TIERS
	var fz := c.end.y                     # 正面的 z
	var bz := c.position.y
	var cx := c.get_center().x
	var cz := c.get_center().y
	# 地上鋪稻草；每層的樓板
	var floor0 := PlaneMesh.new()
	floor0.size = c.size
	_mi(floor0, m_straw, self, Vector3(cx, 0.015, cz))
	var straw_top := _pmat("dirt_painted", Color(1.0, 0.88, 0.6), 0.25, true)
	for k in range(1, TIERS):
		var y := k * TIER_H
		# 樓板（留一個樓梯口），人可以走在上面
		var hole := Rect2(LANE_X[k - 1] - 0.75, RAMP_Z.y - 0.3, 1.5, RAMP_Z.x - RAMP_Z.y + 0.7)
		var pieces := [
			Rect2(c.position.x, c.position.y, c.size.x, hole.position.y - c.position.y),
			Rect2(c.position.x, hole.end.y, c.size.x, c.end.y - hole.end.y),
			Rect2(c.position.x, hole.position.y, hole.position.x - c.position.x, hole.size.y),
			Rect2(hole.end.x, hole.position.y, c.end.x - hole.end.x, hole.size.y),
		]
		for r: Rect2 in pieces:
			if r.size.x < 0.01 or r.size.y < 0.01:
				continue
			var pc := Vector3(r.get_center().x, y - 0.08, r.get_center().y)
			_mi(_box(Vector3(r.size.x, 0.16, r.size.y)), m_wood_dark, self, pc)
			_collider(Vector3(r.size.x, 0.16, r.size.y), pc, self)
			var sp := PlaneMesh.new()
			sp.size = r.size - Vector2(0.05, 0.05)
			_mi(sp, straw_top, self, Vector3(pc.x, y + 0.005, pc.z))
		# 樓板的邊樑
		_mi(_box(Vector3(c.size.x + 0.3, 0.3, 0.22)), m_wood, self, Vector3(cx, y - 0.1, fz + 0.05))
		# 樓梯：從下一層的前面往後爬上來
		_build_stair(k)
	# 柱子：正面每 3 公尺一根，裡面兩排
	var bays := int(c.size.x / 3.0)
	for i in bays + 1:
		var x := c.position.x + i * c.size.x / bays
		_mi(_box(Vector3(0.26, top + 0.4, 0.26)), m_wood, self, Vector3(x, (top + 0.4) * 0.5, fz + 0.1), Vector3(0, 0, rng.randf_range(-0.012, 0.012)))
		if i % 2 == 0:
			for zz in [cz + 4.0, cz - 4.0]:
				_mi(_box(Vector3(0.22, top, 0.22)), m_wood_dark, self, Vector3(x, top * 0.5, zz))
	# 正面：每格下面一排矮木板、上面雞網；有幾格網子破了
	for k in TIERS:
		var y := k * TIER_H
		for i in bays:
			var x0 := c.position.x + i * c.size.x / bays
			var w := c.size.x / bays
			if k == 0 and absf(x0 - DOOR_X.x) < 0.1:
				continue   # 大門那一格
			var kick := _mi(_box(Vector3(w - 0.1, 0.2, 0.06)), _board_mat(), self, Vector3(x0 + w * 0.5, y + 0.1, fz + 0.2))
			kick.rotation.z = rng.randf_range(-0.03, 0.03)
			if rng.randf() < 0.88:
				var q := QuadMesh.new()
				q.size = Vector2(w - 0.1, TIER_H - 0.4)
				var wire := _mi(q, m_wire, self, Vector3(x0 + w * 0.5, y + 0.2 + (TIER_H - 0.4) * 0.5, fz + 0.22))
				wire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				# 遠遠看，鐵絲比一個像素還細，只會變成蓋在雞身上的雜點：走近才看得到
				wire.visibility_range_end = 11.0
				wire.visibility_range_end_margin = 2.0
			# 釘上去補洞的板子
			if rng.randf() < 0.18:
				var patch := _mi(_box(Vector3(rng.randf_range(0.6, 1.4), 0.22, 0.05)), _board_mat(), self,
					Vector3(x0 + rng.randf_range(0.5, w - 0.5), y + rng.randf_range(0.9, 1.9), fz + 0.25))
				patch.rotation.z = rng.randf_range(-0.5, 0.5)
	# 正面擋人：留一個大門
	_wall(Vector2(c.position.x, fz + 0.2), Vector2(DOOR_X.x, fz + 0.2), top)
	_wall(Vector2(DOOR_X.y, fz + 0.2), Vector2(c.end.x, fz + 0.2), top)
	_wall(Vector2(DOOR_X.x, fz + 0.2), Vector2(DOOR_X.y, fz + 0.2), top - 2.3, 2.3)
	_build_coop_door(fz)
	# 側面、後面：一片一片直立的舊木板，板縫透光；少數幾片掉了
	var walls := [
		[Vector3(c.position.x, 0, fz), Vector3(c.position.x, 0, bz)],
		[Vector3(c.end.x, 0, fz), Vector3(c.end.x, 0, bz)],
		[Vector3(c.position.x, 0, bz), Vector3(c.end.x, 0, bz)],
	]
	for wl in walls:
		var a: Vector3 = wl[0]
		var b: Vector3 = wl[1]
		var d := b - a
		var n := int(d.length() / 0.34)
		var run_mat := _board_mat()
		for i in n:
			if rng.randf() < 0.2:
				run_mat = _board_mat()
			if rng.randf() < 0.05:
				continue
			var p := a + d * ((i + 0.5) / n)
			var h := top + rng.randf_range(-0.25, 0.1)
			var bd := _mi(_box(Vector3(0.05, h, 0.3)), run_mat, self, p + Vector3(0, h * 0.5, 0))
			bd.look_at(bd.position + Vector3(d.z, 0, -d.x), Vector3.UP)
			bd.rotate_object_local(Vector3.FORWARD, rng.randf_range(-0.01, 0.01))
		_collider(Vector3(0.3, top, d.length()), (a + b) * 0.5 + Vector3(0, top * 0.5, 0), self).look_at((a + b) * 0.5 + Vector3(0, top * 0.5, 0) + d, Vector3.UP)
		# 外面加幾條橫的補強木條
		for yy in [1.2, top * 0.5, top - 0.8]:
			var rail := _mi(_box(Vector3(0.08, 0.18, d.length())), m_wood, self, (a + b) * 0.5 + Vector3(0, yy, 0))
			rail.look_at(rail.position + d, Vector3.UP)
			rail.translate_object_local(Vector3(0.08 if wl != walls[0] else -0.08, 0, 0))
	# 東邊的牆釘了幾片鐵皮
	for k in 4:
		var sh := _mi(_box(Vector3(0.03, rng.randf_range(1.6, 2.4), rng.randf_range(1.8, 3.0))), m_sheet, self,
			Vector3(c.end.x + 0.12, rng.randf_range(1.5, top - 1.5), rng.randf_range(bz + 3, fz - 3)))
		sh.rotation.x = rng.randf_range(-0.08, 0.08)
	# 屋頂：兩面斜的，一段段鐵皮和木板拼起來，段跟段之間有縫
	var rise := 4.6
	var half := c.size.y * 0.5 + 1.0
	var slope := atan2(rise, half)
	var slab_len := sqrt(half * half + rise * rise)
	var segs := 7
	for side in [-1.0, 1.0]:
		for i in segs:
			var sw := (c.size.x + 1.6) / segs
			var x := c.position.x - 0.8 + (i + 0.5) * sw
			var m := m_sheet if (i + int(side > 0)) % 2 == 0 else m_wood_dark
			var slab := _mi(_box(Vector3(sw - rng.randf_range(0.08, 0.35), 0.08, slab_len)), m, self,
				Vector3(x, top + rise * 0.5 + 0.1, cz + side * half * 0.5))
			slab.rotation.x = side * slope
			slab.rotation.z = rng.randf_range(-0.015, 0.015)
	_mi(_box(Vector3(c.size.x + 1.8, 0.3, 0.4)), m_wood, self, Vector3(cx, top + rise + 0.15, cz))
	# 兩頭的山牆
	for gx in [c.position.x, c.end.x]:
		var gable := PrismMesh.new()
		gable.size = Vector3(c.size.y, rise, 0.12)
		_mi(gable, m_wood_dark, self, Vector3(gx, top + rise * 0.5, cz), Vector3(0, PI * 0.5, 0))
	# 正面的斜坡道，雞從一層走到另一層
	for k in TIERS - 1:
		var x0 := c.position.x + 4.0 + k * 9.0
		var y0 := k * TIER_H
		var ramp := _mi(_box(Vector3(4.2, 0.06, 0.7)), m_wood, self, Vector3(x0 + 2.0, y0 + TIER_H * 0.5 + 0.15, fz + 0.75))
		ramp.rotation.z = atan2(TIER_H, 4.0)
		for sl in 8:
			var t := (sl + 0.5) / 8.0
			_mi(_box(Vector3(0.05, 0.05, 0.7)), m_wood_dark, self,
				Vector3(x0 + t * 4.0, y0 + t * TIER_H + 0.21, fz + 0.75))
		_mi(_box(Vector3(0.12, y0 + TIER_H * 0.5 + 0.2, 0.12)), m_wood_dark, self, Vector3(x0 + 2.0, (y0 + TIER_H * 0.5) * 0.5, fz + 1.05))
	# 招牌
	var sign_board := _mi(_box(Vector3(6.0, 1.3, 0.1)), m_teal, self, Vector3(cx, top - 0.7, fz + 0.4))
	sign_board.rotation.z = 0.02
	var lbl := Label3D.new()
	lbl.text = "雞　寮"
	lbl.font = load("res://fonts/NotoSansTC_900Black.ttf")
	lbl.font_size = 160
	lbl.pixel_size = 0.005
	lbl.modulate = Color(0.95, 0.92, 0.84)
	lbl.outline_size = 0
	lbl.shaded = true
	lbl.render_priority = 120
	lbl.position = Vector3(cx, top - 0.7, fz + 0.46)
	lbl.rotation.z = 0.02
	add_child(lbl)


# 看不見的牆（只擋人）
func _wall(a: Vector2, b: Vector2, h: float, y0 := 0.0) -> StaticBody3D:
	var d := b - a
	var c := _collider(Vector3(0.3, h, d.length()), Vector3((a.x + b.x) * 0.5, y0 + h * 0.5, (a.y + b.y) * 0.5), self)
	c.rotation.y = atan2(d.x, d.y)
	return c


func _work_light(p: Vector3) -> void:
	_mi(_cyl(0.05, 0.07, 2.6, 6), m_wood, self, p + Vector3(0, 1.3, 0))
	_mi(_box(Vector3(0.6, 0.05, 0.05)), m_wood, self, p + Vector3(0.25, 2.5, 0))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.3, 0.2, 0.1)
	glass.emission_enabled = true
	glass.emission = Color(1.0, 0.62, 0.3)
	glass.emission_energy_multiplier = 2.5
	_mi(_cyl(0.07, 0.09, 0.18, 8), glass, self, p + Vector3(0.5, 2.3, 0))
	work_glass.append(glass)
	var l := OmniLight3D.new()
	work_lights.append(l)
	l.light_color = Color(1.0, 0.62, 0.32)
	l.light_energy = 1.8
	l.omni_range = 8.0
	l.omni_attenuation = 1.3
	l.position = p + Vector3(0.5, 2.15, 0)
	add_child(l)


# 把好幾個小模型合成一個，每一塊有自己的頂點顏色
func _build_flock() -> void:
	# 遠處的雞群：同一隻雞的簡化版，動作事先算成貼圖，幾千隻各動各的
	var flock := ChickenModel.make_flock(self)
	var mesh: ArrayMesh = flock[0]
	flock_mat = flock[1]
	flock_full = mesh
	flock_lite = ChickenModel.lite_mesh(mesh)
	flock_far = ChickenModel.lite_mesh(mesh, 0.19)
	# 每一區一個雞群：雞寮每一層靠正面的地方最多（從外面看得到），前面的圍欄區一團一團的。
	# 數量跟著那一區剩下的雞變少。
	zone_flocks.append(null)
	zone_flock_pos.append(PackedVector3Array())
	zone_flock_gone.append(PackedByteArray())
	var mmis: Array[MultiMeshInstance3D] = []
	for k in range(1, ZONE_POOL.size()):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = ZONE_FLOCK[k]
		var r := zone_rect(k)
		var fpos := PackedVector3Array()
		fpos.resize(ZONE_FLOCK[k])
		var gone := PackedByteArray()
		gone.resize(ZONE_FLOCK[k])
		var centers: Array[Vector3] = []
		for j in 30:
			centers.append(Vector3(rng.randf_range(r.position.x, r.end.x), 0, rng.randf_range(r.position.y, r.end.y)))
		for i in ZONE_FLOCK[k]:
			var p: Vector3
			if k == 1:
				while true:
					var cc := centers[rng.randi() % centers.size()]
					p = cc + Vector3(rng.randfn(0.0, 1.8), 0, rng.randfn(0.0, 0.9))
					if r.has_point(Vector2(p.x, p.z)):
						break
			else:
				var z := r.end.y - absf(rng.randfn(0.0, 6.0))
				if z < r.position.y:
					z = rng.randf_range(r.position.y, r.end.y)
				p = Vector3(rng.randf_range(r.position.x, r.end.x), 0, z)
			p.y = zone_y(k) + 0.01
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.88, 1.12))
			mm.set_instance_transform(i, Transform3D(b, p))
			fpos[i] = p
			var main: Color = ChickenModel.BREEDS[ChickenModel.pick_breed(rng.randf())]["main"]
			mm.set_instance_custom_data(i, main.darkened(rng.randf_range(0.0, 0.12)).srgb_to_linear())
		zone_flocks.append(mm)
		zone_flock_pos.append(fpos)
		zone_flock_gone.append(gone)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		mmis.append(mmi)
	for mmi in mmis:
		mmi.material_override = flock_mat
	zone_mmis = [null] + mmis


# 加工機擺正對齊格子：佔 3×3 格。四面都有一個入口（黑色開口＋橡膠簾），
# 傳輸帶從任何一面接過來，雞會滑過底下的鐵板、鑽進那一面的入口。
const MACHINE_HALF := 1.0        # 機身半寬
const MACHINE_APRON := 1.5       # 底下鐵板半寬（= 3×3 格的邊）


func _build_machine() -> void:
	var m := Node3D.new()
	m.position = MACHINE_POS
	add_child(m)
	var hazard_y := _mat(Color(0.95, 0.75, 0.15), 0.6)
	# 底下的鐵板（跟傳輸帶一樣高）
	_solid(Vector3(MACHINE_APRON * 2, BELT_H, MACHINE_APRON * 2), Vector3(0, BELT_H * 0.5, 0), m, m_metal)
	for side in 4:
		var rot := side * PI * 0.5
		var edge := Node3D.new()
		edge.rotation.y = rot
		m.add_child(edge)
		# 鐵板邊緣的黃黑警示條
		for k in 6:
			_mi(_box(Vector3(0.5, 0.03, 0.08)), hazard_y if k % 2 == 0 else _black(), edge,
				Vector3(-1.25 + k * 0.5, BELT_H + 0.005, MACHINE_APRON - 0.06))
		# 入口：黑色開口、上面的鐵罩、垂下來的橡膠簾
		_mi(_box(Vector3(1.5, 0.55, 0.06)), _black(), edge, Vector3(0, BELT_H + 0.29, MACHINE_HALF + 0.01))
		_mi(_box(Vector3(1.7, 0.08, 0.3)), m_rust, edge, Vector3(0, BELT_H + 0.6, MACHINE_HALF + 0.12))
		for k in 7:
			_mi(_box(Vector3(0.19, 0.46, 0.015)), _mat(Color(0.12, 0.11, 0.1), 0.9), edge,
				Vector3(-0.6 + k * 0.2, BELT_H + 0.33, MACHINE_HALF + 0.05))
		# 往入口的小箭頭（漆在鐵板上）
		var ar := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.36, 0.3, 0.02)
		ar.mesh = pm
		ar.material_override = hazard_y
		ar.position = Vector3(0, BELT_H + 0.012, MACHINE_HALF + 0.3)
		ar.rotation = Vector3(-PI * 0.5, 0, 0)
		edge.add_child(ar)
	# 機身：紅漆鐵殼＋不鏽鋼框，一看就是工廠的機器
	var paint := _mat(Color(0.6, 0.13, 0.08), 0.55)
	var steel := _mat(Color(0.72, 0.73, 0.75), 0.3)
	steel.metallic = 0.6
	_solid(Vector3(MACHINE_HALF * 2, 1.5, MACHINE_HALF * 2), Vector3(0, BELT_H + 0.75, 0), m, paint)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_mi(_box(Vector3(0.1, 1.55, 0.1)), steel, m, Vector3(sx * (MACHINE_HALF - 0.02), BELT_H + 0.77, sz * (MACHINE_HALF - 0.02)))
	_mi(_box(Vector3(MACHINE_HALF * 2 + 0.06, 0.1, MACHINE_HALF * 2 + 0.06)), steel, m, Vector3(0, BELT_H + 1.52, 0))
	# 前面上方：拔毛滾筒（一根轉動的大滾筒，上面插滿橡膠指頭）＋半圓的護罩
	machine_drum = Node3D.new()
	machine_drum.position = Vector3(0, BELT_H + 1.95, -0.35)
	m.add_child(machine_drum)
	_mi(_cyl(0.36, 0.36, 1.7, 16), steel, machine_drum, Vector3.ZERO, Vector3(0, 0, PI * 0.5))
	var rubber := _mat(Color(0.95, 0.55, 0.15), 0.7)
	for ring in 7:
		for k in 8:
			var a := k * TAU / 8.0 + ring * 0.4
			var f := _mi(_cyl(0.025, 0.035, 0.2, 5), rubber, machine_drum,
				Vector3(-0.72 + ring * 0.24, cos(a) * 0.44, sin(a) * 0.44))
			f.rotation = Vector3(a, 0, 0)
	# 滾筒兩端的軸承座和上面一片斜的鐵蓋（滾筒本身露出來，看得到手指在轉）
	for sx in [-1, 1]:
		_mi(_box(Vector3(0.12, 0.55, 0.3)), steel, m, Vector3(sx * 0.9, BELT_H + 1.8, -0.35))
	var lid := _mi(_box(Vector3(1.9, 0.05, 0.55)), steel, m, Vector3(0, BELT_H + 2.5, -0.2))
	lid.rotation.x = 0.35
	# 後面上方：圓的不鏽鋼漏斗（雞從這裡倒進去）
	var hopper := CylinderMesh.new()
	hopper.top_radius = 0.72
	hopper.bottom_radius = 0.28
	hopper.height = 0.75
	hopper.radial_segments = 18
	hopper.cap_top = false
	var hop_m := steel.duplicate()
	hop_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mi(hopper, hop_m, m, Vector3(0.1, BELT_H + 1.92, 0.45))
	_mi(_cyl(0.6, 0.6, 0.02, 18), _black(), m, Vector3(0.1, BELT_H + 2.1, 0.45))
	# 煙囪：在跑的時候噴蒸氣和羽毛
	_mi(_cyl(0.11, 0.13, 1.3, 10), steel, m, Vector3(0.78, BELT_H + 2.2, 0.75))
	_mi(_cyl(0.17, 0.17, 0.08, 10), steel, m, Vector3(0.78, BELT_H + 2.86, 0.75))
	machine_puff = CPUParticles3D.new()
	machine_puff.amount = 28
	machine_puff.lifetime = 2.2
	machine_puff.direction = Vector3(0, 1, 0)
	machine_puff.spread = 18.0
	machine_puff.initial_velocity_min = 0.8
	machine_puff.initial_velocity_max = 1.4
	machine_puff.gravity = Vector3(0.25, 0.15, 0)
	machine_puff.scale_amount_min = 0.25
	machine_puff.scale_amount_max = 0.6
	var pq := QuadMesh.new()
	pq.size = Vector2(0.5, 0.5)
	machine_puff.mesh = pq
	var pm_m := StandardMaterial3D.new()
	pm_m.albedo_color = Color(0.92, 0.9, 0.86, 0.35)
	pm_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm_m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pm_m.albedo_texture = _soft_dot()
	pm_m.vertex_color_use_as_albedo = true
	pm_m.render_priority = 100      # 畫在後處理之後，不然半透明的煙會被蓋掉
	machine_puff.material_override = pm_m
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.8))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	machine_puff.color_ramp = grad
	machine_puff.position = Vector3(0.78, BELT_H + 2.95, 0.75)
	machine_puff.emitting = false
	m.add_child(machine_puff)
	# 側面的齒輪（會轉）和活塞（會上下）
	machine_gears.clear()
	for k in 3:
		var g := Node3D.new()
		g.position = Vector3(MACHINE_HALF + 0.04, BELT_H + 0.95 + (k % 2) * 0.28, -0.55 + k * 0.5)
		m.add_child(g)
		var r := 0.2 + (k % 2) * 0.06
		_mi(_cyl(r, r, 0.06, 14), m_metal, g, Vector3.ZERO, Vector3(0, 0, PI * 0.5))
		for t in 10:
			var a := t * TAU / 10.0
			_mi(_box(Vector3(0.07, 0.07, 0.06)), m_metal, g, Vector3(0, cos(a) * (r + 0.03), sin(a) * (r + 0.03)))
		_mi(_cyl(0.05, 0.05, 0.08, 8), steel, g, Vector3(0.02, 0, 0), Vector3(0, 0, PI * 0.5))
		machine_gears.append(g)
	machine_piston = _mi(_cyl(0.05, 0.05, 0.7, 8), steel, m, Vector3(-MACHINE_HALF - 0.08, BELT_H + 1.3, 0.5))
	_mi(_cyl(0.09, 0.09, 0.4, 10), m_metal, m, Vector3(-MACHINE_HALF - 0.08, BELT_H + 0.95, 0.5))
	# 出貨口：角落一條斜槽，包好的雞肉盒子滑進木箱
	var tray_chute := _mi(_box(Vector3(0.36, 0.03, 0.75)), steel, m, Vector3(MACHINE_HALF + 0.12, BELT_H + 0.62, MACHINE_HALF - 0.15))
	tray_chute.rotation = Vector3(-0.55, 0, 0)
	tray_chute.rotation_order = EULER_ORDER_YXZ
	_mi(_box(Vector3(0.5, 0.05, 0.08)), _black(), m, Vector3(MACHINE_HALF + 0.12, BELT_H + 0.86, MACHINE_HALF - 0.47))
	var crate := Node3D.new()
	crate.position = Vector3(MACHINE_HALF + 0.12, BELT_H, MACHINE_HALF + 0.38)
	m.add_child(crate)
	for sd in 4:
		var e := Node3D.new()
		e.rotation.y = sd * PI * 0.5
		crate.add_child(e)
		_mi(_box(Vector3(0.56, 0.32, 0.04)), m_wood, e, Vector3(0, 0.16, 0.26))
	_mi(_box(Vector3(0.52, 0.03, 0.52)), m_wood, crate, Vector3(0, 0.015, 0))
	machine_crate = crate
	# 招牌：「雞肉加工」＋一支雞腿，架在兩根柱子上，從遠處就看得到
	for sx in [-1, 1]:
		_mi(_cyl(0.035, 0.035, 1.9, 8), steel, m, Vector3(sx * 0.8, BELT_H + 2.45, 0.2))
	for face in [-1, 1]:
		var board := Node3D.new()
		board.position = Vector3(0, BELT_H + 3.35, face * 0.05 + 0.2)
		board.rotation.y = 0.0 if face < 0 else PI
		m.add_child(board)
		_mi(_box(Vector3(1.7, 0.5, 0.04)), _mat(Color(0.95, 0.9, 0.78), 0.6), board, Vector3.ZERO)
		_mi(_box(Vector3(1.78, 0.58, 0.03)), paint, board, Vector3(0, 0, 0.012))
		var sign := Label3D.new()
		sign.text = "雞肉加工"
		sign.font_size = 96
		sign.pixel_size = 0.0035
		sign.modulate = Color(0.62, 0.1, 0.06)
		sign.outline_size = 0
		sign.render_priority = 120      # 畫在後處理之後，不然會被蓋掉
		sign.font_size = 84
		sign.position = Vector3(0.1, 0, -0.025)
		sign.rotation.y = PI
		board.add_child(sign)
		# 雞腿：肉（圓）＋骨頭（白色棒子和兩顆圓頭）
		var meat := _mi(_sphere(0.12, 10), _mat(Color(0.75, 0.4, 0.18), 0.6), board, Vector3(-0.66, 0.03, -0.04))
		meat.scale = Vector3(1.0, 1.25, 0.5)
		var bone := _mat(Color(0.96, 0.94, 0.88), 0.5)
		var b0 := _mi(_cyl(0.025, 0.025, 0.2, 6), bone, board, Vector3(-0.72, -0.14, -0.04))
		b0.rotation.z = -0.5
		_mi(_sphere(0.035, 6), bone, board, Vector3(-0.79, -0.22, -0.04))
		_mi(_sphere(0.035, 6), bone, board, Vector3(-0.74, -0.25, -0.04))
	# 前面的控制盤：錶、運轉燈、紅色急停鈕
	_mi(_box(Vector3(0.9, 0.5, 0.06)), steel, m, Vector3(0, BELT_H + 1.15, -MACHINE_HALF - 0.04))
	_mi(_cyl(0.11, 0.11, 0.04, 14), _mat(Color(0.95, 0.93, 0.85), 0.4), m, Vector3(-0.22, BELT_H + 1.17, -MACHINE_HALF - 0.08), Vector3(PI * 0.5, 0, 0))
	machine_needle = _mi(_box(Vector3(0.012, 0.09, 0.01)), _black(), m, Vector3(-0.22, BELT_H + 1.17, -MACHINE_HALF - 0.105))
	_mi(_cyl(0.06, 0.06, 0.05, 10), _mat(Color(0.8, 0.08, 0.05), 0.4), m, Vector3(0.3, BELT_H + 1.08, -MACHINE_HALF - 0.08), Vector3(PI * 0.5, 0, 0))
	machine_lamp_mat = StandardMaterial3D.new()
	machine_lamp_mat.albedo_color = Color(0.1, 0.3, 0.05)
	machine_lamp_mat.emission_enabled = true
	machine_lamp_mat.emission = Color(0.3, 1.0, 0.2)
	machine_lamp_mat.emission_energy_multiplier = 2.0
	_mi(_sphere(0.06, 10), machine_lamp_mat, m, Vector3(0.12, BELT_H + 1.28, -MACHINE_HALF - 0.08))
	machine_lamp = OmniLight3D.new()
	machine_lamp.light_color = Color(1.0, 0.5, 0.25)
	machine_lamp.light_energy = 2.2
	machine_lamp.omni_range = 4.5
	machine_lamp.position = Vector3(0, BELT_H + 1.3, -MACHINE_HALF - 0.6)
	m.add_child(machine_lamp)


# 加工機在跑：滾筒、齒輪轉，活塞上下，煙囪冒煙，出貨口一盒一盒掉進木箱
var machine_drum: Node3D
var machine_gears: Array = []
var machine_piston: MeshInstance3D
var machine_puff: CPUParticles3D
var machine_crate: Node3D
var machine_needle: MeshInstance3D
var machine_lamp_mat: StandardMaterial3D
var machine_busy_t := 0.0
var machine_spin := 0.0
var machine_tray_t := 0.0
var machine_trays: Array = []


func _animate_machine(delta: float) -> void:
	if machine_drum == null:
		return
	machine_busy_t = maxf(0.0, machine_busy_t - delta)
	var on := machine_busy_t > 0.0 or (auto_rate() > 0.0 and remaining > 0)
	if machine_cough > 0.0 or stare_t > 0.0:
		on = false
	machine_spin = move_toward(machine_spin, 1.0 if on else 0.0, delta * (1.5 if on else 0.7))
	var now := Time.get_ticks_msec() / 1000.0
	machine_drum.rotation.x -= delta * 9.0 * machine_spin
	for i in machine_gears.size():
		machine_gears[i].rotation.x += delta * 3.0 * machine_spin * (1.0 if i % 2 == 0 else -1.3)
	machine_piston.position.y = BELT_H + 1.3 + sin(now * 7.0) * 0.12 * machine_spin
	machine_needle.rotation.z = lerpf(0.9, -0.7, machine_spin) + sin(now * 13.0) * 0.05 * machine_spin
	machine_puff.emitting = machine_spin > 0.3
	machine_lamp_mat.emission = Color(0.3, 1.0, 0.2) if on else Color(1.0, 0.25, 0.1)
	machine_drum.position.y = BELT_H + 1.95 + sin(now * 40.0) * 0.006 * machine_spin
	# 出貨：在跑的時候每隔一下掉一盒；箱子滿了就清掉重來
	if machine_spin > 0.6:
		machine_tray_t -= delta
		if machine_tray_t <= 0.0:
			machine_tray_t = 1.1
			_machine_tray()


func _machine_tray() -> void:
	var tray := Node3D.new()
	machine_crate.get_parent().add_child(tray)
	_mi(_box(Vector3(0.24, 0.06, 0.16)), _mat(Color(0.95, 0.95, 0.93), 0.4), tray, Vector3.ZERO)
	_mi(_box(Vector3(0.2, 0.05, 0.12)), _mat(Color(0.92, 0.55, 0.5), 0.6), tray, Vector3(0, 0.03, 0))
	var start := Vector3(MACHINE_HALF + 0.12, BELT_H + 0.88, MACHINE_HALF - 0.45)
	var n := machine_trays.size()
	var end := machine_crate.position + Vector3((n % 2) * 0.24 - 0.12, 0.06 + (n / 4) * 0.065, ((n / 2) % 2) * 0.18 - 0.09)
	tray.position = start
	var t := create_tween()
	t.tween_property(tray, "position", Vector3(start.x, BELT_H + 0.42, MACHINE_HALF + 0.12), 0.35).set_ease(Tween.EASE_IN)
	t.tween_property(tray, "position", end, 0.2).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	machine_trays.append(tray)
	if machine_trays.size() >= 12:
		for tr in machine_trays:
			var t2 := create_tween()
			t2.tween_interval(0.8)
			t2.tween_property(tr, "scale", Vector3.ONE * 0.01, 0.3)
			t2.tween_callback(tr.queue_free)
		machine_trays.clear()


# ───────────────────────── 自己蓋的傳輸帶
# 一格 1 公尺。地上是第 0 層，雞寮二、三、四樓是第 1、2、3 層。
# 每一格有一個「出去的方向」；直的從後面進來，左彎／右彎從側邊進來轉個彎；
# 升降機把雞往下送一層；投入口是起點。路線的最後一格對著加工機或通道才會動。

func set_building(on: bool) -> void:
	if on and not unlocked[2]:
		show_text("現在還用不到。先多抓雞、雇幫手。")
		return
	building = on and not ending
	if ghost:
		ghost.visible = building
	_update_sink_hints()
	if building and held == null:
		show_text("蓋傳輸帶：1–5 或滾輪換零件、R 轉方向、左鍵放、右鍵拆（收進倉庫）、B 離開")


# 建造模式時，在加工機和通道旁邊每個「可以接進去」的格子畫一個綠色箭頭
var sink_hints: Node3D


func _update_sink_hints() -> void:
	if sink_hints:
		sink_hints.queue_free()
		sink_hints = null
	if not building:
		return
	sink_hints = Node3D.new()
	add_child(sink_hints)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 1.0, 0.35, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.render_priority = 119   # 跟建造的半透明預覽一樣，要畫在後處理之後才看得到
	var pm := PrismMesh.new()
	pm.size = Vector3(0.6, 0.55, 0.03)
	for ctr in [MACHINE_POS, CHUTE_POS]:
		var c0 := Vector3i(floori(ctr.x), 0, floori(ctr.z))
		for dx in range(-3, 4):
			for dz in range(-3, 4):
				var c := c0 + Vector3i(dx, 0, dz)
				if _sink_of(c) != "" or pieces.has(c):
					continue
				for mi in 4:
					if _sink_of(c + DIRS[mi]) == "":
						continue
					var ar := MeshInstance3D.new()
					ar.mesh = pm
					ar.material_override = mat
					ar.position = _piece_pos(c) + Vector3(0, 0.15, 0)
					ar.rotation = Vector3(-PI * 0.5, -mi * PI * 0.5, 0)
					ar.rotation_order = EULER_ORDER_YXZ
					sink_hints.add_child(ar)


func cell_level(y: float) -> int:
	return clampi(roundi(y / TIER_H), 0, TIERS - 1)


func aim_cell() -> Variant:
	var lv := cell_level(player.position.y)
	var y := lv * TIER_H
	var o := cam.global_position
	var f := -cam.global_basis.z
	if f.y > -0.05:
		return null
	var t := (y - o.y) / f.y
	if t <= 0.0 or t > BUILD_REACH:
		return null
	var hit := o + f * t
	return Vector3i(floori(hit.x), lv, floori(hit.z))


func _piece_pos(c: Vector3i) -> Vector3:
	return Vector3(c.x + 0.5, c.y * TIER_H, c.z + 0.5)


func _cell_ok(c: Vector3i, kind: int) -> String:
	if pieces.has(c):
		return "這格已經有東西了"
	var p := _piece_pos(c)
	if c.y > 0 and not COOP.grow(-0.2).has_point(Vector2(p.x, p.z)):
		return "樓上只能蓋在雞寮裡"
	if kind == P_LIFT and c.y == 0:
		return "升降機要蓋在樓上，往下送"
	if _sink_of(c) != "":
		return "這格是加工機／通道的位置"
	var pp := player.global_position
	if not loading and absf(pp.y - p.y) < 1.2 and absf(pp.x - p.x) < 0.5 + PLAYER_R and absf(pp.z - p.z) < 0.5 + PLAYER_R:
		return "你站在這格上，往旁邊站一點"
	if kind == P_BIN and bin_count() >= MAX_BINS:
		return "投入口最多 %d 個（空了的區，拆下來搬過去）" % MAX_BINS
	return ""


const PLAYER_R := 0.4


func bin_count() -> int:
	var n := 0
	for c in pieces:
		if pieces[c]["kind"] == P_BIN:
			n += 1
	return n


# 零件的價錢：投入口每多一個貴三倍，其他固定
func piece_cost(kind: int) -> float:
	if kind == P_BIN:
		return BIN_BASE * pow(3.0, bin_count())
	return PIECE_COST[kind]


func place_piece(c: Vector3i, kind: int, dir: int, free := false) -> bool:
	if _cell_ok(c, kind) != "":
		return false
	var cost_v: float = piece_cost(kind)
	if not free:
		if stock[kind] > 0:
			stock[kind] -= 1          # 先用倉庫裡的
		elif money < cost_v:
			return false
		else:
			money -= cost_v
	var n := _make_piece(kind, dir)
	n.position = _piece_pos(c)
	add_child(n)
	# 傳輸帶有碰撞：可以跳過去、站上去
	_collider(Vector3(0.98, BELT_H, 0.98), Vector3(0, BELT_H * 0.5, 0), n)
	if not free:
		sfx_at("belt_place", n.position, -2.0, 0.1)
	pieces[c] = {"kind": kind, "dir": dir, "node": n}
	_relink()
	return true


func remove_piece(c: Vector3i) -> bool:
	if not pieces.has(c):
		return false
	var pc: Dictionary = pieces[c]
	stock[pc["kind"]] += 1          # 拆下來收進倉庫，之後可以再拿出來擺
	sfx_at("belt_remove", pc["node"].position, -2.0, 0.1)
	pc["node"].queue_free()
	pieces.erase(c)
	_relink()
	return true


# 這一格是不是加工機或通道的入口
func _sink_of(c: Vector3i) -> String:
	if c.y != 0:
		return ""
	var p := _piece_pos(c)
	if Vector2(p.x - MACHINE_POS.x, p.z - MACHINE_POS.z).length() < 1.6:
		return "machine"
	if Vector2(p.x - CHUTE_POS.x, p.z - CHUTE_POS.z).length() < 1.4:
		return "chute"
	return ""


# 雞從最後一格傳輸帶（here，往 m 的方向）進到加工機／通道時走的路：
# 加工機：滑過鐵板、鑽進那一面的入口；通道：順著斜槽滑進洞裡。
func _sink_entry(sink: String, here: Vector3, m: int) -> Array:
	var ctr := MACHINE_POS if sink == "machine" else CHUTE_POS
	var d := Vector3(DIRS[m]) if m >= 0 else (ctr - here).normalized()
	d.y = 0
	if absf(d.x) > absf(d.z):
		d = Vector3(signf(d.x), 0, 0)
	else:
		d = Vector3(0, 0, signf(d.z))
	var side := Vector3(-d.z, 0, d.x)
	var lat := clampf((here - ctr).dot(side), -0.6, 0.6)
	if sink == "machine":
		var mouth := ctr - d * (MACHINE_HALF + 0.05) + side * lat
		return [mouth + Vector3(0, BELT_H + 0.12, 0), ctr - d * (MACHINE_HALF - 0.5) + side * lat + Vector3(0, BELT_H + 0.12, 0)]
	var lip := ctr - d * 0.55 + side * clampf(lat, -0.3, 0.3)
	return [lip + Vector3(0, 0.2, 0), ctr + Vector3(0, -0.6, 0)]


# 雞以「移動方向 m」走進這一格時，這一格收不收
func _accepts(pc: Dictionary, m: int, from_above: bool) -> bool:
	if from_above:
		return true   # 升降機送下來的，下面那一格不管是什麼都接
	match pc["kind"]:
		P_STRAIGHT:
			return m != (pc["dir"] + 2) % 4   # 從後面或兩側（併線）都可以
		P_BIN:
			return m == pc["dir"]
		P_LEFT:
			return m == (pc["dir"] + 1) % 4
		P_RIGHT:
			return m == (pc["dir"] + 3) % 4
		P_LIFT:
			return true
	return false


# 從某一格開始，一格一格往下走，直到加工機／通道，或斷掉
func _trace(start: Vector3i) -> Array:
	var path: Array = [_piece_pos(start) + Vector3(0, BELT_H + (0.25 if pieces[start]["kind"] == P_BIN else 0.1), 0)]
	var cur: Vector3i = start
	var seen := {start: true}
	for step in 600:
		var here: Dictionary = pieces[cur]
		var nxt: Vector3i
		var m := -1
		if here["kind"] == P_LIFT:
			nxt = cur + Vector3i(0, -1, 0)
		else:
			m = here["dir"]
			nxt = cur + DIRS[m]
		var sink := _sink_of(nxt)
		if sink != "":
			path.append_array(_sink_entry(sink, _piece_pos(cur), m))
			return [path, sink, cur]
		if not pieces.has(nxt) or seen.has(nxt) or not _accepts(pieces[nxt], m, m < 0):
			return [path, "", cur]
		seen[nxt] = true
		path.append(_piece_pos(nxt) + Vector3(0, BELT_H + 0.1, 0))
		cur = nxt
	return [path, "", cur]


# 重新算每一格接到哪裡；箭頭綠色＝接上了，紅色＝這條線斷了（最後一格會一閃一閃）
func _relink() -> void:
	for b in bins:
		if is_instance_valid(b["label"]):
			b["label"].queue_free()
	bins.clear()
	var broken_ends := {}
	for c in pieces:
		var pc: Dictionary = pieces[c]
		var tr := _trace(c)
		pc["path"] = tr[0]
		pc["dest"] = tr[1]
		if tr[1] == "":
			broken_ends[tr[2]] = true
		for a in pc["node"].get_meta("arrows", []):
			a.material_override = m_arrow_ok if tr[1] != "" else m_arrow_bad
	for c in pieces:
		pieces[c]["node"].set_meta("broken_end", broken_ends.has(c))
	for c in pieces:
		var pc: Dictionary = pieces[c]
		if pc["kind"] != P_BIN:
			continue
		var b := {"cell": c, "path": pc["path"], "dest": pc["dest"], "zone": _zone_of(c), "acc": 0, "cd": 0.0}
		# 投入口上面的牌子：有沒有接上
		var lbl := Label3D.new()
		lbl.font_size = 44
		lbl.pixel_size = 0.004
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.position = Vector3(0, 1.45, 0)
		lbl.outline_size = 8
		lbl.render_priority = 120
		lbl.outline_render_priority = 119
		pc["node"].add_child(lbl)
		b["label"] = lbl
		bins.append(b)
		_bin_label(b)


# 投入口的牌子：收哪一層、送去哪裡、每秒幾隻
func _bin_label(b: Dictionary) -> void:
	var lbl: Label3D = b["label"]
	if not is_instance_valid(lbl):
		return
	var k: int = b["zone"]
	var txt := ""
	var col := Color(0.75, 1.0, 0.7)
	if b["dest"] == "":
		txt = "投入口\n沒接上：箭頭紅色那段斷了"
		col = Color(1.0, 0.5, 0.4)
	elif k <= 0:
		txt = "投入口 → %s\n這裡沒有雞可以收\n（要放在圍欄或雞寮裡）" % ("通道" if b["dest"] == "chute" else "加工機")
		col = Color(1.0, 0.75, 0.4)
	else:
		var r := per_bin_rate()
		var st := "這一層還沒打開" if not unlocked[k] else "這一層空了" if pool[k] <= 0 else ("每秒收 %s 隻" % _num(r) if r > 0.0 else "產線還沒升級（Tab → 機械）")
		txt = "投入口 → %s\n收：%s\n%s" % ["通道" if b["dest"] == "chute" else "加工機", ZONE_NAMES[k], st]
		if pool[k] <= 0 or r <= 0.0 or not unlocked[k]:
			col = Color(1.0, 0.75, 0.4)
	if lbl.text != txt:
		lbl.text = txt
	lbl.modulate = col


# 看得到雞被投入口吸進去：附近的雞一隻一隻跳進口子
func _bin_intake_fx(b: Dictionary) -> void:
	var top := _piece_pos(b["cell"]) + Vector3(0, 0.8, 0)
	var a := rng.randf() * TAU
	var from := top + Vector3(cos(a), 0, sin(a)) * rng.randf_range(1.6, 2.6)
	from.y = _piece_pos(b["cell"]).y
	var c := _make_chicken()
	c.scale = Vector3.ONE * 0.75
	c.play("run")
	add_child(c)
	c.position = from
	c.look_at_from_position(from, Vector3(top.x, from.y, top.z), Vector3.UP)
	c.rotate_object_local(Vector3.UP, PI)
	var t := create_tween()
	t.tween_property(c, "position", from.lerp(top, 0.55) + Vector3(0, 0.2, 0), 0.35)
	t.tween_property(c, "position", top + Vector3(0, 0.5, 0), 0.15).set_ease(Tween.EASE_OUT)
	t.tween_property(c, "position", top - Vector3(0, 0.3, 0), 0.15).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(c, "scale", Vector3.ONE * 0.1, 0.15)
	t.tween_callback(c.queue_free)


func _zone_of(c: Vector3i) -> int:
	var p := _piece_pos(c)
	var v := Vector2(p.x, p.z)
	if c.y > 0:
		return c.y + 2 if COOP.has_point(v) else -1
	if YARD.has_point(v):
		return 0
	if zone_rect(1).grow(0.6).has_point(v):
		return 1
	if COOP.has_point(v):
		return 2
	return -1


func _send_on_belt(b: Dictionary, delay: float) -> void:
	var path: Array = b["path"]
	if path.size() < 2:
		return
	var c := _make_chicken(true, roll_mut())
	c.play("shiver")
	c.scale = Vector3.ONE * 0.7
	add_child(c)
	c.position = path[0]
	c.visible = delay <= 0.0
	var L := 0.0
	for i in path.size() - 1:
		L += (path[i] as Vector3).distance_to(path[i + 1])
	belt_flow.append({"node": c, "path": path, "t": -delay * BELT_SPEED, "len": L})


func _update_belt_flow(delta: float) -> void:
	var sp := 0.0 if stare_t > 0.0 else BELT_SPEED
	for i in range(belt_flow.size() - 1, -1, -1):
		var f: Dictionary = belt_flow[i]
		f["t"] += sp * delta
		var c: Node3D = f["node"]
		if f["t"] >= f["len"]:
			c.queue_free()
			belt_flow.remove_at(i)
			continue
		if f["t"] < 0.0:
			continue
		c.visible = true
		var d: float = f["t"]
		var path: Array = f["path"]
		var j := 0
		var seg: float = (path[0] as Vector3).distance_to(path[1])
		while j < path.size() - 2 and d > seg:
			d -= seg
			j += 1
			seg = (path[j] as Vector3).distance_to(path[j + 1])
		var a: Vector3 = path[j]
		var bb: Vector3 = path[j + 1]
		c.position = a.lerp(bb, clampf(d / maxf(seg, 0.001), 0.0, 1.0))
		var dir := bb - a
		dir.y = 0.0
		if dir.length() > 0.01:
			c.look_at(c.position + dir, Vector3.UP)


var m_belt: StandardMaterial3D
var m_arrow: StandardMaterial3D
var m_arrow_ok: StandardMaterial3D
var m_arrow_bad: StandardMaterial3D


func _make_piece(kind: int, dir: int, mat_override: Material = null) -> Node3D:
	if m_belt == null:
		m_belt = _mat(Color(0.09, 0.09, 0.08), 0.75)
		m_arrow = _mat(Color(0.95, 0.75, 0.25), 0.6)
		m_arrow.emission_enabled = true
		m_arrow.emission = Color(0.95, 0.7, 0.2)
		m_arrow.emission_energy_multiplier = 0.3
		m_arrow_ok = _mat(Color(0.5, 0.95, 0.35), 0.6)
		m_arrow_ok.emission_enabled = true
		m_arrow_ok.emission = Color(0.4, 0.9, 0.3)
		m_arrow_ok.emission_energy_multiplier = 0.5
		m_arrow_bad = _mat(Color(1.0, 0.3, 0.2), 0.6)
		m_arrow_bad.emission_enabled = true
		m_arrow_bad.emission = Color(1.0, 0.25, 0.15)
		m_arrow_bad.emission_energy_multiplier = 0.8
	var root := Node3D.new()
	var n := Node3D.new()
	n.rotation.y = -dir * PI * 0.5
	root.add_child(n)
	var mb: Material = mat_override if mat_override else m_belt
	var mf: Material = mat_override if mat_override else m_metal
	var mw: Material = mat_override if mat_override else m_wood
	var ma: Material = mat_override if mat_override else m_arrow
	var h := BELT_H
	match kind:
		P_STRAIGHT, P_LEFT, P_RIGHT:
			if kind == P_STRAIGHT:
				_mi(_box(Vector3(0.7, 0.08, 1.0)), mb, n, Vector3(0, h, 0))
				for side in [-1.0, 1.0]:
					_mi(_box(Vector3(0.05, 0.12, 1.0)), mf, n, Vector3(side * 0.38, h + 0.04, 0))
			else:
				# 從側邊進來：進來的那半格加上出去的那半格
				# 出口朝 -z（北）。左彎：雞從西邊進來往東走，再左轉往北；右彎相反
				var s := -1.0 if kind == P_LEFT else 1.0      # 入口在哪一側（-1 西、+1 東）
				_mi(_box(Vector3(0.7, 0.08, 0.6)), mb, n, Vector3(0, h, -0.2))
				_mi(_box(Vector3(0.5, 0.08, 0.7)), mb, n, Vector3(s * 0.25, h, 0.05), Vector3(0, PI * 0.5, 0))
				_mi(_box(Vector3(0.7, 0.08, 0.45)), mb, n, Vector3(s * 0.15, h, 0.1))
				_mi(_box(Vector3(0.05, 0.12, 1.0)), mf, n, Vector3(-s * 0.38, h + 0.04, 0))
				_mi(_box(Vector3(0.75, 0.12, 0.05)), mf, n, Vector3(0, h + 0.04, 0.38))
				# 入口那一側的小箭頭
				var ia := PrismMesh.new()
				ia.size = Vector3(0.22, 0.2, 0.03)
				_mi(ia, ma, n, Vector3(s * 0.32, h + 0.05, 0.05), Vector3(-PI * 0.5, -s * PI * 0.5, 0))
			for side in [-1.0, 1.0]:
				_mi(_box(Vector3(0.05, h, 0.05)), mf, n, Vector3(side * 0.33, h * 0.5, 0))
			# 方向箭頭
			var ar := PrismMesh.new()
			ar.size = Vector3(0.32, 0.3, 0.03)
			_mi(ar, ma, n, Vector3(0, h + 0.05, -0.2 if kind != P_STRAIGHT else -0.1), Vector3(-PI * 0.5, 0, 0))
		P_LIFT:
			for cx in [-0.35, 0.35]:
				for cz in [-0.35, 0.35]:
					_mi(_box(Vector3(0.06, TIER_H + h, 0.06)), mf, n, Vector3(cx, h - (TIER_H) * 0.5, cz))
			for k in 6:
				_mi(_box(Vector3(0.75, 0.04, 0.75)), mb, n, Vector3(0, h - k * TIER_H / 6.0, 0))
			var ar := PrismMesh.new()
			ar.size = Vector3(0.35, 0.35, 0.03)
			_mi(ar, ma, n, Vector3(0, h + 0.35, 0), Vector3(0, 0, PI))
		P_BIN:
			_mi(_box(Vector3(0.85, 0.7, 0.85)), mw, n, Vector3(0, 0.35, 0))
			_mi(_box(Vector3(0.9, 0.08, 0.9)), mat_override if mat_override else m_teal, n, Vector3(0, 0.72, 0))
			_mi(_box(Vector3(0.6, 0.08, 0.5)), mb, n, Vector3(0, h, -0.5))
			var ar := PrismMesh.new()
			ar.size = Vector3(0.3, 0.28, 0.03)
			_mi(ar, ma, n, Vector3(0, 0.78, -0.15), Vector3(-PI * 0.5, 0, 0))
	var arrows := []
	for ch in n.get_children():
		if ch is MeshInstance3D and ch.material_override == ma:
			arrows.append(ch)
	root.set_meta("arrows", arrows)
	return root


# 截圖和測試用：圍欄、雞寮一樓、二樓各一個投入口，全部接到加工機
func debug_build_demo() -> void:
	place_piece(Vector3i(5, 0, -18), P_BIN, 2, true)
	for z in range(-17, -8):
		place_piece(Vector3i(5, 0, z), P_STRAIGHT, 2, true)
	place_piece(Vector3i(5, 0, -8), P_LEFT, 1, true)
	place_piece(Vector3i(6, 0, -8), P_STRAIGHT, 1, true)
	place_piece(Vector3i(7, 0, -8), P_STRAIGHT, 1, true)
	place_piece(Vector3i(7, 1, -25), P_BIN, 1, true)
	place_piece(Vector3i(8, 1, -25), P_LIFT, 2, true)
	for z in range(-25, -8):
		place_piece(Vector3i(8, 0, z), P_STRAIGHT, 2, true)
	place_piece(Vector3i(9, 0, -24), P_BIN, 3, true)


func can_place(kind: int) -> bool:
	return stock[kind] > 0 or money >= piece_cost(kind)


func _build_ghost() -> void:
	if ghost_mat == null:
		ghost_mat = StandardMaterial3D.new()
		ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ghost_mat.albedo_color = Color(0.4, 1.0, 0.5, 0.45)
		ghost_mat.render_priority = 120   # 畫在後處理之後，不然半透明的東西會被蓋掉
	if ghost:
		ghost.queue_free()
	ghost = _make_piece(build_kind, 0, ghost_mat)
	add_child(ghost)
	ghost.visible = building


func _update_ghost() -> void:
	if not building or ghost == null:
		return
	var c = aim_cell()
	if c == null:
		ghost.visible = false
		return
	ghost.visible = true
	ghost.position = _piece_pos(c)
	ghost.get_child(0).rotation.y = -build_dir * PI * 0.5
	var ok: bool = _cell_ok(c, build_kind) == "" and can_place(build_kind)
	ghost_mat.albedo_color = Color(0.4, 1.0, 0.5, 0.45) if ok else Color(1.0, 0.35, 0.3, 0.45)


func _build_prompt() -> String:
	var dir_name: String = ["北", "東", "南", "西"][build_dir]
	var price_s: String = ("倉庫裡有 %d 個" % stock[build_kind]) if stock[build_kind] > 0 else "$" + fmt(piece_cost(build_kind))
	var s := "蓋：%s（%s）　朝%s　" % [PIECE_NAMES[build_kind], price_s, dir_name]
	var c = aim_cell()
	if c != null:
		var why := _cell_ok(c, build_kind)
		if why != "" and not pieces.has(c):
			s += why
		elif pieces.has(c):
			s += "[右鍵] 拆掉（收進倉庫）"
		elif not can_place(build_kind):
			s += "錢不夠"
		else:
			s += "[左鍵] 放"
	return s + "\n1–5 換零件　R 轉向　右鍵 拆　B 離開"


# 通道擺正對齊格子：中間的洞加上四個方向的石頭斜槽（各一格寬），
# 傳輸帶從任何一個方向接過來，雞順著斜槽滑進洞裡。
func _build_chute() -> void:
	var c := Node3D.new()
	c.position = CHUTE_POS
	add_child(c)
	for side in [-1.0, 1.0]:
		_mi(_box(Vector3(1.2, 0.25, 0.12)), m_stone, c, Vector3(0, 0.1, side * 0.56))
		_mi(_box(Vector3(0.12, 0.25, 1.2)), m_stone, c, Vector3(side * 0.56, 0.1, 0))
	_mi(_box(Vector3(1.0, 0.02, 1.0)), _black(), c, Vector3(0, 0.02, 0))
	for k in 4:
		var arm := Node3D.new()
		arm.rotation.y = k * PI * 0.5
		c.add_child(arm)
		# 斜槽：從格子邊緣（傳輸帶高度）斜斜往下到洞口
		var slope := atan2(BELT_H - 0.15, 0.95)
		var plate := _mi(_box(Vector3(0.9, 0.06, 1.05)), m_stone, arm, Vector3(0, (BELT_H + 0.15) * 0.5, 1.0))
		plate.rotation.x = slope
		_collider(Vector3(1.0, BELT_H, 0.9), Vector3(0, BELT_H * 0.5 - 0.1, 1.05), arm)
	# 半開的鐵柵
	var grate := Node3D.new()
	grate.position = Vector3(-0.5, 0.22, 0)
	grate.rotation.z = 1.1
	c.add_child(grate)
	for k in 5:
		_mi(_box(Vector3(0.95, 0.03, 0.03)), m_rust, grate, Vector3(0.47, 0, -0.4 + k * 0.2))
	_mi(_box(Vector3(0.03, 0.03, 0.95)), m_rust, grate, Vector3(0.93, 0, 0))
	# 往地下去的管子
	_mi(_cyl(0.22, 0.22, 0.9, 12), m_rust, c, Vector3(0.9, 0.12, 0.9), Vector3(0, 0, 1.2))
	var sign := Label3D.new()
	sign.text = "通道"
	sign.font_size = 64
	sign.pixel_size = 0.004
	sign.modulate = Color(0.7, 0.3, 0.25)
	sign.position = Vector3(0, 0.9, -0.9)
	sign.rotation.y = PI
	c.add_child(sign)
	_mi(_cyl(0.03, 0.035, 1.0, 6), m_wood, c, Vector3(0, 0.45, -0.95))
	_mi(_box(Vector3(0.5, 0.22, 0.03)), m_wood, c, Vector3(0, 0.9, -0.93))
	chute_glow = OmniLight3D.new()
	chute_glow.light_color = Color(1.0, 0.15, 0.06)
	chute_glow.light_energy = 0.6
	chute_glow.omni_range = 2.2
	chute_glow.position = Vector3(0, 0.15, 0)
	chute_glow.light_volumetric_fog_energy = 2.0
	c.add_child(chute_glow)
	# 掉在洞邊的羽毛
	for k in 14:
		var a := rng.randf() * TAU
		_mi(_box(Vector3(0.05, 0.005, 0.1)), m_feather, c, Vector3(cos(a), 0.03, sin(a)) * rng.randf_range(0.8, 1.5), Vector3(0, rng.randf() * TAU, 0))


# 地窖的天花板上多一根管子，從通道一路通到母體的嘴上面
func _build_feeding_pipe() -> void:
	# 從天花板斜斜伸下來，開口對著肚子上的嘴（避開外婆的臉）
	_mi(_cyl(0.2, 0.2, 1.4, 12), m_rust, cellar_pit, Vector3(-1.15, -1.75, 7.2), Vector3(0, 0, -0.55))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.18
	ring.outer_radius = 0.26
	_mi(ring, m_rust, cellar_pit, Vector3(-0.8, -2.35, 7.2), Vector3(0, 0, -0.55))
	for k in 30:
		_mi(_box(Vector3(0.05, 0.005, 0.1)), m_feather, cellar_pit,
			Vector3(rng.randf_range(-1.2, 1.2), -4.09, rng.randf_range(6.2, 7.4)), Vector3(0, rng.randf() * TAU, 0))
	for k in 12:
		_mi(_cyl(0.012, 0.012, rng.randf_range(0.08, 0.18), 5), _mat(Color(0.8, 0.76, 0.66), 0.6), cellar_pit,
			Vector3(rng.randf_range(-1.0, 1.0), -4.07, rng.randf_range(6.4, 7.4)), Vector3(PI * 0.5, rng.randf() * TAU, 0))


# 幫手：戴草帽、綁紅色頭巾遮住半張臉的農場工人，紅格子襯衫配丹寧吊帶褲
var _wm := {}


func _worker_mats() -> Dictionary:
	if _wm.is_empty():
		_wm["plaid"] = _pmat("plaid", Color.WHITE, 3.5)
		_wm["denim"] = _pmat("denim", Color.WHITE, 3.0)
		_wm["straw"] = _pmat("straw", Color.WHITE, 4.0)
		_wm["skin"] = _mat(Color(0.86, 0.64, 0.5), 0.6)
		_wm["boot"] = _mat(Color(0.3, 0.19, 0.11), 0.7)
		_wm["glove"] = _mat(Color(0.78, 0.6, 0.35), 0.8)
		_wm["band"] = _mat(Color(0.7, 0.12, 0.1), 0.8)
		_wm["dark"] = _mat(Color(0.12, 0.08, 0.06), 0.6)
		_wm["brass"] = _mat(Color(0.8, 0.65, 0.3), 0.4)
		_wm["brass"].metallic = 0.7
	return _wm


const W_HIP := 0.4   # 幫手的腰（矮矮胖胖，大概到玩家胸口）


func _make_helper(p: Vector3) -> Node3D:
	var m := _worker_mats()
	if not m.has("eye"):
		m["eye"] = _mat(Color(0.05, 0.04, 0.04), 0.2)
		m["shine"] = _mat(Color(1, 1, 1), 0.2)
		m["blush"] = _mat(Color(0.95, 0.52, 0.5), 0.8)
	var h := Node3D.new()
	h.position = p
	h.scale = Vector3.ONE * 0.92
	add_child(h)
	var body := Node3D.new()
	body.name = "Body"
	body.position.y = W_HIP
	h.add_child(body)
	# 短短的腿、圓圓的靴子
	var legs := []
	for side in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.12, W_HIP, 0)
		h.add_child(leg)
		_mi(_cyl(0.085, 0.08, 0.3, 10), m["denim"], leg, Vector3(0, -0.16, 0))
		_mi(_cyl(0.095, 0.09, 0.05, 10), m["denim"], leg, Vector3(0, -0.3, 0))      # 褲管反摺
		_mi(_sphere(0.1, 12), m["boot"], leg, Vector3(0, -0.35, -0.04), Vector3.ZERO, Vector3(0.95, 0.6, 1.35))
		legs.append(leg)
	# 圓滾滾的身體：吊帶褲包住下半身，上面是格子襯衫
	_mi(_sphere(0.25, 16), m["plaid"], body, Vector3(0, 0.3, 0), Vector3.ZERO, Vector3(1.0, 0.95, 0.88))
	_mi(_sphere(0.26, 16), m["denim"], body, Vector3(0, 0.1, 0), Vector3.ZERO, Vector3(1.0, 0.8, 0.9))
	_mi(_box(Vector3(0.26, 0.2, 0.06)), m["denim"], body, Vector3(0, 0.3, -0.2), Vector3(-0.12, 0, 0))   # 胸前那片
	_mi(_box(Vector3(0.1, 0.06, 0.03)), m["denim"], body, Vector3(0, 0.3, -0.235), Vector3(-0.12, 0, 0))  # 口袋
	for side in [-1.0, 1.0]:
		_mi(_box(Vector3(0.05, 0.22, 0.03)), m["denim"], body, Vector3(side * 0.1, 0.44, -0.19), Vector3(-0.35, 0, 0))
		_mi(_sphere(0.026, 8), m["brass"], body, Vector3(side * 0.1, 0.38, -0.235))
	# 短手臂、大手套
	var arms := []
	for side in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.25, 0.4, 0)
		body.add_child(arm)
		_mi(_sphere(0.085, 10), m["plaid"], arm, Vector3.ZERO)
		_mi(_cyl(0.07, 0.065, 0.14, 10), m["plaid"], arm, Vector3(0, -0.08, 0))
		_mi(_cyl(0.05, 0.05, 0.1, 10), m["skin"], arm, Vector3(0, -0.19, 0))
		_mi(_sphere(0.075, 10), m["glove"], arm, Vector3(0, -0.27, 0))
		arms.append(arm)
	# 大大的圓頭：黑豆眼睛、紅臉頰、紅領巾、草帽
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 0.74, 0)
	body.add_child(head)
	_mi(_sphere(0.23, 18), m["skin"], head, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 0.95, 0.95))
	_mi(_sphere(0.04, 10), m["skin"], head, Vector3(0, -0.03, -0.22))                     # 鼻子
	for side in [-1.0, 1.0]:
		_mi(_sphere(0.035, 10), m["eye"], head, Vector3(side * 0.085, 0.03, -0.198), Vector3.ZERO, Vector3(0.85, 1.25, 0.6))
		_mi(_sphere(0.011, 6), m["shine"], head, Vector3(side * 0.085 + 0.012, 0.055, -0.217))
		_mi(_sphere(0.04, 10), m["blush"], head, Vector3(side * 0.14, -0.05, -0.16), Vector3.ZERO, Vector3(1.0, 0.6, 0.4))
		_mi(_sphere(0.045, 8), m["skin"], head, Vector3(side * 0.225, 0.0, 0))              # 耳朵
	var bands := []
	bands.append(_mi(_cyl(0.13, 0.17, 0.08, 14), m["band"], body, Vector3(0, 0.54, 0)))                  # 紅領巾
	bands.append(_mi(_box(Vector3(0.12, 0.1, 0.03)), m["band"], body, Vector3(0, 0.5, -0.16), Vector3(0.35, 0, PI * 0.25)))
	var hat := Node3D.new()
	hat.position = Vector3(0, 0.15, 0)
	hat.rotation.x = 0.12
	head.add_child(hat)
	_mi(_cyl(0.38, 0.38, 0.03, 22), m["straw"], hat, Vector3(0, 0, 0))
	_mi(_cyl(0.16, 0.2, 0.15, 18), m["straw"], hat, Vector3(0, 0.08, 0))
	bands.append(_mi(_cyl(0.202, 0.202, 0.04, 18), m["band"], hat, Vector3(0, 0.03, 0)))
	h.set_meta("bands", bands)
	h.rotation.y = rng.randf() * TAU
	h.set_meta("legs", legs)
	h.set_meta("arms", arms)
	return h


# ───────────────────────── 幫手自己走去抓、拔毛、送貨
# 路線用幾個固定的點連起來：院子出口 → 圍欄門 → 雞寮大門 → 樓梯。

const W_YARD := Vector3(3.0, 0, -10.5)
const W_TO_MACHINE := [Vector3(4.3, 0, -7.6), Vector3(6.2, 0, -7.6), Vector3(7.9, 0, -7.4)]
const W_TO_CHUTE := [Vector3(-1.0, 0, -3.9), Vector3(-1.0, 0, -1.9), Vector3(-5.2, 0, 1.9)]


func worker_speed() -> float:
	return 2.6 * (1.0 + 0.35 * worker_speed_lv) * helper_mult * bite_drag() * (2.0 if frenzy_t > 0.0 else 1.0)


# 從第 z 區裡面走回院子的路
func _outward(z: int) -> Array:
	var pts := []
	if z >= 3:
		for j in range(z - 2, 0, -1):
			var lx: float = LANE_X[j - 1]
			var y1 := j * TIER_H
			var y0 := (j - 1) * TIER_H
			pts += [Vector3(lx + 0.9, y1, -29.6), Vector3(lx, y1, -29.1), Vector3(lx, y0, -22.0), Vector3(lx + 0.9, y0, -22.0)]
			if j > 1:
				pts.append(Vector3(lx + 0.9, y0, -29.6))
	if z >= 2:
		pts += [Vector3(6.5, 0, -22.8), Vector3(6.5, 0, -20.0)]
	if z >= 1:
		pts += [Vector3(3.0, 0, -17.8), Vector3(3.0, 0, -15.2), Vector3(3.0, 0, -12.2)]
	pts.append(W_YARD)
	return pts


func _to_yard(where: String) -> Array:
	match where:
		"machine":
			var a := W_TO_MACHINE.duplicate()
			a.reverse()
			return a.slice(1) + [W_YARD]
		"chute":
			var a := W_TO_CHUTE.duplicate()
			a.reverse()
			return a.slice(1) + [W_YARD]
		"yard":
			return []
	return _outward(int(where))


func _add_worker(p: Vector3) -> void:
	var n := _make_helper(p)
	helper_nodes.append(n)
	var w := {"node": n, "body": n.get_node("Body"), "legs": n.get_meta("legs"), "arms": n.get_meta("arms"),
		"state": "pick", "path": [], "target": null, "zone": 0, "carry": null, "timer": 0.0,
		"where": "yard" if YARD.has_point(Vector2(p.x, p.z)) else "machine", "dest": "", "cell": Vector3i.ZERO, "walk": 0.0,
		"feed": false}
	workers.append(w)


# ───────────────────────── 幫手分工：幾個去加工機（紅領巾）、幾個去通道投餵（紫領巾）
var _band_feed: StandardMaterial3D


func feeders() -> int:
	var n := 0
	for w in workers:
		if w["feed"]:
			n += 1
	return n


func _set_feed(w: Dictionary, on: bool) -> void:
	w["feed"] = on
	if _band_feed == null:
		_band_feed = _mat(Color(0.36, 0.16, 0.55), 0.8)
	var m := _worker_mats()
	for mi in w["node"].get_meta("bands", []):
		(mi as MeshInstance3D).material_override = _band_feed if on else m["band"]


func set_feeders(n: int) -> void:
	n = clampi(n, 0, workers.size())
	# 加人：從還在送加工機的幫手裡挑；減人：從最後指派的開始換回來
	for w in workers:
		if feeders() >= n:
			break
		if not w["feed"]:
			_set_feed(w, true)
	for i in range(workers.size() - 1, -1, -1):
		if feeders() <= n:
			break
		if workers[i]["feed"]:
			_set_feed(workers[i], false)


func change_feeders(dv: int) -> void:
	var before := feeders()
	set_feeders(before + dv)
	sfx("ui_click" if feeders() != before else "ui_denied", -6.0, 0.05)
	_refresh_ledger()


func _pick_target(w: Dictionary) -> bool:
	# 先找自己所在的區，再從離加工機近的區開始（院子 → 圍欄 → 雞寮一樓 → 樓上）
	var order := []
	if w["where"] not in ["yard", "machine", "chute"]:
		order.append(int(w["where"]))
	for k in ZONE_POOL.size():
		if unlocked[k] and k not in order:
			order.append(k)
	for k in order:
		var best: Chicken = null
		var bd := 1e9
		for ch in chickens:
			if ch.zone != k or ch.claimed or ch.special != "":
				continue
			var d: float = ch.node.position.distance_squared_to(w["node"].position)
			if d < bd:
				bd = d
				best = ch
		if best != null:
			best.claimed = true
			w["target"] = best
			w["zone"] = k
			var path := []
			if w["where"] != str(k) and not (k == 0 and w["where"] == "yard"):
				path = _to_yard(w["where"])
				if k > 0:
					var inward := _outward(k)
					inward.reverse()
					path += inward.slice(1)
			w["path"] = path
			w["state"] = "walk"
			return true
	return false


func _plan_delivery(w: Dictionary) -> void:
	var k: int = w["zone"]
	# 同一區有接上的傳輸帶，就放上去
	var best = null
	var bd := 1e9
	for c in pieces:
		var pc: Dictionary = pieces[c]
		if pc["dest"] == "" or _zone_of(c) != k or (pc["dest"] == "chute") != bool(w["feed"]):
			continue
		var d: float = _piece_pos(c).distance_squared_to(w["node"].position)
		if d < bd:
			bd = d
			best = c
	if best != null:
		w["dest"] = "belt"
		w["cell"] = best
		var bp := _piece_pos(best)
		var to: Vector3 = w["node"].position - bp
		to.y = 0
		w["path"] = [bp + to.normalized() * 0.7]
		return
	w["dest"] = "chute" if w["feed"] else "machine"
	var path := _outward(k) if k > 0 else []
	path += W_TO_CHUTE if w["feed"] else W_TO_MACHINE
	w["path"] = path


func _step_toward(w: Dictionary, goal: Vector3, delta: float) -> bool:
	var n: Node3D = w["node"]
	# 走到傳輸帶上就踩上去（不會被自己蓋的線擋住）：高度另外記，不影響路線
	var lift: float = w.get("lift", 0.0)
	n.position.y -= lift
	var to: Vector3 = goal - n.position
	var flat := Vector2(to.x, to.z)
	var stepv := worker_speed() * delta
	var done := false
	if to.length() <= stepv:
		n.position = goal
		done = true
	else:
		n.position += to.normalized() * stepv
		if flat.length() > 0.01:
			n.rotation.y = lerp_angle(n.rotation.y, atan2(-to.x, -to.z), delta * 10.0)
		w["walk"] += delta * worker_speed() * 3.2
	lift = move_toward(lift, BELT_H if _piece_under(n.position) else 0.0, delta * 4.0)
	w["lift"] = lift
	n.position.y += lift
	return done


func _piece_under(p: Vector3) -> bool:
	return pieces.has(Vector3i(floori(p.x), cell_level(p.y + 0.3), floori(p.z)))


func _update_workers(delta: float) -> void:
	for w in workers:
		var n: Node3D = w["node"]
		var body: Node3D = w["body"]
		var legs: Array = w["legs"]
		var arms: Array = w["arms"]
		var walking := false
		if stare_t > 0.0:
			# 一起停下來，盯著通道
			var to: Vector3 = CHUTE_POS - n.position
			n.rotation.y = lerp_angle(n.rotation.y, atan2(-to.x, -to.z), delta * 3.0)
			body.rotation.x = 0.0
			for l in legs:
				l.rotation.x = 0.0
			continue
		match w["state"]:
			"pick":
				body.rotation.x = move_toward(body.rotation.x, 0.0, delta * 3.0)
				if remaining > 0 and not _pick_target(w):
					w["state"] = "pick"
			"walk":
				var t: Chicken = w["target"]
				if t == null or not is_instance_valid(t.node) or t not in chickens:
					w["target"] = null
					w["state"] = "pick"
					continue
				walking = true
				if not w["path"].is_empty():
					if _step_toward(w, w["path"][0], delta):
						w["path"].pop_front()
				else:
					var goal: Vector3 = t.node.position
					goal.y = zone_y(t.zone)
					var to: Vector3 = goal - n.position
					to.y = 0
					if to.length() < 0.55:
						w["state"] = "grab"
						w["timer"] = 0.35 / helper_mult
					else:
						_step_toward(w, goal - to.normalized() * 0.5, delta)
			"grab":
				body.rotation.x = move_toward(body.rotation.x, 0.6, delta * 5.0)
				w["timer"] -= delta
				if w["timer"] <= 0.0:
					var t: Chicken = w["target"]
					if t == null or t not in chickens:
						w["state"] = "pick"
						continue
					var breed := t.node.breed
					_remove_real(t)
					pool[t.zone] -= 1
					w["target"] = null
					var c := _make_chicken(false, t.mut, breed)
					c.scale = Vector3.ONE * 0.75
					c.position = Vector3(0, 0.15, -0.3)
					c.rotation = Vector3(0.2, PI * 0.5, 0)
					c.play("held")
					body.add_child(c)
					w["carry"] = c
					w["state"] = "pluck"
					w["timer"] = 1.6 / (1.0 + 0.35 * worker_speed_lv) / helper_mult
					w["burst"] = 0.0
					w["pluck_time"] = w["timer"]
					_counts_changed()
			"pluck":
				body.rotation.x = move_toward(body.rotation.x, 0.15, delta * 4.0)
				w["timer"] -= delta
				w["burst"] = w.get("burst", 0.0) - delta
				var now := Time.get_ticks_msec() / 1000.0
				arms[1].rotation.x = -1.0 + sin(now * 22.0) * 0.5
				arms[0].rotation.x = -1.1
				if w["burst"] <= 0.0:
					w["burst"] = 0.3
					_feather_burst(w["carry"].global_position, 6, w["carry"].main_color)
					w["carry"].set_pluck(clampf(1.0 - w["timer"] / maxf(w["pluck_time"], 0.01), 0.0, 0.95))
					w["carry"].once("pluck")
				if w["burst"] == 0.3 and rng.randf() < 0.5 and _ok_throttle("wpluck", 0.25):
					sfx_at("pluck_%d" % (rng.randi() % 4), w["node"].global_position + Vector3(0, 0.6, 0), -12.0, 0.15)
				if w["timer"] <= 0.0:
					w["carry"].set_plucked()
					w["carry"].play("dangle")
					_plan_delivery(w)
					w["state"] = "deliver"
			"deliver":
				walking = true
				body.rotation.x = move_toward(body.rotation.x, 0.0, delta * 3.0)
				if w["path"].is_empty() or _step_toward(w, w["path"][0], delta):
					if not w["path"].is_empty():
						w["path"].pop_front()
					if w["path"].is_empty():
						_worker_drop(w)
		# 走路的時候腿和手擺動；手上抱著雞時，手往前伸
		var sw: float = sin(w["walk"]) if walking else 0.0
		legs[0].rotation.x = lerpf(legs[0].rotation.x, sw * 0.55, delta * 12.0)
		legs[1].rotation.x = lerpf(legs[1].rotation.x, -sw * 0.55, delta * 12.0)
		if w["state"] == "deliver":
			arms[0].rotation.x = lerpf(arms[0].rotation.x, -1.1, delta * 8.0)
			arms[1].rotation.x = lerpf(arms[1].rotation.x, -1.1, delta * 8.0)
		elif w["state"] != "pluck":
			arms[0].rotation.x = lerpf(arms[0].rotation.x, -sw * 0.5, delta * 10.0)
			arms[1].rotation.x = lerpf(arms[1].rotation.x, sw * 0.5, delta * 10.0)
		body.position.y = W_HIP + absf(sw) * 0.03


func _worker_drop(w: Dictionary) -> void:
	var c: ChickenModel = w["carry"]
	w["carry"] = null
	var m: int = c.mut if c else 0
	worker_delivered += 1
	match w["dest"]:
		"belt":
			var cell: Vector3i = w["cell"]
			if pieces.has(cell) and pieces[cell]["dest"] != "":
				_pay(1, pieces[cell]["dest"] == "chute", _piece_pos(cell) + Vector3(0, 1.4, 0), m)
				_send_on_belt(pieces[cell], 0.0)
			else:
				_pay(1, w["feed"], w["node"].position + Vector3(0, 2.0, 0), m)
			w["where"] = str(w["zone"])
		"chute":
			_pay(1, true, CHUTE_POS + Vector3(0, 1.8, 0), m)
			w["where"] = "chute"
		_:
			_pay(1, false, MACHINE_POS + Vector3(0, 2.2, 0), m)
			w["where"] = "machine"
	if c:
		c.queue_free()
	w["state"] = "pick"


func vs_w() -> float:
	return get_viewport().get_visible_rect().size.x


# 直接疊在畫面上的字：亮色、深色描邊；提示和劇情再墊一塊深色底，雞和草地上都看得清楚
func _readable(l: Label, size: int, col: Color, backed := false) -> void:
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.03))
	if backed:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.1, 0.06, 0.03, 0.72)
		sb.set_corner_radius_all(10)
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		sb.content_margin_top = 5
		sb.content_margin_bottom = 7
		l.add_theme_stylebox_override("normal", sb)


func _build_chicken_hud() -> void:
	var font_bold := load("res://fonts/NotoSansTC_900Black.ttf")
	count_label = _label(54, Color(0.9, 0.86, 0.76))
	count_label.add_theme_font_override("font", font_bold)
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_label.size = Vector2(500, 70)
	count_caption = _label(16, Color(0.6, 0.56, 0.5))
	count_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_caption.size = Vector2(800, 24)
	count_caption.text = "隻雞"
	basket_label = _label(20, Color(0.82, 0.78, 0.68))
	basket_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	basket_label.size = Vector2(400, 30)
	help_label.text = "WASD 移動・Shift 跑・左鍵 抓（按住連續拔毛）・E 送出・B 蓋傳輸帶・Tab 升級"
	var cream := Color(1.0, 0.96, 0.86)
	_readable(prompt_label, 22, cream, true)
	_readable(note_label, 24, cream, true)
	_readable(help_label, 17, cream, true)
	_readable(count_caption, 18, cream)
	_readable(basket_label, 24, cream)
	_readable(rate_label, 19, cream)
	_readable(depth_label, 20, Color(1.0, 0.62, 0.52))
	# 完成度的進度條
	prog_bg = Panel.new()
	var pb := StyleBoxFlat.new()
	pb.bg_color = Color(0.18, 0.1, 0.05, 0.75)
	pb.set_corner_radius_all(8)
	pb.border_color = Color(0.25, 0.14, 0.06)
	pb.set_border_width_all(2)
	prog_bg.add_theme_stylebox_override("panel", pb)
	prog_bg.size = Vector2(360, 16)
	prog_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(prog_bg)
	prog_fill = Panel.new()
	var pf := StyleBoxFlat.new()
	pf.bg_color = Color(0.55, 0.85, 0.35)
	pf.set_corner_radius_all(6)
	prog_fill.add_theme_stylebox_override("panel", pf)
	prog_fill.position = Vector2(2, 2)
	prog_fill.size = Vector2(0, 12)
	prog_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prog_bg.add_child(prog_fill)
	# 左邊的進度獎勵：出售和投餵各一條
	reward_panel = PanelContainer.new()
	reward_panel.add_theme_stylebox_override("panel", _ui_box("card", 34, 14))
	reward_panel.custom_minimum_size = Vector2(330, 0)
	reward_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(reward_panel)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	reward_panel.add_child(rv)
	for k in 2:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		rv.add_child(row)
		var ic := TextureRect.new()
		ic.texture = _tex("ui/icon_" + ["coin", "chute"][k])
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.custom_minimum_size = Vector2(40, 40)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(ic)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 2)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		var t1 := _ui_label(16, UI_BROWN, true)
		col.add_child(t1)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 10)
		var bbg := StyleBoxFlat.new()
		bbg.bg_color = Color(0.55, 0.38, 0.22)
		bbg.set_corner_radius_all(5)
		var bfg := StyleBoxFlat.new()
		bfg.bg_color = [Color(0.95, 0.75, 0.2), Color(0.85, 0.35, 0.3)][k]
		bfg.set_corner_radius_all(5)
		bar.add_theme_stylebox_override("background", bbg)
		bar.add_theme_stylebox_override("fill", bfg)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(bar)
		var t2 := _ui_label(14, UI_BROWN_SOFT, true)
		col.add_child(t2)
		reward_rows.append([t1, bar, t2])
	banner = _label(64, Color(1.0, 0.86, 0.4))
	banner.add_theme_font_override("font", font_bold)
	banner.add_theme_constant_override("outline_size", 14)
	banner.add_theme_color_override("font_outline_color", Color(0.25, 0.14, 0.05))
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.size = Vector2(1200, 90)
	banner.modulate.a = 0.0
	banner_sub = _label(26, Color(1.0, 0.97, 0.88))
	banner_sub.add_theme_constant_override("outline_size", 8)
	banner_sub.add_theme_color_override("font_outline_color", Color(0.2, 0.12, 0.05))
	banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_sub.size = Vector2(1200, 40)
	banner_sub.modulate.a = 0.0


var banner: Label
var banner_sub: Label
var prog_bg: Panel
var prog_fill: Panel
var reward_panel: PanelContainer
var reward_rows := []


func progress_pct() -> float:
	return (1.0 - float(remaining) / TOTAL) * 100.0


func _update_rewards_hud() -> void:
	var pct := progress_pct()
	count_label.text = ("%.2f%%" % pct) if pct < 10.0 else ("%.1f%%" % pct)
	prog_fill.size.x = 356.0 * clampf(pct / 100.0, 0.0, 1.0)
	# 出售
	var r: Array = reward_rows[0]
	if sell_i < SELL_REWARDS.size():
		var goal: int = SELL_REWARDS[sell_i]
		var prev: int = SELL_REWARDS[sell_i - 1] if sell_i > 0 else 0
		r[0].text = "出售獎勵　%s / %s 隻" % [_commas(sold), _commas(goal)]
		r[1].value = 100.0 * float(sold - prev) / float(goal - prev)
		r[2].text = "賣滿就拿 +$%s" % fmt(sell_bonus(sell_i))
	else:
		r[0].text = "出售獎勵　全部拿到了"
		r[1].value = 100.0
		r[2].text = ""
	# 投餵
	r = reward_rows[1]
	if boon_i < BOONS.size():
		var goal2: int = BOONS[boon_i][0]
		var prev2: int = BOONS[boon_i - 1][0] if boon_i > 0 else 0
		r[0].text = "投餵獎勵　%s / %s 隻" % [_commas(fed), _commas(goal2)]
		r[1].value = 100.0 * float(fed - prev2) / float(goal2 - prev2)
		r[2].text = "丟滿立刻生效：" + boon_label(BOONS[boon_i])
	else:
		r[0].text = "投餵獎勵　全部拿到了"
		r[1].value = 100.0
		r[2].text = "通道很安靜。"


var banner_low := false     # 樓層規則的說明放低一點，免得蓋住要看的東西


func show_banner(title: String, sub := "", low := false) -> void:
	if loading:
		return
	banner_low = low
	banner.text = title
	banner_sub.text = sub
	for l in [banner, banner_sub]:
		l.modulate.a = 0.0
		l.scale = Vector2.ONE * 0.6
		var t := create_tween()
		t.tween_property(l, "modulate:a", 1.0, 0.25)
		t.parallel().tween_property(l, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_interval(4.5)
		t.tween_property(l, "modulate:a", 0.0, 0.8)


func _layout_hud() -> void:
	super._layout_hud()
	if banner:
		banner.position = Vector2(vs_w() * 0.5 - 600, get_viewport().get_visible_rect().size.y * 0.62 if banner_low else maxf(280.0, get_viewport().get_visible_rect().size.y * 0.26))
		banner.visible = not ledger.visible
		banner_sub.visible = not ledger.visible
		banner_sub.position = banner.position + Vector2(0, 86)
		banner.pivot_offset = banner.size * 0.5
		banner_sub.pivot_offset = banner_sub.size * 0.5
		if not ending:      # 大字出現時獎勵板先淡掉，不要疊在一起
			reward_panel.modulate.a = 1.0 - 0.92 * banner.modulate.a
	var vs := get_viewport().get_visible_rect().size
	end_label.position.y = 130.0      # 從上面開始寫，下面留給「回主選單」的按鈕
	count_label.position = Vector2(vs.x * 0.5 - 250, 14)
	count_caption.position = Vector2(vs.x * 0.5 - 400, 100)
	prog_bg.position = Vector2(vs.x * 0.5 - 180, 84)
	reward_panel.position = Vector2(24, 116)
	help_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	help_label.size = help_label.get_minimum_size()
	help_label.position = Vector2(vs.x - help_label.size.x - 24, vs.y - help_label.size.y - 12)
	help_label.visible = not building and not ledger.visible
	# 提示：底色剛好包住字，永遠置中
	prompt_label.size = prompt_label.get_minimum_size()
	prompt_label.position = Vector2((vs.x - prompt_label.size.x) * 0.5, vs.y * 0.5 + 60)
	if building:
		prompt_label.position.y = minf(prompt_label.position.y, build_bar.position.y + build_tip.position.y - prompt_label.size.y - 6)
	prompt_label.visible = prompt_label.text != "" and not ledger.visible
	for c in [count_label, count_caption, prog_bg, reward_panel]:
		c.visible = not ledger.visible
	basket_label.position = Vector2(vs.x * 0.5 - 200, minf(vs.y - 96, help_label.position.y - 38))
	basket_label.visible = not building and not ledger.visible
	if toolbar:
		var tw := toolbar.get_combined_minimum_size().x
		toolbar.size = Vector2(tw, 0)
		toolbar.position = Vector2(vs.x - tw - 24, minf(vs.y - 158, help_label.position.y - 112))
		toolbar.visible = tools_owned() > 1 and not ledger.visible and not building
		heat_bar.position = Vector2(vs.x * 0.5 - 80, vs.y * 0.5 + 40)
		heat_bar.size = Vector2(160, 10)
	# 字幕：在背簍和工具列上面；建造時下面有零件卡，挪到提示上面
	note_label.size = note_label.get_minimum_size()
	note_label.position = Vector2(24, (prompt_label.position.y - 8 if building else vs.y - 172) - note_label.size.y)
	note_label.visible = note_label.text != "" and not ledger.visible


# ───────────────────────── 雞

func _spawn_chicken(k: int, can_mutate := true) -> void:
	var ch := Chicken.new()
	ch.zone = k
	ch.mut = roll_mut() if can_mutate else 0
	ch.node = _make_chicken(false, ch.mut)
	add_child(ch.node)
	ch.node.position = _zone_point(k)
	ch.target = _zone_point(k)
	ch.speed = rng.randf_range(0.4, 0.8)
	ch.peck = rng.randf() * 3.0
	ch.node.rotation.y = rng.randf() * TAU
	chickens.append(ch)


func _update_chickens(delta: float) -> void:
	watch_t = maxf(0.0, watch_t - delta)
	_watch_wake(delta)
	_update_gaze(delta)
	for ch in chickens:
		var n := ch.node
		if _watch_step(ch, delta) or _gaze_step(ch, delta):
			continue
		if watch_t > 0.0:
			# 全部停下來，轉頭看著你
			var lp := player.global_position - n.global_position
			n.rotation.y = lerp_angle(n.rotation.y, atan2(-lp.x, -lp.z), delta * 8.0)
			n.play("stare", 0.3)
			ch.scared = false
			continue
		if ch.mut > 0:
			# 變異的雞不逃。你靠近，牠就停下來，慢慢轉過來盯著你
			ch.scared = false
			var see := player.global_position - n.global_position
			var sd := Vector2(see.x, see.z).length()
			if ch.mut == 3 and absf(see.y) < 1.0 and sd < FOLLOW_RANGE and sd > FOLLOW_STOP:
				if _follow(ch, see, delta):
					continue
			if absf(see.y) < 1.0 and sd < MUT_STARE_RANGE:
				n.rotation.y = lerp_angle(n.rotation.y, atan2(-see.x, -see.z), delta * 1.6)
				n.play("stare", 0.4)
				continue
		var to := ch.target - n.position
		var away := n.position - player.position
		away.y = 0
		if not calm and ch.mut == 0 and away.length() < 1.6 and absf(player.position.y - zone_y(ch.zone)) < 1.0:
			to = away.normalized() * 2.0
			ch.peck = 0.0
			if not ch.scared:
				ch.scared = true
				if rng.randf() < 0.4:      # 有的會整隻彈起來亂拍翅膀
					n.once("panic")
					_feather_burst(n.global_position + Vector3(0, 0.4, 0), 5, n.main_color)
		else:
			ch.scared = false
		if to.length() < 0.2:
			ch.target = _zone_point(ch.zone)
			ch.pecking = rng.randf() < 0.55
			ch.peck = rng.randi_range(1, 2) * 1.6 if ch.pecking else rng.randf_range(1.0, 3.5)
		if ch.peck > 0.0:
			ch.peck -= delta
			n.play("peck" if ch.pecking else "idle")
			continue
		var v := to.normalized() * ch.speed * (2.2 if to.length() > 1.9 else 1.0)
		n.position += v * delta
		var zr := zone_rect(ch.zone)
		n.position.x = clampf(n.position.x, zr.position.x, zr.end.x)
		n.position.z = clampf(n.position.z, zr.position.y, zr.end.y)
		n.rotation.y = lerp_angle(n.rotation.y, atan2(-v.x, -v.z), delta * 6.0)
		n.position.y = zone_y(ch.zone)
		# 腳步配合速度，看起來才不會滑
		if ch.scared or ch.special == "scream":
			n.play("run", 0.12, clampf(v.length() / 0.83, 0.8, 2.0))
		else:
			n.play("walk", 0.18, clampf(v.length() / 0.31, 0.7, 2.4))


# 長手的雞慢慢走到你旁邊。走到這一區的邊邊就停。回傳有沒有在走
func _follow(ch: Chicken, see: Vector3, delta: float) -> bool:
	var n := ch.node
	var v := Vector3(see.x, 0, see.z).normalized() * 0.45
	var zr := zone_rect(ch.zone)
	var q := n.position + v * delta
	q.x = clampf(q.x, zr.position.x, zr.end.x)
	q.z = clampf(q.z, zr.position.y, zr.end.y)
	if q.distance_to(n.position) < 0.2 * delta:
		return false
	n.position = q
	n.rotation.y = lerp_angle(n.rotation.y, atan2(-v.x, -v.z), delta * 4.0)
	n.play("walk", 0.25, 1.3)
	return true


# 雞群只有兩千隻左右，卻代表一兩萬隻：抓走的空位要補回來，不然那一層明明還剩很多，看起來卻是空的。
# 只在你沒看到的地方補（背後、別層樓、或 12 公尺外），不會在眼前憑空冒出來。
var restock_t := 0.0


func _restock_flock(delta: float) -> void:
	restock_t -= delta
	if restock_t > 0.0:
		return
	restock_t = 0.5
	var eye := cam.global_position
	var fwd := -cam.global_basis.z
	for k in range(1, ZONE_POOL.size()):
		if not unlocked[k]:
			continue
		var gone: PackedByteArray = zone_flock_gone[k]
		if not gone.has(1):
			continue
		var same := absf(player.global_position.y - zone_y(k)) < 1.5
		var mm: MultiMesh = zone_flocks[k]
		for i in mm.visible_instance_count:
			if gone[i] == 0:
				continue
			var p: Vector3 = zone_flock_pos[k][i]
			var d := p - eye
			if same and (d.length() < 5.0 or (d.length() < 12.0 and fwd.angle_to(d) < 1.1)):
				continue
			mm.set_instance_transform(i, Transform3D(_flock_basis(k, p), p))
			zone_flock_gone[k][i] = 0


# 補回來的雞面向哪裡
func _flock_basis(k: int, p: Vector3) -> Basis:
	var a := rng.randf() * TAU
	if k == GAZE_ZONE and gaze_node != null:
		var d := gaze_pos - p
		a = atan2(-d.x, -d.z)      # 四樓補回來的雞也面向那個東西
	return Basis(Vector3.UP, a).scaled(Vector3.ONE * rng.randf_range(0.88, 1.12))


# 玩家身邊那一層的雞群用完整網格，院子和一樓用簡化的，別的樓層用最省的。
# 人在雞寮裡面時，隔兩層以上的樓板完全擋住了，那幾層就不畫。
func _update_flock_detail() -> void:
	var pp := player.global_position
	var inside := COOP.has_point(Vector2(pp.x, pp.z))
	for k in range(1, zone_flocks.size()):
		var dy := absf(pp.y - zone_y(k))
		var near := not low_quality and dy < 1.5 and zone_rect(k).grow(6.0).has_point(Vector2(pp.x, pp.z))
		var want := flock_full if near else (flock_lite if dy < 1.5 else flock_far)
		zone_mmis[k].visible = not inside or dy < TIER_H * 1.6
		var mm: MultiMesh = zone_flocks[k]
		if mm.mesh != want:
			mm.mesh = want


# ───────────────────────── 樓層規則：三樓「別看牠們」
# 三樓的雞只在你沒看著牠們的時候動。被看著就僵住（可以抓，不會逃）；
# 一轉過身，牠們就朝你爬過來，連遠處那一大片「擺設」也會一隻一隻活過來。
# 雞群裡的雞在三樓是裝死的石頭，徒手、撈網、吸雞機都抓不起來，要等牠們動起來。
# 等太久會被碰到：沒看著的雞爬到你腳邊，會從背簍叼走一隻光溜溜的雞拖回去。
# 玩法因此變成：背對雞群站著等 → 聽到背後的腳步聲 → 轉身，一網打盡 → 別等太久。
const WATCH_ZONE := 4
const WATCH_SEEN_ANG := 0.92        # 準心周圍多大角度算「看著」（約 53 度，接近畫面邊緣）
const WATCH_CREEP := 2.0            # 沒被看著時，朝你爬過來的速度（公尺／秒）
const WATCH_WAKE_R := 11.0          # 背後多遠以內的擺設會活過來
const WATCH_WAKE_DT := 0.22         # 每隔多久活過來一隻
const WATCH_AWAKE_MAX := 70         # 三樓同時最多幾隻在動
const WATCH_STEAL_WAIT := 2.5      # 在你背後蹲多久就會叼
const WATCH_STEAL_CD := 4.0
const WATCH_GRACE := 45.0           # 第一次上三樓，先給你 45 秒學規則，不會被叼
var watch_wake_t := 0.0
var watch_steal_cd := 0.0
var watch_grace := 0.0
var watch_steals := 0
var watch_told := false
var watch_step_t := 0.0


func on_watch_floor() -> bool:
	return unlocked.size() > WATCH_ZONE and unlocked[WATCH_ZONE] and absf(player.global_position.y - zone_y(WATCH_ZONE)) < 1.0 \
		and zone_rect(WATCH_ZONE).grow(1.0).has_point(Vector2(player.global_position.x, player.global_position.z))


# 這個位置在不在你的視線裡（不管有沒有被擋住：三樓空蕩蕩的）
func is_seen(p: Vector3) -> bool:
	var d := p + Vector3(0, 0.3, 0) - cam.global_position
	if d.length() < 0.35:
		return true
	return (-cam.global_basis.z).angle_to(d.normalized()) < WATCH_SEEN_ANG


# 三樓的一隻雞這一格怎麼動。回傳 true 表示已經處理完（不要再跑一般的走路）
func _watch_step(ch: Chicken, delta: float) -> bool:
	if ch.zone != WATCH_ZONE or ch.special != "" or not on_watch_floor():
		return false
	var n := ch.node
	ch.scared = false
	if is_seen(n.global_position):
		n.anim.speed_scale = 0.0     # 定格：動作停在被看到的那一刻
		ch.peck = 0.0                # 被看到一次，叼人的計時就重來
		return true
	# 往你正背後聚過來（每隻各自偏一點），轉身時剛好一整堆在你面前
	var back := cam.global_basis.z
	back.y = 0.0
	back = back.normalized()
	var side := Vector3(back.z, 0, -back.x)
	var off := float(posmod(ch.get_instance_id(), 17)) / 16.0 - 0.5
	var spot := player.global_position + back * (1.1 + absf(off) * 1.2) + side * off * 2.0
	var to := spot - n.global_position
	to.y = 0.0
	var L := to.length()
	var look := player.global_position - n.global_position
	n.rotation.y = atan2(-look.x, -look.z)
	if L < 0.25:
		# 到了你背後：蹲著等。蹲太久就伸嘴叼
		n.play("idle", 0.2)
		ch.peck += delta
		if ch.peck > WATCH_STEAL_WAIT and watch_grace <= 0.0:
			ch.peck = 0.0
			_watch_steal(ch)
		return true
	ch.peck = 0.0                    # 還在爬：計時只算蹲在背後的時間
	var v := to / L * minf(WATCH_CREEP, L / maxf(delta, 0.001))
	n.position += v * delta
	n.position.y = zone_y(WATCH_ZONE)
	n.play("run", 0.1, 1.6)
	return true


# 沒看著的雞碰到你：叼走背簍裡一隻光溜溜的雞，拖回雞群裡
func _watch_steal(ch: Chicken) -> void:
	if watch_steal_cd > 0.0:
		return
	watch_steal_cd = WATCH_STEAL_CD
	sfx("squawk", 4.0, 0.15)
	_shake(1.2)
	if basket > 0 and not (held != null and held_naked and basket <= 1):
		basket -= 1
		pool[WATCH_ZONE] += 1
		watch_steals += 1
		_counts_changed()
		show_text("背後有東西叼走了背簍裡的一隻雞。" if watch_steals <= 1 else "又被叼走一隻。別背對牠們太久。")
	else:
		show_text("有東西碰了你的腳踝。")
	# 牠往後退一點，免得一直叼
	var away := ch.node.global_position - player.global_position
	away.y = 0.0
	ch.node.position += away.normalized() * 1.2


# 背後的擺設活過來：把你背後、離你不遠的雞群換成真的雞
func _watch_wake(delta: float) -> void:
	watch_steal_cd = maxf(0.0, watch_steal_cd - delta)
	if not on_watch_floor():
		return
	if watch_grace > 0.0:
		watch_grace -= delta
	if not watch_told and not loading:
		watch_told = true
		watch_grace = WATCH_GRACE
		show_banner("三樓的雞只在你沒看牠們的時候動", "轉過身，聽背後的腳步聲，再轉回來抓。別背對太久", true)
	watch_wake_t -= delta
	var awake := 0
	var creeping := 0
	for ch in chickens:
		if ch.zone == WATCH_ZONE:
			awake += 1
			if not is_seen(ch.node.global_position):
				creeping += 1
	# 背後的腳步聲：有幾隻在爬就多密
	if creeping > 0:
		watch_step_t -= delta * minf(1.0 + creeping * 0.25, 5.0)
		if watch_step_t <= 0.0:
			watch_step_t = 0.35
			var behind := player.global_position + cam.global_basis.z * rng.randf_range(1.5, 4.0) + cam.global_basis.x * rng.randf_range(-2, 2)
			sfx_at("buk_%d" % (rng.randi() % 3) if rng.randf() < 0.3 else "step_wood_%d" % (rng.randi() % 4), behind, -10.0, 0.15)
	if watch_wake_t > 0.0 or awake >= WATCH_AWAKE_MAX:
		return
	watch_wake_t = WATCH_WAKE_DT
	var k := WATCH_ZONE
	var mm: MultiMesh = zone_flocks[k]
	var fpos: PackedVector3Array = zone_flock_pos[k]
	var gone: PackedByteArray = zone_flock_gone[k]
	var pp := player.global_position
	var best := -1
	var best_d := WATCH_WAKE_R
	for t in 24:
		if mm.visible_instance_count <= 0:
			return
		var i := rng.randi() % mm.visible_instance_count
		if gone[i] == 1:
			continue
		var d := fpos[i].distance_to(pp)
		if d < best_d and not is_seen(fpos[i]):
			best_d = d
			best = i
	if best >= 0:
		_promote_flock(Vector2i(k, best))



# ───────────────────────── 樓層規則：四樓「牠們都在看那個東西」
# 四樓天花板垂下來一團黑色的東西，所有的雞都轉頭盯著它。
# 雞只要看得到你（你站在牠和那個東西之間、牠的前方）就抓不起來；只有背對你的雞抓得到。
# 那個東西每隔一陣子換一個位置，整層的雞跟著轉頭，你得重新繞到牠們背後。
# 玩法因此變成：先看它在哪 → 繞到離它最遠的那一邊 → 朝著它一路抓過去 → 它一動，換邊。
const GAZE_ZONE := 5
const GAZE_FRONT := 0.15            # 你在雞前方多少（cos）以內算「被牠看到」：約 ±80 度
const GAZE_MOVE_T := 38.0           # 多久換一次位置
const GAZE_SLIDE_T := 4.0           # 換位置花幾秒
var gaze_pos := Vector3.ZERO        # 現在那個東西在哪（地上那一點）
var gaze_from := Vector3.ZERO
var gaze_to := Vector3.ZERO
var gaze_t := 0.0                   # 距離下一次換位置
var gaze_slide := 0.0               # 換位置的進度（0 = 沒在換）
var gaze_told := false
var gaze_node: Node3D
var gaze_flock_t := 0.0


func on_gaze_floor() -> bool:
	return unlocked.size() > GAZE_ZONE and unlocked[GAZE_ZONE] and absf(player.global_position.y - zone_y(GAZE_ZONE)) < 1.0 \
		and zone_rect(GAZE_ZONE).grow(1.0).has_point(Vector2(player.global_position.x, player.global_position.z))


# 四樓這個位置的雞看不看得到你（看得到就抓不起來）
func gaze_sees_player(p: Vector3) -> bool:
	if gaze_node == null or not on_gaze_floor():
		return false
	var look := gaze_pos - p
	look.y = 0.0
	var me := player.global_position - p
	me.y = 0.0
	if look.length() < 0.3 or me.length() < 0.05:
		return false
	return look.normalized().dot(me.normalized()) > GAZE_FRONT


func _gaze_pick() -> Vector3:
	var r := zone_rect(GAZE_ZONE).grow(-3.0)
	var p := Vector3(rng.randf_range(r.position.x, r.end.x), zone_y(GAZE_ZONE), rng.randf_range(r.position.y, r.end.y))
	# 不要換到離原本太近的地方
	for t in 8:
		if p.distance_to(gaze_pos) > 9.0:
			break
		p = Vector3(rng.randf_range(r.position.x, r.end.x), zone_y(GAZE_ZONE), rng.randf_range(r.position.y, r.end.y))
	return p


func _build_gaze() -> void:
	gaze_node = Node3D.new()
	add_child(gaze_node)
	var black := _black()
	# 從天花板垂下來的繩子＋一團黑色的東西＋往下垂的觸手
	_mi(_cyl(0.03, 0.03, 1.0, 6), black, gaze_node, Vector3(0, 1.9, 0))
	var body := _mi(_sphere(0.45, 14), black, gaze_node, Vector3(0, 1.2, 0))
	body.scale = Vector3(1.0, 1.25, 1.0)
	for i in 7:
		var a := i * TAU / 7.0
		var t := _mi(_cyl(0.015, 0.05, 0.6 + (i % 3) * 0.2, 5), black, gaze_node, Vector3(cos(a) * 0.25, 0.65 - (i % 3) * 0.08, sin(a) * 0.25))
		t.rotation = Vector3(sin(a) * 0.25, 0, cos(a) * 0.25)
	var em := StandardMaterial3D.new()
	em.albedo_color = Color(0.9, 0.1, 0.05)
	em.emission_enabled = true
	em.emission = Color(1.0, 0.15, 0.05)
	em.emission_energy_multiplier = 3.0
	_mi(_sphere(0.12, 10), em, gaze_node, Vector3(0, 1.25, 0.38))
	var lt := OmniLight3D.new()
	lt.light_color = Color(1.0, 0.25, 0.15)
	lt.light_energy = 2.0
	lt.omni_range = 6.0
	lt.position = Vector3(0, 1.4, 0)
	gaze_node.add_child(lt)
	gaze_node.scale = Vector3.ONE * 1.5      # 整層都要看得到它在哪
	gaze_node.visible = false


func _update_gaze(delta: float) -> void:
	if unlocked.size() <= GAZE_ZONE or not unlocked[GAZE_ZONE]:
		return
	if gaze_node == null:
		_build_gaze()
	if not gaze_node.visible:
		gaze_node.visible = true
		if gaze_pos == Vector3.ZERO:
			gaze_pos = _gaze_pick()
		gaze_t = GAZE_MOVE_T
		_gaze_face_flock()
	if on_gaze_floor() and not gaze_told and not loading:
		gaze_told = true
		show_banner("四樓的雞都盯著那個東西", "看得到你的雞抓不起來。繞到牠們背後，朝著那個東西抓過去", true)
	gaze_t -= delta
	if gaze_slide <= 0.0 and gaze_t <= 0.0:
		gaze_from = gaze_pos
		gaze_to = _gaze_pick()
		gaze_slide = 0.0001
		if on_gaze_floor():
			sfx("stinger", -12.0, 0.1)
			show_text("那個東西動了。雞全都轉過頭去。")
	if gaze_slide > 0.0:
		gaze_slide += delta / GAZE_SLIDE_T
		var f := smoothstep(0.0, 1.0, minf(gaze_slide, 1.0))
		gaze_pos = gaze_from.lerp(gaze_to, f)
		gaze_flock_t -= delta
		if gaze_flock_t <= 0.0:
			gaze_flock_t = 0.12
			_gaze_face_flock()
		if gaze_slide >= 1.0:
			gaze_slide = 0.0
			gaze_t = GAZE_MOVE_T
			_gaze_face_flock()
	gaze_node.global_position = gaze_pos + Vector3(0, sin(Time.get_ticks_msec() / 900.0) * 0.06, 0)
	# 眼睛轉向你
	var to := player.global_position - gaze_node.global_position
	gaze_node.rotation.y = lerp_angle(gaze_node.rotation.y, atan2(to.x, to.z), delta * 2.0)


# 四樓的雞群全部轉向那個東西
func _gaze_face_flock() -> void:
	var k := GAZE_ZONE
	var mm: MultiMesh = zone_flocks[k]
	var fpos: PackedVector3Array = zone_flock_pos[k]
	var gone: PackedByteArray = zone_flock_gone[k]
	for i in mm.visible_instance_count:
		if gone[i] == 1:
			continue
		var d := gaze_pos - fpos[i]
		var tr := mm.get_instance_transform(i)
		var sc := tr.basis.get_scale().x
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.z)).scaled(Vector3.ONE * sc), fpos[i]))


# 四樓真的雞：站著盯著那個東西
func _gaze_step(ch: Chicken, delta: float) -> bool:
	if ch.zone != GAZE_ZONE or ch.special != "" or gaze_node == null:
		return false
	var n := ch.node
	ch.scared = false
	var d := gaze_pos - n.global_position
	n.rotation.y = lerp_angle(n.rotation.y, atan2(-d.x, -d.z), delta * 3.0)
	n.play("stare", 0.3)
	return true


func _aimed_chicken(see_through := false) -> Chicken:
	var from := cam.global_position
	var fwd := -cam.global_basis.z
	var reach := 3.4 if calm else 2.6
	var best: Chicken = null
	var best_a := 0.3
	for ch in chickens:
		var d := ch.node.global_position + Vector3(0, 0.3, 0) - from
		if d.length() > reach:
			continue
		if ch.zone == GAZE_ZONE and not see_through and gaze_sees_player(ch.node.global_position):
			continue
		var a := fwd.angle_to(d.normalized())
		if a < best_a:
			best_a = a
			best = ch
	return best


# 準心對到的雞群裡的雞（回傳 Vector2i(區, 第幾隻)，沒有就是 (-1, -1)）。
# 走得到、看得到的每一隻都能抓：抓的時候把那一隻從雞群裡拿掉，換成一隻真的雞。
func _aimed_flock(statues := false) -> Vector2i:
	var from := cam.global_position
	var fwd := -cam.global_basis.z
	var reach := 3.4 if calm else 2.6
	var best := Vector2i(-1, -1)
	var best_a := 0.3
	for k in range(1, ZONE_POOL.size()):
		if not unlocked[k] or absf(player.position.y - zone_y(k)) > 1.2:
			continue
		if k == WATCH_ZONE and not statues:
			continue     # 三樓的雞群在裝死，抓不起來
		if not zone_rect(k).grow(reach + 0.5).has_point(Vector2(from.x, from.z)):
			continue
		var mm: MultiMesh = zone_flocks[k]
		var fpos: PackedVector3Array = zone_flock_pos[k]
		var gone: PackedByteArray = zone_flock_gone[k]
		for i in mm.visible_instance_count:
			if gone[i] == 1:
				continue
			var d := fpos[i] + Vector3(0, 0.3, 0) - from
			if d.length_squared() > reach * reach:
				continue
			if k == GAZE_ZONE and not statues and gaze_sees_player(fpos[i]):
				continue
			var a := fwd.angle_to(d.normalized())
			if a < best_a:
				best_a = a
				best = Vector2i(k, i)
	return best


func _promote_flock(f: Vector2i) -> Chicken:
	var k := f.x
	var mm: MultiMesh = zone_flocks[k]
	zone_flock_gone[k][f.y] = 1
	var t := mm.get_instance_transform(f.y)
	mm.set_instance_transform(f.y, Transform3D(Basis().scaled(Vector3.ONE * 0.0001), t.origin))
	var ch := Chicken.new()
	ch.zone = k
	ch.mut = roll_mut()
	ch.node = _make_chicken(false, ch.mut)
	add_child(ch.node)
	ch.node.position = t.origin
	ch.node.basis = t.basis
	ch.target = t.origin
	chickens.append(ch)
	return ch


func can_grab_aimed() -> bool:
	return _aimed_chicken() != null or _aimed_flock().x >= 0


func _remove_real(ch: Chicken) -> void:
	chickens.erase(ch)
	ch.node.queue_free()


func _reals_in(k: int) -> Array[Chicken]:
	var out: Array[Chicken] = []
	for ch in chickens:
		if ch.zone == k:
			out.append(ch)
	return out


# 數字一變就呼叫：真的雞補齊或拿掉、雞群點數、解鎖、怪事
func _counts_changed() -> void:
	var tot := 0
	for v in pool:
		tot += v
	remaining = tot
	_check_unlocks()
	_refill_real()
	_check_events()


func _refill_real() -> void:
	for k in ZONE_POOL.size():
		var reals := _reals_in(k)
		reals.sort_custom(func(a, b): return a.special != "" and b.special == "")   # 特殊雞排前面，最後才被拿掉
		var have := reals.size()
		while have > pool[k]:
			_remove_real(reals[have - 1])
			have -= 1
		if unlocked[k]:
			while have < mini(ZONE_REAL[k], pool[k]):
				_spawn_chicken(k)
				have += 1
		if k > 0:
			var f := clampf(float(pool[k] - ZONE_REAL[k]) / float(ZONE_POOL[k] - ZONE_REAL[k]), 0.0, 1.0)
			zone_flocks[k].visible_instance_count = int(ceil(f * ZONE_FLOCK[k]))



# ───────────────────────── 抓雞工具（第 5 輪）
# 1 徒手、2 撈網（雞寮一樓打開時給）、3 吸雞機（二樓打開時給）、4 通道的手（投餵 1000 隻的獎勵）。
# 工具一次抓好幾隻，抓到的雞變成手上的「一批」，要一起拔完毛才能再抓；
# 一起拔要點的下數 = 單隻的下數 × (1 + (隻數 − 1) × 比例)，工具越高級比例越低。特殊雞一定要徒手抓。
const TOOL_NAMES := ["徒手", "撈網", "吸雞機", "通道的手"]
const TOOL_IDS := ["hands", "net", "vac", "claw"]
const NET_N := [3, 4, 5, 7, 9, 12]
const NET_K := [0.5, 0.45, 0.4, 0.36, 0.32, 0.28]
const NET_CD := 0.8
const NET_RANGE := 3.4
const VAC_RATE := [2.5, 3.2, 4.0, 5.0, 6.5, 8.0]
const VAC_CAP := [6, 8, 11, 15, 20, 26]
const VAC_K := [0.06, 0.05, 0.04, 0.03, 0.02, 0.0]   # 吸進去時毛已經扯掉大半：一批幾乎跟一隻一樣好拔
const VAC_TIME := [3.5, 4.0, 4.5, 5.0, 5.5, 6.0]     # 連續吸幾秒會過熱
const VAC_RANGE := 7.0
const CLAW_N := [10, 13, 16, 20, 25, 30]
const CLAW_K := [0.3, 0.27, 0.24, 0.21, 0.18, 0.15]   # 從地底拖上來的雞濕濕黏黏，一大把要拔很久
const CLAW_CD := [8.0, 7.5, 7.0, 6.5, 6.0, 5.5]
const CLAW_RANGE := 26.0
const CLAW_RADIUS := 3.0
const NET_COST := [800.0, 12000.0, 55000.0, 150000.0, 350000.0]
const VAC_COST := [20000.0, 65000.0, 160000.0, 300000.0, 500000.0]
const CLAW_COST := [100000.0, 180000.0, 260000.0, 340000.0, 420000.0]
const CLAW_LINES := ["通道說：還要。", "你聽到那隻手在數雞。", "雞看著那隻手，一動也不動。", "手縮回去的時候，好像多帶走了什麼。",
	"外婆的筆記：不要讓它幫忙太多次。", "通道裡傳出笑聲。是你自己的聲音。"]
var tool := 0
var bin_label_t := 0.0
var net_lv := 0
var vac_lv := 0
var claw_lv := 0
var claw_owned := false
var claw_uses := 0
var held_n := 1           # 手上這一批有幾隻
var held_zone := 0        # 手上這一批是從哪一區抓的
var bundle_k := 0.0       # 這一批一起拔要多點的比例
var bundle_open := false  # 吸雞機還在往這一批裡吸（還不能拔）
var tool_cd := 0.0
var vac_heat := 0.0
var vac_locked := false
var vac_acc := 0.0
var vac_on := false
var vac_fx_t := 0.0
var gear: Node3D
var toolbar: HBoxContainer
var heat_bar: ProgressBar


func tool_owned(t: int) -> bool:
	match t:
		0: return true
		1: return unlocked.size() > 2 and unlocked[2]
		2: return unlocked.size() > 3 and unlocked[3]
		3: return claw_owned
	return false


func tools_owned() -> int:
	var n := 0
	for t in 4:
		if tool_owned(t):
			n += 1
	return n


func set_tool(t: int) -> void:
	if not tool_owned(t) or t == tool:
		return
	if bundle_open:
		bundle_open = false
	tool = t
	sfx("ui_click", -6.0, 0.05)
	_rebuild_gear()
	_refresh_toolbar()


func basket_space() -> int:
	return basket_size() - basket


# 範圍裡的普通雞（真的雞＋雞群裡的雞，特殊雞不算），由近到遠最多 n 隻
func _chickens_in(center: Vector3, fwd: Vector3, reach: float, max_ang: float, n: int, peek := false, rules := true) -> Array:
	var cand := []
	for ch in chickens:
		if ch.special != "" or not unlocked[ch.zone]:
			continue
		if rules and ch.zone == GAZE_ZONE and gaze_sees_player(ch.node.global_position):
			continue
		var d: Vector3 = ch.node.global_position - center
		if absf(d.y) > 1.6:
			continue
		d.y = 0.0
		var L := d.length()
		if L > reach or (max_ang < PI and L > 0.2 and fwd.angle_to(d / L) > max_ang):
			continue
		cand.append([L, ch])
	cand.sort_custom(func(a, b): return a[0] < b[0])
	var out := []
	for c in cand:
		if out.size() >= n:
			break
		out.append(c[1])
	if out.size() < n:
		var fc := []
		for k in range(1, ZONE_POOL.size()):
			if not unlocked[k] or absf(center.y - zone_y(k)) > 1.6 or (rules and k == WATCH_ZONE):
				continue
			if not zone_rect(k).grow(reach + 0.5).has_point(Vector2(center.x, center.z)):
				continue
			var mm: MultiMesh = zone_flocks[k]
			var fpos: PackedVector3Array = zone_flock_pos[k]
			var gone: PackedByteArray = zone_flock_gone[k]
			for i in mm.visible_instance_count:
				if gone[i] == 1:
					continue
				if rules and k == GAZE_ZONE and gaze_sees_player(fpos[i]):
					continue
				var d: Vector3 = fpos[i] - center
				d.y = 0.0
				var L := d.length()
				if L > reach or (max_ang < PI and L > 0.2 and fwd.angle_to(d / L) > max_ang):
					continue
				fc.append([L, Vector2i(k, i)])
		fc.sort_custom(func(a, b): return a[0] < b[0])
		for c in fc:
			if out.size() >= n:
				break
			out.append(c[1] if peek else _promote_flock(c[1]))   # peek：只看有沒有，不要把雞群換成真的雞
	return out


func _bundle_extras() -> void:
	if held == null:
		return
	var ex: Node3D = held.get_node_or_null("Extras")
	if ex == null:
		ex = Node3D.new()
		ex.name = "Extras"
		held.add_child(ex)
	var want := mini(held_n - 1, 3)
	var spots := [Vector3(0.28, 0.05, 0.1), Vector3(-0.25, 0.08, 0.15), Vector3(0.05, 0.3, 0.2)]
	while ex.get_child_count() < want:
		var i := ex.get_child_count()
		var c := _make_chicken(held_naked, held_extra_muts[i] if i < held_extra_muts.size() else 0)
		c.position = spots[ex.get_child_count()]
		c.rotation.y = rng.randf_range(-0.6, 0.6)
		c.scale = Vector3.ONE * 0.85
		c.play("dangle" if held_naked else "held")
		ex.add_child(c)
	var lbl: Label3D = held.get_node_or_null("Count")
	if held_n > 1:
		if lbl == null:
			lbl = Label3D.new()
			lbl.name = "Count"
			lbl.font_size = 48
			lbl.pixel_size = 0.0011
			lbl.outline_size = 10
			lbl.modulate = Color(1, 0.95, 0.7)
			lbl.outline_modulate = Color(0.2, 0.1, 0.05)
			lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			lbl.no_depth_test = true
			lbl.render_priority = 120
			lbl.outline_render_priority = 119
			lbl.position = Vector3(0, 0.55, 0)
			held.add_child(lbl)
		lbl.text = "×%d" % held_n
	elif lbl:
		lbl.queue_free()


# 抓到一批：手上那隻光溜溜的先塞進背簍，再拿起這一批
func _take_bundle(got: Array, k: float) -> void:
	if held != null:
		var old := held
		held = null
		held_naked = false
		var t0 := create_tween()
		t0.tween_property(old, "position", old.position + Vector3(0.3, -0.5, 0.3), 0.2)
		t0.tween_callback(old.queue_free)
	for ch in got:
		_remove_real(ch)
		pool[ch.zone] -= 1
	held_special = ""
	held_zone = got[0].zone
	held_n = got.size()
	bundle_k = k
	# 這一批裡變異最深的拿在最前面，拔光時才看得到
	var muts := got.map(func(c: Chicken) -> int: return c.mut)
	muts.sort()
	muts.reverse()
	muts[0] = maxi(muts[0], mut_due())
	held_extra_muts = muts.slice(1)
	bit = false
	held = _make_chicken(false, muts[0])
	held.play("held")
	held.scale = Vector3.ONE * 0.55
	held.position = HELD_POS      # 稍微拿高一點，看得到兩隻腳在踢
	held.rotation = Vector3(0.15, PI * 0.62, 0.25)
	tool_holder.add_child(held)
	_bundle_extras()
	pluck_progress = 0
	swing_t = 1.0
	_counts_changed()


func _add_to_bundle(ch: Chicken) -> void:
	_remove_real(ch)
	pool[ch.zone] -= 1
	held_n += 1
	held_extra_muts.append(ch.mut)
	_bundle_extras()
	_counts_changed()


# 抓起來的雞飛到手上（只是畫面）
func _fly_to_hand(from: Vector3) -> void:
	var c := _make_chicken()
	add_child(c)
	c.global_position = from
	c.scale = Vector3.ONE * 0.8
	var to := cam.global_position + (-cam.global_basis.z) * 0.6 + Vector3(0, -0.3, 0)
	var t := create_tween()
	t.tween_property(c, "global_position", to, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(c, "scale", Vector3.ONE * 0.2, 0.25)
	t.tween_callback(c.queue_free)


func _swing_net() -> void:
	if tool_cd > 0.0 or remaining <= 0:
		return
	var space := basket_space()
	if space <= 0:
		sfx("ui_denied", -8.0, 0.0)
		return
	tool_cd = NET_CD
	net_anim_t = 1.0
	var fwd := -cam.global_basis.z
	fwd.y = 0.0
	var got := _chickens_in(player.global_position, fwd.normalized(), NET_RANGE, 0.62, mini(NET_N[net_lv], space))
	sfx("net_swing", -2.0, 0.08)
	if got.is_empty():
		return
	for ch in got:
		_fly_to_hand(ch.node.global_position)
	_take_bundle(got, NET_K[net_lv])
	sfx("net_catch", -1.0, 0.05)
	sfx("squawk", 0.0, 0.06)
	_feather_burst(player.global_position + (-cam.global_basis.z) * 1.5 + Vector3(0, 0.5, 0), 6 + got.size() * 2)


# 吸雞機的吸嘴在世界裡的位置（畫面右下角那支管子的口）
func _vac_mouth() -> Vector3:
	if vac_mouth_node and is_instance_valid(vac_mouth_node):
		return vac_mouth_node.global_position
	return cam.global_position + (-cam.global_basis.z) * 1.0 + cam.global_basis.x * 0.35 + Vector3(0, -0.4, 0)


func _vac_pull_one(cap: int) -> bool:
	var fwd := -cam.global_basis.z
	fwd.y = 0.0
	var got := _chickens_in(player.global_position, fwd.normalized(), VAC_RANGE, 0.38, 1)
	if got.is_empty():
		return false
	var ch: Chicken = got[0]
	_vac_fly(ch.node.global_position)
	if held == null or held_naked or not bundle_open:
		_take_bundle(got, VAC_K[vac_lv])
		bundle_open = true
	else:
		_add_to_bundle(ch)
	if held_n >= cap:
		bundle_open = false
	return true


# 被吸的雞：先在地上被拖著滑過來、翻滾，最後縮進吸嘴，羽毛從排氣口噴出來
func _vac_fly(from: Vector3) -> void:
	var c := _make_chicken()
	add_child(c)
	c.global_position = from
	c.play("held")
	var mid := from.lerp(player.global_position, 0.45)
	mid.y = from.y + 0.15
	var t := create_tween()
	t.tween_property(c, "global_position", mid, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(c, "rotation", Vector3(rng.randf_range(-1, 1), rng.randf() * TAU, rng.randf_range(1.5, 3.0)), 0.4)
	t.tween_method(func(k: float) -> void:
		if is_instance_valid(c):
			c.global_position = mid.lerp(_vac_mouth(), k)
			c.scale = Vector3.ONE * lerpf(1.0, 0.08, k * k), 0.0, 1.0, 0.2).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void:
		sfx("vac_pop", -4.0, 0.12)
		if _ok_throttle("vacsquawk", 0.5):
			sfx("buk_%d" % (rng.randi() % 3), -9.0, 0.15)
		if vac_exhaust_node and is_instance_valid(vac_exhaust_node):
			_feather_burst(vac_exhaust_node.global_position, 5)
		c.queue_free())


func _update_vacuum(delta: float, lmb: bool) -> void:
	var was_on := vac_on
	vac_on = false
	var can := tool == 2 and lmb and not vac_locked and remaining > 0
	if can and (held == null or held_naked or bundle_open):
		var cap := mini(VAC_CAP[vac_lv], basket_space() + (held_n if bundle_open and held != null and not held_naked else 0))
		if bundle_open and held_n >= cap:
			bundle_open = false
		elif cap > 0:
			vac_on = true
			vac_fx_t -= delta
			while vac_fx_t <= 0.0:
				vac_fx_t += 0.03
				_vac_fx()
			vac_heat += delta * 100.0 / VAC_TIME[vac_lv]
			vac_acc += delta * VAC_RATE[vac_lv]
			while vac_acc >= 1.0:
				vac_acc -= 1.0
				if not _vac_pull_one(cap):
					vac_acc = 0.0
					break
			if vac_heat >= 100.0:
				vac_heat = 100.0
				vac_locked = true
				bundle_open = false
				vac_on = false
				sfx("vac_overheat", -1.0, 0.0)
				if vac_exhaust_node and is_instance_valid(vac_exhaust_node):
					_feather_burst(vac_exhaust_node.global_position, 10, Color(0.35, 0.33, 0.3))
				show_text("吸雞機過熱了，等它冷下來。手上這批先拔毛。")
	else:
		if bundle_open and not lmb:
			bundle_open = false   # 放開左鍵：這一批收口，可以開始拔
	if vac_on and not was_on:
		sfx("vac_start", -3.0, 0.03)
	elif was_on and not vac_on and not vac_locked:
		sfx("vac_stop", -4.0, 0.03)
	_vac_sound(delta)
	if not vac_on:
		vac_heat = maxf(0.0, vac_heat - delta * 30.0)
		if vac_locked and vac_heat <= 0.0:
			vac_locked = false
	if heat_bar:
		heat_bar.visible = tool == 2 and (vac_heat > 0.0 or vac_on)
		heat_bar.value = vac_heat
		var fill: StyleBoxFlat = heat_bar.get_theme_stylebox("fill")
		if fill:
			fill.bg_color = Color(0.9, 0.25, 0.15) if vac_locked else Color(1.0, 0.7, 0.2).lerp(Color(0.95, 0.3, 0.15), vac_heat / 100.0)
	_animate_gear(delta)


# 吸雞機運轉的嗡嗡聲：開著才響，越熱音調越高
func _vac_sound(delta: float) -> void:
	if vac_loop_p == null:
		if _p2d.is_empty():
			return
		vac_loop_p = AudioStreamPlayer.new()
		var st := _snd("vac_loop")
		if st is AudioStreamOggVorbis:
			st = st.duplicate()
			st.loop = true
		vac_loop_p.stream = st
		vac_loop_p.bus = "SFX"
		vac_loop_p.volume_db = -80.0
		add_child(vac_loop_p)
	_glide(vac_loop_p, 0.5 if vac_on else 0.0, delta, 4.0 if vac_on else 3.0)   # 啟動、停止音效接手，循環只要很快淡入淡出
	vac_loop_p.pitch_scale = 1.0 + vac_heat / 100.0 * 0.25
	var lin: float = vac_loop_p.get_meta("lin", 0.0)
	if lin > 0.001 and not vac_loop_p.playing:
		vac_loop_p.play()
	elif lin <= 0.001 and vac_loop_p.playing:
		vac_loop_p.stop()


# 手上工具的動作：撈網揮一大圈、吸雞機抖動和吸力、通道的手的手指在動
func _animate_gear(delta: float) -> void:
	if gear == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	var rest := Vector3(0.4, -0.48, -0.72)
	match tool:
		1:
			net_anim_t = maxf(0.0, net_anim_t - delta / 0.5)
			if net_anim_t > 0.0:
				var p := 1.0 - net_anim_t
				# 先往右上拉（0–0.2），再往左下一甩（0.2–0.6），最後收回來
				var wind := smoothstep(0.0, 0.2, p) * (1.0 - smoothstep(0.2, 0.45, p))
				var sweep := smoothstep(0.2, 0.55, p) * (1.0 - smoothstep(0.65, 1.0, p))
				gear.rotation = Vector3(0.25 * wind - 0.55 * sweep, -0.5 * wind + 1.1 * sweep, -0.35 * wind + 0.5 * sweep)
				gear.position = rest + Vector3(0.12 * wind - 0.32 * sweep, 0.06 * wind - 0.05 * sweep, 0.05 * sweep)
			else:
				gear.rotation = Vector3(sin(now * 1.3) * 0.015, 0, sin(now * 0.9) * 0.02)
				gear.position = rest
		2:
			var shake := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * (0.006 if vac_on else 0.0)
			if vac_locked:
				shake = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.003
			gear.position = rest + shake
			vac_spin = move_toward(vac_spin, 1.0 if vac_on else 0.0, delta * 3.0)
			if vac_fan:
				vac_fan.rotation.z += delta * 40.0 * vac_spin
			if vac_cone:
				vac_cone.visible = vac_spin > 0.02
				var cm: StandardMaterial3D = vac_cone.material_override
				cm.uv1_offset.y = fposmod(cm.uv1_offset.y + delta * 2.2, 1.0)
				cm.albedo_color.a = 0.28 * vac_spin
			if vac_glow_mat:
				var h := vac_heat / 100.0
				vac_glow_mat.emission = Color(0.3, 1.0, 0.35).lerp(Color(1.0, 0.15, 0.05), h)
				vac_glow_mat.emission_energy_multiplier = 1.2 + h * 2.5 + (sin(now * 20.0) * 1.5 if vac_locked else 0.0)
			if vac_ring_mat:
				vac_ring_mat.emission_energy_multiplier = 0.2 + vac_spin * 2.5
		3:
			gear.position = rest + Vector3(0, sin(now * 1.1) * 0.006, 0)
			for i in claw_fingers.size():
				var f: Node3D = claw_fingers[i]
				f.rotation.x = 0.35 + sin(now * 2.3 + i * 1.3) * 0.12 + (0.5 if tool_cd > 0.0 else 0.0)


func _claw_point() -> Vector3:
	var o := cam.global_position
	var f := -cam.global_basis.z
	var floor_y := player.global_position.y
	var p: Vector3
	if f.y < -0.02:
		var t := (o.y - floor_y) / -f.y
		p = o + f * minf(t, CLAW_RANGE)
	else:
		p = o + f * CLAW_RANGE
	p.y = floor_y
	return p


func _claw() -> void:
	if remaining <= 0:
		return
	if tool_cd > 0.0:
		sfx("ui_denied", -10.0, 0.0)
		return
	var space := basket_space()
	if space <= 0:
		sfx("ui_denied", -8.0, 0.0)
		return
	var p := _claw_point()
	# 通道的手不管三樓、四樓的規則：裝死的、盯著你的，照樣拖走
	var got := _chickens_in(p, Vector3.FORWARD, CLAW_RADIUS, PI, mini(CLAW_N[claw_lv], space), false, false)
	if got.is_empty():
		show_text("那裡沒有雞。通道的手縮了回去。")
		tool_cd = 1.0
		return
	tool_cd = CLAW_CD[claw_lv]
	var pts := []
	for ch in got:
		pts.append(ch.node.global_position)
	_take_bundle(got, CLAW_K[claw_lv])
	_claw_fx(p, pts, true)
	claw_uses += 1
	tension = minf(1.0, tension + 0.01)
	sfx("stinger", -24.0 + minf(claw_uses, 30) * 0.3, 0.1)
	# 越用越詭異：每用幾次，雞群就停下來盯著你，通道說一句話
	if claw_uses % 6 == 0:
		watch_t = 3.0 + minf(claw_uses / 6.0, 5.0)
		show_text(CLAW_LINES[(claw_uses / 6 - 1) % CLAW_LINES.size()])
	if claw_uses % 15 == 0:
		house_lit = true
		_feather_burst_red(player.global_position + Vector3(0, 1.0, 0))


# 通道的手：地面裂開、土噴起來，七根濕亮的黑手指從洞裡伸出來，
# 往中間合攏把雞抓成一團，再整把拖回地底。洞慢慢闔上。
# 雞被拖下去之後，過一下才從你腳邊的土裡送到手上。
func _claw_fx(p: Vector3, pts := [], to_hand := false) -> void:
	var root := Node3D.new()
	add_child(root)
	root.global_position = p + Vector3(0, 0.03, 0)
	var wet := StandardMaterial3D.new()
	wet.albedo_color = Color(0.045, 0.03, 0.04)
	wet.roughness = 0.2
	wet.metallic_specular = 0.75
	wet.rim_enabled = true
	wet.rim = 0.35
	wet.rim_tint = 0.5
	var nail := _mat(Color(0.78, 0.72, 0.6), 0.35)
	var pit := StandardMaterial3D.new()
	pit.albedo_color = Color(0, 0, 0)
	pit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var dirt := _mat(Color(0.22, 0.15, 0.09), 1.0)
	# 洞＋土堆的邊＋往外裂的縫
	var hole := _mi(_cyl(1.7, 1.7, 0.02, 24), pit, root, Vector3(0, 0.01, 0))
	var lip := TorusMesh.new()
	lip.inner_radius = 1.6
	lip.outer_radius = 2.05
	lip.rings = 24
	var lip_mi := _mi(lip, dirt, root, Vector3(0, 0.02, 0))
	lip_mi.scale = Vector3(1, 0.5, 1)
	var cracks := Node3D.new()
	root.add_child(cracks)
	for i in 11:
		var a := i * TAU / 11.0 + rng.randf_range(-0.2, 0.2)
		var L := rng.randf_range(1.2, 2.6)
		var c := _mi(_box(Vector3(L, 0.015, rng.randf_range(0.05, 0.12))), pit, cracks,
			Vector3(cos(a), 0, sin(a)) * (1.7 + L * 0.5) + Vector3(0, 0.012, 0))
		c.rotation.y = -a
	for n in [hole, lip_mi, cracks]:
		n.scale = Vector3(0.05, n.scale.y, 0.05)
	var dust := CPUParticles3D.new()
	dust.one_shot = true
	dust.amount = 48
	dust.lifetime = 1.4
	dust.explosiveness = 0.95
	dust.mesh = _box(Vector3(0.09, 0.09, 0.09))
	dust.material_override = dirt
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	dust.emission_ring_axis = Vector3.UP
	dust.emission_ring_radius = 1.7
	dust.emission_ring_inner_radius = 1.2
	dust.emission_ring_height = 0.1
	dust.direction = Vector3(0, 1, 0)
	dust.spread = 35.0
	dust.initial_velocity_min = 2.5
	dust.initial_velocity_max = 5.0
	dust.gravity = Vector3(0, -12, 0)
	dust.scale_amount_min = 0.4
	dust.scale_amount_max = 1.6
	root.add_child(dust)
	dust.emitting = true
	# 手指：三節，關節是圓的，指尖很尖
	var fingers := []
	var joints := []
	for i in 7:
		var a := i * TAU / 7.0 + rng.randf_range(-0.15, 0.15)
		var f := Node3D.new()
		f.position = Vector3(cos(a), 0, sin(a)) * 1.45
		f.rotation = Vector3(0, -a, 0)
		root.add_child(f)
		var seg_parent: Node3D = f
		var lens := [1.2, 1.0, 0.85]
		for k in 3:
			var j := Node3D.new()
			j.position = Vector3(0, 0.0 if k == 0 else lens[k - 1], 0)
			j.rotation.z = -0.15 + k * 0.05     # 一開始往外張開
			seg_parent.add_child(j)
			var r0 := 0.12 - k * 0.03
			var r1 := 0.085 - k * 0.025 if k < 2 else 0.01
			_mi(_cyl(r1, r0, lens[k], 8), wet, j, Vector3(0, lens[k] * 0.5, 0))
			_mi(_sphere(r0 * 1.3, 8), wet, j, Vector3.ZERO, Vector3.ZERO, Vector3(1, 0.8, 1))   # 關節鼓起來
			if k == 2:
				# 指尖：發黃的長指甲，往內勾
				var tipn := _mi(_cyl(0.004, 0.05, 0.32, 6), nail, j, Vector3(-0.04, lens[k] + 0.12, 0))
				tipn.rotation.z = 0.45
			joints.append(j)
			seg_parent = j
		f.position.y = -3.4      # 從洞底下冒出來（地板會擋住還在地下的部分）
		fingers.append(f)
	# 被抓的雞：在原地被拉到中間，跟手指一起沉下去
	var dummies := []
	for q in pts:
		var c := _make_chicken()
		add_child(c)
		c.global_position = q
		c.play("held")
		dummies.append(c)
	sfx_at("claw_rise", p + Vector3(0, 0.5, 0), 2.0, 0.05)
	var t := create_tween()
	# 1. 地面裂開（0.15 秒）
	t.set_parallel(true)
	t.tween_property(hole, "scale", Vector3.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(lip_mi, "scale", Vector3(1, 0.5, 1), 0.15)
	t.tween_property(cracks, "scale", Vector3.ONE, 0.25).set_ease(Tween.EASE_OUT)
	# 2. 手指衝出來（0.3 秒）
	for f in fingers:
		t.tween_property(f, "position:y", 0.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.08 + rng.randf() * 0.06)
	# 3. 雞被扯到中間
	for c in dummies:
		var to := p + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0.3, 1.1), rng.randf_range(-0.5, 0.5))
		t.tween_property(c, "global_position", to, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN).set_delay(0.3)
		t.tween_property(c, "rotation", Vector3(rng.randf_range(-1, 1), rng.randf() * TAU, rng.randf_range(-1, 1)), 0.35).set_delay(0.3)
	# 4. 手指往中間合攏（0.35–0.7）
	for i in joints.size():
		t.tween_property(joints[i], "rotation:z", [0.35, 0.75, 0.95][i % 3], 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).set_delay(0.38)
	t.set_parallel(false)
	t.tween_interval(0.12)
	t.tween_callback(func() -> void:
		sfx_at("claw_drag", p + Vector3(0, 0.3, 0), 2.0, 0.05)
		sfx_at("squawk", p + Vector3(0, 0.8, 0), -2.0, 0.1))
	# 5. 整把拖回地底（0.55 秒）
	t.set_parallel(true)
	for f in fingers:
		t.tween_property(f, "position:y", -3.6, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	for c in dummies:
		t.tween_property(c, "global_position:y", p.y - 2.5, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).set_delay(0.05)
	t.set_parallel(false)
	t.tween_callback(func() -> void:
		for c in dummies:
			if is_instance_valid(c):
				c.queue_free()
		for f in fingers:
			f.visible = false)
	# 6. 洞闔上
	t.tween_interval(0.5)
	t.set_parallel(true)
	t.tween_property(hole, "scale", Vector3(0.02, 1, 0.02), 0.6).set_ease(Tween.EASE_IN)
	t.tween_property(lip_mi, "scale", Vector3(0.02, 0.5, 0.02), 0.7).set_ease(Tween.EASE_IN)
	t.tween_property(cracks, "scale", Vector3(0.02, 1, 0.02), 0.8).set_ease(Tween.EASE_IN)
	t.set_parallel(false)
	t.tween_callback(root.queue_free)
	# 雞從你腳邊的土裡被送上來
	var bundle := held if to_hand else null
	if bundle:
		bundle.visible = false
		var bid := bundle.get_instance_id()
		get_tree().create_timer(1.05).timeout.connect(func() -> void:
			var bb := instance_from_id(bid) as Node3D
			if bb != null:
				bb.visible = true
				_feather_burst(player.global_position + (-cam.global_basis.z) * 0.6 + Vector3(0, 0.1, 0), 8, Color(0.25, 0.18, 0.12))
				sfx("belt_place", -6.0, 0.1))


# 吸雞機開著：羽毛和灰塵被吸向吸嘴
func _vac_fx() -> void:
	var f := -cam.global_basis.z
	var nozzle := _vac_mouth()
	var dist := rng.randf_range(1.5, VAC_RANGE)
	var side := cam.global_basis.x * rng.randf_range(-1, 1) * dist * 0.35
	var from := cam.global_position + f * dist + side
	from.y = player.global_position.y + rng.randf_range(0.05, 0.9)
	var q := MeshInstance3D.new()
	q.mesh = _feather_mesh()
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.92, 0.89, 0.82) if rng.randf() < 0.7 else Color(0.5, 0.38, 0.25)
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material_override = fm
	add_child(q)
	q.global_position = from
	q.scale = Vector3.ONE * rng.randf_range(0.6, 1.2)
	var t := create_tween()
	t.tween_property(q, "global_position", nozzle, rng.randf_range(0.3, 0.5)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(q, "scale", Vector3.ONE * 0.1, 0.45).set_ease(Tween.EASE_IN)
	t.tween_callback(q.queue_free)


var net_anim_t := 0.0
var shots_lmb := false     # 截圖用：假裝按住左鍵
var vac_loop_p: AudioStreamPlayer
var vac_spin := 0.0
var vac_fan: Node3D
var vac_cone: MeshInstance3D
var vac_glow_mat: StandardMaterial3D
var vac_ring_mat: StandardMaterial3D
var vac_mouth_node: Node3D
var vac_exhaust_node: Node3D
var claw_fingers: Array = []
var _net_tex: ImageTexture
var _streak_tex: ImageTexture


# 菱形的網目（尼龍繩），中間透明
func _net_texture() -> ImageTexture:
	if _net_tex:
		return _net_tex
	var S := 256
	var cell := 32
	var img := Image.create(S, S, true, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in S:
		for x in S:
			var a := posmod(x + y, cell)
			var b := posmod(x - y, cell)
			var d := mini(mini(a, cell - a), mini(b, cell - b))
			var knot := mini(a, cell - a) <= 4 and mini(b, cell - b) <= 4
			if d <= 4 or knot:
				var k := clampf(1.15 - d / 4.5, 0.0, 1.0)
				img.set_pixel(x, y, Color(0.9, 0.87, 0.78, 1.0 if knot else k))
			else:
				img.set_pixel(x, y, Color(0.85, 0.82, 0.74, 0.07))   # 網目之間淡淡的一層，網袋的形狀才看得出來
	img.generate_mipmaps()
	_net_tex = ImageTexture.create_from_image(img)
	return _net_tex


# 網袋：從鐵圈往下垂的一個袋子（用面做，貼網目的圖）
func _net_bag_mesh(R: float, depth: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var RINGS := 10
	var SEG := 28
	var pts := []
	for i in RINGS + 1:
		var u := float(i) / RINGS
		var row := []
		for j in SEG + 1:
			var a := float(j) / SEG * TAU
			var r := R * (1.0 - 0.82 * pow(u, 1.6)) * (1.0 + 0.04 * sin(a * 3.0 + u * 4.0) * u)
			var sag := 0.25 * depth * u * u * (0.5 + 0.5 * cos(a))   # 網底被重量拉向一邊
			row.append(Vector3(cos(a) * r, -depth * u - sag, sin(a) * r + 0.05 * u * u))
		pts.append(row)
	for i in RINGS:
		for j in SEG:
			var quad := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]
			for q in quad:
				var v: Vector3 = pts[q[0]][q[1]]
				st.set_uv(Vector2(float(q[1]) / SEG * 5.0, float(q[0]) / RINGS * 1.3))
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


# 煙囪的煙：中間白、邊緣透明的圓點
var _soft_tex: ImageTexture
func _soft_dot() -> ImageTexture:
	if _soft_tex:
		return _soft_tex
	var S := 64
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var d := Vector2(x - S * 0.5 + 0.5, y - S * 0.5 + 0.5).length() / (S * 0.5)
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0) ** 1.6))
	img.generate_mipmaps()
	_soft_tex = ImageTexture.create_from_image(img)
	return _soft_tex


# 吸力的漩渦：一條條往吸嘴流的白線，越遠越淡
func _streak_texture() -> ImageTexture:
	if _streak_tex:
		return _streak_tex
	var W := 64
	var H := 128
	var img := Image.create(W, H, true, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var r := RandomNumberGenerator.new()
	r.seed = 7
	for s in 26:
		var x := r.randi() % W
		var y0 := r.randi() % H
		var L := r.randi_range(10, 40)
		var b := r.randf_range(0.4, 1.0)
		for k in L:
			var y := posmod(y0 + k, H)
			var a := b * sin(float(k) / L * PI)
			img.set_pixel(x, y, Color(1, 1, 1, maxf(img.get_pixel(x, y).a, a)))
	img.generate_mipmaps()
	_streak_tex = ImageTexture.create_from_image(img)
	return _streak_tex


func _rebuild_gear() -> void:
	if gear:
		gear.queue_free()
		gear = null
	vac_fan = null
	vac_cone = null
	vac_glow_mat = null
	vac_ring_mat = null
	vac_mouth_node = null
	vac_exhaust_node = null
	claw_fingers.clear()
	if tool == 0 or viewmodel == null:
		return
	gear = Node3D.new()
	gear.position = Vector3(0.4, -0.48, -0.72)
	viewmodel.add_child(gear)
	match tool:
		1: _build_net_gear()
		2: _build_vac_gear()
		3: _build_claw_gear()


# 撈網：鋁桿＋黑色握把膠帶＋鐵圈＋白色尼龍網袋
func _build_net_gear() -> void:
	var alu := _mat(Color(0.78, 0.79, 0.8), 0.35)
	alu.metallic = 0.75
	var grip := _mat(Color(0.08, 0.08, 0.09), 0.85)
	var hoop_m := _mat(Color(0.55, 0.56, 0.58), 0.4)
	hoop_m.metallic = 0.8
	# 桿子從手裡往前上方伸出去
	var dir := Vector3(0, 0.36, -0.93).normalized()
	var base := Vector3(0, -0.08, 0.14)
	var L := 0.72
	var rot_x := atan2(dir.z, dir.y)
	var mid := base + dir * L * 0.5
	_mi(_cyl(0.013, 0.015, L, 12), alu, gear, mid, Vector3(rot_x, 0, 0))
	# 握把：手抓的那一段纏膠帶，尾端有塞子
	_mi(_cyl(0.019, 0.019, 0.26, 12), grip, gear, base + dir * 0.13, Vector3(rot_x, 0, 0))
	for k in 6:
		_mi(_cyl(0.0205, 0.0205, 0.008, 12), grip, gear, base + dir * (0.02 + k * 0.045), Vector3(rot_x, 0, 0))
	_mi(_cyl(0.021, 0.021, 0.02, 12), _mat(Color(0.6, 0.1, 0.08), 0.6), gear, base - dir * 0.005, Vector3(rot_x, 0, 0))
	# 桿頭的接頭
	var tip := base + dir * L
	_mi(_cyl(0.02, 0.017, 0.06, 10), hoop_m, gear, tip - dir * 0.02, Vector3(rot_x, 0, 0))
	# 鐵圈＋網袋：圈子稍微往上翻，網袋往下垂
	var R := 0.26
	var head := Node3D.new()
	head.position = tip + dir * (R - 0.01)
	head.rotation = Vector3(-0.6, 0, 0.15)
	gear.add_child(head)
	var ring := TorusMesh.new()
	ring.inner_radius = R - 0.007
	ring.outer_radius = R + 0.007
	ring.rings = 40
	ring.ring_segments = 8
	_mi(ring, hoop_m, head)
	var netm := StandardMaterial3D.new()
	netm.albedo_texture = _net_texture()
	netm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	netm.cull_mode = BaseMaterial3D.CULL_DISABLED
	netm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	netm.roughness = 0.9
	netm.render_priority = 100      # 畫在後處理之後，不然網子會被蓋掉、只剩一圈鐵圈
	netm.emission_enabled = true
	netm.emission_texture = _net_texture()
	netm.emission = Color(0.45, 0.43, 0.38)    # 網子在逆光、陰影裡也看得清楚
	netm.backlight_enabled = true
	netm.backlight = Color(0.5, 0.48, 0.42)
	var bag := MeshInstance3D.new()
	bag.mesh = _net_bag_mesh(R - 0.004, 0.42)
	bag.material_override = netm
	head.add_child(bag)
	# 網子綁在圈上的一圈繩
	var cord := TorusMesh.new()
	cord.inner_radius = R - 0.012
	cord.outer_radius = R - 0.002
	cord.rings = 40
	cord.ring_segments = 6
	_mi(cord, _mat(Color(0.85, 0.82, 0.72), 0.9), head, Vector3(0, -0.008, 0))


# 吸雞機：黃色鐵桶（後面有排氣口和溫度燈）＋波紋軟管＋大喇叭口吸嘴（裡面有扇葉）
func _build_vac_gear() -> void:
	var paint := _mat(Color(0.85, 0.62, 0.1), 0.45)
	var dark := _mat(Color(0.12, 0.12, 0.13), 0.6)
	var steel := _mat(Color(0.7, 0.71, 0.73), 0.3)
	steel.metallic = 0.7
	var hose_m := _mat(Color(0.16, 0.16, 0.17), 0.7)
	# 鐵桶（橫著，夾在手臂下）
	var tank := Node3D.new()
	tank.position = Vector3(0.1, -0.12, 0.16)
	gear.add_child(tank)
	_mi(_cyl(0.12, 0.12, 0.36, 20), paint, tank, Vector3.ZERO, Vector3(PI * 0.5, 0, 0))
	for z in [-0.15, 0.0, 0.15]:
		_mi(_cyl(0.124, 0.124, 0.025, 20), dark, tank, Vector3(0, 0, z), Vector3(PI * 0.5, 0, 0))
	_mi(_cyl(0.1, 0.12, 0.03, 20), steel, tank, Vector3(0, 0, -0.195), Vector3(PI * 0.5, 0, 0))
	# 把手
	_mi(_box(Vector3(0.03, 0.02, 0.2)), dark, tank, Vector3(0, 0.15, 0))
	_mi(_box(Vector3(0.03, 0.05, 0.02)), dark, tank, Vector3(0, 0.13, 0.09))
	_mi(_box(Vector3(0.03, 0.05, 0.02)), dark, tank, Vector3(0, 0.13, -0.09))
	# 溫度燈：綠→紅，過熱時閃
	vac_glow_mat = StandardMaterial3D.new()
	vac_glow_mat.albedo_color = Color(0.1, 0.1, 0.1)
	vac_glow_mat.emission_enabled = true
	vac_glow_mat.emission = Color(0.3, 1.0, 0.35)
	vac_glow_mat.emission_energy_multiplier = 1.2
	_mi(_box(Vector3(0.05, 0.012, 0.12)), vac_glow_mat, tank, Vector3(-0.07, 0.1, 0.02), Vector3(0, 0, 0.6))
	# 排氣口（羽毛從這裡噴出去）
	_mi(_cyl(0.035, 0.035, 0.06, 10), dark, tank, Vector3(0.11, 0.05, 0.1), Vector3(0, 0, PI * 0.5))
	vac_exhaust_node = Node3D.new()
	vac_exhaust_node.position = Vector3(0.18, 0.06, 0.1)
	tank.add_child(vac_exhaust_node)
	# 軟管：一節一節的波紋
	var a := Vector3(0.1, -0.1, -0.04)
	var c := Vector3(0.0, -0.02, -0.36)
	var mid := Vector3(0.12, -0.16, -0.22)
	for k in 14:
		var u := float(k) / 13.0
		var p := a.lerp(mid, u).lerp(mid.lerp(c, u), u)
		var r := TorusMesh.new()
		r.inner_radius = 0.026
		r.outer_radius = 0.042
		r.rings = 12
		r.ring_segments = 6
		var tan := (mid - a).lerp(c - mid, u).normalized()
		var mi := _mi(r, hose_m, gear, p)
		mi.basis = Basis(Quaternion(Vector3.UP, tan))
	# 吸管＋喇叭口
	var tube_len := 0.34
	_mi(_cyl(0.035, 0.035, tube_len, 14), steel, gear, c + Vector3(0, 0, -tube_len * 0.5), Vector3(PI * 0.5, 0, 0))
	_mi(_box(Vector3(0.025, 0.06, 0.05)), dark, gear, c + Vector3(0, -0.05, -0.05))   # 前手把
	var mouth_z := c.z - tube_len
	var horn := CylinderMesh.new()
	horn.top_radius = 0.035
	horn.bottom_radius = 0.11
	horn.height = 0.14
	horn.radial_segments = 20
	horn.cap_top = false
	horn.cap_bottom = false
	var horn_m := steel.duplicate()
	horn_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mi(horn, horn_m, gear, Vector3(c.x, c.y, mouth_z - 0.07), Vector3(-PI * 0.5, 0, 0))
	# 喇叭口邊緣的橡膠圈（會發光，越吸越亮）
	vac_ring_mat = StandardMaterial3D.new()
	vac_ring_mat.albedo_color = Color(0.1, 0.08, 0.06)
	vac_ring_mat.emission_enabled = true
	vac_ring_mat.emission = Color(1.0, 0.55, 0.2)
	vac_ring_mat.emission_energy_multiplier = 0.2
	var lip := TorusMesh.new()
	lip.inner_radius = 0.1
	lip.outer_radius = 0.125
	lip.rings = 24
	lip.ring_segments = 8
	_mi(lip, vac_ring_mat, gear, Vector3(c.x, c.y, mouth_z - 0.14), Vector3(PI * 0.5, 0, 0))
	# 裡面黑黑的，看得到扇葉在轉
	_mi(_cyl(0.034, 0.034, 0.01, 14), _black(), gear, Vector3(c.x, c.y, mouth_z + 0.01), Vector3(PI * 0.5, 0, 0))
	vac_fan = Node3D.new()
	vac_fan.position = Vector3(c.x, c.y, mouth_z - 0.01)
	gear.add_child(vac_fan)
	for k in 5:
		var b := _mi(_box(Vector3(0.012, 0.03, 0.004)), steel, vac_fan, Vector3.ZERO)
		b.rotation = Vector3(0, 0.5, k * TAU / 5.0)
		b.position = Vector3(cos(k * TAU / 5.0 + PI * 0.5), sin(k * TAU / 5.0 + PI * 0.5), 0) * 0.016
	vac_mouth_node = Node3D.new()
	vac_mouth_node.position = Vector3(c.x, c.y, mouth_z - 0.05)
	gear.add_child(vac_mouth_node)
	# 吸力的漩渦：從喇叭口往前張開的半透明錐體，紋路往吸嘴流
	var cone := CylinderMesh.new()
	cone.top_radius = 0.1
	cone.bottom_radius = 1.0
	cone.height = VAC_RANGE - 1.0
	cone.radial_segments = 24
	cone.cap_top = false
	cone.cap_bottom = false
	var cm := StandardMaterial3D.new()
	cm.albedo_texture = _streak_texture()
	cm.albedo_color = Color(0.95, 0.9, 0.8, 0.0)
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	cm.no_depth_test = false
	cm.uv1_scale = Vector3(3, 1, 1)
	cm.render_priority = 100
	cm.proximity_fade_enabled = true
	cm.proximity_fade_distance = 0.6
	cm.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	cm.distance_fade_min_distance = 6.0
	cm.distance_fade_max_distance = 0.8
	vac_cone = MeshInstance3D.new()
	vac_cone.mesh = cone
	vac_cone.material_override = cm
	vac_cone.position = Vector3(c.x, c.y + 0.05, mouth_z - 0.14 - cone.height * 0.5)
	vac_cone.rotation = Vector3(-PI * 0.5 + 0.16, 0, 0)   # 往下對著地上的雞
	vac_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vac_cone.visible = false
	gear.add_child(vac_cone)


# 通道的手：一隻灰黑、濕亮、太長的手，手指一直在慢慢動
func _build_claw_gear() -> void:
	var wet := StandardMaterial3D.new()
	wet.albedo_color = Color(0.06, 0.055, 0.06)
	wet.roughness = 0.15
	var palm := Node3D.new()
	palm.position = Vector3(0, -0.02, -0.04)
	palm.rotation = Vector3(-0.35, 0.25, 0)
	gear.add_child(palm)
	_mi(_sphere(0.075, 12), wet, palm, Vector3.ZERO, Vector3.ZERO, Vector3(1.15, 0.5, 1.4))
	_mi(_cyl(0.045, 0.06, 0.2, 10), wet, palm, Vector3(0, -0.01, 0.15), Vector3(PI * 0.5, 0, 0))   # 手腕
	for k in 5:
		var f := Node3D.new()
		var thumb := k == 4
		f.position = Vector3(-0.055 + k * 0.035, 0.0, -0.08) if not thumb else Vector3(0.08, -0.01, -0.01)
		f.rotation.y = 0.0 if not thumb else -0.9
		palm.add_child(f)
		var parent: Node3D = f
		var segs := [0.085, 0.075, 0.07] if not thumb else [0.06, 0.055]
		for s in segs.size():
			var j := Node3D.new()
			j.position = Vector3(0, 0, 0 if s == 0 else -segs[s - 1])
			j.rotation.x = 0.0 if s == 0 else 0.35
			parent.add_child(j)
			var r := 0.012 - s * 0.003
			_mi(_cyl(maxf(r - 0.003, 0.002), r, segs[s], 6), wet, j, Vector3(0, 0, -segs[s] * 0.5), Vector3(PI * 0.5, 0, 0))
			_mi(_sphere(r * 1.25, 6), wet, j, Vector3.ZERO)
			parent = j
		claw_fingers.append(f)


func _build_toolbar() -> void:
	toolbar = HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 8)
	toolbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(toolbar)
	heat_bar = ProgressBar.new()
	heat_bar.show_percentage = false
	heat_bar.size = Vector2(160, 10)
	heat_bar.max_value = 100.0
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.1, 0.06, 0.03, 0.7)
	bg.set_corner_radius_all(4)
	var fg := StyleBoxFlat.new()
	fg.bg_color = Color(1.0, 0.7, 0.2)
	fg.set_corner_radius_all(4)
	heat_bar.add_theme_stylebox_override("background", bg)
	heat_bar.add_theme_stylebox_override("fill", fg)
	heat_bar.visible = false
	heat_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(heat_bar)
	_refresh_toolbar()


func _refresh_toolbar() -> void:
	if toolbar == null:
		return
	for c in toolbar.get_children():
		c.queue_free()
	toolbar.visible = tools_owned() > 1
	for t in 4:
		if not tool_owned(t):
			continue
		var slot := PanelContainer.new()
		slot.add_theme_stylebox_override("panel", _ui_box("card_sel" if t == tool else "card", 20, 10))
		slot.custom_minimum_size = Vector2(116, 90)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 0)
		slot.add_child(vb)
		var ic := TextureRect.new()
		ic.texture = _tex("ui/icon_" + ["player", "net", "vac", "claw"][t])
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(42, 42)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(ic)
		var l := _ui_label(16, UI_BROWN, true)
		l.text = "%d %s" % [t + 1, TOOL_NAMES[t]]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(l)
		toolbar.add_child(slot)


func _tool_prompt() -> String:
	if held != null and not held_naked and not bundle_open:
		return ""
	# 三樓、四樓：面前沒有抓得動的雞時，別讓工具的說明跟規則打架
	if tool in [1, 2] and not bundle_open and (on_watch_floor() or on_gaze_floor()):
		var fw := -cam.global_basis.z
		fw.y = 0.0
		if _chickens_in(player.global_position, fw.normalized(), NET_RANGE if tool == 1 else VAC_RANGE, 0.62, 1, true).is_empty():
			return "牠們在裝死，撈不動。轉過身，等牠們動起來" if on_watch_floor() else "前面的雞都看著你，撈不動。繞到牠們背後"
	var space := basket_space()
	match tool:
		1:
			if space <= 0:
				return ""
			return "[左鍵] 揮網：前面的雞一次撈起來（最多 %d 隻）%s" % [mini(NET_N[net_lv], space), "" if tool_cd <= 0.0 else "…"]
		2:
			if vac_locked:
				return "吸雞機過熱，冷卻中…"
			if space <= 0 and not bundle_open:
				return ""
			if bundle_open:
				return "吸進來 %d 隻（放開左鍵就可以開始拔毛）" % held_n
			return "[按住左鍵] 吸雞：靠近雞群一直吸，毛會被扯掉大半（最多 %d 隻，會過熱）" % mini(VAC_CAP[vac_lv], space)
		3:
			if space <= 0:
				return ""
			if tool_cd > 0.0:
				return "通道的手縮回去了（%.0f 秒）" % ceilf(tool_cd)
			if on_watch_floor() or on_gaze_floor():
				return "[左鍵] 叫通道的手：這層的規則管不到它（最多 %d 隻）" % mini(CLAW_N[claw_lv], space)
			return "[左鍵] 叫通道的手：抓你看著的地方附近的雞（最多 %d 隻）" % mini(CLAW_N[claw_lv], space)
	return ""


func autograb_ok() -> bool:
	return pluck_lv >= AUTOGRAB_NEED_PLUCK and basket_lv >= AUTOGRAB_NEED_BASKET


# 連續抓雞：玩家附近最近的一隻普通雞（特殊雞不算，要自己點）
func _autograb_target() -> Chicken:
	var r: float = AUTOGRAB_RANGE[autograb_lv]
	var best: Chicken = null
	var best_d := r * r
	var pp := player.global_position
	for ch in chickens:
		if ch.special != "" or not unlocked[ch.zone]:
			continue
		if ch.zone == GAZE_ZONE and gaze_sees_player(ch.node.global_position):
			continue
		var d := ch.node.global_position - pp
		if absf(d.y) > 1.5:
			continue
		var dd := d.x * d.x + d.z * d.z
		if dd < best_d:
			best_d = dd
			best = ch
	return best


func grab(target: Chicken = null) -> bool:
	if (held != null and not held_naked) or basket >= basket_size() or remaining <= 0:
		return false
	var ch := target if target != null else _aimed_chicken()
	if ch == null:
		var f := _aimed_flock()
		if f.x < 0:
			return false
		ch = _promote_flock(f)
	# 手上那隻光溜溜的先塞進背簍
	if held != null:
		var old := held
		held = null
		held_naked = false
		var t0 := create_tween()
		t0.tween_property(old, "position", old.position + Vector3(0.3, -0.5, 0.3), 0.2)
		t0.tween_callback(old.queue_free)
	held_special = ch.special
	var breed := ch.node.breed
	held_zone = ch.zone
	held_n = 1
	bundle_k = 0.0
	_remove_real(ch)
	pool[ch.zone] -= 1
	sfx("squawk", 2.0, 0.06)
	var m := 0 if held_special != "" else maxi(ch.mut, mut_due())
	held_extra_muts = []
	bit = false
	held = _make_chicken(false, m, breed)
	held.play("held")
	if held_special != "":
		_style_special(held, held_special)
	held.scale = Vector3.ONE * 0.55
	held.position = HELD_POS      # 稍微拿高一點，看得到兩隻腳在踢
	held.rotation = Vector3(0.15, PI * 0.62, 0.25)
	tool_holder.add_child(held)
	pluck_progress = 0
	swing_t = 1.0
	_counts_changed()
	return true


func pluck() -> void:
	if held == null or held_naked or bundle_open:
		return
	pluck_progress += 1
	if held_mut() == 4:
		pluck_progress += 1      # 她自己也動手拔
		_her_help()
	sfx("pluck_%d" % (rng.randi() % 4), 2.0, 0.12)
	if rng.randf() < 0.3:
		sfx("buk_%d" % (rng.randi() % 3), -5.0, 0.1)
	swing_t = 0.6
	_feather_burst(held.global_position, (10 + 4 * pluck_lv) * mini(held_n, 4), held.main_color)
	# 羽毛一塊一塊掉，露出底下的皮膚；每拔一下整隻縮起來叫
	if held_mut() == 3 and not bit and pluck_progress * 2 >= clicks_needed():
		_grab_back()
	var f: float = maxf(0.0, 1.0 - float(pluck_progress) / clicks_needed())
	held.set_pluck(1.0 - f)
	held.once("pluck")
	if held_mut() == 2 and not bit and pluck_progress * 2 >= clicks_needed():
		_bite()
	if pluck_progress >= clicks_needed():
		# 拔光了：光溜溜的雞繼續拿在手上，背簍變大以後抓下一隻時才塞進背簍
		held.set_plucked()
		held.play("dangle")
		sfx("pluck_done", -1.0, 0.04)
		if held_special != "":
			basket_specials.append(held_special)
			held_special = ""
		held_naked = true
		basket_counts()
		basket += held_n
		for m in [held.mut] + held_extra_muts:
			if m > 0:
				basket_muts[m - 1] += 1
		var ex: Node3D = held.get_node_or_null("Extras")
		if ex:
			for c in ex.get_children():
				c.set_plucked()
				c.play("dangle")
		var t := create_tween()
		t.tween_property(held, "scale", Vector3(0.62, 0.45, 0.62), 0.08)
		t.tween_property(held, "scale", Vector3.ONE * 0.55, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		if held_mut() > 0:
			_reveal_mut()


# 送出去了：手上那隻光溜溜的雞自己飛過去（不再另外變出一隻）
# 回傳 true 表示手上那隻已經算進飛過去的雞裡
func _drop_held(dest: Vector3) -> bool:
	if held == null or not held_naked:
		return false
	var h := held
	held = null
	held_naked = false
	h.reparent(self)
	var t := create_tween()
	t.tween_property(h, "global_position", dest, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(h, "scale", Vector3.ONE * 0.35, 0.45)
	t.tween_callback(h.queue_free)
	return true


# ───────────────────────── 變異：羽毛底下先變，拔了毛才看得到
# 雞是地窖裡的外婆生的。餵得越多，她越想起自己是誰，新生的雞就越像她。
# 節奏照模擬：平常有賣有餵的玩家大約 8–13 分鐘遇到第 1 階段、20–23 分鐘遇到第 2 階段。
# 一隻都不餵也會遇到第 1 階段（抓滿 1,000 隻，約 20 分鐘），但很少，也不會再往下變。

const MUT_FED := [0, 50, 300, 1000, 3000]  # 餵到這個數量，開始出現第 1 到第 4 階段
const MUT_CAUGHT := 1000                  # 沒怎麼餵的玩家：抓到這個數量也會出現第 1 階段
# 餵到多少隻以後，新生的雞裡第 1 到第 4 階段各佔幾成。數字跟 tools/feed_sim.py 一樣
const MUT_SHARE := [
	[50, 0.18, 0.0, 0.0, 0.0], [300, 0.14, 0.14, 0.0, 0.0], [1000, 0.14, 0.09, 0.06, 0.0],
	[3000, 0.18, 0.11, 0.08, 0.03], [10000, 0.20, 0.14, 0.12, 0.06], [30000, 0.20, 0.17, 0.17, 0.11],
]
const MUT_CHANCE_UNFED := 0.06
const MUT_STARE_RANGE := 5.0
const MUT_LINES := [
	["", ""],
	["肚皮上有一條縫。不像傷口，比較像閉著的眼睛。", "外婆的筆記：不要一直看肚子。"],
	["那條縫睜開了。是人的眼睛，而且牠認得你。", "外婆的筆記：餵越多，越像她。"],
	["牠有手。兩隻手放在肚子上，像在等開飯。", "外婆的筆記：長了手的，會把毛搶回去。"],
	["肚皮上是外婆的臉。她看了你很久，在想你是誰。", "筆記的最後一頁：每一隻都是我。"],
]
# 之後每次拔出第 4 階段，她說一句
const HER_SAYS := ["「你瘦了。」", "「天都黑了，還在做事。」", "「我記得你的手。」", "「不要賣掉我。」", "「雞夠不夠吃？」", "「你小時候也很會抓雞。」"]
const FOLLOW_RANGE := 9.0                 # 長手的會慢慢走過來，停在你旁邊
const FOLLOW_STOP := 1.5
const HELD_POS := Vector3(-0.05, 0.02, -0.1)
const HELD_LOOK := Vector3(-0.21, 0.15, 0.09)       # 第一次拔出來：舉到眼前
const HELD_FACE := Vector3(0.15, PI, 0.0)
var mut_seen := 0                         # 玩家親手拔出來過的最高階段
var held_extra_muts: Array = []           # 這一批裡，拿在後面那幾隻的階段
var bit := false                          # 手上這隻已經咬過了
var reveal_t := 0.0                       # 正在看拔出來的東西（這段時間不自動抓下一隻）
var _bite_told := false
var _grab_told := false
var _help_told := false
var _sold_her := false                    # 第一次把有臉的賣給加工機
var her_say := 0


# 現在最深會出現第幾階段
func mut_stage() -> int:
	for m in range(MUT_FED.size() - 1, 0, -1):
		if fed >= MUT_FED[m]:
			return m
	return 1 if TOTAL - remaining >= MUT_CAUGHT else 0


# 現在新生的雞裡，第 1 到第 4 階段各佔幾成
func mut_share() -> Array:
	if fed < MUT_FED[1]:
		return [MUT_CHANCE_UNFED if mut_stage() > 0 else 0.0, 0.0, 0.0, 0.0]
	var v: Array = MUT_SHARE[0]
	for row in MUT_SHARE:
		if fed >= row[0]:
			v = row
	return v.slice(1)


func roll_mut() -> int:
	var r := rng.randf()
	var c := mut_share()
	for i in c.size():
		r -= c[i]
		if r < 0.0:
			return i + 1
	return 0


# ───────────────────────── 餵洞的代價
# 正常的雞賣給加工機最好；變異的加工機嫌棄，通道反而付得多。
# 餵得越多，獎勵越多，但變異的也越多：賣不到好價錢，還會咬幫手、卡產線。
# 完全不餵，她會自己上來拿（hunger.gd）。平衡用 tools/feed_sim.py 確認。

const SELL_PAY := [1.0, 0.6, 0.25, 0.2, 0.1]     # 加工機付幾成：正常、第 1 到第 4 階段
const FEED_PAY := [0.7, 0.9, 1.1, 1.15, 1.3]     # 通道付幾成
const BITE_DRAG := 0.5                    # 長牙、長手和有臉的雞佔幾成，幫手和產線就慢下來它的一半


func pay_rate(into_chute: bool, m: int) -> float:
	return (FEED_PAY if into_chute else SELL_PAY)[m]


# 幫手和產線送的雞：照現在的比例算平均
func avg_pay(into_chute: bool) -> float:
	var c := mut_share()
	var normal := 1.0
	var v := 0.0
	for i in c.size():
		normal -= c[i]
		v += c[i] * pay_rate(into_chute, i + 1)
	return v + normal * pay_rate(into_chute, 0)


func bite_drag() -> float:
	var c := mut_share()
	return 1.0 - BITE_DRAG * (c[1] + c[2] + c[3])


# 背簍裡正常、第 1 到第 4 階段各幾隻
func basket_counts() -> Array:
	# 背簍裡的雞被叼走時，變異的數量跟著少，不會變回正常的
	var left := basket
	for i in range(basket_muts.size() - 1, -1, -1):
		basket_muts[i] = mini(basket_muts[i], left)
		left -= basket_muts[i]
	return [left] + basket_muts


# 這次要送的：全部，或分開送（加工機只收正常的、通道只收變異的）
func _batch(into_chute: bool, sorted: bool) -> Array:
	var c := basket_counts()
	if sorted:
		for i in c.size():
			if (i > 0) != into_chute:
				c[i] = 0
	return c


func batch_size(into_chute: bool, sorted := false) -> int:
	var n := 0
	for k in _batch(into_chute, sorted):
		n += k
	return n


func batch_value(into_chute: bool, sorted := false) -> float:
	var c := _batch(into_chute, sorted)
	var v := 0.0
	for i in c.size():
		v += c[i] * pay_rate(into_chute, i)
	return v * price()


func can_sort() -> bool:
	var c := basket_counts()
	return c[0] > 0 and c[0] < basket


func _take_batch(into_chute: bool, sorted: bool) -> void:
	var c := _batch(into_chute, sorted)
	if c[4] > 0 and not into_chute and not _sold_her:
		_sold_her = true
		show_text("機器裡有人叫了一聲你的名字。")
	for i in c.size():
		basket -= c[i]
		if i > 0:
			basket_muts[i - 1] -= c[i]


# 剛到新階段：下一隻親手抓的一定是，玩家不會因為運氣不好錯過。一次只前進一階段
func mut_due() -> int:
	return mut_seen + 1 if mut_stage() > mut_seen else 0


func held_mut() -> int:
	return held.mut if held != null else 0


func _bite() -> void:
	bit = true
	held.once("panic")
	sfx("squawk", 3.0, 0.1)
	swing_t = 1.6
	if not _bite_told and mut_seen < 2:
		_bite_told = true
		show_text("牠咬住你的手，不肯放。嘴裡有牙，是人的牙。")


# 長手的：拔到一半，把兩把毛搶回去貼好
func _grab_back() -> void:
	bit = true
	pluck_progress = maxi(0, pluck_progress - 2)
	held.once("panic")
	sfx("squawk", 1.0, 0.1)
	swing_t = 1.6
	if not _grab_told and mut_seen < 3:
		_grab_told = true
		show_text("牠把毛搶回去，自己貼好。")


# 有臉的：不掙扎，還幫你拔
func _her_help() -> void:
	if not _help_told and mut_seen < 4:
		_help_told = true
		show_text("牠沒有掙扎。牠自己也在拔，拔得比你快。")


# 拔光了才看到肚皮上的東西。第一次遇到會停下來讓你看清楚，之後只是一瞬間
func _reveal_mut() -> void:
	var m := held.mut
	var first := m > mut_seen
	reveal_t = 2.6 if first else 0.5
	if m == 2:
		var h := held
		h.belly_eye(false)
		var hid := h.get_instance_id()      # 記編號：等待時雞可能已經被收走
		get_tree().create_timer(0.9 if first else 0.25).timeout.connect(func() -> void:
			var hh := instance_from_id(hid) as ChickenModel
			if hh != null:
				hh.belly_eye(true)
				if first:
					sfx("stinger", -4.0, 0.0))
	if not first:
		if m == 4:
			show_text("外婆：" + HER_SAYS[her_say % HER_SAYS.size()])
			her_say += 1
		return
	mut_seen = m
	if m != 2:
		sfx("stinger", [0.0, -9.0, 0.0, -5.0, -2.0][m], 0.0)
	show_text("%s\n%s" % [MUT_LINES[m][0], MUT_LINES[m][1]])


# ───────────────────────── 特殊雞（只有玩家親手抓得到）
# 後期產線很快，但這幾種雞幫手和產線都碰不到，親手抓的獎勵比產線多。

const SPECIALS := {
	"gold": {"name": "金雞", "clicks": 10, "col": Color(1.0, 0.8, 0.25)},
	"scream": {"name": "尖叫雞", "clicks": 8, "col": Color(0.95, 0.55, 0.55)},
	"mud": {"name": "紅泥腳的雞", "clicks": 6, "col": Color(0.75, 0.25, 0.18)},
}

func clicks_needed() -> int:
	if held_special != "":
		return SPECIALS[held_special]["clicks"]
	var bite := 1 if held_mut() == 2 else 0        # 長牙的會咬住你的手，要多拔一下
	if held_n <= 1:
		return PLUCK_CLICKS[pluck_lv] + bite
	return int(ceil(PLUCK_CLICKS[pluck_lv] * (1.0 + (held_n - 1) * bundle_k))) + bite


func _style_special(node: ChickenModel, kind: String) -> void:
	match kind:
		"gold":
			node.make_gold()
		"mud":
			node.make_muddy()
		"scream":
			node.set_colors(Color(0.98, 0.95, 0.95), Color(0.95, 0.86, 0.86), Color(1.0, 0.93, 0.93))
			node.scale = Vector3.ONE * 1.1


func _update_specials(delta: float) -> void:
	if finished or not unlocked[2]:
		return
	var alive := 0
	for ch in chickens.duplicate():
		if ch.special == "":
			continue
		alive += 1
		ch.life -= delta
		if ch.special == "scream":
			# 一直尖叫，聽聲音就找得到
			ch.speed = 1.8
			if _ok_throttle("scream%d" % ch.get_instance_id(), 2.2):
				sfx_at("squawk", ch.node.global_position + Vector3(0, 0.4, 0), 7.0, 0.08)
		if ch.life <= 0.0:
			show_text("%s跑回雞群裡了。" % SPECIALS[ch.special]["name"])
			chickens.erase(ch)
			ch.node.queue_free()
	if alive > 0:
		return
	special_cd -= delta
	if special_cd > 0.0:
		return
	special_cd = rng.randf_range(50.0, 80.0)
	var kinds := ["gold"]
	if unlocked[3]:
		kinds.append("scream")
	if event_i >= 5:
		kinds.append("mud")
	var kind: String = kinds[rng.randi() % kinds.size()]
	# 出現在打開的區裡最裡面、還有雞的那一區
	var zone := -1
	for k in range(ZONE_POOL.size() - 1, 0, -1):
		if unlocked[k] and pool[k] > 1:
			zone = k
			break
	if zone < 0:
		return
	spawn_special(kind, zone)


func spawn_special(kind: String, zone: int) -> void:
	_spawn_chicken(zone, false)
	var ch: Chicken = chickens.back()
	ch.special = kind
	ch.life = 100.0
	_style_special(ch.node, kind)
	var mk := Label3D.new()
	mk.text = "★ " + SPECIALS[kind]["name"]
	mk.font_size = 40
	mk.pixel_size = 0.004
	mk.modulate = SPECIALS[kind]["col"]
	mk.outline_size = 9
	mk.outline_modulate = Color(0.2, 0.1, 0.04)
	mk.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mk.no_depth_test = true
	mk.render_priority = 120
	mk.outline_render_priority = 119
	mk.position = Vector3(0, 0.95, 0)
	ch.node.add_child(mk)
	if kind == "gold":
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.8, 0.3)
		l.light_energy = 1.5
		l.omni_range = 2.2
		l.position = Vector3(0, 0.5, 0)
		ch.node.add_child(l)
	var why := {"gold": "賣掉換一大筆錢", "scream": "送出去後幫手和產線兩倍速 30 秒", "mud": "丟進通道算 200 隻投餵"}
	show_text("%s出現了一隻%s！只有你親手抓得到（%s）。" % [ZONE_NAMES[zone], SPECIALS[kind]["name"], why[kind]])
	sfx("reward", -8.0, 0.0)


# 送出時，背簍裡的特殊雞各自給獎勵
func _cash_specials(into_chute: bool) -> void:
	for kind in basket_specials:
		match kind:
			"gold":
				if into_chute:
					fed += 100
					show_text("通道吞下了金雞。（投餵 +100）")
					_check_boons()
				else:
					# 至少 50 隻的錢，或產線＋幫手一分鐘賺的錢，取大的
					var per_min := (auto_rate() + helpers * 0.3) * price() * 60.0
					var bonus := maxf(50.0 * price(), per_min)
					earn(bonus)
					_popup(MACHINE_POS + Vector3(0, 3.2, 0), bonus, false)
					show_text("金雞！加工機多給了 $%s" % fmt(bonus))
				sfx("reward", -2.0, 0.0)
			"scream":
				frenzy_t = 30.0
				show_text("尖叫雞安靜了。幫手和產線 30 秒兩倍速！")
				if banner:
					show_banner("兩倍速 30 秒！", "幫手和產線都變快了")
				sfx("reward", -2.0, 0.0)
			"mud":
				if into_chute:
					fed += 200
					show_text("通道很滿意。（投餵 +200）")
					_check_boons()
					sfx_at("chute_feed", CHUTE_POS, 4.0, 0.0)
				else:
					var b2 := 10.0 * price()
					earn(b2)
					show_text("紅泥腳的雞賣了 $%s。牠的腳洗不乾淨。" % fmt(b2))
	basket_specials.clear()


func _feather_burst_red(p: Vector3) -> void:
	_feather_burst(p, 40)
	var fx: CPUParticles3D = get_child(get_child_count() - 1)
	fx.material_override.albedo_color = Color(0.55, 0.05, 0.04)
	fx.initial_velocity_max = 3.0


# 一片小羽毛：葉子形狀，中間有一條羽軸的摺痕
static var _feather_shape: ArrayMesh
func _feather_mesh() -> ArrayMesh:
	if _feather_shape == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rows := [Vector2(0.0012, -0.036), Vector2(0.0016, -0.022), Vector2(0.0075, -0.01), Vector2(0.0095, 0.008), Vector2(0.006, 0.024), Vector2(0.0, 0.034)]
		for i in rows.size() - 1:
			var a: Vector2 = rows[i]
			var b: Vector2 = rows[i + 1]
			for s in [-1.0, 1.0]:
				for v in [Vector3(0, a.y, 0.0008), Vector3(s * a.x, a.y, 0), Vector3(s * b.x, b.y, 0),
						Vector3(0, a.y, 0.0008), Vector3(s * b.x, b.y, 0), Vector3(0, b.y, 0.0008)]:
					st.add_vertex(v)
		st.generate_normals()
		_feather_shape = st.commit()
	return _feather_shape


func _feather_burst(p: Vector3, n: int, col := Color(0.92, 0.89, 0.82)) -> void:
	var fx := CPUParticles3D.new()
	fx.one_shot = true
	fx.amount = n
	fx.lifetime = 1.6
	fx.explosiveness = 0.9
	fx.mesh = _feather_mesh()
	fx.scale_amount_min = 0.7
	fx.scale_amount_max = 1.5
	fx.angle_max = 360.0
	var fm := StandardMaterial3D.new()
	fm.albedo_color = col
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	fx.material_override = fm
	fx.direction = Vector3(0, 1, 0)
	fx.spread = 180.0
	fx.initial_velocity_min = 0.6
	fx.initial_velocity_max = 1.8
	fx.gravity = Vector3(0, -0.9, 0)
	fx.damping_min = 1.5
	fx.damping_max = 3.0
	fx.angular_velocity_min = -300
	fx.angular_velocity_max = 300
	add_child(fx)
	fx.global_position = p
	fx.emitting = true
	get_tree().create_timer(2.5).timeout.connect(fx.queue_free)


func price() -> float:
	return pow(1.5, machine_lv) * price_mult


func _near(p: Vector3, r: float) -> bool:
	return Vector2(player.position.x - p.x, player.position.z - p.z).length() < r and player.position.y > -0.5


# sorted：只送正常的（加工機）或只送變異的（通道），其他的留在背簍
func deliver(into_chute: bool, sorted := false) -> void:
	var n := batch_size(into_chute, sorted)
	if n <= 0:
		return
	var value := batch_value(into_chute, sorted)
	_take_batch(into_chute, sorted)
	var dest := CHUTE_POS if into_chute else MACHINE_POS + Vector3(0, 1.8, 0)
	if not (sorted and into_chute):
		_cash_specials(into_chute)
	var extra := n - (1 if _hand_goes(into_chute, sorted) and _drop_held(dest) else 0)   # 手上那隻自己飛，背簍裡的才另外飛
	if into_chute:
		sfx_at("chute_feed", CHUTE_POS, 0.0, 0.05)
		_feed(n, value, true)
		_popup(CHUTE_POS + Vector3(0, 2.2, 0), value, false)
	else:
		sold += n
		earn(value)
		_popup(MACHINE_POS + Vector3(0, 2.2, 0), value, false)
		sfx_at("machine_sell", MACHINE_POS + Vector3(0, 1.2, 0), 0.0, 0.05)
		machine_busy_t = 3.0
		_check_sell_rewards()
	_fly_to(dest, extra)


# 分開送的時候，手上那隻是不是要送的那一種
func _hand_goes(into_chute: bool, sorted: bool) -> bool:
	return not sorted or basket <= 0 or (held_mut() > 0) == into_chute


# 放上傳輸帶（任何一格接上的都可以）：跟著傳輸帶走到加工機或通道
func deliver_belt(c: Vector3i, sorted := false) -> void:
	var pc: Dictionary = pieces[c]
	var into_chute: bool = pc["dest"] == "chute"
	var n := batch_size(into_chute, sorted)
	if n <= 0 or pc["dest"] == "":
		return
	var value := batch_value(into_chute, sorted)
	_take_batch(into_chute, sorted)
	if not (sorted and into_chute):
		_cash_specials(into_chute)
	var lag := 0.45 if _hand_goes(into_chute, sorted) and _drop_held(_piece_pos(c) + Vector3(0, BELT_H, 0)) else 0.0
	_settle(n, into_chute, _piece_pos(c) + Vector3(0, 1.4, 0), value, true)
	for k in mini(n, 6):
		_send_on_belt(pc, lag + k * 0.35)


# 幫手和產線送到的。mut 是那一隻的變異階段；-1 照現在的比例算平均。她在上面的時候會被搶走一些
func _pay(n: int, into_chute: bool, popup_at: Vector3, mut := -1) -> void:
	n -= hunger.steal(n)
	if n > 0:
		_settle(n, into_chute, popup_at, n * price() * (avg_pay(into_chute) if mut < 0 else pay_rate(into_chute, mut)))


func _settle(n: int, into_chute: bool, popup_at: Vector3, value: float, by_hand := false) -> void:
	if into_chute:
		if _ok_throttle("feed", 0.9):
			sfx_at("chute_feed", CHUTE_POS, -8.0, 0.08)
		_feed(n, value, by_hand)
	else:
		sold += n
		earn(value)
		_popup(popup_at, value, false)
		if _ok_throttle("sell", 0.45):
			sfx_at("coin", popup_at, -8.0, 0.08)
		_check_sell_rewards()


# 身邊最近的一格傳輸帶（沒有就回傳 null）
func _belt_near() -> Variant:
	var best = null
	var bd := 1.7
	var lv := cell_level(player.position.y)
	var pc := Vector3i(floori(player.position.x), lv, floori(player.position.z))
	for dx in range(-2, 3):
		for dz in range(-2, 3):
			var c := pc + Vector3i(dx, 0, dz)
			if not pieces.has(c):
				continue
			var p := _piece_pos(c)
			var d := Vector2(player.position.x - p.x, player.position.z - p.z).length()
			if d < bd:
				bd = d
				best = c
	return best


func _gate_near() -> int:
	for k in range(1, ZONE_POOL.size()):
		if gates[k] == null:
			continue
		var g: Vector3 = gates[k]["pos"]
		if Vector2(player.position.x - g.x, player.position.z - g.z).length() < 2.2 and absf(player.position.y - g.y) < 1.0:
			return k
	return 0


func _feed(n: int, value: float, by_hand := false) -> void:
	fed += n
	earn(value)
	hunger.sate(n, by_hand)
	_check_boons()


func _fly_to(dest: Vector3, n: int) -> void:
	for k in mini(n, 5):
		var c := _make_chicken(true, roll_mut())
		c.scale = Vector3.ONE * 0.8
		add_child(c)
		c.global_position = cam.global_position + (-cam.global_basis.z) * 0.6 + Vector3(0, -0.4, 0)
		var t := create_tween()
		t.tween_interval(k * 0.08)
		t.tween_property(c, "global_position", dest, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_callback(c.queue_free)


func basket_size() -> int:
	return BASKET_SIZES[basket_lv]


# ───────────────────────── 自動化

# 產線只拿得到有接上投入口的區（院子裡的雞要靠人抓）
func _reachable(k: int) -> bool:
	return k > 0 and unlocked[k] and not _zone_bins(k).is_empty()


func _zone_bins(k: int) -> Array:
	var out := []
	for b in bins:
		if b["zone"] == k and b["dest"] != "":
			out.append(b)
	return out


func auto_has_chickens() -> bool:
	for k in ZONE_POOL.size():
		if _reachable(k) and pool[k] > 0:
			return true
	return false


# 幫手和產線從接得到的地方拿雞，越裡面的先拿
func _auto_take(n: int) -> int:
	var got := 0
	for k in range(ZONE_POOL.size() - 1, -1, -1):
		if got >= n:
			break
		if not _reachable(k):
			continue
		var t := mini(n - got, pool[k])
		pool[k] -= t
		got += t
	return got


func auto_rate() -> float:
	if stare_t > 0.0:
		return 0.0
	var n := 0
	for k in range(1, ZONE_POOL.size()):
		if _reachable(k) and pool[k] > 0:
			n += _zone_bins(k).size()
	return per_bin_rate() * n


func _num(v: float) -> String:
	return ("%.1f" % v) if v < 10.0 and absf(v - roundf(v)) > 0.01 else fmt(v)


func per_bin_rate() -> float:
	return LINE_RATES[line_lv] * line_mult * bite_drag() * (2.0 if frenzy_t > 0.0 else 1.0)


func _run_automation(delta: float) -> void:
	frenzy_t = maxf(0.0, frenzy_t - delta)
	machine_cough = maxf(0.0, machine_cough - delta)
	chute_flare = maxf(0.0, chute_flare - delta * 0.3)
	var rate := per_bin_rate() if stare_t <= 0.0 and machine_cough <= 0.0 else 0.0
	var changed := false
	# 每個接好的投入口，從自己那一區拿
	for b in bins:
		var k: int = b["zone"]
		if b["dest"] == "" or k <= 0 or not unlocked[k] or pool[k] <= 0 or rate <= 0.0:
			b["take"] = 0.0
			continue
		b["take"] = b.get("take", 0.0) + rate * delta
		var n := mini(int(b["take"]), pool[k])
		if n <= 0:
			continue
		b["take"] -= n
		pool[k] -= n
		changed = true
		b["fx"] = b.get("fx", 0) + n
		_pay(n, b["dest"] == "chute", _piece_pos(b["cell"]) + Vector3(0, 1.4, 0))
		b["acc"] += n
	if changed:
		_counts_changed()
	# 牌子上的數字（每半秒更新）＋雞被吸進投入口的樣子（畫面上限制數量）
	bin_label_t -= delta
	for b in bins:
		if b.get("fx", 0) > 0:
			b["fx_cd"] = b.get("fx_cd", 0.0) - delta
			if b["fx_cd"] <= 0.0 and player.global_position.distance_to(_piece_pos(b["cell"])) < 40.0:
				b["fx_cd"] = 0.3
				b["fx"] = 0
				_bin_intake_fx(b)
		if bin_label_t <= 0.0:
			_bin_label(b)
	if bin_label_t <= 0.0:
		bin_label_t = 0.5
	_update_workers(delta)
	# 傳輸帶上的雞（畫面上最多同時幾十隻）
	for b in bins:
		if b["acc"] > 0 and belt_flow.size() < 60:
			var gap: float = b.get("cd", 0.0) - delta
			b["cd"] = gap
			if gap <= 0.0:
				b["cd"] = 0.45
				b["acc"] = maxi(0, b["acc"] - maxi(1, b["acc"] / 20))
				_send_on_belt(b, 0.0)
	_update_belt_flow(delta)


func _check_events() -> void:
	while event_i < EVENTS.size() and remaining <= EVENTS[event_i][0]:
		var e: Array = EVENTS[event_i]
		event_i += 1
		match e[1]:
			"vanish":
				var k := _deepest_with(337)
				pool[k] = maxi(0, pool[k] - 337)
			"grow":
				pool[ZONE_POOL.size() - 1] += 600   # 新來的雞出現在最上面那層
			"stare":
				stare_t = 6.0
			"turn":
				watch_t = 4.0
			"chute":
				chute_flare = 1.0
				sfx_at("chute_feed", CHUTE_POS, 4.0, 0.0)
			"dim":
				if not finished:
					var tw := create_tween()
					tw.tween_property(self, "daylight", 0.5, 1.2).set_trans(Tween.TRANS_SINE)
					tw.tween_interval(3.0)
					tw.tween_property(self, "daylight", 1.0, 2.5).set_trans(Tween.TRANS_SINE)
			"feathers":
				machine_cough = 3.0
				for q in 4:
					_feather_burst_red(MACHINE_POS + Vector3(0, 1.6, 0))
			"lights":
				house_lit = true
				house_light.visible = true
		show_text(e[2])
		sfx("stinger", -2.0, 0.0)
		var tot := 0
		for v in pool:
			tot += v
		remaining = tot
		_refill_real()
	if remaining <= 0 and not finished:
		_finish()


func _deepest_with(n: int) -> int:
	for k in range(ZONE_POOL.size() - 1, -1, -1):
		if pool[k] >= maxi(n, 1):
			return k
	return 0


var boon_owed: Array = []    # 寄放著的獎勵（BOONS 的索引）


func _check_boons() -> void:
	while boon_i < BOONS.size() and fed >= BOONS[boon_i][0]:
		var b: Array = BOONS[boon_i]
		boon_i += 1
		if b[1] in BELT_BOONS and not belts_ok():
			boon_owed.append(boon_i - 1)
			show_text("通道收下了。（投餵獎勵先寄放著，之後才用得到）")
			sfx("reward", -6.0, 0.0)
			continue
		_grant_boon(b)


func _grant_owed_boons() -> void:
	var owed := boon_owed.duplicate()
	boon_owed.clear()
	for i in owed:
		_grant_boon(BOONS[int(i)])


func _grant_boon(b: Array) -> void:
		var v: float = b[2]
		match b[1]:
			"pluck_up":
				if not buy("pluck", true):
					price_mult *= 1.05
			"price":
				price_mult *= 1.0 + v
			"line":
				line_mult *= 1.0 + v
			"speed":
				helper_mult *= 1.0 + v
			"helper":
				if helpers < HELPER_SLOTS.size():
					_add_worker(HELPER_SLOTS[helpers])
					helpers += 1
			"stock":
				stock[P_STRAIGHT] += int(v)
			"stock_bin":
				stock[P_BIN] += int(v)
			"stock_kit":
				stock[P_STRAIGHT] += int(v)
				stock[P_BIN] += 2
			"stock_lift":
				stock[P_LIFT] += int(v)
			"calm":
				calm = true
			"claw":
				_give_claw()
		var lab := boon_label(b)
		var flav: String = b[4] if lab == b[3] else "倉庫裡多了一些看不懂用途的東西。"
		show_text("%s（投餵獎勵：%s）" % [flav, lab])
		sfx("reward", -3.0, 0.0)
		if banner and not shots_mode:
			show_banner("投餵獎勵：" + lab, flav)


# 還沒解鎖傳輸帶前，跟傳輸帶、產線有關的獎勵先不講清楚（不劇透還沒出現的系統）
func _boon_index(kind: String) -> int:
	for i in BOONS.size():
		if BOONS[i][1] == kind:
			return i
	return -1


func _give_claw() -> void:
	if claw_owned:
		return
	claw_owned = true
	_refresh_toolbar()
	if not loading:
		show_banner("新工具：通道的手", "按 4 拿出來，看著遠處的雞群點左鍵")
		sfx("stinger", -10.0, 0.0)


func boon_label(b: Array) -> String:
	if not belts_ok() and b[1] in BELT_BOONS:
		return "？？？（之後才用得到）"
	return b[3]


func belts_ok() -> bool:
	return unlocked.size() > 2 and unlocked[2]


# 右下角的操作說明：只列已經能用的
func help_text() -> String:
	var t := "WASD 移動・Shift 跑・空白鍵 跳・左鍵 抓（按住連續拔毛"
	if autograb_lv > 0:
		t += "，拔完自動抓下一隻"
	t += "）・E 送出"
	if tools_owned() > 1:
		t += "・1–4 或滾輪 換工具"
	if belts_ok():
		t += "・B 蓋傳輸帶"
	t += "・Tab 升級"
	if on_watch_floor():
		t = "三樓：雞只在你沒看牠們時動。背對牠們等一下，再轉身抓\n" + t
	elif on_gaze_floor():
		t = "四樓：看得到你的雞抓不起來。繞到牠們背後，朝紅色那個東西抓\n" + t
	return t


func _check_sell_rewards() -> void:
	while sell_i < SELL_REWARDS.size() and sold >= SELL_REWARDS[sell_i]:
		var bonus := sell_bonus(sell_i)
		sell_i += 1
		earn(bonus)
		_popup(MACHINE_POS + Vector3(0, 3.0, 0), bonus, false)
		show_text("出售獎勵：賣滿 %s 隻，加工機多給 $%s" % [_commas(SELL_REWARDS[sell_i - 1]), fmt(bonus)])
		sfx("reward", -3.0, 0.0)


func sell_bonus(i: int) -> float:
	return SELL_REWARDS[i] * price() * SELL_BONUS


func _finish() -> void:
	finished = true
	endings.lock()
	sfx("stinger", 0.0, 0.0)
	remaining = 0
	for k in pool.size():
		pool[k] = 0
	show_text("雞都抓完了。" + ("通道沒有聲音。" if endings.kind() == "home" else "通道還在叫。"))
	var t := create_tween()
	# 太陽一下子就沉下去了
	t.tween_property(self, "daylight", 0.35, 0.01 if shots_mode else 6.0).set_trans(Tween.TRANS_SINE)
	t.tween_interval(0.01 if shots_mode else 1.0)
	t.tween_callback(endings.begin)


func _break_chains() -> void:
	var t := create_tween()
	t.tween_property(self, "daylight", 0.0, 0.01 if shots_mode else 3.0)
	depth = MAX_DEPTH
	_open_cellar()
	show_text("地窖的鎖鏈斷了。")


# ───────────────────────── 帳本

func cost(id: String) -> float:
	match id:
		"pluck":
			return -1.0 if pluck_lv >= PLUCK_COST.size() else PLUCK_COST[pluck_lv]
		"basket":
			return -1.0 if basket_lv >= BASKET_COST.size() else BASKET_COST[basket_lv]
		"autograb":
			return -1.0 if autograb_lv >= AUTOGRAB_COST.size() else AUTOGRAB_COST[autograb_lv]
		"helper":
			return -1.0 if helpers >= HELPER_SLOTS.size() else HELPER_COST[helpers]
		"line":
			return -1.0 if line_lv >= 5 else [200.0, 2000.0, 20000.0, 200000.0, 2000000.0][line_lv]
		"machine":
			return 40.0 * pow(3.0, machine_lv)
		"route":
			return 0.0
		"worker":
			return -1.0 if worker_speed_lv >= 4 else WORKER_COST[worker_speed_lv]
		"net":
			return -1.0 if net_lv >= NET_COST.size() else NET_COST[net_lv]
		"vac":
			return -1.0 if vac_lv >= VAC_COST.size() else VAC_COST[vac_lv]
		"claw":
			return -1.0 if claw_lv >= CLAW_COST.size() else CLAW_COST[claw_lv]
	return -1.0


func buy(id: String, free := false) -> bool:
	var c := cost(id)
	if id == "line" and not free and not unlocked[2]:
		return false
	if id == "autograb" and not free and not autograb_ok():
		return false
	if id in ["net", "vac", "claw"] and not tool_owned(TOOL_IDS.find(id)):
		return false
	if c < 0 or (not free and money < c):
		if not free:
			sfx("ui_denied", -6.0, 0.0)
		return false

	if not free:
		money -= c
		sfx("ui_buy", -4.0, 0.02)
	var ag_before := autograb_ok()
	match id:
		"pluck":
			pluck_lv += 1
		"basket":
			basket_lv += 1
		"autograb":
			autograb_lv += 1
		"helper":
			_add_worker(HELPER_SLOTS[helpers])
			helpers += 1
		"line":
			line_lv += 1
		"machine":
			machine_lv += 1
		"route":
			change_feeders(1)
			return true
		"worker":
			worker_speed_lv += 1
		"net":
			net_lv += 1
		"vac":
			vac_lv += 1
		"claw":
			claw_lv += 1
	if not ag_before and autograb_ok() and not loading:
		show_banner("新升級：連續抓雞", "Tab → 玩家。按住左鍵，拔完自動抓下一隻")
		sfx("unlock", -6.0, 0.0)
	_refresh_ledger()
	return true


# ───────────────────────── 聲音
# 全部是 audio/make_audio.py 合成的（沒有外部素材）。三條匯流排：Master → Music、SFX。

const AUDIO_DIR := "res://farm/dread/audio/"
var _snd_cache := {}
var _p2d: Array[AudioStreamPlayer] = []
var _p3d: Array[AudioStreamPlayer3D] = []
var _p2d_i := 0
var _p3d_i := 0
var mus_day: AudioStreamPlayer
var mus_dark: AudioStreamPlayer
var amb_day: AudioStreamPlayer
var amb_dark: AudioStreamPlayer
var loop_machine: AudioStreamPlayer3D
var loop_chute: AudioStreamPlayer3D
var loop_heart: AudioStreamPlayer
var loop_flocks: Array = []
var hush := 0.0                       # 0 到 1：雞群（或幫手）一起停下來盯著看的那幾秒
const HEART_BEAT := 1.1               # loop_heart.ogg 一次心跳的秒數
var step_acc := 0.0
var cluck_cd := 0.0
var _throttle := {}


func _snd(snd_name: String) -> AudioStream:
	if _snd_cache.has(snd_name):
		return _snd_cache[snd_name]
	var st: AudioStream = null
	for ext in [".wav", ".ogg"]:
		var path: String = AUDIO_DIR + snd_name + ext
		if ResourceLoader.exists(path):
			st = load(path)
		elif FileAccess.file_exists(path):
			# 還沒被編輯器匯入時，直接讀檔
			var abs_path := ProjectSettings.globalize_path(path)
			st = AudioStreamWAV.load_from_file(abs_path) if ext == ".wav" else AudioStreamOggVorbis.load_from_file(abs_path)
		if st != null:
			break
	_snd_cache[snd_name] = st
	return st


func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, bus_name)
	AudioServer.set_bus_send(i, "Master")


func _loop_player(snd_name: String, bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	var st := _snd(snd_name)
	if st is AudioStreamOggVorbis:
		st.loop = true
	p.stream = st
	p.bus = bus
	p.volume_db = -80.0
	p.process_mode = Node.PROCESS_MODE_ALWAYS   # 暫停、選單時音樂照放
	add_child(p)
	p.play()
	return p


func _loop_3d(snd_name: String, pos: Vector3, unit: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	var st := _snd(snd_name)
	if st is AudioStreamOggVorbis:
		st = st.duplicate()
		st.loop = true
	p.stream = st
	p.bus = "SFX"
	p.unit_size = unit
	p.max_distance = 80.0
	p.volume_db = -80.0
	add_child(p)
	p.global_position = pos
	# 每條循環從不同的地方開始，疊起來才不會一模一樣
	p.play(rng.randf() * 4.0)
	return p


func _build_audio() -> void:
	_ensure_bus("Music")
	_ensure_bus("SFX")
	for i in 12:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_p2d.append(p)
	for i in 20:
		var p := AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.unit_size = 5.0
		p.max_distance = 60.0
		add_child(p)
		_p3d.append(p)
	mus_day = _loop_player("music_day", "Music")
	mus_dark = _loop_player("music_dark", "Music")
	amb_day = _loop_player("amb_day", "SFX")
	amb_dark = _loop_player("amb_dark", "SFX")
	loop_machine = _loop_3d("loop_machine", MACHINE_POS + Vector3(0, 1.2, 0), 4.0)
	loop_chute = _loop_3d("loop_chute", CHUTE_POS + Vector3(0, 0.3, 0), 3.0)
	loop_heart = _loop_player("loop_heart", "SFX")
	# 音效先讀進來，第一次播的時候才不會頓一下
	for fn in ["stinger", "reward", "unlock", "chute_feed", "coin", "machine_sell", "gate_open",
			"net_swing", "net_catch", "vac_start", "vac_stop", "vac_pop", "vac_overheat", "claw_rise", "claw_drag"]:
		_snd(fn)
	loop_flocks.append(null)
	for k in range(1, ZONE_POOL.size()):
		var r := zone_rect(k)
		# 雞群的聲音放在那一區靠玩家這邊（正面）
		var pos := Vector3(r.get_center().x, zone_y(k) + 1.0, r.end.y - minf(4.0, r.size.y * 0.3))
		loop_flocks.append(_loop_3d("loop_flock", pos, 7.0 if k == 1 else 9.0))


# 一般音效（不分位置，例如手上的動作、介面）
func sfx(snd_name: String, vol_db := 0.0, pitch_var := 0.06) -> void:
	if _p2d.is_empty() or loading:
		return
	var st := _snd(snd_name)
	if st == null:
		return
	var p := _p2d[_p2d_i]
	_p2d_i = (_p2d_i + 1) % _p2d.size()
	p.stream = st
	p.volume_db = vol_db
	p.pitch_scale = 1.0 + rng.randf_range(-pitch_var, pitch_var)
	p.play()


# 有位置的音效（雞叫、加工機、通道、門）
func sfx_at(snd_name: String, pos: Vector3, vol_db := 0.0, pitch_var := 0.06) -> void:
	if _p3d.is_empty() or loading:
		return
	var st := _snd(snd_name)
	if st == null:
		return
	var p := _p3d[_p3d_i]
	_p3d_i = (_p3d_i + 1) % _p3d.size()
	p.stream = st
	p.volume_db = vol_db
	p.pitch_scale = 1.0 + rng.randf_range(-pitch_var, pitch_var)
	p.global_position = pos
	p.play()


# 很頻繁的聲音（幫手、產線）限制一下次數，不然會吵成一團
func _ok_throttle(key: String, gap: float) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_throttle.get(key, -100.0)) < gap:
		return false
	_throttle[key] = now
	return true


func _vol(lin: float) -> float:
	return linear_to_db(maxf(lin, 0.0001))


# 循環的聲音都慢慢滑到目標音量，不會突然變大或突然不見
func _glide(p: Node, target: float, delta: float, rate := 0.35) -> void:
	var v: float = move_toward(p.get_meta("lin", 0.0), target, delta * rate)
	p.set_meta("lin", v)
	p.volume_db = _vol(v)


# 主選單：遊戲暫停著，由選單每格呼叫。跟遊戲裡是同一首歌，按開始之後直接接下去
func menu_audio(delta: float) -> void:
	if mus_day == null:
		return
	_glide(mus_day, 0.42, delta, 0.2)
	_glide(amb_day, 0.18, delta, 0.1)


# 雞群一起看過來：叫聲停掉，配樂變慢變低，換成心跳和低鳴，畫面跟著心跳縮一下
func _update_hush(delta: float) -> void:
	var on := watch_t > 0.0 or stare_t > 0.0
	if on and hush <= 0.0 and loop_heart != null:
		loop_heart.play(0.0)
	hush = move_toward(hush, 1.0 if on else 0.0, delta / (0.7 if on else 2.0))
	var turn := hush if watch_t > 0.0 or stare_t <= 0.0 else 0.0
	if on_watch_floor() or on_gaze_floor():
		turn = 0.0      # 三、四樓的雞有自己的規則
	flock_mat.set_shader_parameter("stare", turn)
	if not shots_mode:
		cam.fov = 68.0 - hush * (5.0 + heart_pulse() * 1.2)


# 現在這一下心跳有多強（跟著聲音走）
func heart_pulse() -> float:
	if hush <= 0.0 or loop_heart == null:
		return 0.0
	var t := fmod(loop_heart.get_playback_position(), HEART_BEAT)
	return exp(-t * 9.0) + 0.7 * (exp(-(t - 0.28) * 9.0) if t > 0.28 else 0.0)


func _update_audio(delta: float) -> void:
	if mus_day == null:
		return
	# 配樂：白天輕快的班鳩琴，越不對勁越安靜、越走音；天黑以後換成走音的音樂盒和低音
	var dark := clampf(maxf(smoothstep(0.55, 0.95, tension), 1.0 - daylight), 0.0, 1.0)
	if player.position.y < -1.0:
		dark = 1.0
	_glide(mus_day, (1.0 - dark) * 0.6 * (1.0 - 0.6 * hush), delta)
	mus_day.pitch_scale = (1.0 - 0.04 * smoothstep(0.3, 0.9, tension)) * (1.0 - 0.28 * hush)
	_glide(mus_dark, dark * 0.55, delta)
	mus_dark.pitch_scale = 1.0 - 0.15 * hush
	_glide(amb_day, (1.0 - dark) * 0.45 * (1.0 - 0.7 * hush), delta)
	_glide(amb_dark, dark * 0.4, delta)
	_glide(loop_heart, hush * 0.85, delta, 2.0)
	# 加工機：產線在跑才有聲音
	_glide(loop_machine, 0.3 if auto_rate() > 0.0 and remaining > 0 else 0.0, delta)
	# 通道：餵得越多，聲音越大、越低
	var hunger := minf(fed / 3000.0, 1.0)
	_glide(loop_chute, 0.12 + 0.6 * hunger, delta)
	loop_chute.pitch_scale = 1.0 - 0.15 * hunger
	# 雞群：跟著那一區剩下的數量變小聲（雞少了，就安靜了）
	for k in range(1, loop_flocks.size()):
		var f := float(pool[k]) / float(ZONE_POOL[k])
		_glide(loop_flocks[k], clampf(f, 0.0, 1.0) * 0.88 * (1.0 - 0.94 * hush), delta, 0.9 if hush > 0.0 else 0.35)
	# 院子裡的雞偶爾叫一聲
	cluck_cd -= delta
	if cluck_cd <= 0.0 and not chickens.is_empty() and stare_t <= 0.0 and watch_t <= 0.0:
		cluck_cd = rng.randf_range(0.25, 0.9)
		var ch: Chicken = chickens[rng.randi() % chickens.size()]
		if ch.node.global_position.distance_to(player.global_position) < 18.0:
			if rng.randf() < 0.65:
				sfx_at("buk_%d" % (rng.randi() % 3), ch.node.global_position + Vector3(0, 0.4, 0), -3.0, 0.1)
			else:
				sfx_at("cluck_%d" % (rng.randi() % 4), ch.node.global_position + Vector3(0, 0.4, 0), 0.0, 0.08)
	# 腳步：草地或泥土，雞寮裡是木板
	var v := Vector2(player.velocity.x, player.velocity.z).length()
	if player.is_on_floor() and v > 0.5:
		step_acc += v * delta
		var stride := 0.85 if v > 4.0 else 0.62
		if step_acc >= stride:
			step_acc = 0.0
			var wood := player.position.y > 0.5 or COOP.has_point(Vector2(player.position.x, player.position.z))
			sfx(("step_wood_%d" if wood else "step_grass_%d") % (rng.randi() % 4), -9.0, 0.08)
	else:
		step_acc = 0.5


func toggle_ledger() -> void:
	if building:
		set_building(false)
	super.toggle_ledger()
	sfx("ledger_open", -4.0)


# ───────────────────────── 升級帳本（木頭招牌＋卡片）

const UI_BROWN := Color(0.29, 0.15, 0.06)
const UI_BROWN_SOFT := Color(0.42, 0.26, 0.13)
const LEDGER_TABS := [
	["player", "玩家", ["pluck", "basket", "autograb"]],
	["helper", "幫手", ["helper", "worker", "route"]],
	["machine", "機械", ["machine", "line"]],
	["tools", "工具", ["net", "vac", "claw"]],
]
var ledger_tab := 0
var ledger_tab_btns := []
const LEDGER_MAX := {"pluck": 5, "basket": 5, "autograb": 3, "helper": 8, "worker": 4, "line": 5, "net": 5, "vac": 5, "claw": 5}
var ledger_money: Label
var build_bar: Control
var build_cards := []
var build_desc: Label
var build_tip: PanelContainer
var _bar_state := ""


func _ui_box(tex_name: String, margin: float, content: float) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = _tex("ui/" + tex_name)
	sb.set_texture_margin_all(margin)
	sb.set_content_margin_all(content)
	return sb


func _ui_label(size: int, col: Color, bold := false, outline := 0) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if bold:
		l.add_theme_font_override("font", load("res://fonts/NotoSansTC_900Black.ttf"))
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", Color(0.23, 0.12, 0.04))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _icon_slot(icon_name: String, sz: float) -> Control:
	var slot := TextureRect.new()
	slot.texture = _tex("ui/slot")
	slot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	slot.custom_minimum_size = Vector2(sz, sz)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := TextureRect.new()
	ic.texture = _tex("ui/icon_" + icon_name)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.position = Vector2(sz * 0.16, sz * 0.16)
	ic.size = Vector2(sz * 0.68, sz * 0.68)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(ic)
	return slot


func _set_btn_style(btn: Button, kind: String) -> void:
	if btn.get_meta("style", "") == kind:
		return
	btn.set_meta("style", kind)
	var n := _ui_box("btn_" + kind, 30, 6)
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("disabled", n)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var h := n.duplicate()
	h.modulate_color = Color(1.12, 1.12, 1.12)
	btn.add_theme_stylebox_override("hover", h)
	var pr := n.duplicate()
	pr.modulate_color = Color(0.85, 0.85, 0.85)
	btn.add_theme_stylebox_override("pressed", pr)


func _build_ledger() -> void:
	const W := 1180.0
	const H := 640.0
	ledger = Control.new()
	ledger.size = Vector2(W, H)
	ledger.custom_minimum_size = ledger.size
	hud.add_child(ledger)
	var bg := NinePatchRect.new()
	bg.texture = _tex("ui/panel")
	bg.patch_margin_left = 70
	bg.patch_margin_right = 70
	bg.patch_margin_top = 70
	bg.patch_margin_bottom = 70
	bg.position = Vector2(0, 56)
	bg.size = Vector2(W, H - 56)
	ledger.add_child(bg)
	# 綠色緞帶標題
	var rib := TextureRect.new()
	rib.texture = _tex("ui/ribbon")
	rib.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rib.size = Vector2(640, 133)
	rib.position = Vector2((W - 640) * 0.5, 0)
	rib.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ledger.add_child(rib)
	var title := _ui_label(46, Color(1, 0.98, 0.9), true, 12)
	title.text = "雞場升級"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size = Vector2(640, 80)
	title.position = Vector2(0, 14)
	rib.add_child(title)
	# 右上角的錢
	var mp := PanelContainer.new()
	mp.add_theme_stylebox_override("panel", _ui_box("btn_gold", 30, 8))
	mp.position = Vector2(W - 300, 92)
	mp.custom_minimum_size = Vector2(230, 56)
	ledger.add_child(mp)
	var mh := HBoxContainer.new()
	mh.add_theme_constant_override("separation", 8)
	mp.add_child(mh)
	var coin := TextureRect.new()
	coin.texture = _tex("ui/icon_coin")
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.custom_minimum_size = Vector2(40, 40)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mh.add_child(coin)
	ledger_money = _ui_label(28, Color(1, 1, 0.95), true, 8)
	mh.add_child(ledger_money)
	var hint := _ui_label(17, Color(1, 0.93, 0.8), false, 6)
	hint.text = "Tab 關閉　・　數字鍵 換分頁　・　卡片發亮＝買得起"
	hint.position = Vector2(80, 108)
	ledger.add_child(hint)
	# 分頁：玩家、幫手、機械
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 14)
	tabs.position = Vector2(64, 158)
	ledger.add_child(tabs)
	for t in LEDGER_TABS.size():
		var tb := Button.new()
		tb.custom_minimum_size = Vector2(200, 64)
		tb.add_theme_font_size_override("font_size", 24)
		tb.add_theme_font_override("font", load("res://fonts/NotoSansTC_900Black.ttf"))
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			tb.add_theme_color_override(c, Color(1, 1, 0.96))
		tb.add_theme_constant_override("outline_size", 8)
		tb.add_theme_color_override("font_outline_color", Color(0.2, 0.12, 0.05, 0.9))
		tb.add_theme_constant_override("icon_max_width", 44)
		tb.icon = _tex("ui/icon_" + LEDGER_TABS[t][0])
		tb.pressed.connect(_set_ledger_tab.bind(t))
		tabs.add_child(tb)
		ledger_tab_btns.append(tb)
	# 卡片：一頁最多 3 張
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 18)
	grid.position = Vector2(60, 250)
	ledger.add_child(grid)
	for id in ledger_ids:
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(340, 300)
		card.add_theme_stylebox_override("panel", _ui_box("card", 34, 18))
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		card.add_child(vb)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 10)
		vb.add_child(top)
		top.add_child(_icon_slot(id, 78))
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		top.add_child(tv)
		var name_l := _ui_label(21, UI_BROWN, true)
		name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tv.add_child(name_l)
		var lv_l := _ui_label(16, UI_BROWN_SOFT, true)
		tv.add_child(lv_l)
		var pips := HBoxContainer.new()
		pips.add_theme_constant_override("separation", 4)
		vb.add_child(pips)
		var delta_l := _ui_label(22, Color(0.12, 0.38, 0.1), true)
		vb.add_child(delta_l)
		var desc_l := _ui_label(15, UI_BROWN)
		desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_l.custom_minimum_size = Vector2(290, 60)
		desc_l.add_theme_font_size_override("font_size", 17)
		desc_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vb.add_child(desc_l)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 52)
		btn.add_theme_font_size_override("font_size", 22)
		btn.add_theme_font_override("font", load("res://fonts/NotoSansTC_900Black.ttf"))
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color"]:
			btn.add_theme_color_override(c, Color(1, 1, 0.96))
		btn.add_theme_constant_override("outline_size", 8)
		btn.add_theme_color_override("font_outline_color", Color(0.2, 0.12, 0.05, 0.9))
		btn.add_theme_constant_override("icon_max_width", 30)
		btn.icon = _tex("ui/icon_coin")
		btn.pressed.connect(buy.bind(id))
		var minus_btn: Button = null
		if id == "route":
			# 幫手分工：− 換回加工機、＋ 派去投餵
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 10)
			minus_btn = btn.duplicate()
			minus_btn.icon = null
			minus_btn.text = "－ 加工機"
			minus_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			minus_btn.pressed.connect(change_feeders.bind(-1))
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_child(minus_btn)
			hb.add_child(btn)
			vb.add_child(hb)
		else:
			vb.add_child(btn)
		grid.add_child(card)
		ledger_rows[id] = [name_l, desc_l, btn, pips, card, lv_l, delta_l, minus_btn]
	ledger.visible = false
	_set_ledger_tab(0)
	_build_build_bar()


func _set_ledger_tab(t: int) -> void:
	if ledger_tab != t:
		sfx("ui_click", -6.0, 0.05)
	ledger_tab = t
	for id in ledger_rows:
		ledger_rows[id][4].visible = id in LEDGER_TABS[t][2] and _card_shown(id)
	_refresh_ledger()


# 工具卡：還沒拿到的工具不出現（連分頁都藏起來，直到拿到第一個工具）
func _card_shown(id: String) -> bool:
	var ti := TOOL_IDS.find(id)
	return ti < 0 or tool_owned(ti)


func _pip(on: bool) -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(18, 18)
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(9)
	sb.bg_color = Color(0.45, 0.78, 0.3) if on else Color(0.83, 0.7, 0.52)
	sb.border_color = UI_BROWN
	sb.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _ledger_level(id: String) -> int:
	match id:
		"pluck": return pluck_lv
		"basket": return basket_lv
		"autograb": return autograb_lv
		"helper": return helpers
		"worker": return worker_speed_lv
		"line": return line_lv
		"machine": return machine_lv
		"net": return net_lv
		"vac": return vac_lv
		"claw": return claw_lv
	return -1


func _refresh_ledger() -> void:
	var info := {
		"pluck": ["手勁", "拔一隻雞要點幾下。越少下越快拔光。"],
		"basket": ["背簍", "一次能帶幾隻。拔光的那隻拿在手上，多的放背簍。"],
		"autograb": ["連續抓雞", ("按住左鍵：拔完一隻自動抓附近下一隻，背簍滿了才停。發光的特殊雞還是要自己點。" if autograb_ok() or autograb_lv > 0
			else "要先把手勁升到拔一隻 4 下、背簍升到第 %d 級（%d 隻）。現在：%d 下、%d 隻。" % [AUTOGRAB_NEED_BASKET, BASKET_SIZES[AUTOGRAB_NEED_BASKET], PLUCK_CLICKS[pluck_lv], basket_size()])],
		"helper": ["幫手", "會自己走去抓雞、拔毛、送去加工機。"],
		"worker": ["幫手的腳程", "幫手走路和拔毛的速度。"],
		"line": ["產線", ("每個接好的投入口，每秒自動把自己那一層的雞收上傳輸帶。只有投入口會收雞，傳輸帶和升降機只負責送，所以每層都要放一個。最多 %d 個。" % MAX_BINS) if belts_ok() else "雞寮一樓打開後解鎖。"],
		"machine": ["加工機", "每隻雞賣多少錢。丟進通道只拿三成，但有投餵獎勵。"],
		"route": ["幫手分工", "紅領巾的幫手送加工機賺錢，紫領巾的去通道投餵拿獎勵。新雇的幫手先送加工機。"],
		"net": ["撈網", "按 2 拿出來。揮一下撈起前面好幾隻，一起拔毛（比一隻一隻拔快）。升級：撈更多隻、一起拔更省力。"],
		"vac": ["吸雞機", "按 3 拿出來。按住左鍵，近處的雞一隻隻被吸進桶子，毛在桶子裡就被扯掉大半，一整批幾乎跟拔一隻一樣快。吸太久會過熱。適合：站在雞堆裡一直吸、不想狂點。"],
		"claw": ["通道的手", "按 4 拿出來。看著遠處的雞群點一下，地面裂開，一把抓走一大群拖回地底再送到你手上。三樓裝死的、四樓盯著你的都抓得到。代價：雞濕濕黏黏，要拔很久；每次要等它縮回去。用越多次，事情越奇怪。"],
	}
	var lv_max := {"pluck": PLUCK_CLICKS.size() - 1, "basket": BASKET_SIZES.size() - 1, "autograb": AUTOGRAB_RANGE.size() - 1, "helper": HELPER_SLOTS.size(),
		"worker": 4, "line": LINE_RATES.size() - 1, "machine": 999, "net": 5, "vac": 5, "claw": 5}
	# 現在 → 升級後（滿級時只寫現在）
	var now_next := {
		"pluck": ["%d 下" % PLUCK_CLICKS[pluck_lv], "%d 下" % PLUCK_CLICKS[mini(pluck_lv + 1, PLUCK_CLICKS.size() - 1)]],
		"basket": ["%d 隻" % basket_size(), "%d 隻" % BASKET_SIZES[mini(basket_lv + 1, BASKET_SIZES.size() - 1)]],
		"autograb": [("還沒有" if autograb_lv == 0 else "範圍 %.1f 公尺" % AUTOGRAB_RANGE[autograb_lv]),
			"範圍 %.1f 公尺" % AUTOGRAB_RANGE[mini(autograb_lv + 1, AUTOGRAB_RANGE.size() - 1)]],
		"helper": ["%d 人" % helpers, "%d 人" % (helpers + 1)],
		"worker": ["%.1f 公尺／秒" % worker_speed(), "%.1f 公尺／秒" % (2.6 * (1.0 + 0.35 * (worker_speed_lv + 1)) * helper_mult * bite_drag())],
		"line": ["每個投入口 %s 隻／秒" % _num(LINE_RATES[line_lv] * line_mult), "%s" % _num(LINE_RATES[mini(line_lv + 1, LINE_RATES.size() - 1)] * line_mult)],
		"machine": ["$%.2f" % price(), "$%.2f" % (price() * 1.5)],
		"route": ["加工機 %d 人　投餵 %d 人" % [workers.size() - feeders(), feeders()], ""],
		"net": ["一次 %d 隻" % NET_N[net_lv], "%d 隻" % NET_N[mini(net_lv + 1, 5)]],
		"vac": ["一次 %d 隻、%.1f 秒過熱" % [VAC_CAP[vac_lv], VAC_TIME[vac_lv]], "%d 隻、%.1f 秒" % [VAC_CAP[mini(vac_lv + 1, 5)], VAC_TIME[mini(vac_lv + 1, 5)]]],
		"claw": ["一次 %d 隻、等 %.1f 秒" % [CLAW_N[claw_lv], CLAW_CD[claw_lv]], "%d 隻、%.1f 秒" % [CLAW_N[mini(claw_lv + 1, 5)], CLAW_CD[mini(claw_lv + 1, 5)]]],
	}
	if ledger_money:
		ledger_money.text = fmt(money)
	for t in ledger_tab_btns.size():
		var any := false
		for id in LEDGER_TABS[t][2]:
			var c0 := cost(id)
			if id != "route" and c0 >= 0 and money >= c0 and not (id == "line" and not unlocked[2]) and not (id == "autograb" and not autograb_ok()) and _card_shown(id):
				any = true
		var tb: Button = ledger_tab_btns[t]
		tb.text = LEDGER_TABS[t][1] + ("  ＋" if any else "")
		if LEDGER_TABS[t][0] == "tools":
			tb.visible = tools_owned() > 1
		_set_btn_style(tb, "gold" if t == ledger_tab else "gray")
	for id in ledger_rows:
		var r: Array = ledger_rows[id]
		r[0].text = info[id][0]
		r[1].text = info[id][1]
		var nn: Array = now_next[id]
		if id == "route":
			r[6].text = nn[0]
		elif _ledger_level(id) >= lv_max.get(id, 999):
			r[6].text = "已滿：" + nn[0]
		else:
			r[6].text = "%s  →  %s" % nn
		var lv := _ledger_level(id)
		var mx: int = LEDGER_MAX.get(id, 0)
		r[5].text = ("Lv.%d" % lv) if (lv >= 0 and mx == 0) else (("%d / %d" % [lv, mx]) if mx > 0 else "")
		var pips: HBoxContainer = r[3]
		if pips.get_child_count() != mx or pips.get_meta("lv", -1) != lv:
			for ch in pips.get_children():
				ch.queue_free()
			for k in mx:
				pips.add_child(_pip(k < lv))
			pips.set_meta("lv", lv)
		var btn: Button = r[2]
		var c := cost(id)
		var can := false
		if id == "route":
			btn.text = "＋ 投餵"
			btn.icon = null
			btn.disabled = feeders() >= workers.size()
			_set_btn_style(btn, "gray" if btn.disabled else "gold")
			var bm: Button = r[7]
			bm.disabled = feeders() <= 0
			_set_btn_style(bm, "gray" if bm.disabled else "gold")
			can = true
		elif id == "line" and not unlocked[2]:
			# 產線要靠傳輸帶，雞寮一樓打開前買了也沒用，先鎖起來
			btn.text = "一樓打開後"
			btn.icon = null
			btn.disabled = true
			_set_btn_style(btn, "gray")
		elif id == "autograb" and not autograb_ok():
			btn.text = "還沒解鎖"
			btn.icon = null
			btn.disabled = true
			_set_btn_style(btn, "gray")
		elif c < 0:
			btn.text = "已滿"
			btn.icon = null
			btn.disabled = true
			_set_btn_style(btn, "gray")
		else:
			btn.text = fmt(c)
			btn.icon = _tex("ui/icon_coin")
			can = money >= c
			btn.disabled = not can
			_set_btn_style(btn, "green" if can else "gray")
		var card: PanelContainer = r[4]
		var want := "card_sel" if (can and id != "route") else "card"
		if card.get_meta("bg", "") != want:
			card.set_meta("bg", want)
			card.add_theme_stylebox_override("panel", _ui_box(want, 34, 18))


# ───────────────────────── 建造時下方的零件卡

const PIECE_ICONS := ["straight", "left", "right", "lift", "bin"]
const PIECE_SHORT := ["直的", "左彎", "右彎", "升降機", "投入口"]
const PIECE_HELP := [
	"直的：雞從後面（或兩側）進來，往綠色箭頭走。",
	"左彎：雞從黃色箭頭那邊（左側）進來，轉彎後往綠色箭頭走。",
	"右彎：雞從黃色箭頭那邊（右側）進來，轉彎後往綠色箭頭走。",
	"升降機：只負責把傳輸帶上的雞往下送一層，自己不會收雞。放在樓上的邊緣，下面那層接一格傳輸帶。",
	"投入口：唯一會自動收雞的零件。放在哪一層，就把那一層的雞吸進來送上傳輸帶（每層要各放一個）。每秒收幾隻看「產線」等級。最多 8 個；空了的那層拆下來搬過去就免費。",
]


func _build_build_bar() -> void:
	build_bar = Control.new()
	build_bar.size = Vector2(5 * 132 + 4 * 12, 230)
	build_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(build_bar)
	var tip := PanelContainer.new()
	tip.add_theme_stylebox_override("panel", _ui_box("card", 34, 14))
	tip.position = Vector2(-60, 0)
	tip.custom_minimum_size = Vector2(build_bar.size.x + 120, 60)
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	build_bar.add_child(tip)
	build_desc = _ui_label(18, UI_BROWN, true)
	build_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	build_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.add_child(build_desc)
	build_tip = tip
	for k in 5:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _ui_box("card", 34, 10))
		card.position = Vector2(k * 144, 76)
		card.size = Vector2(132, 150)
		card.custom_minimum_size = card.size
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		build_bar.add_child(card)
		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 0)
		card.add_child(vb)
		var ic := TextureRect.new()
		ic.texture = _tex("ui/icon_" + PIECE_ICONS[k])
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(64, 64)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(ic)
		var nl := _ui_label(18, UI_BROWN, true)
		nl.text = PIECE_SHORT[k]
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(nl)
		var cl := _ui_label(16, UI_BROWN_SOFT, true)
		cl.text = "$ " + fmt(PIECE_COST[k])
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(cl)
		var key := _ui_label(20, Color(1, 1, 0.95), true, 8)
		key.text = str(k + 1)
		key.position = Vector2(12, 4)
		card.add_child(key)
		build_cards.append([card, cl])
	build_bar.visible = false


# 說明有幾行就多高，往上長，不會被下面的零件卡蓋住
func _place_build_tip() -> void:
	build_tip.size.y = 0.0
	build_tip.position.y = 62.0 - build_tip.size.y


func _update_build_bar() -> void:
	if build_bar == null:
		return
	var vs := get_viewport().get_visible_rect().size
	build_bar.position = Vector2((vs.x - build_bar.size.x) * 0.5, vs.y - build_bar.size.y - 16)
	var st := "%s/%d/%s/%s/%d" % [building, build_kind, str(int(money)), str(stock), bin_count()]
	if st == _bar_state:
		return
	_bar_state = st
	build_bar.visible = building
	_place_build_tip.call_deferred()
	build_desc.text = PIECE_HELP[build_kind] + "\n只有投入口會自動收雞，傳輸帶和升降機只負責送（你和幫手也可以把雞放上去）。最後一格要對著加工機或通道，箭頭變綠才算接上。"
	for k in build_cards.size():
		var card: PanelContainer = build_cards[k][0]
		var sel := k == build_kind
		card.add_theme_stylebox_override("panel", _ui_box("card_sel" if sel else "card", 34, 10))
		card.scale = Vector2.ONE * (1.08 if sel else 1.0)
		card.pivot_offset = card.size * Vector2(0.5, 1.0)
		var cl: Label = build_cards[k][1]
		cl.text = ("倉庫 ×%d" % stock[k]) if stock[k] > 0 else "$ " + fmt(piece_cost(k))
		cl.add_theme_color_override("font_color", Color(0.15, 0.45, 0.12) if stock[k] > 0 else (UI_BROWN_SOFT if money >= piece_cost(k) else Color(0.75, 0.2, 0.12)))


# ───────────────────────── 每格

func _input(e: InputEvent) -> void:
	if ending:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= e.relative.x * mouse_sens
		pitch = clampf(pitch - e.relative.y * mouse_sens, -1.4, 1.3)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_TAB:
				toggle_ledger()
			KEY_E:
				if not building and not ledger.visible:
					interact()
			KEY_F:
				if not building and not ledger.visible:
					interact(true)
			KEY_B:
				if not ledger.visible:
					set_building(not building)
			KEY_R:
				if building:
					build_dir = (build_dir + 1) % 4
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				if building:
					build_kind = e.keycode - KEY_1
					_build_ghost()
				elif ledger.visible and e.keycode <= KEY_4:
					if e.keycode - KEY_1 < LEDGER_TABS.size() and ledger_tab_btns[e.keycode - KEY_1].visible:
						_set_ledger_tab(e.keycode - KEY_1)
				elif not ledger.visible and e.keycode <= KEY_4:
					set_tool(e.keycode - KEY_1)
			KEY_ESCAPE:
				if ledger.visible:
					toggle_ledger()
				elif building:
					set_building(false)
				elif menu != null:
					menu.open_pause()
				else:
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif e is InputEventMouseButton and e.pressed and not ledger.visible:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif building:
			match e.button_index:
				MOUSE_BUTTON_LEFT:
					var c = aim_cell()
					if c != null:
						place_piece(c, build_kind, build_dir)
				MOUSE_BUTTON_RIGHT:
					var c = aim_cell()
					if c != null:
						remove_piece(c)
				MOUSE_BUTTON_WHEEL_UP:
					build_kind = (build_kind + 4) % 5
					_build_ghost()
				MOUSE_BUTTON_WHEEL_DOWN:
					build_kind = (build_kind + 1) % 5
					_build_ghost()
		elif e.button_index == MOUSE_BUTTON_LEFT:
			use()
		elif e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and tools_owned() > 1:
			var dirv := -1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1
			var t := tool
			for i in 4:
				t = (t + dirv + 4) % 4
				if tool_owned(t):
					break
			set_tool(t)


func use() -> void:
	if held != null and not held_naked:
		if not bundle_open:
			pluck()
		return
	match tool:
		1: _swing_net()
		2: pass        # 吸雞機：按住左鍵，在 _process 裡吸
		3: _claw()
		_: grab()


# sorted：按 F，只送正常的或只送變異的
func interact(sorted := false) -> void:
	if sorted and not can_sort():
		return
	if (_near_heart() or endings.near_table()) and not ending:
		if not sorted:
			start_ending()
	elif basket > 0 and _belt_near() != null and pieces[_belt_near()]["dest"] != "":
		deliver_belt(_belt_near(), sorted)
	elif _near(MACHINE_POS, 3.0):
		deliver(false, sorted)
	elif _near(CHUTE_POS, 2.4):
		deliver(true, sorted)


# 送貨的提示：全部送多少錢；背簍裡有變異的，再寫分開送多少錢
func _deliver_prompt(verb: String, into_chute: bool) -> String:
	var s := "[E] %s（%d 隻，+$%s）" % [verb, basket, fmt(batch_value(into_chute))]
	if can_sort():
		s += "　[F] 只%s（%d 隻，+$%s）" % ["丟變異的" if into_chute else "賣正常的", batch_size(into_chute, true), fmt(batch_value(into_chute, true))]
	return s


func _prompt() -> String:
	if ending:
		return ""
	if _near_heart():
		return "" if endings.kind() == "eaten" else "[E] 握住她的手"
	if endings.near_table():
		return "[E] 坐下來"
	if player.position.y < -1.0:
		return ""
	if building:
		return _build_prompt()
	var nb = _belt_near()
	if basket > 0 and nb != null:
		if pieces[nb]["dest"] == "":
			return "這段傳輸帶沒接到加工機或通道（紅色箭頭）：最後一格要對著加工機"
		var ch: bool = pieces[nb]["dest"] == "chute"
		return _deliver_prompt("放上傳輸帶送去" + ("通道" if ch else "加工機"), ch)
	var g := _gate_near()
	if g > 0:
		return "鎖著：%s還剩 %s 隻，抓到剩 %s 隻就會打開" % [ZONE_NAMES[g - 1], _commas(pool[g - 1]), _commas(unlock_at(g - 1))]
	if basket > 0 and _near(MACHINE_POS, 3.0):
		return _deliver_prompt("送進加工機", false)
	if basket > 0 and _near(CHUTE_POS, 2.4):
		var nxt := ""
		if boon_i < BOONS.size():
			nxt = "　再 %s 隻：%s" % [_commas(BOONS[boon_i][0] - fed), boon_label(BOONS[boon_i])]
		return _deliver_prompt("丟進通道", true) + ("" if can_sort() else nxt)
	if finished and depth >= MAX_DEPTH and _near_cellar():
		return "往下走"
	if held != null and not held_naked and not bundle_open:
		var sp_name: String = (SPECIALS[held_special]["name"] + "　") if held_special != "" else ""
		var batch: String = ("　（這一批 %d 隻一起拔）" % held_n) if held_n > 1 else ""
		return "%s[左鍵] 拔毛  %d / %d%s" % [sp_name, pluck_progress, clicks_needed(), batch]
	if remaining > 0 and on_gaze_floor() and _aimed_chicken() == null and _aimed_flock().x < 0 \
			and (_aimed_flock(true).x == GAZE_ZONE or _aimed_chicken(true) != null):
		return "牠正看著你，抓不起來。繞到牠背後（離那個東西遠一點）"
	if remaining > 0 and on_watch_floor() and _aimed_chicken() == null and _aimed_flock(true).x == WATCH_ZONE:
		return "牠在裝死，抓不起來。轉過身，等牠動起來"
	if tool != 0 and remaining > 0 and _tool_prompt() != "":
		return _tool_prompt()
	if reveal_t > 0.6:
		return ""      # 讓你看清楚牠的肚皮，提示先不要擋住
	if remaining > 0 and basket >= basket_size():
		if basket_size() == 1:
			return "光溜溜的一隻！拿去加工機或通道（帳本裡把背簍升級，就能一次帶好幾隻）"
		var has_belt := false
		for c in pieces:
			if pieces[c]["dest"] != "":
				has_belt = true
				break
		return "背簍滿了，拿去加工機、通道或接上的傳輸帶" if has_belt else "背簍滿了，拿去加工機或通道"
	if remaining > 0 and can_grab_aimed():
		return "[左鍵] 抓"
	return ""


func _process(delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	_update_chickens(delta)
	_run_automation(delta)
	_animate_machine(delta)
	stare_t = maxf(0.0, stare_t - delta)

	# 按住左鍵：連續拔毛
	pluck_cd -= delta
	var lmb := not building and not ledger.visible and not ending and not shots_mode \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	lmb = lmb or shots_lmb
	tool_cd = maxf(0.0, tool_cd - delta)
	_update_vacuum(delta, lmb)
	if held != null and not held_naked and not bundle_open and lmb and pluck_cd <= 0.0:
		pluck_cd = 0.18
		pluck()
	# 連續抓雞：按住左鍵，手上沒有要拔的雞就自動抓附近下一隻（背簍滿了就停）
	autograb_cd -= delta
	if autograb_lv > 0 and tool == 0 and (held == null or held_naked) and basket < basket_size() and remaining > 0 \
			and reveal_t <= 0.0 and not building and not ledger.visible and not ending and not shots_mode and autograb_cd <= 0.0 \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		autograb_cd = 0.25
		var tgt := _autograb_target()
		if tgt != null and grab(tgt):
			pluck_cd = 0.3
	swing_t = maxf(0.0, swing_t - delta * 5.0)
	tool_holder.position = tool_rest_pos + Vector3(0, swing_t * 0.03, 0)
	tool_holder.rotation = tool_rest_rot + Vector3(0, 0, sin(swing_t * 20.0) * 0.15 * swing_t)
	viewmodel.position = Vector3(0, sin(now * 1.7) * 0.006, 0) if hand_bob else Vector3.ZERO
	play_time += delta
	# 光溜溜的雞在手上抖來抖去
	reveal_t = maxf(0.0, reveal_t - delta)
	if held != null and held_naked and held.mut > 0:
		# 變異的不抖。牠把肚皮轉過來對著你
		held.rotation = held.rotation.lerp(HELD_FACE, minf(1.0, delta * 6.0))
		held.position = held.position.lerp(HELD_LOOK if reveal_t > 0.6 else HELD_POS, minf(1.0, delta * 5.0))
	elif held != null and held_naked:
		held.rotation = Vector3(0.15 + sin(now * 7.0) * 0.08, PI * 0.62, 0.25 + sin(now * 9.0) * 0.18)

	prompt_label.text = _prompt()
	help_label.text = help_text()
	_layout_hud()
	_update_money_labels()
	_update_rewards_hud()
	var cur := 0
	for k in ZONE_POOL.size():
		if unlocked[k]:
			cur = k
	count_caption.text = ("完成　・　還有 %s 隻　・　%s剩 %s" % [_commas(remaining), ZONE_NAMES[cur], _commas(pool[cur])]) if remaining > 0 else endings.caption()
	var bc := basket_counts()
	basket_label.text = ("背簍  %d / %d%s" % [basket, basket_size(), ("（變異 %d）" % (bc[1] + bc[2])) if bc[1] + bc[2] > 0 else ""]) if (basket > 0 or held != null) else ""
	depth_label.text = ("通道  已餵 %s\n%s" % [_commas(fed), hunger.mood()]) if fed > 0 or hunger.hunger > 0.0 else ""
	hunger.update(delta)
	endings.update(delta)
	var r := auto_rate()
	if r > 0:
		rate_label.text += ("　" if rate_label.text != "" else "") + "每秒處理 %s 隻" % fmt(r)
	elif line_lv > 0 and remaining > 0 and stare_t <= 0.0:
		rate_label.text += ("　" if rate_label.text != "" else "") + "產線沒雞可拿：要有接上的投入口放在有雞的區域"
	flock_mat.set_shader_parameter("player_pos", player.global_position)
	_update_flock_detail()
	_restock_flock(delta)
	_update_ghost()
	_update_build_bar()
	_update_hush(delta)
	_update_audio(delta)
	_update_specials(delta)
	if ledger.visible:
		_refresh_ledger()

	# 抓得越多、餵得越多，越不對勁；外婆家的燈和地窖的光跟著進度
	var progress := 1.0 - float(remaining) / TOTAL
	if not finished:
		depth = clampi(int(progress * 5.0), 0, MAX_DEPTH - 1)
		if remaining <= 10000:
			depth = 4
	var target_t := clampf(0.1 + progress * 0.6 + minf(fed / 20000.0, 1.0) * 0.3, 0.0, 1.0)
	tension = target_t if shots_mode else move_toward(tension, target_t, delta * 0.05)
	chute_glow.light_energy = 0.4 + minf(fed / 5000.0, 1.0) * 1.2 + pow(maxf(0.0, sin(now * 3.2)), 8.0) * 0.6 + chute_flare * 6.0
	_apply_tension(now)


# 白天：藍天、太陽、幾乎沒有霧，煤油燈收起來，看起來就是一座普通的養雞場
func _apply_tension(now: float) -> void:
	super._apply_tension(now)
	# 她上來的時候天色變暗，但白天還是白天（低於 0.5 會整個換成夜晚的色調）
	var d: float = lerpf(daylight, minf(daylight, 0.58), hunger.dark)
	var night := 1.0 - d
	var sm: ProceduralSkyMaterial = env.sky.sky_material
	# 白天是秋天的午後：太陽低、金黃色，遠處有一點暖暖的霧，光從雞寮的板縫透進去
	sm.sky_top_color = Color(0.02, 0.025, 0.04).lerp(Color(0.4, 0.56, 0.78), d)
	sm.sky_horizon_color = Color(0.11, 0.12, 0.13).lerp(Color(0.96, 0.86, 0.7), d)
	sm.ground_horizon_color = Color(0.05, 0.055, 0.06).lerp(Color(0.62, 0.52, 0.4), d)
	sm.ground_bottom_color = Color(0.01, 0.01, 0.01).lerp(Color(0.25, 0.2, 0.15), d)
	env.ambient_light_color = Color(0.2, 0.23, 0.3).lerp(Color(0.62, 0.58, 0.6), d)
	env.tonemap_exposure = lerpf(1.5, 1.05, d)
	env.fog_light_color = env.fog_light_color.lerp(Color(0.95, 0.82, 0.62), d)
	env.fog_density = lerpf(0.03, 0.0035, d)
	env.fog_sky_affect = lerpf(0.85, 0.25, d)
	env.volumetric_fog_enabled = not low_quality
	env.volumetric_fog_density = lerpf(env.volumetric_fog_density, 0.0018, d)
	env.volumetric_fog_albedo = Color(0.55, 0.6, 0.62).lerp(Color(1.0, 0.9, 0.75), d)
	env.adjustment_saturation = lerpf(0.72, 1.12, d)
	env.adjustment_contrast = lerpf(1.08, 1.04, d)
	env.glow_intensity = lerpf(0.9, 0.55, d)
	env.glow_bloom = lerpf(0.05, 0.12, d)
	moon.light_color = moon.light_color.lerp(Color(1.0, 0.8, 0.56), d)
	moon.light_energy = lerpf(0.55, 2.9, d)
	moon.light_volumetric_fog_energy = lerpf(0.6, 3.0, d)
	moon.shadow_blur = lerpf(1.0, 1.8, d)
	moon.rotation_degrees = Vector3(lerpf(-38, -30, d), -35, 0)
	post_mat.set_shader_parameter("vignette", lerpf(0.9 + tension * 0.8, 0.45, d) + hush * (0.35 + heart_pulse() * 0.25))
	post_mat.set_shader_parameter("grain", lerpf(0.06 + tension * 0.03, 0.01, d))
	post_mat.set_shader_parameter("shadow_tint", Color(0.85, 0.95, 1.0).lerp(Color.WHITE, d))
	post_mat.set_shader_parameter("high_tint", Color(1.05, 1.0, 0.9).lerp(Color.WHITE, d))
	post_mat.set_shader_parameter("warmth", d)
	# 地窖裡換回原本的色調：AgX 會把母體的暗紅洗成粉紅；筆刷感也收一點，讓她看得清楚
	env.tonemap_mode = Environment.TONE_MAPPER_AGX if d > 0.5 else Environment.TONE_MAPPER_ACES
	post_mat.set_shader_parameter("paint", lerpf(0.35, 1.0, d) * paint_amount)
	lantern_light.get_parent().visible = d < 0.5
	# 手邊的補光是給晚上用的，白天留著會把手上的雞照到過曝
	for l in viewmodel.find_children("*", "OmniLight3D", false, false):
		if not l.has_meta("night_energy"):
			l.set_meta("night_energy", l.light_energy)
		l.light_energy = lerpf(l.get_meta("night_energy"), 0.0, d)
	for l in work_lights:
		l.light_energy = 1.8 * night
	for g in work_glass:
		g.emission_energy_multiplier = 2.5 * night
	machine_lamp.light_energy = lerpf(2.2, 0.4, d)
	house_light.visible = (house_light.visible and d < 0.5) or house_lit
	if d > 0.5:
		house_window.material_override.emission_energy_multiplier = 0.0
	chute_glow.light_energy *= lerpf(1.0, 0.25, d)
	cellar_glow.light_energy *= lerpf(1.0, 0.1, d)


func _commas(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out


func start_ending() -> void:
	if ending:
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	endings.play()
	if menu != null:
		menu.on_ending(endings.kind())
