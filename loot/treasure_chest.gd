class_name TreasureChest
extends StaticBody3D

enum ChestType { NORMAL, RARE, LEGENDARY, BOSS }

var chest_type: ChestType = ChestType.NORMAL
var chest_id: StringName
var loot_table: LootTable
var loot_seed: int
var target: CharacterBody3D
var interaction_range: float = 2.5
var opened: bool = false
var pending_rewards: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var spawn_slot_key: String = ""

@onready var visual: MeshInstance3D = $MeshInstance3D
@onready var prompt: Label3D = $Prompt


func configure(type: ChestType, id: StringName, table: LootTable, seed_value: int, player: CharacterBody3D) -> void:
	chest_type = type
	chest_id = id
	loot_table = table
	loot_seed = seed_value
	target = player


func _ready() -> void:
	add_to_group("treasure_chests")
	rng.seed = loot_seed
	if not is_instance_valid(target):
		target = get_tree().current_scene.get_node_or_null("Entities/Player") as CharacterBody3D
	var colors: Array[Color] = [Color("#AAB2BD"), Color("#3C8DFF"), Color("#FFD166"), Color("#FFD166")]
	var material := StandardMaterial3D.new()
	material.albedo_color = colors[chest_type]
	material.roughness = 0.55
	material.emission_enabled = chest_type != ChestType.NORMAL
	material.emission = colors[chest_type].darkened(0.25)
	material.emission_energy_multiplier = 0.7
	visual.material_override = material
	prompt.text = "[E] Open %s Chest" % ChestType.keys()[chest_type].capitalize()
	prompt.hide()


func _process(_delta: float) -> void:
	if opened or not is_instance_valid(target):
		prompt.hide()
		return
	prompt.visible = global_position.distance_to(target.global_position) <= interaction_range


func _unhandled_input(event: InputEvent) -> void:
	if opened or not event.is_action_pressed("interact") or not is_instance_valid(target):
		return
	if global_position.distance_to(target.global_position) > interaction_range:
		return
	var manager := get_tree().current_scene.get_node_or_null("Systems/GameManager") as GameManager
	if manager == null or not manager.try_open_chest(chest_id):
		return
	pending_rewards = loot_table.roll_rewards(target, rng, 3) if loot_table != null else []
	if pending_rewards.is_empty():
		return
	opened = true
	prompt.hide()
	_play_open_animation()
	EventBus.loot_selection_requested.emit(self, pending_rewards)
	get_viewport().set_input_as_handled()


func claim_reward(reward: Dictionary, replacement_slot: int = -1) -> bool:
	if reward not in pending_rewards or loot_table == null:
		return false
	var manager := get_tree().current_scene.get_node_or_null("Systems/GameManager") as GameManager
	if manager == null or not loot_table.apply_reward(reward, target, manager, replacement_slot):
		return false
	pending_rewards.clear()
	_spawn_reward_effect(int(reward.get("rarity", LootTable.Rarity.COMMON)))
	EventBus.chest_opened.emit()
	if chest_type != ChestType.BOSS:
		var generator := get_tree().current_scene.get_node_or_null("World/WorldGenerator") as WorldGenerator
		if generator != null:
			generator.notify_regular_chest_removed(spawn_slot_key)
		queue_free()
	return true


func _play_open_animation() -> void:
	var tween := visual.create_tween()
	tween.tween_property(visual, "rotation_degrees:x", -28.0, 0.22).set_trans(Tween.TRANS_BACK)
	tween.tween_property(visual, "position:y", 0.25, 0.18)


func _spawn_reward_effect(rarity: int) -> void:
	var particles := CPUParticles3D.new()
	particles.one_shot = true
	particles.amount = 24
	particles.lifetime = 0.8
	particles.explosiveness = 1.0
	particles.direction = Vector3.UP
	particles.spread = 55.0
	particles.initial_velocity_min = 2.0
	particles.initial_velocity_max = 5.0
	particles.gravity = Vector3(0.0, -4.0, 0.0)
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * 0.09
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = LootTable.rarity_color(rarity)
	mesh.material = material
	particles.mesh = mesh
	get_parent().add_child(particles)
	particles.global_position = global_position + Vector3.UP
	particles.finished.connect(particles.queue_free)
	particles.emitting = true
