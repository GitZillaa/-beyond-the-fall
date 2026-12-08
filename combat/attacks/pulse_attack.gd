class_name PulseAttack
extends WeaponAttack


func execute(
	controller: WeaponController,
	weapon: WeaponInstance,
	enemies: Array[Node3D]
) -> bool:
	var target: Node3D = controller.find_nearest_enemy(
		enemies,
		controller.player.global_position,
		controller.get_attack_range(weapon)
	)
	if target == null:
		return false
	controller.damage_enemy(target, weapon)
	return true
