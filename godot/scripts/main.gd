# 主場景：玩家、綠鬣蜥、獵人、遊戲迴圈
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
var units: Array = []
var last_catch := {}
var spawn_acc := 0.0
var ui_t := 0.0
var ach_t := 0.0
var save_t := 0.0
var clock := 0.0

const IGS := 0.5
const USCALE := {vol=0.78, pro=0.78, dog=0.7, night=0.78, drone=0.8, fence=1.2, lab=1.6, agency=1.3}
const USPEED := {vol=2.8, pro=4.6, dog=6.0, night=3.4, drone=7.0, agency=6.0}
const UREACH := {vol=2.2, pro=1.2, dog=1.0, night=2.2, drone=1.0}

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
	vm = Models.viewmodel()
	vm.position = Vector3(0.5, -0.5, -0.25)
	vm.rotation = Vector3(0, -0.25, 0)
	cam.add_child(vm)
	pl.z = World.riv_z(0) + 14
	pl.y = World.h_at(pl.x, pl.z)
	ui = UI.new()
	add_child(ui)
	ui.started.connect(_on_start)
	ui.bought.connect(func(): sfx.play("buy"); sync_units())
	ui.menu_changed.connect(_update_mouse)
	ui.end_continue.connect(func(): G.s.endless = 1; ui.hide_end(); G.save_game())
	ui.new_game.connect(_new_game)
	ui.quality_changed.connect(func(): world.set_quality(bool(G.s.opt.hq)))
	world.set_quality(bool(G.s.opt.hq))
	G.calc()
	sync_units()
	for i in 10:
		spawn_ig(true)
	_offline()
	ui.refresh(true)
	_update_mouse()
	if "--autotest" in OS.get_cmdline_user_args():
		var t = load("res://tests/autotest.gd").new()
		add_child(t)

func _offline() -> void:
	var away: float = minf(Time.get_unix_time_from_system() - float(G.s.t), 8 * 3600.0)
	if away > 30 and G.m.mps > 0:
		var v: float = G.m.mps * away * 0.5
		G.earn(v)
		G.s.caught += G.m.cps * away * 0.5
		if not G.s.endless:
			G.s.pop = maxf(0.0, G.s.pop - G.m.cps * away * 0.5)
		get_tree().create_timer(1.0).timeout.connect(func(): ui.toast("你離開的期間，獵人捕獲了 %s 隻，賺得 %s 賞金" % [G.fmt(G.m.cps * away * 0.5), G.fmt(v)]))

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
	var sp = (7.2 if key(KEY_SHIFT) else 4.2) * (0.5 if in_water else 1.0)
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

func try_hit() -> void:
	var fwd = -cam.global_transform.basis.z
	var best = null
	var bd = 1e9
	for e in igs:
		if e.dead or e.cap >= 0:
			continue
		var d3 = Vector3(e.x - pl.x, (e.node.position.y + 0.15) - (pl.y + 1.65), e.z - pl.z)
		var d = d3.length()
		if d > 3.6:
			continue
		if d3.dot(fwd) / d < 0.72:
			continue
		if d < bd:
			bd = d
			best = e
	if best == null:
		return
	var e: Dictionary = best
	e.hp -= 1
	e.hit = 0.2
	if e.hp > 0:
		sfx.play("hit")
		e.flee = 3.0
		float_text("還差 %d 下" % e.hp, e.node.position + Vector3(0, 0.8, 0), Color("ffd29a"), 40)
		return
	var v: float = G.m.click * (1.0 if e.gold else e.ty.m)
	if e.gold:
		v = maxf(G.m.click * 77, G.m.mps * 60 + G.m.click * 20)
		G.s.gold += 1
		ui.toast("金色綠鬣蜥！獲得 %s 賞金" % G.fmt(v))
		sfx.play("gold")
	else:
		sfx.play("catch")
	if not e.gold and e.ty == D.TYPES[3]:
		G.s.giant += 1
	G.earn(v)
	G.s.caught += 1
	G.s.clicks += 1
	if not G.s.endless:
		G.s.pop = maxf(0.0, G.s.pop - 1)
	float_text("+" + G.fmt(v), e.node.position + Vector3(0, 0.9, 0), Color("ffe066") if e.gold else Color.WHITE, 64 if (e.gold or e.ty.m >= 12) else 52)
	capture(e)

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
		var tot = 0.0
		for t in D.TYPES:
			tot += t.w
		var r = randf() * tot
		for t in D.TYPES:
			r -= t.w
			if r < 0:
				ty = t
				break
	var x = 0.0
	var z = 0.0
	for k in 20:
		var a = randf() * TAU
		var rr = randf_range(8, 30) if near else randf_range(22, 55)
		x = pl.x + cos(a) * rr
		z = pl.z + sin(a) * rr
		if absf(x) < 88 and absf(z) < 88:
			break
	var P = Models.iguana(D.GOLD if gold else ty, gold)
	var e = {
		node=P.node, body=P.body, head=P.head, legs=P.legs, tail=P.tail, spark=P.spark,
		ty=ty, gold=gold, x=x, z=z, hd=randf() * TAU, sp=(4.5 if gold else randf_range(1.4, 2.2)),
		hp=(1 if gold else ty.hp), tx=x, tz=z, pause=randf() * 2, ph=randf() * 6, cap=-1.0, held=false,
		tgt=null, hit=0.0, dead=false, flee=0.0, net=null,
	}
	e.node.scale = Vector3.ONE * ((D.GOLD.s if gold else ty.s) * IGS)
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

