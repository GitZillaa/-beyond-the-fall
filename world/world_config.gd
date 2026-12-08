class_name WorldConfig
extends Resource

@export_group("Identity")
@export var config_id: StringName = &"fractured_lands_default"
@export var generator_version: int = 1

@export_group("Layout")
@export var world_size: Vector2 = Vector2(300.0, 300.0)
@export_range(1, 100, 1) var target_module_count: int = 30
@export var module_size_range: Vector2 = Vector2(18.0, 30.0)
@export var grid_spacing: float = 42.0
@export var minimum_height: float = 0.0
@export var maximum_height: float = 24.0
@export var height_step: float = 4.0
@export_range(0, 32, 1) var alternative_connections: int = 6
@export_range(0, 16, 1) var optional_areas: int = 3
@export var start_area_id: StringName = &"start_island"
@export_range(0, 8, 1) var reserved_boss_arenas: int = 2
@export var minimum_boss_start_distance: float = 40.0
@export_range(1, 16, 1) var maximum_boss_layout_attempts: int = 6

@export_group("Spawning")
@export var spawn_points_per_module: int = 5
@export var minimum_enemy_distance: float = 16.0
@export var maximum_enemy_distance: float = 90.0
@export var unreachable_enemy_timeout: float = 12.0
@export var enemy_despawn_distance: float = 150.0

@export_group("Treasure")
@export_range(1, 10, 1) var active_regular_chest_limit: int = 3
@export_range(0.0, 1.0, 0.01) var normal_chest_probability: float = 0.75
@export_range(0.0, 1.0, 0.01) var rare_chest_probability: float = 0.20
@export_range(0.0, 1.0, 0.01) var legendary_chest_probability: float = 0.05
@export var minimum_dynamic_chest_player_distance: float = 18.0
@export_range(1, 10, 1) var merchant_relocation_interval: int = 3
@export var minimum_merchant_relocation_distance: float = 35.0

@export_group("Generation Limits")
@export_range(1, 100, 1) var maximum_generation_attempts: int = 12
@export_range(1, 10000, 1) var maximum_placement_attempts: int = 800
@export var module_clearance: float = 3.0
@export var kill_plane_height: float = -24.0

@export_group("Fall Recovery")
@export var recover_player_on_fall: bool = true
@export var fall_damage: float = 20.0
@export var safe_position_interval: float = 0.35

@export_group("Seed")
@export var use_fixed_seed: bool = false
@export var fixed_seed: int = 1337


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if target_module_count < 1:
		errors.append("target_module_count must be positive")
	if grid_spacing <= module_size_range.y + module_clearance:
		errors.append("grid_spacing must exceed maximum module size plus clearance")
	if minimum_height > maximum_height:
		errors.append("minimum_height exceeds maximum_height")
	if reserved_boss_arenas >= target_module_count:
		errors.append("reserved_boss_arenas must leave room for the start module")
	if minimum_boss_start_distance < 0.0:
		errors.append("minimum_boss_start_distance cannot be negative")
	if merchant_relocation_interval < 1 or minimum_merchant_relocation_distance < 0.0:
		errors.append("merchant relocation settings are invalid")
	if not is_equal_approx(normal_chest_probability + rare_chest_probability + legendary_chest_probability, 1.0):
		errors.append("regular chest probabilities must total 1.0")
	if maximum_generation_attempts < 1 or maximum_placement_attempts < 1:
		errors.append("generation limits must be positive")
	if world_size.x < grid_spacing or world_size.y < grid_spacing:
		errors.append("world_size is too small for one grid step")
	return errors
