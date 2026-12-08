class_name TraversalProfile
extends Resource

@export_group("Measured Start Values")
@export var walk_speed: float = 7.0
@export var sprint_speed: float = 11.0
@export var gravity: float = 22.0
@export var jump_force: float = 9.0
@export var double_jump_force: float = 8.5
@export var dash_speed: float = 28.0
@export var dash_duration: float = 0.22
@export var wall_run_speed: float = 14.0
@export var wall_run_duration: float = 1.8
@export var wall_jump_force: float = 9.5
@export var wall_jump_push: float = 8.0
@export var player_half_width: float = 0.5

@export_group("Conservative Generation Limits")
@export var main_path_width: float = 3.5
@export var maximum_main_path_rise: float = 4.0
@export var safe_jump_gap: float = 3.5
@export var advanced_jump_gap: float = 6.0
@export var optional_dash_gap: float = 8.0
@export var minimum_landing_depth: float = 3.0
@export var wallrun_wall_height: float = 4.0


func estimated_single_jump_height() -> float:
	return jump_force * jump_force / (2.0 * gravity)


func estimated_dash_distance() -> float:
	return dash_speed * dash_duration


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if main_path_width < player_half_width * 4.0:
		errors.append("main_path_width lacks player collision safety margin")
	if maximum_main_path_rise <= 0.0 or gravity <= 0.0:
		errors.append("traversal physics values must be positive")
	return errors
