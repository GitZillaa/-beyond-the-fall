class_name ArcaneOrbProjectile
extends Node3D

var controller: WeaponController
var weapon: WeaponInstance
var target: Node3D
var speed: float = 12.0
var remaining_distance: float = 15.0
var explosion_radius: float = 2.5


func _ready() -> void:
	add_to_group("player_projectiles")
	var visual := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.18
	mesh.height = 0.36
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("#906BFF")
	material.emission_enabled = true
	material.emission = Color("#5533DD")
	mesh.material = material
	visual.mesh = mesh
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)
	var particles := CPUParticles3D.new()
	particles.amount = 10
	particles.lifetime = 0.35
	particles.spread = 35.0
	particles.gravity = Vector3.ZERO
	particles.initial_velocity_min = 0.2
	particles.initial_velocity_max = 0.7
	var particle_mesh := QuadMesh.new()
	particle_mesh.size = Vector2(0.06, 0.06)
	particles.mesh = particle_mesh
	add_child(particles)
	particles.emitting = true
	EventBus.run_ended.connect(_on_run_ended)


func configure(source: WeaponController, instance: WeaponInstance, tracked_target: Node3D, index: int, count: int) -> void:
	controller = source
	weapon = instance
	target = tracked_target
	var spread: float = (float(index) - float(count - 1) * 0.5) * 0.28
	global_position = source.player.global_position + Vector3(spread, 0.55, 0.0)
	remaining_distance = source.get_attack_range(instance)
	speed = float(instance.data.attack_parameters.get("projectile_speed", 12.0))
	explosion_radius = (float(instance.data.attack_parameters.get("explosion_radius", 2.5)) + float(weapon.level - 1) * float(instance.data.attack_parameters.get("radius_per_level", 0.25))) * source.stats.get_value(PlayerStats.EXPLOSION_RADIUS)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(controller) or weapon == null:
		queue_free()
		return
	if not is_instance_valid(target) or not controller.is_enemy_alive(target):
		target = controller.find_nearest_enemy(controller.get_living_enemies(), global_position, remaining_distance)
		if not is_instance_valid(target):
			queue_free()
			return
	var direction: Vector3 = -global_transform.basis.z
	direction = (target.global_position + Vector3.UP * 0.35 - global_position).normalized()
	var travel: float = minf(speed * delta, remaining_distance)
	var next_position: Vector3 = global_position + direction * travel
	var query := PhysicsRayQueryParameters3D.create(global_position, next_position, 1)
	query.exclude = [controller.player.get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() or global_position.distance_to(target.global_position) < 0.45:
		if not hit.is_empty():
			global_position = hit["position"]
		_explode()
		return
	global_position = next_position
	if direction.length_squared() > 0.0:
		look_at(global_position + direction, Vector3.UP)
	remaining_distance -= travel
	if remaining_distance <= 0.0:
		_explode()


func _explode() -> void:
	for enemy: Node3D in controller.get_living_enemies():
		if enemy.global_position.distance_to(global_position) <= explosion_radius:
			controller.damage_enemy(enemy, weapon, controller.stats.get_value(PlayerStats.AREA_DAMAGE))
	controller.spawn_shockwave_effect(explosion_radius, Color(0.48, 0.25, 1.0, 0.72), global_position)
	queue_free()


func _on_run_ended(_reason: String) -> void:
	queue_free()
