class_name CharacterData
extends Resource

@export_group("Identity")
@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var portrait: Texture2D

@export_group("Loadout")
@export var starting_weapon_id: StringName = &"pulse"
@export var base_stats: Dictionary = {}
@export var stat_modifiers: Dictionary = {}
@export var special_ability_id: StringName

@export_group("Selection")
@export var advantages: PackedStringArray = PackedStringArray()
@export var disadvantages: PackedStringArray = PackedStringArray()
@export var unlocked_by_default: bool = false


func is_valid_definition() -> bool:
	return id != StringName() and not display_name.is_empty() and starting_weapon_id != StringName()
