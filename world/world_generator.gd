class_name WorldGenerator
extends Node3D

signal generation_finished(success: bool)

@export var world_config: WorldConfig = preload("res://resources/world/fractured_lands_config.tres")
@export var biome: BiomeData = preload("res://resources/world/fractured_lands.tres")
@export var traversal_profile: TraversalProfile = preload("res://resources/world/default_traversal_profile.tres")
@export var boss_scene: PackedScene = preload("res://bosses/boss_controller.tscn")
@export var boss_definitions: Array[BossData] = [
	preload("res://resources/bosses/guardian.tres"),
	preload("res://resources/bosses/overseer.tres"),
]
@export var treasure_chest_scene: PackedScene = preload("res://loot/treasure_chest.tscn")
@export var normal_loot_table: LootTable = preload("res://resources/loot/normal_loot_table.tres")
@export var rare_loot_table: LootTable = preload("res://resources/loot/rare_loot_table.tres")
@export var legendary_loot_table: LootTable = preload("res://resources/loot/boss_loot_table.tres")
@export var merchant_scene: PackedScene = preload("res://merchants/merchant.tscn")
@export var merchant_stock: LootTable = preload("res://resources/merchants/merchant_stock.tres")

var graph: WorldGraph
var spawn_registry := WorldSpawnRegistry.new()
var graph_generator := WorldGraphGenerator.new()
var module_builder := WorldModuleBuilder.new()
var generated_root: Node3D
var generation_duration_ms: float = 0.0
var validation_status: String = "not generated"
var last_safe_position: Vector3 = Vector3.ZERO
var safe_position_timer: float = 0.0
var recovery_lock: float = 0.0
var unreachable_enemy_count: int = 0
var current_seed: int = 0
var debug_layers: Dictionary = {}
var selected_boss_arenas: Array[Dictionary] = []
var pending_start_candidates: PackedVector3Array = PackedVector3Array()
var start_validation_pending: bool = false
var loot_rng := RandomNumberGenerator.new()
var occupied_world_slots: Dictionary = {}
var regular_chest_points: Array[Dictionary] = []
var used_regular_chest_slots: Dictionary = {}
var active_regular_chest_slots: Dictionary = {}
var last_chest_refill_level: int = 0
var chest_spawn_sequence: int = 0
var active_merchant: Merchant
var merchant_slot_key: String = ""
var last_merchant_relocation_bucket: int = 0
var requested_merchant_relocation_bucket: int = 0

@onready var player: CharacterBody3D = $"../../Entities/Player"
@onready var player_health: HealthComponent = $"../../Entities/Player/HealthComponent"
@onready var navigation: WorldNavigationService = $"../WorldNavigation"


func _ready() -> void:
	set_physics_process(false)
	EventBus.difficulty_changed.connect(_on_difficulty_changed)


func generate_world(seed_value: int) -> bool:
	clear_world()
	var started_usec: int = Time.get_ticks_usec()
	current_seed = seed_value
	graph = null
	selected_boss_arenas.clear()
	for attempt: int in range(world_config.maximum_boss_layout_attempts):
		var candidate_seed: int = seed_value + attempt * 104729
		var candidate: WorldGraph = graph_generator.generate(candidate_seed, world_config, biome)
		if candidate == null or not graph_generator.validate_graph(candidate, world_config).is_empty():
			continue
		var arenas: Array[Dictionary] = _find_valid_boss_arenas(candidate)
		if arenas.size() < mini(boss_definitions.size(), world_config.reserved_boss_arenas):
			continue
		graph = candidate
		selected_boss_arenas = arenas
		current_seed = candidate_seed
		break
	if graph == null:
		validation_status = "failed: no safe boss layout"
		generation_finished.emit(false)
		return false
	var errors: PackedStringArray = graph_generator.validate_graph(graph, world_config)
	if not errors.is_empty():
		validation_status = "failed: %s" % "; ".join(errors)
		generation_finished.emit(false)
		return false
	generated_root = Node3D.new()
	generated_root.name = "GeneratedWorld"
	add_child(generated_root)
	var modules := Node3D.new()
	modules.name = "Modules"
	generated_root.add_child(modules)
	var connections := Node3D.new()
	connections.name = "Connections"
	generated_root.add_child(connections)
	for entry: Dictionary in graph.nodes:
		module_builder.build_module(modules, entry, spawn_registry, world_config.spawn_points_per_module, current_seed)
	for index: int in range(graph.connections.size()):
		var edge: Dictionary = graph.connections[index]
		module_builder.build_connection(connections, index, edge["start_position"], edge["target_position"], edge["traversal"])
	_spawn_arena_bosses()
	_prepare_dynamic_chests()
	_spawn_merchants()
	navigation.configure(graph)
	pending_start_candidates = _get_start_candidates()
	var start_position: Vector3 = pending_start_candidates[0] + Vector3.UP * 1.1
	player.global_position = start_position
	player.velocity = Vector3.ZERO
	last_safe_position = start_position
	start_validation_pending = true
	_refill_regular_chests()
	generation_duration_ms = (Time.get_ticks_usec() - started_usec) / 1000.0
	validation_status = "valid"
	set_physics_process(true)
	generation_finished.emit(true)
	return true


