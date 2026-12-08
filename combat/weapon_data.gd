class_name WeaponData
extends Resource

@export_group("Identity")
@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var icon: Texture2D
@export var rarity: StringName = &"common"
@export var allowed_character_ids: Array[StringName] = []

@export_group("Combat")
@export var base_damage: float = 10.0
@export var attack_interval: float = 1.0
@export var attack_range: float = 5.0
@export_range(0.0, 1.0, 0.01) var critical_chance: float = 0.1
@export var critical_multiplier: float = 2.0
@export var attack_type: StringName = &"pulse"
@export var attack_script: Script
@export var attack_parameters: Dictionary = {}

@export_group("Evolution")
@export var is_ultra: bool = false
@export var fusion_recipe_id: StringName

@export_group("Level Scaling")
@export_range(1, 100, 1) var max_level: int = 8
@export var damage_per_level: float = 0.2
@export var attack_speed_per_level: float = 0.05
@export var range_per_level: float = 0.0
@export var critical_chance_per_level: float = 0.0
@export var critical_multiplier_per_level: float = 0.0

func is_valid_definition() -> bool:
	return (
		id != StringName()
		and not display_name.is_empty()
		and attack_script != null
		and max_level > 0
	)


func is_available_to(character_id: StringName) -> bool:
	return allowed_character_ids.is_empty() or character_id in allowed_character_ids
