class_name DrifterController
extends Node

var active: bool = false
var orbit_angle: float = 0.0
var blade_visuals: Array[MeshInstance3D] = []
var wind_particles: CPUParticles3D

@onready var player: CharacterBody3D = get_parent()
@onready var movement: MovementController = $"../MovementController"
@onready var inventory: BuildInventory = $"../BuildInventory"
@onready var model: KayKitCharacterVisual = $"../DrifterModel"
@onready var placeholder: MeshInstance3D = $"../MeshInstance3D"


func _ready() -> void:
	_create_wind_particles()
	EventBus.run_started.connect(_on_run_started)
	EventBus.run_ended.connect(_on_run_ended)


func _process(delta: float) -> void:
	wind_particles.emitting = active and movement.gliding
	if not active:
		_set_blades_visible(0)
		return
	var weapon: WeaponInstance = inventory.get_weapon(&"wind_blades")
	if weapon == null:
		_set_blades_visible(0)
		return
	var maximum: int = mini(weapon.level + 2, 7)
	var available: int = int(weapon.runtime_state.get("available_blades", maximum))
	_ensure_blade_visuals(maximum)
	orbit_angle += delta * 1.8
	for index: int in range(blade_visuals.size()):
		var blade: MeshInstance3D = blade_visuals[index]
		blade.visible = index < available
		if blade.visible:
			var angle: float = orbit_angle + TAU * float(index) / float(maximum)
			blade.position = Vector3(cos(angle) * 1.0, 0.75 + sin(angle * 2.0) * 0.08, sin(angle) * 1.0)
			blade.rotation = Vector3(0.0, -angle, 0.35)


func _on_run_started(_seed_value: int) -> void:
	var manager := get_tree().current_scene.get_node_or_null("Systems/GameManager") as GameManager
	active = manager != null and manager.selected_character != null and manager.selected_character.id == &"drifter"
	model.set_active(active)
	placeholder.visible = manager == null or manager.selected_character == null or manager.selected_character.id == &"zapper"
	movement.configure_glide(active)


func _on_run_ended(_reason: String) -> void:
	active = false
	model.set_active(false)
	movement.configure_glide(false)
	wind_particles.emitting = false
	_set_blades_visible(0)


func _ensure_blade_visuals(count: int) -> void:
	while blade_visuals.size() < count:
		var blade := MeshInstance3D.new()
		var mesh := PrismMesh.new()
		mesh.size = Vector3(0.14, 0.38, 0.62)
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = Color("#D9FAFF")
		material.emission_enabled = true
		material.emission = Color("#73D9EC")
		mesh.material = material
		blade.mesh = mesh
		blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		player.add_child(blade)
		blade_visuals.append(blade)


func _set_blades_visible(count: int) -> void:
	for index: int in range(blade_visuals.size()):
		blade_visuals[index].visible = index < count


func _create_wind_particles() -> void:
	wind_particles = CPUParticles3D.new()
	wind_particles.amount = 14
	wind_particles.lifetime = 0.45
	wind_particles.direction = Vector3(0.0, 0.35, 1.0)
	wind_particles.spread = 24.0
	wind_particles.initial_velocity_min = 1.2
	wind_particles.initial_velocity_max = 2.4
	wind_particles.gravity = Vector3.ZERO
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.04, 0.28)
	wind_particles.mesh = mesh
	wind_particles.emitting = false
	player.add_child.call_deferred(wind_particles)
