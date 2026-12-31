# 餵洞的代價、她上來搶、三個結局
# godot --headless --path . -s res://farm/dread/tests/feeding_test.gd
extends SceneTree

var fails: Array[String] = []
var p


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails.append(what)


func _initialize() -> void:
	run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func fresh() -> void:
	if p != null:
		p.queue_free()
		await frames(2)
	p = load("res://farm/dread/chicken_proto.tscn").instantiate()
	root.add_child(p)
	await frames(3)


func fill(n: int, a: int, b: int) -> void:
	p.basket = n
	p.basket_muts = [a, b, 0, 0]


func near(a: float, b: float) -> bool:
	return absf(a - b) < 0.001 * maxf(1.0, absf(b))


func run() -> void:
	await fresh()
	# 價錢：正常、第 1、第 2 階段
	fill(10, 3, 2)
	check(near(p.batch_value(false), 5 + 3 * 0.6 + 2 * 0.25), "加工機：變異的付得少")
	check(near(p.batch_value(true), 5 * 0.7 + 3 * 0.9 + 2 * 1.1), "通道：變異的付得多")
	p.basket_muts = [1, 1, 2, 1]
	check(near(p.batch_value(false), 5 + 0.6 + 0.25 + 2 * 0.2 + 0.1) and near(p.batch_value(true), 3.5 + 0.9 + 1.1 + 2 * 1.15 + 1.3), "第 3、4 階段的價錢")
	fill(10, 3, 2)
	p.deliver(false, true)
	check(p.basket == 5 and p.sold == 5 and near(p.money, 5.0), "F 在加工機：只賣正常的 5 隻，變異的留著")
	check(not p.can_sort(), "背簍只剩變異的，沒有 F 可以按")
	fill(10, 3, 2)
	p.money = 0.0
	p.deliver(true, true)
	check(p.fed == 5 and p.basket == 5 and near(p.money, 3 * 0.9 + 2 * 1.1), "F 在通道：只丟變異的 5 隻")
	p.deliver(true)
	check(p.basket == 0 and p.fed == 10, "E：全部送出")
	# 變異多了：平均賣價下降、餵洞上升、幫手和產線變慢
	var last_sell := 2.0
	var last_feed := 0.0
	var last_drag := 2.0
	var ok := true
	for f in [0, 50, 300, 3000, 10000, 30000]:
		p.fed = f
		ok = ok and p.avg_pay(false) < last_sell and p.avg_pay(true) > last_feed and p.bite_drag() <= last_drag
		last_sell = p.avg_pay(false)
		last_feed = p.avg_pay(true)
		last_drag = p.bite_drag()
	check(ok, "餵得越多，賣價越低、餵洞越高、產線越慢")
	check(last_feed > last_sell, "餵很多以後，丟通道比賣掉划算（%.2f / %.2f）" % [last_feed, last_sell])
	# 飢餓
	p.fed = 0
	var h = p.hunger
	h.hunger = 0.99
	h.update(5.0)
	check(not h.active() and near(h.hunger, 0.99), "一開始抓不多，她不會餓")
	p.pool[5] -= 600
	p._counts_changed()
	h.update(5.0)
	check(h.active() and h.raids == 1, "太久沒餵，她上來了")
	var sold0: int = p.sold
	var fed0: int = p.fed
	p._pay(1000, false, Vector3.ZERO)
	check(h.taken == 700 and p.sold - sold0 == 300, "產線的貨被搶走七成（%d）" % h.taken)
	check(p.fed == fed0, "被搶的不算你餵的")
	var before: int = p.sold
	fill(4, 0, 0)
	p.deliver(false)
	check(p.sold - before == 4, "你親手送的不會被搶")
	var pool0: int = p.remaining
	h._grab_one()
	check(p.remaining == pool0 - 1, "你面前的雞被抓走一隻")
	p.basket_lv = 3
	p.line_lv = 5
	var more: int = h.more()
	fill(1, 0, 0)
	p.deliver(true)
	check(h.active() and h.more() == more - 1 and "再丟 %d 隻" % (more - 1) in p.note_label.text, "丟太少趕不走，會說還差幾隻（%s）" % p.note_label.text)
	fill(h.more(), 0, 0)
	p.deliver(true)
	check(not h.active(), "丟滿說好的數量就趕得走（一共 %d 隻，背簍 %d）" % [more, p.basket_size()])
	h.start_raid()
	fill(p.basket_size(), 0, 0)
	p.deliver(true)
	check(not h.active() and h.hunger <= 0.25, "丟一簍進通道，她就回去")
	h.hunger = 1.0
	h.update(0.1)
	for i in 400:
		h.update(0.1)
	check(not h.active(), "不理她，30 秒後也會自己回去")
	# 存檔
	fill(6, 2, 1)
	h.start_raid()
	var dr: Dictionary = JSON.parse_string(JSON.stringify(h.save()))
	h.raid_t = 0.0
	h.restore(dr)
	check(h.active() and near(h.raid_t, 30.0) and h.hunger == 1.0, "她在上面時存檔，讀檔後她還在")
	h.raid_t = 0.0
	h.hunger = 0.5
	h.taken = 1234
	var d: Dictionary = JSON.parse_string(JSON.stringify(p.save_data()))
	await fresh()
	p.apply_save(d)
	check(p.basket_counts() == [3, 2, 1, 0, 0] and near(p.hunger.hunger, 0.5) and p.hunger.taken == 1234, "存檔記得背簍裡的變異雞和她有多餓")
	d["basket_muts"] = [2, 1]
	await fresh()
	p.apply_save(d)
	check(p.basket_counts() == [3, 2, 1, 0, 0], "只有兩個階段的舊存檔讀得進來")
	d.erase("basket_muts")
	d.erase("her")
	await fresh()
	p.apply_save(d)
	check(p.basket_counts() == [6, 0, 0, 0, 0] and p.hunger.hunger == 0.0, "舊存檔讀得進來")
	# 結局：看餵了多少
	var e = p.endings
	var kinds := []
	for v in [[0, 100000], [999, 0], [1000, 99000], [34000, 66000], [35000, 65000], [90000, 0]]:
		p.fed = v[0]
		p.sold = v[1]
		kinds.append(e.kind())
	check(kinds == ["eaten", "eaten", "again", "again", "home", "home"], "三個結局的界線（%s）" % str(kinds))
	for k in [["eaten", 0, 90000, "沒有認出你"], ["again", 5000, 90000, "100,000"], ["home", 60000, 30000, "戴草帽的人"]]:
		await fresh()
		p.helpers = 3
		p.fed = k[1]
		p.sold = k[2]
		p.boon_i = p.BOONS.size()
		p.event_i = p.EVENTS.size()
		Engine.time_scale = 12.0
		p.pool.assign([0, 0, 0, 0, 0, 0])
		p._counts_changed()
		p._check_events()
		check(p.finished and p.endings.kind() == k[0], "%s：雞抓完了" % k[0])
		await create_timer(12.0).timeout
		if k[0] == "home":
			check(p.endings.table != null and not p.cellar_pit.visible, "飯桌擺好了，地窖沒有開")
			var t: Vector3 = p.endings.table.to_global(Vector3(0, 0, 1.8))
			p.debug_pose(t, 0.0, 0.0)
			await frames(2)
			check(p._prompt() == "[E] 坐下來", "走近飯桌可以坐下")
			p.interact()
		else:
			check(p.cellar_pit.visible, "地窖打開了")
			p.debug_pose(Vector3(2.0, -4.1, 1.2), PI * 0.5, 0.0)
			await frames(2)
			if k[0] == "eaten":
				check(p.ending, "走近就被抓住，不用按鍵")
			else:
				check(p._prompt() == "[E] 握住她的手", "握住她的手")
				p.interact()
		await create_timer(16.0).timeout
		check(p.ending and k[3] in p.end_label.text and p.endings.NAMES[k[0]] in p.end_label.text and p.fade.color.a > 0.99,
				"結局文字：%s" % p.end_label.text.replace("\n", "｜"))
		var menu := CanvasLayer.new()
		menu.set_script(load("res://farm/dread/chicken_menu.gd"))
		menu.game = p
		menu.start_fresh = true
		p.add_child(menu)
		menu._show(menu.end_box, true)
		await frames(3)
		var bottom: float = p.end_label.position.y + p.end_label.get_minimum_size().y
		check(bottom < menu.end_box.global_position.y - 20.0, "結局文字沒有被按鈕蓋住（%d < %d）" % [bottom, menu.end_box.global_position.y])
		Engine.time_scale = 1.0
	# 雞抓完以後，背簍裡剩下的不能再改變結局
	for k in [["again", 34990, 65000, true], ["home", 35010, 65000, false]]:
		await fresh()
		p.fed = k[1]
		p.sold = k[2]
		p.boon_i = p.BOONS.size()
		p.event_i = p.EVENTS.size()
		p.basket_lv = 5
		p.pool.assign([0, 0, 0, 0, 0, 0])
		p._counts_changed()
		p._check_events()
		fill(50, 0, 0)
		p.deliver(k[3])
		if not k[3]:
			p.sold += 100
		check(p.finished and p.endings.kind() == k[0], "抓完再%s，結局還是 %s" % ["餵" if k[3] else "賣", k[0]])
		var ds: Dictionary = JSON.parse_string(JSON.stringify(p.save_data()))
		await fresh()
		p.apply_save(ds)
		check(p.finished and p.endings.kind() == k[0], "讀檔後結局還是 %s" % k[0])
	# 帳本開著時不能送貨
	await fresh()
	fill(6, 2, 1)
	p.player.global_position = p.CHUTE_POS + Vector3(1.0, 0.1, 0)
	p.toggle_ledger()
	for key in [KEY_F, KEY_E]:
		var ev := InputEventKey.new()
		ev.keycode = key
		ev.pressed = true
		p._input(ev)
	check(p.ledger.visible and p.basket == 6, "帳本開著時按 E、F 不送貨")
	p.toggle_ledger()
	var ef := InputEventKey.new()
	ef.keycode = KEY_F
	ef.pressed = true
	p._input(ef)
	check(p.basket == 3, "關掉帳本後 F 可以用")
	print("RESULT ", "PASS" if fails.is_empty() else "FAIL")
	quit(0 if fails.is_empty() else 1)
