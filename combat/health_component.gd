
class_name HealthComponent
extends Node

signal health_changed(current: float, maximum: float)
signal damaged(amount: float)
signal healed(amount: float)
signal died

@export_group("Health")
@export var max_health: float = 100.0
@export var invulnerable: bool = false
@export_range(0.0, 4.0, 0.01) var damage_multiplier: float = 1.0

var current_health: float = 0.0
var is_dead: bool = false
var regeneration_per_second: float = 0.0


func _ready() -> void:

	max_health = maxf(max_health, 1.0)
	current_health = max_health

	health_changed.emit(current_health, max_health)


func _process(delta: float) -> void:
	if get_tree().paused or is_dead or current_health >= max_health or regeneration_per_second <= 0.0:
		return
	heal(regeneration_per_second * delta)


func take_damage(amount: float) -> void:

	if is_dead or invulnerable or amount <= 0.0:
		return

	var actual_damage: float = minf(amount * damage_multiplier, current_health)

	current_health -= actual_damage

	if current_health <= 0.0:
		is_dead = true

	damaged.emit(actual_damage)

	health_changed.emit(current_health, max_health)

	if is_dead:
		died.emit()


func heal(amount: float) -> void:

	if is_dead or amount <= 0.0:
		return

	var actual_heal: float = minf(
		amount,
		max_health - current_health
	)

	if actual_heal <= 0.0:
		return

	current_health += actual_heal

	healed.emit(actual_heal)

	health_changed.emit(current_health, max_health)


func get_health_percentage() -> float:

	return current_health / max_health


func reset_health() -> void:

	is_dead = false
	current_health = max_health

	health_changed.emit(current_health, max_health)


func revive(amount: float) -> void:
	if not is_dead or amount <= 0.0:
		return
	is_dead = false
	current_health = clampf(amount, 1.0, max_health)
	health_changed.emit(current_health, max_health)


func increase_max_health(amount: float) -> void:

	if is_dead or amount <= 0.0:
		return

	max_health += amount
	current_health += amount

	health_changed.emit(current_health, max_health)


func set_max_health(value: float, grant_increase_as_health: bool = false) -> void:
	var new_maximum: float = maxf(value, 1.0)
	if is_equal_approx(new_maximum, max_health):
		return
	var difference: float = new_maximum - max_health
	max_health = new_maximum
	if grant_increase_as_health and difference > 0.0:
		current_health += difference
	current_health = clampf(current_health, 0.0, max_health)
	health_changed.emit(current_health, max_health)
