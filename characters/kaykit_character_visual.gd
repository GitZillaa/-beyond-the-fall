class_name KayKitCharacterVisual
extends Node3D

const MOVEMENT_ANIMATIONS: PackedScene = preload("res://assets/KayKit_Adventurers_2.0_FREE/Animations/gltf/Rig_Medium/Rig_Medium_MovementBasic.glb")
const GENERAL_ANIMATIONS: PackedScene = preload("res://assets/KayKit_Adventurers_2.0_FREE/Animations/gltf/Rig_Medium/Rig_Medium_General.glb")

@export var model_scene: PackedScene
@export var target_height: float = 2.0
@export var ground_y: float = -0.5
@export var yaw_offset: float = 0.0
@export var enemy_tint: Color = Color.WHITE
@export var optimize_when_offscreen: bool = false
@export var required_actor_id: StringName

var active: bool = false
var current_animation: StringName
var action_timer: float = 0.0
var animation_player: AnimationPlayer
var visual_root: Node3D
var skeleton: Skeleton3D
var screen_notifier: VisibleOnScreenNotifier3D
var flash_material: StandardMaterial3D
var death_playing: bool = false


func _ready() -> void:
	if required_actor_id != StringName() and not _host_matches_required_id():
		visible = false
		set_process(false)
		return
	if model_scene == null:
		return
	visual_root = model_scene.instantiate() as Node3D
	if visual_root == null:
		return
	add_child(visual_root)
	skeleton = _find_skeleton(visual_root)
	animation_player = AnimationPlayer.new()
	animation_player.root_node = NodePath("..")
	add_child(animation_player)
	_import_animation_library(MOVEMENT_ANIMATIONS)
	_import_animation_library(GENERAL_ANIMATIONS)
	_fit_model()
	_apply_tint()
	if optimize_when_offscreen:
		_setup_visibility_optimization()
	var weapon_controller := get_parent().get_node_or_null("WeaponController") as WeaponController
	if weapon_controller != null:
		weapon_controller.attack_performed.connect(_on_attack_performed)
	set_active(false)


func set_active(value: bool) -> void:
	active = value
	death_playing = false
	visible = value
	set_process(value)
	if not value:
		current_animation = StringName()
		if animation_player != null:
			animation_player.stop()
		return
	play_state(&"idle")


func play_throw() -> void:
	play_action(&"attack", 0.55)


func play_action(action: StringName, duration: float = 0.0) -> void:
	if not active:
		return
	var resolved: StringName = _resolve_clip(action)
	if resolved == StringName():
		return
	action_timer = duration if duration > 0.0 else _animation_length(resolved)
	_play(resolved, 0.1, duration)


func face_direction(direction: Vector3) -> void:
	direction.y = 0.0
	if direction.length_squared() > 0.001:
		rotation.y = atan2(direction.x, direction.z) + yaw_offset


func play_death() -> float:
	if not active:
		return 0.0
	var resolved: StringName = _resolve_clip(&"death")
	if resolved == StringName():
		return 0.0
	var duration: float = _animation_length(resolved)
	death_playing = true
	action_timer = duration
	_play(resolved, 0.08)
	return duration


func set_hit_flash(enabled: bool) -> void:
	if visual_root == null:
		return
	if flash_material == null:
		flash_material = StandardMaterial3D.new()
		flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		flash_material.albedo_color = Color(1.0, 1.0, 1.0, 0.72)
	for node: Node in visual_root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance != null:
			mesh_instance.material_overlay = flash_material if enabled else null


func _process(delta: float) -> void:
	if not active or visual_root == null or death_playing:
		return
	action_timer = maxf(action_timer - delta, 0.0)
	var body := get_parent() as CharacterBody3D
	if body == null:
		return
	var horizontal := Vector3(body.velocity.x, 0.0, body.velocity.z)
	if horizontal.length_squared() > 0.04:
		rotation.y = lerp_angle(rotation.y, atan2(horizontal.x, horizontal.z) + yaw_offset, minf(delta * 12.0, 1.0))
	if action_timer > 0.0:
		return
	if body is BasicEnemy:
		_update_enemy_state(body as BasicEnemy, horizontal.length())
	elif body is BossController:
		_update_boss_state(body as BossController, horizontal.length())
	else:
		_update_player_state(body, horizontal.length())


