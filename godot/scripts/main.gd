# 主場景：玩家、綠鬣蜥、貨車、狗狗、遊戲迴圈
extends Node3D

const SFX = preload("res://scripts/sfx.gd")

var world: World
var ui: UI
var sfx
var cam: Camera3D
var vm: Node3D

# 玩家
var pl := {x=0.0, z=0.0, y=0.0, vy=0.0, yaw=0.0, pitch=-0.05, ground=true, bob=0.0, swing=-1.0, hit_done=false}
var started := false
var paused := false

var igs: Array = []
var dogs: Array = []
var spawn_acc := 0.0
var ui_t := 0.0
var ach_t := 0.0
var save_t := 0.0
var clock := 0.0
var full_t := 0.0
var truck: Node3D
var truck_rig := {}
var truck_lbl: Label3D
var truck_cargo: Array = []
var sell_flash := 0.0

const IGS := 0.5
var TX := 6.0
var TZ := 0.0
const TRUCK_R := 4.8

func _ready() -> void:
	Models.init()
	sfx = SFX.new()
	add_child(sfx)
	world = World.new()
	add_child(world)
	world.build()
	world.apply_area(G.area())
	cam = Camera3D.new()
	cam.fov = 72
	cam.near = 0.05
	cam.far = 700
	add_child(cam)
	vm = Models.make("net_viewmodel")
	vm.position = Vector3(0.5, -0.5, -0.25)
	vm.rotation = Vector3(0, -0.25, 0)
	cam.add_child(vm)
	pl.z = World.riv_z(0) + 14
	pl.y = World.h_at(pl.x, pl.z)
	ui = UI.new()
	add_child(ui)
	ui.started.connect(_on_start)
	ui.bought.connect(func(): sfx.play("buy"); sync_dogs())
	ui.sell_pressed.connect(try_sell)
	ui.menu_changed.connect(_update_mouse)
	ui.end_continue.connect(func(): G.s.endless = 1; ui.hide_end(); G.save_game())
	ui.new_game.connect(_new_game)
	ui.quality_changed.connect(func(): world.set_quality(bool(G.s.opt.hq)))
	world.set_quality(bool(G.s.opt.hq))
	G.calc()
	_build_truck()
	sync_dogs()
	for i in 12:
		spawn_ig(true)
	_offline()
	ui.refresh(true)
	_update_mouse()
	if "--autotest" in OS.get_cmdline_user_args():
		var t = load("res://tests/autotest.gd").new()
		add_child(t)

func _offline() -> void:
	var away: float = minf(Time.get_unix_time_from_system() - float(G.s.t), 8 * 3600.0)
	if away < 30 or G.m.dogs <= 0:
		return
	# 估算狗狗在你離開時抓了多少（效率打五折）
	var trip = 2.0 * 16.0 / G.m.dspeed + G.m.dcd * G.m.carry + 1.0
	var avg_n = (G.m.group + G.m.group0) * 0.5
	var avg_v = 0.0
	var wt = 0.0
	for t in D.TYPES:
		if G.unlocked(t):
			avg_v += t.v * t.w
			wt += t.w
	avg_v = avg_v / maxf(wt, 0.001) * G.m.price
	var n = G.m.dogs * G.m.carry / trip * avg_n * away * 0.5
	if G.m.auto:
		var v = n * avg_v
		G.s.removed += n
		G.s.m += v
		G.s.tot += v
		G.s.sells += 1
		get_tree().create_timer(1.0).timeout.connect(func(): ui.toast("你離開的期間，狗狗抓了 %s 隻，自動出售賺得 %s 元" % [G.fmt(n), G.fmt(v)]))
	else:
		var before = float(G.s.truck.n)
		G.load_truck(n, n * avg_v)
		var got = float(G.s.truck.n) - before
		if got > 0:
			get_tree().create_timer(1.0).timeout.connect(func(): ui.toast("你離開的期間，狗狗把 %s 隻送上了貨車" % G.fmt(got)))

func _on_start() -> void:
	started = true
	ui.title_ov.visible = false
	_update_mouse()
	get_tree().create_timer(0.4).timeout.connect(check_story)

func _new_game() -> void:
	G.wipe()
	get_tree().reload_current_scene()

func quit_game() -> void:
	G.save_game()
	get_tree().quit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		G.save_game()

