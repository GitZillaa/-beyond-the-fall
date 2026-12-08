class_name WeaponData
extends Resource

@export_group("Identity")
@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var icon: Texture2D
@export var rarity: StringName = &"common"

@export_group("Combat")
@export var base_damage: float = 10.0
@export var attack_interval: float = 1.0
@export var attack_range: float = 5.0
@export_range(0.0, 1.0, 0.01) var critical_chance: float = 0.1
@export var critical_multiplier: float = 2.0
@export var attack_type: StringName = &"pulse"
@export var attack_script: Script
@export var attack_parameters: Dictionary = {}

@export_group("Level Scaling")
@export_range(1, 100, 1) var max_level: int = 8
@export var damage_per_level: float = 0.2
@export var attack_speed_per_level: float = 0.05
@export var range_per_level: float = 0.0
@export var critical_chance_per_level: float = 0.0
@export var critical_multiplier_per_level: float = 0.0

@export_group("Future Fusion")
@export var fusion_required_item_ids: Array[StringName] = []
@export var fusion_result_id: StringName


func is_valid_definition() -> bool:
	return (
		id != StringName()
		and not display_name.is_empty()
		and attack_script != null
		and max_level > 0
	)
