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

@onready var health: HealthComponent = $HealthComponent
@onready var enemy_mesh: MeshInstance3D = $MeshInstance3D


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
	if not is_instance_valid(target):
		target = get_tree().current_scene.get_node_or_null("Entities/Player") as CharacterBody3D
	if is_instance_valid(target):
		target_health = target.get_node_or_null("HealthComponent") as HealthComponent


func _physics_process(delta: float) -> void:
	if health.is_dead:
		return
	attack_timer = maxf(attack_timer - delta, 0.0)
	_update_hit_flash(delta)
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= gravity * delta
	var direction := Vector3.ZERO
	if is_instance_valid(target) and is_instance_valid(target_health) and not target_health.is_dead:
		direction = target.global_position - global_position
		direction.y = 0.0
		direction = direction.normalized()
	if behavior != null:
		behavior.update(self, delta, direction)
	var desired_velocity := direction * movement_speed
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
			target_health.take_damage(contact_damage)
			attack_timer = attack_cooldown
			return


func _on_damaged(_amount: float) -> void:
	if health.is_dead:
		return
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
		enemy_mesh.material_override = original_material


func _on_died() -> void:
	_spawn_xp()
	EventBus.enemy_killed.emit(enemy_data.id)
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
	pickup.global_position = global_position + Vector3.UP * 0.25
