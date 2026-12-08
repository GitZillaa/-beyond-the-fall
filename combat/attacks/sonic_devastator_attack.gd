class_name SonicDevastatorAttack
extends WeaponAttack


func execute(controller: WeaponController, weapon: WeaponInstance, enemies: Array[Node3D]) -> bool:
	return _release_wave(controller, weapon, enemies, 1.0)


func execute_movement_bonus(controller: WeaponController, weapon: WeaponInstance, enemies: Array[Node3D]) -> bool:
	var scale: float = float(weapon.data.attack_parameters.get("movement_bonus_damage_scale", 0.7))
	return _release_wave(controller, weapon, enemies, scale)


func _release_wave(controller: WeaponController, weapon: WeaponInstance, enemies: Array[Node3D], base_multiplier: float) -> bool:
	var speed: float = Vector2(controller.player.velocity.x, controller.player.velocity.z).length()
	var maximum_speed: float = maxf(float(weapon.data.attack_parameters.get("maximum_scaling_speed", 22.0)), 0.01)
	var maximum_bonus: float = maxf(float(weapon.data.attack_parameters.get("maximum_speed_bonus", 1.0)), 0.0)
	var speed_factor: float = clampf(speed / maximum_speed, 0.0, 1.0)
	var damage_scale: float = base_multiplier * (1.0 + maximum_bonus * speed_factor)
	var range_bonus: float = maxf(float(weapon.data.attack_parameters.get("maximum_range_bonus", 0.5)), 0.0)
	var radius: float = controller.get_attack_range(weapon) * (1.0 + range_bonus * speed_factor)
	var hit_any: bool = false
	for enemy: Node3D in enemies:
		if controller.player.global_position.distance_to(enemy.global_position) <= radius:
			hit_any = controller.damage_enemy(enemy, weapon, damage_scale) or hit_any
	if hit_any:
		controller.spawn_shockwave_effect(radius, Color(0.2, 0.7, 1.0, 0.82))
	return hit_any
