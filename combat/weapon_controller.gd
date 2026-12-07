
extends Node

@export_group("Weapon Stats")
@export var weapon_name: String = "Pulse"
@export var damage: float = 10.0
@export var attack_interval: float = 0.8
@export var attack_range: float = 5.0
@export var critical_chance: float = 0.1
@export var critical_multiplier: float = 2.0
@export var weapon_level: int = 1

@onready var player: CharacterBody3D = get_parent()
@onready var player_health: HealthComponent = $"../HealthComponent"

var attack_timer: float = 0.0


func _physics_process(delta: float) -> void:

	if player_health.is_dead:
		return

	attack_timer = maxf(attack_timer - delta, 0.0)

	if attack_timer > 0.0:
		return

	var enemy := find_nearest_enemy()

	if enemy != null:
		attack(enemy)
		attack_timer = attack_interval


func find_nearest_enemy() -> Node3D:

	var nearest: Node3D = null
	var nearest_distance: float = attack_range

	for node in get_tree().get_nodes_in_group("enemies"):

		var enemy := node as Node3D

		if enemy == null:
			continue

		if enemy.is_queued_for_deletion():
			continue

		var health := enemy.get_node_or_null(
			"HealthComponent"
		) as HealthComponent

		if health == null or health.is_dead:
			continue

		var distance := player.global_position.distance_to(
			enemy.global_position
		)

		if distance <= nearest_distance:
			nearest_distance = distance
			nearest = enemy

	return nearest


func attack(enemy: Node3D) -> void:

	var health := enemy.get_node_or_null(
		"HealthComponent"
	) as HealthComponent

	if health == null or health.is_dead:
		return

	var critical: bool = randf() < critical_chance
	var final_damage: float = damage

	if critical:
		final_damage *= critical_multiplier

	var hit_position: Vector3 = enemy.global_position
	var health_before: float = health.current_health

	health.take_damage(final_damage)

	var actual_damage: float = health_before - health.current_health

	if actual_damage > 0.0:
		EventBus.damage_dealt.emit(
			actual_damage,
			hit_position,
			critical
		)

	print(
		"[Weapon] ", weapon_name,
		" | Damage: ", actual_damage,
		" | Critical: ", critical,
		" | Enemy HP: ", health.current_health
	)
