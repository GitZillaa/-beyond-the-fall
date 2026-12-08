extends SceneTree

var failures := PackedStringArray()
var generator := WorldGraphGenerator.new()
var config: WorldConfig
var biome: BiomeData


func _initialize() -> void:
	config = load("res://resources/world/fractured_lands_config.tres") as WorldConfig
	biome = load("res://resources/world/fractured_lands.tres") as BiomeData
	_run_tests()
	if failures.is_empty():
		print("World generation tests passed for 100 seeds.")
		quit(0)
	else:
		push_error("World generation tests failed: %s" % "; ".join(failures))
		quit(1)


func _run_tests() -> void:
	_check(config != null and biome != null, "world resources load")
	if config == null or biome == null:
		return
	_check(config.validate().is_empty(), "default configuration is valid")
	_check(biome.is_valid_definition(), "Fractured Lands biome is valid")
	var first: WorldGraph = generator.generate(1337, config, biome)
	var repeated: WorldGraph = generator.generate(1337, config, biome)
	var different: WorldGraph = generator.generate(7331, config, biome)
	_check(first != null and repeated != null and different != null, "reference seeds generate")
	if first != null and repeated != null and different != null:
		_check(first.signature() == repeated.signature(), "same seed has identical module structure")
		_check(first.signature() != different.signature(), "different seeds have different module structures")
	var failed_seeds := PackedStringArray()
	for seed_value: int in range(100):
		var graph: WorldGraph = generator.generate(seed_value, config, biome)
		if graph == null:
			failed_seeds.append("%d:no graph" % seed_value)
			continue
		var errors: PackedStringArray = generator.validate_graph(graph, config)
		if not errors.is_empty():
			failed_seeds.append("%d:%s" % [seed_value, ",".join(errors)])
			continue
		_check(_count_type(graph, WorldModuleData.ModuleType.START_ISLAND) == 1, "seed %d has exactly one start" % seed_value)
		_check(_count_type(graph, WorldModuleData.ModuleType.ARENA_ISLAND) >= config.reserved_boss_arenas, "seed %d has reserved arenas" % seed_value)
		_check(graph.reachable_from_start(true).size() == graph.nodes.size(), "seed %d is fully reachable" % seed_value)
		_check(graph.connections.size() > graph.nodes.size() - 1, "seed %d contains at least one alternate route" % seed_value)
		_check(_connections_are_typed(graph), "seed %d connections expose traversal metadata" % seed_value)
		_check(_spawn_points_are_valid(graph), "seed %d spawn points belong to eligible surfaces" % seed_value)
	_check(failed_seeds.is_empty(), "100-seed stress test failures: %s" % "; ".join(failed_seeds))
	var invalid := config.duplicate() as WorldConfig
	invalid.target_module_count = 0
	_check(generator.generate(1, invalid, biome) == null, "invalid configuration is rejected")
	var limited := config.duplicate() as WorldConfig
	limited.maximum_generation_attempts = 1
	limited.maximum_placement_attempts = 1
	var fallback: WorldGraph = generator.generate(1, limited, biome)
	_check(fallback != null and generator.validate_graph(fallback, limited).is_empty(), "bounded attempts use the finite fallback strategy")


func _count_type(graph: WorldGraph, type: int) -> int:
	var count: int = 0
	for entry: Dictionary in graph.nodes:
		var data: WorldModuleData = entry["data"]
		if data.module_type == type:
			count += 1
	return count


func _spawn_points_are_valid(graph: WorldGraph) -> bool:
	for entry: Dictionary in graph.nodes:
		var data: WorldModuleData = entry["data"]
		if data.module_type == WorldModuleData.ModuleType.START_ISLAND and not data.enemy_spawn_points.is_empty():
			return false
		for point: Vector3 in data.enemy_spawn_points:
			if absf(point.x) > data.size.x * 0.5 or absf(point.z) > data.size.z * 0.5:
				return false
	return true


func _connections_are_typed(graph: WorldGraph) -> bool:
	for edge: Dictionary in graph.connections:
		for key: String in ["traversal", "directed", "start_position", "target_position", "length", "height_difference", "minimum_width", "required_capability", "cost"]:
			if not edge.has(key):
				return false
	return true


func _check(condition: bool, message: String) -> void:
	if condition:
		print("[PASS] ", message)
	else:
		failures.append(message)
		push_error("[FAIL] %s" % message)
