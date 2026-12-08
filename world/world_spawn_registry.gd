class_name WorldSpawnRegistry
extends RefCounted

var points: Array[Dictionary] = []


func clear() -> void:
	points.clear()


func register_module(module_index: int, data: WorldModuleData, transform: Transform3D, generated_count: int) -> void:
	if data.module_type in [WorldModuleData.ModuleType.START_ISLAND, WorldModuleData.ModuleType.SECRET_ISLAND]:
		return
	var local_points: PackedVector3Array = data.enemy_spawn_points
	if local_points.is_empty():
		var extent_x: float = maxf(data.size.x * 0.32, 2.0)
		var extent_z: float = maxf(data.size.z * 0.32, 2.0)
		local_points = PackedVector3Array([
			Vector3(-extent_x, 0.15, -extent_z), Vector3(extent_x, 0.15, -extent_z),
			Vector3(-extent_x, 0.15, extent_z), Vector3(extent_x, 0.15, extent_z), Vector3(0.0, 0.15, 0.0),
		])
	for i: int in range(mini(generated_count, local_points.size())):
		points.append({"position": transform * local_points[i], "module": module_index, "reserved": false})


func find_spawn(player_position: Vector3, minimum_distance: float, maximum_distance: float, enemy_radius: float, rng: RandomNumberGenerator) -> Dictionary:
	var candidates: Array[Dictionary] = []
	for point: Dictionary in points:
		var position: Vector3 = point["position"]
		var distance: float = position.distance_to(player_position)
		if distance >= minimum_distance + enemy_radius and distance <= maximum_distance:
			candidates.append(point)
	if candidates.is_empty():
		return {}
	return candidates[rng.randi_range(0, candidates.size() - 1)]