func _update_player_state(body: CharacterBody3D, speed: float) -> void:
	var movement := body.get_node_or_null("MovementController") as MovementController
	if movement == null:
		return
	if movement.current_state == MovementController.MovementState.SLIDE:
		play_state(&"slide")
	elif not body.is_on_floor():
		play_state(&"jump" if body.velocity.y > 0.0 else &"fall")
	elif speed > movement.walk_speed * 1.15:
		play_state(&"run")
	elif speed > 0.2:
		play_state(&"walk")
	else:
		play_state(&"idle")


func _update_enemy_state(enemy: BasicEnemy, speed: float) -> void:
	if enemy.behavior_state in [&"fly_attack", &"wisp_fire"]:
		play_action(&"attack", 0.45)
	elif not enemy.is_on_floor() and not enemy.enemy_data.can_fly:
		play_state(&"jump" if enemy.velocity.y > 0.0 else &"fall")
	elif speed > 0.2:
		play_state(&"run")
	else:
		play_state(&"idle")


func _update_boss_state(_boss: BossController, speed: float) -> void:
	play_state(&"run" if speed > 0.2 else &"idle")


func play_state(state: StringName) -> void:
	var resolved: StringName = _resolve_clip(state)
	if resolved != StringName():
		_play(resolved, 0.16)


func _on_attack_performed(_weapon_id: StringName) -> void:
	play_action(&"attack", 0.42)


func _play(animation: StringName, blend: float, requested_duration: float = 0.0) -> void:
	if animation_player == null or animation == current_animation:
		return
	current_animation = animation
	animation_player.speed_scale = 1.0
	if requested_duration > 0.0:
		animation_player.speed_scale = _animation_length(animation) / maxf(requested_duration, 0.01)
	animation_player.play(animation, blend)


func _resolve_clip(state: StringName) -> StringName:
	if animation_player == null:
		return StringName()
	var aliases: Dictionary = {
		&"idle": [&"Idle_A", &"Idle_B"],
		&"walk": [&"Walking_A", &"Walking_B", &"Running_A"],
		&"run": [&"Running_A", &"Running_B", &"Walking_A"],
		&"jump": [&"Jump_Start", &"Jump_Full_Short", &"Jump_Idle"],
		&"fall": [&"Jump_Idle", &"Jump_Full_Long"],
		&"slide": [&"Running_B", &"Running_A"],
		&"attack": [&"Throw", &"Use_Item", &"Hit_A"],
		&"death": [&"Death_A", &"Death_B"]
	}
	for candidate: StringName in aliases.get(state, [state]):
		if animation_player.has_animation(candidate):
			return candidate
	return StringName()


func _animation_length(animation: StringName) -> float:
	var clip: Animation = animation_player.get_animation(animation) if animation_player != null else null
	return clip.length if clip != null else 0.4


func _import_animation_library(source_scene: PackedScene) -> void:
	if source_scene == null or skeleton == null:
		return
	var source_root: Node = source_scene.instantiate()
	var source_player: AnimationPlayer = _find_animation_player(source_root)
	if source_player == null:
		source_root.free()
		return
	var library: AnimationLibrary = animation_player.get_animation_library(&"")
	if library == null:
		library = AnimationLibrary.new()
		animation_player.add_animation_library(&"", library)
	for animation_name: StringName in source_player.get_animation_list():
		if animation_name == &"RESET" or library.has_animation(animation_name):
			continue
		var animation := source_player.get_animation(animation_name).duplicate(true) as Animation
		_remap_animation_tracks(animation)
		animation.loop_mode = Animation.LOOP_LINEAR if animation_name in [&"Idle_A", &"Idle_B", &"Walking_A", &"Walking_B", &"Walking_C", &"Running_A", &"Running_B", &"Jump_Idle"] else Animation.LOOP_NONE
		library.add_animation(animation_name, animation)
	source_root.free()


