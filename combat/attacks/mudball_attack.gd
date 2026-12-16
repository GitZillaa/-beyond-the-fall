class_name MudballAttack
extends WeaponAttack

const PROJECTILE_SCRIPT: Script = preload("res://combat/projectiles/mudball_projectile.gd")


func execute(controller: WeaponController, weapon: WeaponInstance, enemies: Array[Node3D]) -> bool:
	var target: Node3D = controller.find_nearest_enemy(enemies, controller.player.global_position, controller.get_attack_range(weapon))
	if target == null:
		return false
	var origin: Vector3 = controller.player.global_position + Vector3.UP * 0.45
	var model := controller.player.get_node_or_null("MudlingModel") as MudlingModel
	if model != null and model.active:
		model.play_throw()
		origin = model.get_throw_position()
	var projectile := PROJECTILE_SCRIPT.new() as MudballProjectile
	controller.get_tree().current_scene.add_child(projectile)
	projectile.configure(controller, weapon, target.global_position + Vector3.UP * 0.35, origin)
	return true
