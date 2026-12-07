
extends Node

enum GameState {
	MENU,
	LOADING,
	PLAYING,
	PAUSED,
	GAME_OVER
}

signal state_changed(previous: GameState, current: GameState)

var current_state: GameState = GameState.MENU

var run_seed: int = 0
var run_time: float = 0.0
var run_active: bool = false

var rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.randomize()

	EventBus.player_died.connect(_on_player_died)

	print("[GameManager] Initialized")


func _process(delta: float) -> void:
	if current_state == GameState.PLAYING and run_active:
		run_time += delta
		EventBus.run_time_changed.emit(run_time)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if current_state == GameState.PLAYING:
			pause_game()
		elif current_state == GameState.PAUSED:
			resume_game()


# =========================
# GAME STATE
# =========================

func change_state(new_state: GameState) -> void:
	if current_state == new_state:
		return

	var previous_state: GameState = current_state
	current_state = new_state

	state_changed.emit(previous_state, current_state)

	print("[GameManager] State: ", GameState.keys()[current_state])


# =========================
# RUN MANAGEMENT
# =========================

func start_run(custom_seed: int = -1) -> void:
	if run_active:
		return

	get_tree().paused = false
	run_time = 0.0
	run_active = true

	if custom_seed == -1:
		run_seed = rng.randi()
	else:
		run_seed = custom_seed

	change_state(GameState.PLAYING)

	EventBus.run_started.emit(run_seed)

	print("[GameManager] Run started")
	print("[GameManager] World seed: ", run_seed)


func end_run(reason: String = "death") -> void:
	if not run_active:
		return

	run_active = false

	change_state(GameState.GAME_OVER)

	EventBus.run_ended.emit(reason)

	print("[GameManager] Run ended: ", reason)
	print("[GameManager] Survival time: ", run_time)

	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func restart_run() -> void:
	get_tree().paused = false
	run_active = false
	run_time = 0.0

	change_state(GameState.LOADING)

	get_tree().reload_current_scene()


# =========================
# PAUSE SYSTEM
# =========================

func pause_game() -> void:
	if current_state != GameState.PLAYING:
		return

	change_state(GameState.PAUSED)

	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func resume_game() -> void:
	if current_state != GameState.PAUSED:
		return

	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	change_state(GameState.PLAYING)


# =========================
# PLAYER EVENTS
# =========================

func _on_player_died() -> void:
	end_run("player_death")
