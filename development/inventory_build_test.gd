extends Node

var failures: PackedStringArray = []


func _ready() -> void:
	var player_scene := load("res://player/player.tscn") as PackedScene
	_check(player_scene != null, "Player scene loads")
	if player_scene == null:
		_finish()
		return

	var player := player_scene.instantiate() as CharacterBody3D
	add_child(player)
	await get_tree().process_frame

	var inventory := player.get_node("BuildInventory") as BuildInventory
	var stats := player.get_node("PlayerStats") as PlayerStats
	var health := player.get_node("HealthComponent") as HealthComponent
	var weapon_controller := player.get_node("WeaponController") as WeaponController
	_check(inventory.weapons.size() == 1, "Player starts with one weapon")
	_check(inventory.get_weapon(&"pulse") != null, "Player starts with Pulse")

	var first_pulse := WeaponInstance.new(inventory.get_weapon_definition(&"pulse"))
	var second_pulse := WeaponInstance.new(inventory.get_weapon_definition(&"pulse"))
	first_pulse.level_up()
	first_pulse.cooldown_remaining = 0.5
	_check(second_pulse.level == 1, "Weapon levels are instance-local")
	_check(is_zero_approx(second_pulse.cooldown_remaining), "Cooldowns are instance-local")

	_check(inventory.add_weapon(&"shockwave"), "Shockwave can occupy a free slot")
	_check(inventory.add_weapon(&"chain_lightning"), "Chain Lightning can occupy a free slot")
	_check(not inventory.has_free_weapon_slot(), "Three-weapon slot limit is enforced")
	_check(not inventory.add_weapon(&"pulse"), "Duplicate/new weapon cannot overflow slots")

	var pulse_target := _spawn_enemy(player.global_position + Vector3(2.0, 0.0, 0.0))
	var pulse_health := pulse_target.get_node("HealthComponent") as HealthComponent
	var pulse_before: float = pulse_health.current_health
	var enemy_list: Array[Node3D] = [pulse_target]
	inventory.get_weapon(&"pulse").attack_behavior.execute(
		weapon_controller, inventory.get_weapon(&"pulse"), enemy_list
	)
	_check(pulse_health.current_health < pulse_before, "Pulse damages a living target")

	var wave_target := _spawn_enemy(player.global_position + Vector3(3.0, 0.0, 0.0))
	var wave_health := wave_target.get_node("HealthComponent") as HealthComponent
	var wave_before: float = wave_health.current_health
	enemy_list = [pulse_target, wave_target]
	inventory.get_weapon(&"shockwave").attack_behavior.execute(
		weapon_controller, inventory.get_weapon(&"shockwave"), enemy_list
	)
	_check(wave_health.current_health < wave_before, "Shockwave damages multiple in-range targets")

	var chain_target := _spawn_enemy(player.global_position + Vector3(5.5, 0.0, 0.0))
	var chain_health := chain_target.get_node("HealthComponent") as HealthComponent
	var chain_before: float = chain_health.current_health
	enemy_list = [pulse_target, wave_target, chain_target]
	inventory.get_weapon(&"chain_lightning").attack_behavior.execute(
		weapon_controller, inventory.get_weapon(&"chain_lightning"), enemy_list
	)
	_check(chain_health.current_health < chain_before, "Chain Lightning reaches a chained target")

	_check(inventory.add_or_upgrade_item(&"power_core"), "Power Core can be added")
	_check(inventory.add_or_upgrade_item(&"power_core"), "Duplicate Power Core upgrades its slot")
	var power_core: ItemInstance = inventory.get_item(&"power_core")
	_check(inventory.items.size() == 1 and power_core.level == 2, "Duplicate item does not consume another slot")
	_check(is_equal_approx(stats.get_value(PlayerStats.WEAPON_DAMAGE), 1.3), "Item scaling reaches central stats")

	_check(inventory.add_or_upgrade_item(&"vital_core"), "Vital Core can be added")
	_check(is_equal_approx(health.max_health, 125.0), "Maximum health modifier reaches HealthComponent")
	inventory.apply_general_upgrade(&"speed")
	_check(is_equal_approx(stats.get_value(PlayerStats.MOVEMENT_SPEED), 1.1), "General upgrades use central stats")

	player.queue_free()
	await get_tree().process_frame
	await _test_upgrade_menu()
	_finish()


func _test_upgrade_menu() -> void:
	var main_scene := load("res://core/main.tscn") as PackedScene
	var main := main_scene.instantiate() as Node3D
	add_child(main)
	await get_tree().process_frame
	var menu: CanvasLayer = main.get_node("UpgradeMenu")
	var manager: GameManager = main.get_node("Systems/GameManager")
	manager.start_run(12345)
	var build: BuildInventory = main.get_node("Entities/Player/BuildInventory")
	var candidates: Array[Dictionary] = menu.call("_build_candidates")
	var keys: Dictionary = {}
	for candidate: Dictionary in candidates:
		keys[candidate["key"]] = true
	_check(candidates.size() >= 3, "Upgrade menu always has at least three candidates")
	_check(keys.size() == candidates.size(), "Upgrade candidates are unique")

	build.add_weapon(&"shockwave")
	build.add_weapon(&"chain_lightning")
	build.add_or_upgrade_item(&"power_core")
	build.add_or_upgrade_item(&"swift_boots")
	build.add_or_upgrade_item(&"vital_core")
	build.add_or_upgrade_item(&"accelerator")
	candidates = menu.call("_build_candidates")
	var offers_new_weapon: bool = false
	var offers_new_item: bool = false
	for candidate: Dictionary in candidates:
		offers_new_weapon = offers_new_weapon or StringName(candidate["kind"]) == &"new_weapon"
		offers_new_item = offers_new_item or StringName(candidate["kind"]) == &"new_item"
	_check(not offers_new_weapon, "Full weapon inventory suppresses new weapon offers")
	_check(not offers_new_item, "Full item inventory suppresses new item offers")

	EventBus.player_level_up.emit(99)
	_check(get_tree().paused, "Upgrade selection pauses the scene tree")
	menu.call("_choose_upgrade", {
		"kind": &"general",
		"id": &"damage",
		"key": "general:damage",
		"label": "test",
	})
	_check(not get_tree().paused, "Upgrade selection restores the previous pause state")
	main.queue_free()
	await get_tree().process_frame


func _spawn_enemy(position_value: Vector3) -> CharacterBody3D:
	var enemy_scene := load("res://enemies/basic_enemy.tscn") as PackedScene
	var enemy := enemy_scene.instantiate() as CharacterBody3D
	enemy.set("target", get_child(0))
	add_child(enemy)
	enemy.global_position = position_value
	return enemy


func _check(condition: bool, message: String) -> void:
	if condition:
		print("[PASS] ", message)
	else:
		failures.append(message)
		push_error("[FAIL] %s" % message)


func _finish() -> void:
	if failures.is_empty():
		print("Inventory/build tests passed.")
		get_tree().quit(0)
	else:
		print("Inventory/build tests failed: ", failures)
		get_tree().quit(1)
