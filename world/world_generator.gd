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

@onready var player: CharacterBody3D = $"../../Entities/Player"
@onready var player_health: HealthComponent = $"../../Entities/Player/HealthComponent"
@onready var navigation: WorldNavigationService = $"../WorldNavigation"


func _ready() -> void:
	set_physics_process(false)


func generate_world(seed_value: int) -> bool:
	clear_world()
	var started_usec: int = Time.get_ticks_usec()
	current_seed = seed_value
	graph = graph_generator.generate(seed_value, world_config, biome)
	if graph == null:
		validation_status = "failed: no valid graph"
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
		module_builder.build_module(modules, entry, spawn_registry, world_config.spawn_points_per_module)
	for index: int in range(graph.connections.size()):
		var edge: Dictionary = graph.connections[index]
		module_builder.build_connection(connections, index, edge["start_position"], edge["target_position"], edge["traversal"])
	_spawn_arena_bosses()
	navigation.configure(graph)
	var start_position: Vector3 = graph.nodes[graph.start_index]["position"] + Vector3.UP * 1.2
	player.global_position = start_position
	player.velocity = Vector3.ZERO
	last_safe_position = start_position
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
	for node: Node in get_tree().get_nodes_in_group("bosses"):
		if is_instance_valid(node):
			node.free()


func _spawn_arena_bosses() -> void:
	var entities := get_tree().current_scene.get_node_or_null("Entities") as Node3D
	var game_manager := get_tree().current_scene.get_node_or_null("Systems/GameManager") as GameManager
	if entities == null or boss_scene == null:
		return
	var arena_entries: Array[Dictionary] = []
	for entry: Dictionary in graph.nodes:
		var module_data: WorldModuleData = entry["data"]
		if module_data.module_type == WorldModuleData.ModuleType.ARENA_ISLAND:
			arena_entries.append(entry)
	for index: int in range(mini(boss_definitions.size(), arena_entries.size())):
		var definition: BossData = boss_definitions[index]
		if game_manager != null and game_manager.has_boss_been_defeated(definition.id):
			continue
		var entry: Dictionary = arena_entries[index]
		var module_data: WorldModuleData = entry["data"]
		var boss := boss_scene.instantiate() as BossController
		if boss == null:
			continue
		boss.configure(definition, entry["position"], minf(module_data.size.x, module_data.size.z) * 0.42, player)
		entities.add_child(boss)


func _physics_process(delta: float) -> void:
	if graph == null:
		return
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
