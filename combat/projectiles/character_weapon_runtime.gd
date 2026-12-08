class_name CharacterWeaponRuntime
extends Node3D

var controller: WeaponController
var weapon: WeaponInstance
var target: Node3D
var mode: StringName
var direction: Vector3 = Vector3.FORWARD
var speed: float = 12.0
var life: float = 5.0
var age: float = 0.0
var hit_ids: Dictionary = {}
var hit_count: int = 0
var damage_scale: float = 1.0
var attack_timer: float = 0.0
var respawn_timer: float = 0.0
var health: float = 0.0
var max_health: float = 0.0
var visual: MeshInstance3D
var line: MeshInstance3D
var last_player_direction: Vector3 = Vector3.FORWARD
var card_suit: int = 0
var familiar_level: int = 0
var returning: bool = false
var travelled: float = 0.0
var chain_depth: int = 0
var instance_damage_scale: float = 1.0
var contact_cooldowns: Dictionary = {}
var orbit_blades: Array[MeshInstance3D] = []
var generation: int = 0


func configure_attack(source: WeaponController, instance: WeaponInstance, tracked: Node3D, index: int, count: int) -> void:
	controller = source
	weapon = instance
	target = tracked
	mode = instance.data.id
	global_position = source.player.global_position + Vector3.UP * 0.35
	_create_visual()
	if mode == &"death_spinner":
		visual.hide()
	match mode:
		&"angry_turnip":
			speed = 13.0; life = 5.0
		&"pocket_mole":
			speed = 10.0; life = 4.0; global_position.y -= 0.35
		&"paper_squadron":
			speed = minf(13.0 + float(source.movement.get("air_time")) * 1.4, 22.0); life = 4.0
		&"deck_of_chaos":
			speed = 18.0; life = 3.5
			card_suit = randi_range(0, 3)
		&"battery_bomb":
			life = 8.0; global_position = source.player.global_position + Vector3(0, 0.1, 0)
		&"static_fur":
			speed = 15.0; life = 4.0
			var angle: float = TAU * float(index) / float(count)
			direction = Vector3(cos(angle), 0.0, sin(angle))
		&"duck_destroy":
			speed = 11.0; life = 5.0
		&"ricochet":
			speed = 16.0; life = 6.0
			var offset: float = (float(index) - float(count - 1) * 0.5) * 0.18
			direction = (target.global_position + Vector3.UP * 0.3 - global_position).normalized().rotated(Vector3.UP, offset) if is_instance_valid(target) else -source.player.global_transform.basis.z
			visual.scale = Vector3.ONE * (0.8 + instance.level * 0.1)
	EventBus.run_ended.connect(_on_run_ended)


func configure_persistent(source: WeaponController, instance: WeaponInstance) -> void:
	controller = source
	weapon = instance
	mode = instance.data.id
	global_position = source.player.global_position
	_create_visual()
	if mode == &"death_spinner":
		visual.hide()
	if mode == &"arcane_familiar":
		_refresh_familiar_stats()
	EventBus.run_ended.connect(_on_run_ended)


func _physics_process(delta: float) -> void:
	if not _weapon_valid():
		queue_free()
		return
	age += delta
	match mode:
		&"angry_turnip": _process_turnip(delta)
		&"pocket_mole": _process_mole(delta)
		&"paper_squadron": _process_projectile(delta, true, true)
		&"deck_of_chaos": _process_card(delta)
		&"battery_bomb": _process_mine(delta)
		&"static_fur": _process_fur(delta)
		&"killer_kite": _process_kite(delta)
		&"arcane_familiar": _process_familiar(delta)
		&"battery_field": _process_battery_field(delta)
		&"death_spinner": _process_spinner(delta)
		&"duck_destroy": _process_duck(delta)
		&"ricochet": _process_ricochet(delta)


