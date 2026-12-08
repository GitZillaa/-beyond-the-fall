class_name ArcaneOrbAttack
extends WeaponAttack

const PROJECTILE_SCRIPT: Script = preload("res://combat/projectiles/arcane_orb_projectile.gd")


func execute(controller: WeaponController, weapon: WeaponInstance, enemies: Array[Node3D]) -> bool:
	var target: Node3D = controller.find_nearest_enemy(enemies, controller.player.global_position, controller.get_attack_range(weapon))
	if target == null:
		return false
	var projectile_count: int = 1 + floori(float(weapon.level - 1) / 2.0)
	for index: int in range(projectile_count):
		var projectile := PROJECTILE_SCRIPT.new() as ArcaneOrbProjectile
		controller.get_tree().current_scene.add_child(projectile)
		projectile.configure(controller, weapon, target, index, projectile_count)
	return true
