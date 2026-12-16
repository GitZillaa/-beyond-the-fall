class_name BossController
extends CharacterBody3D

const TREASURE_CHEST_SCENE: PackedScene = preload("res://loot/treasure_chest.tscn")
const BOSS_LOOT_TABLE: LootTable = preload("res://resources/loot/boss_loot_table.tres")

@export var data: BossData
@export var gravity: float = 22.0

var target: CharacterBody3D
var target_health: HealthComponent
var arena_center: Vector3
var arena_radius: float = 14.0
var encounter_active: bool = false
var defeated: bool = false
var phase: int = 1
var attack_cooldown: float = 1.0
var attack_in_progress: bool = false
var attack_sequence: int = 0
var locked_target_position: Vector3
var contact_cooldown: float = 0.0
var configured: bool = false

@onready var health: HealthComponent = $HealthComponent
@onready var collision: CollisionShape3D = $CollisionShape3D
@onready var visual: MeshInstance3D = $MeshInstance3D
@onready var guardian_visual: KayKitCharacterVisual = $GuardianVisual
@onready var overseer_visual: KayKitCharacterVisual = $OverseerVisual
@onready var status_effects: StatusEffectController = $StatusEffectController

var character_visual: KayKitCharacterVisual


func configure(boss_data: BossData, center: Vector3, available_radius: float, player: CharacterBody3D) -> void:
	data = boss_data
	arena_center = center
	arena_radius = minf(boss_data.arena_radius, available_radius)
	target = player
	configured = true


func _ready() -> void:
	if data == null:
		push_error("BossController requires BossData")
		set_physics_process(false)
		return
	add_to_group("enemies")
	add_to_group("bosses")
	if not configured:
		arena_center = global_position
		arena_radius = data.arena_radius
	if not is_instance_valid(target):
		target = get_tree().current_scene.get_node_or_null("Entities/Player") as CharacterBody3D
	if is_instance_valid(target):
		target_health = target.get_node_or_null("HealthComponent") as HealthComponent
	var shape := collision.shape as BoxShape3D
	if shape != null:
		shape.size = data.placeholder_size
	var mesh := visual.mesh as BoxMesh
	if mesh != null:
		mesh.size = data.placeholder_size
	var material := StandardMaterial3D.new()
	material.albedo_color = data.placeholder_color
	material.roughness = 0.58
	material.emission_enabled = true
	material.emission = data.placeholder_color.darkened(0.35)
	material.emission_energy_multiplier = 0.45
	visual.material_override = material
	guardian_visual.set_active(data.id == &"guardian")
	overseer_visual.set_active(data.id == &"overseer")
	character_visual = guardian_visual if data.id == &"guardian" else (overseer_visual if data.id == &"overseer" else null)
	visual.visible = character_visual == null
	health.set_max_health(data.max_health, true)
	health.damage_multiplier = 1.0 - data.damage_resistance
	health.invulnerable = true
	health.health_changed.connect(_on_health_changed)
	health.died.connect(_on_died)
	health.damaged.connect(_on_damaged)
	floor_max_angle = deg_to_rad(48.0)
	floor_snap_length = 0.65
	floor_constant_speed = true
	global_position = arena_center + Vector3.UP * (data.hover_height if data.is_flying else data.placeholder_size.y * 0.5 + 0.05)


func _physics_process(delta: float) -> void:
	if defeated or not is_instance_valid(target) or target_health == null or target_health.is_dead:
		return
	contact_cooldown = maxf(contact_cooldown - delta, 0.0)
	var distance_to_player: float = global_position.distance_to(target.global_position)
	if not encounter_active:
		if distance_to_player <= data.activation_radius:
			_activate_encounter()
		else:
			_return_toward_home(delta)
		return
	if distance_to_player > data.disengage_radius:
		_deactivate_encounter()
		return
	_update_phase()
	attack_cooldown -= delta
	if attack_in_progress:
		return
	if attack_cooldown <= 0.0:
		_begin_next_attack()
		return
	if data.is_flying:
		_update_flight(delta)
	else:
		_update_ground_movement(delta)
	_handle_contact_damage()


func _activate_encounter() -> void:
	if encounter_active or defeated:
		return
	encounter_active = true
	health.invulnerable = false
	attack_cooldown = 1.2
	EventBus.boss_encounter_started.emit(self)
	EventBus.boss_health_changed.emit(self, health.current_health, health.max_health)


