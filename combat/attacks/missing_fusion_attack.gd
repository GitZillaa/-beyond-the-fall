class_name MissingFusionAttack
extends WeaponAttack

const RUNTIME: Script = preload("res://combat/projectiles/character_weapon_runtime.gd")
const PERSISTENT: Dictionary = {&"dragonstorm": &"killer_kite", &"lawnmower_of_doom": &"death_spinner"}
const MODES: Dictionary = {&"vegetable_apocalypse": &"angry_turnip", &"mole_mafia": &"pocket_mole", &"paper_air_force": &"paper_squadron", &"house_always_wins": &"deck_of_chaos", &"power_grid_collapse": &"battery_bomb", &"angry_hedgehog_protocol": &"static_fur", &"motherquacker": &"duck_destroy", &"return_to_sender": &"ricochet"}


func tick(controller: WeaponController, weapon: WeaponInstance, _delta: float) -> void:
	if not PERSISTENT.has(weapon.data.id): return
	var runtime: CharacterWeaponRuntime = weapon.runtime_state.get("fusion_runtime") as CharacterWeaponRuntime
	if not is_instance_valid(runtime):
		runtime = RUNTIME.new() as CharacterWeaponRuntime; controller.get_tree().current_scene.add_child(runtime); runtime.configure_persistent(controller, weapon); runtime.mode = PERSISTENT[weapon.data.id]
		if runtime.mode == &"killer_kite": runtime.line = MeshInstance3D.new(); runtime.add_child(runtime.line)
		elif runtime.mode == &"death_spinner" and runtime.visual != null: runtime.visual.hide()
		weapon.runtime_state["fusion_runtime"] = runtime


func execute(controller: WeaponController, weapon: WeaponInstance, enemies: Array[Node3D]) -> bool:
	if PERSISTENT.has(weapon.data.id): return false
	var target: Node3D = controller.find_nearest_enemy(enemies, controller.player.global_position, controller.get_attack_range(weapon))
	if not is_instance_valid(target) and weapon.data.id != &"angry_hedgehog_protocol": return false
	var count: int = _count(weapon)
	for index: int in range(count):
		var runtime := RUNTIME.new() as CharacterWeaponRuntime; controller.get_tree().current_scene.add_child(runtime); runtime.configure_attack(controller, weapon, target, index, count); runtime.mode = MODES.get(weapon.data.id, weapon.data.id)
		if weapon.data.id == &"vegetable_apocalypse": runtime.scale = Vector3.ONE * 1.8
		elif weapon.data.id == &"motherquacker": runtime.scale = Vector3.ONE * 2.0
	return true


func _count(weapon: WeaponInstance) -> int:
	match weapon.data.id:
		&"mole_mafia": return mini(3 + floori(float(weapon.level) / 2.0), 6)
		&"paper_air_force": return mini(4 + weapon.level, 10)
		&"house_always_wins": return mini(3 + weapon.level, 9)
		&"power_grid_collapse": return mini(2 + floori(float(weapon.level) / 2.0), 5)
		&"angry_hedgehog_protocol": return mini(8 + weapon.level * 2, 20)
		&"return_to_sender": return mini(3 + floori(float(weapon.level) / 2.0), 6)
	return 1