# ---------- 獵人 ----------
func make_unit(id: String) -> Dictionary:
	match id:
		"vol": return Models.person({shirt=Color("3f7fbf"), pants=Color("3a3f55"), vest=Color("ff8a2b"), hat="cap", hatC=Color("2f8a3f"), net=true})
		"pro": return Models.person({shirt=Color("c9b27a"), pants=Color("6a5a3a"), hat="brim", hatC=Color("8a6a3a")})
		"dog": return Models.dog()
		"night": return Models.person({shirt=Color("26355a"), pants=Color("1e2840"), hat="helmet", hatC=Color("1e2840"), lamp=true, net=true})
		"drone": return Models.drone()
		"fence": return Models.fence()
		"lab": return Models.lab()
	return Models.truck()

func sync_units() -> void:
	for h in D.HUNTERS:
		var want: int = mini(G.hn(h.id), h.cap)
		var have = units.filter(func(u): return u.type == h.id)
		for i in range(have.size(), want):
			var u = make_unit(h.id)
			for k in ["legs", "arms", "torso", "net_arm", "tl", "beam", "rot", "wheels", "lights", "dish", "ring", "net"]:
				if not u.has(k):
					u[k] = null
			u.merge({type=h.id, idx=i, cd=randf_range(0.5, 2), state="idle", tgt_ig=null, t=0.0, ph=randf() * 6, x=0.0, z=0.0, hd=0.0, hx=0.0, hz=0.0, wt=0.0, y=0.0, a=0.0, rt=0.0,
				speed=USPEED.get(h.id, 3.0), reach=UREACH.get(h.id, 1.5), fly=h.id == "drone"})
			u.node.scale = Vector3.ONE * USCALE[h.id]
			match h.id:
				"fence":
					var x = (i - 2.5) * 7.0
					u.x = x
					u.z = World.riv_z(x) + 6.5
					u.hd = atan2(World.riv_z(x + 1) - World.riv_z(x), 1)
				"lab":
					u.x = 14.0
					u.z = World.riv_z(14) + 20
					u.hd = PI * 0.8
					add_child(u.ring)
				"agency":
					u.a = i * 2.1
					u.x = pl.x + cos(u.a) * 26
					u.z = pl.z + sin(u.a) * 26
				_:
					var a = randf() * TAU
					u.x = pl.x + cos(a) * randf_range(8, 16)
					u.z = pl.z + sin(a) * randf_range(8, 16)
					u.hd = randf() * TAU
					u.hx = u.x
					u.hz = u.z
			u.y = 6.0 if u.fly else 0.0
			u.node.position = Vector3(u.x, World.ground_y(u.x, u.z) + u.y, u.z)
			add_child(u.node)
			units.append(u)
			if not last_catch.has(h.id):
				last_catch[h.id] = Time.get_ticks_msec()

func clear_field() -> void:
	for e in igs:
		remove_ig(e)
	igs.clear()
	for u in units:
		u.node.queue_free()
		if u.ring:
			u.ring.queue_free()
	units.clear()

func unit_catch(u: Dictionary, e: Dictionary) -> void:
	capture(e)
	var now = Time.get_ticks_msec()
	var dts: float = (now - int(last_catch[u.type])) / 1000.0
	last_catch[u.type] = now
	var v: float = G.m.type_cps.get(u.type, 0.0) * G.m.bounty * dts
	var dist = Vector2(e.x - pl.x, e.z - pl.z).length()
	if v > 0 and dist < 40:
		float_text("+" + G.fmt(v), e.node.position + Vector3(0, 1, 0), Color("c9f59b"), 44)
	if dist < 25:
		sfx.play("unit")

func free_igs(water: bool) -> Array:
	return igs.filter(func(e): return not e.dead and e.cap < 0 and e.tgt == null and not e.gold and (water or World.h_at(e.x, e.z) > World.WATER))

