class_name MovementController
extends Node

signal ground_slide_started(direction: Vector3)
signal glide_state_changed(remaining: float, maximum: float, active: bool)

enum MovementState { GROUNDED, AIRBORNE, SPRINT, SLIDE, DASH, WALLRUN, WALLRIDE, WALLJUMP, VAULT, MANTLE }

@export_group("Movement")
@export var walk_speed: float = 7.0
@export var sprint_speed: float = 11.0
@export var acceleration: float = 35.0
@export var deceleration: float = 25.0
@export var air_acceleration: float = 12.0
@export var speed_multiplier: float = 1.0
@export var knockback_multiplier: float = 1.0
@export var air_control_multiplier: float = 1.0
@export var fall_speed_multiplier: float = 1.0
@export_group("Jump")
@export var gravity: float = 22.0
@export var jump_force: float = 9.0
@export var double_jump_force: float = 8.5
@export var max_jumps: int = 2
@export var jump_height_multiplier: float = 1.0
@export var coyote_time: float = 0.30
@export var jump_buffer_time: float = 0.15
@export_group("Slide")
@export var slide_speed: float = 16.0
@export var slide_duration: float = 0.65
@export var slide_friction: float = 8.0
@export var slide_distance_multiplier: float = 1.0
@export_group("Dash")
@export var dash_speed: float = 28.0
@export var dash_duration: float = 0.22
@export var dash_cooldown: float = 0.8
@export var dash_cooldown_multiplier: float = 1.0
@export var max_air_dashes: int = 1
@export_group("Wall Movement")
@export var wall_run_speed: float = 14.0
@export var wall_run_duration: float = 1.8
@export var wall_run_fall_speed: float = 1.2
@export var wall_ride_fall_speed: float = 3.5
@export var wall_detect_distance: float = 0.75
@export var wall_adhesion: float = 1.0
@export var wall_jump_force: float = 9.5
@export var wall_jump_push: float = 8.0
@export var wall_jump_lock_duration: float = 0.28
@export var minimum_wall_air_time: float = 0.20
@export var minimum_wallrun_speed: float = 5.0
@export var minimum_wall_parallel_input: float = 0.4
@export var wallride_max_vertical_speed: float = 0.5
@export var wall_validation_height: float = 1.55
@export var collision_mask: int = 1
@export_group("Vault")
@export var vault_min_height: float = 0.4
@export var vault_max_height: float = 1.3
@export var vault_detection_distance: float = 1.35
@export var vault_forward_distance: float = 1.8
@export var vault_duration: float = 0.32
@export var vault_arc_height: float = 1.0
@export_group("Mantle")
@export var mantle_min_height: float = 1.0
@export var mantle_max_height: float = 2.5
@export var mantle_detection_distance: float = 1.1
@export var mantle_duration: float = 0.48
@export_group("Character Ability")
@export var glide_enabled: bool = false
@export var glide_max_duration: float = 5.0
@export var glide_bonus_duration: float = 0.0
@export_range(0.0, 1.0, 0.05) var glide_fall_speed_ratio: float = 0.2

var current_state: MovementState = MovementState.AIRBORNE
var jumps_used: int = 0
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var air_time: float = 0.0
var slide_timer: float = 0.0
var slide_direction: Vector3 = Vector3.ZERO
var current_slide_speed: float = 0.0
var dash_timer: float = 0.0
var dash_cooldown_timer: float = 0.0
var dash_direction: Vector3 = Vector3.ZERO
var air_dashes_used: int = 0
var wall_time_left: float = 0.0
var wall_jump_lock: float = 0.0
var last_wall_jump_normal: Vector3 = Vector3.ZERO
var detected_wall_normal: Vector3 = Vector3.ZERO
var wall_rejection_reason: String = "no wall"
var traversal_rejection_reason: String = "none"
var detected_vault_height: float = -1.0
var detected_mantle_height: float = -1.0
var special_timer: float = 0.0
var special_duration: float = 0.0
var special_start: Vector3 = Vector3.ZERO
var special_target: Vector3 = Vector3.ZERO
var special_forward: Vector3 = Vector3.ZERO
var glide_remaining: float = 5.0
var gliding: bool = false