func clear_world() -> void:
	set_physics_process(false)
	spawn_registry.clear()
	graph = null
	navigation.configure(null)
	if is_instance_valid(generated_root):
		generated_root.free()
	generated_root = null
	validation_status = "not generated"
	unreachable_enemy_count = 0
	debug_layers.clear()
	selected_boss_arenas.clear()
	pending_start_candidates.clear()
	start_validation_pending = false
	occupied_world_slots.clear()
	regular_chest_points.clear()
	used_regular_chest_slots.clear()
	active_regular_chest_slots.clear()
	last_chest_refill_level = 0
	chest_spawn_sequence = 0
	active_merchant = null
	merchant_slot_key = ""
	last_merchant_relocation_bucket = 0
	requested_merchant_relocation_bucket = 0
	for node: Node in get_tree().get_nodes_in_group("bosses"):
		if is_instance_valid(node):
			node.free()


func _spawn_arena_bosses() -> void:
	var entities := get_tree().current_scene.get_node_or_null("Entities") as Node3D
	var game_manager := get_tree().current_scene.get_node_or_null("Systems/GameManager") as GameManager
	if entities == null or boss_scene == null:
		return
	for index: int in range(mini(boss_definitions.size(), selected_boss_arenas.size())):
		var definition: BossData = boss_definitions[index]
		if game_manager != null and game_manager.has_boss_been_defeated(definition.id):
			continue
		var entry: Dictionary = selected_boss_arenas[index]
		var module_data: WorldModuleData = entry["data"]
		var boss := boss_scene.instantiate() as BossController
		if boss == null:
			continue
		boss.configure(definition, entry["position"], minf(module_data.size.x, module_data.size.z) * 0.42, player)
		entities.add_child(boss)


func _find_valid_boss_arenas(candidate: WorldGraph) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if candidate.start_index < 0:
		return result
	var start_entry: Dictionary = candidate.nodes[candidate.start_index]
	var start_data: WorldModuleData = start_entry["data"]
	if start_data.module_type != WorldModuleData.ModuleType.START_ISLAND:
		return result
	var start_position: Vector3 = start_entry["position"]
	for entry: Dictionary in candidate.nodes:
		if int(entry["index"]) == candidate.start_index:
			continue
		var module_data: WorldModuleData = entry["data"]
		if module_data.module_type != WorldModuleData.ModuleType.ARENA_ISLAND:
			continue
		var arena_position: Vector3 = entry["position"]
		var horizontal_distance := Vector2(arena_position.x - start_position.x, arena_position.z - start_position.z).length()
		if horizontal_distance >= world_config.minimum_boss_start_distance:
			result.append(entry)
	return result


func _get_start_candidates() -> PackedVector3Array:
	var entry: Dictionary = graph.nodes[graph.start_index]
	var data: WorldModuleData = entry["data"]
	var basis := Basis(Vector3.UP, deg_to_rad(float(entry["rotation"])))
	var transform := Transform3D(basis, entry["position"])
	var local_points: PackedVector3Array = data.walkable_points.duplicate()
	for fallback: Vector3 in [Vector3.ZERO, Vector3(4.0, 0.0, 0.0), Vector3(-4.0, 0.0, 0.0), Vector3(0.0, 0.0, 4.0), Vector3(0.0, 0.0, -4.0)]:
		if fallback not in local_points:
			local_points.append(fallback)
	var result := PackedVector3Array()
	for local: Vector3 in local_points:
		var world_position: Vector3 = transform * local
		if absf(local.x) <= data.size.x * 0.5 - 1.0 and absf(local.z) <= data.size.z * 0.5 - 1.0 and _is_far_from_boss_arenas(world_position):
			result.append(world_position)
	return result


func _is_far_from_boss_arenas(position: Vector3) -> bool:
	for arena: Dictionary in selected_boss_arenas:
		var arena_position: Vector3 = arena["position"]
		if Vector2(arena_position.x - position.x, arena_position.z - position.z).length() < world_config.minimum_boss_start_distance:
			return false
	return true


