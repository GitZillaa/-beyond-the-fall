extends Node

static var restart_generation: int = 0
static var failures: PackedStringArray = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main_scene := load("res://core/main.tscn") as PackedScene
	var main := main_scene.instantiate() as Node3D
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var manager: GameManager = main.get_node("Systems/GameManager")
	if restart_generation == 0:
		await _run_first_lifecycle(main, manager)
	else:
		await _verify_restarted_run(main, manager)


func _run_first_lifecycle(main: Node3D, manager: GameManager) -> void:
	var spawner: EnemySpawner = main.get_node("Systems/EnemySpawner")
	var director: DifficultyDirector = main.get_node("Systems/DifficultyDirector")
	var inventory: BuildInventory = main.get_node("Entities/Player/BuildInventory")
	var xp: XPComponent = main.get_node("Entities/Player/XPComponent")
	var player_health: HealthComponent = main.get_node("Entities/Player/HealthComponent")

	_check(manager.current_state == GameManager.GameState.MENU, "Scene starts in MENU")
	_check(get_tree().paused, "Main menu owns the initial pause")
	spawner._physics_process(10.0)
	_check(spawner.total_spawned == 0, "Spawner is inactive outside a run")

	manager.start_run(777)
	_check(manager.current_state == GameManager.GameState.PLAYING, "Run enters PLAYING")
	_check(manager.run_seed == 777 and not manager.run_id.is_empty(), "Run seed and ID are initialized")
	_check(inventory.weapons.size() == 1 and inventory.get_weapon(&"pulse") != null, "Run starts with Pulse only")
	spawner._physics_process(10.0)
	_check(spawner.total_spawned == 1, "Spawner creates enemies during an active run")
	manager._process(1.0)
	_check(is_equal_approx(manager.run_time, 1.0), "Active PLAYING time advances the run clock")
	EventBus.inventory_opened.emit()
	_check(manager.current_state == GameManager.GameState.PAUSED and manager.pause_reason == &"inventory", "Inventory pause is centrally coordinated")
	EventBus.inventory_closed.emit()
	_check(manager.current_state == GameManager.GameState.PLAYING, "Closing inventory safely resumes the run")
	manager.pause_game(&"regular")
	_check(manager.current_state == GameManager.GameState.PAUSED, "Regular pause uses the central state")
	manager.resume_game()

	var time_before: float = manager.run_time
	EventBus.upgrade_selection_started.emit()
	manager._process(10.0)
	_check(manager.current_state == GameManager.GameState.LEVEL_UP, "Level-up has a dedicated state")
	_check(is_equal_approx(manager.run_time, time_before), "Level-up pause stops run time")
	EventBus.upgrade_selection_finished.emit()
	_check(manager.current_state == GameManager.GameState.PLAYING, "Level-up returns to PLAYING")

	var start_values: Dictionary = director.get_values().duplicate()
	manager.run_time = director.standard_profile.duration_seconds
	director.call("_refresh_values")
	var end_values: Dictionary = director.get_values()
	_check(float(end_values["health"]) > float(start_values["health"]), "Health difficulty rises with active time")
	_check(float(end_values["spawn_interval"]) < float(start_values["spawn_interval"]), "Spawn interval accelerates with active time")
	manager.run_time = 0.0
	director.set_debug_profile(true)
	_check(director.get_profile().profile_id == &"debug_accelerated", "Debug profile is separate and selectable")

	var definitions: Array[EnemyData] = spawner.enemy_definitions
	_check(definitions.size() == 4, "Four enemy definitions are available")
	_check(definitions[1].movement_speed > definitions[0].movement_speed, "Runner is faster than Grunt")
	_check(definitions[2].base_health > definitions[0].base_health, "Brute is tougher than Grunt")
	_check(definitions[3].behavior_script != null, "Jumper owns a composed jump behavior")

	var spawned: bool = false
	for _attempt: int in range(4):
		spawned = spawner.spawn_debug_enemy(&"grunt")
		if spawned:
			break
		await get_tree().physics_frame
	_check(spawned, "Debug spawn uses validated spawn placement")
	_check(spawner.total_spawned == 2, "Spawner tracks total spawns")

	var elite_scene := load("res://enemies/basic_enemy.tscn") as PackedScene
	var elite := elite_scene.instantiate() as BasicEnemy
	elite.target = main.get_node("Entities/Player") as CharacterBody3D
	elite.configure(definitions[0], director.get_values(), true, director.get_profile())
	main.get_node("Entities").add_child(elite)
	elite.position = Vector3(3.0, 0.6, 0.0)
	_check(elite.is_elite and elite.health.max_health > definitions[0].base_health, "Elite applies data-driven health scaling")
	_check(elite.xp_reward > definitions[0].xp_reward, "Elite applies data-driven XP scaling")

	EventBus.damage_dealt.emit(12.0, Vector3.ZERO, false)
	xp.add_xp(5)
	player_health.take_damage(10.0)
	_check(is_equal_approx(manager.total_damage_dealt, 12.0), "Damage dealt is tracked")
	_check(manager.total_xp_collected == 5, "Collected XP is tracked")
	_check(is_equal_approx(manager.total_damage_received, 10.0), "Damage received is tracked")

	elite.health.take_damage(elite.health.current_health)
	_check(manager.enemies_killed == 1, "Enemy kills are tracked")
	var pickups: Array[Node] = get_tree().get_nodes_in_group("xp_pickups")
	_check(not pickups.is_empty() and (pickups.back() as XPPickup).xp_amount > definitions[0].xp_reward, "Elite death creates its scaled XP drop")
	player_health.take_damage(player_health.current_health)
	_check(manager.current_state == GameManager.GameState.GAME_OVER, "Player death enters GAME_OVER")
	_check(not manager.run_active and manager.run_end_reason == "player_death", "Player death closes the active run")
	_check(not manager.final_weapons.is_empty(), "Game over snapshots the final build")
	var run_ui: CanvasLayer = main.get_node("RunFlowUI")
	var game_over_panel := run_ui.get("game_over_menu") as Control
	var summary := run_ui.get("summary_label") as Label
	_check(game_over_panel.visible and summary.text.contains("Damage dealt"), "Game-over UI presents the run summary")

	restart_generation = 1
	manager.restart_run()


func _verify_restarted_run(main: Node3D, manager: GameManager) -> void:
	await get_tree().process_frame
	var inventory: BuildInventory = main.get_node("Entities/Player/BuildInventory")
	_check(manager.current_state == GameManager.GameState.PLAYING, "Restart automatically starts a fresh run")
	_check(manager.run_active and manager.enemies_killed == 0, "Restart resets run counters")
	_check(is_zero_approx(manager.total_damage_dealt) and manager.total_xp_collected == 0, "Restart clears accumulated statistics")
	_check(inventory.weapons.size() == 1 and inventory.items.is_empty(), "Restart clears temporary build progression")
	EventBus.damage_dealt.emit(7.0, Vector3.ZERO, false)
	_check(is_equal_approx(manager.total_damage_dealt, 7.0), "Restart does not leave duplicate signal listeners")
	_finish()


func _check(condition: bool, message: String) -> void:
	if condition:
		print("[PASS] ", message)
	else:
		failures.append(message)
		push_error("[FAIL] %s" % message)


func _finish() -> void:
	if failures.is_empty():
		print("Run/enemy engine tests passed.")
		get_tree().quit(0)
	else:
		print("Run/enemy engine tests failed: ", failures)
		get_tree().quit(1)
