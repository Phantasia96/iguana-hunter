# 把戰鬥接到正式主角（player/player.tscn 的 FarmPlayer）上。
# 用法：在主角底下加一個 Node，掛這個腳本（或用程式 player.add_child(PlayerCombat.new())）。
# 它會：
#   - 給主角體力（CombatHealth），被變異動物撞到時扣血、擊退、短暫無敵
#   - 聽主角的 tool_used 訊號：拿著武器左鍵時，在揮下去的瞬間做扇形命中判定
# 按 E 淨化不用接：變異動物本身在 "farm_interactable" 群組，主角的互動系統會自己找到牠。
class_name PlayerCombat
extends Node

signal fainted
signal hp_changed(hp: int, max_hp: int)

## 每種武器的數值。之後的乾草叉、噴霧槍、電擊棒加在這裡。
const WEAPONS := {
	hoe = {damage = 1, reach = 2.2, arc = 110.0, impact = 0.3},
}

@export var max_hp := 5
@export var invuln_time := 1.0

var health: CombatHealth
var player: CharacterBody3D
var _invuln := 0.0
var _knock := Vector3.ZERO

func _ready() -> void:
	name = "PlayerCombat"
	player = get_parent() as CharacterBody3D
	health = CombatHealth.new()
	health.max_hp = max_hp
	add_child(health)
	health.changed.connect(func(hp, mx): hp_changed.emit(hp, mx))
	health.depleted.connect(func(): fainted.emit())
	if player and player.has_signal("tool_used"):
		player.tool_used.connect(_on_tool_used)

## 給變異動物呼叫（MutatedAnimal 會自動找到這個節點）。
func take_hit(amount: int, from_pos: Vector3, _attacker: Node3D = null) -> void:
	if _invuln > 0.0 or health.is_dead():
		return
	_invuln = invuln_time
	var away := player.global_position - from_pos
	away.y = 0
	_knock = away.normalized() * 8.0
	health.damage(amount)

func is_weapon(tool_id: String) -> bool:
	return WEAPONS.has(tool_id)

func _on_tool_used(tool_id: String, _target: Node3D, _ground: Vector3) -> void:
	if not WEAPONS.has(tool_id) or health.is_dead():
		return
	var w: Dictionary = WEAPONS[tool_id]
	await get_tree().create_timer(w.impact).timeout   # 等揮下去那一刻
	if not is_instance_valid(player):
		return
	var fwd: Vector3 = player.facing() if player.has_method("facing") else -player.global_transform.basis.z
	HoeWeapon.strike_arc(player, fwd, w.damage, w.reach, w.arc)

func _physics_process(delta: float) -> void:
	_invuln = max(_invuln - delta, 0.0)
	if _knock.length() > 0.05 and player:
		player.move_and_collide(_knock * delta)
		_knock = _knock.move_toward(Vector3.ZERO, 30.0 * delta)
	_blink()

var _blink_hidden := false

# 無敵時讓模型閃爍。第一人稱時不碰模型（那時模型由主角自己決定顯示與否）。
func _blink() -> void:
	var model := player.get_node_or_null("Model") as Node3D if player else null
	if model == null:
		return
	var fp: bool = player.has_method("is_first_person") and player.is_first_person()
	var hide := _invuln > 0.0 and not fp and int(_invuln * 12.0) % 2 == 1
	if hide and not _blink_hidden:
		model.visible = false
		_blink_hidden = true
	elif not hide and _blink_hidden:
		model.visible = true
		_blink_hidden = false

## 找到某個節點身上的 PlayerCombat（沒有就回 null）。
static func of(node: Node) -> PlayerCombat:
	if node == null:
		return null
	return node.get_node_or_null("PlayerCombat") as PlayerCombat