@onready var player: CharacterBody3D = get_parent()
@onready var camera_pivot: Node3D = player.get_node("CameraPivot")
@onready var wall_detector_left: RayCast3D = $"../WallDetectorLeft"
@onready var wall_detector_right: RayCast3D = $"../WallDetectorRight"
@onready var health: HealthComponent = $"../HealthComponent"


func _ready() -> void:
	wall_detector_left.collision_mask = collision_mask
	wall_detector_right.collision_mask = collision_mask
	reset_for_run()


func _physics_process(delta: float) -> void:
	if health.is_dead:
		cancel_actions()
		player.velocity = Vector3.ZERO
		return
	var grounded: bool = player.is_on_floor()
	var direction: Vector3 = get_move_direction()
	_update_timers(delta, grounded)
	if current_state in [MovementState.VAULT, MovementState.MANTLE]:
		_handle_special_traversal(delta)
		player.move_and_slide()
		report_speed()
		return
	var slide_pressed: bool = Input.is_action_just_pressed("slide", true)
	var jump_pressed: bool = Input.is_action_just_pressed("jump") or slide_pressed
	var wants_slide: bool = slide_pressed and grounded and direction.length() > 0.1 and slide_timer <= 0.0
	if jump_pressed and not wants_slide:
		jump_buffer_timer = jump_buffer_time
	if jump_buffer_timer > 0.0 and direction.length_squared() > 0.1:
		if grounded and _try_start_vault(direction):
			jump_buffer_timer = 0.0
			return
		if not grounded and _try_start_mantle(direction):
			jump_buffer_timer = 0.0
			return
	if Input.is_action_just_pressed("dash") and can_dash(grounded):
		start_dash(direction, grounded)
	if dash_timer > 0.0:
		current_state = MovementState.DASH
		handle_dash(delta, grounded)
		player.move_and_slide()
		report_speed()
		return
	detected_wall_normal = Vector3.ZERO if grounded or wall_jump_lock > 0.0 else get_wall_normal()
	if wants_slide:
		start_slide(direction)
		jump_buffer_timer = 0.0
	var jumped: bool = false
	if jump_buffer_timer > 0.0 and slide_timer <= 0.0 and wall_jump_lock <= 0.0:
		if not grounded and detected_wall_normal != Vector3.ZERO and _can_walljump(direction, detected_wall_normal):
			start_wall_jump(detected_wall_normal)
			jump_buffer_timer = 0.0
			jumped = true
		elif handle_jump(grounded):
			jump_buffer_timer = 0.0
			jumped = true
	if slide_timer > 0.0:
		current_state = MovementState.SLIDE
		handle_slide(delta)
	elif wall_jump_lock > 0.0:
		current_state = MovementState.WALLJUMP
	elif not grounded and not jumped and try_wall_movement(direction, detected_wall_normal, delta):
		pass
	else:
		current_state = _get_default_state(grounded)
		handle_movement(direction, grounded, delta)
	player.move_and_slide()
	report_speed()


