
extends Node3D

@export_group("Mouse Settings")
@export var mouse_sensitivity: float = 0.0025
@export var min_pitch: float = -75.0
@export var max_pitch: float = 30.0

@export_group("Camera Settings")
@export var base_fov: float = 75.0
@export var max_fov: float = 95.0
@export var fov_smoothing: float = 5.0
@export var speed_for_max_fov: float = 25.0

@onready var player: CharacterBody3D = get_parent()
@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D


func _ready() -> void:
	spring_arm.add_excluded_object(player.get_rid())
	camera.fov = base_fov

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:

			rotation.y -= event.relative.x * mouse_sensitivity
			rotation.x -= event.relative.y * mouse_sensitivity

			rotation.x = clampf(
				rotation.x,
				deg_to_rad(min_pitch),
				deg_to_rad(max_pitch)
			)


func _process(delta: float) -> void:
	update_dynamic_fov(delta)


func update_dynamic_fov(delta: float) -> void:
	var horizontal_speed: float = Vector2(
		player.velocity.x,
		player.velocity.z
	).length()

	var speed_ratio: float = clampf(
		horizontal_speed / maxf(speed_for_max_fov, 0.01),
		0.0,
		1.0
	)

	var target_fov: float = lerpf(
		base_fov,
		max_fov,
		speed_ratio
	)

	camera.fov = lerpf(
		camera.fov,
		target_fov,
		1.0 - exp(-fov_smoothing * delta)
	)


func get_forward_direction() -> Vector3:
	var forward: Vector3 = -global_transform.basis.z
	forward.y = 0.0
	return forward.normalized()


func get_right_direction() -> Vector3:
	var right: Vector3 = global_transform.basis.x
	right.y = 0.0
	return right.normalized()
