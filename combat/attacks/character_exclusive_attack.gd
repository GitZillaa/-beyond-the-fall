class_name CharacterExclusiveAttack
extends WeaponAttack

const RUNTIME_SCRIPT: Script = preload("res://combat/projectiles/character_weapon_runtime.gd")


func tick(controller: WeaponController, weapon: WeaponInstance, _delta: float) -> void:
	if weapon.data.id not in [&"killer_kite", &"arcane_familiar", &"death_spinner"]:
		return
	var runtime: CharacterWeaponRuntime = weapon.runtime_state.get("persistent_runtime") as CharacterWeaponRuntime
	if not is_instance_valid(runtime):
		runtime = RUNTIME_SCRIPT.new() as CharacterWeaponRuntime
		controller.get_tree().current_scene.add_child(runtime)
		runtime.configure_persistent(controller, weapon)
		weapon.runtime_state["persistent_runtime"] = runtime


func execute(controller: WeaponController, weapon: WeaponInstance, enemies: Array[Node3D]) -> bool:
	var target: Node3D = controller.find_nearest_enemy(enemies, controller.player.global_position, controller.get_attack_range(weapon))
	if weapon.data.id == &"pocket_mole":
		var ground_targets: Array[Node3D] = []
		for enemy: Node3D in enemies:
			var definition: EnemyData = enemy.get("enemy_data") as EnemyData
			if definition == null or not definition.can_fly:
				ground_targets.append(enemy)
		target = controller.find_nearest_enemy(ground_targets, controller.player.global_position, controller.get_attack_range(weapon))
	if weapon.data.id in [&"killer_kite", &"arcane_familiar", &"death_spinner"]:
		return false
	if target == null and weapon.data.id != &"static_fur":
		return false
	match weapon.data.id:
		&"angry_turnip", &"pocket_mole", &"paper_squadron", &"deck_of_chaos":
			_spawn(controller, weapon, target, 0, 1)
		&"battery_bomb":
			_spawn(controller, weapon, target, 0, 1)
		&"static_fur":
			var count: int = mini(4 + weapon.level, 9)
			for index: int in range(count):
				_spawn(controller, weapon, null, index, count)
		&"duck_destroy":
			_spawn(controller, weapon, target, 0, 1)
		&"ricochet":
			var count: int = 1 + floori(float(weapon.level - 1) / 2.0)
			for index: int in range(count):
				_spawn(controller, weapon, target, index, count)
		_:
			return false
	return true


func _spawn(controller: WeaponController, weapon: WeaponInstance, target: Node3D, index: int, count: int) -> void:
	var runtime := RUNTIME_SCRIPT.new() as CharacterWeaponRuntime
	controller.get_tree().current_scene.add_child(runtime)
	runtime.configure_attack(controller, weapon, target, index, count)
