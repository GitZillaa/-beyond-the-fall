class_name WindBladesAttack
extends WeaponAttack

const PROJECTILE_SCRIPT: Script = preload("res://combat/projectiles/wind_blade_projectile.gd")


func tick(_controller: WeaponController, weapon: WeaponInstance, delta: float) -> void:
	_initialize(weapon)
	var timers: Array = weapon.runtime_state["regen_timers"]
	for index: int in range(timers.size() - 1, -1, -1):
		timers[index] = float(timers[index]) - delta
		if float(timers[index]) <= 0.0:
			timers.remove_at(index)
			weapon.runtime_state["available_blades"] = mini(int(weapon.runtime_state["available_blades"]) + 1, get_max_blades(weapon))


func execute(controller: WeaponController, weapon: WeaponInstance, enemies: Array[Node3D]) -> bool:
	_initialize(weapon)
	if int(weapon.runtime_state["available_blades"]) <= 0:
		return false
	var target: Node3D = controller.find_nearest_enemy(enemies, controller.player.global_position, controller.get_attack_range(weapon))
	if target == null:
		return false
	weapon.runtime_state["available_blades"] = int(weapon.runtime_state["available_blades"]) - 1
	var timers: Array = weapon.runtime_state["regen_timers"]
	timers.append(float(weapon.data.attack_parameters.get("blade_regeneration", 2.0)))
	var projectile := PROJECTILE_SCRIPT.new() as WindBladeProjectile
	controller.get_tree().current_scene.add_child(projectile)
	projectile.configure(controller, weapon, target.global_position + Vector3.UP * 0.35)
	return true


func restore_blade(weapon: WeaponInstance) -> void:
	_initialize(weapon)
	var timers: Array = weapon.runtime_state["regen_timers"]
	if timers.is_empty():
		return
	timers.remove_at(0)
	weapon.runtime_state["available_blades"] = mini(int(weapon.runtime_state["available_blades"]) + 1, get_max_blades(weapon))


func get_max_blades(weapon: WeaponInstance) -> int:
	return mini(weapon.level + 2, 7)


func _initialize(weapon: WeaponInstance) -> void:
	var maximum: int = get_max_blades(weapon)
	var old_maximum: int = int(weapon.runtime_state.get("maximum_blades", maximum))
	if not weapon.runtime_state.has("available_blades"):
		weapon.runtime_state["available_blades"] = maximum
		weapon.runtime_state["regen_timers"] = []
	elif maximum > old_maximum:
		weapon.runtime_state["available_blades"] = int(weapon.runtime_state["available_blades"]) + maximum - old_maximum
	weapon.runtime_state["maximum_blades"] = maximum
