extends CanvasLayer

@onready var game_manager: GameManager = $"../Systems/GameManager"
@onready var director: DifficultyDirector = $"../Systems/DifficultyDirector"
@onready var spawner: EnemySpawner = $"../Systems/EnemySpawner"
@onready var player: CharacterBody3D = $"../Entities/Player"
@onready var health: HealthComponent = $"../Entities/Player/HealthComponent"
@onready var xp: XPComponent = $"../Entities/Player/XPComponent"
@onready var stats: PlayerStats = $"../Entities/Player/PlayerStats"
@onready var inventory: BuildInventory = $"../Entities/Player/BuildInventory"
@onready var weapons: WeaponController = $"../Entities/Player/WeaponController"

var panel: PanelContainer
var text_label: Label
var refresh_timer: float = 0.0


func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()
		return
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	panel = PanelContainer.new()
	panel.position = Vector2(330, 18)
	panel.custom_minimum_size = Vector2(450, 470)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.01, 0.015, 0.025, 0.92)
	style.border_color = Color("#FF9F1C")
	style.set_border_width_all(2)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	text_label = Label.new()
	text_label.add_theme_font_size_override("font_size", 14)
	panel.add_child(text_label)
	panel.hide()


func _process(delta: float) -> void:
	if panel == null or not panel.visible:
		return
	refresh_timer -= delta
	if refresh_timer <= 0.0:
		refresh_timer = 0.2
		_refresh_text()


func _unhandled_input(event: InputEvent) -> void:
	if panel == null:
		return
	if event.is_action_pressed("debug_menu"):
		panel.visible = not panel.visible
		if panel.visible:
			_refresh_text()
		get_viewport().set_input_as_handled()
		return
	if not panel.visible or not game_manager.run_active or not event is InputEventKey:
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_1: spawner.spawn_debug_enemy(&"grunt")
		KEY_2: spawner.spawn_debug_enemy(&"runner")
		KEY_3: spawner.spawn_debug_enemy(&"brute")
		KEY_4: spawner.spawn_debug_enemy(&"jumper")
		KEY_X: xp.add_xp(25)
		KEY_H: health.heal(50.0)
		KEY_K: health.take_damage(health.current_health)
		KEY_D: director.advance_debug_difficulty(60.0)
		KEY_P: director.set_debug_profile(not director.debug_profile_active)
		_: return
	get_viewport().set_input_as_handled()
	_refresh_text()


func _refresh_text() -> void:
	var values: Dictionary = director.get_values()
	var weapon_lines := PackedStringArray()
	for weapon: WeaponInstance in inventory.weapons:
		weapon_lines.append("  %s L%d: %.1f dmg / %.2fs / %.1fm" % [
			weapon.data.display_name,
			weapon.level,
			weapons.get_damage(weapon),
			weapons.get_attack_interval(weapon),
			weapons.get_attack_range(weapon),
		])
	text_label.text = "DEBUG  [F3]\nFPS: %d   Speed: %.1f\nState: %s   Profile: %s\nActive enemies: %d   Total spawns: %d\nKills: %d   XP pickups: %d\nDifficulty: %d (+%.0fs)\nHP x%.2f  DMG x%.2f  SPD x%.2f\nSpawn %.2fs  Limit %d  Elite %.1f%%\nEnemy HP x%.2f  DMG x%.2f  SPD x%.2f\n\nWeapons:\n%s\n\nControls: 1-4 spawn types | X XP | H heal\nK kill | D +difficulty | P accelerated profile" % [
		Engine.get_frames_per_second(),
		Vector2(player.velocity.x, player.velocity.z).length(),
		game_manager.get_state_name(),
		director.get_profile().profile_id,
		get_tree().get_nodes_in_group("enemies").size(),
		spawner.total_spawned,
		game_manager.enemies_killed,
		get_tree().get_nodes_in_group("xp_pickups").size(),
		game_manager.difficulty_level,
		director.debug_time_offset,
		stats.get_value(PlayerStats.MAX_HEALTH) / 100.0,
		stats.get_value(PlayerStats.WEAPON_DAMAGE),
		stats.get_value(PlayerStats.MOVEMENT_SPEED),
		float(values.get("spawn_interval", 0.0)),
		int(values.get("enemy_limit", 0)),
		float(values.get("elite_chance", 0.0)) * 100.0,
		float(values.get("health", 1.0)),
		float(values.get("damage", 1.0)),
		float(values.get("speed", 1.0)),
		"\n".join(weapon_lines),
	]
