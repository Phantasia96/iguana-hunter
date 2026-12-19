# 變異動物：腐化 3 級以上、晚上會攻擊玩家。
# 打到體力歸零會「暈倒」一段時間，玩家要選：
#   再打一下 → 擊倒：快、拿到稀有素材，但動物就沒了。
#   按住 E   → 淨化：慢、要用掉一瓶淨化劑，動物變回可愛的樣子。
# 兩邊都不做的話，牠會自己站起來繼續攻擊。
class_name MutatedAnimal
extends CharacterBody3D

signal state_changed(new_state: int)
signal downed
signal defeated(animal: MutatedAnimal, drops: Array)
signal purified(animal: MutatedAnimal)
signal got_up
signal attacked(target: Node3D)

enum State { CALM, STALK, WINDUP, CHARGE, RECOVER, HURT, DOWNED, PURIFYING, PURIFIED, DEFEATED }

const SPECIES := {
	pig = {name = "COMBAT_ANIMAL_PIG", clean = "farm_pig", mutated = "farm_pig_c3", drop = "mutant_hide", radius = 0.55},
	cow = {name = "COMBAT_ANIMAL_COW", clean = "farm_cow", mutated = "farm_cow_c3", drop = "mutant_hide", radius = 0.7},
	sheep = {name = "COMBAT_ANIMAL_SHEEP", clean = "farm_sheep", mutated = "farm_sheep_c3", drop = "mutant_wool", radius = 0.55},
	chicken = {name = "COMBAT_ANIMAL_CHICKEN", clean = "farm_chicken", mutated = "farm_chicken_c3", drop = "mutant_feather", radius = 0.4},
}
const MODEL_DIR := "res://assets/farm/"

## 農場系統用的動物編號，擊倒／淨化時會傳給 CombatHooks。
@export var animal_id := "pig_1"
@export_enum("pig", "cow", "sheep", "chicken") var species := "pig"
## 腐化等級 0–4。3 以上晚上才會攻擊。
@export_range(0, 4) var corruption_level := 3
@export var aggressive_from_level := 3
@export var max_hp := 4
@export var model_scale := 1.0
@export var attack_damage := 1
@export var walk_speed := 1.2
@export var stalk_speed := 2.4
@export var charge_speed := 9.0
@export var aggro_range := 14.0
@export var charge_range := 5.5
@export var windup_time := 0.75    # 衝撞前的預告（抖動、低吼），讓玩家有時間閃
@export var charge_time := 0.7
@export var recover_time := 1.2    # 衝完會喘，最好的反擊時機
@export var downed_time := 8.0     # 暈倒多久後自己站起來
@export var purify_time := 2.5     # 要按住 E 多久
## 要攻擊誰。沒設定就找 "player" 群組的第一個。
@export var target: Node3D

var state := State.CALM
var health: CombatHealth
var hit_radius := 0.55
var purify_progress := 0.0   # 0–1，介面可以用來畫進度圈

var _t := 0.0
var _model: Node3D
var _anim: AnimationPlayer
var _charge_dir := Vector3.ZERO
var _hit_this_charge := false
var _wander_dir := Vector3.ZERO
var _purifier: Node3D
var _stars: Node3D
var _glow: OmniLight3D
var _flash_mat: StandardMaterial3D
var _home := Vector3.ZERO

func _ready() -> void:
	add_to_group("combat_target")
	add_to_group("farm_interactable")   # 讓正式主角的互動系統找得到（按 E 淨化、左鍵瞄準）
	add_to_group("mutated_animal")
	var info: Dictionary = SPECIES[species]
	hit_radius = info.radius
	health = CombatHealth.new()
	health.name = "Health"
	health.max_hp = max_hp
	add_child(health)
	health.depleted.connect(_on_depleted)
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = hit_radius
	shape.height = hit_radius * 2.0 + 0.2
	col.shape = shape
	col.position.y = shape.height * 0.5
	add_child(col)
	_flash_mat = StandardMaterial3D.new()
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.albedo_color = Color(1, 1, 1, 0.0)
	_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow = OmniLight3D.new()
	_glow.light_color = Color("ff5a4a")
	_glow.omni_range = 2.5
	_glow.light_energy = 0.0
	_glow.position = Vector3(0, 0.9, -0.4)
	add_child(_glow)
	_home = global_position
	_set_model(info.mutated if corruption_level >= 3 else info.clean)
	_enter(State.CALM)

