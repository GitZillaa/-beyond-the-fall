extends Node

var failures := PackedStringArray()


func _ready() -> void:
	var course_scene := load("res://development/traversal_test.tscn") as PackedScene
	var course := course_scene.instantiate() as Node3D
	add_child(course)
	for _frame: int in range(5):
		await get_tree().physics_frame
	await get_tree().physics_frame
	var player: CharacterBody3D = course.get_node("Entities/Player")
	var movement: Node = player.get_node("MovementController")
	movement.process_mode = Node.PROCESS_MODE_DISABLED
	player.global_position = Vector3(-6.0, 0.5, 10.6)
	var vault: Dictionary = movement.call("_find_ledge", Vector3.FORWARD, 1.35, 0.4, 1.3, 1.8)
	_check(not vault.is_empty() and float(vault["height"]) >= 0.4, "Vault detects a valid low obstacle and clear landing")
	player.global_position = Vector3(22.0, 0.5, 7.0)
	var rejected_vault: Dictionary = movement.call("_find_ledge", Vector3.FORWARD, 1.35, 0.4, 1.3, 1.8)
	_check(rejected_vault.is_empty(), "Vault rejects a mantle-height platform")
	player.global_position = Vector3(8.0, 0.5, 7.0)
	var mantle: Dictionary = movement.call("_find_ledge", Vector3.FORWARD, 1.1, 1.0, 2.5, 1.0)
	_check(not mantle.is_empty() and float(mantle["height"]) >= 1.0, "Mantle detects a reachable ledge with collision-free target")
	var flyers: Array[Node] = get_tree().get_nodes_in_group("enemies")
	_check(not flyers.is_empty() and (flyers[0] as BasicEnemy).enemy_data.can_fly, "Traversal course includes the Flyer")
	var has_wisp: bool = false
	for node: Node in flyers:
		var flying_enemy := node as BasicEnemy
		if flying_enemy != null and flying_enemy.enemy_data.id == &"wisp":
			has_wisp = true
	_check(has_wisp, "Traversal course includes the ranged Wisp")
	if not flyers.is_empty():
		var flyer := flyers[0] as BasicEnemy
		var before: Vector3 = flyer.global_position
		flyer._physics_process(0.25)
		_check(flyer.global_position.distance_to(before) > 0.01 and absf(flyer.velocity.y) > 0.01, "Flyer pursues the player in three dimensions")
		flyer.global_position = Vector3(-7.0, 3.0, -10.0)
		await get_tree().physics_frame
		var avoided_direction: Vector3 = flyer._avoid_flight_obstacle(Vector3.LEFT)
		_check(avoided_direction != Vector3.LEFT and avoided_direction.y > 0.0, "Flight navigation steers around a wall instead of crossing it")
	var enemy_scene := load("res://enemies/basic_enemy.tscn") as PackedScene
	var grunt := enemy_scene.instantiate() as BasicEnemy
	grunt.target = player
	grunt.configure(load("res://resources/enemies/grunt.tres") as EnemyData, {"health": 1.0, "damage": 1.0, "speed": 1.0}, false, load("res://resources/difficulty/standard.tres") as DifficultyProfile)
	course.get_node("Entities").add_child(grunt)
	grunt.global_position = Vector3(-18.7, 2.51, -7.0)
	grunt.target = null
	for _frame: int in range(10):
		await get_tree().physics_frame
	grunt.process_mode = Node.PROCESS_MODE_DISABLED
	_check(not grunt._has_safe_ground_ahead(Vector3.RIGHT), "Ground enemy forward probe detects an unprotected gap")
	grunt.navigation_waypoint = Vector3(-11.5, 2.5, -7.0)
	var grunt_jump: Dictionary = grunt._find_dynamic_jump(Vector3.RIGHT)
	_check(not grunt_jump.is_empty(), "Grunt finds a safe dynamic jump across a short gap")
	var grunt_data: EnemyData = grunt.enemy_data
	grunt.enemy_data = load("res://resources/enemies/brute.tres") as EnemyData
	var brute_jump: Dictionary = grunt._find_dynamic_jump(Vector3.RIGHT)
	_check(brute_jump.is_empty(), "Brute rejects the same gap when it exceeds its traversal profile")
	grunt.enemy_data = grunt_data
	grunt.stationary_duration = 2.0
	grunt.progress_timer = 1.0
	grunt.last_progress_position = grunt.global_position
	grunt.last_target_distance = grunt.global_position.distance_to(grunt.navigation_waypoint)
	grunt._update_stuck_detection(0.1)
	_check(grunt.behavior_state == &"stuck_recovery" or grunt.recovery_timer > 0.0, "Stuck detection triggers route or local recovery")
	var projectile_script: Script = load("res://enemies/enemy_projectile.gd") as Script
	var projectile: Node3D = projectile_script.new() as Node3D
	course.get_node("Entities").add_child(projectile)
	var health: HealthComponent = player.get_node("HealthComponent")
	health.invulnerable = false
	health.reset_health()
	var health_before: float = health.current_health
	projectile.call("configure", player.global_position + Vector3(0.0, 0.0, 3.0), player.global_position, 12.0, 7.0, 2.0, flyers[0])
	for _step: int in range(4):
		projectile.call("_physics_process", 0.1)
	await get_tree().process_frame
	_check(health.current_health < health_before, "Wisp projectile damages the player through HealthComponent")
	var wall_projectile: Node3D = projectile_script.new() as Node3D
	course.get_node("Entities").add_child(wall_projectile)
	wall_projectile.call("configure", Vector3(-6.0, 0.7, 11.0), Vector3(-6.0, 0.7, 5.0), 12.0, 7.0, 2.0, flyers[0])
	for _frame: int in range(20):
		await get_tree().physics_frame
	_check(not is_instance_valid(wall_projectile), "Wisp projectile is removed by world geometry")
	_finish()


func _check(condition: bool, message: String) -> void:
	if condition:
		print("[PASS] ", message)
	else:
		failures.append(message)
		push_error("[FAIL] %s" % message)


func _finish() -> void:
	if failures.is_empty():
		print("Traversal validation tests passed.")
		get_tree().quit(0)
	else:
		get_tree().quit(1)