func _process_turnip(delta: float) -> void:
	if not is_instance_valid(target) or not controller.is_enemy_alive(target):
		target = _nearest_unhit(12.0)
	if target == null or age >= life:
		_explode(2.2 + weapon.level * 0.18, damage_scale)
		return
	direction = (target.global_position + Vector3.UP * 0.35 - global_position).normalized()
	global_position += direction * speed * delta
	global_position.y += sin(age * 12.0) * delta * 1.5
	if global_position.distance_to(target.global_position) < 0.65:
		_hit(target, damage_scale)
		if weapon.data.id == &"vegetable_apocalypse" and generation == 0:
			_spawn_turnip_children()
		hit_ids[target.get_instance_id()] = true
		hit_count += 1
		damage_scale = minf(damage_scale + 0.2, 1.8)
		if hit_count >= mini(2 + weapon.level, 6):
			_explode(2.2 + weapon.level * 0.18, damage_scale)
		else:
			target = _nearest_unhit(12.0)


func _process_mole(delta: float) -> void:
	if not is_instance_valid(target) or not controller.is_enemy_alive(target):
		queue_free(); return
	var flat_target := Vector3(target.global_position.x, global_position.y, target.global_position.z)
	global_position = global_position.move_toward(flat_target, speed * delta)
	if global_position.distance_to(flat_target) < 0.4 or age > 2.5:
		global_position.y = target.global_position.y + 0.15
		_explode(2.4 + weapon.level * 0.2, 1.0)
		for enemy: Node3D in controller.get_living_enemies():
			if enemy.global_position.distance_to(global_position) < 2.8 and enemy is CharacterBody3D:
				(enemy as CharacterBody3D).velocity.y = maxf((enemy as CharacterBody3D).velocity.y, 4.0)


func _process_projectile(delta: float, homing: bool, piercing: bool) -> void:
	if homing and (not is_instance_valid(target) or not controller.is_enemy_alive(target)):
		target = _nearest_unhit(controller.get_attack_range(weapon))
		if not is_instance_valid(target):
			queue_free()
			return
	if homing:
		direction = direction.slerp((target.global_position + Vector3.UP * 0.3 - global_position).normalized(), minf(delta * 4.0, 1.0)).normalized()
	elif direction.length_squared() < 0.1:
		direction = -controller.player.global_transform.basis.z
	var previous: Vector3 = global_position
	global_position += direction * speed * delta
	for enemy: Node3D in controller.get_living_enemies():
		if hit_ids.has(enemy.get_instance_id()): continue
		if _distance_to_segment(enemy.global_position, previous, global_position) < 0.55:
			_hit(enemy, 1.0); hit_ids[enemy.get_instance_id()] = true
			if not piercing: queue_free(); return
	if age >= life or global_position.distance_to(controller.player.global_position) > controller.get_attack_range(weapon) + 5.0:
		queue_free()


func _process_card(delta: float) -> void:
	if not is_instance_valid(target) or not controller.is_enemy_alive(target):
		target = _nearest_unhit(controller.get_attack_range(weapon))
		if not is_instance_valid(target): queue_free(); return
	direction = (target.global_position + Vector3.UP * 0.3 - global_position).normalized()
	global_position += direction * speed * delta
	if global_position.distance_to(target.global_position) > 0.6: return
	var suit: int = card_suit
	match suit:
		0:
			_hit(target, 1.0); controller.player_health.heal(1.5 + weapon.level * 0.5)
		1: _hit(target, 1.8)
		2: _explode(2.0 + weapon.level * 0.18, 0.9)
		3:
			_hit(target, 1.0); hit_ids[target.get_instance_id()] = true; target = null; direction.y = 0.0; mode = &"paper_squadron"; life = age + 1.5
	if suit != 3: queue_free()


func _process_mine(delta: float) -> void:
	attack_timer = maxf(attack_timer - delta, 0.0)
	if age >= life: queue_free(); return
	var nearby: Node3D = controller.find_nearest_enemy(controller.get_living_enemies(), global_position, 2.1)
	if nearby == null: return
	_detonate_mine()
	if weapon.level >= 4:
		_chain_mines()
	queue_free()


func _process_battery_field(delta: float) -> void:
	attack_timer -= delta
	if attack_timer <= 0.0:
		for enemy: Node3D in controller.get_living_enemies():
			if enemy.global_position.distance_to(global_position) <= 2.6:
				_hit(enemy, 0.28)
		attack_timer = 0.65
	if age >= life:
		queue_free()


