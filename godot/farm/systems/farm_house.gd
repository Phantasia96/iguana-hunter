## 主角的小屋：Q 版木屋，前面有門（按 E 開關），裡面有床、地毯、小桌和暖光。
## 牆、屋頂、門都一直在；擋在鏡頭和主角之間的那一片會變半透明，屋裡還是有包覆感。
class_name FarmHouse
extends Node3D

@export var size := Vector2(6.4, 5.2)   ## 寬（x）、深（z）
@export var wall_height := 2.5
@export var door_width := 1.3

var door: SwingDoor
var bed: FarmBed
var _parts: Array[Node3D] = []          ## 會擋鏡頭的部分（每面牆、屋頂、門）
var _fade := {}                         ## part -> 目前透明度
var _inside := false

const WALL := Color(0.97, 0.9, 0.8)
const TRIM := Color(0.62, 0.42, 0.3)
const ROOF := Color(0.84, 0.45, 0.42)
const FLOOR := Color(0.78, 0.6, 0.44)

func _mat(c: Color, rough := 0.95) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m

func _box(parent: Node3D, s: Vector3, pos: Vector3, mat: Material, solid := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = s
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	if solid:
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = s
		col.shape = bs
		body.add_child(col)
		mi.add_child(body)
	return mi

func _ready() -> void:
	var hx := size.x / 2
	var hz := size.y / 2
	var h := wall_height
	var t := 0.22
	var wall := _mat(WALL)
	var trim := _mat(TRIM)
	# 地板
	_box(self, Vector3(size.x, 0.08, size.y), Vector3(0, 0.04, 0), _mat(FLOOR), false)
	# 後牆、左右牆
	_parts.append(_box(self, Vector3(size.x, h, t), Vector3(0, h / 2, -hz), wall))
	_parts.append(_box(self, Vector3(t, h, size.y), Vector3(-hx, h / 2, 0), wall))
	_parts.append(_box(self, Vector3(t, h, size.y), Vector3(hx, h / 2, 0), wall))
	# 前牆：門兩邊 + 門上方
	var front := Node3D.new()
	front.name = "Front"
	add_child(front)
	var side_w := (size.x - door_width) / 2
	_box(front, Vector3(side_w, h, t), Vector3(-hx + side_w / 2, h / 2, hz), wall)
	_box(front, Vector3(side_w, h, t), Vector3(hx - side_w / 2, h / 2, hz), wall)
	_box(front, Vector3(door_width, h - 2.15, t), Vector3(0, 2.15 + (h - 2.15) / 2, hz), wall)
	for c in front.get_children():
		_parts.append(c)
	# 四角的圓木柱（Q 版感）
	for cx in [-hx, hx]:
		for cz in [-hz, hz]:
			var post := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.2
			cm.bottom_radius = 0.22
			cm.height = h + 0.1
			post.mesh = cm
			post.material_override = trim
			post.position = Vector3(cx, (h + 0.1) / 2, cz)
			add_child(post)
			_parts.append(post)
	# 窗戶（左右牆各一）
	var glass := _mat(Color(0.7, 0.85, 0.95), 0.3)
	glass.emission_enabled = true
	glass.emission = Color(1.0, 0.85, 0.55)
	glass.emission_energy_multiplier = 0.25
	for sx in [-1, 1]:
		_box(self, Vector3(0.08, 0.9, 1.1), Vector3(sx * (hx + 0.08), 1.45, 0), trim, false)
		_box(self, Vector3(0.1, 0.72, 0.92), Vector3(sx * (hx + 0.1), 1.45, 0), glass, false)
	# 屋頂：三角柱，屋脊沿 x
	var roof := Node3D.new()
	roof.name = "Roof"
	add_child(roof)
	var rm := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(size.y + 0.9, 1.6, size.x + 0.9)
	rm.mesh = pm
	var roof_mat := _mat(ROOF)
	roof_mat.cull_mode = BaseMaterial3D.CULL_DISABLED   # 從屋裡往上看是天花板
	rm.material_override = roof_mat
	rm.rotation.y = PI / 2
	rm.position.y = h + 0.8
	roof.add_child(rm)
	_box(roof, Vector3(0.5, 1.0, 0.5), Vector3(hx * 0.5, h + 1.3, -hz * 0.3), _mat(Color(0.75, 0.55, 0.45)), false)
	_parts.append(roof)
	# 門
	door = SwingDoor.new()
	door.name = "Door"
	door.kind = "door"
	door.width = door_width
	door.position = Vector3(0, 0, hz)
	add_child(door)
	_parts.append(door)
	# 門口的小台階和門牌
	_box(self, Vector3(door_width + 0.5, 0.12, 0.6), Vector3(0, 0.06, hz + 0.35), trim, false)
	# 屋內：床、地毯、小桌、檯燈
	bed = FarmBed.new()
	bed.name = "Bed"
	bed.position = Vector3(-hx + 0.9, 0, -hz + 1.25)
	add_child(bed)
	var rug := MeshInstance3D.new()
	var rc := CylinderMesh.new()
	rc.top_radius = 1.0
	rc.bottom_radius = 1.0
	rc.height = 0.03
	rug.mesh = rc
	rug.material_override = _mat(Color(0.93, 0.68, 0.7))
	rug.position = Vector3(0.6, 0.1, 0.4)
	rug.scale = Vector3(1.2, 1, 0.9)
	add_child(rug)
	var table := MeshInstance3D.new()
	var tc := CylinderMesh.new()
	tc.top_radius = 0.45
	tc.bottom_radius = 0.3
	tc.height = 0.7
	table.mesh = tc
	table.material_override = trim
	table.position = Vector3(hx - 0.8, 0.35, -hz + 0.8)
	add_child(table)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.8, 0.55)
	lamp.light_energy = 1.2
	lamp.omni_range = 4.5
	lamp.position = Vector3(hx - 0.8, 1.2, -hz + 0.8)
	add_child(lamp)
	var bulb := MeshInstance3D.new()
	var bs := SphereMesh.new()
	bs.radius = 0.14
	bs.height = 0.28
	bulb.mesh = bs
	var bmat := _mat(Color(1, 0.9, 0.7))
	bmat.emission_enabled = true
	bmat.emission = Color(1, 0.8, 0.5)
	bmat.emission_energy_multiplier = 2.0
	bulb.material_override = bmat
	bulb.position = Vector3(hx - 0.8, 0.85, -hz + 0.8)
	add_child(bulb)
	# 偵測主角進屋
	var area := Area3D.new()
	var ac := CollisionShape3D.new()
	var abox := BoxShape3D.new()
	abox.size = Vector3(size.x - 0.3, 2.0, size.y - 0.3)
	ac.shape = abox
	ac.position.y = 1.0
	area.add_child(ac)
	add_child(area)
	area.body_entered.connect(func(b): if b.is_in_group("player"): _set_inside(true))
	area.body_exited.connect(func(b): if b.is_in_group("player"): _set_inside(false))

