class_name BossAttackData
extends Resource

@export_group("Identity")
@export var id: StringName
@export var display_name: String
@export var attack_script: Script

@export_group("Timing")
@export var cooldown: float = 3.0
@export var telegraph_duration: float = 0.9

@export_group("Combat")
@export var damage: float = 15.0
@export var attack_range: float = 8.0
@export var telegraph_shape: StringName = &"circle"
@export var telegraph_color: Color = Color(1.0, 0.2, 0.1, 0.38)
@export var parameters: Dictionary = {}