func _process_fur(delta: float) -> void:
	var next: Vector3 = global_position + direction * speed * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, next, 1)
	query.exclude = [controller.player.get_rid()]
	var collision: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if not collision.is_empty():
		var enemy := collision["collider"] as Node3D
		if enemy != null and controller.is_enemy_alive(enemy) and not hit_ids.has(enemy.get_instance_id()):
			_hit(enemy, 1.0); hit_ids[enemy.get_instance_id()] = true
		else:
			var normal: Vector3 = collision.get("normal", Vector3.UP)
			direction = direction.bounce(normal).normalized()
			hit_count += 1
	global_position = next
	if age >= life or hit_count >= 2 + weapon.level / 2: queue_free()


func _process_duck(delta: float) -> void:
	if not is_instance_valid(target) or not controller.is_enemy_alive(target):
		target = _nearest_unhit(controller.get_attack_range(weapon))
		if not is_instance_valid(target): queue_free(); return
	direction = direction.slerp((target.global_position + Vector3.UP * 0.25 - global_position).normalized(), minf(delta * 5.0, 1.0)).normalized()
	global_position += direction * speed * delta
	if global_position.distance_to(target.global_position) < 0.65:
		_explode(2.4 + weapon.level * 0.16, instance_damage_scale)
		if chain_depth == 0 and weapon.level >= 3:
			_spawn_small_ducks(mini(weapon.level - 2, 3))
	if age >= life: queue_free()


func _spawn_small_ducks(count: int) -> void:
	var candidates: Array[Node3D] = controller.get_living_enemies()
	for index: int in range(mini(count, candidates.size())):
		var next_target: Node3D = controller.find_nearest_enemy(candidates, global_position, controller.get_attack_range(weapon))
		if not is_instance_valid(next_target): break
		candidates.erase(next_target)
		var duck := CharacterWeaponRuntime.new()
		get_tree().current_scene.add_child(duck)
		duck.configure_attack(controller, weapon, next_target, 0, 1)
		duck.global_position = global_position
		duck.chain_depth = 1
		duck.instance_damage_scale = 0.55
		duck.scale = Vector3.ONE * 0.65


func _process_ricochet(delta: float) -> void:
	if not returning and travelled >= controller.get_attack_range(weapon):
		returning = true
		hit_ids.clear()
	if returning:
		direction = (controller.player.global_position + Vector3.UP * 0.35 - global_position).normalized()
	elif is_instance_valid(target) and controller.is_enemy_alive(target):
		direction = direction.slerp((target.global_position + Vector3.UP * 0.3 - global_position).normalized(), minf(delta * 2.5, 1.0)).normalized()
	var previous: Vector3 = global_position
	var step: Vector3 = direction * speed * delta
	global_position += step
	travelled += step.length() if not returning else 0.0
	rotation.y += delta * 14.0
	for enemy: Node3D in controller.get_living_enemies():
		if hit_ids.has(enemy.get_instance_id()): continue
		if _distance_to_segment(enemy.global_position, previous, global_position) < 0.55 * scale.x:
			_hit(enemy, instance_damage_scale); hit_ids[enemy.get_instance_id()] = true
	if returning and global_position.distance_to(controller.player.global_position) < 0.7: queue_free()
	elif age >= life: queue_free()


