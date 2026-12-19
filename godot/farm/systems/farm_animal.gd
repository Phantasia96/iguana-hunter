## 一隻農場動物：在圍欄裡走來走去，餵食、撫摸、收產品。
## 腐化系統直接改 corruption_points / corruption_level / value_mult。
class_name FarmAnimal
extends Node3D

signal fed(animal: FarmAnimal, item_id: String)
signal petted(animal: FarmAnimal)
signal product_collected(animal: FarmAnimal, item_key: String)

@export var species := "chicken"
@export var animal_id := ""
@export var nickname := ""

var hearts := 2.0                     ## 好感度 0~10，到 6 會產高級產品
var fed_today := false
var petted_today := false
var days_since_product := 0
var product_ready := ""               ## 準備好可以收的產品 id（"" = 沒有）
var corruption_points := 0.0          ## 隱藏的腐化點數（腐化系統管理）
var value_mult := 1.0                 ## 產品價值倍率（腐化系統管理）
var corruption_level := 0:
	set(v):
		v = clampi(v, 0, 4)
		if v != corruption_level:
			corruption_level = v
			if is_inside_tree():
				_load_model()

var pen: Node3D                       ## FarmPen，走動範圍
var model: Node3D
var anim: AnimationPlayer
var _target := Vector3.ZERO
var _wait := 0.0
var _bubble: Node3D
var _bob := 0.0

func _enter_tree() -> void:
	add_to_group("farm_interactable")
	add_to_group("farm_animal")
	add_to_group("farm_daily")

func _ready() -> void:
	if animal_id == "":
		animal_id = "%s_%d" % [species, randi() % 1000000]
	_load_model()
	_make_bubble()
	if species != "":
		var body := FarmMesh.add_solid(self, 0.7)
		body.collision_layer = 1
	_target = position
	_wait = randf() * 2.0

func data() -> Dictionary:
	return FarmData.ANIMALS.get(species, FarmData.ANIMALS.chicken)

func display_name() -> String:
	return nickname if nickname != "" else tr(data().name)

# ---------- 模型 ----------

func model_path() -> String:
	var base: String = FarmData.FARM + data().model
	if corruption_level > 0:
		var p := "%s_c%d.glb" % [base, mini(corruption_level, 3)]
		if ResourceLoader.exists(p):
			return p
	return base + ".glb"

func _load_model() -> void:
	if model:
		model.queue_free()
	model = (load(model_path()) as PackedScene).instantiate()
	model.name = "Model"
	add_child(model)
	model.scale = Vector3.ONE * data().scale
	# 讓腳踩在地上（模型原點在身體中間）
	var box := _local_aabb(model)
	model.position.y = -box.position.y
	var aps := model.find_children("*", "AnimationPlayer", true, false)
	anim = aps[0] if aps.size() > 0 else null
	_play("idle")

