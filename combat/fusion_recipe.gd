class_name FusionRecipe
extends Resource

@export var id: StringName
@export var display_name: String
@export var weapon_id: StringName
@export var required_item_id: StringName
@export var result_weapon: WeaponData
@export var allowed_character_ids: Array[StringName] = []


func is_valid_definition() -> bool:
	return (
		id != StringName()
		and not display_name.is_empty()
		and weapon_id != StringName()
		and required_item_id != StringName()
		and result_weapon != null
		and result_weapon.is_valid_definition()
	)


func is_available_to(character_id: StringName) -> bool:
	return allowed_character_ids.is_empty() or character_id in allowed_character_ids
