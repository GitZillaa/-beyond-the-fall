class_name ZapperController
extends Node

@export var stationary_delay: float = 2.0
@export var stationary_speed_penalty: float = 0.3
@export var charge_per_meter: float = 1.0
@export var shockwave_damage: float = 40.0
@export var shockwave_radius: float = 6.0

var active: bool = false
var static_charge: float = 0.0
var stationary_time: float = 0.0
var stationary_penalty_active: bool = false
var last_position: Vector3
var sparks: CPUParticles3D

@onready var player: CharacterBody3D = get_parent()
@onready var stats: PlayerStats = $"../PlayerStats"
@onready var weapons: WeaponController = $"../WeaponController"
@onready var placeholder: MeshInstance3D = $"../MeshInstance3D"


func _ready() -> void:
	_create_sparks()
	last_position = player.global_position
	EventBus.run_started.connect(_on_run_started)
	EventBus.run_ended.connect(_on_run_ended)


func _process(delta: float) -> void:
	if not active:
		last_position = player.global_position
		return
	var displacement := Vector2(player.global_position.x - last_position.x, player.global_position.z - last_position.z)
	var distance: float = displacement.length()
	last_position = player.global_position
	if distance <= 3.0:
		static_charge = minf(static_charge + distance * charge_per_meter, 100.0)
	if distance > 0.015:
		stationary_time = 0.0
		_set_stationary_penalty(false)
	else:
		stationary_time += delta
		if stationary_time >= stationary_delay:
			_set_stationary_penalty(true)
	if static_charge >= 100.0:
		_release_static_charge()
	sparks.emitting = static_charge > 0.0


func _release_static_charge() -> void:
	static_charge = 0.0
	var damage: float = shockwave_damage * stats.get_value(PlayerStats.ELECTRIC_DAMAGE)
	for enemy: Node3D in weapons.get_living_enemies():
		if enemy.global_position.distance_to(player.global_position) > shockwave_radius:
			continue
		var health := enemy.get_node_or_null("HealthComponent") as HealthComponent
		if health == null:
			continue
		var before: float = health.current_health
		health.take_damage(damage)
		var dealt: float = before - health.current_health
		if dealt > 0.0:
			EventBus.damage_dealt.emit(dealt, enemy.global_position, false)
	weapons.spawn_shockwave_effect(shockwave_radius, Color(0.45, 0.82, 1.0, 0.86))
	sparks.restart()


func _set_stationary_penalty(enabled: bool) -> void:
	if stationary_penalty_active == enabled:
		return
	stationary_penalty_active = enabled
	if enabled:
		stats.set_modifier(PlayerStats.ATTACK_SPEED, &"zapper_stationary", 0.0, -stationary_speed_penalty)
	else:
		stats.remove_modifier(PlayerStats.ATTACK_SPEED, &"zapper_stationary")


func _on_run_started(_seed_value: int) -> void:
	var manager := get_tree().current_scene.get_node_or_null("Systems/GameManager") as GameManager
	active = manager != null and manager.selected_character != null and manager.selected_character.id == &"zapper"
	placeholder.visible = active
	static_charge = 0.0
	stationary_time = 0.0
	last_position = player.global_position
	_set_stationary_penalty(false)


func _on_run_ended(_reason: String) -> void:
	active = false
	static_charge = 0.0
	stationary_time = 0.0
	_set_stationary_penalty(false)
	sparks.emitting = false
	last_position = player.global_position


func _create_sparks() -> void:
	sparks = CPUParticles3D.new()
	sparks.amount = 12
	sparks.lifetime = 0.35
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 0.7
	sparks.direction = Vector3.UP
	sparks.spread = 75.0
	sparks.initial_velocity_min = 0.4
	sparks.initial_velocity_max = 1.2
	sparks.gravity = Vector3.ZERO
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.025, 0.025, 0.16)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("#BCEBFF")
	material.emission_enabled = true
	material.emission = Color("#58BFFF")
	mesh.material = material
	sparks.mesh = mesh
	sparks.emitting = false
	player.add_child.call_deferred(sparks)