func _validate_start_position() -> void:
	start_validation_pending = false
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	for candidate: Vector3 in pending_start_candidates:
		var ray := PhysicsRayQueryParameters3D.create(candidate + Vector3.UP * 2.5, candidate + Vector3.DOWN * 2.5, 1)
		ray.exclude = [player.get_rid()]
		var ground: Dictionary = space.intersect_ray(ray)
		if ground.is_empty() or float((ground["normal"] as Vector3).y) < 0.75:
			continue
		var shape := CapsuleShape3D.new()
		shape.radius = 0.42
		shape.height = 1.6
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape
		query.collision_mask = 1
		query.exclude = [player.get_rid()]
		query.transform = Transform3D(Basis.IDENTITY, (ground["position"] as Vector3) + Vector3.UP * 0.85)
		if not space.intersect_shape(query, 1).is_empty():
			continue
		player.global_position = (ground["position"] as Vector3) + Vector3.UP * 1.05
		player.velocity = Vector3.ZERO
		last_safe_position = player.global_position
		return
	push_warning("No collision-validated start point found; using authored start-island center")


func _prepare_dynamic_chests() -> void:
	if treasure_chest_scene == null:
		return
	loot_rng.seed = current_seed ^ 0x5EEDC0DE
	occupied_world_slots.clear()
	regular_chest_points.clear()
	used_regular_chest_slots.clear()
	active_regular_chest_slots.clear()
	last_chest_refill_level = 0
	chest_spawn_sequence = 0
	var reachable: PackedInt32Array = graph.reachable_from_start(true)
	for entry: Dictionary in graph.nodes:
		if int(entry["index"]) not in reachable:
			continue
		var data: WorldModuleData = entry["data"]
		if data.module_type in [WorldModuleData.ModuleType.START_ISLAND, WorldModuleData.ModuleType.ARENA_ISLAND, WorldModuleData.ModuleType.BRIDGE]:
			continue
		var basis := Basis(Vector3.UP, deg_to_rad(float(entry["rotation"])))
		var transform := Transform3D(basis, entry["position"])
		for point_index: int in range(data.loot_positions.size()):
			regular_chest_points.append({"position": transform * data.loot_positions[point_index], "key": "%d:%d" % [int(entry["index"]), point_index]})


func _refill_regular_chests() -> void:
	while active_regular_chest_slots.size() < world_config.active_regular_chest_limit:
		var candidates: Array[Dictionary] = _available_regular_chest_points()
		if candidates.is_empty() and not used_regular_chest_slots.is_empty():
			used_regular_chest_slots.clear()
			candidates = _available_regular_chest_points()
		if candidates.is_empty():
			return
		var point: Dictionary = candidates[loot_rng.randi_range(0, candidates.size() - 1)]
		_spawn_regular_chest(point)


func _available_regular_chest_points() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for point: Dictionary in regular_chest_points:
		var key: String = point["key"]
		var position: Vector3 = point["position"]
		if occupied_world_slots.has(key) or active_regular_chest_slots.has(key) or used_regular_chest_slots.has(key):
			continue
		if Vector2(position.x - player.global_position.x, position.z - player.global_position.z).length() < world_config.minimum_dynamic_chest_player_distance:
			continue
		result.append(point)
	return result


func _spawn_regular_chest(point: Dictionary) -> void:
	var roll: float = loot_rng.randf()
	var type: TreasureChest.ChestType = TreasureChest.ChestType.NORMAL
	var table: LootTable = normal_loot_table
	if roll >= world_config.normal_chest_probability + world_config.rare_chest_probability:
		type = TreasureChest.ChestType.LEGENDARY
		table = legendary_loot_table
	elif roll >= world_config.normal_chest_probability:
		type = TreasureChest.ChestType.RARE
		table = rare_loot_table
	var chest := treasure_chest_scene.instantiate() as TreasureChest
	if chest == null:
		return
	var key: String = point["key"]
	chest_spawn_sequence += 1
	var id := StringName("dynamic_chest_%d_%d" % [current_seed, chest_spawn_sequence])
	chest.configure(type, id, table, loot_rng.randi(), player)
	chest.spawn_slot_key = key
	generated_root.add_child(chest)
	chest.global_position = (point["position"] as Vector3) + Vector3.UP * 0.05
	used_regular_chest_slots[key] = true
	active_regular_chest_slots[key] = true
	occupied_world_slots[key] = true