func nearest(u: Dictionary, list: Array, maxd := 1e9):
	var best = null
	var bd = maxd
	for e in list:
		var d = Vector2(e.x - u.x, e.z - u.z).length()
		if d < bd:
			bd = d
			best = e
	return best

func live_wild() -> Array:
	return igs.filter(func(e): return not e.dead and e.cap < 0 and not e.gold)

func steal(e: Dictionary) -> void:
	if e.tgt != null:
		e.tgt.tgt_ig = null
		e.tgt.state = "idle"
		e.tgt = null

func turn_to(u: Dictionary, want: float, rate: float, dt: float) -> void:
	u.hd += clampf(wrapf(want - u.hd, -PI, PI), -dt * rate, dt * rate)

func move_to(u: Dictionary, tx: float, tz: float, sp: float, dt: float) -> float:
	var dx: float = tx - u.x
	var dz: float = tz - u.z
	var d = sqrt(dx * dx + dz * dz)
	if d < 0.05:
		return d
	turn_to(u, atan2(dz, dx), 6, dt)
	var s = minf(sp * dt, d)
	u.x = clampf(u.x + cos(u.hd) * s, -90, 90)
	u.z = clampf(u.z + sin(u.hd) * s, -90, 90)
	if not u.fly:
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
	u.ph += dt * (14.0 if fast else 9.0)
	var w = sin(u.ph) if moving else 0.0
	if u.legs:
		if u.legs.size() == 2:
			u.legs[0].rotation.z = w * 0.6
			u.legs[1].rotation.z = -w * 0.6
		else:
			u.legs[0].rotation.z = w * 0.7
			u.legs[3].rotation.z = w * 0.7
			u.legs[1].rotation.z = -w * 0.7
			u.legs[2].rotation.z = -w * 0.7
	if u.arms and u.state != "act":
		u.arms[0].rotation.z = -w * 0.5
		if u.net_arm == null:
			u.arms[1].rotation.z = w * 0.5
		else:
			u.arms[1].rotation.z = 1.0 + w * 0.1
	if u.tl:
		u.tl.rotation.z = sin(u.ph * 1.5) * 0.5

