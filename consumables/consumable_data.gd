class_name ConsumableData
extends Resource

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export_enum("health", "overdrive", "berserk", "shield", "xp_magnet", "second_chance") var effect_type: String = "health"
@export var magnitude: float = 0.3
@export var duration: float = 0.0
@export_range(0, 4, 1) var rarity: int = 0
@export_range(1, 999, 1) var base_price: int = 20
@export var placeholder_color: Color = Color.WHITE


func is_valid_definition() -> bool:
	return id != StringName() and not display_name.is_empty() and effect_type in ["health", "overdrive", "berserk", "shield", "xp_magnet", "second_chance"]