func _deactivate_encounter() -> void:
	if not encounter_active:
		return
	encounter_active = false
	health.invulnerable = true
	attack_in_progress = false
	velocity = Vector3.ZERO
	EventBus.boss_encounter_ended.emit(self)


func _update_phase() -> void:
	if phase == 1 and health.get_health_percentage() <= data.enrage_health_ratio:
		phase = 2
		attack_cooldown = minf(attack_cooldown, 0.5)
		var material := visual.material_override as StandardMaterial3D
		if material != null:
			material.emission = data.placeholder_color.lightened(0.35)
			material.emission_energy_multiplier = 1.4
		spawn_impact(global_position, 2.5, Color(1.0, 0.45, 0.05, 0.8))
		EventBus.boss_phase_changed.emit(self, phase)


func _begin_next_attack() -> void:
	var attacks: Array[BossAttackData] = data.enrage_attacks if phase == 2 and not data.enrage_attacks.is_empty() else data.phase_one_attacks
	if attacks.is_empty():
		attack_cooldown = 1.0
		return
	var attack: BossAttackData = attacks[attack_sequence % attacks.size()]
	attack_sequence += 1
	_execute_attack(attack)


func _execute_attack(attack: BossAttackData) -> void:
	attack_in_progress = true
	velocity = Vector3.ZERO
	locked_target_position = target.global_position
	if character_visual != null:
		character_visual.face_direction(locked_target_position - global_position)
		character_visual.play_action(&"attack", maxf(attack.telegraph_duration, 0.1))
	var telegraph: Node3D = _create_telegraph(attack)
	await get_tree().create_timer(maxf(attack.telegraph_duration, 0.1), false).timeout
	if is_instance_valid(telegraph):
		telegraph.queue_free()
	if defeated or not encounter_active or attack.attack_script == null:
		attack_in_progress = false
		return
	var behavior := attack.attack_script.new() as BossAttack
	if behavior != null:
		await behavior.execute(self, attack)
	attack_in_progress = false
	var phase_multiplier: float = data.enrage_cooldown_multiplier if phase == 2 else 1.0
	attack_cooldown = attack.cooldown * phase_multiplier


func _create_telegraph(attack: BossAttackData) -> Node3D:
	var marker := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = attack.telegraph_color
	material.emission_enabled = true
	material.emission = Color(attack.telegraph_color.r, attack.telegraph_color.g, attack.telegraph_color.b)
	material.emission_energy_multiplier = 1.2
	marker.material_override = material
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(marker)
	if attack.telegraph_shape == &"line":
		var direction: Vector3 = locked_target_position - global_position
		direction.y = 0.0
		direction = direction.normalized()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(float(attack.parameters.get("width", 0.6)), 0.08, attack.attack_range)
		marker.mesh = mesh
		marker.global_position = arena_floor_position(global_position + direction * attack.attack_range * 0.5) + Vector3.UP * 0.1
		marker.look_at(marker.global_position + direction, Vector3.UP)
	else:
		var mesh := CylinderMesh.new()
		mesh.top_radius = attack.attack_range
		mesh.bottom_radius = attack.attack_range
		mesh.height = 0.08
		marker.mesh = mesh
		var targeted: bool = attack.telegraph_shape == &"target" or bool(attack.parameters.get("targeted", false))
		marker.global_position = arena_floor_position(clamp_to_arena(locked_target_position) if targeted else global_position) + Vector3.UP * 0.1
	var tween := marker.create_tween().set_loops()
	tween.tween_property(material, "albedo_color:a", attack.telegraph_color.a * 0.25, 0.2)
	tween.tween_property(material, "albedo_color:a", attack.telegraph_color.a, 0.2)
	return marker


func _update_ground_movement(delta: float) -> void:
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= gravity * delta
	var direction: Vector3 = target.global_position - global_position
	direction.y = 0.0
	var desired := Vector3.ZERO
	if direction.length() > 4.2:
		direction = direction.normalized()
		var candidate: Vector3 = global_position + direction * 1.2
		if _inside_arena(candidate) and _has_ground(candidate):
			desired = direction * _current_movement_speed()
	velocity.x = move_toward(velocity.x, desired.x, data.acceleration * delta)
	velocity.z = move_toward(velocity.z, desired.z, data.acceleration * delta)
	move_and_slide()