# ---------- 滑鼠 ----------
func busy() -> bool:
	return not started or paused or ui.menu_open or ui.settings_open or ui.end_open or ui.dialog_active()

func _update_mouse() -> void:
	var cap = started and not paused and not ui.menu_open and not ui.settings_open and not ui.end_open and not ui.dialog_active()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if cap else Input.MOUSE_MODE_VISIBLE
	ui.cross.visible = cap
	ui.pause_ov.visible = paused and started and not ui.menu_open and not ui.settings_open

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_TAB, KEY_E:
				if started and not ui.end_open and not ui.dialog_active() and not ui.settings_open:
					paused = false
					ui.set_menu(not ui.menu_open)
				get_viewport().set_input_as_handled()
			KEY_ESCAPE:
				if ui.settings_open:
					ui.close_settings()
				elif ui.menu_open:
					ui.set_menu(false)
				elif started and not ui.end_open and not ui.dialog_active():
					paused = not paused
					_update_mouse()
				get_viewport().set_input_as_handled()
			KEY_F:
				if not busy():
					try_sell()
			KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
				if ui.dialog_active():
					ui.advance()
					get_viewport().set_input_as_handled()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s = 0.0022 * float(G.s.opt.sens)
		pl.yaw -= e.relative.x * s
		pl.pitch = clampf(pl.pitch - e.relative.y * s, -1.45, 1.45)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if paused and started:
			paused = false
			_update_mouse()
		elif Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			swing()

# ---------- 玩家 ----------
func swing() -> void:
	if pl.swing >= 0:
		return
	pl.swing = 0.0
	pl.hit_done = false
	sfx.play("swing")

func key(k: Key) -> bool:
	return Input.is_physical_key_pressed(k)

func upd_player(dt: float) -> void:
	var b = busy()
	var mx = 0.0
	var mz = 0.0
	if not b:
		if key(KEY_W) or key(KEY_UP): mz -= 1
		if key(KEY_S) or key(KEY_DOWN): mz += 1
		if key(KEY_A) or key(KEY_LEFT): mx -= 1
		if key(KEY_D) or key(KEY_RIGHT): mx += 1
	var ln = sqrt(mx * mx + mz * mz)
	var in_water = World.h_at(pl.x, pl.z) < World.WATER - 0.3
	var sp = (7.2 if key(KEY_SHIFT) else 4.2) * (0.5 if in_water else 1.0) * G.m.speed
	if ln > 0:
		mx /= ln; mz /= ln
		var s = sin(pl.yaw)
		var c = cos(pl.yaw)
		pl.x += (mx * c + mz * s) * sp * dt
		pl.z += (-mx * s + mz * c) * sp * dt
		pl.bob += dt * sp * 1.6
	pl.x = clampf(pl.x, -World.HALF + 8, World.HALF - 8)
	pl.z = clampf(pl.z, -World.HALF + 8, World.HALF - 8)
	for t in world.trees:
		var dx: float = pl.x - t.x
		var dz: float = pl.z - t.z
		var d = sqrt(dx * dx + dz * dz)
		var r: float = t.r + 0.35
		if d < r and d > 0:
			pl.x = t.x + dx / d * r
			pl.z = t.z + dz / d * r
	_push_out_truck(pl)
	var gy = maxf(World.h_at(pl.x, pl.z), World.WATER - 1.2)
	pl.vy -= 22.0 * dt
	pl.y += pl.vy * dt
	if pl.y <= gy:
		pl.y = gy; pl.vy = 0.0; pl.ground = true
	else:
		pl.ground = pl.y - gy < 0.05
	if not b and key(KEY_SPACE) and pl.ground:
		pl.vy = 7.0
		pl.ground = false
	var bob_y = sin(pl.bob) * 0.05 if (ln > 0 and pl.ground) else 0.0
	cam.position = Vector3(pl.x, pl.y + 1.65 + bob_y, pl.z)
	cam.rotation = Vector3(pl.pitch, pl.yaw, 0)
	if pl.swing >= 0:
		pl.swing += dt
		var k: float = pl.swing / 0.42
		var a = -k / 0.35 * 1.1 if k < 0.35 else -1.1 + (k - 0.35) / 0.65 * 1.1
		var sk = sin(k * PI)
		vm.rotation = Vector3(a, -0.25 + sk * 0.25, k * 0.6 if k < 0.5 else 0.3 - (k - 0.5) * 0.6)
		vm.position = Vector3(0.5 - sk * 0.35, -0.5 + sk * 0.1, -0.25 - sk * 0.25)
		if k > 0.3 and not pl.hit_done:
			pl.hit_done = true
			try_hit()
		if k >= 1:
			pl.swing = -1.0
			vm.rotation = Vector3(0, -0.25, 0)
			vm.position = Vector3(0.5, -0.5, -0.25)
	else:
		vm.position = Vector3(0.5 + (cos(pl.bob) * 0.01 if ln > 0 else 0.0), -0.5 + (sin(pl.bob * 2) * 0.012 if ln > 0 else 0.0), -0.25)

