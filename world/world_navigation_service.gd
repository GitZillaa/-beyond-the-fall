class_name WorldNavigationService
extends Node

var graph: WorldGraph
var route_cache: Dictionary = {}


func configure(value: WorldGraph) -> void:
	graph = value
	route_cache.clear()


func get_module_at(position: Vector3) -> int:
	if graph == null or graph.nodes.is_empty():
		return -1
	var best_index: int = -1
	var best_distance: float = INF
	for entry: Dictionary in graph.nodes:
		var center: Vector3 = entry["position"]
		var distance: float = Vector2(position.x, position.z).distance_squared_to(Vector2(center.x, center.z))
		if distance < best_distance:
			best_distance = distance
			best_index = int(entry["index"])
	return best_index


func has_route(from_position: Vector3, to_position: Vector3, traversal_data: EnemyData = null) -> bool:
	return not get_route_modules(from_position, to_position, traversal_data).is_empty()


func get_route_modules(from_position: Vector3, to_position: Vector3, traversal_data: EnemyData = null, avoided_edge: String = "") -> PackedInt32Array:
	return find_route(get_module_at(from_position), get_module_at(to_position), traversal_data, avoided_edge)


func find_route(from_module: int, target_module: int, traversal_data: EnemyData = null, avoided_edge: String = "") -> PackedInt32Array:
	var empty := PackedInt32Array()
	if graph == null or from_module < 0 or target_module < 0:
		return empty
	if from_module == target_module:
		return PackedInt32Array([from_module])
	var profile_id: String = String(traversal_data.id) if traversal_data != null else "player"
	var cache_key: String = "%d:%d:%s" % [from_module, target_module, profile_id]
	if avoided_edge.is_empty() and route_cache.has(cache_key):
		return (route_cache[cache_key] as PackedInt32Array).duplicate()
	var distances: Dictionary = {from_module: 0.0}
	var previous: Dictionary = {}
	var open: Array[int] = [from_module]
	while not open.is_empty():
		var current: int = _take_lowest(open, distances)
		if current == target_module:
			break
		for edge: Dictionary in graph.edges_from(current, true):
			if traversal_data != null and not _edge_allowed(edge, traversal_data):
				continue
			var neighbor: int = int(edge["b"]) if int(edge["a"]) == current else int(edge["a"])
			if edge_key(current, neighbor) == avoided_edge:
				continue
			var new_cost: float = float(distances[current]) + _edge_cost(edge, traversal_data)
			if new_cost < float(distances.get(neighbor, INF)):
				distances[neighbor] = new_cost
				previous[neighbor] = current
				if neighbor not in open:
					open.append(neighbor)
	if not previous.has(target_module):
		return empty
	var reversed: Array[int] = [target_module]
	var cursor: int = target_module
	while cursor != from_module:
		cursor = int(previous[cursor])
		reversed.append(cursor)
	reversed.reverse()
	var route := PackedInt32Array(reversed)
	if avoided_edge.is_empty():
		route_cache[cache_key] = route.duplicate()
	return route


func get_next_waypoint(from_position: Vector3, to_position: Vector3, traversal_data: EnemyData = null, avoided_edge: String = "") -> Vector3:
	var route: PackedInt32Array = get_route_modules(from_position, to_position, traversal_data, avoided_edge)
	if route.size() <= 1:
		return to_position if route.size() == 1 else from_position
	var edge: Dictionary = get_edge(route[0], route[1])
	if edge.is_empty():
		return graph.nodes[route[1]]["position"]
	return edge["target_position"] if int(edge["a"]) == route[0] else edge["start_position"]


func get_next_traversal(from_position: Vector3, to_position: Vector3, traversal_data: EnemyData = null, avoided_edge: String = "") -> StringName:
	var route: PackedInt32Array = get_route_modules(from_position, to_position, traversal_data, avoided_edge)
	if route.size() <= 1:
		return &"local" if route.size() == 1 else &"unreachable"
	var edge: Dictionary = get_edge(route[0], route[1])
	return edge.get("traversal", &"unreachable")


func get_edge(a: int, b: int) -> Dictionary:
	if graph == null:
		return {}
	for edge: Dictionary in graph.edges_from(a, true):
		var neighbor: int = int(edge["b"]) if int(edge["a"]) == a else int(edge["a"])
		if neighbor == b:
			return edge
	return {}


func edge_key(a: int, b: int) -> String:
	return "%d:%d" % [mini(a, b), maxi(a, b)]


func _take_lowest(open: Array[int], distances: Dictionary) -> int:
	var best_slot: int = 0
	for i: int in range(1, open.size()):
		if float(distances.get(open[i], INF)) < float(distances.get(open[best_slot], INF)):
			best_slot = i
	return open.pop_at(best_slot)


func _edge_cost(edge: Dictionary, data: EnemyData) -> float:
	var cost: float = float(edge.get("cost", edge.get("length", 1.0)))
	var capability: StringName = edge.get("required_capability", &"walk")
	if capability in [&"jump", &"drop", &"vault"]:
		cost *= 2.2
	if data != null:
		var width_margin: float = float(edge.get("minimum_width", data.minimum_path_width)) - data.minimum_path_width
		if width_margin < 0.75:
			cost *= 1.35
	return cost


func _edge_allowed(edge: Dictionary, data: EnemyData) -> bool:
	if data.can_fly:
		return true
	if float(edge.get("minimum_width", 0.0)) < data.minimum_path_width:
		return false
	var capability: StringName = edge.get("required_capability", &"walk")
	match capability:
		&"bridge": return data.can_use_bridges
		&"ramp": return data.can_use_ramps and absf(float(edge.get("height_difference", 0.0))) <= data.maximum_jump_height * 4.0
		&"step": return absf(float(edge.get("height_difference", 0.0))) <= data.maximum_step_height
		&"jump": return data.can_cross_gaps and float(edge.get("length", INF)) <= data.maximum_jump_distance
		&"drop": return float(edge.get("height_difference", -INF)) <= 0.0 and absf(float(edge.get("height_difference", -INF))) <= data.maximum_safe_fall_height
		&"flight": return data.can_fly
		&"vault": return data.can_jump_obstacles
		&"wallrun", &"dash": return false
		_: return true
