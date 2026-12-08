class_name WindBladeProjectile
extends Node3D

var controller: WeaponController
var weapon: WeaponInstance
var direction: Vector3 = Vector3.FORWARD
var speed: float = 30.0
var remaining_distance: float = 18.0
var damage_multiplier: float = 1.0


func _ready() -> void:
	add_to_group("player_projectiles")
	var visual := MeshInstance3D.new()
	var mesh := PrismMesh.new()
	mesh.size = Vector3(0.13, 0.38, 0.65)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("#D9FAFF")
	material.emission_enabled = true
	material.emission = Color("#70D8EE")
	mesh.material = material
	visual.mesh = mesh
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)
	var trail := CPUParticles3D.new()
	trail.amount = 10
	trail.lifetime = 0.22
	trail.direction = Vector3(0.0, 0.0, 1.0)
	trail.spread = 12.0
	trail.initial_velocity_min = 1.0
	trail.initial_velocity_max = 2.0
	trail.gravity = Vector3.ZERO
	var trail_mesh := QuadMesh.new()
	trail_mesh.size = Vector2(0.06, 0.16)
	trail.mesh = trail_mesh
	add_child(trail)
	trail.emitting = true
	EventBus.run_ended.connect(_on_run_ended)


func configure(source: WeaponController, instance: WeaponInstance, target_position: Vector3) -> void:
	controller = source
	weapon = instance
	global_position = source.player.global_position + Vector3.UP * 0.55
	direction = (target_position - global_position).normalized()
	look_at(global_position + direction, Vector3.UP)
	remaining_distance = source.get_attack_range(instance)
	speed = float(instance.data.attack_parameters.get("projectile_speed", 30.0))
	damage_multiplier = float(instance.data.attack_parameters.get("air_damage_multiplier", 1.2)) if not source.player.is_on_floor() else 1.0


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
			var result: Dictionary = controller.damage_enemy_result(enemy, weapon, damage_multiplier)
			if bool(result.get("killed", false)) and weapon.attack_behavior is WindBladesAttack:
				(weapon.attack_behavior as WindBladesAttack).restore_blade(weapon)
		queue_free()
		return
	global_position = next_position
	remaining_distance -= travel
	if remaining_distance <= 0.0:
		queue_free()


func _on_run_ended(_reason: String) -> void:
	queue_free()
