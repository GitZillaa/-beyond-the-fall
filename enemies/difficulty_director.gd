class_name DifficultyDirector
extends Node

@export var standard_profile: DifficultyProfile = preload("res://resources/difficulty/standard.tres")
@export var debug_profile: DifficultyProfile = preload("res://resources/difficulty/debug_accelerated.tres")
@export var debug_profile_active: bool = false
@export var update_interval: float = 0.5

var debug_time_offset: float = 0.0
var update_timer: float = 0.0
var current_values: Dictionary = {}

@onready var game_manager: GameManager = $"../GameManager"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_refresh_values()


func _process(delta: float) -> void:
	if not game_manager.run_active or game_manager.current_state != GameManager.GameState.PLAYING:
		return
	update_timer -= delta
	if update_timer <= 0.0:
		update_timer = update_interval
		_refresh_values()


func get_profile() -> DifficultyProfile:
	return debug_profile if debug_profile_active else standard_profile


func get_elapsed_time() -> float:
	return game_manager.run_time + debug_time_offset


func get_values() -> Dictionary:
	if current_values.is_empty():
		_refresh_values()
	return current_values


func get_enemy_weight(category: StringName) -> float:
	return float(get_values().get("%s_weight" % category, 0.0))


func set_debug_profile(enabled: bool) -> void:
	if not OS.is_debug_build():
		return
	debug_profile_active = enabled
	debug_time_offset = 0.0
	_refresh_values()


func advance_debug_difficulty(seconds: float = 60.0) -> void:
	if not OS.is_debug_build():
		return
	debug_time_offset += maxf(seconds, 0.0)
	_refresh_values()


func reset_for_run() -> void:
	debug_time_offset = 0.0
	update_timer = 0.0
	_refresh_values()


func _refresh_values() -> void:
	var profile: DifficultyProfile = get_profile()
	var elapsed: float = get_elapsed_time() if is_instance_valid(game_manager) else 0.0
	current_values = {
		"health": profile.sample(profile.health_curve, elapsed, 1.0),
		"damage": profile.sample(profile.damage_curve, elapsed, 1.0),
		"speed": profile.sample(profile.speed_curve, elapsed, 1.0),
		"spawn_interval": profile.sample(profile.spawn_interval_curve, elapsed, 2.0),
		"enemy_limit": roundi(profile.sample(profile.enemy_limit_curve, elapsed, 8.0)),
		"grunt_weight": profile.sample(profile.grunt_weight_curve, elapsed, 1.0),
		"runner_weight": profile.sample(profile.runner_weight_curve, elapsed, 0.0),
		"brute_weight": profile.sample(profile.brute_weight_curve, elapsed, 0.0),
		"jumper_weight": profile.sample(profile.jumper_weight_curve, elapsed, 0.0),
		"sky_stalker_weight": profile.sample(profile.sky_stalker_weight_curve, elapsed, 0.0),
		"wisp_weight": profile.sample(profile.wisp_weight_curve, elapsed, 0.0),
		"flying_enemy_limit": roundi(profile.sample(profile.flying_enemy_limit_curve, elapsed, 1.0)),
		"elite_chance": profile.sample(profile.elite_chance_curve, elapsed, 0.0),
	}
	var level: int = floori(elapsed / 60.0)
	EventBus.difficulty_changed.emit(level, current_values.duplicate())
