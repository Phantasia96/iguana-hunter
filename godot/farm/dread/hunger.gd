# 她餓了：太久沒餵，她會自己上來搶幫手和產線的貨。丟一簍進通道就能趕她回去。
# 由 chicken_proto.gd 建立。最多半簍就趕得走，畫面會寫還差幾隻。數字跟 tools/feed_sim.py 一樣，改了要一起改。
extends Node

const START_CAUGHT := 500       # 抓滿這個數量以後才會餓
const HUNGER_SEC := 240.0       # 完全沒餵，多久會上來
const RAID_SEC := 30.0
const RAID_TAKE := 0.7          # 她在上面的時候，幫手和產線的貨有幾成被拿走
const FEED_SEC := 30.0          # 餵相當於幾秒的產量就飽
const HAND_BASKET := 0.8        # 親手丟滿滿一簍，至少飽這麼多
const WARN := 0.75
const LINES := ["通道的蓋子掀開了。她自己上來拿雞。", "院子裡有手印。比上次多。", "她經過你旁邊的時候，停下來聞了一下。", "她數得比你快。"]

var g: Node                     # chicken_proto.gd
var hunger := 0.0
var raid_t := 0.0
var raids := 0
var taken := 0                  # 被她搶走的雞（不算你餵的）
var dark := 0.0                 # 她在上面時天色變暗（0 到 1）
var _warned := false
var _grab_cd := 0.0


func active() -> bool:
	return raid_t > 0.0


func need() -> float:
	return maxf(8.0, (g.auto_rate() + g.helpers * 0.3) * FEED_SEC)


# 餵了 n 隻。親手丟的照背簍滿不滿算，後期產量再大，一簍還是有用
func sate(n: int, by_hand := false) -> void:
	var v := n / need()
	if by_hand:
		v = maxf(v, HAND_BASKET * n / float(g.basket_size()))
	hunger = maxf(0.0, hunger - v)
	if hunger < WARN:
		_warned = false
	if active() and hunger <= 0.6:
		raid_t = 0.0
		hunger = minf(hunger, 0.25)
		g.show_text("她縮回去了。通道裡傳來咀嚼的聲音。")
		g.sfx_at("chute_feed", g.CHUTE_POS, 2.0, 0.0)
	elif active() and by_hand:
		g.show_text("不夠。她還在上面，再丟 %d 隻。" % more())


# 她在上面時，親手還要丟幾隻才趕得走
func more() -> int:
	return maxi(1, ceili((hunger - 0.6) / maxf(1.0 / need(), HAND_BASKET / float(g.basket_size())) - 0.001))


# 幫手和產線送出 n 隻時，有幾隻被她拿走
func steal(n: int) -> int:
	if not active():
		return 0
	var s := 0
	if n > 40:
		s = int(round(n * RAID_TAKE))
	else:
		for i in n:
			if g.rng.randf() < RAID_TAKE:
				s += 1
	taken += s
	return s


func start_raid() -> void:
	raid_t = RAID_SEC
	hunger = 1.0
	_grab_cd = 1.2
	g.show_banner("她上來拿雞了！", "幫手和產線的貨會被搶走，親手丟 %d 隻進通道，就能趕她回去" % more())
	g.show_text(LINES[raids % LINES.size()])
	g.sfx("stinger", -1.0, 0.0)
	g.chute_flare = 1.0
	raids += 1


func update(delta: float) -> void:
	dark = move_toward(dark, 1.0 if active() else 0.0, delta * 0.8)
	if g.finished or g.ending or g.remaining <= 0 or g.TOTAL - g.remaining < START_CAUGHT:
		raid_t = 0.0
		return
	if active():
		raid_t -= delta
		_grab_cd -= delta
		if _grab_cd <= 0.0:
			_grab_cd = 2.4
			_grab_one()
		if raid_t <= 0.0:
			raid_t = 0.0
			hunger = 0.25
			_warned = false
			g.show_text("蓋子自己關上了。她總共拿走了 %s 隻。" % g._commas(taken))
		return
	hunger += delta / HUNGER_SEC
	if hunger >= WARN and not _warned:
		_warned = true
		g.show_text("通道的蓋子在動。她餓了。（丟一簍進通道）")
		g.sfx_at("chute_feed", g.CHUTE_POS, 2.0, 0.0)
		g.chute_flare = 0.6
	if hunger >= 1.0:
		start_raid()


# 你面前的一隻雞被黑色的手抓進地裡
func _grab_one() -> void:
	var best = null
	var bd := 14.0
	var ahead: Vector3 = g.player.global_position - g.player.global_basis.z * 5.0
	for ch in g.chickens:
		if ch.special != "" or absf(ch.node.global_position.y - g.player.global_position.y) > 1.5:
			continue
		var d: float = ch.node.global_position.distance_to(ahead)
		if d < bd:
			bd = d
			best = ch
	if best == null:
		return
	var p: Vector3 = best.node.global_position
	g._claw_fx(p)
	g._feather_burst(p + Vector3(0, 0.4, 0), 12, best.node.main_color)
	g.sfx_at("squawk", p, 2.0, 0.1)
	g._remove_real(best)
	g.pool[best.zone] = maxi(0, g.pool[best.zone] - 1)
	taken += 1
	g._counts_changed()


# 畫面右上角那一行：她現在怎麼看你。也是結局的提示
func mood() -> String:
	if active():
		return "她上來了！再丟 %d 隻進通道" % more()
	if hunger >= WARN:
		return "她餓了"
	return {"eaten": "她不認得你", "again": "她好像認得你", "home": "她記得你的名字"}[g.endings.kind()]


func save() -> Dictionary:
	return {"hunger": hunger, "raids": raids, "taken": taken, "raid_t": raid_t}


func restore(d: Dictionary) -> void:
	raid_t = clampf(float(d.get("raid_t", 0.0)), 0.0, RAID_SEC)      # 存檔時她還在上面，讀檔後也還在
	hunger = clampf(float(d.get("hunger", 0.0)), 0.0, 1.0 if active() else 0.95)
	_grab_cd = 2.4
	raids = int(d.get("raids", 0))
	taken = int(d.get("taken", 0))