var full_warn := 0.0

func try_hit() -> void:
	var fwd = -cam.global_transform.basis.z
	var cands = []
	for e in igs:
		if e.dead or e.cap >= 0:
			continue
		var d3 = Vector3(e.x - pl.x, (e.node.position.y + 0.15) - (pl.y + 1.65), e.z - pl.z)
		var d = d3.length()
		if d > G.m.reach:
			continue
		if d3.dot(fwd) / d < (0.72 if G.m.net == 1 else 0.55):
			continue
		cands.append([d, e])
	if cands.is_empty():
		return
	cands.sort_custom(func(a, b): return a[0] < b[0])
	var got = 0
	for c in cands.slice(0, G.m.net):
		var e: Dictionary = c[1]
		e.hp -= 1
		e.hit = 0.2
		if e.hp > 0:
			sfx.play("hit")
			e.flee = 3.0
			float_text("還差 %d 下" % e.hp, e.node.position + Vector3(0, 0.8, 0), Color("ffd29a"), 40)
			continue
		if G.s.hand.size() >= G.m.hand:
			e.hp = 1
			if clock - full_warn > 2.0:
				full_warn = clock
				ui.toast("手上滿了！走回貨車旁邊放上車")
				sfx.play("hit")
			break
		var v: float = G.value(e.ty, e.n, e.gold)
		G.s.hand.append({n=e.n, v=v})
		G.s.clicks += 1
		G.s.big = maxf(float(G.s.big), e.n)
		if e.gold:
			G.s.gold += 1
			ui.toast("金色綠鬣蜥！價值 %s 元" % G.fmt(v))
			sfx.play("gold")
		elif got == 0:
			sfx.play("catch")
		if not e.gold and e.ty == D.TYPES[3]:
			G.s.giant += 1
		var txt = ("+%s 隻" % G.fmt(e.n)) if e.n > 1 else "+1"
		float_text(txt, e.node.position + Vector3(0, 0.9, 0), Color("ffe066") if e.gold else Color.WHITE, 64 if (e.gold or e.n >= 10) else 52)
		capture(e)
		got += 1
	if got > 0:
		ui.refresh()

# ---------- 貨車 ----------
func _build_truck() -> void:
	TZ = World.riv_z(TX) + 17.0
	truck_rig = Models.unit_rig("agency")
	truck = truck_rig.node
	truck.scale = Vector3.ONE * 1.3
	truck.position = Vector3(TX, World.ground_y(TX, TZ), TZ)
	truck.rotation.y = 0.35
	add_child(truck)
	# 車斗裡的綠鬣蜥（裝越多顯示越多）
	for i in 12:
		var g = Models.iguana_rig(D.TYPES[i % 2], false)
		g.node.scale = Vector3.ONE * 0.1
		g.node.position = Vector3(-1.3 + (i % 4) * 0.45, 1.33, -0.5 + int(i / 4) * 0.5)
		g.node.rotation.y = randf() * TAU
		g.node.visible = false
		truck.add_child(g.node)
		truck_cargo.append(g.node)
	truck_lbl = Label3D.new()
	truck_lbl.font = ui.font_b
	truck_lbl.font_size = 56
	truck_lbl.pixel_size = 0.006
	truck_lbl.outline_size = 14
	truck_lbl.outline_modulate = Color(0.04, 0.12, 0.06, 0.9)
	truck_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	truck_lbl.position = Vector3(TX, truck.position.y + 3.6, TZ)
	add_child(truck_lbl)
	pl.x = TX - 3.0
	pl.z = TZ - 6.0
	pl.y = World.h_at(pl.x, pl.z)
	pl.yaw = PI