func _process_spinner(delta: float) -> void:
	var doom: bool = weapon.data.id == &"lawnmower_of_doom"
	var count: int = 10 if doom else mini(weapon.level, 5)
	while orbit_blades.size() < count:
		var blade := MeshInstance3D.new()
		var mesh := CylinderMesh.new(); mesh.top_radius = 0.34; mesh.bottom_radius = 0.34; mesh.height = 0.08
		var material := StandardMaterial3D.new(); material.albedo_color = Color("#BFC8CF"); material.metallic = 0.8
		mesh.material = material; blade.mesh = mesh; blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(blade); orbit_blades.append(blade)
	global_position = controller.player.global_position
	var radius: float = 1.55 + weapon.level * 0.16
	var size_scale: float = 0.8 + weapon.level * 0.1
	for index: int in range(orbit_blades.size()):
		var ring_sign: float = -1.0 if doom and index >= count / 2 else 1.0
		var ring_radius: float = radius + (0.65 if doom and index >= count / 2 else 0.0)
		var angle: float = age * (2.1 + weapon.level * 0.18) * ring_sign + TAU * float(index) / float(count / 2 if doom else count)
		orbit_blades[index].position = Vector3(cos(angle) * ring_radius, 0.55, sin(angle) * ring_radius)
		orbit_blades[index].scale = Vector3.ONE * size_scale
		orbit_blades[index].rotation.y = -age * 10.0
	for id: Variant in contact_cooldowns.keys():
		contact_cooldowns[id] = maxf(float(contact_cooldowns[id]) - delta, 0.0)
	for enemy: Node3D in controller.get_living_enemies():
		if float(contact_cooldowns.get(enemy.get_instance_id(), 0.0)) > 0.0: continue
		for blade: MeshInstance3D in orbit_blades:
			if enemy.global_position.distance_to(blade.global_position) <= 0.65 * size_scale:
				_hit(enemy, 1.0); contact_cooldowns[enemy.get_instance_id()] = 0.55; break


func _spawn_turnip_children() -> void:
	for index: int in range(2):
		var next_target: Node3D = _nearest_unhit(10.0)
		if not is_instance_valid(next_target): return
		var child := CharacterWeaponRuntime.new(); get_tree().current_scene.add_child(child)
		child.configure_attack(controller, weapon, next_target, index, 2); child.mode = &"angry_turnip"; child.generation = 1; child.scale = Vector3.ONE * 0.55; child.damage_scale = 0.45


func _process_kite(delta: float) -> void:
	var velocity: Vector3 = controller.player.get_real_velocity(); velocity.y = 0.0
	if velocity.length() > 0.3: last_player_direction = velocity.normalized()
	var reach: float = minf(2.5 + velocity.length() * 0.08 + weapon.level * 0.2, 5.0)
	var desired: Vector3 = controller.player.global_position - last_player_direction * reach + Vector3.UP * 0.8
	global_position = global_position.lerp(desired, minf(delta * 5.0, 1.0))
	_update_line(controller.player.global_position + Vector3.UP * 0.7, global_position)
	attack_timer -= delta
	if attack_timer <= 0.0:
		for enemy: Node3D in controller.get_living_enemies():
			if enemy.global_position.distance_to(global_position) < 0.9:
				_hit(enemy, 1.0); attack_timer = 0.45; break


func _process_familiar(delta: float) -> void:
	if familiar_level != weapon.level and respawn_timer <= 0.0:
		var ratio: float = health / maxf(max_health, 1.0)
		_refresh_familiar_stats()
		health *= ratio
	if respawn_timer > 0.0:
		respawn_timer -= delta; visual.visible = false
		if respawn_timer <= 0.0: _refresh_familiar_stats(); visual.visible = true
		return
	if health <= 0.0:
		respawn_timer = 20.0 * controller.stats.get_value(PlayerStats.COMPANION_RESPAWN); return
	var enemy: Node3D = controller.find_nearest_enemy(controller.get_living_enemies(), global_position, 9.0)
	var destination: Vector3 = controller.player.global_position + Vector3(1.2, 0.2, 0.0)
	if enemy != null: destination = enemy.global_position
	if global_position.distance_to(controller.player.global_position) > 14.0:
		global_position = controller.player.global_position + Vector3.UP * 0.3
	else:
		var horizontal := Vector3(destination.x, global_position.y, destination.z)
		global_position = global_position.move_toward(horizontal, delta * (5.0 + weapon.level * 0.4))
	attack_timer -= delta
	if enemy != null and global_position.distance_to(enemy.global_position) < 1.3 and attack_timer <= 0.0:
		_hit(enemy, controller.stats.get_value(PlayerStats.COMPANION_DAMAGE))
		if weapon.level >= 4: _explode(1.8, 0.55, false)
		attack_timer = 0.45 if weapon.level >= 5 else 0.9
	# Nearby hostile contact is redirected as bounded familiar damage.
	for hostile: Node3D in controller.get_living_enemies():
		if hostile.global_position.distance_to(global_position) < 0.75:
			health -= 6.0 * (1.0 - minf((weapon.level - 1) * 0.05, 0.2)) * delta


