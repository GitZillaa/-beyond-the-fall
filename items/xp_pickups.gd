
class_name XPPickup
extends Node3D

static var shared_mesh: BoxMesh
static var shared_material: StandardMaterial3D

@export var xp_amount: int = 5
@export var magnet_radius: float = 3.0
@export var pickup_distance: float = 0.6
@export var magnet_speed: float = 18.0

var target: CharacterBody3D
var xp_component: XPComponent
var player_stats: PlayerStats

var visual: MeshInstance3D

var magnetized: bool = false
var collected: bool = false

var animation_time: float = 0.0


func _ready() -> void:
	add_to_group("xp_pickups")

	create_visual()

	if is_instance_valid(target):

		xp_component = target.get_node_or_null(
			"XPComponent"
		) as XPComponent
		player_stats = target.get_node_or_null("PlayerStats") as PlayerStats


func create_visual() -> void:

	visual = MeshInstance3D.new()

	if shared_mesh == null:
		shared_mesh = BoxMesh.new()
		shared_mesh.size = Vector3(0.25, 0.25, 0.25)
	if shared_material == null:
		shared_material = StandardMaterial3D.new()
		shared_material.albedo_color = Color("#00D9FF")
		shared_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		shared_material.emission_enabled = true
		shared_material.emission = Color("#00D9FF")
		shared_material.emission_energy_multiplier = 1.5
	visual.mesh = shared_mesh
	visual.material_override = shared_material

	visual.rotation_degrees.z = 45.0

	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	add_child(visual)


func _physics_process(delta: float) -> void:

	if collected:
		return

	animation_time += delta

	visual.rotate_y(delta * 2.5)

	visual.position.y = sin(
		animation_time * 3.0
	) * 0.12

	if not is_instance_valid(target):
		return

	if not is_instance_valid(xp_component):
		return

	if xp_component.health.is_dead:
		return

	var distance: float = global_position.distance_to(
		target.global_position
	)

	var effective_magnet_radius: float = magnet_radius
	if is_instance_valid(player_stats):
		effective_magnet_radius = player_stats.get_value(PlayerStats.XP_MAGNET_RADIUS)

	if distance <= effective_magnet_radius:
		magnetized = true

	if magnetized:

		global_position = global_position.move_toward(
			target.global_position,
			magnet_speed * delta
		)

	if global_position.distance_to(
		target.global_position
	) <= pickup_distance:

		collect()


func collect() -> void:

	if collected:
		return

	collected = true

	xp_component.add_xp(xp_amount)

	queue_free()