## 掉落物的顯示名稱（物品 id → 翻譯鍵 COMBAT_ITEM_<ID>）
static func item_name(item_id: String) -> String:
	return TranslationServer.translate("COMBAT_ITEM_" + item_id.to_upper())

func display_name() -> String:
	return tr(SPECIES[species].name)

func is_aggressive() -> bool:
	return corruption_level >= aggressive_from_level and CombatHooks.is_night.call()

func can_be_purified() -> bool:
	return state == State.DOWNED or state == State.PURIFYING

# ---------- 給武器呼叫 ----------
func take_hit(amount: int, from_pos: Vector3, _attacker: Node3D = null) -> void:
	match state:
		State.PURIFIED, State.DEFEATED:
			return
		State.DOWNED, State.PURIFYING:
			_defeat()   # 暈倒時再打一下 = 擊倒
			return
	_flash()
	var away := global_position - from_pos
	away.y = 0
	velocity = away.normalized() * 5.0 + Vector3.UP * 2.0
	health.damage(amount)
	if state != State.DOWNED:
		_enter(State.HURT)

# ---------- 給玩家的「按住 E」呼叫 ----------
## 開始淨化，回傳是否成功開始（沒有淨化劑會回 false）。
func begin_purify(by: Node3D) -> bool:
	if state != State.DOWNED:
		return false
	if int(CombatHooks.purifier_count.call()) <= 0:
		return false
	_purifier = by
	_enter(State.PURIFYING)
	return true

## 放開 E 或走太遠時呼叫。
func cancel_purify() -> void:
	if state == State.PURIFYING:
		_enter(State.DOWNED, false)

# ---------- 狀態機 ----------
func _enter(s: int, reset_timer := true) -> void:
	var prev := state
	state = s
	if reset_timer:
		_t = 0.0
	match s:
		State.CALM:
			_play("idle")
			_glow.light_energy = 0.0
		State.STALK:
			_play("walk", 1.6)
			_glow.light_energy = 0.6
		State.WINDUP:
			_play("idle", 3.0)
			_glow.light_energy = 2.0
		State.CHARGE:
			_play("walk", 3.0)
			_hit_this_charge = false
		State.RECOVER:
			_play("idle", 0.5)
			_glow.light_energy = 0.3
		State.HURT:
			_play("idle")
		State.DOWNED:
			if prev != State.PURIFYING:
				purify_progress = 0.0
				_t = 0.0
				_glow.light_energy = 0.0
				_play("idle", 0.0)
				_tip_over(true)
				_show_stars(true)
				downed.emit()
		State.PURIFYING:
			pass
	state_changed.emit(s)

