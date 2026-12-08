class_name BossProjectile
extends Node3D

var direction: Vector3
var speed: float
var damage: float
var lifetime: float
var source: CollisionObject3D
var radius: float = 0.22


func configure(origin: Vector3, target_position: Vector3, projectile_speed: float, projectile_damage: float, projectile_lifetime: float, owner_body: CollisionObject3D, color: Color) -> void:
	global_position = origin
	direction = (target_position - origin).normalized()
	speed = projectile_speed
	damage = projectile_damage
	lifetime = projectile_lifetime
	source = owner_body
	var visual := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 1.8
	visual.material_override = material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)
	add_to_group("enemy_projectiles")


func _physics_process(delta: float) -> void:
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return
	var next_position: Vector3 = global_position + direction * speed * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, next_position, 1)
	if is_instance_valid(source):
		query.exclude = [source.get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var collider: Object = hit["collider"]
		if collider is CharacterBody3D:
			var health := (collider as Node).get_node_or_null("HealthComponent") as HealthComponent
			if health != null:
				health.take_damage(damage)
		queue_free()
		return
	global_position = next_position
