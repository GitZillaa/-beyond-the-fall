class_name FusionUltraAttack
extends WeaponAttack

const RUNTIME: Script = preload("res://combat/projectiles/fusion_ultra_runtime.gd")


func tick(controller: WeaponController, weapon: WeaponInstance, _delta: float) -> void:
	if weapon.data.id not in [&"blade_tempest", &"arcane_cataclysm", &"arcane_legion"]: return
	var runtime: FusionUltraRuntime = weapon.runtime_state.get("ultra_runtime") as FusionUltraRuntime
	if not is_instance_valid(runtime):
		runtime = RUNTIME.new() as FusionUltraRuntime
		controller.get_tree().current_scene.add_child(runtime)
		runtime.configure_persistent(controller, weapon)
		weapon.runtime_state["ultra_runtime"] = runtime


func execute(controller: WeaponController, weapon: WeaponInstance, enemies: Array[Node3D]) -> bool:
	if weapon.data.id == &"arcane_legion": return false
	var target: Node3D = controller.find_nearest_enemy(enemies, controller.player.global_position, controller.get_attack_range(weapon))
	if not is_instance_valid(target): return false
	var count: int = 1
	if weapon.data.id == &"arcane_cataclysm": count = mini(2 + floori(float(weapon.level) / 2.0), 5)
	for index: int in range(count):
		var runtime := RUNTIME.new() as FusionUltraRuntime
		controller.get_tree().current_scene.add_child(runtime)
		runtime.configure_projectile(controller, weapon, target, index, count)
	return true
