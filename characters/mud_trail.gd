class_name MudTrail
extends Node3D

var lifetime: float = 4.0
var tick_timer: float = 0.0
var half_width: float = 1.4
var half_length: float = 3.8
var player_stats: PlayerStats


func configure(origin: Vector3, direction: Vector3, stats: PlayerStats = null) -> void:
	player_stats = stats
	global_position = origin - direction.normalized() * 2.8 + Vector3.UP * 0.04
	look_at(global_position + direction.normalized(), Vector3.UP)
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(half_width * 2.0, 0.06, half_length * 2.0)
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.28, 0.15, 0.06, 0.58)
	material.roughness = 1.0
	material.emission_enabled = true
	material.emission = Color(0.12, 0.06, 0.02)
	material.emission_energy_multiplier = 0.25
	mesh.material = material
	visual.mesh = mesh
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)
	var tween := visual.create_tween()
	tween.tween_interval(3.2)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.8)


func _physics_process(delta: float) -> void:
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return
	tick_timer -= delta
	if tick_timer > 0.0:
		return
	tick_timer = 0.12
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Node3D
		if enemy == null:
			continue
		var local_position: Vector3 = to_local(enemy.global_position)
		if absf(local_position.x) > half_width or absf(local_position.z) > half_length or absf(local_position.y) > 2.0:
			continue
		var effects := enemy.get_node_or_null("StatusEffectController") as StatusEffectController
		if effects != null:
			var strength: float = minf(0.35 + (player_stats.get_value(PlayerStats.SLOW_STRENGTH) if player_stats != null else 0.0), 0.75)
			var duration: float = 0.25 * (player_stats.get_value(PlayerStats.SLOW_DURATION) if player_stats != null else 1.0)
			effects.apply_slow(&"dirty_escape", 1.0 - strength, duration)
