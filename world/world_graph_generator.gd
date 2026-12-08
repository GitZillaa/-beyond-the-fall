class_name WorldGraphGenerator
extends RefCounted

var rng := RandomNumberGenerator.new()


func generate(seed_value: int, config: WorldConfig, biome: BiomeData) -> WorldGraph:
	if not config.validate().is_empty() or not biome.is_valid_definition():
		return null
	for attempt: int in range(config.maximum_generation_attempts):
		rng.seed = seed_value + attempt * 104729
		var graph: WorldGraph = _attempt_generation(seed_value, config, biome)
		if graph != null and validate_graph(graph, config).is_empty():
			return graph
	var fallback: WorldGraph = _build_fallback(seed_value, config, biome)
	return fallback if fallback != null and validate_graph(fallback, config).is_empty() else null


func _attempt_generation(seed_value: int, config: WorldConfig, biome: BiomeData) -> WorldGraph:
	var graph := WorldGraph.new()
	graph.generation_seed = seed_value
	var start_data: WorldModuleData = _find_id(biome, config.start_area_id)
	if start_data == null or start_data.module_type != WorldModuleData.ModuleType.START_ISLAND:
		return null
	var occupied: Dictionary = {Vector2i.ZERO: 0}
	var cells: Array[Vector2i] = [Vector2i.ZERO]
	var parents: Array[int] = [-1]
	var max_x: int = maxi(1, floori(config.world_size.x / config.grid_spacing / 2.0))
	var max_z: int = maxi(1, floori(config.world_size.y / config.grid_spacing / 2.0))
	var placement_attempts: int = 0
	while cells.size() < config.target_module_count and placement_attempts < config.maximum_placement_attempts:
		placement_attempts += 1
		var parent_index: int = rng.randi_range(0, cells.size() - 1)
		var parent_cell: Vector2i = cells[parent_index]
		var directions: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]
		var candidate: Vector2i = parent_cell + directions[rng.randi_range(0, directions.size() - 1)]
		if abs(candidate.x) > max_x or abs(candidate.y) > max_z or occupied.has(candidate):
			continue
		occupied[candidate] = cells.size()
		cells.append(candidate)
		parents.append(parent_index)
	graph.placement_failures = placement_attempts - (cells.size() - 1)
	if cells.size() != config.target_module_count:
		return null
	var heights: Array[float] = [0.0]
	for index: int in range(cells.size()):
		var data: WorldModuleData
		var optional: bool = false
		if index == 0:
			data = start_data
		elif index > cells.size() - config.optional_areas - 1:
			data = _find_type(biome, WorldModuleData.ModuleType.SECRET_ISLAND)
			optional = true
		elif index > cells.size() - config.optional_areas - config.reserved_boss_arenas - 1:
			data = _find_type(biome, WorldModuleData.ModuleType.ARENA_ISLAND)
		else:
			data = _choose_regular_module(biome)
		if data == null:
			return null
		var height: float = 0.0
		if index > 0:
			var parent_height: float = heights[parents[index]]
			height = clampf(parent_height + rng.randi_range(-1, 1) * config.height_step, config.minimum_height, config.maximum_height)
		heights.append(height)
		var cell: Vector2i = cells[index]
		var position := Vector3(cell.x * config.grid_spacing, height, cell.y * config.grid_spacing)
		var rotation_index: int = rng.randi_range(0, data.allowed_rotations.size() - 1)
		graph.add_node(data, position, data.allowed_rotations[rotation_index], optional)
		if index > 0:
			var parent_height: float = heights[parents[index]]
			var connection_type: StringName = &"ramp" if not is_equal_approx(parent_height, height) else &"bridge"
			graph.add_connection(parents[index], index, connection_type, optional, false)
	var candidates: Array[Vector2i] = []
	for index: int in range(cells.size()):
		for direction: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			var neighbor_cell: Vector2i = cells[index] + direction
			if occupied.has(neighbor_cell):
				var neighbor_index: int = int(occupied[neighbor_cell])
				if not graph.has_connection(index, neighbor_index):
					candidates.append(Vector2i(index, neighbor_index))
	_shuffle_vector2i(candidates)
	for i: int in range(mini(config.alternative_connections, candidates.size())):
		var pair: Vector2i = candidates[i]
		var height_difference: float = absf(heights[pair.x] - heights[pair.y])
		var traversal: StringName = &"ramp" if height_difference > 0.1 else &"bridge"
		# Alternative network edges remain valid routing choices.
		graph.add_connection(pair.x, pair.y, traversal, false, false)
	return graph