func _push_out_truck(o: Dictionary) -> void:
	var dx: float = o.x - TX
	var dz: float = o.z - TZ
	var d = sqrt(dx * dx + dz * dz)
	if d < 2.2 and d > 0:
		o.x = TX + dx / d * 2.2
		o.z = TZ + dz / d * 2.2

func near_truck() -> bool:
	return Vector2(pl.x - TX, pl.z - TZ).length() < TRUCK_R

func _unload_hand() -> void:
	if G.s.hand.is_empty():
		return
	var put = 0.0
	var keep = []
	for h in G.s.hand:
		var before = float(G.s.truck.n)
		var rest = G.load_truck(float(h.n), float(h.v))
		put += float(G.s.truck.n) - before
		if rest.n > 0.001:
			keep.append(rest)
	G.s.hand = keep
	if put > 0:
		sfx.play("unit")
		float_text("+%s 隻上車" % G.fmt(put), truck.position + Vector3(0, 2.6, 0), Color("c9f59b"), 52)
		ui.refresh()
	if not keep.is_empty() and clock - full_t > 3.0:
		full_t = clock
		ui.toast("貨車滿了！按 F 出售")

func try_sell() -> void:
	if not (near_truck() or G.m.auto):
		ui.toast("要走到貨車旁邊才能出售")
		return
	if float(G.s.truck.n) <= 0:
		ui.toast("貨車上還沒有綠鬣蜥")
		return
	_do_sell()

func _do_sell() -> void:
	var n = float(G.s.truck.n)
	var v = G.sell()
	sfx.play("gold")
	sell_flash = 1.5
	float_text("+%s 元" % G.fmt(v), truck.position + Vector3(0, 3.0, 0), Color("ffe066"), 72)
	ui.toast("賣出 %s 隻，賺得 %s 元" % [G.fmt(n), G.fmt(v)])
	ui.refresh(true)
	G.save_game()

func upd_truck(dt: float) -> void:
	if near_truck():
		_unload_hand()
	if G.m.auto and G.truck_full():
		_do_sell()
	var frac = float(G.s.truck.n) / maxf(G.m.truck, 1.0)
	var show = ceili(frac * truck_cargo.size()) if G.s.truck.n > 0 else 0
	for i in truck_cargo.size():
		truck_cargo[i].visible = i < show
	sell_flash = maxf(0.0, sell_flash - dt)
	var on = sell_flash > 0 and sin(clock * 14) > 0
	truck_rig.lights[0].visible = on or sell_flash <= 0
	truck_rig.lights[1].visible = not on or sell_flash <= 0
	truck_lbl.text = "貨車 %s / %s 隻\n%s 元" % [G.fmt(float(G.s.truck.n)), G.fmt(G.m.truck), G.fmt(float(G.s.truck.v))]
	truck_lbl.modulate = Color("ffd166") if G.truck_full() else Color.WHITE
	if near_truck() and not busy():
		if float(G.s.truck.n) > 0:
			ui.prompt("[F] 出售貨車上的 %s 隻（+%s 元）" % [G.fmt(float(G.s.truck.n)), G.fmt(float(G.s.truck.v))])
		else:
			ui.prompt("貨車是空的，去抓綠鬣蜥吧")
	elif G.s.hand.size() >= G.m.hand and not busy():
		ui.prompt("手上滿了！回到貨車旁邊放上車")
	else:
		ui.prompt("")

# ---------- 飄字 ----------
func float_text(t: String, pos: Vector3, col: Color, size: int) -> void:
	var l = Label3D.new()
	l.text = t
	l.font = ui.font_b
	l.font_size = size
	l.pixel_size = 0.004
	l.modulate = col
	l.outline_size = 12
	l.outline_modulate = Color(0.04, 0.12, 0.06, 0.9)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = false
	l.position = pos
	add_child(l)
	var tw = create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", pos.y + 1.4, 1.2)
	tw.tween_property(l, "modulate:a", 0.0, 1.2).set_delay(0.3)
	tw.chain().tween_callback(l.queue_free)

