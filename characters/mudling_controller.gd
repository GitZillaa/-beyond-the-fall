class_name MudlingController
extends Node

@export var dirty_escape_cooldown: float = 6.0

var active: bool = false
var cooldown_remaining: float = 0.0
var trails: Array[MudTrail] = []

@onready var player: CharacterBody3D = get_parent()
@onready var movement: MovementController = $"../MovementController"
@onready var stats: PlayerStats = $"../PlayerStats"
@onready var model: KayKitCharacterVisual = $"../MudlingModel"
@onready var placeholder: MeshInstance3D = $"../MeshInstance3D"


func _ready() -> void:
	movement.ground_slide_started.connect(_on_ground_slide_started)
	EventBus.run_started.connect(_on_run_started)
	EventBus.run_ended.connect(_on_run_ended)


func _process(delta: float) -> void:
	if active:
		cooldown_remaining = maxf(cooldown_remaining - delta, 0.0)
	for index: int in range(trails.size() - 1, -1, -1):
		if not is_instance_valid(trails[index]):
			trails.remove_at(index)


func _on_run_started(_seed_value: int) -> void:
	var manager := get_tree().current_scene.get_node_or_null("Systems/GameManager") as GameManager
	active = manager != null and manager.selected_character != null and manager.selected_character.id == &"mudling"
	model.set_active(active)
	placeholder.visible = manager == null or manager.selected_character == null or manager.selected_character.id == &"zapper"
	cooldown_remaining = 0.0


func _on_ground_slide_started(direction: Vector3) -> void:
	if not active or cooldown_remaining > 0.0 or direction.length_squared() < 0.1:
		return
	var trail := MudTrail.new()
	get_tree().current_scene.add_child(trail)
	trail.configure(player.global_position, direction, stats)
	trails.append(trail)
	cooldown_remaining = dirty_escape_cooldown


func _on_run_ended(_reason: String) -> void:
	active = false
	model.set_active(false)
	placeholder.show()
	cooldown_remaining = 0.0
	for trail: MudTrail in trails:
		if is_instance_valid(trail):
			trail.queue_free()
	trails.clear()
