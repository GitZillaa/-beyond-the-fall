class_name NuclearPulseAttack
extends WeaponAttack


func execute(controller: WeaponController, weapon: WeaponInstance, enemies: Array[Node3D]) -> bool:
	var radius: float = controller.get_attack_range(weapon)
	var explosion_radius: float = float(weapon.data.attack_parameters.get("explosion_radius", 2.8))
	var max_explosions: int = int(weapon.data.attack_parameters.get("max_explosions", 4))
	var max_explosion_targets: int = int(weapon.data.attack_parameters.get("max_explosion_targets", 3))
	var explosion_damage: float = float(weapon.data.attack_parameters.get("explosion_damage_scale", 0.45))
	var primary_hits: Array[Node3D] = []
	var hit_any: bool = false
	for enemy: Node3D in enemies:
		if controller.player.global_position.distance_to(enemy.global_position) > radius:
			continue
		if controller.damage_enemy(enemy, weapon):
			hit_any = true
			if primary_hits.size() < max_explosions:
				primary_hits.append(enemy)
	if not hit_any:
		return false
	controller.spawn_shockwave_effect(radius, Color(0.3, 1.0, 0.45, 0.82))
	for source: Node3D in primary_hits:
		var secondary_count: int = 0
		controller.spawn_shockwave_effect(explosion_radius, Color(0.55, 1.0, 0.35, 0.68), source.global_position)
		for target: Node3D in enemies:
			if secondary_count >= max_explosion_targets:
				break
			if target == source or not controller.is_enemy_alive(target):
				continue
			if source.global_position.distance_to(target.global_position) <= explosion_radius:
				controller.damage_enemy(target, weapon, explosion_damage)
				secondary_count += 1
	return true
