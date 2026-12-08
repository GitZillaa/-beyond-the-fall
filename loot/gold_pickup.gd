class_name GoldPickup
extends Node3D

static var shared_mesh: SphereMesh
static var shared_material: StandardMaterial3D

var amount: int = 1
var target: CharacterBody3D
var magnet_radius: float = 5.0
var magnet_speed: float = 20.0
var collected: bool = false
var visual: MeshInstance3D


func _ready() -> void:
	add_to_group("gold_pickups")
	if not is_instance_valid(target):
		target = get_tree().current_scene.get_node_or_null("Entities/Player") as CharacterBody3D
	visual = MeshInstance3D.new()
	if shared_mesh == null:
		shared_mesh = SphereMesh.new()
		shared_mesh.radius = 0.18
		shared_mesh.height = 0.36
	if shared_material == null:
		shared_material = StandardMaterial3D.new()
		shared_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		shared_material.albedo_color = Color("#FFD166")
		shared_material.emission_enabled = true
		shared_material.emission = Color("#FFB703")
		shared_material.emission_energy_multiplier = 1.5
	visual.mesh = shared_mesh
	visual.material_override = shared_material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)


func _physics_process(delta: float) -> void:
	if collected or not is_instance_valid(target):
		return
	visual.rotate_y(delta * 3.0)
	var distance: float = global_position.distance_to(target.global_position)
	if distance <= magnet_radius:
		global_position = global_position.move_toward(target.global_position + Vector3.UP * 0.4, magnet_speed * delta)
	if global_position.distance_to(target.global_position) <= 0.7:
		collected = true
		var manager := get_tree().current_scene.get_node_or_null("Systems/GameManager") as GameManager
		if manager != null:
			manager.add_gold(amount)
		queue_free()
