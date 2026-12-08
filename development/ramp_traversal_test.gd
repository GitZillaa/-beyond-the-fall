extends Node3D

const ENEMY_SCENE: PackedScene = preload("res://enemies/basic_enemy.tscn")
const DIFFICULTY: DifficultyProfile = preload("res://resources/difficulty/standard.tres")
const DEFINITIONS: Array[EnemyData] = [
	preload("res://resources/enemies/grunt.tres"),
	preload("res://resources/enemies/runner.tres"),
	preload("res://resources/enemies/brute.tres"),
	preload("res://resources/enemies/jumper.tres"),
]

var failures := PackedStringArray()
var builder := WorldModuleBuilder.new()
var module_data: WorldModuleData
var lanes: Array[Dictionary] = []

@onready var world: Node3D = $World
@onready var entities: Node3D = $Entities


func _ready() -> void:
	module_data = preload("res://resources/world/modules/start_island.tres").duplicate() as WorldModuleData
	module_data.size = Vector3(16.0, 2.0, 16.0)
	lanes = [
		_build_lane("Moderate", 0.0, Vector3(0.0, 0.0, 8.0), Vector3(0.0, 2.0, -12.0)),
		_build_lane("ShallowLong", 25.0, Vector3(25.0, 0.0, 10.0), Vector3(25.0, 2.0, -14.0)),
		_build_lane("SteepShort", -25.0, Vector3(-25.0, 0.0, 8.0), Vector3(-25.0, 3.0, -12.0)),
	]
	await get_tree().physics_frame
	await _test_uphill()
	await _test_downhill()
	await _test_slope_variants()
	await _test_pursuit_after_knockback()
	await _test_group_ramp()
	_finish()


func _build_lane(lane_name: String, _x: float, low: Vector3, high: Vector3) -> Dictionary:
	_add_platform("%sLow" % lane_name, low)
	_add_platform("%sHigh" % lane_name, high)
	var graph := WorldGraph.new()
	graph.add_node(module_data, low, 0)
	graph.add_node(module_data, high, 0)
	graph.add_connection(0, 1, &"ramp")
	var edge: Dictionary = graph.connections[0]
	builder.build_connection(world, lanes.size(), edge["start_position"], edge["target_position"], &"ramp")
	return {"name": lane_name, "low": low, "high": high, "edge": edge}