func _update_timers(delta: float, grounded: bool) -> void:
	dash_cooldown_timer = maxf(dash_cooldown_timer - delta, 0.0)
	wall_jump_lock = maxf(wall_jump_lock - delta, 0.0)
	jump_buffer_timer = maxf(jump_buffer_timer - delta, 0.0)
	if grounded:
		coyote_timer = coyote_time
		air_time = 0.0
		jumps_used = 0
		air_dashes_used = 0
		wall_time_left = wall_run_duration
		last_wall_jump_normal = Vector3.ZERO
		if current_state not in [MovementState.SLIDE, MovementState.DASH]:
			player.velocity.y = -0.5
	else:
		air_time += delta
		coyote_timer = maxf(coyote_timer - delta, 0.0)
		var can_glide: bool = (
			glide_enabled
			and player.velocity.y < 0.0
			and glide_remaining > 0.0
			and Input.is_action_pressed("jump")
			and not Input.is_action_just_pressed("jump")
			and dash_timer <= 0.0
			and current_state not in [MovementState.WALLRUN, MovementState.WALLRIDE, MovementState.WALLJUMP, MovementState.VAULT, MovementState.MANTLE]
		)
		gliding = can_glide
		if gliding:
			glide_remaining = maxf(glide_remaining - delta, 0.0)
			player.velocity.y = maxf(player.velocity.y, -gravity * glide_fall_speed_ratio)
		else:
			player.velocity.y -= gravity * (fall_speed_multiplier if player.velocity.y < 0.0 else 1.0) * delta
		glide_state_changed.emit(glide_remaining, glide_max_duration + glide_bonus_duration, gliding)
	if grounded:
		gliding = false
		var total_glide: float = glide_max_duration + glide_bonus_duration
		if glide_enabled and glide_remaining < total_glide:
			glide_remaining = total_glide
			glide_state_changed.emit(glide_remaining, total_glide, false)


func get_move_direction() -> Vector3:
	var input_vector: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var forward: Vector3 = -camera_pivot.global_transform.basis.z
	var right: Vector3 = camera_pivot.global_transform.basis.x
	forward.y = 0.0
	right.y = 0.0
	return (right.normalized() * input_vector.x - forward.normalized() * input_vector.y).normalized()


func handle_movement(direction: Vector3, grounded: bool, delta: float) -> void:
	var target_speed: float = sprint_speed if Input.is_action_pressed("sprint") else walk_speed
	target_speed *= speed_multiplier
	var horizontal := Vector3(player.velocity.x, 0.0, player.velocity.z)
	var rate: float = air_acceleration * air_control_multiplier if not grounded else (deceleration if direction.length() < 0.01 else acceleration)
	horizontal = horizontal.move_toward(direction * target_speed, rate * delta)
	player.velocity.x = horizontal.x
	player.velocity.z = horizontal.z


func handle_jump(grounded: bool) -> bool:
	if grounded or coyote_timer > 0.0:
		player.velocity.y = jump_force * sqrt(jump_height_multiplier)
		jumps_used = 1
		coyote_timer = 0.0
		air_time = 0.0
		current_state = MovementState.AIRBORNE
		return true
	jumps_used = maxi(jumps_used, 1)
	if jumps_used < max_jumps:
		player.velocity.y = double_jump_force * sqrt(jump_height_multiplier)
		jumps_used += 1
		return true
	return false


func start_slide(direction: Vector3) -> void:
	slide_direction = direction.normalized()
	slide_timer = slide_duration
	current_slide_speed = maxf(Vector2(player.velocity.x, player.velocity.z).length(), slide_speed * speed_multiplier) * slide_distance_multiplier
	ground_slide_started.emit(slide_direction)


func handle_slide(delta: float) -> void:
	slide_timer = maxf(slide_timer - delta, 0.0)
	current_slide_speed = move_toward(current_slide_speed, 0.0, slide_friction * slide_distance_multiplier * delta)
	player.velocity.x = slide_direction.x * current_slide_speed
	player.velocity.z = slide_direction.z * current_slide_speed
	if not player.is_on_floor():
		slide_timer = 0.0


func can_dash(grounded: bool) -> bool:
	return dash_timer <= 0.0 and dash_cooldown_timer <= 0.0 and (grounded or air_dashes_used < max_air_dashes)


func start_dash(direction: Vector3, grounded: bool) -> void:
	if direction.length() < 0.1:
		direction = -camera_pivot.global_transform.basis.z
		direction.y = 0.0
	dash_direction = direction.normalized()
	dash_timer = dash_duration
	dash_cooldown_timer = dash_cooldown * dash_cooldown_multiplier
	slide_timer = 0.0
	player.velocity.y = 0.0
	if not grounded:
		air_dashes_used += 1


