
extends Node

@export_group("Movement")
@export var walk_speed: float = 7.0
@export var sprint_speed: float = 11.0
@export var acceleration: float = 35.0
@export var deceleration: float = 25.0
@export var air_acceleration: float = 12.0
@export var speed_multiplier: float = 1.0

@export_group("Jump")
@export var gravity: float = 22.0
@export var jump_force: float = 9.0
@export var double_jump_force: float = 8.5
@export var max_jumps: int = 2

@export_group("Slide")
@export var slide_speed: float = 16.0
@export var slide_duration: float = 0.65
@export var slide_friction: float = 8.0

var jumps_used: int = 0
var slide_timer: float = 0.0
var slide_direction: Vector3 = Vector3.ZERO
var current_slide_speed: float = 0.0

@onready var player: CharacterBody3D = get_parent()
@onready var camera_pivot: Node3D = player.get_node("CameraPivot")


@export_group("Movement Assistance")
@export var coyote_time: float = 0.30
@export var jump_buffer_time: float = 0.15

var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0


@export_group("Dash")
@export var dash_speed: float = 28.0
@export var dash_duration: float = 0.22
@export var dash_cooldown: float = 0.8
@export var max_air_dashes: int = 1

var dash_timer: float = 0.0
var dash_cooldown_timer: float = 0.0
var dash_direction: Vector3 = Vector3.ZERO
var air_dashes_used: int = 0


@export_group("Wall Movement")
@export var wall_run_speed: float = 14.0
@export var wall_run_duration: float = 1.8
@export var wall_run_fall_speed: float = 1.2
@export var wall_ride_fall_speed: float = 3.5
@export var wall_detect_distance: float = 1.0
@export var wall_adhesion: float = 2.0
@export var wall_jump_force: float = 9.5
@export var wall_jump_push: float = 8.0
@export var wall_jump_lock_duration: float = 0.22

var wall_time_left: float = 0.0
var wall_jump_lock: float = 0.0
var last_wall_jump_normal: Vector3 = Vector3.ZERO

@onready var wall_detector_left: RayCast3D = $"../WallDetectorLeft"
@onready var wall_detector_right: RayCast3D = $"../WallDetectorRight"




func _physics_process(delta: float) -> void:

	var grounded: bool = player.is_on_floor()
	var direction: Vector3 = get_move_direction()

	# Timer aktualisieren
	dash_cooldown_timer = maxf(dash_cooldown_timer - delta, 0.0)
	wall_jump_lock = maxf(wall_jump_lock - delta, 0.0)
	jump_buffer_timer = maxf(jump_buffer_timer - delta, 0.0)

	# Boden und Gravitation
	if grounded:

		coyote_timer = coyote_time

		jumps_used = 0
		air_dashes_used = 0

		wall_time_left = wall_run_duration
		last_wall_jump_normal = Vector3.ZERO
		wall_jump_lock = 0.0

		player.velocity.y = -0.5

	else:

		coyote_timer = maxf(coyote_timer - delta, 0.0)
		player.velocity.y -= gravity * delta

	# Eingaben
	var slide_pressed: bool = Input.is_action_just_pressed("slide", true)

	var jump_pressed: bool = (
		Input.is_action_just_pressed("jump")
		or slide_pressed
	)

	var wants_slide: bool = (
		slide_pressed
		and grounded
		and direction.length() > 0.1
		and slide_timer <= 0.0
	)

	# Sprung zwischenspeichern
	if jump_pressed and not wants_slide:
		jump_buffer_timer = jump_buffer_time

	# Dash starten
	if Input.is_action_just_pressed("dash"):
		if can_dash(grounded):
			start_dash(direction, grounded)

	# Dash hat hoechste Prioritaet
	if dash_timer > 0.0:

		handle_dash(delta, grounded)
		player.move_and_slide()
		report_speed()

		return

	# Wandkontakt
	var wall_normal: Vector3 = Vector3.ZERO

	if not grounded and wall_jump_lock <= 0.0:
		wall_normal = get_wall_normal()

	# Slide starten
	if wants_slide:

		start_slide(direction)
		jump_buffer_timer = 0.0

	# Gespeicherten Sprung verarbeiten
	var jumped: bool = false

	if jump_buffer_timer > 0.0 and slide_timer <= 0.0 and wall_jump_lock <= 0.0:

		# Walljump hat in der Luft Vorrang
		if not grounded and wall_normal != Vector3.ZERO:

			start_wall_jump(wall_normal)

			coyote_timer = 0.0
			jump_buffer_timer = 0.0

			jumped = true

		# Normaler Sprung oder Luftsprung
		elif handle_jump(grounded):

			jump_buffer_timer = 0.0
			jumped = true

	# Bewegungszustand verarbeiten
	if slide_timer > 0.0:

		handle_slide(delta)

	elif wall_jump_lock > 0.0:

		# Walljump-Impuls kurz beibehalten
		pass

	elif not grounded and not jumped and try_wall_movement(
		direction, wall_normal, delta
	):

		pass

	else:

		handle_movement(direction, grounded, delta)

	player.move_and_slide()

	report_speed()


