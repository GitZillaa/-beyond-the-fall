class_name WorldModuleBuilder
extends RefCounted

var material_cache: Dictionary = {}


func build_module(parent: Node3D, entry: Dictionary, spawn_registry: WorldSpawnRegistry, spawn_count: int, world_seed: int = 0) -> Node3D:
	var data: WorldModuleData = entry["data"]
	var root := Node3D.new()
	root.name = "Module_%02d_%s" % [int(entry["index"]), String(data.id)]
	root.position = entry["position"]
	root.rotation_degrees.y = float(entry["rotation"])
	root.set_meta("module_index", int(entry["index"]))
	root.set_meta("module_id", data.id)
	parent.add_child(root)
	_add_box(root, "Ground", Vector3(0.0, -1.0, 0.0), data.size, _module_color(data.module_type))
	match data.module_type:
		WorldModuleData.ModuleType.COMBAT_ISLAND:
			_build_combat(root, data)
		WorldModuleData.ModuleType.RUINS:
			_build_ruins(root, data)
		WorldModuleData.ModuleType.PARKOUR_ISLAND:
			_build_parkour(root, data)
		WorldModuleData.ModuleType.VERTICAL_CONNECTOR:
			_build_vertical(root, data)
		WorldModuleData.ModuleType.ARENA_ISLAND:
			_build_arena(root, data)
		WorldModuleData.ModuleType.SECRET_ISLAND:
			_build_secret(root, data)
		_:
			pass
	_build_traversal_walls(root, data, world_seed ^ (int(entry["index"]) * 7919))
	spawn_registry.register_module(int(entry["index"]), data, root.global_transform, spawn_count)
	return root


func build_connection(parent: Node3D, index: int, from_position: Vector3, to_position: Vector3, traversal: StringName) -> StaticBody3D:
	var delta: Vector3 = to_position - from_position
	var length: float = delta.length()
	var direction: Vector3 = delta / maxf(length, 0.001)
	var basis_z: Vector3 = direction
	var basis_x: Vector3 = Vector3.UP.cross(basis_z).normalized()
	if basis_x.length_squared() < 0.1:
		basis_x = Vector3.RIGHT
	var basis_y: Vector3 = basis_z.cross(basis_x).normalized()
	var basis := Basis(basis_x, basis_y, basis_z)
	var width: float = 3.5 if traversal in [&"walk", &"bridge", &"ramp"] else 2.4
	var body: StaticBody3D = _make_box_body("Connection_%02d" % index, Vector3(width, 0.6, length), _connection_color(traversal))
	body.transform = Transform3D(basis, from_position.lerp(to_position, 0.5) - basis_y * 0.3)
	body.set_meta("traversal", traversal)
	parent.add_child(body)
	_build_connection_wall(parent, index, from_position, to_position, width, traversal)
	return body


func _build_traversal_walls(root: Node3D, data: WorldModuleData, seed_value: int) -> void:
	if data.module_type in [WorldModuleData.ModuleType.START_ISLAND, WorldModuleData.ModuleType.BRIDGE, WorldModuleData.ModuleType.SECRET_ISLAND]:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var count: int = 3 if data.module_type == WorldModuleData.ModuleType.ARENA_ISLAND else rng.randi_range(1, 3)
	var color: Color = _module_color(data.module_type).lightened(0.08)
	for index: int in range(count):
		var base_angle: float = TAU * (float(index) + 0.5) / float(count)
		var angle: float = base_angle + rng.randf_range(-0.3, 0.3)
		var edge_scale: float = rng.randf_range(0.34, 0.44)
		var position := Vector3(cos(angle) * data.size.x * edge_scale, 0.0, sin(angle) * data.size.z * edge_scale)
		if not _is_clear_traversal_wall_position(position, data):
			continue
		var height: float = rng.randf_range(4.5, 8.0)
		var length: float = rng.randf_range(5.0, 10.5)
		var floating_offset: float = rng.randf_range(0.0, 1.4) if index % 2 == 1 else 0.0
		position.y = height * 0.5 + floating_offset
		var wall := _add_box(root, "TraversalWall%d" % index, position, Vector3(0.55, height, length), color)
		wall.rotation.y = angle + PI * 0.5 + rng.randf_range(-0.22, 0.22)
		wall.set_meta("traversal_surface", &"wallrun")


func _is_clear_traversal_wall_position(position: Vector3, data: WorldModuleData) -> bool:
	for points: PackedVector3Array in [data.connection_points, data.loot_positions, data.enemy_spawn_points, data.walkable_points]:
		for point: Vector3 in points:
			if Vector2(position.x - point.x, position.z - point.z).length() < 3.5:
				return false
	return true


