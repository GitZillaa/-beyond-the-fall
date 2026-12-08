class_name BossHazard
extends Node3D

var target: CharacterBody3D
var damage: float
var radius: float
var duration: float
var tick_interval: float
var tick_timer: float = 0.0
var damaged_once: bool = false


func configure(hazard_target: CharacterBody3D, hazard_damage: float, hazard_radius: float, hazard_duration: float, interval: float, color: Color) -> void:
	target = hazard_target
	damage = hazard_damage
	radius = hazard_radius
	duration = hazard_duration
	tick_interval = maxf(interval, 0.5)
	var visual := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.08
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = Color(color.r, color.g, color.b)
	material.emission_energy_multiplier = 0.8
	visual.material_override = material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)
	var tween := create_tween().set_loops()
	tween.tween_property(material, "albedo_color:a", color.a * 0.45, 0.35)
	tween.tween_property(material, "albedo_color:a", color.a, 0.35)


func _physics_process(delta: float) -> void:
	duration -= delta
	tick_timer -= delta
	if duration <= 0.0:
		queue_free()
		return
	if tick_timer > 0.0 or not is_instance_valid(target):
		return
	var horizontal := Vector2(target.global_position.x - global_position.x, target.global_position.z - global_position.z)
	if horizontal.length() <= radius and absf(target.global_position.y - global_position.y) < 2.2:
		var health := target.get_node_or_null("HealthComponent") as HealthComponent
		if health != null:
			health.take_damage(damage)
		tick_timer = tick_interval
