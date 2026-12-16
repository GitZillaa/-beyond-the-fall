class_name MudballProjectile
extends Node3D

var controller: WeaponController
var weapon: WeaponInstance
var direction: Vector3 = Vector3.FORWARD
var speed: float = 18.0
var remaining_distance: float = 12.0


func _ready() -> void:
	add_to_group("player_projectiles")
	var visual := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.2
	mesh.height = 0.4
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#76502D")
	material.roughness = 0.95
	mesh.material = material
	visual.mesh = mesh
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)
	EventBus.run_ended.connect(_on_run_ended)


func configure(source: WeaponController, instance: WeaponInstance, target_position: Vector3, origin: Vector3 = Vector3.INF) -> void:
	controller = source
	weapon = instance
	global_position = source.player.global_position + Vector3.UP * 0.45 if origin == Vector3.INF else origin
	direction = (target_position - global_position).normalized()
	remaining_distance = source.get_attack_range(instance)
	speed = float(instance.data.attack_parameters.get("projectile_speed", 18.0))


func _physics_process(delta: float) -> void:
	if not is_instance_valid(controller) or weapon == null:
		queue_free()
		return
	var travel: float = minf(speed * delta, remaining_distance)
	var next_position: Vector3 = global_position + direction * travel
	var query := PhysicsRayQueryParameters3D.create(global_position, next_position, 1)
	query.exclude = [controller.player.get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		global_position = hit["position"]
		var enemy := hit["collider"] as Node3D
		if enemy != null and controller.is_enemy_alive(enemy):
			var result: Dictionary = controller.damage_enemy_result(enemy, weapon)
			if bool(result.get("hit", false)):
				var effects := enemy.get_node_or_null("StatusEffectController") as StatusEffectController
				if effects != null:
					var base_strength: float = 1.0 - float(weapon.data.attack_parameters.get("slow_multiplier", 0.8))
					var strength: float = minf(base_strength + controller.stats.get_value(PlayerStats.SLOW_STRENGTH), 0.75)
					var duration: float = float(weapon.data.attack_parameters.get("slow_duration", 2.0)) * controller.stats.get_value(PlayerStats.SLOW_DURATION)
					effects.apply_slow(&"mudball", 1.0 - strength, duration)
		_spawn_impact()
		queue_free()
		return
	global_position = next_position
	remaining_distance -= travel
	if remaining_distance <= 0.0:
		queue_free()


func _spawn_impact() -> void:
	var particles := CPUParticles3D.new()
	particles.one_shot = true
	particles.amount = 10
	particles.lifetime = 0.45
	particles.explosiveness = 1.0
	particles.direction = Vector3.UP
	particles.spread = 65.0
	particles.initial_velocity_min = 1.0
	particles.initial_velocity_max = 2.8
	particles.gravity = Vector3(0.0, -6.0, 0.0)
	var particle_mesh := BoxMesh.new()
	particle_mesh.size = Vector3.ONE * 0.07
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#6B4423")
	particle_mesh.material = material
	particles.mesh = particle_mesh
	get_tree().current_scene.add_child(particles)
	particles.global_position = global_position
	particles.finished.connect(particles.queue_free)
	particles.emitting = true


func _on_run_ended(_reason: String) -> void:
	queue_free()