func handle_dash(delta: float, grounded: bool) -> void:
	dash_timer = maxf(dash_timer - delta, 0.0)
	player.velocity.x = dash_direction.x * dash_speed * speed_multiplier
	player.velocity.z = dash_direction.z * dash_speed * speed_multiplier
	player.velocity.y = -0.5 if grounded else 0.0


func get_wall_normal() -> Vector3:
	var right: Vector3 = camera_pivot.global_transform.basis.x
	right.y = 0.0
	for detector: RayCast3D in [wall_detector_left, wall_detector_right]:
		var side: float = -1.0 if detector == wall_detector_left else 1.0
		detector.enabled = true
		detector.exclude_parent = true
		detector.target_position = detector.to_local(detector.global_position + right.normalized() * wall_detect_distance * side)
		detector.force_raycast_update()
		if detector.is_colliding():
			var normal: Vector3 = detector.get_collision_normal()
			if is_valid_wall(normal) and _wall_has_required_height(normal):
				normal.y = 0.0
				return normal.normalized()
	if player.is_on_wall():
		var contact_normal: Vector3 = player.get_wall_normal()
		if is_valid_wall(contact_normal) and _wall_has_required_height(contact_normal):
			contact_normal.y = 0.0
			return contact_normal.normalized()
	return Vector3.ZERO


func _wall_has_required_height(normal: Vector3) -> bool:
	var start: Vector3 = player.global_position + Vector3.UP * wall_validation_height
	var query := PhysicsRayQueryParameters3D.create(start, start - normal.normalized() * (wall_detect_distance + 0.2), collision_mask)
	query.exclude = [player.get_rid()]
	return not player.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func is_valid_wall(normal: Vector3) -> bool:
	if absf(normal.y) > 0.25 or normal.length_squared() < 0.01:
		return false
	return last_wall_jump_normal == Vector3.ZERO or normal.dot(last_wall_jump_normal) <= 0.9


func evaluate_wall_activation(direction: Vector3, wall_normal: Vector3, elapsed_air_time: float, velocity: Vector3) -> MovementState:
	wall_rejection_reason = ""
	if wall_normal == Vector3.ZERO:
		wall_rejection_reason = "no valid full-height wall"
		return MovementState.AIRBORNE
	if elapsed_air_time < minimum_wall_air_time:
		wall_rejection_reason = "minimum air time"
		return MovementState.AIRBORNE
	if direction.length_squared() < 0.01:
		wall_rejection_reason = "no movement input"
		return MovementState.AIRBORNE
	if direction.dot(wall_normal) > 0.15:
		wall_rejection_reason = "moving away from wall"
		return MovementState.AIRBORNE
	var tangent_input: float = direction.slide(wall_normal).length()
	var horizontal_speed: float = Vector2(velocity.x, velocity.z).length()
	if tangent_input >= minimum_wall_parallel_input and horizontal_speed >= minimum_wallrun_speed:
		return MovementState.WALLRUN
	if velocity.y <= wallride_max_vertical_speed and direction.dot(wall_normal) < -0.2:
		return MovementState.WALLRIDE
	wall_rejection_reason = "insufficient parallel speed or still ascending"
	return MovementState.AIRBORNE