func _set_inside(v: bool) -> void:
	_inside = v

## 每一格：鏡頭到主角的視線穿過哪片牆／屋頂，那片就淡成半透明；其他恢復
func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if cam == null or pl == null:
		return
	var from := cam.global_position
	var to := pl.global_position + Vector3(0, 0.9, 0)
	if from.distance_to(global_position) > 14.0 and not _inside:
		return
	for part in _parts:
		var block := false
		for mi: MeshInstance3D in _meshes(part):
			var box := mi.global_transform * mi.get_aabb()
			if box.grow(0.15).intersects_segment(from, to):
				block = true
				break
		var want := 0.75 if block else 0.0
		var cur: float = _fade.get(part, 0.0)
		cur = move_toward(cur, want, delta * 4.0)
		if not is_equal_approx(cur, _fade.get(part, 0.0)):
			_fade[part] = cur
			for mi: MeshInstance3D in _meshes(part):
				mi.transparency = cur

func _meshes(part: Node3D) -> Array:
	if part is MeshInstance3D:
		return [part] + part.find_children("*", "MeshInstance3D", true, false)
	return part.find_children("*", "MeshInstance3D", true, false)

## 現在半透明的部分（測試用）
func faded_parts() -> Array:
	return _parts.filter(func(p): return _fade.get(p, 0.0) > 0.4)

func is_player_inside() -> bool:
	return _inside