func validate_graph(graph: WorldGraph, config: WorldConfig) -> PackedStringArray:
	var errors := PackedStringArray()
	if graph == null:
		errors.append("generator returned no graph")
		return errors
	if graph.nodes.size() != config.target_module_count:
		errors.append("module count differs from configuration")
	var start_count: int = 0
	var arena_count: int = 0
	for entry: Dictionary in graph.nodes:
		var data: WorldModuleData = entry["data"]
		if data.module_type == WorldModuleData.ModuleType.START_ISLAND:
			start_count += 1
		elif data.module_type == WorldModuleData.ModuleType.ARENA_ISLAND:
			arena_count += 1
	if start_count != 1:
		errors.append("exactly one start module is required")
	if arena_count < config.reserved_boss_arenas:
		errors.append("reserved arena quota was not met")
	var reachable: PackedInt32Array = graph.reachable_from_start(true)
	for entry: Dictionary in graph.nodes:
		if not bool(entry["optional"]) and not reachable.has(int(entry["index"])):
			errors.append("mandatory module %d is unreachable" % int(entry["index"]))
	for edge: Dictionary in graph.connections:
		if int(edge["a"]) < 0 or int(edge["b"]) < 0 or int(edge["a"]) >= graph.nodes.size() or int(edge["b"]) >= graph.nodes.size():
			errors.append("connection has an invalid endpoint")
	for i: int in range(graph.nodes.size()):
		var a: Dictionary = graph.nodes[i]
		var a_data: WorldModuleData = a["data"]
		for j: int in range(i + 1, graph.nodes.size()):
			var b: Dictionary = graph.nodes[j]
			var b_data: WorldModuleData = b["data"]
			var a_position: Vector3 = a["position"]
			var b_position: Vector3 = b["position"]
			var minimum_distance: float = (a_data.size.x + b_data.size.x) * 0.5 + config.module_clearance
			if Vector2(a_position.x, a_position.z).distance_to(Vector2(b_position.x, b_position.z)) < minimum_distance:
				errors.append("modules %d and %d overlap" % [i, j])
	return errors


func _build_fallback(seed_value: int, config: WorldConfig, biome: BiomeData) -> WorldGraph:
	var fallback_config := config.duplicate() as WorldConfig
	fallback_config.maximum_generation_attempts = 1
	fallback_config.maximum_placement_attempts = maxi(config.maximum_placement_attempts, config.target_module_count * 40)
	rng.seed = seed_value ^ 0x5F3759DF
	return _attempt_generation(seed_value, fallback_config, biome)


func _find_type(biome: BiomeData, type: WorldModuleData.ModuleType) -> WorldModuleData:
	for definition: WorldModuleData in biome.module_definitions:
		if definition.module_type == type:
			return definition
	return null


func _find_id(biome: BiomeData, id: StringName) -> WorldModuleData:
	for definition: WorldModuleData in biome.module_definitions:
		if definition.id == id:
			return definition
	return null


func _choose_regular_module(biome: BiomeData) -> WorldModuleData:
	var candidates: Array[WorldModuleData] = []
	var total_weight: float = 0.0
	for definition: WorldModuleData in biome.module_definitions:
		if definition.module_type not in [WorldModuleData.ModuleType.COMBAT_ISLAND, WorldModuleData.ModuleType.RUINS, WorldModuleData.ModuleType.PARKOUR_ISLAND, WorldModuleData.ModuleType.VERTICAL_CONNECTOR]:
			continue
		candidates.append(definition)
		total_weight += maxf(definition.generation_weight, 0.0)
	if candidates.is_empty() or total_weight <= 0.0:
		return null
	var roll: float = rng.randf_range(0.0, total_weight)
	for definition: WorldModuleData in candidates:
		roll -= maxf(definition.generation_weight, 0.0)
		if roll <= 0.0:
			return definition
	return candidates.back()


func _shuffle_vector2i(values: Array[Vector2i]) -> void:
	for i: int in range(values.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var temporary: Vector2i = values[i]
		values[i] = values[j]
		values[j] = temporary
