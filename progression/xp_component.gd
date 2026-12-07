
class_name XPComponent
extends Node

signal xp_changed(current: int, required: int, level: int)
signal level_up(new_level: int)

@export_group("Progression")
@export var starting_xp_requirement: int = 20
@export var xp_growth: float = 1.25

var level: int = 1
var current_xp: int = 0
var required_xp: int = 20

@onready var health: HealthComponent = $"../HealthComponent"


func _ready() -> void:

	required_xp = maxi(starting_xp_requirement, 1)


func add_xp(amount: int) -> void:

	if amount <= 0 or health.is_dead:
		return

	current_xp += amount

	print("[XP] Collected: ", amount)

	while current_xp >= required_xp:

		current_xp -= required_xp

		level += 1

		required_xp = ceili(
			float(required_xp) * xp_growth
		)

		required_xp = maxi(required_xp, 1)

		level_up.emit(level)

		EventBus.player_level_up.emit(level)

		print("[LEVEL UP] Level ", level)

	xp_changed.emit(
		current_xp,
		required_xp,
		level
	)
