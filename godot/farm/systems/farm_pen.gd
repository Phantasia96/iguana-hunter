## 動物圈：一塊長方形範圍，裡面的動物在範圍內走動，可以有一個食槽。
## 動物是這個節點的子節點；存檔時整欄動物一起存，讀檔時重建。
class_name FarmPen
extends Node3D

@export var species := "chicken"
@export var size := Vector2(6, 5)
@export var start_count := 2
@export var build_fence := true
@export var gate_side := 2            ## 0 北 1 東 2 南 3 西

var _counter := 0
var gate: SwingDoor                   ## 柵門（按 E 開關）

func _enter_tree() -> void:
	add_to_group("farm_pen")
	add_to_group("farm_saveable")

func _ready() -> void:
	if build_fence:
		_build_fence()
	for i in start_count:
		add_animal(species)

func animals() -> Array:
	return get_children().filter(func(c): return c is FarmAnimal)

func hungry_animals() -> Array:
	return animals().filter(func(a: FarmAnimal): return not a.fed_today and a.species != "dog")

func trough() -> Node:
	for c in get_children():
		if c.has_method("fill"):
			return c
	return null

## 圈內隨機一點（本地座標）
func random_point() -> Vector3:
	var m := 0.6
	return Vector3(randf_range(-size.x / 2 + m, size.x / 2 - m), 0, randf_range(-size.y / 2 + m, size.y / 2 - m))

## 把一點限制在圈內（本地座標）
func clamp_point(p: Vector3) -> Vector3:
	var m := 0.5
	return Vector3(clampf(p.x, -size.x / 2 + m, size.x / 2 - m), p.y, clampf(p.z, -size.y / 2 + m, size.y / 2 - m))

func add_animal(sp: String = species, d: Dictionary = {}) -> FarmAnimal:
	var a := FarmAnimal.new()
	a.species = sp
	_counter += 1
	a.animal_id = "%s/%s_%d" % [name, sp, _counter]
	a.name = "%s_%d" % [sp.capitalize(), _counter]
	a.pen = self
	a.position = random_point()
	a.rotation.y = randf() * TAU
	add_child(a)
	if not d.is_empty():
		a.load_save_data(d)
	return a

func _build_fence() -> void:
	var fence: PackedScene = load(FarmData.FARM + "farm_fence.glb")
	var post: PackedScene = load(FarmData.FARM + "farm_fence_post.glb")
	var holder := Node3D.new()
	holder.name = "Fence"
	add_child(holder)
	var hx := size.x / 2
	var hz := size.y / 2
	# 四條邊：起點、方向、長度
	var sides := [[Vector3(-hx, 0, -hz), Vector3.RIGHT, size.x], [Vector3(hx, 0, -hz), Vector3.BACK, size.y],
		[Vector3(hx, 0, hz), Vector3.LEFT, size.x], [Vector3(-hx, 0, hz), Vector3.FORWARD, size.y]]
	for si in 4:
		var start: Vector3 = sides[si][0]
		var dir: Vector3 = sides[si][1]
		var length: float = sides[si][2]
		var n := maxi(1, int(round(length / 2.0)))
		var seg := length / n
		for i in n:
			var is_gate := si == gate_side and i == n / 2
			var center := start + dir * (seg * (i + 0.5))
			if is_gate:
				# 柵門：按 E 開關，關著時擋人；本地 +z 朝圈內，所以門往裡開
				gate = SwingDoor.new()
				gate.name = "Gate"
				gate.width = seg
				gate.position = center
				gate.rotation.y = atan2(-dir.z, dir.x)
				holder.add_child(gate)
				continue
			var f: Node3D = fence.instantiate()
			f.position = center
			f.rotation.y = atan2(-dir.z, dir.x)
			f.scale.x = seg / 2.0
			holder.add_child(f)
			_fence_wall(holder, center, dir, seg)
		var p: Node3D = post.instantiate()
		p.position = start
		holder.add_child(p)

## 一段圍欄的碰撞牆（柵門自己有碰撞）
func _fence_wall(holder: Node3D, center: Vector3, dir: Vector3, length: float) -> void:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(length + 0.1, 1.2, 0.25)
	col.shape = bs
	col.position.y = 0.6
	body.add_child(col)
	body.position = center
	body.rotation.y = atan2(-dir.z, dir.x)
	holder.add_child(body)

func get_save_data() -> Dictionary:
	var list := []
	for a: FarmAnimal in animals():
		list.append(a.get_save_data())
	var t := trough()
	return {animals = list, counter = _counter, trough = t.get_save_data() if t else {},
		gate_open = gate.is_open if gate else false}

func load_save_data(d: Dictionary) -> void:
	for a in animals():
		remove_child(a)
		a.queue_free()
	_counter = int(d.get("counter", 0))
	for ad in d.get("animals", []):
		add_animal(ad.get("species", species), ad)
	_counter = int(d.get("counter", _counter))
	if gate:
		gate.set_open(bool(d.get("gate_open", false)), true)
	var t := trough()
	if t and d.has("trough"):
		t.load_save_data(d.trough)