func _update_flight(delta: float) -> void:
	var radial: Vector3 = global_position - arena_center
	radial.y = 0.0
	if radial.length_squared() < 0.1:
		radial = Vector3.RIGHT
	var tangent: Vector3 = Vector3.UP.cross(radial.normalized())
	var desired_position: Vector3 = target.global_position + tangent * 7.0
	desired_position = clamp_to_arena(desired_position)
	desired_position.y = arena_center.y + data.hover_height + sin(Time.get_ticks_msec() * 0.002) * 0.8
	var desired_velocity: Vector3 = (desired_position - global_position).normalized() * _current_movement_speed()
	velocity = velocity.move_toward(desired_velocity, data.acceleration * delta)
	move_and_slide()


func _return_toward_home(delta: float) -> void:
	var home: Vector3 = arena_center + Vector3.UP * (data.hover_height if data.is_flying else data.placeholder_size.y * 0.5 + 0.05)
	var offset: Vector3 = home - global_position
	if offset.length() < 0.15:
		velocity = Vector3.ZERO
		return
	velocity = velocity.move_toward(offset.normalized() * _current_movement_speed(), data.acceleration * delta)
	move_and_slide()


func _current_movement_speed() -> float:
	return data.movement_speed * (data.enrage_movement_multiplier if phase == 2 else 1.0) * status_effects.get_movement_multiplier()


func _inside_arena(position: Vector3) -> bool:
	return Vector2(position.x - arena_center.x, position.z - arena_center.z).length() <= arena_radius


func _has_ground(position: Vector3) -> bool:
	var start: Vector3 = position + Vector3.UP * 2.0
	var query := PhysicsRayQueryParameters3D.create(start, start + Vector3.DOWN * 5.0, 1)
	query.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func clamp_to_arena(position: Vector3) -> Vector3:
	var horizontal := Vector2(position.x - arena_center.x, position.z - arena_center.z)
	if horizontal.length() > arena_radius:
		horizontal = horizontal.normalized() * arena_radius
	return Vector3(arena_center.x + horizontal.x, position.y, arena_center.z + horizontal.y)


func arena_floor_position(position: Vector3) -> Vector3:
	return Vector3(position.x, arena_center.y, position.z)


func get_damage_multiplier(damage_type: StringName) -> float:
	return 1.0 - clampf(float(data.resistances.get(damage_type, 0.0)), 0.0, 0.95)


func damage_player_in_radius(center: Vector3, radius: float, amount: float) -> void:
	if not is_instance_valid(target) or target_health == null:
		return
	var horizontal := Vector2(target.global_position.x - center.x, target.global_position.z - center.z)
	if horizontal.length() > radius or absf(target.global_position.y - center.y) > 3.0:
		return
	var query := PhysicsRayQueryParameters3D.create(center + Vector3.UP, target.global_position + Vector3.UP * 0.5, 1)
	query.exclude = [get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit["collider"] == target:
		target_health.take_damage(amount)


func spawn_impact(position: Vector3, radius: float, color: Color) -> void:
	var ring := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.78
	mesh.outer_radius = 1.0
	ring.mesh = mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(ring)
	ring.global_position = arena_floor_position(position) + Vector3.UP * 0.12
	ring.scale = Vector3.ONE * 0.2
	var tween := ring.create_tween().set_parallel(true)
	tween.tween_property(ring, "scale", Vector3.ONE * radius, 0.28)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.28)
	tween.chain().tween_callback(ring.queue_free)


func spawn_projectile(origin: Vector3, destination: Vector3, speed: float, amount: float, color: Color) -> void:
	var projectile := BossProjectile.new()
	get_parent().add_child(projectile)
	projectile.configure(origin, destination, speed, amount, 6.0, self, color)


