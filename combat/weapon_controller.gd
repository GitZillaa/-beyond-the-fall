class_name WeaponController
extends Node

signal attack_performed(weapon_id: StringName)

@onready var player: CharacterBody3D = get_parent()
@onready var player_health: HealthComponent = $"../HealthComponent"
@onready var inventory: BuildInventory = $"../BuildInventory"
@onready var stats: PlayerStats = $"../PlayerStats"
@onready var movement: Node = $"../MovementController"

var movement_burst_active: bool = false


func _physics_process(delta: float) -> void:
	if player_health.is_dead:
		return
	var ready_weapons: Array[WeaponInstance] = []
	for weapon: WeaponInstance in inventory.weapons:
		weapon.tick_cooldown(delta)
		if weapon.attack_behavior != null:
			weapon.attack_behavior.tick(self, weapon, delta)
		if weapon.cooldown_remaining <= 0.0 and weapon.attack_behavior != null:
			ready_weapons.append(weapon)
	var enemies: Array[Node3D] = get_living_enemies()
	_handle_movement_burst(enemies)
	if ready_weapons.is_empty() or enemies.is_empty():
		return
	for weapon: WeaponInstance in ready_weapons:
		if weapon.attack_behavior.execute(self, weapon, enemies):
			weapon.cooldown_remaining = get_attack_interval(weapon)
			attack_performed.emit(weapon.data.id)


func get_living_enemies() -> Array[Node3D]:
	var result: Array[Node3D] = []
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Node3D
		if enemy != null and is_enemy_alive(enemy):
			result.append(enemy)
	return result


func is_enemy_alive(enemy: Node3D) -> bool:
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
		return false
	var health := enemy.get_node_or_null("HealthComponent") as HealthComponent
	return health != null and not health.is_dead


func find_nearest_enemy(enemies: Array[Node3D], origin: Vector3, maximum_distance: float) -> Node3D:
	var nearest: Node3D
	var nearest_distance_squared: float = maximum_distance * maximum_distance
	for enemy: Node3D in enemies:
		if not is_enemy_alive(enemy):
			continue
		var distance_squared: float = origin.distance_squared_to(enemy.global_position)
		if distance_squared <= nearest_distance_squared:
			nearest_distance_squared = distance_squared
			nearest = enemy
	return nearest


func damage_enemy(enemy: Node3D, weapon: WeaponInstance, damage_multiplier: float = 1.0) -> bool:
	return bool(damage_enemy_result(enemy, weapon, damage_multiplier).get("hit", false))


func damage_enemy_result(enemy: Node3D, weapon: WeaponInstance, damage_multiplier: float = 1.0) -> Dictionary:
	if not is_enemy_alive(enemy):
		return {"hit": false, "critical": false, "killed": false}
	var health := enemy.get_node("HealthComponent") as HealthComponent
	var critical: bool = randf() < get_critical_chance(weapon)
	var final_damage: float = get_damage(weapon) * maxf(damage_multiplier, 0.0)
	if critical:
		final_damage *= get_critical_multiplier(weapon)
	if enemy.has_method("get_damage_multiplier"):
		final_damage *= float(enemy.call("get_damage_multiplier", weapon.data.attack_type))
	var health_before: float = health.current_health
	health.take_damage(final_damage)
	var actual_damage: float = health_before - health.current_health
	if actual_damage <= 0.0:
		return {"hit": false, "critical": critical, "killed": false}
	EventBus.damage_dealt.emit(actual_damage, enemy.global_position, critical)
	return {"hit": true, "critical": critical, "damage": actual_damage, "killed": health.is_dead}


func _handle_movement_burst(enemies: Array[Node3D]) -> void:
	var active: bool = float(movement.get("dash_timer")) > 0.0 or float(movement.get("slide_timer")) > 0.0
	if active and not movement_burst_active and not enemies.is_empty():
		for weapon: WeaponInstance in inventory.weapons:
			if weapon.special_cooldown_remaining > 0.0 or weapon.attack_behavior == null:
				continue
			if weapon.attack_behavior.execute_movement_bonus(self, weapon, enemies):
				weapon.special_cooldown_remaining = float(weapon.data.attack_parameters.get("movement_bonus_cooldown", 2.0))
	movement_burst_active = active


func get_damage(weapon: WeaponInstance) -> float:
	var level_scale: float = 1.0 + weapon.data.damage_per_level * (weapon.level - 1)
	var type_scale: float = stats.get_value(PlayerStats.ELECTRIC_DAMAGE) if weapon.data.attack_type == &"chain_lightning" else 1.0
	return weapon.data.base_damage * level_scale * stats.get_value(PlayerStats.WEAPON_DAMAGE) * type_scale


func get_attack_interval(weapon: WeaponInstance) -> float:
	var level_speed: float = 1.0 + weapon.data.attack_speed_per_level * (weapon.level - 1)
	var total_speed: float = level_speed * stats.get_value(PlayerStats.ATTACK_SPEED)
	var interval: float = weapon.data.attack_interval / maxf(total_speed, 0.01)
	if weapon.data.id == &"blade_tempest" and bool(movement.get("gliding")):
		interval /= 1.5
	return maxf(interval, 0.08)


func get_attack_range(weapon: WeaponInstance) -> float:
	var level_scale: float = 1.0 + weapon.data.range_per_level * (weapon.level - 1)
	return weapon.data.attack_range * level_scale * stats.get_value(PlayerStats.WEAPON_RANGE)


func get_critical_chance(weapon: WeaponInstance) -> float:
	var level_bonus: float = weapon.data.critical_chance_per_level * (weapon.level - 1)
	return clampf(weapon.data.critical_chance + level_bonus + stats.get_value(PlayerStats.CRITICAL_CHANCE), 0.0, 0.95)


func get_critical_multiplier(weapon: WeaponInstance) -> float:
	var level_bonus: float = weapon.data.critical_multiplier_per_level * (weapon.level - 1)
	return maxf(weapon.data.critical_multiplier + level_bonus + stats.get_value(PlayerStats.CRITICAL_MULTIPLIER), 1.0)


func spawn_shockwave_effect(radius: float, color: Color = Color(0.35, 0.85, 1.0, 0.8), origin: Vector3 = Vector3.INF) -> void:
	var ring := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.88
	mesh.outer_radius = 1.0
	ring.mesh = mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(ring)
	ring.global_position = (player.global_position if origin == Vector3.INF else origin) + Vector3.UP * 0.15
	ring.scale = Vector3.ONE * 0.15
	var tween := ring.create_tween().set_parallel(true)
	tween.tween_property(ring, "scale", Vector3.ONE * radius, 0.35)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.35)
	tween.chain().tween_callback(ring.queue_free)


func spawn_lightning_effect(start: Vector3, finish: Vector3, color: Color = Color(0.7, 0.9, 1.0, 0.95)) -> void:
	var beam := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	var distance: float = start.distance_to(finish)
	mesh.size = Vector3(0.06, 0.06, distance)
	beam.mesh = mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	beam.material_override = material
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(beam)
	beam.global_position = (start + finish) * 0.5
	beam.look_at(finish, Vector3.UP)
	var tween := beam.create_tween()
	tween.tween_property(material, "albedo_color:a", 0.0, 0.16)
	tween.tween_callback(beam.queue_free)
