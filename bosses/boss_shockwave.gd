class_name BossShockwave
extends Node3D

var target: CharacterBody3D
var damage: float
var maximum_radius: float
var duration: float
var elapsed: float = 0.0
var previous_radius: float = 0.0
var dealt_damage: bool = false
var ring: MeshInstance3D


func configure(wave_target: CharacterBody3D, wave_damage: float, wave_radius: float, wave_duration: float, color: Color) -> void:
	target = wave_target
	damage = wave_damage
	maximum_radius = wave_radius
	duration = wave_duration
	ring = MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.82
	mesh.outer_radius = 1.0
	ring.mesh = mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = Color(color.r, color.g, color.b)
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)


func _physics_process(delta: float) -> void:
	elapsed += delta
	var progress: float = clampf(elapsed / maxf(duration, 0.01), 0.0, 1.0)
	var current_radius: float = lerpf(0.4, maximum_radius, progress)
	ring.scale = Vector3.ONE * current_radius
	if not dealt_damage and is_instance_valid(target):
		var horizontal := Vector2(target.global_position.x - global_position.x, target.global_position.z - global_position.z).length()
		var crossed: bool = horizontal >= previous_radius - 0.5 and horizontal <= current_radius + 0.5
		var airborne_clear: bool = target.global_position.y - global_position.y > 1.35
		if crossed and not airborne_clear:
			var health := target.get_node_or_null("HealthComponent") as HealthComponent
			if health != null:
				health.take_damage(damage)
			dealt_damage = true
	previous_radius = current_radius
	if progress >= 1.0:
		queue_free()