# =========================
# KAMERAABHAENGIGE RICHTUNG
# =========================

func get_move_direction() -> Vector3:

	var input_vector: Vector2 = Input.get_vector(
		"move_left",
		"move_right",
		"move_forward",
		"move_backward"
	)

	var forward: Vector3 = -camera_pivot.global_transform.basis.z
	var right: Vector3 = camera_pivot.global_transform.basis.x

	forward.y = 0.0
	right.y = 0.0

	forward = forward.normalized()
	right = right.normalized()

	return (
		right * input_vector.x
		- forward * input_vector.y
	)


# =========================
# LAUFEN UND SPRINTEN
# =========================

func handle_movement(
	direction: Vector3,
	grounded: bool,
	delta: float
) -> void:

	var target_speed: float = walk_speed

	if Input.is_action_pressed("sprint"):
		target_speed = sprint_speed

	target_speed *= speed_multiplier

	var target_velocity: Vector3 = direction * target_speed

	var horizontal_velocity: Vector3 = Vector3(
		player.velocity.x,
		0.0,
		player.velocity.z
	)

	var rate: float = acceleration

	if not grounded:
		rate = air_acceleration
	elif direction.length() < 0.01:
		rate = deceleration

	horizontal_velocity = horizontal_velocity.move_toward(
		target_velocity,
		rate * delta
	)

	player.velocity.x = horizontal_velocity.x
	player.velocity.z = horizontal_velocity.z


# =========================
# SPRINGEN UND DOPPELSPRUNG
# =========================


func handle_jump(grounded: bool) -> bool:

	# Normaler Sprung oder Coyote Jump
	if grounded or coyote_timer > 0.0:

		player.velocity.y = jump_force
		jumps_used = 1

		coyote_timer = 0.0

		return true

	# Luftsprung
	jumps_used = maxi(jumps_used, 1)

	if jumps_used < max_jumps:

		player.velocity.y = double_jump_force
		jumps_used += 1

		coyote_timer = 0.0

		return true

	return false


# =========================
# SLIDE
# =========================

func start_slide(direction: Vector3) -> void:

	slide_direction = direction.normalized()
	slide_timer = slide_duration

	var horizontal_speed: float = Vector2(
		player.velocity.x,
		player.velocity.z
	).length()

	current_slide_speed = maxf(
		horizontal_speed,
		slide_speed * speed_multiplier
	)


func handle_slide(delta: float) -> void:

	slide_timer = maxf(slide_timer - delta, 0.0)

	current_slide_speed = move_toward(
		current_slide_speed,
		0.0,
		slide_friction * delta
	)

	player.velocity.x = slide_direction.x * current_slide_speed
	player.velocity.z = slide_direction.z * current_slide_speed

	if not player.is_on_floor():
		slide_timer = 0.0


# =========================
# DASH UND AIR DASH
# =========================

func can_dash(grounded: bool) -> bool:

	if dash_timer > 0.0:
		return false

	if dash_cooldown_timer > 0.0:
		return false

	if not grounded:
		return air_dashes_used < max_air_dashes

	return true


func start_dash(
	direction: Vector3,
	grounded: bool
) -> void:

	# Blickrichtung verwenden, wenn kein WASD gedrueckt wird
	if direction.length() < 0.1:
		direction = -camera_pivot.global_transform.basis.z
		direction.y = 0.0

	dash_direction = direction.normalized()

	dash_timer = dash_duration
	dash_cooldown_timer = dash_cooldown

	# Slide abbrechen
	slide_timer = 0.0

	# Vertikale Bewegung stoppen
	player.velocity.y = 0.0

	if not grounded:
		air_dashes_used += 1


func handle_dash(
	delta: float,
	grounded: bool
) -> void:

	dash_timer = maxf(dash_timer - delta, 0.0)

	var current_dash_speed: float = (
		dash_speed * speed_multiplier
	)

	player.velocity.x = dash_direction.x * current_dash_speed
	player.velocity.z = dash_direction.z * current_dash_speed

	if grounded:
		player.velocity.y = -0.5
	else:
		player.velocity.y = 0.0


# =========================
# SPEED EVENT
# =========================