func _physics_process(delta: float) -> void:
	_t += delta
	if target == null:
		target = get_tree().get_first_node_in_group("player") as Node3D
	var to_target := Vector3.ZERO
	var dist := INF
	if target:
		to_target = target.global_position - global_position
		to_target.y = 0
		dist = to_target.length()
	var want := Vector3.ZERO
	match state:
		State.CALM:
			if is_aggressive() and dist < aggro_range:
				_enter(State.STALK)
			else:
				want = _wander(delta)
		State.STALK:
			if not is_aggressive() or dist > aggro_range * 1.4:
				_enter(State.CALM)
			elif dist < charge_range:
				_enter(State.WINDUP)
			else:
				want = to_target.normalized() * stalk_speed
				_face(to_target, delta, 6.0)
		State.WINDUP:
			_face(to_target, delta, 10.0)
			if _model:
				_model.position.x = sin(_t * 60.0) * 0.04
			if _t >= windup_time:
				if _model:
					_model.position.x = 0
				_charge_dir = to_target.normalized() if dist > 0.01 else -global_transform.basis.z
				_enter(State.CHARGE)
		State.CHARGE:
			want = _charge_dir * charge_speed
			if not _hit_this_charge and target and dist < hit_radius + 0.6:
				_hit_this_charge = true
				_hurt_target()
			if _t >= charge_time:
				_enter(State.RECOVER)
		State.RECOVER:
			if _t >= recover_time:
				_enter(State.STALK if is_aggressive() else State.CALM)
		State.HURT:
			if _t >= 0.3:
				_enter(State.RECOVER)
		State.DOWNED:
			_spin_stars(delta)
			if _t >= downed_time:
				_get_up()
		State.PURIFYING:
			_spin_stars(delta)
			purify_progress = min(purify_progress + delta / purify_time, 1.0)
			if _purifier and _purifier.global_position.distance_to(global_position) > 3.0:
				cancel_purify()
			elif purify_progress >= 1.0:
				_purify()
		State.PURIFIED:
			want = _wander(delta)
	# 被打時的擊退速度會慢慢衰減，其他時候用想要的速度
	var horiz := Vector3(velocity.x, 0, velocity.z)
	if state in [State.HURT, State.DOWNED, State.PURIFYING]:
		horiz = horiz.move_toward(Vector3.ZERO, 20.0 * delta)
	else:
		horiz = horiz.move_toward(want, (60.0 if state == State.CHARGE else 12.0) * delta)
	velocity.x = horiz.x
	velocity.z = horiz.z
	if not is_on_floor():
		velocity.y -= 20.0 * delta
	else:
		velocity.y = max(velocity.y, 0.0)
	move_and_slide()

func _wander(delta: float) -> Vector3:
	if _t > 2.5 or _wander_dir == Vector3.ZERO:
		_t = 0.0
		if randf() < 0.4:
			_wander_dir = Vector3(0.001, 0, 0)  # 站著發呆
		else:
			var back := _home - global_position
			back.y = 0
			var a := randf() * TAU
			_wander_dir = (Vector3(cos(a), 0, sin(a)) + back * 0.15).normalized()
		_play("walk" if _wander_dir.length() > 0.5 else "idle")
	if _wander_dir.length() > 0.5:
		_face(_wander_dir, delta, 3.0)
		return _wander_dir * walk_speed
	return Vector3.ZERO

func _face(dir: Vector3, delta: float, speed: float) -> void:
	if dir.length() < 0.01:
		return
	var want := atan2(-dir.x, -dir.z)   # 模型面向 -Z
	rotation.y = lerp_angle(rotation.y, want, clamp(speed * delta, 0.0, 1.0))

func _hurt_target() -> void:
	attacked.emit(target)
	var recv: Object = target if target.has_method("take_hit") else PlayerCombat.of(target)
	if recv:
		recv.take_hit(attack_damage, global_position, self)

# ---------- 正式主角的互動介面（player/README.md） ----------
func get_interact_prompt(_player) -> String:
	if state == State.DOWNED:
		return tr("COMBAT_E_PURIFY") if int(CombatHooks.purifier_count.call()) > 0 else tr("COMBAT_NO_PURIFIER")
	if state == State.PURIFYING:
		return tr("COMBAT_PURIFYING")
	return ""

func interact(p) -> void:
	begin_purify(p)

func get_tool_prompt(tool_id: String, p) -> String:
	var pc := PlayerCombat.of(p)
	if pc == null or not pc.is_weapon(tool_id):
		return ""
	if state == State.DOWNED:
		return tr("COMBAT_TOOL_FINISH")
	if state in [State.STALK, State.WINDUP, State.CHARGE, State.RECOVER, State.HURT]:
		return tr("COMBAT_TOOL_ATTACK")
	return ""

## 主角左鍵時會呼叫（讓主角轉向這隻）；真正的命中判定在 PlayerCombat。
func use_tool(tool_id: String, p) -> bool:
	var pc := PlayerCombat.of(p)
	return pc != null and pc.is_weapon(tool_id)

