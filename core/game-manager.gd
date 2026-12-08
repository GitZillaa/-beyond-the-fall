class_name GameManager
extends Node

enum GameState {
	MENU,
	LOADING,
	PLAYING,
	PAUSED,
	LEVEL_UP,
	GAME_OVER,
	RUN_COMPLETED,
}

signal state_changed(previous: GameState, current: GameState)

static var auto_start_next_scene: bool = false
static var run_sequence: int = 0

var current_state: GameState = GameState.MENU
var pause_reason: StringName = &""
var run_id: String = ""
var run_seed: int = 0
var run_time: float = 0.0
var run_active: bool = false
var difficulty_level: int = 0
var enemies_killed: int = 0
var total_damage_dealt: float = 0.0
var total_damage_received: float = 0.0
var total_xp_collected: int = 0
var highest_player_level: int = 1
var run_end_reason: String = ""
var final_weapons: Array[Dictionary] = []
var final_items: Array[Dictionary] = []
var equipped_weapons: Array[Dictionary] = []
var equipped_items: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()

@onready var player: CharacterBody3D = $"../../Entities/Player"
@onready var player_health: HealthComponent = $"../../Entities/Player/HealthComponent"
@onready var player_stats: PlayerStats = $"../../Entities/Player/PlayerStats"
@onready var inventory: BuildInventory = $"../../Entities/Player/BuildInventory"
@onready var xp: XPComponent = $"../../Entities/Player/XPComponent"
@onready var spawner: Node = $"../EnemySpawner"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.randomize()
	player_health.died.connect(_on_player_died)
	player_health.damaged.connect(_on_player_damaged)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.xp_collected.connect(_on_xp_collected)
	EventBus.player_level_up.connect(_on_player_level_up)
	EventBus.upgrade_selection_started.connect(_on_upgrade_selection_started)
	EventBus.upgrade_selection_finished.connect(_on_upgrade_selection_finished)
	EventBus.inventory_opened.connect(_on_inventory_opened)
	EventBus.inventory_closed.connect(_on_inventory_closed)
	EventBus.difficulty_changed.connect(_on_difficulty_changed)
	EventBus.build_inventory_changed.connect(_refresh_equipped_build)
	_show_main_menu_state()
	if auto_start_next_scene:
		auto_start_next_scene = false
		start_run.call_deferred()
	print("[GameManager] Initialized")


func _process(delta: float) -> void:
	if current_state != GameState.PLAYING or not run_active:
		return
	run_time += delta
	EventBus.run_time_changed.emit(run_time)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause"):
		return
	match current_state:
		GameState.PLAYING:
			pause_game(&"regular")
		GameState.PAUSED:
			if pause_reason == &"regular":
				resume_game()
		_:
			pass
	get_viewport().set_input_as_handled()


func change_state(new_state: GameState) -> void:
	if current_state == new_state:
		return
	var previous_state: GameState = current_state
	current_state = new_state
	state_changed.emit(previous_state, current_state)
	EventBus.run_state_changed.emit(previous_state, current_state)
	print("[GameManager] State: ", GameState.keys()[current_state])


func start_run(custom_seed: int = -1) -> void:
	if run_active or current_state not in [GameState.MENU, GameState.LOADING]:
		return
	change_state(GameState.LOADING)
	_reset_run_values()
	_clear_runtime_entities()
	_reset_player()
	if spawner.has_method("reset_for_run"):
		spawner.call("reset_for_run")
	run_seed = rng.randi() if custom_seed < 0 else custom_seed
	rng.seed = run_seed
	seed(run_seed)
	run_sequence += 1
	run_id = "%d-%d-%08x" % [Time.get_unix_time_from_system(), run_sequence, run_seed]
	run_active = true
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	change_state(GameState.PLAYING)
	EventBus.run_time_changed.emit(0.0)
	EventBus.run_started.emit(run_seed)
	EventBus.run_stats_changed.emit()
	print("[GameManager] Run started: ", run_id, " seed=", run_seed)


func end_run(reason: String = "player_death", completed: bool = false) -> void:
	if not run_active:
		return
	run_active = false
	run_end_reason = reason
	_snapshot_build()
	change_state(GameState.RUN_COMPLETED if completed else GameState.GAME_OVER)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	EventBus.run_ended.emit(reason)
	EventBus.run_stats_changed.emit()
	print("[GameManager] Run ended: ", reason, " time=", run_time)


