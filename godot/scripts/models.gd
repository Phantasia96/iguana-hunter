# 用基本形狀組合出綠鬣蜥、獵人、狗、無人機、卡車等模型
class_name Models
extends RefCounted

static var _mats := {}
static var SPH: SphereMesh
static var SPHL: SphereMesh
static var BOX: BoxMesh
static var CYL: CylinderMesh
static var CONE: CylinderMesh
static var net_tex: ImageTexture

static func init() -> void:
	SPH = SphereMesh.new(); SPH.radius = 1; SPH.height = 2; SPH.radial_segments = 14; SPH.rings = 8
	SPHL = SphereMesh.new(); SPHL.radius = 1; SPHL.height = 2; SPHL.radial_segments = 8; SPHL.rings = 5
	BOX = BoxMesh.new()
	CYL = CylinderMesh.new(); CYL.top_radius = 1; CYL.bottom_radius = 1; CYL.height = 1; CYL.radial_segments = 10; CYL.rings = 1
	CONE = CylinderMesh.new(); CONE.top_radius = 0; CONE.bottom_radius = 1; CONE.height = 1; CONE.radial_segments = 10; CONE.rings = 1
	var img = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	for i in 64:
		for k in [0, 1, 32, 33]:
			img.set_pixel(i, k, Color(1, 1, 1, 0.95))
			img.set_pixel(k, i, Color(1, 1, 1, 0.95))
	img.generate_mipmaps()
	net_tex = ImageTexture.create_from_image(img)

static func mat(c: Color, o := {}) -> StandardMaterial3D:
	var key = c.to_html() + str(o)
	if _mats.has(key):
		return _mats[key]
	var m = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = o.get("rough", 0.8)
	m.metallic = o.get("metal", 0.0)
	if o.has("emit"):
		m.emission_enabled = true
		m.emission = o.emit
		m.emission_energy_multiplier = o.get("emit_e", 1.0)
	if o.get("glow", false):
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.no_depth_test = false
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if o.has("alpha"):
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a = o.alpha
	if o.get("double", false):
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if o.get("vcol", false):
		m.vertex_color_use_as_albedo = true
	_mats[key] = m
	return m

static func net_mat() -> StandardMaterial3D:
	if _mats.has("net"):
		return _mats.net
	if ResourceLoader.exists(SCENE_DIR + "net_mat.tres"):
		_mats.net = load(SCENE_DIR + "net_mat.tres")
		return _mats.net
	var m = StandardMaterial3D.new()
	m.albedo_texture = net_tex
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.4
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.uv1_scale = Vector3(3, 3, 1)
	m.roughness = 0.9
	_mats.net = m
	return m

static func mi(mesh: Mesh, m: Material, scl := Vector3.ONE, pos := Vector3.ZERO, shadow := true) -> MeshInstance3D:
	var x = MeshInstance3D.new()
	x.mesh = mesh
	x.material_override = m
	x.scale = scl
	x.position = pos
	x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return x

