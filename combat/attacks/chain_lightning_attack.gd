class_name ChainLightningAttack
extends WeaponAttack


func execute(
	controller: WeaponController,
	weapon: WeaponInstance,
	enemies: Array[Node3D]
) -> bool:
	var first_target: Node3D = controller.find_nearest_enemy(
		enemies,
		controller.player.global_position,
		controller.get_attack_range(weapon)
	)
	if first_target == null:
		return false

	var max_targets: int = int(weapon.data.attack_parameters.get("max_targets", 3))
	var jump_range: float = float(weapon.data.attack_parameters.get("jump_range", 5.0))
	var hit_targets: Array[Node3D] = []
	var current: Node3D = first_target
	var origin: Vector3 = controller.player.global_position + Vector3.UP * 0.5

	while current != null and hit_targets.size() < max_targets:
		hit_targets.append(current)
		controller.damage_enemy(current, weapon)
		controller.spawn_lightning_effect(origin, current.global_position)
		origin = current.global_position
		current = _find_next_target(controller, enemies, hit_targets, origin, jump_range)

	return true


func _find_next_target(
	controller: WeaponController,
	enemies: Array[Node3D],
	hit_targets: Array[Node3D],
	origin: Vector3,
	jump_range: float
) -> Node3D:
	var candidates: Array[Node3D] = []
	for enemy: Node3D in enemies:
		if enemy in hit_targets:
			continue
		if not controller.is_enemy_alive(enemy):
			continue
		candidates.append(enemy)
	return controller.find_nearest_enemy(candidates, origin, jump_range)
