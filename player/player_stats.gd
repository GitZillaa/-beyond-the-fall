class_name PlayerStats
extends Node

signal stats_changed(stat_id: StringName, value: float)

const WEAPON_DAMAGE := &"weapon_damage"
const ATTACK_SPEED := &"attack_speed"
const WEAPON_RANGE := &"weapon_range"
const CRITICAL_CHANCE := &"critical_chance"
const CRITICAL_MULTIPLIER := &"critical_multiplier"
const MOVEMENT_SPEED := &"movement_speed"
const MAX_HEALTH := &"max_health"
const XP_MAGNET_RADIUS := &"xp_magnet_radius"
const XP_GAIN := &"xp_gain"

var base_values: Dictionary = {
	WEAPON_DAMAGE: 1.0,
	ATTACK_SPEED: 1.0,
	WEAPON_RANGE: 1.0,
	CRITICAL_CHANCE: 0.0,
	CRITICAL_MULTIPLIER: 0.0,
	MOVEMENT_SPEED: 1.0,
	MAX_HEALTH: 100.0,
	XP_MAGNET_RADIUS: 3.0,
	XP_GAIN: 1.0,
}
var flat_bonuses: Dictionary = {}
var additive_bonuses: Dictionary = {}
var multiplicative_bonuses: Dictionary = {}

@onready var health: HealthComponent = $"../HealthComponent"
@onready var movement: Node = $"../MovementController"


func _ready() -> void:
	base_values[MAX_HEALTH] = health.max_health
	_apply_runtime_stat(MAX_HEALTH)
	_apply_runtime_stat(MOVEMENT_SPEED)


func get_value(stat_id: StringName) -> float:
	var base: float = float(base_values.get(stat_id, 0.0))
	var flat: float = _sum_sources(flat_bonuses.get(stat_id, {}))
	var additive: float = _sum_sources(additive_bonuses.get(stat_id, {}))
	var multiplier: float = _multiply_sources(multiplicative_bonuses.get(stat_id, {}))
	return (base + flat) * (1.0 + additive) * multiplier


func set_modifier(
	stat_id: StringName,
	source_id: StringName,
	flat: float = 0.0,
	additive: float = 0.0,
	multiplicative: float = 1.0
) -> void:
	_set_source(flat_bonuses, stat_id, source_id, flat)
	_set_source(additive_bonuses, stat_id, source_id, additive)
	_set_source(multiplicative_bonuses, stat_id, source_id, multiplicative)
	var value: float = get_value(stat_id)
	_apply_runtime_stat(stat_id)
	stats_changed.emit(stat_id, value)
	EventBus.player_stats_changed.emit(stat_id, value)


func remove_modifier(stat_id: StringName, source_id: StringName) -> void:
	_remove_source(flat_bonuses, stat_id, source_id)
	_remove_source(additive_bonuses, stat_id, source_id)
	_remove_source(multiplicative_bonuses, stat_id, source_id)
	var value: float = get_value(stat_id)
	_apply_runtime_stat(stat_id)
	stats_changed.emit(stat_id, value)
	EventBus.player_stats_changed.emit(stat_id, value)


func reset_run_modifiers() -> void:
	flat_bonuses.clear()
	additive_bonuses.clear()
	multiplicative_bonuses.clear()
	_apply_runtime_stat(MAX_HEALTH)
	_apply_runtime_stat(MOVEMENT_SPEED)
	for stat_id: StringName in base_values:
		var value: float = get_value(stat_id)
		stats_changed.emit(stat_id, value)
		EventBus.player_stats_changed.emit(stat_id, value)


func _set_source(
	collection: Dictionary,
	stat_id: StringName,
	source_id: StringName,
	value: float
) -> void:
	var sources: Dictionary = collection.get(stat_id, {})
	sources[source_id] = value
	collection[stat_id] = sources


func _remove_source(collection: Dictionary, stat_id: StringName, source_id: StringName) -> void:
	var sources: Dictionary = collection.get(stat_id, {})
	sources.erase(source_id)
	collection[stat_id] = sources


func _sum_sources(sources: Dictionary) -> float:
	var total: float = 0.0
	for value: Variant in sources.values():
		total += float(value)
	return total


func _multiply_sources(sources: Dictionary) -> float:
	var total: float = 1.0
	for value: Variant in sources.values():
		total *= float(value)
	return total


func _apply_runtime_stat(stat_id: StringName) -> void:
	if stat_id == MAX_HEALTH and is_instance_valid(health):
		health.set_max_health(get_value(MAX_HEALTH), true)
	elif stat_id == MOVEMENT_SPEED and is_instance_valid(movement):
		movement.set("speed_multiplier", get_value(MOVEMENT_SPEED))