func try_wall_movement(direction: Vector3, wall_normal: Vector3, delta: float) -> bool:
	if wall_time_left <= 0.0:
		wall_rejection_reason = "wall duration exhausted"
		return false
	var activation: MovementState = evaluate_wall_activation(direction, wall_normal, air_time, player.velocity)
	if activation not in [MovementState.WALLRUN, MovementState.WALLRIDE]:
		return false
	wall_time_left = maxf(wall_time_left - delta, 0.0)
	current_state = activation
	if activation == MovementState.WALLRUN:
		var tangent: Vector3 = direction.slide(wall_normal).normalized()
		var carried_speed: float = maxf(wall_run_speed * speed_multiplier, Vector3(player.velocity.x, 0.0, player.velocity.z).dot(tangent))
		var wall_velocity: Vector3 = tangent * carried_speed - wall_normal * wall_adhesion
		player.velocity.x = wall_velocity.x
		player.velocity.z = wall_velocity.z
		player.velocity.y = maxf(player.velocity.y, -wall_run_fall_speed)
	else:
		player.velocity.x = -wall_normal.x * wall_adhesion
		player.velocity.z = -wall_normal.z * wall_adhesion
		player.velocity.y = maxf(player.velocity.y, -wall_ride_fall_speed)
	return true


func _can_walljump(direction: Vector3, normal: Vector3) -> bool:
	return air_time >= minimum_wall_air_time and direction.dot(normal) <= 0.15


func start_wall_jump(wall_normal: Vector3) -> void:
	slide_timer = 0.0
	var tangent_velocity: Vector3 = Vector3(player.velocity.x, 0.0, player.velocity.z).slide(wall_normal)
	var launch_velocity: Vector3 = tangent_velocity * 0.75 + wall_normal * wall_jump_push
	player.velocity = Vector3(launch_velocity.x, wall_jump_force * sqrt(jump_height_multiplier), launch_velocity.z)
	jumps_used = 1
	wall_time_left = wall_run_duration
	wall_jump_lock = wall_jump_lock_duration
	last_wall_jump_normal = wall_normal
	current_state = MovementState.WALLJUMP


func _try_start_vault(direction: Vector3) -> bool:
	var result: Dictionary = _find_ledge(direction, vault_detection_distance, vault_min_height, vault_max_height, vault_forward_distance)
	detected_vault_height = float(result.get("height", -1.0))
	if result.is_empty():
		traversal_rejection_reason = "no valid vault obstacle"
		return false
	_start_special(MovementState.VAULT, result["target"], direction, vault_duration)
	return true


func _try_start_mantle(direction: Vector3) -> bool:
	var result: Dictionary = _find_ledge(direction, mantle_detection_distance, mantle_min_height, mantle_max_height, 1.0)
	detected_mantle_height = float(result.get("height", -1.0))
	if result.is_empty():
		traversal_rejection_reason = "no valid mantle ledge"
		return false
	_start_special(MovementState.MANTLE, result["target"], direction, mantle_duration)
	return true


func _find_ledge(direction: Vector3, distance: float, min_height: float, max_height: float, forward_clearance: float) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var foot_y: float = player.global_position.y - 0.5
	var front_start: Vector3 = player.global_position
	var front_query := PhysicsRayQueryParameters3D.create(front_start, front_start + direction * distance, collision_mask)
	front_query.exclude = [player.get_rid()]
	var front_hit: Dictionary = space.intersect_ray(front_query)
	if front_hit.is_empty() or absf((front_hit["normal"] as Vector3).y) > 0.3:
		return {}
	var beyond: Vector3 = front_hit["position"] + direction * forward_clearance
	var top_query := PhysicsRayQueryParameters3D.create(beyond + Vector3.UP * (max_height + 0.6), beyond + Vector3.DOWN * 0.2, collision_mask)
	top_query.exclude = [player.get_rid()]
	var top_hit: Dictionary = space.intersect_ray(top_query)
	if top_hit.is_empty() or float((top_hit["normal"] as Vector3).y) < 0.75:
		return {}
	var height: float = float((top_hit["position"] as Vector3).y) - foot_y
	if height < min_height or height > max_height:
		return {}
	var target: Vector3 = top_hit["position"] + Vector3.UP * 0.56
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.9, 1.0, 0.9)
	var shape_query := PhysicsShapeQueryParameters3D.new()
	shape_query.shape = shape
	shape_query.collision_mask = collision_mask
	shape_query.exclude = [player.get_rid()]
	shape_query.transform = Transform3D(Basis.IDENTITY, target)
	if not space.intersect_shape(shape_query, 1).is_empty():
		return {}
	return {"target": target, "height": height}