func _refresh_familiar_stats() -> void:
	familiar_level = weapon.level
	max_health = [100.0, 155.0, 215.0, 280.0, 350.0][weapon.level - 1] * controller.stats.get_value(PlayerStats.COMPANION_HEALTH)
	health = max_health


func _hit(enemy: Node3D, multiplier: float) -> void:
	controller.damage_enemy(enemy, weapon, multiplier)


func _explode(radius: float, multiplier: float, remove: bool = true) -> void:
	radius *= controller.stats.get_value(PlayerStats.EXPLOSION_RADIUS)
	multiplier *= controller.stats.get_value(PlayerStats.AREA_DAMAGE)
	for enemy: Node3D in controller.get_living_enemies():
		if enemy.global_position.distance_to(global_position) <= radius:
			_hit(enemy, multiplier)
	controller.spawn_shockwave_effect(radius, _color(), global_position)
	if remove: queue_free()


func _spawn_damage_field() -> void:
	var field := CharacterWeaponRuntime.new()
	get_tree().current_scene.add_child(field)
	field.controller = controller; field.weapon = weapon; field.mode = &"battery_field"; field.global_position = global_position
	field.life = 3.0 + weapon.level * 0.3; field._create_visual()
	EventBus.run_ended.connect(field._on_run_ended)


func _detonate_mine() -> void:
	_explode(2.8 + weapon.level * 0.18, 1.0, false)
	_spawn_damage_field()


func _chain_mines() -> void:
	var chained: int = 0
	for node: Node in get_tree().get_nodes_in_group("battery_mines"):
		if node != self and node is CharacterWeaponRuntime and (node as Node3D).global_position.distance_to(global_position) < 5.0:
			(node as CharacterWeaponRuntime)._detonate_mine(); (node as CharacterWeaponRuntime).queue_free(); chained += 1
			if chained >= weapon.level - 3: break


func _nearest_unhit(radius: float) -> Node3D:
	var candidates: Array[Node3D] = []
	for enemy: Node3D in controller.get_living_enemies():
		if not hit_ids.has(enemy.get_instance_id()): candidates.append(enemy)
	return controller.find_nearest_enemy(candidates, global_position, radius)


func _create_visual() -> void:
	visual = MeshInstance3D.new()
	var mesh := BoxMesh.new(); mesh.size = Vector3(0.35, 0.22, 0.5)
	var material := StandardMaterial3D.new(); material.albedo_color = _color(); material.emission_enabled = true; material.emission = _color() * 0.55
	mesh.material = material; visual.mesh = mesh; visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(visual)
	if mode == &"battery_bomb": add_to_group("battery_mines")
	if mode == &"killer_kite":
		line = MeshInstance3D.new(); add_child(line)


func _update_line(start: Vector3, finish: Vector3) -> void:
	if line == null: return
	var mesh := BoxMesh.new(); mesh.size = Vector3(0.025, 0.025, start.distance_to(finish)); line.mesh = mesh
	line.global_position = (start + finish) * 0.5; line.look_at(finish, Vector3.UP)


func _weapon_valid() -> bool:
	return is_instance_valid(controller) and weapon != null and weapon in controller.inventory.weapons


func _color() -> Color:
	match mode:
		&"angry_turnip", &"pocket_mole": return Color("#9DBB45")
		&"paper_squadron", &"killer_kite": return Color("#D8F4FF")
		&"deck_of_chaos", &"arcane_familiar": return Color("#9B62FF")
		&"duck_destroy": return Color("#FFD84D")
		&"ricochet": return Color("#E57245")
		_: return Color("#55D8FF")


func _distance_to_segment(point: Vector3, start: Vector3, finish: Vector3) -> float:
	var segment: Vector3 = finish - start
	if segment.length_squared() < 0.0001: return point.distance_to(start)
	var t: float = clampf((point - start).dot(segment) / segment.length_squared(), 0.0, 1.0)
	return point.distance_to(start + segment * t)


func _on_run_ended(_reason: String) -> void:
	queue_free()
