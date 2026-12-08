class_name WorldGraph
extends RefCounted

var nodes: Array[Dictionary] = []
var connections: Array[Dictionary] = []
var start_index: int = -1
var generation_seed: int = 0
var placement_failures: int = 0


func add_node(data: WorldModuleData, position: Vector3, rotation_degrees: int, optional: bool = false) -> int:
	var index: int = nodes.size()
	nodes.append({
		"index": index,
		"data": data,
		"position": position,
		"rotation": rotation_degrees,
		"optional": optional,
	})
	if data.module_type == WorldModuleData.ModuleType.START_ISLAND:
		start_index = index
	return index


func add_connection(a: int, b: int, traversal: StringName = &"walk", optional: bool = false, manual_test: bool = false, directed: bool = false) -> bool:
	if a == b or a < 0 or b < 0 or a >= nodes.size() or b >= nodes.size() or has_connection(a, b):
		return false
	var start: Vector3 = nodes[a]["position"]
	var finish: Vector3 = nodes[b]["position"]
	var delta: Vector3 = finish - start
	var flat_direction := Vector3(delta.x, 0.0, delta.z).normalized()
	var start_data: WorldModuleData = nodes[a]["data"]
	var finish_data: WorldModuleData = nodes[b]["data"]
	var start_extent: float = _extent_along(start_data.size, flat_direction, int(nodes[a]["rotation"]))
	var finish_extent: float = _extent_along(finish_data.size, flat_direction, int(nodes[b]["rotation"]))
	var connection_start: Vector3 = start + flat_direction * maxf(start_extent - 0.35, 0.0)
	var connection_finish: Vector3 = finish - flat_direction * maxf(finish_extent - 0.35, 0.0)
	connection_start.y -= 0.04
	connection_finish.y -= 0.04
	var connection_delta: Vector3 = connection_finish - connection_start
	connections.append({
		"a": a, "b": b, "traversal": traversal, "optional": optional,
		"manual_test": manual_test, "directed": directed,
		"start_position": connection_start, "target_position": connection_finish,
		"length": Vector2(connection_delta.x, connection_delta.z).length(), "height_difference": connection_delta.y,
		"minimum_width": 2.4 if optional else 3.5,
		"required_capability": _capability_for(traversal),
		"cost": delta.length() * (1.35 if optional else 1.0),
	})
	return true


func _extent_along(size: Vector3, direction: Vector3, rotation_degrees: int) -> float:
	var local_direction: Vector3 = direction.rotated(Vector3.UP, deg_to_rad(-rotation_degrees))
	return absf(local_direction.x) * size.x * 0.5 + absf(local_direction.z) * size.z * 0.5


func has_connection(a: int, b: int) -> bool:
	for edge: Dictionary in connections:
		if (int(edge["a"]) == a and int(edge["b"]) == b) or (int(edge["a"]) == b and int(edge["b"]) == a):
			return true
	return false


func neighbors(index: int, include_optional: bool = true) -> PackedInt32Array:
	var result := PackedInt32Array()
	for edge: Dictionary in connections:
		if not include_optional and bool(edge["optional"]):
			continue
		if int(edge["a"]) == index:
			result.append(int(edge["b"]))
		elif int(edge["b"]) == index and not bool(edge.get("directed", false)):
			result.append(int(edge["a"]))
	return result


func edges_from(index: int, include_optional: bool = true) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for edge: Dictionary in connections:
		if not include_optional and bool(edge["optional"]):
			continue
		if int(edge["a"]) == index or (int(edge["b"]) == index and not bool(edge.get("directed", false))):
			result.append(edge)
	return result


func _capability_for(traversal: StringName) -> StringName:
	match traversal:
		&"bridge": return &"bridge"
		&"ramp": return &"ramp"
		&"step": return &"step"
		&"jump": return &"jump"
		&"drop": return &"drop"
		&"vault": return &"vault"
		&"wallrun": return &"wallrun"
		&"dash": return &"dash"
		&"flight": return &"flight"
		_: return &"walk"


func reachable_from_start(include_optional: bool = true) -> PackedInt32Array:
	var visited := PackedInt32Array()
	if start_index < 0:
		return visited
	var queue: Array[int] = [start_index]
	var seen: Dictionary = {start_index: true}
	while not queue.is_empty():
		var current: int = queue.pop_front()
		visited.append(current)
		for next: int in neighbors(current, include_optional):
			if not seen.has(next):
				seen[next] = true
				queue.append(next)
	return visited


func signature() -> String:
	var parts := PackedStringArray()
	for entry: Dictionary in nodes:
		var data: WorldModuleData = entry["data"]
		var position: Vector3 = entry["position"]
		parts.append("%s@%.1f,%.1f,%.1f:%d" % [data.id, position.x, position.y, position.z, int(entry["rotation"])])
	for edge: Dictionary in connections:
		parts.append("%d-%d:%s" % [int(edge["a"]), int(edge["b"]), String(edge["traversal"])])
	return "|".join(parts)
