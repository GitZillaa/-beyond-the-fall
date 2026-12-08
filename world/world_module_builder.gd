class_name WorldModuleBuilder
extends RefCounted

var material_cache: Dictionary = {}


func build_module(parent: Node3D, entry: Dictionary, spawn_registry: WorldSpawnRegistry, spawn_count: int) -> Node3D:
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
	return body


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
