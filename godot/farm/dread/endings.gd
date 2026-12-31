# 三個結局，看你餵了她多少。由 chicken_proto.gd 建立。
#   eaten 最後一隻：幾乎沒餵。她在地窖裡餓太久，把你當成雞
#   again 又十萬隻：有賣有餵。她想起一半，謝謝你，然後又生了一批
#   home  回家吃飯：大量餵。她完全想起來了，上來擺好飯桌；你戴上草帽，變成幫手
extends Node

const FED_MIN := 1000           # 餵不到這個數量 → eaten（也是拿到「通道的手」的數量）
const HOME_SHARE := 0.35        # 餵的佔（餵＋賣）這麼多 → home
const NAMES := {"eaten": "最後一隻", "again": "又十萬隻", "home": "回家吃飯"}
const ORDER := ["eaten", "again", "home"]

var g: Node
var table: Node3D               # home 的飯桌
var granny: Node3D
var guests: Array = []
var hat: Node3D
var locked := ""                # 雞抓完那一刻定下來的結局；之後再賣、再餵都不變


func lock() -> void:
	if locked == "":
		locked = kind()


func kind() -> String:
	if locked != "":
		return locked
	if g.fed < FED_MIN:
		return "eaten"
	return "home" if g.fed >= HOME_SHARE * (g.fed + g.sold) else "again"


# 雞抓完、天色暗下來之後
func begin() -> void:
	match kind():
		"home":
			_build_table()
			g.house_lit = true
			g.house_light.visible = true
			g.show_text("通道安靜了。院子裡的燈亮起來，外婆叫你吃飯。")
			g.sfx("reward", -6.0, 0.0)
		"eaten":
			g._break_chains()
			g.cellar_heart.scale = Vector3(0.8, 0.86, 0.8)      # 餓到縮起來了
			g.show_text("地窖的鎖鏈斷了。計數器上還有 1 隻。")
		_:
			g._break_chains()


func caption() -> String:
	match kind():
		"eaten": return "還有 1 隻　・　地窖剩 1"
		"home": return "完成　・　通道安靜了"
	return "完成　　通道還在叫"


func near_table() -> bool:
	return table != null and g.player.global_position.distance_to(table.to_global(Vector3(0, 0, 1.5))) < 2.4


func update(_delta: float) -> void:
	if not g.finished or g.ending:
		return
	if kind() == "eaten":
		g.count_label.text = "99.999%"
	# 她把你當成雞：走近就來不及了，不用按鍵
	if kind() == "eaten" and g.depth >= g.MAX_DEPTH and g.player.position.y < -3.0:
		var h: Vector3 = g.cellar_heart.global_position
		if Vector2(g.player.position.x - h.x, g.player.position.z - h.z).length() < 3.6:
			g.start_ending()


func play() -> void:
	var k := kind()
	var tail := "\n\n\n結局 %d／3：%s" % [ORDER.find(k) + 1, NAMES[k]]
	g.ending = true
	# 只留字幕和結局文字，其他介面都收起來
	for c in g.hud.get_children():
		if c is CanvasItem and not c in [g.note_label, g.fade, g.end_label]:
			c.modulate.a = 0.0
	g.player.set_physics_process(false)
	g.set_physics_process(false)
	match k:
		"eaten": _play_eaten(tail)
		"home": _play_home(tail)
		_: _play_again(tail)


func _say(text: String) -> void:
	if g.note_tween:
		g.note_tween.kill()
	g.note_label.text = text
	g.note_label.modulate.a = 1.0


func _text_in(t: Tween, text: String) -> void:
	t.tween_callback(func(): g.end_label.text = text)
	t.tween_property(g.end_label, "modulate:a", 1.0, 1.6)


