class_name PermanentProgression
extends Node

signal progression_changed
signal mission_completed_local(mission: MissionData)

const SAVE_VERSION := 1
const SAVE_PATH := "user://permanent_progression.json"
const TEMP_PATH := "user://permanent_progression.tmp"
@export var missions: Array[MissionData] = [preload("res://resources/missions/unlock_drifter.tres"), preload("res://resources/missions/unlock_arcana.tres"), preload("res://resources/missions/unlock_zapper.tres")]

var completed_missions: Dictionary = {}
var unlocked_characters: Dictionary = {&"mudling": true}
var unlocked_biomes: Dictionary = {}
var mission_progress: Dictionary = {}
var run_progress: Dictionary = {}
var total_runs := 0
var total_kills := 0
var total_boss_kills := 0
var total_playtime := 0.0
var longest_survival := 0.0
var run_active := false
var run_time := 0.0
var last_position: Vector3
var save_timer := 0.0
@onready var player: CharacterBody3D = $"../../Entities/Player"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; _load_save()
	EventBus.run_started.connect(_on_run_started); EventBus.run_ended.connect(_on_run_ended); EventBus.enemy_killed.connect(_on_enemy_killed); EventBus.boss_defeated.connect(_on_boss_defeated)

func _process(delta: float) -> void:
	if not run_active or get_tree().paused: return
	run_time += delta; total_playtime += delta
	var distance := Vector2(player.global_position.x - last_position.x, player.global_position.z - last_position.z).length(); last_position = player.global_position
	if not player.is_on_floor() and distance <= 3.0: _add_progress(&"air_distance", distance, true)
	run_progress[&"survival_time"] = run_time; _check_missions(); save_timer += delta
	if save_timer >= 5.0: save_timer = 0.0; _save()

func is_character_unlocked(id: StringName) -> bool: return bool(unlocked_characters.get(id, false))
func get_mission_progress(mission: MissionData) -> float: return float(mission_progress.get(mission.objective_type, 0.0)) if mission.cumulative else float(run_progress.get(mission.objective_type, 0.0))
func get_unlock_mission(character_id: StringName) -> MissionData:
	for mission: MissionData in missions:
		if mission.reward_type == &"character" and mission.reward_id == character_id: return mission
	return null

func _on_run_started(_seed: int) -> void:
	run_active = true; run_time = 0.0; run_progress.clear(); total_runs += 1; last_position = player.global_position; _save(); progression_changed.emit()
func _on_run_ended(_reason: String) -> void:
	if not run_active: return
	run_active = false; longest_survival = maxf(longest_survival, run_time); _save(); progression_changed.emit()
func _on_enemy_killed(_id: StringName) -> void:
	if not run_active: return
	total_kills += 1; _add_progress(&"enemy_kills", 1.0, true); _check_missions()
func _on_boss_defeated(_id: StringName) -> void:
	if run_active: total_boss_kills += 1; _save(); progression_changed.emit()
func _add_progress(type: StringName, amount: float, cumulative: bool) -> void:
	var target: Dictionary = mission_progress if cumulative else run_progress; target[type] = float(target.get(type, 0.0)) + amount
func _check_missions() -> void:
	for mission: MissionData in missions:
		if completed_missions.has(mission.id) or get_mission_progress(mission) < mission.target_value: continue
		completed_missions[mission.id] = true
		if mission.reward_type == &"character": unlocked_characters[mission.reward_id] = true; EventBus.character_unlocked.emit(mission.reward_id)
		EventBus.mission_completed.emit(mission.id); mission_completed_local.emit(mission); _save(); progression_changed.emit()

func _save() -> void:
	var payload := {"version": SAVE_VERSION, "completed_missions": completed_missions, "unlocked_characters": unlocked_characters, "unlocked_biomes": unlocked_biomes, "mission_progress": mission_progress, "total_runs": total_runs, "total_kills": total_kills, "total_boss_kills": total_boss_kills, "total_playtime": total_playtime, "longest_survival": longest_survival}
	var file := FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	if file == null: return
	file.store_string(JSON.stringify(payload)); file.close()
	if FileAccess.file_exists(SAVE_PATH): DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	DirAccess.rename_absolute(ProjectSettings.globalize_path(TEMP_PATH), ProjectSettings.globalize_path(SAVE_PATH))

func _load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH): return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null: return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary or int(parsed.get("version", 0)) != SAVE_VERSION: return
	completed_missions = _normalize_keys(parsed.get("completed_missions", {})); unlocked_characters = _normalize_keys(parsed.get("unlocked_characters", {"mudling": true})); unlocked_characters[&"mudling"] = true
	unlocked_biomes = _normalize_keys(parsed.get("unlocked_biomes", {})); mission_progress = _normalize_keys(parsed.get("mission_progress", {})); total_runs = int(parsed.get("total_runs", 0)); total_kills = int(parsed.get("total_kills", 0)); total_boss_kills = int(parsed.get("total_boss_kills", 0)); total_playtime = float(parsed.get("total_playtime", 0.0)); longest_survival = float(parsed.get("longest_survival", 0.0))

func _normalize_keys(source: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for key: Variant in source: result[StringName(key)] = source[key]
	return result
