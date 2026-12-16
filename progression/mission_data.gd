class_name MissionData
extends Resource

@export var id: StringName
@export var title: String
@export_multiline var description: String
@export var objective_type: StringName
@export var target_value: float = 1.0
@export var cumulative: bool = true
@export var reward_type: StringName = &"character"
@export var reward_id: StringName

func is_valid_definition() -> bool:
	return id != StringName() and not title.is_empty() and objective_type != StringName() and target_value > 0.0 and reward_id != StringName()
