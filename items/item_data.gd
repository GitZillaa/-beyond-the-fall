class_name ItemData
extends Resource

@export_group("Identity")
@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var icon: Texture2D
@export var rarity: StringName = &"common"

@export_group("Progression")
@export_range(1, 100, 1) var max_level: int = 5
@export var stat_id: StringName
@export_enum("flat", "additive", "multiplicative") var modifier_type: String = "additive"
@export var value_per_level: float = 0.1
@export var level_values: Array[float] = []
@export var additional_modifiers: Array[Dictionary] = []


func get_value_for_level(level: int) -> float:
	if not level_values.is_empty():
		return level_values[clampi(level - 1, 0, level_values.size() - 1)]
	return value_per_level * level


func is_valid_definition() -> bool:
	return id != StringName() and not display_name.is_empty() and max_level > 0