# ---------- 綠鬣蜥 ----------
func spawn_ig(near: bool) -> void:
	var gold = randf() < 0.012 * G.m.gold
	var ty: Dictionary = D.TYPES[0]
	if not gold:
		var pool = D.TYPES.filter(func(t): return G.unlocked(t))
		var tot = 0.0
		for t in pool:
			tot += t.w
		var r = randf() * tot
		for t in pool:
			r -= t.w
			if r < 0:
				ty = t
				break
	var n = float(G.m.group if (randf() < 0.5 or gold) else G.m.group0)
	var x = 0.0
	var z = 0.0
	for k in 20:
		var a = randf() * TAU
		var rr = randf_range(8, 30) if near else randf_range(22, 55)
		x = pl.x + cos(a) * rr
		z = pl.z + sin(a) * rr
		if absf(x) < 88 and absf(z) < 88 and Vector2(x - TX, z - TZ).length() > 6:
			break
	var P = Models.iguana_rig(ty, gold)
	var e = {
		node=P.node, body=P.body, head=P.head, legs=P.legs, tail=P.tail, spark=P.spark,
		ty=ty, gold=gold, n=n, x=x, z=z, hd=randf() * TAU, sp=(4.5 if gold else randf_range(1.4, 2.2)),
		hp=(1 if gold else ty.hp), tx=x, tz=z, pause=randf() * 2, ph=randf() * 6, cap=-1.0, held=false,
		tgt=null, hit=0.0, dead=false, flee=0.0, net=null,
	}
	var sc = (D.GOLD.s if gold else ty.s) * IGS * (1.0 + 0.12 * log(n) / log(10.0))
	e.node.scale = Vector3.ONE * sc
	if n > 1:
		var bl = Label3D.new()
		bl.text = "×%s" % G.fmt(n)
		bl.font = ui.font_b
		bl.font_size = 64
		bl.pixel_size = 0.012 / sc
		bl.outline_size = 14
		bl.outline_modulate = Color(0.04, 0.12, 0.06, 0.9)
		bl.modulate = Color("ffe066") if n >= 25 else Color.WHITE
		bl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		bl.position = Vector3(0, 2.4, 0)
		e.node.add_child(bl)
	add_child(e.node)
	igs.append(e)

func remove_ig(e: Dictionary) -> void:
	e.dead = true
	if is_instance_valid(e.node):
		e.node.queue_free()
	if e.tgt != null:
		e.tgt.tgt_ig = null
		e.tgt.state = "idle"
		e.tgt = null

func ig_y(e: Dictionary) -> float:
	var h = World.h_at(e.x, e.z)
	return World.WATER - 0.12 if h < World.WATER - 0.1 else h

func upd_ig(e: Dictionary, dt: float) -> void:
	if e.cap >= 0:
		e.cap += dt
		if e.net:
			e.net.scale = Vector3.ONE * minf(1.0, e.cap * 5)
		if e.cap > 0.35:
			e.node.position.y += dt * 3
			e.node.scale *= 1.0 - dt * 2.2
		if e.cap > 0.8:
			remove_ig(e)
		anim_ig(e, dt, 3)
		return
	if e.hit > 0:
		e.hit -= dt
	var pd = Vector2(e.x - pl.x, e.z - pl.z).length()
	if pd > 75:
		remove_ig(e)
		return
	if e.held:
		anim_ig(e, dt, 2)
		e.node.position = Vector3(e.x, ig_y(e), e.z)
		return
	var moving = false
	var sp: float = e.sp
	if started and pd < (12.0 if e.gold else 6.5):
		e.flee = maxf(e.flee, 1.2)
	if e.flee > 0:
		e.flee -= dt
		var a = atan2(e.z - pl.z, e.x - pl.x) + sin(clock * 2 + e.ph) * 0.5
		e.tx = e.x + cos(a) * 6
		e.tz = e.z + sin(a) * 6
		sp = e.sp * (1.3 if e.ty == D.TYPES[3] else 2.0)
		e.pause = 0.0
	if e.pause > 0:
		e.pause -= dt
	else:
		var dx: float = e.tx - e.x
		var dz: float = e.tz - e.z
		var d = sqrt(dx * dx + dz * dz)
		if d < 0.3:
			if e.flee <= 0:
				e.pause = randf_range(1, 4)
				var a = randf() * TAU
				e.tx = e.x + cos(a) * randf_range(3, 9)
				e.tz = e.z + sin(a) * randf_range(3, 9)
		else:
			var dh = wrapf(atan2(dz, dx) - e.hd, -PI, PI)
			e.hd += clampf(dh, -dt * 5, dt * 5)
			var s = sp * (0.6 if World.h_at(e.x, e.z) < World.WATER - 0.1 else 1.0)
			e.x = clampf(e.x + cos(e.hd) * s * dt, -90, 90)
			e.z = clampf(e.z + sin(e.hd) * s * dt, -90, 90)
			moving = true
			for t in world.trees:
				var ddx: float = e.x - t.x
				var ddz: float = e.z - t.z
				var dd = sqrt(ddx * ddx + ddz * ddz)
				if dd < t.r + 0.2 and dd > 0:
					e.x = t.x + ddx / dd * (t.r + 0.2)
					e.z = t.z + ddz / dd * (t.r + 0.2)
	var jitter = randf_range(-0.04, 0.04) if e.hit > 0 else 0.0
	e.node.position = Vector3(e.x + jitter, ig_y(e), e.z)
	e.node.rotation.y = -e.hd
	anim_ig(e, dt, (2 if e.flee > 0 else 1) if moving else 0)