func fire_beam(destination: Vector3, maximum_distance: float, amount: float, color: Color, width: float) -> void:
	var direction: Vector3 = (destination - global_position).normalized()
	var start: Vector3 = global_position + Vector3.UP * 0.4
	var finish: Vector3 = start + direction * maximum_distance
	var query := PhysicsRayQueryParameters3D.create(start, finish, 1)
	query.exclude = [get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		finish = hit["position"]
		if hit["collider"] == target and target_health != null:
			target_health.take_damage(amount)
	var beam := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, width, start.distance_to(finish))
	beam.mesh = mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = Color(color.r, color.g, color.b)
	material.emission_energy_multiplier = 2.0
	beam.material_override = material
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(beam)
	beam.global_position = start.lerp(finish, 0.5)
	beam.look_at(finish, Vector3.UP)
	var tween := beam.create_tween()
	tween.tween_property(material, "albedo_color:a", 0.0, 0.3)
	tween.tween_callback(beam.queue_free)


func perform_charge(direction: Vector3, distance: float, speed: float, amount: float) -> void:
	var traveled: float = 0.0
	var dealt_damage: bool = false
	while traveled < distance and encounter_active and not defeated:
		await get_tree().physics_frame
		var delta: float = get_physics_process_delta_time()
		var candidate: Vector3 = global_position + direction * speed * delta
		if not _inside_arena(candidate) or not _has_ground(candidate):
			break
		velocity = direction * speed
		velocity.y = -0.5
		move_and_slide()
		traveled += speed * delta
		if not dealt_damage and global_position.distance_to(target.global_position) <= 2.4:
			target_health.take_damage(amount)
			dealt_damage = true
	velocity = Vector3.ZERO


func move_to_position(destination: Vector3, speed_multiplier: float) -> void:
	var timeout: float = 2.2
	while timeout > 0.0 and encounter_active and not defeated:
		await get_tree().physics_frame
		var offset: Vector3 = destination - global_position
		if offset.length() < 0.5:
			break
		var delta: float = get_physics_process_delta_time()
		velocity = offset.normalized() * _current_movement_speed() * speed_multiplier
		move_and_slide()
		timeout -= delta
	velocity = Vector3.ZERO


func _handle_contact_damage() -> void:
	if contact_cooldown > 0.0 or target_health == null:
		return
	for index: int in range(get_slide_collision_count()):
		if get_slide_collision(index).get_collider() == target:
			target_health.take_damage(data.contact_damage)
			contact_cooldown = 1.0
			return


func _on_damaged(_amount: float) -> void:
	if not encounter_active and not defeated:
		_activate_encounter()


func _on_health_changed(current: float, maximum: float) -> void:
	if encounter_active:
		EventBus.boss_health_changed.emit(self, current, maximum)


func _on_died() -> void:
	if defeated:
		return
	defeated = true
	encounter_active = false
	attack_in_progress = false
	velocity = Vector3.ZERO
	EventBus.boss_health_changed.emit(self, 0.0, health.max_health)
	EventBus.boss_defeated.emit(data.id)
	EventBus.boss_encounter_ended.emit(self)
	_spawn_rewards()
	visual.hide()
	collision.set_deferred("disabled", true)
	set_physics_process(false)
	var death_duration: float = character_visual.play_death() if character_visual != null else 0.0
	if death_duration > 0.0:
		await get_tree().create_timer(death_duration, false).timeout
	queue_free.call_deferred()


func _spawn_rewards() -> void:
	if is_instance_valid(target):
		var pickup := XPPickup.new()
		pickup.xp_amount = data.xp_reward
		pickup.target = target
		get_parent().add_child(pickup)
		pickup.global_position = arena_floor_position(global_position) + Vector3.UP * 0.5
		var gold_pickup := GoldPickup.new()
		gold_pickup.amount = randi_range(data.minimum_gold_reward, maxi(data.maximum_gold_reward, data.minimum_gold_reward))
		gold_pickup.target = target
		get_parent().add_child(gold_pickup)
		gold_pickup.global_position = arena_floor_position(global_position) + Vector3(1.0, 0.45, 0.0)
	var chest := TREASURE_CHEST_SCENE.instantiate() as TreasureChest
	if chest == null:
		return
	var manager := get_tree().current_scene.get_node_or_null("Systems/GameManager") as GameManager
	var reward_seed: int = hash("%s:%d" % [data.id, manager.run_seed if manager != null else 0])
	chest.configure(TreasureChest.ChestType.BOSS, StringName("boss_chest_%s" % data.id), BOSS_LOOT_TABLE, reward_seed, target)
	get_parent().add_child(chest)
	chest.global_position = arena_floor_position(global_position) + Vector3.UP * 0.05
