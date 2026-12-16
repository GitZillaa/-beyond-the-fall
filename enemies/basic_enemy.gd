class_name BasicEnemy
extends CharacterBody3D

@export var enemy_data: EnemyData = preload("res://resources/enemies/grunt.tres")
@export var gravity: float = 22.0
@export var flash_duration: float = 0.1
@export var knockback_force: float = 6.0
@export var knockback_decay: float = 25.0
@export var max_active_xp_pickups: int = 250
@export var target: CharacterBody3D

static var material_cache: Dictionary = {}
static var shared_flash_material: StandardMaterial3D
const MAX_ACTIVE_ENEMY_PROJECTILES: int = 80
const ENEMY_PROJECTILE_SCRIPT: Script = preload("res://enemies/enemy_projectile.gd")

var movement_speed: float = 4.5
var acceleration: float = 15.0
var contact_damage: float = 10.0
var attack_cooldown: float = 1.0
var xp_reward: int = 5
var knockback_resistance: float = 0.0
var is_elite: bool = false
var attack_timer: float = 0.0
var flash_timer: float = 0.0
var knockback_velocity: Vector3 = Vector3.ZERO
var behavior: EnemyBehavior
var target_health: HealthComponent
var original_material: Material
var pending_difficulty: Dictionary = {}
var pending_elite_profile: DifficultyProfile
var world_invalid_time: float = 0.0
var navigation_refresh_timer: float = 0.0
var navigation_waypoint: Vector3 = Vector3.ZERO
var world_navigation: WorldNavigationService
var jump_cooldown_remaining: float = 0.0
var navigation_failures: int = 0
var detected_ledge: bool = false
var behavior_state: StringName = &"chase"
var next_traversal: StringName = &"walk"
var flight_retreat_timer: float = 0.0
var planned_route := PackedInt32Array()
var next_platform: int = -1
var jump_in_progress: bool = false
var jump_direction: Vector3 = Vector3.ZERO
var planned_jump_target: Vector3 = Vector3.ZERO
var jump_elapsed: float = 0.0
var jump_rejection_reason: String = "none"
var failed_jump_attempts: int = 0
var progress_timer: float = 0.0
var last_progress_position: Vector3 = Vector3.ZERO
var last_target_distance: float = INF
var stationary_duration: float = 0.0
var edge_wait_duration: float = 0.0
var recovery_direction: Vector3 = Vector3.ZERO
var recovery_timer: float = 0.0
var avoided_edge: String = ""
var avoided_edge_timer: float = 0.0
var step_cooldown_remaining: float = 0.0

@onready var health: HealthComponent = $HealthComponent
@onready var enemy_mesh: MeshInstance3D = $MeshInstance3D
@onready var grunt_visual: KayKitCharacterVisual = $GruntVisual
@onready var status_effects: StatusEffectController = $StatusEffectController


func configure(
	definition: EnemyData,
	difficulty_values: Dictionary,
	elite: bool,
	elite_profile: DifficultyProfile
) -> void:
	enemy_data = definition
	pending_difficulty = difficulty_values.duplicate()
	is_elite = elite
	pending_elite_profile = elite_profile


func _ready() -> void:
	add_to_group("enemies")
	health.died.connect(_on_died)
	health.damaged.connect(_on_damaged)
	_apply_definition()
	up_direction = Vector3.UP
	floor_max_angle = deg_to_rad(enemy_data.maximum_safe_slope_degrees)
	floor_snap_length = clampf(enemy_data.maximum_step_height + 0.2, 0.35, 1.25)
	floor_constant_speed = true
	floor_stop_on_slope = true
	safe_margin = 0.03
	if not is_instance_valid(target):
		target = get_tree().current_scene.get_node_or_null("Entities/Player") as CharacterBody3D
	if is_instance_valid(target):
		target_health = target.get_node_or_null("HealthComponent") as HealthComponent
	world_navigation = get_tree().current_scene.get_node_or_null("World/WorldNavigation") as WorldNavigationService
	navigation_refresh_timer = float(get_instance_id() % 35) / 100.0
	last_progress_position = global_position
	var uses_rogue_model: bool = enemy_data.id == &"grunt"
	grunt_visual.set_active(uses_rogue_model)
	enemy_mesh.visible = not uses_rogue_model