func _build_connection_wall(parent: Node3D, index: int, from_position: Vector3, to_position: Vector3, width: float, traversal: StringName) -> void:
	var horizontal := Vector3(to_position.x - from_position.x, 0.0, to_position.z - from_position.z)
	var horizontal_length: float = horizontal.length()
	if horizontal_length < 8.0 or (index % 2 != 0 and traversal not in [&"wallrun", &"dash"]):
		return
	var direction: Vector3 = horizontal / horizontal_length
	var side := Vector3(-direction.z, 0.0, direction.x)
	var wall_height: float = 5.0 + float(index % 3)
	var wall_length: float = clampf(horizontal_length * 0.38, 5.0, 11.0)
	var center: Vector3 = from_position.lerp(to_position, 0.5)
	center += side * (width * 0.5 + 1.45) * (-1.0 if index % 4 == 0 else 1.0)
	center.y += wall_height * 0.5 + (0.8 if index % 3 == 0 else 0.0)
	var wall := _make_box_body("ConnectionWall_%02d" % index, Vector3(0.5, wall_height, wall_length), _connection_color(traversal).darkened(0.08))
	var basis_x: Vector3 = Vector3.UP.cross(direction).normalized()
	wall.transform = Transform3D(Basis(basis_x, Vector3.UP, direction), center)
	wall.set_meta("traversal_surface", &"wallrun")
	parent.add_child(wall)


func _build_combat(root: Node3D, data: WorldModuleData) -> void:
	var color: Color = _module_color(data.module_type).darkened(0.18)
	_add_box(root, "CoverA", Vector3(-5.0, 1.0, -7.0), Vector3(2.0, 2.0, 5.0), color)
	_add_box(root, "CoverB", Vector3(5.0, 0.7, 3.0), Vector3(3.0, 1.4, 2.0), color)


func _build_ruins(root: Node3D, data: WorldModuleData) -> void:
	var color: Color = _module_color(data.module_type).darkened(0.2)
	_add_box(root, "WallrunWallA", Vector3(-5.0, 2.5, -6.0), Vector3(0.7, 5.0, 9.0), color)
	_add_box(root, "WallrunWallB", Vector3(5.0, 2.0, 6.0), Vector3(0.7, 4.0, 9.0), color)
	_add_box(root, "UpperPlatform", Vector3(5.0, 2.0, -5.0), Vector3(7.0, 0.7, 6.0), color.lightened(0.1))


func _build_parkour(root: Node3D, data: WorldModuleData) -> void:
	var color: Color = _module_color(data.module_type).lightened(0.1)
	for i: int in range(4):
		_add_box(root, "ParkourStep%d" % i, Vector3(-6.0 + i * 4.0, 0.5 + i * 0.65, 7.0), Vector3(3.0, 0.6, 4.0), color)


func _build_vertical(root: Node3D, data: WorldModuleData) -> void:
	var color: Color = _module_color(data.module_type).darkened(0.1)
	for i: int in range(5):
		_add_box(root, "VerticalStep%d" % i, Vector3(7.0, i * 0.45, -6.0 + i * 3.0), Vector3(6.0, 0.45, 3.6), color)


func _build_arena(root: Node3D, data: WorldModuleData) -> void:
	var color: Color = _module_color(data.module_type).darkened(0.15)
	for position: Vector3 in [Vector3(-8.0, 1.2, -8.0), Vector3(8.0, 1.2, -8.0), Vector3(-8.0, 1.2, 8.0), Vector3(8.0, 1.2, 8.0)]:
		_add_box(root, "ArenaPillar", position, Vector3(1.5, 2.4, 1.5), color)


func _build_secret(root: Node3D, data: WorldModuleData) -> void:
	_add_box(root, "RewardPlaceholder", Vector3(0.0, 0.75, 0.0), Vector3(1.5, 1.5, 1.5), Color("#FFD166"))


func _add_box(parent: Node3D, node_name: String, position: Vector3, size: Vector3, color: Color) -> StaticBody3D:
	var body: StaticBody3D = _make_box_body(node_name, size, color)
	body.position = position
	parent.add_child(body)
	return body


func _make_box_body(node_name: String, size: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1
	body.collision_mask = 0
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	shape_node.shape = shape
	body.add_child(shape_node)
	var mesh_node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _get_material(color)
	mesh_node.mesh = mesh
	body.add_child(mesh_node)
	return body


func _get_material(color: Color) -> StandardMaterial3D:
	var key: String = color.to_html()
	if material_cache.has(key):
		return material_cache[key]
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.82
	material_cache[key] = material
	return material


func _module_color(type: int) -> Color:
	match type:
		WorldModuleData.ModuleType.START_ISLAND: return Color("#4CC9A7")
		WorldModuleData.ModuleType.COMBAT_ISLAND: return Color("#D96C75")
		WorldModuleData.ModuleType.RUINS: return Color("#8D99AE")
		WorldModuleData.ModuleType.PARKOUR_ISLAND: return Color("#F4A261")
		WorldModuleData.ModuleType.VERTICAL_CONNECTOR: return Color("#B8A1E3")
		WorldModuleData.ModuleType.ARENA_ISLAND: return Color("#9B5DE5")
		WorldModuleData.ModuleType.SECRET_ISLAND: return Color("#F6D365")
		_: return Color("#5C677D")


func _connection_color(traversal: StringName) -> Color:
	return Color("#E9ECEF") if traversal in [&"walk", &"bridge"] else Color("#FFB703")
