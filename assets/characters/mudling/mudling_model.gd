class_name MudlingModel
extends Node3D

@export var target_height: float = 2.0
@export var ground_y: float = -0.5

var active := false
var throw_timer := 0.0
var current_animation: StringName
var animation_player: AnimationPlayer
var throw_origin: Node3D
@onready var player: CharacterBody3D = get_parent()
@onready var movement: MovementController = $"../MovementController"
@onready var visual_root: Node3D = $MudlingVisual

func _ready() -> void:
	animation_player = _find_animation_player(visual_root)
	throw_origin = visual_root.find_child("ThrowOrigin", true, false) as Node3D
	_fit_model()
	visible = false

func set_active(value: bool) -> void:
	active = value; visible = value; throw_timer = 0.0
	if value: _play_named(&"Idle")

func play_throw() -> void:
	if active: throw_timer = 0.55; _play_named(&"Throw")

func get_throw_position() -> Vector3:
	return throw_origin.global_position if active and is_instance_valid(throw_origin) else player.global_position + Vector3.UP * 0.45

func _process(delta: float) -> void:
	if not active: return
	var horizontal := Vector3(player.velocity.x, 0.0, player.velocity.z)
	var speed: float = horizontal.length()
	if speed > 0.2: rotation.y = lerp_angle(rotation.y, atan2(horizontal.x, horizontal.z), minf(delta * 12.0, 1.0))
	throw_timer = maxf(throw_timer - delta, 0.0)
	if throw_timer > 0.0: return
	if not player.is_on_floor(): _play_named(&"Jump")
	elif speed > movement.walk_speed * 1.15: _play_named(&"Run")
	elif speed > 0.2: _play_named(&"Walk")
	else: _play_named(&"Idle")

func _play_named(requested: StringName) -> void:
	if animation_player == null: return
	var resolved: StringName = _resolve_animation(requested)
	if resolved == StringName() or resolved == current_animation: return
	current_animation = resolved; animation_player.play(resolved, 0.12)

func _resolve_animation(requested: StringName) -> StringName:
	var needle: String = String(requested).to_lower()
	for animation: StringName in animation_player.get_animation_list():
		var candidate: String = String(animation).to_lower()
		if candidate == needle or candidate.contains(needle): return animation
	return StringName()

func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer: return node as AnimationPlayer
	for child: Node in node.get_children():
		var found: AnimationPlayer = _find_animation_player(child)
		if found != null: return found
	return null

func _fit_model() -> void:
	var bounds := AABB()
	var has_bounds := false
	for node: Node in visual_root.find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		if instance == null or instance.mesh == null: continue
		var to_root: Transform3D = visual_root.global_transform.affine_inverse() * instance.global_transform
		var mesh_bounds: AABB = instance.mesh.get_aabb()
		for i: int in range(8):
			var corner := mesh_bounds.position + Vector3(mesh_bounds.size.x if (i & 1) != 0 else 0.0, mesh_bounds.size.y if (i & 2) != 0 else 0.0, mesh_bounds.size.z if (i & 4) != 0 else 0.0)
			var point: Vector3 = to_root * corner
			if not has_bounds: bounds = AABB(point, Vector3.ZERO); has_bounds = true
			else: bounds = bounds.expand(point)
	if not has_bounds or bounds.size.y <= 0.001: return
	var scale_factor: float = target_height / bounds.size.y
	visual_root.scale = Vector3.ONE * scale_factor
	visual_root.position.y = ground_y - bounds.position.y * scale_factor
