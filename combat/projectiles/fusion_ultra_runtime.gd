class_name FusionUltraRuntime
extends Node3D

var controller: WeaponController
var weapon: WeaponInstance
var target: Node3D
var mode: StringName
var direction: Vector3
var age: float = 0.0
var life: float = 5.0
var speed: float = 15.0
var attack_timer: float = 0.0
var cooldown: float = 0.0
var hit_ids: Dictionary = {}
var visual: MeshInstance3D
var orbit_visuals: Array[MeshInstance3D] = []
var companions: Array[Dictionary] = []


func configure_projectile(source: WeaponController, instance: WeaponInstance, tracked: Node3D, index: int, count: int) -> void:
	controller = source; weapon = instance; target = tracked; mode = instance.data.id
	global_position = source.player.global_position + Vector3.UP * 0.5
	var offset: float = (float(index) - float(count - 1) * 0.5) * 0.16
	direction = (target.global_position + Vector3.UP * 0.3 - global_position).normalized().rotated(Vector3.UP, offset)
	_create_visual()
	if mode == &"mud_avalanche": speed = 13.0
	elif mode == &"blade_tempest": speed = 24.0
	else: speed = 14.0
	EventBus.run_ended.connect(_on_run_ended)


func configure_persistent(source: WeaponController, instance: WeaponInstance) -> void:
	controller = source; weapon = instance; mode = instance.data.id
	global_position = source.player.global_position
	if mode == &"arcane_legion": _create_legion()
	else: _create_orbit()
	EventBus.run_ended.connect(_on_run_ended)


func _physics_process(delta: float) -> void:
	if not _valid(): _cleanup(); return
	age += delta; cooldown = maxf(cooldown - delta, 0.0)
	match mode:
		&"mud_avalanche": _process_homing(delta, true)
		&"blade_tempest": _process_blade(delta)
		&"arcane_cataclysm": _process_homing(delta, false)
		&"mud_avalanche_field": _process_mud_field(delta)
		&"blade_tempest_orbit": _process_blade_orbit(delta)
		&"arcane_cataclysm_orbit": _process_magic_orbit(delta)
		&"arcane_legion": _process_legion(delta)
		&"mud_fragment": _process_mud_fragment(delta)


func _process_homing(delta: float, mud: bool) -> void:
	if not is_instance_valid(target) or not controller.is_enemy_alive(target):
		target = controller.find_nearest_enemy(controller.get_living_enemies(), global_position, controller.get_attack_range(weapon))
		if not is_instance_valid(target): queue_free(); return
	direction = direction.slerp((target.global_position + Vector3.UP * 0.3 - global_position).normalized(), minf(delta * 4.0, 1.0)).normalized()
	global_position += direction * speed * delta
	if global_position.distance_to(target.global_position) < 0.65:
		if mud: _mud_impact()
		else: _area_hit(3.2, 1.0)
		queue_free()
	elif age >= life: queue_free()


func _mud_impact() -> void:
	_area_hit(3.0, 1.0)
	var field := FusionUltraRuntime.new(); get_tree().current_scene.add_child(field)
	field.controller = controller; field.weapon = weapon; field.mode = &"mud_avalanche_field"; field.global_position = global_position; field.life = 4.0
	field._create_visual(); field.scale = Vector3(5.0, 0.15, 5.0); EventBus.run_ended.connect(field._on_run_ended)
	var candidates: Array[Node3D] = controller.get_living_enemies()
	for index: int in range(mini(3, candidates.size())):
		var enemy: Node3D = controller.find_nearest_enemy(candidates, global_position, 8.0)
		if not is_instance_valid(enemy): break
		candidates.erase(enemy)
		var fragment := FusionUltraRuntime.new(); get_tree().current_scene.add_child(fragment)
		fragment.configure_projectile(controller, weapon, enemy, index, 3); fragment.mode = &"mud_fragment"; fragment.scale = Vector3.ONE * 0.55


func _process_mud_fragment(delta: float) -> void:
	if not is_instance_valid(target) or not controller.is_enemy_alive(target): queue_free(); return
	direction = (target.global_position + Vector3.UP * 0.25 - global_position).normalized()
	global_position += direction * 18.0 * delta
	if global_position.distance_to(target.global_position) < 0.55:
		controller.damage_enemy(target, weapon, 0.35); queue_free()
	elif age >= 2.0: queue_free()


