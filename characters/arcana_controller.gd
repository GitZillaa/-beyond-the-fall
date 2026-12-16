class_name ArcanaController
extends Node

@export var kills_required: int = 25
@export var overflow_duration: float = 8.0

var active: bool = false
var overflow_active: bool = false
var kill_charge: int = 0
var overflow_remaining: float = 0.0
var aura: CPUParticles3D

@onready var stats: PlayerStats = $"../PlayerStats"
@onready var model: KayKitCharacterVisual = $"../ArcanaModel"
@onready var placeholder: MeshInstance3D = $"../MeshInstance3D"


func _ready() -> void:
	_create_aura()
	EventBus.enemy_killed.connect(_on_enemy_killed)
	EventBus.run_started.connect(_on_run_started)
	EventBus.run_ended.connect(_on_run_ended)


func _process(delta: float) -> void:
	if not active or not overflow_active:
		return
	overflow_remaining = maxf(overflow_remaining - delta, 0.0)
	if overflow_remaining <= 0.0:
		_end_overflow()


func _on_enemy_killed(_enemy_id: StringName) -> void:
	if not active or overflow_active:
		return
	kill_charge = mini(kill_charge + 1, kills_required)
	if kill_charge >= kills_required:
		_start_overflow()


func _start_overflow() -> void:
	overflow_active = true
	overflow_remaining = overflow_duration
	stats.set_modifier(PlayerStats.WEAPON_DAMAGE, &"arcane_overflow_damage", 0.0, 0.4)
	stats.set_modifier(PlayerStats.WEAPON_RANGE, &"arcane_overflow_range", 0.0, 0.3)
	stats.set_modifier(PlayerStats.ATTACK_SPEED, &"arcane_overflow_speed", 0.0, 0.25)
	aura.emitting = true


func _end_overflow() -> void:
	overflow_active = false
	overflow_remaining = 0.0
	kill_charge = 0
	stats.remove_modifier(PlayerStats.WEAPON_DAMAGE, &"arcane_overflow_damage")
	stats.remove_modifier(PlayerStats.WEAPON_RANGE, &"arcane_overflow_range")
	stats.remove_modifier(PlayerStats.ATTACK_SPEED, &"arcane_overflow_speed")
	aura.emitting = false


func _on_run_started(_seed_value: int) -> void:
	var manager := get_tree().current_scene.get_node_or_null("Systems/GameManager") as GameManager
	active = manager != null and manager.selected_character != null and manager.selected_character.id == &"arcana"
	model.set_active(active)
	placeholder.visible = manager == null or manager.selected_character == null or manager.selected_character.id == &"zapper"
	_end_overflow()


func _on_run_ended(_reason: String) -> void:
	active = false
	model.set_active(false)
	_end_overflow()


func _create_aura() -> void:
	aura = CPUParticles3D.new()
	aura.amount = 22
	aura.lifetime = 0.8
	aura.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	aura.emission_sphere_radius = 0.9
	aura.direction = Vector3.UP
	aura.spread = 50.0
	aura.initial_velocity_min = 0.25
	aura.initial_velocity_max = 0.8
	aura.gravity = Vector3.ZERO
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.08, 0.08)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("#9A63FF")
	material.emission_enabled = true
	material.emission = Color("#5D2DCC")
	mesh.material = material
	aura.mesh = mesh
	aura.emitting = false
	get_parent().add_child.call_deferred(aura)