static func box(w: float, h: float, d: float, m: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	return mi(BOX, m, Vector3(w, h, d), pos)

static func sph(r: float, m: Material, pos := Vector3.ZERO, lo := false) -> MeshInstance3D:
	return mi(SPHL if lo else SPH, m, Vector3.ONE * r, pos)

static func cyl(r: float, h: float, m: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	return mi(CYL, m, Vector3(r, h, r), pos)

static func pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var p = Node3D.new()
	p.position = pos
	parent.add_child(p)
	return p

# ---------- 綠鬣蜥 ----------
const TAILN := 7
const TAILL := 0.55

static func iguana(P: Dictionary, gold: bool) -> Dictionary:
	var ex = {emit=Color("6a4a00"), emit_e=0.6, metal=0.4, rough=0.35} if gold else {rough=0.6}
	var M1 = mat(P.c, ex)
	var M2 = mat(P.c2, ex)
	var MD = mat(P.dw, {rough=0.7})
	var g = Node3D.new()
	var body = pivot(g, Vector3.ZERO)
	body.name = "Body"
	body.add_child(sph(1, M1, Vector3(0, 0.5, 0)))
	body.get_child(-1).scale = Vector3(1.3, 0.48, 0.55)
	# 背上的棘刺
	for i in 10:
		var x = -1.05 + i * 0.27
		var h = 0.3 if (i > 1 and i < 8) else 0.18
		var sp = mi(CONE, M2, Vector3(0.07, h, 0.04), Vector3(x, 0.92 + h * 0.5, 0))
		body.add_child(sp)
	var head = pivot(body, Vector3(1.35, 0.66, 0))
	head.name = "Head"
	head.add_child(sph(1, M1)); head.get_child(-1).scale = Vector3(0.55, 0.36, 0.38)
	head.add_child(sph(1, M1, Vector3(0.42, -0.05, 0))); head.get_child(-1).scale = Vector3(0.32, 0.24, 0.27)
	for sgn in [-1, 1]:
		head.add_child(sph(0.075, mat(Color("151515"), {rough=0.2}), Vector3(0.2, 0.13, sgn * 0.27), true))
		var cheek = sph(1, mat(Color("f2f2ea")), Vector3(-0.08, -0.08, sgn * 0.35), true)
		cheek.scale = Vector3(0.12, 0.12, 0.04)
		head.add_child(cheek)
	var dwl = sph(1, MD, Vector3(0.05, -0.34, 0)); dwl.scale = Vector3(0.3, 0.26, 0.05); head.add_child(dwl)
	var legs = []
	for lp in [[0.68, 0.44], [0.68, -0.44], [-0.6, 0.44], [-0.6, -0.44]]:
		var p = pivot(body, Vector3(lp[0], 0.42, lp[1]))
		p.rotation.x = -0.5 if lp[1] > 0 else 0.5
		p.name = "Leg%d" % (legs.size() + 1)
		p.add_child(box(0.13, 0.5, 0.13, M1, Vector3(0, -0.22, 0)))
		p.add_child(box(0.24, 0.06, 0.16, M2, Vector3(0.06, -0.46, 0)))
		legs.append(p)
	var tail = []
	var par: Node3D = body
	for i in TAILN:
		var sgp = pivot(par, Vector3(-TAILL, 0, 0) if i > 0 else Vector3(-1.18, 0.5, 0))
		sgp.rotation.z = -0.03 if i > 0 else 0.22
		sgp.name = "Tail%d" % (i + 1)
		var r0 = 0.24 * (1.0 - float(i) / TAILN) + 0.03
		var seg = CylinderMesh.new()
		seg.top_radius = 0.24 * (1.0 - float(i + 1) / TAILN) + 0.03
		seg.bottom_radius = r0
		seg.height = TAILL
		seg.radial_segments = 8
		var s = mi(seg, M2 if i % 2 else M1)
		s.rotation.z = PI / 2
		s.position = Vector3(-TAILL / 2, 0, 0)
		sgp.add_child(s)
		tail.append(sgp)
		par = sgp
	var spark: Node3D = null
	if gold:
		spark = sph(0.3, mat(Color(1, 0.95, 0.6, 0.9), {glow=true}), Vector3(0.3, 2.2, 0), true)
		spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spark.name = "Spark"
		g.add_child(spark)
	return {node=g, body=body, head=head, legs=legs, tail=tail, spark=spark}

static func net_dome() -> MeshInstance3D:
	var sm = SphereMesh.new()
	sm.radius = 1.4; sm.height = 1.4; sm.is_hemisphere = true; sm.radial_segments = 16; sm.rings = 6
	return mi(sm, net_mat(), Vector3.ONE, Vector3.ZERO, false)

# ---------- 人物 ----------
static func person(o: Dictionary) -> Dictionary:
	var g = Node3D.new()
	var P = {node=g}
	var skin = mat(Color("f0c39a"), {rough=0.7})
	var pants = mat(o.pants)
	var shirt = mat(o.shirt)
	var black = mat(Color("1b1b1b"))
	P.legs = []
	for sgn in [-1, 1]:
		var p = pivot(g, Vector3(0, 0.9, sgn * 0.14))
		p.name = "Leg%d" % (P.legs.size() + 1)
		p.add_child(box(0.22, 0.9, 0.22, pants, Vector3(0, -0.45, 0)))
		p.add_child(box(0.3, 0.12, 0.24, black, Vector3(0.05, -0.88, 0)))
		P.legs.append(p)
	var torso = pivot(g, Vector3(0, 0.9, 0))
	torso.name = "Torso"
	P.torso = torso
	torso.add_child(box(0.34, 0.8, 0.56, shirt, Vector3(0, 0.42, 0)))
	if o.has("vest"):
		torso.add_child(box(0.38, 0.6, 0.6, mat(o.vest), Vector3(0, 0.48, 0)))
		torso.add_child(box(0.39, 0.08, 0.61, mat(Color("f2f2f2"), {emit=Color("666666")}), Vector3(0, 0.42, 0)))
	torso.add_child(sph(0.24, skin, Vector3(0, 1.08, 0)))
	for sgn in [-1, 1]:
		torso.add_child(sph(0.035, black, Vector3(0.21, 1.12, sgn * 0.09), true))
	match o.get("hat", ""):
		"cap":
			torso.add_child(cyl(0.26, 0.14, mat(o.hatC), Vector3(0, 1.24, 0)))
			torso.add_child(box(0.3, 0.04, 0.36, mat(o.hatC), Vector3(0.24, 1.19, 0)))
		"brim":
			torso.add_child(cyl(0.5, 0.04, mat(o.hatC), Vector3(0, 1.24, 0)))
			torso.add_child(cyl(0.25, 0.24, mat(o.hatC), Vector3(0, 1.36, 0)))
		"helmet":
			var hm = sph(0.28, mat(o.hatC), Vector3(0, 1.2, 0))
			hm.scale.y = 0.2
			torso.add_child(hm)
	P.arms = []
	for sgn in [-1, 1]:
		var p = pivot(torso, Vector3(0, 0.74, sgn * 0.37))
		p.name = "Arm%d" % (P.arms.size() + 1)
		p.add_child(box(0.16, 0.66, 0.16, shirt, Vector3(0, -0.3, 0)))
		p.add_child(sph(0.09, skin, Vector3(0, -0.66, 0), true))
		P.arms.append(p)
	P.net_arm = null
	if o.get("net", false):
		var a: Node3D = P.arms[1]
		var np = cyl(0.035, 1.5, mat(Color("8a6a3a")), Vector3(0, -1.35, 0))
		np.name = "NetPole"
		a.add_child(np)
		var tor = TorusMesh.new(); tor.inner_radius = 0.29; tor.outer_radius = 0.33; tor.rings = 16; tor.ring_segments = 6
		var ring = mi(tor, mat(Color("dddddd"), {metal=0.6, rough=0.3}), Vector3.ONE, Vector3(0, -2.12, 0))
		a.add_child(ring)
		var bag = mi(CONE, net_mat(), Vector3(0.32, 0.5, 0.32), Vector3(0, -2.12, -0.25), false)
		bag.rotation.x = -PI / 2
		a.add_child(bag)
		P.net_arm = a
	P.beam = null
	if o.get("lamp", false):
		torso.add_child(sph(0.07, mat(Color("ffffcc"), {emit=Color("ffffaa"), emit_e=3.0}), Vector3(0.24, 1.2, 0), true))
		var sl = SpotLight3D.new()
		sl.position = Vector3(0.26, 1.2, 0)
		sl.rotation = Vector3(0, -PI / 2, 0)
		sl.rotate_object_local(Vector3.RIGHT, -0.45)
		sl.spot_range = 9; sl.spot_angle = 22; sl.light_energy = 2.5; sl.light_color = Color("fff2c0")
		torso.add_child(sl)
	P.tl = null
	return P

static func dog() -> Dictionary:
	var g = Node3D.new()
	var P = {node=g, arms=null, net_arm=null, beam=null}
	var fur = mat(Color("9a6a3a"))
	var dark = mat(Color("5a3a1e"))
	var black = mat(Color("1b1b1b"))
	var torso = pivot(g, Vector3.ZERO)
	torso.name = "Torso"
	P.torso = torso
	torso.add_child(box(1, 0.42, 0.38, fur, Vector3(0, 0.62, 0)))
	torso.add_child(box(0.38, 0.34, 0.32, fur, Vector3(0.62, 0.88, 0)))
	torso.add_child(box(0.24, 0.16, 0.2, dark, Vector3(0.86, 0.82, 0)))
	for sgn in [-1, 1]:
		torso.add_child(box(0.08, 0.2, 0.1, dark, Vector3(0.55, 1.08, sgn * 0.12)))
		torso.add_child(sph(0.035, black, Vector3(0.81, 0.94, sgn * 0.09), true))
	var tl = pivot(torso, Vector3(-0.5, 0.78, 0))
	tl.name = "TailWag"
	var tb = box(0.08, 0.08, 0.45, fur, Vector3(-0.1, 0.12, 0))
	tb.rotation = Vector3(0.0, PI / 2, 0.6)
	tl.add_child(tb)
	P.tl = tl
	torso.add_child(box(0.1, 0.38, 0.4, mat(Color("d23c3c")), Vector3(0.42, 0.78, 0)))
	P.legs = []
	for lp in [[0.36, 0.13], [0.36, -0.13], [-0.36, 0.13], [-0.36, -0.13]]:
		var p = pivot(g, Vector3(lp[0], 0.48, lp[1]))
		p.name = "Leg%d" % (P.legs.size() + 1)
		p.add_child(box(0.12, 0.46, 0.12, fur, Vector3(0, -0.23, 0)))
		P.legs.append(p)
	return P

static func drone() -> Dictionary:
	var g = Node3D.new()
	var P = {node=g, legs=null, arms=null, torso=null, net_arm=null, tl=null}
	var dk = mat(Color("2c3035"), {rough=0.4})
	var wh = mat(Color("e8e8e8"), {rough=0.3})
	g.add_child(box(0.7, 0.2, 0.7, wh))
	g.add_child(sph(0.14, dk, Vector3(0.25, -0.15, 0), true))
	P.rot = []
	for xz in [[1, 1], [1, -1], [-1, 1], [-1, -1]]:
		var a = box(0.9, 0.06, 0.08, dk, Vector3(xz[0] * 0.4, 0, xz[1] * 0.4))
		a.rotation.y = -atan2(xz[1], xz[0])
		g.add_child(a)
		var r = box(0.75, 0.02, 0.08, mat(Color("99a0a8")), Vector3(xz[0] * 0.72, 0.1, xz[1] * 0.72))
		r.name = "Rotor%d" % (P.rot.size() + 1)
		g.add_child(r)
		P.rot.append(r)
		g.add_child(sph(0.05, mat(Color("55ff77") if xz[0] > 0 else Color("ff4444"), {emit=Color("55ff77") if xz[0] > 0 else Color("ff4444"), emit_e=3.0}), Vector3(xz[0] * 0.72, -0.05, xz[1] * 0.72), true))
	var cone = CylinderMesh.new(); cone.top_radius = 0.02; cone.bottom_radius = 0.8; cone.height = 3; cone.cap_top = false; cone.cap_bottom = false
	var beam = mi(cone, mat(Color(1, 0.42, 0.29, 0.25), {glow=true}), Vector3.ONE, Vector3(0, -1.5, 0), false)
	beam.visible = false
	beam.name = "Beam"
	g.add_child(beam)
	P.beam = beam
	return P

static func fence() -> Dictionary:
	var g = Node3D.new()
	var post = mat(Color("6b4a2e"))
	for x in [-1.5, 0.0, 1.5]:
		g.add_child(cyl(0.07, 1.4, post, Vector3(x, 0.7, 0)))
	var pm = PlaneMesh.new(); pm.size = Vector2(3, 1.2); pm.orientation = PlaneMesh.FACE_Z
	var netm = mi(pm, net_mat(), Vector3.ONE, Vector3(0, 0.7, 0), false)
	netm.name = "Net"
	g.add_child(netm)
	return {node=g, net=netm}

static func lab() -> Dictionary:
	var g = Node3D.new()
	g.add_child(box(3, 1.8, 2.2, mat(Color("f1f1ea")), Vector3(0, 0.9, 0)))
	g.add_child(box(3.3, 0.25, 2.5, mat(Color("2f8f7f")), Vector3(0, 1.9, 0)))
	g.add_child(box(0.05, 0.5, 1.6, mat(Color("7fd3ff"), {emit=Color("2a6a8a"), rough=0.1}), Vector3(1.52, 1.1, 0)))
	g.add_child(box(0.05, 1, 0.6, mat(Color("4a5a6a")), Vector3(1.52, 0.5, -0.7)))
	g.add_child(cyl(0.05, 1.4, mat(Color("999999"), {metal=0.6}), Vector3(-0.8, 2.7, 0.5)))
	g.add_child(box(0.05, 0.45, 1.4, mat(Color("2f6b28")), Vector3(1.53, 1.65, 0)))
	var dish = pivot(g, Vector3(-0.8, 3.4, 0.5))
	dish.name = "Dish"
	var sm = SphereMesh.new(); sm.radius = 0.5; sm.height = 0.5; sm.is_hemisphere = true
	var d = mi(sm, mat(Color("dddddd"), {double=true, metal=0.5}))
	d.rotation.z = PI / 2 + 0.5
	dish.add_child(d)
	var rm = TorusMesh.new(); rm.inner_radius = 0.95; rm.outer_radius = 1.0; rm.rings = 48; rm.ring_segments = 4
	var ring = mi(rm, mat(Color(0.5, 1, 0.82, 0.7), {glow=true}), Vector3.ONE, Vector3.ZERO, false)
	ring.visible = false
	return {node=g, dish=dish, ring=ring}

static func truck() -> Dictionary:
	var g = Node3D.new()
	var dk = mat(Color("222222"))
	g.add_child(box(1.2, 1.1, 1.5, mat(Color("f4f4f0"), {rough=0.4}), Vector3(1.1, 0.95, 0)))
	g.add_child(box(0.05, 0.45, 1.3, mat(Color("7fc8e8"), {rough=0.1, metal=0.3}), Vector3(1.71, 1.15, 0)))
	g.add_child(box(2.2, 0.9, 1.6, mat(Color("2f8a3f"), {rough=0.5}), Vector3(-0.6, 0.85, 0)))
	var cage = mi(BOX, net_mat(), Vector3(2, 0.8, 1.5), Vector3(-0.6, 1.7, 0), false)
	g.add_child(cage)
	var lights = []
	for c in [Color("ff3030"), Color("3060ff")]:
		var l = sph(0.12, mat(c, {emit=c, emit_e=4.0}), Vector3(1.1, 1.6, 0.35 if lights.is_empty() else -0.35), true)
		l.name = "Light%d" % (lights.size() + 1)
		g.add_child(l)
		lights.append(l)
	var wheels = []
	for xz in [[1.1, 0.8], [1.1, -0.8], [-1, 0.8], [-1, -0.8]]:
		var w = mi(CYL, dk, Vector3(0.38, 0.25, 0.38), Vector3(xz[0], 0.38, xz[1]))
		w.rotation.x = PI / 2
		w.name = "Wheel%d" % (wheels.size() + 1)
		g.add_child(w)
		wheels.append(w)
	return {node=g, lights=lights, wheels=wheels}

# ---------- 第一人稱的捕網 ----------
static func viewmodel() -> Node3D:
	var vm = Node3D.new()
	# pole runs from the hand to the tip; hoop and bag are placed from the tip so they stay joined
	var p0 = Vector3(0, -0.24, -0.16)
	var tip = Vector3(0, 0.3, -1.3)
	var d = (tip - p0).normalized()
	var ln = p0.distance_to(tip)
	var pole = cyl(0.02, ln, mat(Color("8a6a3a"), {rough=0.6}), (p0 + tip) * 0.5)
	pole.rotation.x = atan2(d.z, d.y)
	vm.add_child(pole)
	var metal = mat(Color("d8d8d8"), {metal=0.7, rough=0.3})
	# hoop: axis tilted toward the camera, bottom edge sitting on the pole tip
	var ra = -0.35
	var axis = Vector3(0, cos(PI / 2 + ra), sin(PI / 2 + ra))
	var up_in = Vector3(0, sin(PI / 2 + ra), -cos(PI / 2 + ra))
	var R = 0.17
	var rc = tip + up_in * R
	var tor = TorusMesh.new(); tor.inner_radius = R - 0.012; tor.outer_radius = R + 0.012; tor.rings = 32; tor.ring_segments = 8
	var ring = mi(tor, metal, Vector3.ONE, rc)
	ring.rotation.x = PI / 2 + ra
	vm.add_child(ring)
	# metal collar joining pole and hoop
	var col = cyl(0.03, 0.12, metal, tip - d * 0.04)
	col.rotation.x = pole.rotation.x
	vm.add_child(col)
	# net bag hangs away from the camera, its rim on the hoop
	var bd = -axis
	var bh = 0.36
	var bag = mi(CONE, net_mat(), Vector3(R, bh, R), rc + bd * bh * 0.5, false)
	bag.rotation.x = atan2(bd.z, bd.y)
	vm.add_child(bag)
	vm.add_child(sph(0.07, mat(Color("f0c39a")), Vector3(0, -0.2, -0.25)))
	var sl = cyl(0.085, 0.4, mat(Color("2f8a3f")), Vector3(0, -0.25, -0.02))
	sl.rotation.x = PI / 2.2
	vm.add_child(sl)
	for c in vm.get_children():
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return vm

# ---------- 場景檔（res://models/*.tscn）----------
# 每個模型都可以存成 .tscn，在 Godot 編輯器裡直接打開修改。
# 遊戲會優先讀取 .tscn；檔案不存在時才用上面的程式碼產生。
# 會動的零件靠「節點名稱」找到（Body、Head、Leg1、Tail1、Arm1、Torso…），改名會讓動畫失效。
const SCENE_DIR := "res://models/"
const IGUANA_IDS := ["iguana_baby", "iguana_adult", "iguana_orange", "iguana_giant"]
const NAMES := {
	"iguana_baby": "幼蜥", "iguana_adult": "成蜥", "iguana_orange": "橘色雄蜥", "iguana_giant": "巨蜥", "iguana_gold": "金色綠鬣蜥",
	"hunter_vol": "社區志工", "hunter_pro": "獵蜥達人", "hunter_dog": "捕蜥犬", "hunter_night": "夜間巡邏隊",
	"hunter_drone": "熱感應無人機", "hunter_fence": "河道圍網", "hunter_lab": "生態研究站", "hunter_agency": "國家捕蜥署卡車",
	"net_viewmodel": "第一人稱捕網",
}

static func build(id: String) -> Node3D:
	match id:
		"iguana_gold": return iguana(D.GOLD, true).node
		"hunter_vol": return person({shirt=Color("3f7fbf"), pants=Color("3a3f55"), vest=Color("ff8a2b"), hat="cap", hatC=Color("2f8a3f"), net=true}).node
		"hunter_pro": return person({shirt=Color("c9b27a"), pants=Color("6a5a3a"), hat="brim", hatC=Color("8a6a3a")}).node
		"hunter_dog": return dog().node
		"hunter_night": return person({shirt=Color("26355a"), pants=Color("1e2840"), hat="helmet", hatC=Color("1e2840"), lamp=true, net=true}).node
		"hunter_drone": return drone().node
		"hunter_fence": return fence().node
		"hunter_lab": return lab().node
		"hunter_agency": return truck().node
		"net_viewmodel": return viewmodel()
	var i = IGUANA_IDS.find(id)
	return iguana(D.TYPES[maxi(i, 0)], false).node

static func make(id: String) -> Node3D:
	var path = SCENE_DIR + id + ".tscn"
	if ResourceLoader.exists(path):
		var ps = load(path) as PackedScene
		if ps:
			return ps.instantiate()
	return build(id)

static func _f(g: Node, n: String) -> Node3D:
	return g.find_child(n, true, false) as Node3D

static func _list(g: Node, base: String) -> Array:
	var out = []
	var i = 1
	while true:
		var n = _f(g, base + str(i))
		if n == null:
			break
		out.append(n)
		i += 1
	return out

# 綠鬣蜥：依種類取得模型與會動的零件
static func iguana_rig(ty: Dictionary, gold: bool) -> Dictionary:
	var id = "iguana_gold" if gold else IGUANA_IDS[maxi(D.TYPES.find(ty), 0)]
	var g = make(id)
	return {node=g, body=_f(g, "Body"), head=_f(g, "Head"), legs=_list(g, "Leg"), tail=_list(g, "Tail"), spark=_f(g, "Spark")}

# 獵人：依編號取得模型與會動的零件
static func unit_rig(hid: String) -> Dictionary:
	var g = make("hunter_" + hid)
	var P = {node=g}
	var legs = _list(g, "Leg")
	P.legs = legs if legs.size() > 0 else null
	var arms = _list(g, "Arm")
	P.arms = arms if arms.size() > 0 else null
	P.torso = _f(g, "Torso")
	P.net_arm = arms[1] if arms.size() > 1 and _f(arms[1], "NetPole") else null
	P.tl = _f(g, "TailWag")
	P.beam = _f(g, "Beam")
	var rot = _list(g, "Rotor")
	if rot.size() > 0:
		P.rot = rot
	var wh = _list(g, "Wheel")
	if wh.size() > 0:
		P.wheels = wh
		P.lights = _list(g, "Light")
	if hid == "fence":
		P.net = _f(g, "Net")
	if hid == "lab":
		P.dish = _f(g, "Dish")
		var rm = TorusMesh.new(); rm.inner_radius = 0.95; rm.outer_radius = 1.0; rm.rings = 48; rm.ring_segments = 4
		var ring = mi(rm, mat(Color(0.5, 1, 0.82, 0.7), {glow=true}), Vector3.ONE, Vector3.ZERO, false)
		ring.visible = false
		P.ring = ring
	return P
