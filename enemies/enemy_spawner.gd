
extends Node

@export_group("Enemy Scene")
@export var enemy_scene: PackedScene = preload(
	"res://enemies/basic_enemy.tscn"
)

@export_group("Spawn Settings")
@export var spawning_enabled: bool = true
@export var spawn_interval: float = 2.0
@export var minimum_spawn_interval: float = 0.6
@export var minimum_spawn_distance: float = 10.0
@export var maximum_spawn_distance: float = 16.0
@export var initial_enemy_limit: int = 8
@export var maximum_enemy_limit: int = 40

@export_group("Difficulty")
@export var difficulty_step_seconds: float = 30.0
@export var enemy_limit_increase: int = 4
@export var interval_reduction: float = 0.2

@onready var entities: Node3D = $"../../Entities"
@onready var player: CharacterBody3D = $"../../Entities/Player"
@onready var player_health: HealthComponent = $"../../Entities/Player/HealthComponent"

var elapsed_time: float = 0.0
var spawn_timer: float = 0.5
var total_spawned: int = 0


func _ready() -> void:

	print("[EnemySpawner] Initialized")


func _physics_process(delta: float) -> void:

	if not spawning_enabled:
		return

	if player_health.is_dead:
		return

	elapsed_time += delta
	spawn_timer -= delta

	if spawn_timer > 0.0:
		return

	spawn_timer = get_current_spawn_interval()

	var active_enemies: int = get_tree().get_nodes_in_group(
		"enemies"
	).size()

	if active_enemies >= get_current_enemy_limit():
		return

	try_spawn_enemy()


func get_difficulty_level() -> int:

	return floori(
		elapsed_time / maxf(difficulty_step_seconds, 1.0)
	)


func get_current_enemy_limit() -> int:

	return mini(
		initial_enemy_limit
		+ get_difficulty_level() * enemy_limit_increase,
		maximum_enemy_limit
	)


func get_current_spawn_interval() -> float:

	return maxf(
		spawn_interval
		- get_difficulty_level() * interval_reduction,
		minimum_spawn_interval
	)


func try_spawn_enemy() -> void:

	# Mehrere Positionen versuchen
	for attempt in range(8):

		var angle: float = randf_range(0.0, TAU)

		var distance: float = randf_range(
			minimum_spawn_distance,
			maximum_spawn_distance
		)

		var offset := Vector3(
			cos(angle) * distance,
			0.0,
			sin(angle) * distance
		)

		var candidate: Vector3 = player.global_position + offset

		# Boden unter dem Spawnpunkt suchen
		var ray_start := candidate + Vector3.UP * 8.0
		var ray_end := candidate + Vector3.DOWN * 12.0

		var query := PhysicsRayQueryParameters3D.create(
			ray_start,
			ray_end,
			1
		)

		var space_state := player.get_world_3d().direct_space_state
		var result := space_state.intersect_ray(query)

		if result.is_empty():
			continue

		var surface_normal: Vector3 = result["normal"]

		# Keine steilen Flaechen
		if surface_normal.y < 0.7:
			continue

		# Nicht auf anderen Charakteren spawnen
		if result["collider"] is CharacterBody3D:
			continue

		var spawn_position: Vector3 = result["position"]

		# Zu grosse Hoehenunterschiede vermeiden
		if absf(spawn_position.y - player.global_position.y) > 3.0:
			continue

		spawn_position.y += 0.65

		spawn_enemy(spawn_position)

		return


func spawn_enemy(spawn_position: Vector3) -> void:

	var enemy := enemy_scene.instantiate() as CharacterBody3D

	if enemy == null:
		return

	enemy.position = entities.to_local(spawn_position)

	enemy.set("target", player)

	entities.add_child(enemy)

	total_spawned += 1

	print(
		"[EnemySpawner] Spawned: ", total_spawned,
		" | Limit: ", get_current_enemy_limit(),
		" | Difficulty: ", get_difficulty_level()
	)
