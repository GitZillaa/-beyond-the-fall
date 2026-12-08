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


func is_valid_definition() -> bool:
	return id != StringName() and not display_name.is_empty() and base_health > 0.0
