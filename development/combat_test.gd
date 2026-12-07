
extends Node

@onready var health: HealthComponent = $"../../Entities/Player/HealthComponent"


func _ready() -> void:

	health.health_changed.connect(_on_health_changed)
	health.died.connect(_on_died)

	print("[CombatTest] Ready")
	print("[CombatTest] H = Damage, J = Heal")


func _unhandled_key_input(event: InputEvent) -> void:

	if event is InputEventKey:

		if not event.pressed or event.echo:
			return

		if event.physical_keycode == KEY_H:
			health.take_damage(25.0)

		if event.physical_keycode == KEY_J:
			health.heal(10.0)


func _on_health_changed(
	current: float,
	maximum: float
) -> void:

	print("[Health] ", current, " / ", maximum)


func _on_died() -> void:

	print("[CombatTest] Player died!")
