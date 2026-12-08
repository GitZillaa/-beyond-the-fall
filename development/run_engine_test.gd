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
	var movement: Node = main.get_node("Entities/Player/MovementController")

	_check(manager.current_state == GameManager.GameState.MENU, "Scene starts in MENU")
	_check(get_tree().paused, "Main menu owns the initial pause")
	spawner._physics_process(10.0)
	_check(spawner.total_spawned == 0, "Spawner is inactive outside a run")

	manager.start_run(777)
	await EventBus.world_generation_finished
	_check(manager.current_state == GameManager.GameState.PLAYING, "Run enters PLAYING")
	_check(manager.run_seed == 777 and not manager.run_id.is_empty(), "Run seed and ID are initialized")
	_check(inventory.weapons.size() == 1 and inventory.get_weapon(&"pulse") != null, "Run starts with Pulse only")
	_check(int(movement.call("evaluate_wall_activation", Vector3.FORWARD, Vector3.RIGHT, 0.05, Vector3(0.0, 9.0, -8.0))) == 1, "Ground jump protection rejects immediate wall activation")
	_check(int(movement.call("evaluate_wall_activation", Vector3.FORWARD, Vector3.RIGHT, 0.25, Vector3(0.0, 7.0, -8.0))) == 5, "Deliberate parallel movement activates wallrun")
	_check(int(movement.call("evaluate_wall_activation", -Vector3.RIGHT, Vector3.RIGHT, 0.25, Vector3(0.0, 4.0, 0.0))) == 1, "Ascending jump cannot become an automatic wallride")
	movement.call("start_wall_jump", Vector3.RIGHT)
	_check(not bool(movement.call("is_valid_wall", Vector3.RIGHT)), "Walljump lock prevents immediate reattachment to the same wall")
	movement.call("reset_for_run")
	_check(bool(movement.call("handle_jump", true)) and bool(movement.call("handle_jump", false)), "Normal and double jumps remain available")
	movement.call("reset_for_run")
	var world_generator: WorldGenerator = main.get_node("World/WorldGenerator")
	print("[METRIC] Seed 777 generation: %.2f ms, %d modules, %d connections" % [world_generator.generation_duration_ms, world_generator.graph.nodes.size(), world_generator.graph.connections.size()])
	var previous_world: Node3D = world_generator.generated_root
	manager.debug_regenerate_world(777)
	await EventBus.world_generation_finished
	_check(not is_instance_valid(previous_world) and is_instance_valid(world_generator.generated_root), "Regeneration cleans the previous generated world")
	_check(manager.current_state == GameManager.GameState.PLAYING, "Run timer starts only after regenerated world initialization")
	await get_tree().physics_frame
	spawner._physics_process(10.0)
	_check(spawner.total_spawned == 1, "Spawner creates enemies during an active run")
	var spawned_enemy: BasicEnemy = get_tree().get_nodes_in_group("enemies").back() as BasicEnemy
	var spawned_module: int = world_generator.navigation.get_module_at(spawned_enemy.global_position)
	var spawned_data: WorldModuleData = world_generator.graph.nodes[spawned_module]["data"]
	_check(spawned_module >= 0 and spawned_data.module_type not in [WorldModuleData.ModuleType.START_ISLAND, WorldModuleData.ModuleType.SECRET_ISLAND], "Enemies spawn only on eligible generated module surfaces")
	var spawn_total_at_limit: int = spawner.total_spawned
	director.current_values["enemy_limit"] = get_tree().get_nodes_in_group("enemies").size()
	spawner.spawn_timer = 0.0
	spawner._physics_process(1.0)
	_check(spawner.total_spawned == spawn_total_at_limit, "Generated-world spawning still respects the enemy limit")
	director.call("_refresh_values")
	var run_time_before_tick: float = manager.run_time
	manager._process(1.0)
	_check(is_equal_approx(manager.run_time, run_time_before_tick + 1.0), "Active PLAYING time advances the run clock")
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
	_check(definitions.size() == 6, "Six enemy definitions including Sky Stalker and Wisp are available")
	_check(definitions[1].movement_speed > definitions[0].movement_speed, "Runner is faster than Grunt")
	_check(definitions[2].base_health > definitions[0].base_health, "Brute is tougher than Grunt")
	_check(definitions[3].behavior_script != null, "Jumper owns a composed jump behavior")
	_check(definitions[1].maximum_jump_distance > definitions[0].maximum_jump_distance and definitions[2].minimum_path_width > definitions[0].minimum_path_width, "Enemy types own distinct traversal limits")
	_check(definitions[4].can_fly and definitions[4].base_health < definitions[0].base_health, "Flyer has a dedicated light flying profile")
	_check(definitions[5].can_fly and definitions[5].flight_behavior == "ranged_orbit", "Wisp has a dedicated ranged flight profile")
	_check(is_equal_approx(definitions[4].minimum_spawn_time, 30.0) and is_equal_approx(definitions[5].minimum_spawn_time, 90.0), "Flight enemies unlock at the configured 30s and 90s thresholds")
	_check(roundi(director.standard_profile.sample(director.standard_profile.flying_enemy_limit_curve, 0.0, 1.0)) == 1 and roundi(director.debug_profile.sample(director.debug_profile.flying_enemy_limit_curve, 0.0, 2.0)) == 2, "Standard and debug profiles have separate initial flying-enemy caps")
	var test_edge: Dictionary = {"minimum_width": 2.0, "required_capability": &"jump", "length": 2.5, "height_difference": 0.0}
	_check(world_generator.navigation._edge_allowed(test_edge, definitions[1]) and not world_generator.navigation._edge_allowed(test_edge, definitions[2]), "Route filtering respects Runner and Brute traversal capabilities")
	var jumper_edge: Dictionary = {"minimum_width": 2.0, "required_capability": &"jump", "length": 6.5, "height_difference": 2.5}
	_check(world_generator.navigation._edge_allowed(jumper_edge, definitions[3]) and not world_generator.navigation._edge_allowed(jumper_edge, definitions[0]), "Jumper accepts elevated jump routes that Grunt cannot traverse")
	var synthetic_graph := WorldGraph.new()
	var synthetic_data: WorldModuleData = world_generator.biome.module_definitions[1]
	synthetic_graph.add_node(synthetic_data, Vector3.ZERO, 0)
	synthetic_graph.add_node(synthetic_data, Vector3(-8.0, 0.0, 0.0), 0)
	synthetic_graph.add_node(synthetic_data, Vector3(-8.0, 0.0, -8.0), 0)
	synthetic_graph.add_node(synthetic_data, Vector3(3.0, 0.0, 0.0), 0)
	synthetic_graph.add_connection(0, 1, &"bridge")
	synthetic_graph.add_connection(1, 2, &"bridge")
	synthetic_graph.add_connection(2, 3, &"bridge")
	synthetic_graph.add_connection(0, 3, &"jump")
	synthetic_graph.connections.back()["cost"] = 20.0
	var synthetic_navigation := WorldNavigationService.new()
	synthetic_navigation.configure(synthetic_graph)
	var reliable_route: PackedInt32Array = synthetic_navigation.find_route(0, 3, definitions[1])
	_check(reliable_route.size() == 4 and reliable_route[1] == 1, "Weighted routing prefers a reliable detour that initially leads away from the player")
	var brute_route: PackedInt32Array = synthetic_navigation.find_route(0, 3, definitions[2])
	_check(brute_route.size() == 4, "Brute rejects the short jump edge and keeps the safe bridge route")
	synthetic_navigation.free()

	var spawned: bool = false
	for _attempt: int in range(4):
		spawned = spawner.spawn_debug_enemy(&"grunt")
		if spawned:
			break
		await get_tree().physics_frame
	_check(spawned, "Debug spawn uses validated spawn placement")
	_check(spawner.total_spawned == 2, "Spawner tracks total spawns")

	var elite_scene := load("res://enemies/basic_enemy.tscn") as PackedScene
	var fallen := elite_scene.instantiate() as BasicEnemy
	fallen.target = main.get_node("Entities/Player") as CharacterBody3D
	fallen.configure(definitions[0], director.get_values(), false, director.get_profile())
	main.get_node("Entities").add_child(fallen)
	fallen.global_position = Vector3(0.0, world_generator.world_config.kill_plane_height - 2.0, 0.0)
	var kills_before_cleanup: int = manager.enemies_killed
	var pickups_before_cleanup: int = get_tree().get_nodes_in_group("xp_pickups").size()
	world_generator._physics_process(0.1)
	await get_tree().process_frame
	_check(manager.enemies_killed == kills_before_cleanup and get_tree().get_nodes_in_group("xp_pickups").size() == pickups_before_cleanup, "Fallen enemy cleanup creates no artificial kill or XP reward")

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