func report_speed() -> void:

	var actual_velocity: Vector3 = player.get_real_velocity()

	var current_speed: float = Vector2(
		actual_velocity.x,
		actual_velocity.z
	).length()

	EventBus.player_speed_changed.emit(current_speed)


# =========================
# WANDERKENNUNG
# =========================

func get_wall_normal() -> Vector3:

	var right: Vector3 = camera_pivot.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()

	var left_target: Vector3 = (
		wall_detector_left.global_position
		- right * wall_detect_distance
	)

	var right_target: Vector3 = (
		wall_detector_right.global_position
		+ right * wall_detect_distance
	)

	wall_detector_left.enabled = true
	wall_detector_right.enabled = true

	wall_detector_left.exclude_parent = true
	wall_detector_right.exclude_parent = true

	wall_detector_left.target_position = (
		wall_detector_left.to_local(left_target)
	)

	wall_detector_right.target_position = (
		wall_detector_right.to_local(right_target)
	)

	wall_detector_left.force_raycast_update()
	wall_detector_right.force_raycast_update()

	var detectors: Array[RayCast3D] = [
		wall_detector_left,
		wall_detector_right
	]

	for detector in detectors:

		if detector.is_colliding():

			var normal: Vector3 = (
				detector.get_collision_normal()
			)

			if is_valid_wall(normal):
				normal.y = 0.0
				return normal.normalized()

	# Zusaetzliche Erkennung bei direktem Wandkontakt
	if player.is_on_wall():

		var normal: Vector3 = player.get_wall_normal()

		if is_valid_wall(normal):
			normal.y = 0.0
			return normal.normalized()

	return Vector3.ZERO


func is_valid_wall(normal: Vector3) -> bool:

	# Boden und Decke ausschliessen
	if absf(normal.y) > 0.25:
		return false

	if normal.length_squared() < 0.01:
		return false

	# Dieselbe Wand nicht sofort erneut benutzen
	if last_wall_jump_normal != Vector3.ZERO:
		if normal.dot(last_wall_jump_normal) > 0.9:
			return false

	return true


# =========================
# WALLRUN UND WALLRIDE
# =========================

func try_wall_movement(
	direction: Vector3,
	wall_normal: Vector3,
	delta: float
) -> bool:

	if wall_normal == Vector3.ZERO:
		return false

	if wall_time_left <= 0.0:
		return false

	if direction.length_squared() < 0.01:
		return false

	# Spieler bewegt sich bewusst von der Wand weg
	if direction.dot(wall_normal) > 0.25:
		return false

	wall_time_left = maxf(
		wall_time_left - delta, 0.0
	)

	var tangent: Vector3 = direction.slide(wall_normal)
	tangent.y = 0.0

	# WALLRIDE:
	# Kontrolliert an der Wand heruntergleiten
	if tangent.length() < 0.25:

		player.velocity.x = -wall_normal.x * wall_adhesion
		player.velocity.z = -wall_normal.z * wall_adhesion

		player.velocity.y = clampf(
			player.velocity.y,
			-wall_ride_fall_speed,
			3.0
		)

		return true

	# WALLRUN:
	# Entlang der Wand laufen
	tangent = tangent.normalized()

	var current_speed: float = maxf(
		wall_run_speed * speed_multiplier,
		player.velocity.dot(tangent)
	)

	var wall_velocity: Vector3 = (
		tangent * current_speed
		- wall_normal * wall_adhesion
	)

	player.velocity.x = wall_velocity.x
	player.velocity.z = wall_velocity.z

	# Fallgeschwindigkeit stark reduzieren
	player.velocity.y = clampf(
		player.velocity.y,
		-wall_run_fall_speed,
		2.5
	)

	return true


# =========================
# WALLJUMP
# =========================

func start_wall_jump(wall_normal: Vector3) -> void:

	slide_timer = 0.0

	var horizontal_velocity: Vector3 = Vector3(
		player.velocity.x,
		0.0,
		player.velocity.z
	)

	var tangent_velocity: Vector3 = (
		horizontal_velocity.slide(wall_normal)
	)

	# Geschwindigkeit entlang der Wand mitnehmen
	var launch_velocity: Vector3 = (
		tangent_velocity * 0.75
		+ wall_normal * wall_jump_push
	)

	player.velocity.x = launch_velocity.x
	player.velocity.z = launch_velocity.z
	player.velocity.y = wall_jump_force

	# Einen weiteren Luftsprung ermoeglichen
	jumps_used = 1

	wall_time_left = wall_run_duration
	wall_jump_lock = wall_jump_lock_duration

	last_wall_jump_normal = wall_normal