func notify_regular_chest_removed(slot_key: String) -> void:
	if slot_key.is_empty():
		return
	active_regular_chest_slots.erase(slot_key)
	occupied_world_slots.erase(slot_key)


func _on_difficulty_changed(level: int, _values: Dictionary) -> void:
	if graph == null:
		return
	if level > last_chest_refill_level:
		last_chest_refill_level = level
		_refill_regular_chests()
	var relocation_bucket: int = level / world_config.merchant_relocation_interval
	if relocation_bucket > last_merchant_relocation_bucket:
		requested_merchant_relocation_bucket = maxi(requested_merchant_relocation_bucket, relocation_bucket)
		if is_instance_valid(active_merchant):
			active_merchant.request_relocation()


func _spawn_merchants() -> void:
	if merchant_scene == null or merchant_stock == null:
		return
	var points: Array[Dictionary] = _available_merchant_points(Vector3.INF)
	if points.is_empty():
		return
	var point: Dictionary = points[loot_rng.randi_range(0, points.size() - 1)]
	merchant_slot_key = point["key"]
	occupied_world_slots[merchant_slot_key] = true
	active_merchant = merchant_scene.instantiate() as Merchant
	if active_merchant == null:
		occupied_world_slots.erase(merchant_slot_key)
		merchant_slot_key = ""
		return
	active_merchant.configure(StringName("merchant_%d" % current_seed), merchant_stock, loot_rng.randi(), player)
	active_merchant.relocation_ready.connect(_relocate_merchant)
	generated_root.add_child(active_merchant)
	active_merchant.global_position = (point["position"] as Vector3) + Vector3.UP * 0.05


func _available_merchant_points(previous_position: Vector3) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for point: Dictionary in regular_chest_points:
		var key: String = point["key"]
		var position: Vector3 = point["position"]
		if occupied_world_slots.has(key):
			continue
		if Vector2(position.x - player.global_position.x, position.z - player.global_position.z).length() < world_config.minimum_dynamic_chest_player_distance:
			continue
		if previous_position != Vector3.INF and Vector2(position.x - previous_position.x, position.z - previous_position.z).length() < world_config.minimum_merchant_relocation_distance:
			continue
		result.append(point)
	return result


func _relocate_merchant() -> void:
	if not is_instance_valid(active_merchant) or graph == null:
		return
	var points: Array[Dictionary] = _available_merchant_points(active_merchant.global_position)
	if points.is_empty():
		return
	var point: Dictionary = points[loot_rng.randi_range(0, points.size() - 1)]
	occupied_world_slots.erase(merchant_slot_key)
	merchant_slot_key = point["key"]
	occupied_world_slots[merchant_slot_key] = true
	active_merchant.global_position = (point["position"] as Vector3) + Vector3.UP * 0.05
	last_merchant_relocation_bucket = requested_merchant_relocation_bucket


func _physics_process(delta: float) -> void:
	if graph == null:
		return
	if start_validation_pending:
		_validate_start_position()
	recovery_lock = maxf(recovery_lock - delta, 0.0)
	safe_position_timer -= delta
	if safe_position_timer <= 0.0 and recovery_lock <= 0.0 and player.is_on_floor() and player.global_position.y > world_config.kill_plane_height + 5.0:
		safe_position_timer = world_config.safe_position_interval
		var module_index: int = navigation.get_module_at(player.global_position)
		if module_index >= 0:
			last_safe_position = player.global_position + Vector3.UP * 0.2
	if player.global_position.y < world_config.kill_plane_height and recovery_lock <= 0.0:
		_handle_player_fall()
	_cleanup_invalid_enemies(delta)


func _handle_player_fall() -> void:
	recovery_lock = 1.0
	if not world_config.recover_player_on_fall:
		player_health.take_damage(player_health.current_health)
		return
	player.global_position = last_safe_position
	player.velocity = Vector3.ZERO
	player_health.take_damage(world_config.fall_damage)


func _cleanup_invalid_enemies(delta: float) -> void:
	unreachable_enemy_count = 0
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as BasicEnemy
		if enemy == null:
			continue
		var invalid: bool = enemy.global_position.y < world_config.kill_plane_height
		var too_far: bool = enemy.global_position.distance_to(player.global_position) > world_config.enemy_despawn_distance
		var unreachable: bool = not enemy.enemy_data.can_fly and not navigation.has_route(enemy.global_position, player.global_position, enemy.enemy_data)
		if unreachable:
			unreachable_enemy_count += 1
		enemy.world_invalid_time = enemy.world_invalid_time + delta if invalid or too_far or unreachable else 0.0
		if invalid or enemy.world_invalid_time >= world_config.unreachable_enemy_timeout:
			enemy.despawn_without_reward()


