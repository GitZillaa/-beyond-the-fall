
extends Node3D

@export_group("Damage Numbers")
@export var number_lifetime: float = 0.9
@export var number_height: float = 1.5
@export var normal_font_size: int = 48
@export var critical_font_size: int = 72
@export var max_damage_numbers: int = 80

@export_group("Hit Effects")
@export var hit_effect_enabled: bool = true
@export var hit_effect_duration: float = 0.25
@export var max_hit_effects: int = 60
@export var max_blood_effects: int = 50

var active_damage_numbers: int = 0
var active_hit_effects: int = 0
var active_blood_effects: int = 0
var damage_number_pool: Array[Label3D] = []


func _ready() -> void:

	EventBus.damage_dealt.connect(_on_damage_dealt)

	print("[CombatFeedback] Initialized")


func _on_damage_dealt(
	amount: float,
	hit_position: Vector3,
	critical: bool
) -> void:

	spawn_damage_number(
		amount,
		hit_position,
		critical
	)

	if hit_effect_enabled:
		spawn_hit_effect(hit_position, critical)

	spawn_blood_particles(hit_position, critical)


func spawn_damage_number(
	amount: float,
	hit_position: Vector3,
	critical: bool
) -> void:
	if active_damage_numbers >= max_damage_numbers:
		return

	var label: Label3D
	if damage_number_pool.is_empty():
		label = Label3D.new()
		add_child(label)
	else:
		label = damage_number_pool.pop_back()
		label.show()
	active_damage_numbers += 1

	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.008
	label.outline_size = 10
	label.outline_modulate = Color.BLACK

	label.font_size = normal_font_size
	label.modulate = Color.WHITE
	label.outline_modulate = Color.BLACK
	label.text = str(roundi(amount))

	if critical:
		label.font_size = critical_font_size
		label.modulate = Color("#FFD43B")
		label.text += "!"

	label.global_position = hit_position + Vector3(
		randf_range(-0.3, 0.3),
		0.8,
		randf_range(-0.3, 0.3)
	)

	var end_position := label.global_position + Vector3(
		randf_range(-0.7, 0.7),
		number_height,
		randf_range(-0.5, 0.5)
	)

	var tween := label.create_tween()
	tween.set_parallel(true)

	tween.tween_property(
		label,
		"global_position",
		end_position,
		number_lifetime
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	tween.tween_property(
		label,
		"modulate:a",
		0.0,
		number_lifetime * 0.6
	).set_delay(number_lifetime * 0.4)

	tween.tween_property(
		label,
		"outline_modulate:a",
		0.0,
		number_lifetime * 0.6
	).set_delay(number_lifetime * 0.4)

	tween.chain().tween_callback(_recycle_damage_number.bind(label))


func _recycle_damage_number(label: Label3D) -> void:
	active_damage_numbers = maxi(active_damage_numbers - 1, 0)
	label.hide()
	damage_number_pool.append(label)


func spawn_hit_effect(
	hit_position: Vector3,
	critical: bool
) -> void:
	if active_hit_effects >= max_hit_effects:
		return

	var ring := MeshInstance3D.new()
	active_hit_effects += 1
	ring.tree_exited.connect(func() -> void: active_hit_effects = maxi(active_hit_effects - 1, 0))

	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.42
	mesh.outer_radius = 0.49

	ring.mesh = mesh

	var material := StandardMaterial3D.new()

	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color("#BDEEFF")

	if critical:
		material.albedo_color = Color("#FFD43B")

	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	add_child(ring)

	ring.global_position = hit_position
	ring.rotation_degrees.x = randf_range(-45.0, 45.0)
	ring.rotation_degrees.z = randf_range(-45.0, 45.0)

	ring.scale = Vector3.ONE * 0.5

	var end_scale: float = 2.5

	if critical:
		end_scale = 3.5

	var tween := ring.create_tween()
	tween.set_parallel(true)

	tween.tween_property(
		ring,
		"scale",
		Vector3.ONE * end_scale,
		hit_effect_duration
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	tween.tween_property(
		material,
		"albedo_color:a",
		0.0,
		hit_effect_duration
	)

	tween.chain().tween_callback(ring.queue_free)


func spawn_blood_particles(
	hit_position: Vector3,
	critical: bool
) -> void:
	if active_blood_effects >= max_blood_effects:
		return

	var particles := CPUParticles3D.new()
	active_blood_effects += 1
	particles.tree_exited.connect(func() -> void: active_blood_effects = maxi(active_blood_effects - 1, 0))

	particles.emitting = false
	particles.one_shot = true
	particles.explosiveness = 1.0

	particles.amount = 18
	particles.lifetime = 0.55
	particles.lifetime_randomness = 0.3

	particles.direction = Vector3.UP
	particles.spread = 180.0

	particles.gravity = Vector3(0, -12, 0)

	particles.initial_velocity_min = 2.0
	particles.initial_velocity_max = 5.0

	particles.scale_amount_min = 0.5
	particles.scale_amount_max = 1.5

	if critical:

		particles.amount = 32
		particles.initial_velocity_max = 8.0

	# Kleine Low-Poly-Partikel
	var particle_mesh := BoxMesh.new()
	particle_mesh.size = Vector3(0.08, 0.08, 0.08)

	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#B51220")
	material.roughness = 0.8

	particle_mesh.material = material
	particles.mesh = particle_mesh

	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Partikel werden zum Ende hin kleiner
	var size_curve := Curve.new()

	size_curve.add_point(Vector2(0.0, 1.0))
	size_curve.add_point(Vector2(0.6, 0.8))
	size_curve.add_point(Vector2(1.0, 0.0))

	particles.scale_amount_curve = size_curve

	add_child(particles)

	particles.global_position = hit_position

	particles.finished.connect(particles.queue_free)

	particles.emitting = true