func _on_depleted() -> void:
	_enter(State.DOWNED)

func _get_up() -> void:
	_tip_over(false)
	_show_stars(false)
	health.reset(int(ceil(max_hp * 0.5)))
	got_up.emit()
	_enter(State.RECOVER)

func _defeat() -> void:
	_enter(State.DEFEATED)
	_show_stars(false)
	var drops: Array = [SPECIES[species].drop]
	CombatHooks.on_animal_defeated.call(animal_id, drops)
	defeated.emit(self, drops)
	remove_from_group("combat_target")
	_poof(Color("8a7f8e"))
	var t := create_tween()
	t.tween_property(self, "scale", Vector3(1.2, 0.2, 1.2), 0.12)
	t.tween_property(self, "scale", Vector3.ZERO, 0.18)
	t.tween_callback(func(): visible = false; process_mode = Node.PROCESS_MODE_DISABLED)

func _purify() -> void:
	if not CombatHooks.consume_purifier.call():
		cancel_purify()
		return
	corruption_level = 0
	_show_stars(false)
	_tip_over(false)
	_poof(Color("fff6d8"))
	_set_model(SPECIES[species].clean)
	scale = Vector3(0.6, 0.6, 0.6)
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	health.reset()
	remove_from_group("combat_target")
	CombatHooks.on_animal_purified.call(animal_id)
	_enter(State.PURIFIED)
	purified.emit(self)

# ---------- 外觀 ----------
func _set_model(model_name: String) -> void:
	if _model:
		_model.queue_free()
	var ps: PackedScene = load(MODEL_DIR + model_name + ".glb")
	_model = ps.instantiate()
	add_child(_model)
	_model.rotation.y = PI   # 農場模型面向 +Z，轉成 Godot 慣例的 -Z
	_model.scale = Vector3.ONE * model_scale
	# 讓腳踩在地上（有些模型原點在身體中間）
	var low := INF
	for mi in _model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var t := _model.transform * _rel(m)
		var b := t * m.get_aabb()
		low = min(low, b.position.y)
	if low != INF:
		_model.position.y = -low
	_anim = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	for mi in _model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = _flash_mat

func _rel(n: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur: Node = n
	while cur != _model and cur is Node3D:
		t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t

func _play(anim_name: String, speed := 1.0) -> void:
	if _anim and _anim.has_animation(anim_name):
		var a := _anim.get_animation(anim_name)
		a.loop_mode = Animation.LOOP_LINEAR
		_anim.play(anim_name)
		_anim.speed_scale = speed

func _flash() -> void:
	_flash_mat.albedo_color.a = 0.85
	create_tween().tween_property(_flash_mat, "albedo_color:a", 0.0, 0.25)

func _tip_over(on: bool) -> void:
	if _model:
		create_tween().tween_property(_model, "rotation_degrees:z", 80.0 if on else 0.0, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

func _show_stars(on: bool) -> void:
	if _stars:
		_stars.queue_free()
		_stars = null
	if not on:
		return
	_stars = Node3D.new()
	_stars.position.y = hit_radius * 2.0 + 0.05
	add_child(_stars)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("ffe27a")
	for i in 4:
		var m := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.08
		s.height = 0.16
		m.mesh = s
		m.material_override = mat
		var a := TAU * i / 4.0
		m.position = Vector3(cos(a) * 0.45, 0, sin(a) * 0.45)
		_stars.add_child(m)

func _spin_stars(delta: float) -> void:
	if _stars:
		_stars.rotation.y += delta * (6.0 if state == State.PURIFYING else 2.5)

func _poof(color: Color) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 24
	p.lifetime = 0.8
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.0
	p.gravity = Vector3(0, -2.0, 0)
	var s := SphereMesh.new()
	s.radius = 0.12
	s.height = 0.24
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	s.material = m
	p.mesh = s
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	get_parent().add_child(p)
	p.global_position = global_position + Vector3.UP * 0.6
	p.emitting = true
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)