func _add_platform(node_name: String, surface: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = surface + Vector3.DOWN
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = module_data.size
	collision.shape = shape
	body.add_child(collision)
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = module_data.size
	visual.mesh = mesh
	body.add_child(visual)
	world.add_child(body)


func _make_target(position: Vector3, target_name: String) -> CharacterBody3D:
	var target := CharacterBody3D.new()
	target.name = target_name
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3.ONE
	collision.shape = shape
	target.add_child(collision)
	var health := HealthComponent.new()
	health.name = "HealthComponent"
	health.invulnerable = true
	target.add_child(health)
	entities.add_child(target)
	target.global_position = position + Vector3.UP * 0.55
	return target


func _spawn_enemy(data: EnemyData, position: Vector3, target: CharacterBody3D, x_offset: float = 0.0) -> BasicEnemy:
	var enemy := ENEMY_SCENE.instantiate() as BasicEnemy
	enemy.target = target
	enemy.configure(data, {"health": 1.0, "damage": 1.0, "speed": 2.0}, false, DIFFICULTY)
	entities.add_child(enemy)
	enemy.global_position = position + Vector3(x_offset, data.size * 0.55 + 0.1, 0.0)
	enemy.world_navigation = null
	return enemy


func _clear_runtime() -> void:
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		node.queue_free()
	for child: Node in entities.get_children():
		if child is CharacterBody3D and not child.is_in_group("enemies"):
			child.queue_free()
	await get_tree().process_frame


func _test_uphill() -> void:
	var moderate: Dictionary = lanes[0]
	var target: CharacterBody3D = _make_target(moderate["high"], "UphillTarget")
	var enemies: Array[BasicEnemy] = []
	for i: int in range(DEFINITIONS.size()):
		enemies.append(_spawn_enemy(DEFINITIONS[i], moderate["low"], target, (i - 1.5) * 1.2))
	for _frame: int in range(330):
		await get_tree().physics_frame
	for i: int in range(enemies.size()):
		_check(enemies[i].global_position.z < -5.0, "%s traverses ramp uphill" % DEFINITIONS[i].display_name)
	await _clear_runtime()


func _test_downhill() -> void:
	var moderate: Dictionary = lanes[0]
	var target: CharacterBody3D = _make_target(moderate["low"], "DownhillTarget")
	var enemies: Array[BasicEnemy] = []
	for i: int in range(DEFINITIONS.size()):
		enemies.append(_spawn_enemy(DEFINITIONS[i], moderate["high"], target, (i - 1.5) * 1.2))
	for _frame: int in range(330):
		await get_tree().physics_frame
	for i: int in range(enemies.size()):
		_check(enemies[i].global_position.z > 1.0, "%s traverses ramp downhill" % DEFINITIONS[i].display_name)
	await _clear_runtime()


func _test_slope_variants() -> void:
	var shallow: Dictionary = lanes[1]
	var steep: Dictionary = lanes[2]
	var shallow_target: CharacterBody3D = _make_target(shallow["high"], "ShallowTarget")
	var steep_target: CharacterBody3D = _make_target(steep["high"], "SteepTarget")
	var runner: BasicEnemy = _spawn_enemy(DEFINITIONS[1], shallow["low"], shallow_target)
	var brute: BasicEnemy = _spawn_enemy(DEFINITIONS[2], steep["low"], steep_target)
	var jumper: BasicEnemy = _spawn_enemy(DEFINITIONS[3], steep["low"], steep_target, 1.2)
	for _frame: int in range(330):
		await get_tree().physics_frame
	_check(runner.global_position.z < -7.0, "Runner traverses a long shallow ramp")
	_check(brute.global_position.z < -5.0, "Brute traverses a short steep ramp within its slope profile")
	_check(jumper.global_position.z < -5.0, "Jumper traverses a short steep ramp without repeated jumping")
	await _clear_runtime()


func _test_pursuit_after_knockback() -> void:
	var moderate: Dictionary = lanes[0]
	var target: CharacterBody3D = _make_target(moderate["high"], "KnockbackTarget")
	var runner: BasicEnemy = _spawn_enemy(DEFINITIONS[1], moderate["low"], target)
	for _frame: int in range(60):
		await get_tree().physics_frame
	runner.knockback_velocity = Vector3(0.0, 1.5, 9.0)
	for _frame: int in range(330):
		await get_tree().physics_frame
	_check(runner.global_position.z < -5.0, "Runner resumes ramp pursuit after knockback")
	await _clear_runtime()


func _test_group_ramp() -> void:
	var shallow: Dictionary = lanes[1]
	var target: CharacterBody3D = _make_target(shallow["high"], "GroupTarget")
	var runners: Array[BasicEnemy] = []
	for i: int in range(10):
		runners.append(_spawn_enemy(DEFINITIONS[1], shallow["low"] + Vector3(0.0, 0.0, (i / 5) * 1.3), target, (i % 5 - 2) * 1.1))
	for _frame: int in range(360):
		await get_tree().physics_frame
	var progressed: int = 0
	for runner: BasicEnemy in runners:
		if is_instance_valid(runner) and runner.global_position.z < -5.0:
			progressed += 1
	_check(progressed >= 8, "Multiple enemies traverse one ramp without permanent mutual blockage (%d/10)" % progressed)
	await _clear_runtime()


func _check(condition: bool, message: String) -> void:
	if condition:
		print("[PASS] ", message)
	else:
		failures.append(message)
		push_error("[FAIL] %s" % message)


func _finish() -> void:
	if failures.is_empty():
		print("Ramp traversal tests passed.")
		get_tree().quit(0)
	else:
		get_tree().quit(1)