func _local_aabb(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var inv := global_transform.affine_inverse() if is_inside_tree() else Transform3D.IDENTITY
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var t := inv * m.global_transform if is_inside_tree() else Transform3D.IDENTITY
		var b := t * m.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out

func _play(n: String) -> void:
	if anim and anim.has_animation(n) and anim.current_animation != n:
		anim.play(n, 0.2)

func _make_bubble() -> void:
	_bubble = Sprite3D.new()
	_bubble.name = "ProductBubble"
	(_bubble as Sprite3D).billboard = BaseMaterial3D.BILLBOARD_ENABLED
	(_bubble as Sprite3D).pixel_size = 0.006
	(_bubble as Sprite3D).no_depth_test = false
	(_bubble as Sprite3D).shaded = false
	add_child(_bubble)
	_bubble.position.y = _local_aabb(model).end.y + 0.4
	_update_bubble()

static var _bubble_tex := {}

## 畫一個 Q 版泡泡：白底、咖啡色邊、中間一顆產品顏色的蛋形
static func bubble_texture(col: Color) -> Texture2D:
	var key := col.to_html()
	if _bubble_tex.has(key):
		return _bubble_tex[key]
	var n := 96
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(n / 2.0, n / 2.0)
	var outline := Color(0.45, 0.3, 0.22)
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var d := p.distance_to(c)
			var px := Color(0, 0, 0, 0)
			if d < 44:
				px = outline
			if d < 40:
				px = Color(1, 0.98, 0.93)
			# 蛋形：上窄下寬的橢圓
			var q := (p - c - Vector2(0, 2)) / Vector2(19, 25)
			if q.y < 0:
				q.x *= 1.15
			var e := q.length()
			if e < 1.0:
				px = col.darkened(0.25) if e > 0.86 else col
				if (p - c - Vector2(-7, -9)).length() < 5:
					px = Color(1, 1, 1)
			# 下面的小尾巴
			if y > n - 10 and absf(x - n / 2.0) < (n - y) * 0.9:
				px = outline
			img.set_pixel(x, y, px)
	var tex := ImageTexture.create_from_image(img)
	_bubble_tex[key] = tex
	return tex

func _update_bubble() -> void:
	if not _bubble:
		return
	_bubble.visible = product_ready != ""
	if product_ready != "":
		(_bubble as Sprite3D).texture = bubble_texture(FarmData.item(product_ready).get("color", Color.WHITE))

# ---------- 走動 ----------

func _process(delta: float) -> void:
	_bob += delta
	if _bubble and _bubble.visible:
		_bubble.position.y += sin(_bob * 3.0) * 0.002
	var state := FarmState.find(self) if is_inside_tree() else null
	var night := state != null and state.clock != null and state.clock.is_night()
	if night and corruption_level < 2:
		_play("idle")
		return
	_wait -= delta
	var to := _target - position
	to.y = 0
	if to.length() > 0.08 and _wait <= 0:
		var step: float = data().speed * delta
		position += to.normalized() * minf(step, to.length())
		var want := atan2(to.x, to.z)
		rotation.y = lerp_angle(rotation.y, want, minf(1.0, delta * 6.0))
		_play("walk")
	else:
		_play("idle")
		if _wait <= 0:
			_wait = randf_range(1.5, 5.0)
			if pen and pen.has_method("random_point"):
				_target = pen.to_local_point(pen.random_point()) if pen.has_method("to_local_point") else pen.random_point()

# ---------- 互動 ----------

func get_interact_prompt(_player = null) -> String:
	if product_ready != "":
		return tr("PROMPT_COLLECT") % FarmData.display_name(product_ready)
	if not petted_today:
		return tr("PROMPT_PET") % display_name()
	return ""

func get_tool_prompt(tool_id: String, _player = null) -> String:
	if tool_id.begins_with("feed:") and not fed_today and species != "dog":
		return tr("PROMPT_FEED") % display_name()
	return ""

func interact(_player = null) -> bool:
	if product_ready != "":
		return collect()
	if not petted_today:
		pet()
		return true
	return false

func use_tool(tool_id: String, _player = null) -> bool:
	if tool_id.begins_with("feed:"):
		var st := FarmState.find(self)
		if fed_today or species == "dog":
			return false
		var key := st.inventory.take_one_of(tool_id)
		if key == "":
			st.say(tr("TOAST_NO_ITEM") % FarmData.display_name(tool_id))
			return false
		feed(FarmData.base_id(key))
		return true
	return false

## 餵食（從手上或食槽都走這裡）。腐化系統監聽 fed 訊號。
func feed(item_id: String) -> void:
	fed_today = true
	hearts = minf(hearts + 0.2, FarmData.MAX_HEARTS)
	fed.emit(self, item_id)
	_pop("♥" if item_id == "feed:hay" else "✦")

func pet() -> void:
	petted_today = true
	hearts = minf(hearts + 0.5, FarmData.MAX_HEARTS)
	petted.emit(self)
	_pop("♥")

func collect() -> bool:
	var st := FarmState.find(self)
	var key := FarmData.make_key(product_ready, value_mult)
	st.inventory.add(key)
	st.say(tr("TOAST_GOT") % FarmData.display_name(key))
	product_ready = ""
	_update_bubble()
	product_collected.emit(self, key)
	return true

func _pop(text: String) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 96
	l.modulate = Color(1, 0.45, 0.6)
	l.outline_size = 12
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position.y = 1.0
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "position:y", 1.8, 1.0)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.0)
	tw.tween_callback(l.queue_free)

# ---------- 每日結算 ----------

func on_night(report: Dictionary) -> void:
	if species == "dog":
		fed_today = false
		petted_today = false
		return
	if fed_today:
		days_since_product += 1
		if days_since_product >= int(data().interval) and product_ready == "":
			product_ready = data().good if hearts >= FarmData.GOOD_HEARTS else data().product
			days_since_product = 0
			report.produced[product_ready] = report.produced.get(product_ready, 0) + 1
	else:
		hearts = maxf(hearts - 1.0, 0.0)
		report.hungry.append(display_name())
	if not petted_today:
		hearts = maxf(hearts - 0.2, 0.0)
	fed_today = false
	petted_today = false
	_update_bubble()

func get_save_data() -> Dictionary:
	return {species = species, id = animal_id, nickname = nickname, hearts = hearts,
		fed = fed_today, petted = petted_today, days = days_since_product, ready = product_ready,
		cp = corruption_points, cl = corruption_level, vm = value_mult,
		x = position.x, z = position.z}

func load_save_data(d: Dictionary) -> void:
	species = d.get("species", species)
	animal_id = d.get("id", animal_id)
	nickname = d.get("nickname", "")
	hearts = float(d.get("hearts", 2.0))
	fed_today = bool(d.get("fed", false))
	petted_today = bool(d.get("petted", false))
	days_since_product = int(d.get("days", 0))
	product_ready = d.get("ready", "")
	corruption_points = float(d.get("cp", 0.0))
	value_mult = float(d.get("vm", 1.0))
	corruption_level = int(d.get("cl", 0))
	position.x = float(d.get("x", position.x))
	position.z = float(d.get("z", position.z))
	_target = position
	_update_bubble()