func _remap_animation_tracks(animation: Animation) -> void:
	for track_index: int in range(animation.get_track_count() - 1, -1, -1):
		var path: NodePath = animation.track_get_path(track_index)
		if path.get_subname_count() == 0:
			animation.remove_track(track_index)
			continue
		var bone_name: StringName = path.get_subname(path.get_subname_count() - 1)
		if skeleton.find_bone(bone_name) < 0:
			animation.remove_track(track_index)
			continue
		if animation.track_get_type(track_index) == Animation.TYPE_POSITION_3D and String(bone_name).to_lower() in ["root", "hips"]:
			animation.remove_track(track_index)
			continue
		animation.track_set_path(track_index, NodePath("%s:%s" % [get_path_to(skeleton), bone_name]))


func _fit_model() -> void:
	var bounds := AABB()
	var has_bounds: bool = false
	for node: Node in visual_root.find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		if instance == null or instance.mesh == null:
			continue
		var to_root: Transform3D = visual_root.global_transform.affine_inverse() * instance.global_transform
		var mesh_bounds: AABB = instance.mesh.get_aabb()
		for i: int in range(8):
			var corner := mesh_bounds.position + Vector3(mesh_bounds.size.x if (i & 1) != 0 else 0.0, mesh_bounds.size.y if (i & 2) != 0 else 0.0, mesh_bounds.size.z if (i & 4) != 0 else 0.0)
			var point: Vector3 = to_root * corner
			if not has_bounds:
				bounds = AABB(point, Vector3.ZERO)
				has_bounds = true
			else:
				bounds = bounds.expand(point)
	if not has_bounds or bounds.size.y <= 0.001:
		return
	var scale_factor: float = target_height / bounds.size.y
	visual_root.scale = Vector3.ONE * scale_factor
	visual_root.position.y = ground_y - bounds.position.y * scale_factor


func _apply_tint() -> void:
	if enemy_tint == Color.WHITE:
		return
	for node: Node in visual_root.find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		if instance == null or instance.mesh == null:
			continue
		for surface_index: int in range(instance.mesh.get_surface_count()):
			var source: Material = instance.get_active_material(surface_index)
			if source is BaseMaterial3D:
				var material := source.duplicate() as BaseMaterial3D
				material.albedo_color *= enemy_tint
				instance.set_surface_override_material(surface_index, material)


func _setup_visibility_optimization() -> void:
	screen_notifier = VisibleOnScreenNotifier3D.new()
	screen_notifier.aabb = AABB(Vector3(-2.0, -0.5, -2.0), Vector3(4.0, target_height + 1.0, 4.0))
	add_child(screen_notifier)
	screen_notifier.screen_entered.connect(_on_screen_entered)
	screen_notifier.screen_exited.connect(_on_screen_exited)
	animation_player.active = false


func _on_screen_entered() -> void:
	if animation_player != null:
		animation_player.active = true


func _on_screen_exited() -> void:
	if animation_player != null:
		animation_player.active = false


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child: Node in node.get_children():
		var found: AnimationPlayer = _find_animation_player(child)
		if found != null:
			return found
	return null


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child: Node in node.get_children():
		var found: Skeleton3D = _find_skeleton(child)
		if found != null:
			return found
	return null


func _host_matches_required_id() -> bool:
	var host := get_parent()
	if host is BasicEnemy:
		var enemy := host as BasicEnemy
		return enemy.enemy_data != null and enemy.enemy_data.id == required_actor_id
	if host is BossController:
		var boss := host as BossController
		return boss.data != null and boss.data.id == required_actor_id
	return true
