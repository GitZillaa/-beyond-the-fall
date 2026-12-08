class_name EnemyProjectile
extends Node3D

var direction: Vector3 = Vector3.FORWARD
var speed: float = 7.0
var damage: float = 7.0
var lifetime: float = 5.0
var excluded_rids: Array[RID] = []


func configure(origin: Vector3, target_position: Vector3, projectile_speed: float, projectile_damage: float, projectile_lifetime: float, source: CollisionObject3D) -> void:
	global_position = origin
	direction = (target_position - origin).normalized()
	speed = projectile_speed
	damage = projectile_damage
	lifetime = projectile_lifetime
	excluded_rids = [source.get_rid()]
	for node: Node in source.get_tree().get_nodes_in_group("enemies"):
		var body := node as CollisionObject3D
		if body != null:
			excluded_rids.append(body.get_rid())


func _ready() -> void:
	add_to_group("enemy_projectiles")
	var visual := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.22
	mesh.height = 0.44
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#B96CFF")
	material.emission_enabled = true
	material.emission = Color("#7C3AED")
	material.emission_energy_multiplier = 2.0
	mesh.material = material
	visual.mesh = mesh
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)


func _physics_process(delta: float) -> void:
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return
	var next_position: Vector3 = global_position + direction * speed * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, next_position, 1)
	query.exclude = excluded_rids
	query.collide_with_areas = false
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var collider: Object = hit["collider"]
		if collider is CharacterBody3D:
			var health: HealthComponent = (collider as CharacterBody3D).get_node_or_null("HealthComponent") as HealthComponent
			if health != null:
				health.take_damage(damage)
		queue_free()
		return
	global_position = next_position
