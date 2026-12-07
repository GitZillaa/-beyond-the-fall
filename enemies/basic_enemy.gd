
extends CharacterBody3D

@export_group("Movement")
@export var movement_speed: float = 4.5
@export var acceleration: float = 15.0
@export var gravity: float = 22.0

@export_group("Combat")
@export var contact_damage: float = 10.0
@export var attack_cooldown: float = 1.0

@export_group("Hit Feedback")
@export var flash_duration: float = 0.1
@export var knockback_force: float = 6.0
@export var knockback_decay: float = 25.0

@export_group("Target")
@export var target: CharacterBody3D

@export_group("Rewards")
@export var xp_reward: int = 5

@onready var health: HealthComponent = $HealthComponent
@onready var enemy_mesh: MeshInstance3D = $MeshInstance3D

var target_health: HealthComponent
var attack_timer: float = 0.0

var original_material: Material
var flash_material: StandardMaterial3D
var flash_timer: float = 0.0

var knockback_velocity: Vector3 = Vector3.ZERO


func _ready() -> void:

	add_to_group("enemies")

	health.died.connect(_on_died)
	health.damaged.connect(_on_damaged)

	original_material = enemy_mesh.material_override

	flash_material = StandardMaterial3D.new()
	flash_material.albedo_color = Color.WHITE
	flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	if not is_instance_valid(target):
		target = get_tree().current_scene.get_node_or_null(
			"Entities/Player"
		) as CharacterBody3D

	if is_instance_valid(target):
		target_health = target.get_node_or_null(
			"HealthComponent"
		) as HealthComponent


func _physics_process(delta: float) -> void:

	if health.is_dead:
		return

	attack_timer = maxf(attack_timer - delta, 0.0)

	update_hit_flash(delta)

	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= gravity * delta

	var direction := Vector3.ZERO

	if is_instance_valid(target) and is_instance_valid(target_health):
		if not target_health.is_dead:
			direction = target.global_position - global_position
			direction.y = 0.0
			direction = direction.normalized()

	var desired_velocity := direction * movement_speed

	velocity.x = move_toward(
		velocity.x,
		desired_velocity.x,
		acceleration * delta
	)

	velocity.z = move_toward(
		velocity.z,
		desired_velocity.z,
		acceleration * delta
	)

	# Rueckstoss hat kurz Vorrang
	if knockback_velocity.length() > 0.1:

		velocity.x = knockback_velocity.x
		velocity.z = knockback_velocity.z

		knockback_velocity = knockback_velocity.move_toward(
			Vector3.ZERO,
			knockback_decay * delta
		)
	else:
		knockback_velocity = Vector3.ZERO

	move_and_slide()

	handle_contact_damage()


func handle_contact_damage() -> void:

	if attack_timer > 0.0:
		return

	if not is_instance_valid(target_health):
		return

	if target_health.is_dead:
		return

	for i in range(get_slide_collision_count()):

		var collision := get_slide_collision(i)

		if collision.get_collider() == target:

			target_health.take_damage(contact_damage)

			attack_timer = attack_cooldown

			return


func _on_damaged(_amount: float) -> void:

	if health.is_dead:
		return

	# Hit Flash
	enemy_mesh.material_override = flash_material
	flash_timer = flash_duration

	# Knockback
	if is_instance_valid(target):

		var direction := global_position - target.global_position

		direction.y = 0.0

		knockback_velocity = direction.normalized() * knockback_force


func update_hit_flash(delta: float) -> void:

	if flash_timer <= 0.0:
		return

	flash_timer -= delta

	if flash_timer <= 0.0:
		enemy_mesh.material_override = original_material



func _on_died() -> void:

	spawn_xp()

	print("[Enemy] Enemy defeated!")

	queue_free()


func spawn_xp() -> void:

	if not is_instance_valid(target):
		return

	var pickup := XPPickup.new()

	pickup.xp_amount = xp_reward
	pickup.target = target

	get_parent().add_child(pickup)

	pickup.global_position = global_position + Vector3.UP * 0.25