func anim_ig(e: Dictionary, dt: float, mode: int) -> void:
	e.ph += dt * (12.0 if mode == 1 else 20.0 if mode >= 2 else 2.0)
	var w = sin(e.ph) if mode > 0 else 0.0
	e.legs[0].rotation.z = w * 0.6
	e.legs[3].rotation.z = w * 0.6
	e.legs[1].rotation.z = -w * 0.6
	e.legs[2].rotation.z = -w * 0.6
	var amp = 0.22 if mode == 1 else 0.4 if mode >= 2 else 0.08
	for i in e.tail.size():
		e.tail[i].rotation.y = sin(e.ph * 0.5 - i * 0.7) * amp
	e.body.position.y = absf(sin(e.ph)) * 0.05 if mode > 0 else 0.0
	e.head.rotation.z = absf(sin(clock * 10)) * 0.25 if (mode == 0 and sin(clock * 0.7 + e.ph) > 0.6) else 0.0
	if e.spark:
		e.spark.rotation.y += dt * 3
		e.spark.position.y = 2.2 + sin(clock * 4) * 0.2

func capture(e: Dictionary) -> void:
	if e.cap >= 0:
		return
	e.cap = 0.0
	e.held = false
	if e.tgt != null:
		e.tgt.tgt_ig = null
		e.tgt.state = "idle"
		e.tgt = null
	e.net = Models.net_dome()
	e.net.position.y = 0.3
	e.net.scale = Vector3.ONE * 0.01
	e.node.add_child(e.net)

# ---------- 狗狗 ----------
func sync_dogs() -> void:
	while dogs.size() < mini(G.m.dogs, 20):
		var u = Models.unit_rig("dog")
		u.merge({idx=dogs.size(), state="idle", tgt_ig=null, t=0.0, ph=randf() * 6, cd=randf_range(0.3, 1.2), load=[],
			x=TX + randf_range(-3, 3), z=TZ + randf_range(-4, -2), hd=randf() * TAU, hx=0.0, hz=0.0, wt=0.0, wait=0.0, badge=null})
		u.node.scale = Vector3.ONE * 0.7
		u.node.position = Vector3(u.x, World.ground_y(u.x, u.z), u.z)
		var bl = Label3D.new()
		bl.font = ui.font_b
		bl.font_size = 48
		bl.pixel_size = 0.01
		bl.outline_size = 12
		bl.outline_modulate = Color(0.04, 0.12, 0.06, 0.9)
		bl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		bl.position = Vector3(0, 2.0, 0)
		u.node.add_child(bl)
		u.badge = bl
		add_child(u.node)
		dogs.append(u)

func clear_field() -> void:
	for e in igs:
		remove_ig(e)
	igs.clear()
	for u in dogs:
		u.tgt_ig = null
		u.state = "return" if not u.load.is_empty() else "idle"

func free_igs() -> Array:
	return igs.filter(func(e): return not e.dead and e.cap < 0 and e.tgt == null and not e.gold)

func nearest(u: Dictionary, list: Array, maxd := 1e9):
	var best = null
	var bd = maxd
	for e in list:
		var d = Vector2(e.x - u.x, e.z - u.z).length()
		if d < bd:
			bd = d
			best = e
	return best