func get_debug_data() -> Dictionary:
	var stuck_enemies: int = 0
	var flying_enemies: int = 0
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as BasicEnemy
		if enemy == null:
			continue
		if enemy.stationary_duration >= 1.0 or enemy.behavior_state in [&"edge_wait", &"stuck_recovery"]:
			stuck_enemies += 1
		if enemy.enemy_data.can_fly:
			flying_enemies += 1
	return {
		"seed": current_seed,
		"biome": biome.id if biome != null else &"none",
		"duration_ms": generation_duration_ms,
		"modules": graph.nodes.size() if graph != null else 0,
		"connections": graph.connections.size() if graph != null else 0,
		"reachable": graph.reachable_from_start(true).size() if graph != null else 0,
		"placement_failures": graph.placement_failures if graph != null else 0,
		"player_module": navigation.get_module_at(player.global_position) if graph != null else -1,
		"spawn_points": spawn_registry.points.size(),
		"unreachable_enemies": unreachable_enemy_count,
		"stuck_enemies": stuck_enemies,
		"flying_enemies": flying_enemies,
		"bounds": world_config.world_size,
		"validation": validation_status,
	}


func teleport_player_to_start() -> void:
	if graph == null:
		return
	player.global_position = graph.nodes[graph.start_index]["position"] + Vector3.UP * 1.2
	player.velocity = Vector3.ZERO


func teleport_player_to_module(module_index: int) -> void:
	if graph == null or graph.nodes.is_empty():
		return
	var wrapped: int = posmod(module_index, graph.nodes.size())
	player.global_position = graph.nodes[wrapped]["position"] + Vector3.UP * 1.2
	player.velocity = Vector3.ZERO


func toggle_debug_layer(layer_name: StringName) -> bool:
	if not OS.is_debug_build() or generated_root == null:
		return false
	if debug_layers.has(layer_name) and is_instance_valid(debug_layers[layer_name]):
		(debug_layers[layer_name] as Node).queue_free()
		debug_layers.erase(layer_name)
		return false
	var layer := Node3D.new()
	layer.name = "Debug_%s" % layer_name
	generated_root.add_child(layer)
	match layer_name:
		&"bounds":
			for entry: Dictionary in graph.nodes:
				var data: WorldModuleData = entry["data"]
				_add_debug_box(layer, entry["position"], Vector3(data.size.x, 0.12, data.size.z), Color(0.1, 0.8, 1.0, 0.45))
		&"spawn_points":
			for point: Dictionary in spawn_registry.points:
				_add_debug_box(layer, point["position"] + Vector3.UP * 0.6, Vector3(0.35, 1.2, 0.35), Color(0.2, 1.0, 0.25, 0.8))
		&"connections", &"navigation":
			for edge: Dictionary in graph.connections:
				var a: Vector3 = graph.nodes[int(edge["a"])]["position"]
				var b: Vector3 = graph.nodes[int(edge["b"])]["position"]
				_add_debug_box(layer, a.lerp(b, 0.5) + Vector3.UP, Vector3(0.5, 2.0, 0.5), Color(1.0, 0.25, 0.8, 0.85))
		&"enemy_routes":
			for node: Node in get_tree().get_nodes_in_group("enemies"):
				var enemy := node as BasicEnemy
				if enemy == null:
					continue
				_add_debug_line(layer, enemy.global_position + Vector3.UP, enemy.navigation_waypoint + Vector3.UP, Color("#35D0FF"))
				if enemy.jump_in_progress or enemy.planned_jump_target != Vector3.ZERO:
					_add_debug_line(layer, enemy.global_position + Vector3.UP, enemy.planned_jump_target + Vector3.UP * 0.2, Color("#FFB703"))
		_:
			layer.queue_free()
			return false
	debug_layers[layer_name] = layer
	return true


func _add_debug_box(parent: Node3D, position: Vector3, size: Vector3, color: Color) -> void:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = material
	instance.mesh = mesh
	instance.position = position
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)


func _add_debug_line(parent: Node3D, from: Vector3, to: Vector3, color: Color) -> void:
	var immediate := ImmediateMesh.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	immediate.surface_begin(Mesh.PRIMITIVE_LINES, material)
	immediate.surface_add_vertex(from)
	immediate.surface_add_vertex(to)
	immediate.surface_end()
	var instance := MeshInstance3D.new()
	instance.mesh = immediate
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
