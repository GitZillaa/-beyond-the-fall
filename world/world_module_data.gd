class_name WorldModuleData
extends Resource

enum ModuleType {
	START_ISLAND,
	COMBAT_ISLAND,
	RUINS,
	PARKOUR_ISLAND,
	BRIDGE,
	VERTICAL_CONNECTOR,
	ARENA_ISLAND,
	SECRET_ISLAND,
}

@export_group("Identity")
@export var id: StringName
@export var module_type: ModuleType = ModuleType.COMBAT_ISLAND
@export var generation_weight: float = 1.0

@export_group("Bounds")
@export var size: Vector3 = Vector3(24.0, 2.0, 24.0)
@export var bounding_box: AABB = AABB(Vector3(-12.0, -1.0, -12.0), Vector3(24.0, 8.0, 24.0))
@export var minimum_height: float = 0.0
@export var maximum_height: float = 24.0
@export var allowed_rotations: PackedInt32Array = PackedInt32Array([0, 90, 180, 270])

@export_group("Traversal")
@export var connection_points: PackedVector3Array = PackedVector3Array([
	Vector3(0.0, 0.0, -12.0), Vector3(12.0, 0.0, 0.0),
	Vector3(0.0, 0.0, 12.0), Vector3(-12.0, 0.0, 0.0),
])
@export var walkable_points: PackedVector3Array = PackedVector3Array([Vector3.ZERO])
@export var enemy_spawn_points: PackedVector3Array = PackedVector3Array()
@export var loot_positions: PackedVector3Array = PackedVector3Array()
@export var landmark_positions: PackedVector3Array = PackedVector3Array()
@export_multiline var placement_requirements: String = ""
@export var module_scene: PackedScene


func is_valid_definition() -> bool:
	return id != StringName() and size.x > 0.0 and size.z > 0.0 and not allowed_rotations.is_empty()
