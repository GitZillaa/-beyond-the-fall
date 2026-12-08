class_name ShockwaveAttack
extends WeaponAttack


func execute(
	controller: WeaponController,
	weapon: WeaponInstance,
	enemies: Array[Node3D]
) -> bool:
	var attack_range: float = controller.get_attack_range(weapon)
	var hit_any: bool = false
	for enemy: Node3D in enemies:
		if controller.player.global_position.distance_to(enemy.global_position) > attack_range:
			continue
		if controller.damage_enemy(enemy, weapon):
			hit_any = true
	if hit_any:
		controller.spawn_shockwave_effect(attack_range)
	return hit_any
