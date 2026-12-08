class_name ThunderstormAttack
extends WeaponAttack


func execute(controller: WeaponController, weapon: WeaponInstance, enemies: Array[Node3D]) -> bool:
	var origin: Vector3 = controller.player.global_position + Vector3.UP * 0.5
	var first: Node3D = controller.find_nearest_enemy(enemies, origin, controller.get_attack_range(weapon))
	if first == null:
		return false
	var max_targets: int = int(weapon.data.attack_parameters.get("max_targets", 7))
	var jump_range: float = float(weapon.data.attack_parameters.get("jump_range", 6.0))
	var critical_strikes: int = int(weapon.data.attack_parameters.get("critical_bonus_strikes", 2))
	var hit: Array[Node3D] = []
	var frontier: Array[Node3D] = [first]
	while not frontier.is_empty() and hit.size() < max_targets:
		var target: Node3D = frontier.pop_front()
		if target in hit or not controller.is_enemy_alive(target):
			continue
		hit.append(target)
		var result: Dictionary = controller.damage_enemy_result(target, weapon)
		controller.spawn_lightning_effect(origin, target.global_position, Color(0.72, 0.45, 1.0, 0.95))
		origin = target.global_position
		var branch_count: int = 2 if bool(result.get("critical", false)) else 1
		if bool(result.get("critical", false)):
			branch_count = mini(branch_count + critical_strikes, max_targets - hit.size())
		var candidates: Array[Node3D] = _nearest_candidates(controller, enemies, hit, target.global_position, jump_range)
		for index: int in range(mini(branch_count, candidates.size())):
			if candidates[index] not in frontier:
				frontier.append(candidates[index])
			if bool(result.get("critical", false)):
				controller.spawn_lightning_effect(target.global_position, candidates[index].global_position, Color.WHITE)
	return not hit.is_empty()


func _nearest_candidates(controller: WeaponController, enemies: Array[Node3D], excluded: Array[Node3D], origin: Vector3, radius: float) -> Array[Node3D]:
	var result: Array[Node3D] = []
	for enemy: Node3D in enemies:
		if enemy in excluded or not controller.is_enemy_alive(enemy) or origin.distance_to(enemy.global_position) > radius:
			continue
		result.append(enemy)
	result.sort_custom(func(a: Node3D, b: Node3D) -> bool: return origin.distance_squared_to(a.global_position) < origin.distance_squared_to(b.global_position))
	return result