func upd_unit(u: Dictionary, dt: float) -> void:
	var H = D.hunter(u.type)
	match u.type:
		"fence":
			u.cd -= dt
			if u.cd <= 0:
				u.cd = H.cd * randf_range(0.8, 1.2)
				var e = nearest(u, live_wild(), 9)
				if e:
					steal(e)
					unit_catch(u, e)
			u.node.position = Vector3(u.x, World.ground_y(u.x, u.z), u.z)
			u.node.rotation.y = -u.hd
			return
		"lab":
			u.dish.rotation.y += dt * 1.2
			u.cd -= dt
			if u.ring.visible:
				u.rt += dt
				u.ring.scale = Vector3.ONE * (1 + u.rt * 22)
				u.ring.transparency = clampf(u.rt, 0, 1)
				if u.rt > 1:
					u.ring.visible = false
			if u.cd <= 0:
				u.cd = H.cd
				u.ring.visible = true
				u.rt = 0.0
				u.ring.position = Vector3(u.x, World.ground_y(u.x, u.z) + 0.3, u.z)
				var c = live_wild().filter(func(e): return Vector2(e.x - u.x, e.z - u.z).length() < 24).slice(0, 3)
				for i in c.size():
					var e: Dictionary = c[i]
					get_tree().create_timer(0.2 + i * 0.25).timeout.connect(func():
						if not e.dead and e.cap < 0:
							steal(e)
							unit_catch(u, e))
			u.node.position = Vector3(u.x, World.ground_y(u.x, u.z), u.z)
			u.node.rotation.y = -u.hd
			return
		"agency":
			u.a += dt * 0.11
			var cx = clampf(pl.x, -50, 50)
			var cz = clampf(pl.z, -50, 50)
			move_to(u, cx + cos(u.a) * 26, cz + sin(u.a) * 26, u.speed * 1.3, dt)
			for w in u.wheels:
				w.rotate_object_local(Vector3.UP, dt * 8)
			var on = sin(clock * 10) > 0
			u.lights[0].visible = on
			u.lights[1].visible = not on
			u.cd -= dt
			if u.cd <= 0:
				var e = nearest(u, live_wild(), 5)
				if e:
					u.cd = H.cd
					steal(e)
					unit_catch(u, e)
			u.node.position = Vector3(u.x, World.ground_y(u.x, u.z), u.z)
			u.node.rotation.y = -u.hd
			return
	var moving = false
	var far = Vector2(u.x - pl.x, u.z - pl.z).length()
	if far > 45 and u.state == "idle":
		var a = randf() * TAU
		u.x = pl.x + cos(a) * 30
		u.z = pl.z + sin(a) * 30
	match u.state:
		"idle":
			u.cd -= dt
			u.wt -= dt
			if u.wt <= 0 or Vector2(u.hx - u.x, u.hz - u.z).length() < 0.4:
				var a = randf() * TAU
				u.hx = pl.x + cos(a) * randf_range(6, 20)
				u.hz = pl.z + sin(a) * randf_range(6, 20)
				u.wt = randf_range(2, 5)
			if move_to(u, u.hx, u.hz, u.speed * 0.4, dt) > 0.3:
				moving = true
			if u.cd <= 0:
				var e = nearest(u, free_igs(u.fly), 30)
				if e:
					u.tgt_ig = e
					e.tgt = u
					u.state = "chase"
				else:
					u.cd = 0.5
		"chase":
			var e = u.tgt_ig
			if e == null or e.dead or e.cap >= 0:
				u.state = "idle"
				u.tgt_ig = null
				u.cd = 0.3
			else:
				var d = move_to(u, e.x, e.z, u.speed, dt)
				moving = true
				if d < u.reach + 0.4:
					u.state = "act"
					u.t = 0.0
					e.held = true
		"act":
			u.t += dt
			var e = u.tgt_ig
			var k: float = u.t / 0.6
			if e and not e.dead and e.cap < 0:
				turn_to(u, atan2(e.z - u.z, e.x - u.x), 8, dt)
			if u.net_arm:
				u.net_arm.rotation.z = 1 + k * 3.2 if k < 0.5 else 2.6 - (k - 0.5) * 4.4
			elif u.arms:
				u.arms[0].rotation.z = 1.2 + sin(k * PI) * 0.4
				u.arms[1].rotation.z = 1.2 + sin(k * PI) * 0.4
				u.torso.rotation.z = -sin(k * PI) * 0.35
			elif u.torso:
				u.torso.rotation.z = -sin(k * PI) * 0.5
			if u.fly:
				u.y = 6.0 - sin(minf(k, 1.0) * PI) * 4.0
				u.beam.visible = true
			if u.t >= 0.6:
				if e and not e.dead and e.cap < 0:
					unit_catch(u, e)
				u.state = "idle"
				u.tgt_ig = null
				u.cd = H.cd * randf_range(0.8, 1.2)
				if u.torso:
					u.torso.rotation.z = 0
				if u.fly:
					u.beam.visible = false
	if u.fly:
		for r in u.rot:
			r.rotate_object_local(Vector3.UP, dt * 40)
		if u.state != "act":
			u.y += (6.0 + sin(clock * 2 + u.idx) * 0.3 - u.y) * dt * 3
	walk_anim(u, dt, moving, u.state == "chase")
	u.node.position = Vector3(u.x, World.ground_y(u.x, u.z) + (u.y if u.fly else 0.0), u.z)
	u.node.rotation.y = -u.hd
	if u.fly:
		u.node.rotation.z = -0.12 if (moving and u.state != "act") else 0.0

# ---------- 劇情、小知識、成就 ----------
func next_area() -> void:
	if G.s.area >= D.AREAS.size() - 1:
		return
	G.s.area += 1
	G.s.pop = G.area().pop
	G.calc()
	clear_field()
	world.apply_area(G.area())
	sync_units()
	sfx.play("area")
	ui.toast("抵達%s！每隻賞金大幅提高" % G.area().n)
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
	if G.m.mps > 0:
		G.earn(G.m.mps * real)
		G.s.caught += G.m.cps * real
		if not G.s.endless:
			G.s.pop = maxf(0.0, G.s.pop - G.m.cps * real)
	if started:
		G.s.play += real
	var dt = minf(real, 0.05)
	clock += dt
	var vis = units.filter(func(u): return u.type != "lab").size()
	var live = igs.filter(func(e): return e.cap < 0 and not e.dead).size()
	var A = G.area()
	var frac: float = 0.5 if G.s.endless else G.s.pop / A.pop
	var cap = 0 if (G.s.pop < 1 and not G.s.endless) else maxi(2, ceili((14 + G.m.max * 2 + mini(vis * 2, 36)) * (0.3 + 0.7 * minf(1.0, frac))))
	spawn_acc += dt * (G.m.spawn / 1.2 + vis * 0.3)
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
	for u in units:
		upd_unit(u, dt)
	world.update(dt, cam.position)
	ui_t += real
	ach_t += real
	save_t += real
	if ui_t > 0.2:
		ui_t = 0
		if G.m.trap:
			G.calc()
		ui.refresh()
	if ach_t > 0.5:
		ach_t = 0
		check_ach()
		check_story()
		check_tips()
	if save_t > 5:
		save_t = 0
		G.save_game()
