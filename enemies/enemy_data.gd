class_name EnemyData
extends Resource

@export_group("Identity")
@export var id: StringName
@export var display_name: String
@export var category: StringName = &"grunt"

@export_group("Base Stats")
@export var base_health: float = 40.0
@export var movement_speed: float = 4.5
@export var acceleration: float = 15.0
@export var contact_damage: float = 10.0
@export var attack_cooldown: float = 1.0
@export var xp_reward: int = 5
@export_range(0.0, 0.95, 0.01) var knockback_resistance: float = 0.0
@export_range(0.0, 1.0, 0.01) var gold_drop_chance: float = 0.25
@export_range(0, 100, 1) var minimum_gold_drop: int = 1
@export_range(0, 100, 1) var maximum_gold_drop: int = 3

@export_group("Presentation")
@export var size: float = 1.0
@export var placeholder_color: Color = Color.RED

@export_group("Spawning")
@export var spawn_weight: float = 1.0
@export var minimum_spawn_time: float = 0.0

@export_group("Difficulty Scaling")
@export var health_scaling: float = 1.0
@export var damage_scaling: float = 1.0
@export var speed_scaling: float = 1.0

@export_group("Behavior")
@export var behavior_script: Script
@export var behavior_parameters: Dictionary = {}

@export_group("Traversal")
@export_range(0.0, 89.0, 1.0) var maximum_safe_slope_degrees: float = 45.0
@export var maximum_step_height: float = 0.5
@export var maximum_jump_height: float = 1.2
@export var maximum_jump_distance: float = 1.5
@export var jump_cooldown: float = 1.8
@export var maximum_safe_fall_height: float = 2.0
@export var can_use_bridges: bool = true
@export var can_use_ramps: bool = true
@export var can_jump_obstacles: bool = true
@export var can_cross_gaps: bool = false
@export var can_fly: bool = false
@export var minimum_path_width: float = 1.0

@export_group("Flight")
@export var flight_height: float = 4.0
@export var flight_acceleration: float = 10.0
@export var flight_retreat_distance: float = 5.0
@export_enum("melee_dive", "ranged_orbit") var flight_behavior: String = "melee_dive"
@export var preferred_combat_distance: float = 9.0
@export var projectile_speed: float = 7.0
@export var projectile_damage: float = 7.0
@export var projectile_lifetime: float = 5.0


func is_valid_definition() -> bool:
	return id != StringName() and not display_name.is_empty() and base_health > 0.0