# 鏡頭被拖進肚子上的那張嘴
func _play_eaten(tail: String) -> void:
	_say("她沒有看你的臉。她只聞到雞的味道。")
	var h: Node3D = g.cellar_heart
	var mouth: Vector3 = h.to_global(Vector3(0, 0.78, -1.1))
	var out: Vector3 = h.to_global(Vector3(0, 0.95, -2.4))
	g.sfx("stinger", 2.0, 0.0)
	g.viewmodel.visible = false
	var from: Transform3D = g.cam.global_transform
	var a := Transform3D(Basis.looking_at(mouth - out, Vector3.UP), out)
	var b := Transform3D(Basis.looking_at(mouth - out, Vector3.UP).rotated((mouth - out).normalized(), 0.5), mouth)
	var t := create_tween()
	t.tween_interval(0.7)
	t.tween_method(func(x: float): g.cam.global_transform = from.interpolate_with(a, x), 0.0, 1.0, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_callback(func(): g.sfx("chute_feed", 6.0, 0.0))
	t.tween_method(func(x: float): g.cam.global_transform = a.interpolate_with(b, x), 0.0, 1.0, 0.45).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(g.fade, "color:a", 1.0, 0.3).set_delay(0.2)
	t.tween_callback(func(): g.note_label.modulate.a = 0.0)
	t.tween_interval(1.6)
	_text_in(t, "她餓太久了，沒有認出你。\n\n還有 0 隻。" + tail)


# 握住她的手；畫面黑掉以後，計數器從 0 跑回十萬
func _play_again(tail: String) -> void:
	_say("她的手是溫的。管子裡還在往下掉羽毛。")
	var t := create_tween()
	t.tween_property(g.cellar_heart, "scale", Vector3.ONE * 1.08, 2.5).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(g.cam, "rotation:x", 0.15, 2.5)
	t.tween_property(g.fade, "color:a", 1.0, 2.5)
	t.tween_callback(func(): g.note_label.modulate.a = 0.0)
	var head := "外婆：「謝謝你餵我。你是……哪一個孫子？」\n你一共餵了她 %s 隻雞。\n\n" % g._commas(g.fed)
	_text_in(t, head + "還有 0 隻")
	t.tween_interval(1.2)
	t.tween_callback(func(): g.sfx("chute_feed", 0.0, 0.0))
	t.tween_method(func(x: float): g.end_label.text = head + "還有 %s 隻" % g._commas(int(x)), 0.0, float(g.TOTAL), 2.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(func(): g.end_label.text = head + "還有 100,000 隻" + tail)


# 坐下來，草帽戴到你頭上
func _play_home(tail: String) -> void:
	_say("外婆：「坐啊。菜都要涼了。」")
	g.viewmodel.visible = false
	var from: Transform3D = g.cam.global_transform
	var seat: Vector3 = table.to_global(Vector3(0, 1.12, 1.45))
	var face: Vector3 = table.to_global(Vector3(0, 1.32, -1.0))
	var to := Transform3D(Basis.looking_at(face - seat, Vector3.UP), seat)
	hat.reparent(g.cam)
	hat.visible = false
	var t := create_tween()
	t.tween_method(func(x: float): g.cam.global_transform = from.interpolate_with(to, x), 0.0, 1.0, 1.8).set_trans(Tween.TRANS_SINE)
	t.tween_interval(1.2)
	t.tween_callback(func():
		_say("有人從後面，幫你把草帽戴上。")
		hat.visible = true
		hat.scale = Vector3.ONE
		hat.rotation = Vector3.ZERO
		hat.position = Vector3(0, 0.75, -0.02))
	t.tween_property(hat, "position:y", 0.115, 1.1).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	t.tween_interval(2.2)
	t.tween_property(g.fade, "color:a", 1.0, 2.0)
	t.tween_callback(func(): g.note_label.modulate.a = 0.0)
	_text_in(t, "外婆：「都回來了。」\n碗裡是什麼，你沒有問。\n\n院子裡戴草帽的人：%d 個" % (g.helpers + 1) + tail)


# ───────────────────────── 飯桌、外婆、站在後面的幫手

func _spot() -> Vector3:
	for p in [Vector3(-0.6, 0, 5.4), Vector3(-1.0, 0, -5.0), Vector3(1.0, 0, -9.5)]:
		var ok := true
		for c in g.pieces:
			ok = ok and g._piece_pos(c).distance_to(p) > 3.2
		if ok:
			return p
	return Vector3(-0.6, 0, 5.4)


func _build_table() -> void:
	table = Node3D.new()
	g.add_child(table)
	table.position = _spot()
	var to: Vector3 = g.player.global_position - table.position
	if absf(to.y) > 1.0 or to.length() < 0.1:
		to = Vector3(0, 0, 1)
	table.rotation.y = atan2(to.x, to.z)
	var wood: Material = g.m_wood
	g._mi(g._box(Vector3(2.4, 0.07, 1.1)), wood, table, Vector3(0, 0.76, 0))
	for x in [-1.08, 1.08]:
		for z in [-0.45, 0.45]:
			g._mi(g._box(Vector3(0.09, 0.74, 0.09)), wood, table, Vector3(x, 0.37, z))
	g._collider(Vector3(2.4, 1.0, 1.1), Vector3(0, 0.5, 0), table)
	# 碗：每個人一個，熱氣是紅的
	var bowl: Material = g._mat(Color(0.9, 0.87, 0.78), 0.4)
	var soup: Material = g._mat(Color(0.34, 0.05, 0.04), 0.25)
	for p in [Vector3(0, 0, 0.33), Vector3(0, 0, -0.33), Vector3(-0.75, 0, 0.3), Vector3(0.75, 0, 0.3), Vector3(-0.75, 0, -0.3), Vector3(0.75, 0, -0.3)]:
		g._mi(g._cyl(0.13, 0.075, 0.08, 18), bowl, table, p + Vector3(0, 0.835, 0))
		g._mi(g._cyl(0.115, 0.115, 0.006, 18), soup, table, p + Vector3(0, 0.874, 0))
	g._mi(g._cyl(0.2, 0.17, 0.2, 20), g.m_metal, table, Vector3(0.0, 0.89, 0.0))
	g._mi(g._cyl(0.185, 0.185, 0.006, 20), soup, table, Vector3(0.0, 0.985, 0.0))
	# 空著的椅子，上面放著一頂草帽
	g._mi(g._box(Vector3(0.5, 0.05, 0.48)), wood, table, Vector3(0, 0.46, 1.2))
	for x in [-0.21, 0.21]:
		for z in [1.0, 1.4]:
			g._mi(g._box(Vector3(0.05, 0.46, 0.05)), wood, table, Vector3(x, 0.23, z))
	hat = Node3D.new()
	table.add_child(hat)
	hat.position = Vector3(0, 0.52, 1.2)
	var wm: Dictionary = g._worker_mats()
	g._mi(g._cyl(0.38, 0.38, 0.03, 26), wm["straw"], hat, Vector3.ZERO)
	g._mi(g._cyl(0.16, 0.2, 0.15, 18), wm["straw"], hat, Vector3(0, 0.08, 0))
	g._mi(g._cyl(0.202, 0.202, 0.04, 18), wm["band"], hat, Vector3(0, 0.03, 0))
	_build_granny()
	# 幫手都站在她後面，全部看著你
	for w in g.workers:
		w["node"].visible = false
	var n: int = maxi(1, g.helpers)
	for i in n:
		var a := lerpf(-1.05, 1.05, (i + 0.5) / n)
		var h: Node3D = g._make_helper(Vector3.ZERO)
		h.reparent(table)
		h.position = Vector3(sin(a) * 2.5, 0, -0.7 - cos(a) * 1.5)
		h.rotation = Vector3(0, PI + a * 0.45, 0)
		guests.append(h)
	# 桌上的燈
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.72, 0.42)
	l.light_energy = 3.2
	l.omni_range = 9.0
	l.position = Vector3(0, 2.5, 0.5)
	l.shadow_enabled = true
	table.add_child(l)


# 外婆：頭跟地窖裡的是同一個，下面換成人的身體
func _build_granny() -> void:
	granny = Node3D.new()
	table.add_child(granny)
	granny.position = Vector3(0, 0, -1.0)
	granny.rotation.y = PI
	var dress: Material = g._mat(Color(0.3, 0.2, 0.26), 1.0, 0.3, Color(0.18, 0.1, 0.14), 6.0)
	var apron: Material = g._mat(Color(0.86, 0.82, 0.74), 0.95, 0.2, Color(0.6, 0.5, 0.42), 4.0)
	var skin: Material = g._mat(Color(0.72, 0.58, 0.5), 0.7)
	g._mi(g._cyl(0.2, 0.36, 0.95, 20), dress, granny, Vector3(0, 0.48, 0))
	var chest := CapsuleMesh.new()
	chest.radius = 0.22
	chest.height = 0.62
	g._mi(chest, dress, granny, Vector3(0, 1.02, -0.03), Vector3(-0.2, 0, 0), Vector3(1.1, 1, 0.9))
	g._mi(g._box(Vector3(0.34, 0.6, 0.03)), apron, granny, Vector3(0, 0.62, -0.31), Vector3(0.14, 0, 0))
	var head: Node3D = g.mother_head.duplicate()
	granny.add_child(head)
	head.position = Vector3(0, 1.45, -0.12)
	head.rotation = Vector3(-0.08, 0, 0.1)
	head.scale = Vector3.ONE * 0.8
	for side in [-1.0, 1.0]:
		var sh := Vector3(side * 0.22, 1.18, -0.05)
		var el := Vector3(side * 0.36, 0.92, -0.2)
		var hd := Vector3(side * 0.2, 0.86, -0.5)
		g._limb(granny, sh, el, 0.075, 0.06, dress)
		g._limb(granny, el, hd, 0.045, 0.035, skin)
		g._mi(g._sphere(0.05, 10), skin, granny, hd)
