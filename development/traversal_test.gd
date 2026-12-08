extends Node3D

const ENEMY_SCENE: PackedScene = preload("res://enemies/basic_enemy.tscn")
const FLYER_DATA: EnemyData = preload("res://resources/enemies/flyer.tres")
const WISP_DATA: EnemyData = preload("res://resources/enemies/wisp.tres")
const STANDARD_DIFFICULTY: DifficultyProfile = preload("res://resources/difficulty/standard.tres")

@onready var player: CharacterBody3D = $Entities/Player
@onready var world: Node3D = $World
@onready var entities: Node3D = $Entities


func _ready() -> void:
	_build_course()
	_spawn_flyer(FLYER_DATA, Vector3(15.0, 7.0, -22.0))
	_spawn_flyer(WISP_DATA, Vector3(-15.0, 8.0, -22.0))
	player.global_position = Vector3(0.0, 1.0, 14.0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(_delta: float) -> void:
	if player.global_position.y < -15.0:
		player.global_position = Vector3(0.0, 1.0, 14.0)
		player.velocity = Vector3.ZERO


func _build_course() -> void:
	_add_box("GroundNorth", Vector3(0.0, -1.0, 21.0), Vector3(80.0, 2.0, 38.0), Color("#353B48"))
	_add_box("GroundSouth", Vector3(0.0, -1.0, -24.0), Vector3(80.0, 2.0, 28.0), Color("#353B48"))
	for i: int in range(3):
		var height: float = [0.4, 0.8, 1.3][i]
		_add_box("Vault_%dcm" % roundi(height * 100.0), Vector3(-12.0 + i * 6.0, height * 0.5, 6.0), Vector3(2.0, height, 7.0), Color("#F4A261"))
	for i: int in range(3):
		var height: float = [1.5, 2.0, 2.5][i]
		_add_box("Mantle_%dcm" % roundi(height * 100.0), Vector3(8.0 + i * 7.0, height * 0.5, 3.0), Vector3(5.0, height, 6.0), Color("#4CC9A7"))
	_add_box("WallrunLeft", Vector3(-8.0, 3.0, -10.0), Vector3(0.6, 6.0, 20.0), Color("#8D99AE"))
	_add_box("WallrunRight", Vector3(-2.0, 3.0, -10.0), Vector3(0.6, 6.0, 20.0), Color("#8D99AE"))
	_add_ramp("Ramp", Vector3(12.0, 1.2, -10.0), Vector3(8.0, 0.6, 10.0), -14.0)
	for i: int in range(5):
		_add_box("Stair%d" % i, Vector3(22.0, i * 0.25, -14.0 - i * 1.5), Vector3(6.0, 0.5, 1.8), Color("#B8A1E3"))
	_add_box("GapPlatformA", Vector3(-23.0, 1.0, -4.0), Vector3(10.0, 2.0, 8.0), Color("#D96C75"))
	_add_box("GapPlatformB", Vector3(-11.5, 1.5, -4.0), Vector3(10.0, 2.0, 8.0), Color("#D96C75"))
	_add_box("GapPlatformC", Vector3(8.0, 2.0, -4.0), Vector3(10.0, 2.0, 8.0), Color("#D96C75"))
	_add_box("Bridge", Vector3(-16.0, 2.1, -4.0), Vector3(4.0, 0.4, 2.5), Color("#E9ECEF"))


func _add_box(node_name: String, position: Vector3, size: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = position
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material = material
	visual.mesh = mesh
	body.add_child(visual)
	world.add_child(body)
	return body


func _add_ramp(node_name: String, position: Vector3, size: Vector3, angle: float) -> void:
	var body: StaticBody3D = _add_box(node_name, position, size, Color("#5DADE2"))
	body.rotation_degrees.x = angle


func _spawn_flyer(data: EnemyData, spawn_position: Vector3) -> void:
	var flyer := ENEMY_SCENE.instantiate() as BasicEnemy
	flyer.target = player
	flyer.configure(data, {"health": 1.0, "damage": 1.0, "speed": 1.0}, false, STANDARD_DIFFICULTY)
	entities.add_child(flyer)
	flyer.global_position = spawn_position