func _physics_process(delta: float) -> void:
	if health.is_dead:
		return
	attack_timer = maxf(attack_timer - delta, 0.0)
	jump_cooldown_remaining = maxf(jump_cooldown_remaining - delta, 0.0)
	step_cooldown_remaining = maxf(step_cooldown_remaining - delta, 0.0)
	flight_retreat_timer = maxf(flight_retreat_timer - delta, 0.0)
	recovery_timer = maxf(recovery_timer - delta, 0.0)
	avoided_edge_timer = maxf(avoided_edge_timer - delta, 0.0)
	if avoided_edge_timer <= 0.0:
		avoided_edge = ""
	_update_hit_flash(delta)
	if enemy_data.can_fly:
		_update_flight(delta)
		return
	if is_on_floor():
		velocity.y = -0.5
		if jump_in_progress and jump_elapsed > 0.12:
			jump_in_progress = false
			jump_elapsed = 0.0
			behavior_state = &"chase"
	else:
		velocity.y -= gravity * delta
	if jump_in_progress:
		jump_elapsed += delta
		velocity.x = jump_direction.x * _current_movement_speed()
		velocity.z = jump_direction.z * _current_movement_speed()
		move_and_slide()
		_handle_contact_damage()
		return
	var direction := Vector3.ZERO
	if is_instance_valid(target) and is_instance_valid(target_health) and not target_health.is_dead:
		navigation_refresh_timer -= delta
		if navigation_refresh_timer <= 0.0:
			var interval: float = 0.35 if global_position.distance_to(target.global_position) < 60.0 else 0.9
			navigation_refresh_timer = interval
			if world_navigation != null:
				planned_route = world_navigation.get_route_modules(global_position, target.global_position, enemy_data, avoided_edge)
				navigation_waypoint = world_navigation.get_next_waypoint(global_position, target.global_position, enemy_data, avoided_edge)
				next_traversal = world_navigation.get_next_traversal(global_position, target.global_position, enemy_data, avoided_edge)
				next_platform = planned_route[1] if planned_route.size() > 1 else (planned_route[0] if not planned_route.is_empty() else -1)
			else:
				navigation_waypoint = target.global_position
		direction = (recovery_direction if recovery_timer > 0.0 else navigation_waypoint - global_position)
		direction.y = 0.0
		direction = direction.normalized()
	if behavior != null:
		behavior.update(self, delta, direction)
	detected_ledge = not _has_safe_ground_ahead(direction)
	if detected_ledge and knockback_velocity.length() <= 0.1:
		edge_wait_duration += delta
		var jump_plan: Dictionary = _find_dynamic_jump(direction)
		if not jump_plan.is_empty():
			_start_planned_jump(jump_plan)
		elif _select_local_detour(direction):
			direction = recovery_direction
		else:
			direction = Vector3.ZERO
			behavior_state = &"edge_wait"
			jump_rejection_reason = "no reachable landing or safe detour"
			navigation_failures += 1
	elif is_on_wall() and knockback_velocity.length() <= 0.1:
		var obstacle: Object = _get_forward_obstacle(direction)
		if obstacle is BasicEnemy:
			_select_local_detour(direction)
			direction = recovery_direction if recovery_timer > 0.0 else Vector3.ZERO
		elif not _try_step_up(direction):
			var obstacle_jump: Dictionary = _find_dynamic_jump(direction)
			if not obstacle_jump.is_empty():
				_start_planned_jump(obstacle_jump)
	else:
		edge_wait_duration = 0.0
		behavior_state = &"chase"
	_update_stuck_detection(delta)
	var desired_velocity := direction * _current_movement_speed()
	velocity.x = move_toward(velocity.x, desired_velocity.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, desired_velocity.z, acceleration * delta)
	if knockback_velocity.length() > 0.1:
		velocity.x = knockback_velocity.x
		velocity.z = knockback_velocity.z
		knockback_velocity = knockback_velocity.move_toward(Vector3.ZERO, knockback_decay * delta)
	else:
		knockback_velocity = Vector3.ZERO
	move_and_slide()
	_handle_contact_damage()