func complete_run(reason: String = "completed") -> void:
	end_run(reason, true)


func restart_run() -> void:
	if current_state not in [GameState.GAME_OVER, GameState.RUN_COMPLETED]:
		return
	auto_start_next_scene = true
	change_state(GameState.LOADING)
	get_tree().paused = false
	get_tree().reload_current_scene()


func return_to_main_menu() -> void:
	auto_start_next_scene = false
	run_active = false
	change_state(GameState.LOADING)
	get_tree().paused = false
	get_tree().reload_current_scene()


func pause_game(reason: StringName = &"regular") -> void:
	if current_state != GameState.PLAYING or not run_active:
		return
	pause_reason = reason
	change_state(GameState.PAUSED)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func resume_game() -> void:
	if current_state != GameState.PAUSED or not run_active:
		return
	pause_reason = &""
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	change_state(GameState.PLAYING)


func get_state_name() -> String:
	return GameState.keys()[current_state]


func get_formatted_time() -> String:
	var seconds: int = floori(run_time)
	return "%02d:%02d" % [seconds / 60, seconds % 60]


func _show_main_menu_state() -> void:
	run_active = false
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	change_state(GameState.MENU)


func _reset_run_values() -> void:
	run_id = ""
	run_time = 0.0
	difficulty_level = 0
	enemies_killed = 0
	total_damage_dealt = 0.0
	total_damage_received = 0.0
	total_xp_collected = 0
	highest_player_level = 1
	run_end_reason = ""
	final_weapons.clear()
	final_items.clear()
	equipped_weapons.clear()
	equipped_items.clear()
	pause_reason = &""


func _reset_player() -> void:
	player.velocity = Vector3.ZERO
	player.global_position = Vector3.ZERO
	player_stats.reset_run_modifiers()
	inventory.reset_for_run()
	xp.reset_progress()
	player_health.reset_health()


func _clear_runtime_entities() -> void:
	for enemy: Node in get_tree().get_nodes_in_group("enemies"):
		enemy.queue_free()
	for pickup: Node in get_tree().get_nodes_in_group("xp_pickups"):
		pickup.queue_free()


func _snapshot_build() -> void:
	_refresh_equipped_build()
	final_weapons.clear()
	final_weapons.assign(equipped_weapons)
	final_items.clear()
	final_items.assign(equipped_items)


func _refresh_equipped_build() -> void:
	equipped_weapons.clear()
	for weapon: WeaponInstance in inventory.weapons:
		equipped_weapons.append({"id": weapon.data.id, "name": weapon.data.display_name, "level": weapon.level})
	equipped_items.clear()
	for item: ItemInstance in inventory.items:
		equipped_items.append({"id": item.data.id, "name": item.data.display_name, "level": item.level})


func _on_player_died() -> void:
	EventBus.player_died.emit()
	end_run("player_death")


func _on_player_damaged(amount: float) -> void:
	if run_active:
		total_damage_received += amount
		EventBus.run_stats_changed.emit()


func _on_enemy_killed(_enemy_id: StringName) -> void:
	if run_active:
		enemies_killed += 1
		EventBus.run_stats_changed.emit()


func _on_damage_dealt(amount: float, _position: Vector3, _critical: bool) -> void:
	if run_active:
		total_damage_dealt += amount


func _on_xp_collected(amount: int) -> void:
	if run_active:
		total_xp_collected += amount
		EventBus.run_stats_changed.emit()


func _on_player_level_up(level: int) -> void:
	highest_player_level = maxi(highest_player_level, level)
	EventBus.run_stats_changed.emit()


func _on_upgrade_selection_started() -> void:
	if current_state != GameState.PLAYING:
		return
	change_state(GameState.LEVEL_UP)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_upgrade_selection_finished() -> void:
	if current_state != GameState.LEVEL_UP or not run_active:
		return
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	change_state(GameState.PLAYING)


func _on_inventory_opened() -> void:
	if current_state == GameState.PLAYING:
		pause_game(&"inventory")


func _on_inventory_closed() -> void:
	if current_state == GameState.PAUSED and pause_reason == &"inventory":
		resume_game()


func _on_difficulty_changed(level: int, _values: Dictionary) -> void:
	difficulty_level = level
	EventBus.run_stats_changed.emit()