func turn_to(u: Dictionary, want: float, rate: float, dt: float) -> void:
	u.hd += clampf(wrapf(want - u.hd, -PI, PI), -dt * rate, dt * rate)

func move_to(u: Dictionary, tx: float, tz: float, sp: float, dt: float) -> float:
	var dx: float = tx - u.x
	var dz: float = tz - u.z
	var d = sqrt(dx * dx + dz * dz)
	if d < 0.05:
		return d
	turn_to(u, atan2(dz, dx), 7, dt)
	var s = minf(sp * dt, d)
	u.x = clampf(u.x + cos(u.hd) * s, -90, 90)
	u.z = clampf(u.z + sin(u.hd) * s, -90, 90)
	for t in world.trees:
		var ddx: float = u.x - t.x
		var ddz: float = u.z - t.z
		var dd = sqrt(ddx * ddx + ddz * ddz)
		var r: float = t.r + 0.4
		if dd < r and dd > 0:
			u.x = t.x + ddx / dd * r
			u.z = t.z + ddz / dd * r
	return d

func walk_anim(u: Dictionary, dt: float, moving: bool, fast: bool) -> void:
	u.ph += dt * (16.0 if fast else 9.0)
	var w = sin(u.ph) if moving else 0.0
	if u.legs:
		u.legs[0].rotation.z = w * 0.7
		u.legs[3].rotation.z = w * 0.7
		u.legs[1].rotation.z = -w * 0.7
		u.legs[2].rotation.z = -w * 0.7
	if u.tl:
		u.tl.rotation.z = sin(u.ph * (1.5 if moving else 0.6)) * 0.5

func dog_slot(u: Dictionary) -> Vector2:
	var a = 0.35 + PI + (u.idx - 10) * 0.18
	return Vector2(TX + cos(a) * 3.6, TZ + sin(a) * 3.6)

func upd_dog(u: Dictionary, dt: float) -> void:
	var moving = false
	var fast = false
	var sp: float = G.m.dspeed
	match u.state:
		"idle":
			u.cd -= dt
			u.wt -= dt
			if u.wt <= 0 or Vector2(u.hx - u.x, u.hz - u.z).length() < 0.4:
				var a = randf() * TAU
				var cx = lerpf(TX, pl.x, 0.6)
				var cz = lerpf(TZ, pl.z, 0.6)
				u.hx = cx + cos(a) * randf_range(4, 14)
				u.hz = cz + sin(a) * randf_range(4, 14)
				u.wt = randf_range(2, 4)
			if move_to(u, u.hx, u.hz, sp * 0.35, dt) > 0.3:
				moving = true
			if u.cd <= 0:
				var e = nearest(u, free_igs(), G.m.sniff)
				if e:
					u.tgt_ig = e
					e.tgt = u
					u.state = "chase"
				elif not u.load.is_empty():
					u.state = "return"
				else:
					u.cd = 0.5
		"chase":
			var e = u.tgt_ig
			if e == null or e.dead or e.cap >= 0:
				u.state = "idle"
				u.tgt_ig = null
				u.cd = 0.2
			else:
				var d = move_to(u, e.x, e.z, sp, dt)
				moving = true
				fast = true
				if d < 1.0:
					u.state = "act"
					u.t = 0.0
					e.held = true
		"act":
			u.t += dt
			var e = u.tgt_ig
			var k: float = u.t / 0.5
			if e and not e.dead and e.cap < 0:
				turn_to(u, atan2(e.z - u.z, e.x - u.x), 8, dt)
			u.torso.rotation.z = -sin(minf(k, 1.0) * PI) * 0.5
			if u.t >= 0.5:
				u.torso.rotation.z = 0
				if e and not e.dead and e.cap < 0:
					e.hp -= 1
					if e.hp > 0:
						u.t = 0.0
						return
					u.load.append({n=e.n, v=G.value(e.ty, e.n, false)})
					if e.ty == D.TYPES[3]:
						G.s.giant += 1
					capture(e)
					if Vector2(e.x - pl.x, e.z - pl.z).length() < 30:
						sfx.play("unit")
				u.tgt_ig = null
				if u.load.size() >= G.m.carry:
					u.state = "return"
				else:
					u.state = "idle"
					u.cd = G.m.dcd
		"return":
			var sl = dog_slot(u)
			var d = move_to(u, sl.x, sl.y, sp, dt)
			moving = d > 0.3
			fast = true
			if d < 0.6:
				_dog_unload(u)
		"wait":
			u.wait -= dt
			turn_to(u, atan2(TZ - u.z, TX - u.x), 4, dt)
			if u.wait <= 0:
				_dog_unload(u)
	_push_out_truck(u)
	walk_anim(u, dt, moving, fast)
	var tot = 0.0
	for h in u.load:
		tot += float(h.n)
	u.badge.text = ("×%s" % G.fmt(tot)) if tot > 0 else ""
	u.node.position = Vector3(u.x, World.ground_y(u.x, u.z), u.z)
	u.node.rotation.y = -u.hd

