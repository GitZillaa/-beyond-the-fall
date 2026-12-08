extends Node

const ENEMY_SCENE: PackedScene = preload("res://enemies/basic_enemy.tscn")
const ENEMY_DATA: Array[EnemyData] = [
	preload("res://resources/enemies/grunt.tres"),
	preload("res://resources/enemies/runner.tres"),
	preload("res://resources/enemies/brute.tres"),
	preload("res://resources/enemies/jumper.tres"),
	preload("res://resources/enemies/flyer.tres"),
	preload("res://resources/enemies/wisp.tres"),
]


func _ready() -> void:
	var main_scene := load("res://core/main.tscn") as PackedScene
	var main := main_scene.instantiate() as Node3D
	add_child(main)
	await get_tree().process_frame
	var manager: GameManager = main.get_node("Systems/GameManager")
	manager.start_run(4242)
	await EventBus.world_generation_finished
	var entities: Node3D = main.get_node("Entities")
	var player: CharacterBody3D = entities.get_node("Player")
	player.get_node("WeaponController").process_mode = Node.PROCESS_MODE_DISABLED
	(player.get_node("HealthComponent") as HealthComponent).invulnerable = true
	var world: WorldGenerator = main.get_node("World/WorldGenerator")
	var director: DifficultyDirector = main.get_node("Systems/DifficultyDirector")
	main.get_node("Systems/EnemySpawner").set_physics_process(false)
	var eligible_modules: Array[Dictionary] = []
	for module: Dictionary in world.graph.nodes:
		var module_data: WorldModuleData = module["data"]
		if module_data.module_type != WorldModuleData.ModuleType.SECRET_ISLAND:
			eligible_modules.append(module)
	for i: int in range(200):
		var enemy := ENEMY_SCENE.instantiate() as BasicEnemy
		enemy.target = player
		enemy.configure(ENEMY_DATA[i % ENEMY_DATA.size()], director.get_values(), false, director.get_profile())
		entities.add_child(enemy)
		var module: Dictionary = eligible_modules[i % eligible_modules.size()]
		var ground_clearance: float = enemy.enemy_data.size * 0.55 + 0.15
		var offset := Vector3((i % 5 - 2) * 1.4, ground_clearance, ((i / 5) % 5 - 2) * 1.4)
		enemy.global_position = (module["position"] as Vector3) + offset + (Vector3.UP * enemy.enemy_data.flight_height if enemy.enemy_data.can_fly else Vector3.ZERO)
	var started: int = Time.get_ticks_usec()
	var physics_cpu_seconds: float = 0.0
	for _frame: int in range(120):
		await get_tree().physics_frame
		physics_cpu_seconds += float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS))
	var elapsed_ms: float = (Time.get_ticks_usec() - started) / 1000.0
	var remaining: int = get_tree().get_nodes_in_group("enemies").size()
	print("[PERF] 200 enemies, 120 physics frames: %.2f ms wall time, %.3f ms average physics CPU, %d remaining" % [elapsed_ms, physics_cpu_seconds * 1000.0 / 120.0, remaining])
	get_tree().quit(0 if remaining >= 180 else 1)