func _process_mud_field(delta: float) -> void:
	attack_timer -= delta
	if attack_timer <= 0.0:
		for enemy: Node3D in controller.get_living_enemies():
			if enemy.global_position.distance_to(global_position) > 3.2: continue
			controller.damage_enemy(enemy, weapon, 0.18 * controller.stats.get_value(PlayerStats.AREA_DAMAGE))
			var effects := enemy.get_node_or_null("StatusEffectController") as StatusEffectController
			if effects != null:
				var strength: float = minf(0.5 + controller.stats.get_value(PlayerStats.SLOW_STRENGTH), 0.75)
				effects.apply_slow(&"mud_avalanche", 1.0 - strength, 0.8 * controller.stats.get_value(PlayerStats.SLOW_DURATION))
		attack_timer = 0.55
	if age >= life: queue_free()


func _process_blade(delta: float) -> void:
	var movement_scale: float = clampf(1.0 + controller.player.get_real_velocity().length() * 0.02, 1.0, 1.4)
	var previous: Vector3 = global_position; global_position += direction * speed * delta
	for enemy: Node3D in controller.get_living_enemies():
		if hit_ids.has(enemy.get_instance_id()): continue
		if _segment_distance(enemy.global_position, previous, global_position) < 0.6:
			controller.damage_enemy(enemy, weapon, movement_scale); hit_ids[enemy.get_instance_id()] = true
	if age >= life or global_position.distance_to(controller.player.global_position) > controller.get_attack_range(weapon) + 4.0: queue_free()


func _process_blade_orbit(delta: float) -> void:
	global_position = controller.player.global_position
	for index: int in range(orbit_visuals.size()):
		var angle: float = age * 2.4 + TAU * float(index) / 12.0
		orbit_visuals[index].position = Vector3(cos(angle) * 1.25, 0.65 + sin(angle * 2.0) * 0.12, sin(angle) * 1.25)
	if float(controller.movement.get("dash_timer")) > 0.0 and cooldown <= 0.0:
		cooldown = 2.0
		var enemies: Array[Node3D] = controller.get_living_enemies()
		for index: int in range(mini(5, enemies.size())):
			var blade := FusionUltraRuntime.new(); get_tree().current_scene.add_child(blade)
			blade.configure_projectile(controller, weapon, enemies[index], index, mini(5, enemies.size()))


func _process_magic_orbit(_delta: float) -> void:
	global_position = controller.player.global_position
	for index: int in range(orbit_visuals.size()):
		var angle: float = -age * 1.5 + TAU * float(index) / float(orbit_visuals.size())
		orbit_visuals[index].position = Vector3(cos(angle) * 1.4, 0.7, sin(angle) * 1.4)


func _process_legion(delta: float) -> void:
	global_position = controller.player.global_position
	for index: int in range(companions.size()):
		var state: Dictionary = companions[index]
		state["timer"] = float(state["timer"]) - delta
		if float(state["respawn"]) > 0.0:
			state["respawn"] = float(state["respawn"]) - delta; (state["visual"] as MeshInstance3D).visible = false; companions[index] = state; continue
		var companion := state["visual"] as MeshInstance3D; companion.visible = true
		var enemy: Node3D = controller.find_nearest_enemy(controller.get_living_enemies(), companion.global_position, 12.0)
		var desired: Vector3 = controller.player.global_position + Vector3(cos(TAU * index / 3.0) * 1.5, 0.4, sin(TAU * index / 3.0) * 1.5)
		if is_instance_valid(enemy): desired = enemy.global_position + Vector3.UP * 0.3
		companion.global_position = companion.global_position.move_toward(desired, delta * float(state["speed"]))
		if is_instance_valid(enemy) and float(state["timer"]) <= 0.0 and companion.global_position.distance_to(enemy.global_position) <= float(state["range"]):
			controller.damage_enemy(enemy, weapon, float(state["damage"]) * controller.stats.get_value(PlayerStats.COMPANION_DAMAGE)); state["timer"] = float(state["interval"])
		for hostile: Node3D in controller.get_living_enemies():
			if hostile.global_position.distance_to(companion.global_position) < 0.75: state["hp"] = float(state["hp"]) - 5.0 * float(state["defense"]) * delta
		if float(state["hp"]) <= 0.0:
			state["hp"] = float(state["max_hp"]); state["respawn"] = 20.0 * controller.stats.get_value(PlayerStats.COMPANION_RESPAWN)
		companions[index] = state