func _has_safe_ground_ahead(direction: Vector3) -> bool:
	if not is_on_floor() or direction.length_squared() < 0.01:
		return true
	var radius: float = maxf(enemy_data.size * 0.5, 0.4)
	var ahead: Vector3 = global_position + direction.normalized() * (radius + 0.55) + Vector3.UP * 0.4
	var query := PhysicsRayQueryParameters3D.create(ahead, ahead + Vector3.DOWN * (enemy_data.maximum_safe_fall_height + 0.8), 1)
	query.exclude = [get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and float((hit["normal"] as Vector3).y) >= cos(deg_to_rad(enemy_data.maximum_safe_slope_degrees))


func _get_forward_obstacle(direction: Vector3) -> Object:
	if direction.length_squared() < 0.01:
		return null
	var radius: float = maxf(enemy_data.size * 0.45, 0.35)
	var start: Vector3 = global_position + Vector3.UP * 0.15
	var query := PhysicsRayQueryParameters3D.create(start, start + direction.normalized() * (radius + 0.55), 1)
	query.exclude = [get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return hit.get("collider")


func _try_step_up(direction: Vector3) -> bool:
	if step_cooldown_remaining > 0.0 or not is_on_floor() or direction.length_squared() < 0.01:
		return false
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var forward: Vector3 = direction.normalized()
	var foot_y: float = global_position.y - enemy_data.size * 0.5
	var distance: float = maxf(enemy_data.size * 0.5 + 0.35, 0.75)
	var low_start := Vector3(global_position.x, foot_y + 0.08, global_position.z)
	var low_query := PhysicsRayQueryParameters3D.create(low_start, low_start + forward * distance, 1)
	low_query.exclude = [get_rid()]
	var low_hit: Dictionary = space.intersect_ray(low_query)
	if low_hit.is_empty() or low_hit["collider"] is BasicEnemy:
		return false
	var high_start: Vector3 = low_start + Vector3.UP * (enemy_data.maximum_step_height + 0.15)
	var high_query := PhysicsRayQueryParameters3D.create(high_start, high_start + forward * distance, 1)
	high_query.exclude = [get_rid()]
	if not space.intersect_ray(high_query).is_empty():
		return false
	var top_start: Vector3 = low_start + forward * distance + Vector3.UP * (enemy_data.maximum_step_height + 0.3)
	var top_query := PhysicsRayQueryParameters3D.create(top_start, top_start + Vector3.DOWN * (enemy_data.maximum_step_height + 0.45), 1)
	top_query.exclude = [get_rid()]
	var top_hit: Dictionary = space.intersect_ray(top_query)
	if top_hit.is_empty() or float((top_hit["normal"] as Vector3).y) < cos(floor_max_angle):
		return false
	var rise: float = float((top_hit["position"] as Vector3).y) - foot_y
	if rise <= 0.015 or rise > enemy_data.maximum_step_height:
		return false
	velocity.y = sqrt(2.0 * gravity * (rise + 0.04))
	velocity.x = forward.x * _current_movement_speed()
	velocity.z = forward.z * _current_movement_speed()
	step_cooldown_remaining = 0.5
	behavior_state = &"step_up"
	return true


func _find_dynamic_jump(preferred_direction: Vector3) -> Dictionary:
	jump_rejection_reason = ""
	if not enemy_data.can_jump_obstacles or not enemy_data.can_cross_gaps:
		jump_rejection_reason = "profile forbids gap jumps"
		return {}
	if jump_cooldown_remaining > 0.0 or not is_on_floor() or preferred_direction.length_squared() < 0.01:
		jump_rejection_reason = "cooldown, airborne, or missing direction"
		return {}
	var best: Dictionary = {}
	var best_score: float = INF
	for angle: float in [0.0, -30.0, 30.0, -60.0, 60.0, -90.0, 90.0]:
		var candidate_direction: Vector3 = preferred_direction.rotated(Vector3.UP, deg_to_rad(angle)).normalized()
		for distance_scale: float in [1.0, 0.82, 0.64]:
			var distance: float = enemy_data.maximum_jump_distance * distance_scale
			var plan: Dictionary = _evaluate_jump_candidate(candidate_direction, distance)
			if plan.is_empty():
				continue
			var landing: Vector3 = plan["landing"]
			var score: float = landing.distance_to(navigation_waypoint) + absf(angle) * 0.025
			if score < best_score:
				best_score = score
				best = plan
	if best.is_empty():
		failed_jump_attempts += 1
		jump_rejection_reason = "no clear ballistic arc and landing surface"
	return best


func _evaluate_jump_candidate(direction: Vector3, distance: float) -> Dictionary:
	if distance < maxf(enemy_data.size * 0.75, 0.65):
		return {}
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var probe_top: Vector3 = global_position + direction * distance + Vector3.UP * (enemy_data.maximum_jump_height + 0.6)
	var ground_query := PhysicsRayQueryParameters3D.create(probe_top, probe_top + Vector3.DOWN * (enemy_data.maximum_jump_height + enemy_data.maximum_safe_fall_height + 1.2), 1)
	ground_query.exclude = [get_rid()]
	var hit: Dictionary = space.intersect_ray(ground_query)
	if hit.is_empty() or float((hit["normal"] as Vector3).y) < 0.7:
		return {}
	var landing: Vector3 = hit["position"]
	var height_delta: float = landing.y - (global_position.y - enemy_data.size * 0.5)
	if height_delta > enemy_data.maximum_jump_height or height_delta < -enemy_data.maximum_safe_fall_height:
		return {}
	var landing_radius: float = maxf(enemy_data.size * 0.45, 0.35)
	var lateral: Vector3 = direction.cross(Vector3.UP).normalized() * (landing_radius + 0.15)
	for sample_offset: Vector3 in [lateral, -lateral]:
		var support_query := PhysicsRayQueryParameters3D.create(landing + sample_offset + Vector3.UP * 0.5, landing + sample_offset + Vector3.DOWN * 0.7, 1)
		support_query.exclude = [get_rid()]
		if space.intersect_ray(support_query).is_empty():
			return {}
	var travel_time: float = distance / maxf(movement_speed, 0.5)
	var vertical_speed: float = (height_delta + 0.5 * gravity * travel_time * travel_time) / travel_time
	var apex_rise: float = vertical_speed * vertical_speed / (2.0 * gravity)
	if vertical_speed <= 0.0 or apex_rise > enemy_data.maximum_jump_height + 0.35:
		return {}
	var previous: Vector3 = global_position + Vector3.UP * 0.35
	for step: int in range(1, 7):
		var time: float = travel_time * step / 6.0
		var point: Vector3 = global_position + direction * movement_speed * time + Vector3.UP * (vertical_speed * time - 0.5 * gravity * time * time + 0.35)
		var arc_query := PhysicsRayQueryParameters3D.create(previous, point, 1)
		arc_query.exclude = [get_rid()]
		if not space.intersect_ray(arc_query).is_empty() and step < 6:
			return {}
		previous = point
	var clearance_shape := SphereShape3D.new()
	clearance_shape.radius = landing_radius
	var clearance := PhysicsShapeQueryParameters3D.new()
	clearance.shape = clearance_shape
	clearance.collision_mask = 1
	clearance.exclude = [get_rid()]
	clearance.transform = Transform3D(Basis.IDENTITY, landing + Vector3.UP * (landing_radius + 0.1))
	if not space.intersect_shape(clearance, 1).is_empty():
		return {}
	return {"landing": landing, "direction": direction, "vertical_speed": vertical_speed, "travel_time": travel_time}


func _start_planned_jump(plan: Dictionary) -> void:
	jump_in_progress = true
	jump_elapsed = 0.0
	jump_direction = plan["direction"]
	planned_jump_target = plan["landing"]
	velocity.y = float(plan["vertical_speed"])
	velocity.x = jump_direction.x * _current_movement_speed()
	velocity.z = jump_direction.z * _current_movement_speed()
	jump_cooldown_remaining = enemy_data.jump_cooldown
	behavior_state = &"jump"
	next_traversal = &"jump"
	jump_rejection_reason = "accepted"


func _select_local_detour(preferred_direction: Vector3) -> bool:
	for angle: float in [-45.0, 45.0, -90.0, 90.0, 180.0]:
		var option: Vector3 = preferred_direction.rotated(Vector3.UP, deg_to_rad(angle)).normalized()
		if _has_safe_ground_ahead(option) and _is_local_direction_clear(option):
			recovery_direction = option
			recovery_timer = 0.65
			behavior_state = &"local_detour"
			return true
	return false


func _is_local_direction_clear(direction: Vector3) -> bool:
	var radius: float = maxf(enemy_data.size * 0.45, 0.35)
	var start: Vector3 = global_position + Vector3.UP * 0.35
	var query := PhysicsRayQueryParameters3D.create(start, start + direction * (radius + 0.8), 1)
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _update_stuck_detection(delta: float) -> void:
	progress_timer += delta
	if progress_timer < 1.0:
		return
	progress_timer = 0.0
	var moved: float = global_position.distance_to(last_progress_position)
	var target_distance: float = global_position.distance_to(navigation_waypoint)
	if moved < 0.55 and target_distance > 1.0 and target_distance >= last_target_distance - 0.25:
		stationary_duration += 1.0
	else:
		stationary_duration = maxf(stationary_duration - 1.0, 0.0)
	last_progress_position = global_position
	last_target_distance = target_distance
	if stationary_duration < 2.0:
		return
	navigation_failures += 1
	behavior_state = &"stuck_recovery"
	if planned_route.size() > 1 and world_navigation != null:
		avoided_edge = world_navigation.edge_key(planned_route[0], planned_route[1])
		avoided_edge_timer = 3.0
	navigation_refresh_timer = 0.0
	var desired: Vector3 = navigation_waypoint - global_position
	desired.y = 0.0
	_select_local_detour(desired.normalized())
	stationary_duration = 0.0


func _update_flight(delta: float) -> void:
	if knockback_velocity.length() > 0.1:
		velocity = knockback_velocity
		knockback_velocity = knockback_velocity.move_toward(Vector3.ZERO, knockback_decay * delta)
		move_and_slide()
		return
	if not is_instance_valid(target) or not is_instance_valid(target_health) or target_health.is_dead:
		velocity = velocity.move_toward(Vector3.ZERO, enemy_data.flight_acceleration * delta)
		move_and_slide()
		return
	if enemy_data.flight_behavior == "ranged_orbit":
		_update_wisp_flight(delta)
		return
	var desired_target: Vector3 = target.global_position + Vector3.UP * enemy_data.flight_height
	var to_player: Vector3 = target.global_position - global_position
	if flight_retreat_timer > 0.0:
		desired_target = global_position - to_player.normalized() * enemy_data.flight_retreat_distance + Vector3.UP * 2.0
		behavior_state = &"fly_retreat"
	elif to_player.length() < 1.4 and attack_timer <= 0.0:
		grunt_visual.play_action(&"attack", 0.45)
		target_health.take_damage(contact_damage)
		_apply_target_knockback()
		attack_timer = attack_cooldown
		flight_retreat_timer = 0.8
		behavior_state = &"fly_attack"
	else:
		behavior_state = &"fly_approach"
	var desired_direction: Vector3 = (desired_target - global_position).normalized()
	var obstacle_query := PhysicsRayQueryParameters3D.create(global_position, global_position + desired_direction * 2.5, 1)
	obstacle_query.exclude = [get_rid(), target.get_rid()]
	var obstacle: Dictionary = get_world_3d().direct_space_state.intersect_ray(obstacle_query)
	if not obstacle.is_empty():
		var normal: Vector3 = obstacle["normal"]
		desired_direction = (desired_direction.slide(normal) + Vector3.UP * 0.75).normalized()
		navigation_failures += 1
	velocity = velocity.move_toward(desired_direction * _current_movement_speed(), enemy_data.flight_acceleration * delta)
	move_and_slide()
	_handle_contact_damage()


func _update_wisp_flight(delta: float) -> void:
	var offset: Vector3 = global_position - target.global_position
	var horizontal := Vector3(offset.x, 0.0, offset.z)
	if horizontal.length_squared() < 0.1:
		horizontal = Vector3.RIGHT
	var radial: Vector3 = horizontal.normalized()
	var lateral: Vector3 = Vector3.UP.cross(radial).normalized()
	var phase: float = Time.get_ticks_msec() * 0.0015 + float(get_instance_id() % 17)
	var desired_target: Vector3 = target.global_position + radial * enemy_data.preferred_combat_distance
	desired_target += lateral * sin(phase) * 3.0
	desired_target.y += enemy_data.flight_height + sin(phase * 0.7) * 1.5
	var desired_direction: Vector3 = (desired_target - global_position).normalized()
	desired_direction = _avoid_flight_obstacle(desired_direction)
	velocity = velocity.move_toward(desired_direction * _current_movement_speed(), enemy_data.flight_acceleration * delta)
	behavior_state = &"wisp_orbit"
	if attack_timer <= 0.0 and global_position.distance_to(target.global_position) <= enemy_data.preferred_combat_distance * 1.6 and _has_flight_line_of_sight():
		_fire_wisp_projectile()
		attack_timer = attack_cooldown
		behavior_state = &"wisp_fire"
	move_and_slide()


func _avoid_flight_obstacle(desired_direction: Vector3) -> Vector3:
	var obstacle_query := PhysicsRayQueryParameters3D.create(global_position, global_position + desired_direction * 3.0, 1)
	obstacle_query.exclude = [get_rid(), target.get_rid()]
	var obstacle: Dictionary = get_world_3d().direct_space_state.intersect_ray(obstacle_query)
	if obstacle.is_empty():
		return desired_direction
	navigation_failures += 1
	var normal: Vector3 = obstacle["normal"]
	return (desired_direction.slide(normal) + Vector3.UP * 0.75).normalized()


func _has_flight_line_of_sight() -> bool:
	var query := PhysicsRayQueryParameters3D.create(global_position, target.global_position + Vector3.UP * 0.3, 1)
	query.exclude = [get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit["collider"] == target


func _fire_wisp_projectile() -> void:
	if get_tree().get_nodes_in_group("enemy_projectiles").size() >= MAX_ACTIVE_ENEMY_PROJECTILES:
		return
	var projectile: Node3D = ENEMY_PROJECTILE_SCRIPT.new() as Node3D
	get_parent().add_child(projectile)
	var damage_scale: float = contact_damage / maxf(enemy_data.contact_damage, 0.01)
	projectile.call("configure", global_position, target.global_position + Vector3.UP * 0.25, enemy_data.projectile_speed, enemy_data.projectile_damage * damage_scale, enemy_data.projectile_lifetime, self)


func _apply_definition() -> void:
	if enemy_data == null:
		push_error("Enemy has no EnemyData")
		return
	var health_multiplier: float = float(pending_difficulty.get("health", 1.0))
	var damage_multiplier: float = float(pending_difficulty.get("damage", 1.0))
	var speed_multiplier: float = float(pending_difficulty.get("speed", 1.0))
	movement_speed = enemy_data.movement_speed * lerpf(1.0, speed_multiplier, enemy_data.speed_scaling)
	acceleration = enemy_data.acceleration * speed_multiplier
	contact_damage = enemy_data.contact_damage * lerpf(1.0, damage_multiplier, enemy_data.damage_scaling)
	attack_cooldown = enemy_data.attack_cooldown
	xp_reward = enemy_data.xp_reward
	knockback_resistance = enemy_data.knockback_resistance
	var maximum_health: float = enemy_data.base_health * lerpf(1.0, health_multiplier, enemy_data.health_scaling)
	var visual_scale: float = enemy_data.size
	if is_elite and pending_elite_profile != null:
		maximum_health *= pending_elite_profile.elite_health_multiplier
		contact_damage *= pending_elite_profile.elite_damage_multiplier
		xp_reward = roundi(xp_reward * pending_elite_profile.elite_xp_multiplier)
		visual_scale *= pending_elite_profile.elite_size_multiplier
	scale = Vector3.ONE * visual_scale
	health.set_max_health(maximum_health, true)
	original_material = _get_shared_material(enemy_data.id, enemy_data.placeholder_color, is_elite)
	enemy_mesh.material_override = original_material
	if shared_flash_material == null:
		shared_flash_material = StandardMaterial3D.new()
		shared_flash_material.albedo_color = Color.WHITE
		shared_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if enemy_data.behavior_script != null:
		behavior = enemy_data.behavior_script.new() as EnemyBehavior
	if is_elite:
		_create_elite_marker()


func _current_movement_speed() -> float:
	return movement_speed * status_effects.get_movement_multiplier()


func _get_shared_material(id: StringName, color: Color, elite: bool) -> StandardMaterial3D:
	var key: String = "%s:%s" % [id, elite]
	if material_cache.has(key):
		return material_cache[key] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#FF9F1C") if elite else color
	material.roughness = 0.75
	if elite:
		material.emission_enabled = true
		material.emission = Color("#D97706")
		material.emission_energy_multiplier = 0.7
	material_cache[key] = material
	return material


func _create_elite_marker() -> void:
	var marker := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.62
	mesh.outer_radius = 0.75
	marker.mesh = mesh
	marker.position.y = 0.85
	marker.material_override = _get_shared_material(&"elite_marker", Color("#FF9F1C"), true)
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marker)


func _handle_contact_damage() -> void:
	if attack_timer > 0.0 or not is_instance_valid(target_health) or target_health.is_dead:
		return
	for i: int in range(get_slide_collision_count()):
		var collision := get_slide_collision(i)
		if collision.get_collider() == target:
			grunt_visual.face_direction(target.global_position - global_position)
			grunt_visual.play_action(&"attack", 0.4)
			target_health.take_damage(contact_damage)
			_apply_target_knockback()
			attack_timer = attack_cooldown
			return


func _apply_target_knockback() -> void:
	if not is_instance_valid(target):
		return
	var movement := target.get_node_or_null("MovementController") as MovementController
	if movement == null:
		return
	var direction: Vector3 = target.global_position - global_position
	direction.y = 0.0
	if direction.length_squared() < 0.01:
		direction = Vector3.FORWARD
	movement.apply_knockback(direction.normalized() * knockback_force + Vector3.UP * 1.5)


func _on_damaged(_amount: float) -> void:
	if health.is_dead:
		return
	if grunt_visual.active:
		grunt_visual.set_hit_flash(true)
	else:
		enemy_mesh.material_override = shared_flash_material
	flash_timer = flash_duration
	if is_instance_valid(target):
		var direction: Vector3 = global_position - target.global_position
		direction.y = 0.0
		knockback_velocity = direction.normalized() * knockback_force * (1.0 - knockback_resistance)


func _update_hit_flash(delta: float) -> void:
	if flash_timer <= 0.0:
		return
	flash_timer -= delta
	if flash_timer <= 0.0:
		if grunt_visual.active:
			grunt_visual.set_hit_flash(false)
		else:
			enemy_mesh.material_override = original_material


func _on_died() -> void:
	_spawn_xp()
	_spawn_gold()
	EventBus.enemy_killed.emit(enemy_data.id)
	if grunt_visual.active:
		$CollisionShape3D.set_deferred("disabled", true)
		var death_duration: float = grunt_visual.play_death()
		if death_duration > 0.0:
			await get_tree().create_timer(death_duration, false).timeout
	queue_free()


func despawn_without_reward() -> void:
	if health.is_dead:
		return
	health.is_dead = true
	queue_free()


func _spawn_xp() -> void:
	if not is_instance_valid(target):
		return
	if get_tree().get_nodes_in_group("xp_pickups").size() >= max_active_xp_pickups:
		var component := target.get_node_or_null("XPComponent") as XPComponent
		if component != null:
			component.add_xp(xp_reward)
		return
	var pickup := XPPickup.new()
	pickup.xp_amount = xp_reward
	pickup.target = target
	get_parent().add_child(pickup)
	var drop_position: Vector3 = global_position + Vector3.UP * 0.25
	if enemy_data.can_fly:
		var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP, global_position + Vector3.DOWN * 50.0, 1)
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			drop_position = hit["position"] + Vector3.UP * 0.25
		elif world_navigation != null and world_navigation.graph != null:
			var module_index: int = world_navigation.get_module_at(global_position)
			if module_index >= 0:
				drop_position = (world_navigation.graph.nodes[module_index]["position"] as Vector3) + Vector3.UP * 0.25
	pickup.global_position = drop_position


func _spawn_gold() -> void:
	if not is_instance_valid(target):
		return
	var chance: float = 1.0 if is_elite else enemy_data.gold_drop_chance
	if randf() > minf(chance, 1.0):
		return
	var minimum: int = enemy_data.minimum_gold_drop
	var maximum: int = maxi(enemy_data.maximum_gold_drop, minimum)
	var amount: int = randi_range(minimum, maximum) * (3 if is_elite else 1)
	if amount <= 0:
		return
	var pickup := GoldPickup.new()
	pickup.amount = amount
	pickup.target = target
	get_parent().add_child(pickup)
	pickup.global_position = global_position + Vector3.UP * 0.35


func get_debug_data() -> Dictionary:
	return {"target": navigation_waypoint, "state": behavior_state, "route": planned_route, "next_platform": next_platform, "next_traversal": next_traversal, "jumping": jump_in_progress, "jump_target": planned_jump_target, "jump_rejection": jump_rejection_reason, "ledge": detected_ledge, "stationary": stationary_duration, "navigation_failures": navigation_failures}
