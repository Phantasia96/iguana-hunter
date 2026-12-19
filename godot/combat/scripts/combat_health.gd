# 生命值元件：玩家、變異動物、之後的母體 Boss 都用同一個。
class_name CombatHealth
extends Node

signal changed(hp: int, max_hp: int)
signal damaged(amount: int)
signal depleted

@export var max_hp := 5
var hp := 0

func _ready() -> void:
	hp = max_hp

func damage(amount: int) -> void:
	if hp <= 0 or amount <= 0:
		return
	hp = max(hp - amount, 0)
	damaged.emit(amount)
	changed.emit(hp, max_hp)
	if hp == 0:
		depleted.emit()

func heal(amount: int) -> void:
	hp = min(hp + amount, max_hp)
	changed.emit(hp, max_hp)

func reset(to: int = -1) -> void:
	hp = max_hp if to < 0 else clampi(to, 0, max_hp)
	changed.emit(hp, max_hp)

func is_dead() -> bool:
	return hp <= 0