func _dog_unload(u: Dictionary) -> void:
	var put = 0.0
	var keep = []
	for h in u.load:
		var before = float(G.s.truck.n)
		var rest = G.load_truck(float(h.n), float(h.v))
		put += float(G.s.truck.n) - before
		if rest.n > 0.001:
			keep.append(rest)
	u.load = keep
	if put > 0 and Vector2(u.x - pl.x, u.z - pl.z).length() < 35:
		float_text("+%s 隻" % G.fmt(put), u.node.position + Vector3(0, 1.4, 0), Color("c9f59b"), 44)
	if keep.is_empty():
		u.state = "idle"
		u.cd = G.m.dcd
	else:
		u.state = "wait"
		u.wait = 0.6

# ---------- 劇情、小知識、成就 ----------
func next_area() -> void:
	if G.s.area >= D.AREAS.size() - 1:
		return
	G.s.area += 1
	G.calc()
	clear_field()
	world.apply_area(G.area())
	sfx.play("area")
	ui.toast("抵達%s！收購價提高為 ×%s" % [G.area().n, G.fmt(G.area().b)])
	ui.refresh(true)
	G.save_game()

func check_story() -> void:
	if ui.dialog_active() or ui.end_open or ui.menu_open or ui.settings_open or not started:
		return
	if G.s.done and not G.s.endless:
		ui.show_end()
		return
	if G.s.endless:
		return
	for st in D.STORY:
		if G.s.story.has(st.id) or not G.story_ok(st.id):
			continue
		ui.say(st.l, func():
			G.s.story[st.id] = 1
			if not G.s.log.has(st.id):
				G.s.log.append(st.id)
			if st.next:
				next_area()
			if st.end:
				G.s.done = 1
				check_ach()
				G.save_game()
				ui.show_end()
			ui.refresh(true)
			G.save_game())
		return

func check_tips() -> void:
	if ui.dialog_active() or ui.tip_visible():
		return
	for tp in D.TIPS:
		if not G.s.tips.has(tp.id) and G.tip_ok(tp.id):
			G.s.tips[tp.id] = 1
			ui.show_tip(tp)
			return

func check_ach() -> void:
	var got = false
	for i in D.ACH.size():
		if not G.s.ach.has(str(i)) and G.ach_ok(i):
			G.s.ach[str(i)] = 1
			got = true
			ui.toast("成就達成：" + D.ACH[i].n)
	if got:
		G.calc()
		sfx.play("gold")

# ---------- 迴圈 ----------
func _process(real: float) -> void:
	real = minf(real, 3600)
	if started:
		G.s.play += real
	var dt = minf(real, 0.05)
	clock += dt
	var live = igs.filter(func(e): return e.cap < 0 and not e.dead).size()
	var cap = G.m.cap
	spawn_acc += dt * G.m.spawn
	while spawn_acc >= 1:
		spawn_acc -= 1
		if live < cap:
			spawn_ig(false)
			live += 1
	upd_player(dt)
	for e in igs.duplicate():
		if not e.dead:
			upd_ig(e, dt)
	igs = igs.filter(func(e): return not e.dead)
	for u in dogs:
		upd_dog(u, dt)
	upd_truck(dt)
	world.update(dt, cam.position)
	ui_t += real
	ach_t += real
	save_t += real
	if ui_t > 0.2:
		ui_t = 0
		ui.refresh()
	if ach_t > 0.5:
		ach_t = 0
		check_ach()
		check_story()
		check_tips()
	if save_t > 5:
		save_t = 0
		G.save_game()
