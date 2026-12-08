class_name WeaponInstance
extends RefCounted

var data: WeaponData
var level: int = 1
var cooldown_remaining: float = 0.0
var special_cooldown_remaining: float = 0.0
var attack_behavior: WeaponAttack
var runtime_state: Dictionary = {}


func _init(definition: WeaponData) -> void:
	data = definition
	if data != null and data.attack_script != null:
		attack_behavior = data.attack_script.new() as WeaponAttack


func can_level_up() -> bool:
	return data != null and level < data.max_level


func level_up() -> bool:
	if not can_level_up():
		return false
	level += 1
	return true


func tick_cooldown(delta: float) -> void:
	cooldown_remaining = maxf(cooldown_remaining - delta, 0.0)
	special_cooldown_remaining = maxf(special_cooldown_remaining - delta, 0.0)
