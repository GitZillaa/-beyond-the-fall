class_name EnemySpawner
extends Node

@export var enemy_scene: PackedScene = preload("res://enemies/basic_enemy.tscn")
@export var enemy_definitions: Array[EnemyData] = [
	preload("res://resources/enemies/grunt.tres"),
	preload("res://resources/enemies/runner.tres"),
	preload("res://resources/enemies/brute.tres"),
	preload("res://resources/enemies/jumper.tres"),
	preload("res://resources/enemies/flyer.tres"),
	preload("res://resources/enemies/wisp.tres"),
]
@export_group("Spawn Area")
@export var minimum_spawn_distance: float = 10.0
@export var maximum_spawn_distance: float = 18.0
@export var maximum_height_difference: float = 8.0
@export_range(1, 32, 1) var position_attempts: int = 8
@export var collision_mask: int = 1

var spawn_timer: float = 0.5
var total_spawned: int = 0

@onready var entities: Node3D = $"../../Entities"
@onready var player: CharacterBody3D = $"../../Entities/Player"
@onready var player_health: HealthComponent = $"../../Entities/Player/HealthComponent"
@onready var game_manager: GameManager = $"../GameManager"
@onready var difficulty_director: DifficultyDirector = $"../DifficultyDirector"
@onready var world_generator: WorldGenerator = $"../../World/WorldGenerator"


func _ready() -> void:
	print("[EnemySpawner] Initialized")


func _physics_process(delta: float) -> void:
	if not game_manager.run_active or game_manager.current_state != GameManager.GameState.PLAYING:
		return
	if player_health.is_dead:
		return
	spawn_timer -= delta
	if spawn_timer > 0.0:
		return
	var values: Dictionary = difficulty_director.get_values()
	spawn_timer = maxf(float(values.get("spawn_interval", 2.0)), 0.1)
	if _active_standard_enemy_count() >= int(values.get("enemy_limit", 8)):
		return
	try_spawn_enemy()


func _active_standard_enemy_count() -> int:
	var count: int = 0
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if node is BasicEnemy:
			count += 1
	return count


func reset_for_run() -> void:
	spawn_timer = 0.5
	total_spawned = 0
	difficulty_director.reset_for_run()


func try_spawn_enemy(forced_id: StringName = &"") -> bool:
	var definition: EnemyData = _get_definition(forced_id) if forced_id != StringName() else _choose_enemy_data()
	if definition == null:
		return false
	for _attempt: int in range(position_attempts):
		var spawn_position: Variant = _find_spawn_position(definition)
		if spawn_position != null:
			_spawn_enemy(definition, spawn_position as Vector3)
			return true
	return false


func spawn_debug_enemy(id: StringName) -> bool:
	if not OS.is_debug_build() or not game_manager.run_active:
		return false
	return try_spawn_enemy(id)


func _choose_enemy_data() -> EnemyData:
	var elapsed: float = difficulty_director.get_elapsed_time()
	var unlock_scale: float = difficulty_director.get_profile().duration_seconds / 1800.0
	var candidates: Array[EnemyData] = []
	var weights: Array[float] = []
	var total_weight: float = 0.0
	var active_flyers: int = 0
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		var active_enemy := node as BasicEnemy
		if active_enemy != null and active_enemy.enemy_data.can_fly:
			active_flyers += 1
	var flying_limit: int = int(difficulty_director.get_values().get("flying_enemy_limit", 1))
	for definition: EnemyData in enemy_definitions:
		if elapsed < definition.minimum_spawn_time * unlock_scale:
			continue
		if definition.can_fly and active_flyers >= flying_limit:
			continue
		var weight: float = definition.spawn_weight * difficulty_director.get_enemy_weight(definition.category)
		if weight <= 0.0:
			continue
		candidates.append(definition)
		weights.append(weight)
		total_weight += weight
	if candidates.is_empty():
		return null
	var roll: float = game_manager.rng.randf_range(0.0, total_weight)
	for i: int in range(candidates.size()):
		roll -= weights[i]
		if roll <= 0.0:
			return candidates[i]
	return candidates.back()


func _find_spawn_position(definition: EnemyData) -> Variant:
	if world_generator.graph == null:
		return null
	var radius: float = maxf(definition.size * 0.42, 0.3)
	var point: Dictionary = world_generator.spawn_registry.find_spawn(
		player.global_position,
		maxf(minimum_spawn_distance, world_generator.world_config.minimum_enemy_distance),
		maxf(maximum_spawn_distance, world_generator.world_config.maximum_enemy_distance),
		radius,
		game_manager.rng
	)
	if point.is_empty():
		return null
	var candidate: Vector3 = point["position"]
	var space_state := player.get_world_3d().direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = radius
	var shape_query := PhysicsShapeQueryParameters3D.new()
	shape_query.shape = shape
	shape_query.collision_mask = collision_mask
	shape_query.exclude = [player.get_rid()]
	shape_query.transform = Transform3D(Basis.IDENTITY, candidate + Vector3.UP * (radius + 0.12))
	if not space_state.intersect_shape(shape_query, 1).is_empty():
		return null
	var height_offset: float = definition.flight_height if definition.can_fly else definition.size * 0.5 + 0.08
	var spawn_position: Vector3 = candidate + Vector3.UP * height_offset
	if definition.can_fly:
		shape_query.transform = Transform3D(Basis.IDENTITY, spawn_position)
		if not space_state.intersect_shape(shape_query, 1).is_empty():
			return null
	return spawn_position


func _spawn_enemy(definition: EnemyData, spawn_position: Vector3) -> void:
	var enemy := enemy_scene.instantiate() as BasicEnemy
	if enemy == null:
		return
	var values: Dictionary = difficulty_director.get_values()
	var profile: DifficultyProfile = difficulty_director.get_profile()
	var elite: bool = game_manager.rng.randf() < float(values.get("elite_chance", 0.0))
	enemy.target = player
	enemy.configure(definition, values, elite, profile)
	enemy.position = entities.to_local(spawn_position)
	entities.add_child(enemy)
	total_spawned += 1


func _get_definition(id: StringName) -> EnemyData:
	for definition: EnemyData in enemy_definitions:
		if definition.id == id:
			return definition
	return null