func _create_orbit() -> void:
	mode = &"blade_tempest_orbit" if mode == &"blade_tempest" else &"arcane_cataclysm_orbit"
	var count: int = 12 if mode == &"blade_tempest_orbit" else 3 + floori(float(weapon.level) / 2.0)
	for index: int in range(count):
		var mesh_instance := MeshInstance3D.new(); var mesh := PrismMesh.new(); mesh.size = Vector3(0.12, 0.35, 0.55)
		var material := StandardMaterial3D.new(); material.albedo_color = Color("#D8F8FF") if mode == &"blade_tempest_orbit" else Color("#8E55FF"); material.emission_enabled = true; material.emission = material.albedo_color
		mesh.material = material; mesh_instance.mesh = mesh; add_child(mesh_instance); orbit_visuals.append(mesh_instance)


func _create_legion() -> void:
	var specs: Array[Dictionary] = [{"hp": 420.0, "damage": 0.7, "speed": 4.0, "range": 1.4, "interval": 1.0, "defense": 0.55, "color": Color("#7180A8")}, {"hp": 220.0, "damage": 1.1, "speed": 7.0, "range": 1.5, "interval": 0.5, "defense": 0.85, "color": Color("#B45CFF")}, {"hp": 180.0, "damage": 0.85, "speed": 5.0, "range": 8.0, "interval": 0.9, "defense": 1.0, "color": Color("#55C8FF")}]
	for spec: Dictionary in specs:
		var companion := MeshInstance3D.new(); var mesh := BoxMesh.new(); mesh.size = Vector3(0.55, 0.7, 0.55); var material := StandardMaterial3D.new(); material.albedo_color = spec["color"]; mesh.material = material; companion.mesh = mesh; get_tree().current_scene.add_child(companion); companion.global_position = controller.player.global_position
		var hp: float = float(spec["hp"]) * controller.stats.get_value(PlayerStats.COMPANION_HEALTH); spec.merge({"visual": companion, "max_hp": hp, "hp": hp, "timer": 0.0, "respawn": 0.0}); companions.append(spec)


func _create_visual() -> void:
	visual = MeshInstance3D.new(); var mesh := SphereMesh.new(); mesh.radius = 0.24; mesh.height = 0.48; var material := StandardMaterial3D.new(); material.albedo_color = Color("#76502D") if mode == &"mud_avalanche" else Color("#A56CFF"); material.emission_enabled = true; material.emission = material.albedo_color; mesh.material = material; visual.mesh = mesh; add_child(visual)


func _area_hit(base_radius: float, scale: float) -> void:
	var radius: float = base_radius * controller.stats.get_value(PlayerStats.EXPLOSION_RADIUS)
	for enemy: Node3D in controller.get_living_enemies():
		if enemy.global_position.distance_to(global_position) <= radius: controller.damage_enemy(enemy, weapon, scale * controller.stats.get_value(PlayerStats.AREA_DAMAGE))
	controller.spawn_shockwave_effect(radius, Color("#8E55FF"), global_position)


func _valid() -> bool:
	return is_instance_valid(controller) and weapon != null and weapon in controller.inventory.weapons


func _segment_distance(point: Vector3, start: Vector3, finish: Vector3) -> float:
	var segment: Vector3 = finish - start
	if segment.length_squared() < 0.0001: return point.distance_to(start)
	return point.distance_to(start + segment * clampf((point - start).dot(segment) / segment.length_squared(), 0.0, 1.0))


func _on_run_ended(_reason: String) -> void:
	_cleanup()


func _cleanup() -> void:
	for state: Dictionary in companions:
		var companion := state.get("visual") as MeshInstance3D
		if is_instance_valid(companion): companion.queue_free()
	queue_free()