func _start_special(state: MovementState, target: Vector3, direction: Vector3, duration: float) -> void:
	current_state = state
	special_timer = 0.0
	var current_speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	var speed_scale: float = clampf(current_speed / maxf(walk_speed * speed_multiplier, 0.1), 0.75, 1.8)
	special_duration = duration / speed_scale
	special_start = player.global_position
	special_target = target
	special_forward = direction.normalized()
	dash_timer = 0.0
	slide_timer = 0.0
	traversal_rejection_reason = "active"


func _handle_special_traversal(delta: float) -> void:
	special_timer += delta
	var progress: float = clampf(special_timer / maxf(special_duration, 0.01), 0.0, 1.0)
	var desired: Vector3
	if current_state == MovementState.VAULT:
		desired = special_start.lerp(special_target, progress) + Vector3.UP * sin(progress * PI) * vault_arc_height
	else:
		var vertical_target := Vector3(special_start.x, special_target.y, special_start.z)
		desired = special_start.lerp(vertical_target, minf(progress * 2.0, 1.0)) if progress < 0.5 else vertical_target.lerp(special_target, (progress - 0.5) * 2.0)
	player.velocity = (desired - player.global_position) / maxf(delta, 0.001)
	if special_timer >= special_duration or (player.is_on_wall() and progress > 0.55):
		var preserved: float = maxf(Vector2(player.velocity.x, player.velocity.z).length(), walk_speed * speed_multiplier)
		player.velocity = special_forward * preserved
		current_state = MovementState.AIRBORNE
		special_timer = 0.0


func _get_default_state(grounded: bool) -> MovementState:
	if not grounded:
		return MovementState.AIRBORNE
	return MovementState.SPRINT if Input.is_action_pressed("sprint") else MovementState.GROUNDED


func cancel_actions() -> void:
	dash_timer = 0.0
	slide_timer = 0.0
	special_timer = 0.0
	wall_jump_lock = 0.0
	gliding = false
	current_state = MovementState.AIRBORNE


func apply_knockback(force: Vector3) -> void:
	player.velocity += force * knockback_multiplier


func reset_for_run() -> void:
	cancel_actions()
	jumps_used = 0
	air_dashes_used = 0
	air_time = 0.0
	coyote_timer = 0.0
	jump_buffer_timer = 0.0
	dash_cooldown_timer = 0.0
	wall_time_left = wall_run_duration
	last_wall_jump_normal = Vector3.ZERO
	detected_wall_normal = Vector3.ZERO
	wall_rejection_reason = "reset"
	traversal_rejection_reason = "reset"
	gliding = false
	glide_remaining = glide_max_duration + glide_bonus_duration
	glide_state_changed.emit(glide_remaining, glide_max_duration + glide_bonus_duration, false)


func configure_glide(enabled: bool) -> void:
	glide_enabled = enabled
	gliding = false
	glide_remaining = glide_max_duration + glide_bonus_duration
	glide_state_changed.emit(glide_remaining, glide_max_duration + glide_bonus_duration, false)


func report_speed() -> void:
	var actual_velocity: Vector3 = player.get_real_velocity()
	EventBus.player_speed_changed.emit(Vector2(actual_velocity.x, actual_velocity.z).length())


func get_state_name() -> String:
	return MovementState.keys()[current_state]


func get_debug_data() -> Dictionary:
	return {"state": get_state_name(), "vertical_speed": player.velocity.y, "air_time": air_time, "wall_normal": detected_wall_normal, "wall_rejection": wall_rejection_reason, "wall_lock": wall_jump_lock, "vault_height": detected_vault_height, "mantle_height": detected_mantle_height, "traversal_rejection": traversal_rejection_reason}
