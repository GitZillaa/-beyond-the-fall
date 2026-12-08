class_name ItemInstance
extends RefCounted

var data: ItemData
var level: int = 1


func _init(definition: ItemData) -> void:
	data = definition


func can_level_up() -> bool:
	return data != null and level < data.max_level


func level_up() -> bool:
	if not can_level_up():
		return false
	level += 1
	return true
