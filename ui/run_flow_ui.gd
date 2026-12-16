extends CanvasLayer

@onready var game_manager: GameManager = $"../Systems/GameManager"
@onready var progression: PermanentProgression = $"../Systems/PermanentProgression"

var main_menu: Control
var character_menu: Control
var pause_menu: Control
var game_over_menu: Control
var loading_screen: Control
var game_over_title: Label
var summary_label: Label
var selecting_character: bool = false
var showing_missions: bool = false
var missions_menu: Control
var missions_list: VBoxContainer
var mission_notification: Label


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	main_menu = _create_main_menu()
	missions_menu = _create_missions_menu()
	character_menu = _create_character_menu()
	loading_screen = _create_loading_screen()
	pause_menu = _create_pause_menu()
	game_over_menu = _create_game_over_menu()
	game_manager.state_changed.connect(_on_state_changed)
	progression.progression_changed.connect(_refresh_missions)
	progression.mission_completed_local.connect(_on_mission_completed)
	mission_notification = Label.new()
	mission_notification.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mission_notification.add_theme_font_size_override("font_size", 18)
	mission_notification.add_theme_color_override("font_color", Color("#FFD166"))
	add_child(mission_notification)
	mission_notification.set_anchors_preset(Control.PRESET_CENTER_TOP)
	mission_notification.offset_left = -260.0; mission_notification.offset_right = 260.0; mission_notification.offset_top = 30.0; mission_notification.offset_bottom = 65.0
	mission_notification.hide()
	_refresh_state(game_manager.current_state)


func _create_main_menu() -> Control:
	var overlay: Control = _make_overlay()
	var layout: VBoxContainer = _make_centered_layout(overlay)
	var title := Label.new()
	title.text = "BEYOND THE FALL"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	layout.add_child(title)
	layout.add_child(_make_button("PLAY", _open_character_selection))
	layout.add_child(_make_button("MISSIONS", _open_missions))
	layout.add_child(_make_button("QUIT GAME", get_tree().quit))
	return overlay


func _create_character_menu() -> Control:
	var overlay: Control = _make_overlay()
	var center := CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 16)
	center.add_child(layout)
	var title := Label.new()
	title.text = "SELECT CHARACTER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	layout.add_child(title)
	var cards := HBoxContainer.new()
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("separation", 12)
	layout.add_child(cards)
	for definition: CharacterData in game_manager.character_definitions:
		cards.add_child(_create_character_card(definition))
	var back := _make_button("BACK", _close_character_selection)
	back.custom_minimum_size = Vector2(280, 48)
	layout.add_child(back)
	return overlay


func _create_character_card(definition: CharacterData) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(250, 330)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.05, 0.075, 0.96)
	style.border_color = Color("#79DEEE") if game_manager.is_character_available(definition) else Color(0.35, 0.38, 0.42, 0.8)
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 12.0
	style.content_margin_bottom = 12.0
	card.add_theme_stylebox_override("panel", style)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	card.add_child(content)
	var name_label := Label.new()
	name_label.text = definition.display_name
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 22)
	content.add_child(name_label)
	if definition.portrait != null:
		var portrait := TextureRect.new()
		portrait.texture = definition.portrait
		portrait.custom_minimum_size = Vector2(0, 54)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		content.add_child(portrait)
	else:
		var placeholder := Label.new()
		placeholder.text = "[ CUBE ]"
		placeholder.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		placeholder.add_theme_font_size_override("font_size", 18)
		placeholder.add_theme_color_override("font_color", Color("#79DEEE"))
		content.add_child(placeholder)
	var description := Label.new()
	description.text = definition.description
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.custom_minimum_size.y = 58
	content.add_child(description)
	var stats_label := Label.new()
	stats_label.text = "HP: %d\nRegeneration: %.2f/s" % [int(definition.base_stats.get(PlayerStats.MAX_HEALTH, 100.0)), float(definition.base_stats.get(PlayerStats.HEALTH_REGENERATION, 0.0))]
	stats_label.add_theme_color_override("font_color", Color("#FFD166"))
	content.add_child(stats_label)
	var traits := Label.new()
	traits.text = "+ %s\n- %s" % [", ".join(definition.advantages), ", ".join(definition.disadvantages)]
	traits.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	traits.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(traits)
	var unlocked: bool = game_manager.is_character_available(definition)
	var status := Label.new()
	status.text = "UNLOCKED" if unlocked else "LOCKED"
	var mission: MissionData = progression.get_unlock_mission(definition.id)
	if mission != null and not progression.is_character_unlocked(definition.id):
		var value: float = progression.get_mission_progress(mission)
		status.text = "%s\n%s: %s / %s" % ["DEV UNLOCK" if unlocked else "LOCKED", mission.title, _format_mission_value(mission, value), _format_mission_value(mission, mission.target_value)]
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_color_override("font_color", Color("#52D273") if unlocked else Color("#A0A7B0"))
	content.add_child(status)
	var select := _make_button("SELECT" if unlocked else "LOCKED", _select_character.bind(definition.id))
	select.custom_minimum_size = Vector2(0, 46)
	select.disabled = not unlocked
	content.add_child(select)
	return card


func _open_character_selection() -> void:
	if game_manager.current_state != GameManager.GameState.MENU:
		return
	selecting_character = true
	_refresh_state(game_manager.current_state)


func _close_character_selection() -> void:
	selecting_character = false
	_refresh_state(game_manager.current_state)


func _create_missions_menu() -> Control:
	var overlay: Control = _make_overlay()
	var center := CenterContainer.new(); overlay.add_child(center); center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout := VBoxContainer.new(); layout.custom_minimum_size = Vector2(620, 0); layout.add_theme_constant_override("separation", 12); center.add_child(layout)
	var title := Label.new(); title.text = "MISSIONS"; title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; title.add_theme_font_size_override("font_size", 34); layout.add_child(title)
	missions_list = VBoxContainer.new(); missions_list.add_theme_constant_override("separation", 10); layout.add_child(missions_list)
	layout.add_child(_make_button("BACK", _close_missions))
	return overlay


func _open_missions() -> void:
	showing_missions = true; _refresh_missions(); _refresh_state(game_manager.current_state)


func _close_missions() -> void:
	showing_missions = false; _refresh_state(game_manager.current_state)


func _refresh_missions() -> void:
	if missions_list == null: return
	for child: Node in missions_list.get_children(): child.queue_free()
	for mission: MissionData in progression.missions:
		var block := VBoxContainer.new()
		var label := Label.new(); var value: float = progression.get_mission_progress(mission); var done: bool = progression.completed_missions.has(mission.id)
		label.text = "%s%s\n%s\n%s / %s" % ["✓ " if done else "", mission.title, mission.description, _format_mission_value(mission, value), _format_mission_value(mission, mission.target_value)]; label.add_theme_color_override("font_color", Color("#52D273") if done else Color("#F0F5FA")); block.add_child(label)
		var bar := ProgressBar.new(); bar.max_value = mission.target_value; bar.value = minf(value, mission.target_value); bar.custom_minimum_size = Vector2(620, 12); bar.show_percentage = false; block.add_child(bar); missions_list.add_child(block)


func _format_mission_value(mission: MissionData, value: float) -> String:
	if mission.objective_type == &"survival_time": return "%02d:%02d" % [floori(value) / 60, floori(value) % 60]
	return "%d" % floori(value)


func _on_mission_completed(mission: MissionData) -> void:
	mission_notification.text = "MISSION COMPLETE · %s\n%s unlocked" % [mission.title, String(mission.reward_id).capitalize()]
	mission_notification.modulate.a = 1.0; mission_notification.show()
	var tween := mission_notification.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS); tween.tween_interval(3.0); tween.tween_property(mission_notification, "modulate:a", 0.0, 0.5); tween.tween_callback(mission_notification.hide)


func _select_character(id: StringName) -> void:
	if not game_manager.select_character(id):
		return
	selecting_character = false
	character_menu.hide()
	game_manager.start_run()


func _create_pause_menu() -> Control:
	var overlay: Control = _make_overlay()
	var layout: VBoxContainer = _make_centered_layout(overlay)
	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 38)
	layout.add_child(title)
	layout.add_child(_make_button("RESUME", game_manager.resume_game))
	layout.add_child(_make_button("MAIN MENU", game_manager.return_to_main_menu))
	return overlay


func _create_loading_screen() -> Control:
	var overlay: Control = _make_overlay()
	var layout: VBoxContainer = _make_centered_layout(overlay)
	var title := Label.new()
	title.text = "GENERATING FRACTURED LANDS..."
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	layout.add_child(title)
	var hint := Label.new()
	hint.text = "Building modules, validating routes and spawn surfaces"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(hint)
	return overlay


func _create_game_over_menu() -> Control:
	var overlay: Control = _make_overlay()
	var layout: VBoxContainer = _make_centered_layout(overlay)
	game_over_title = Label.new()
	game_over_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game_over_title.add_theme_font_size_override("font_size", 38)
	layout.add_child(game_over_title)
	summary_label = Label.new()
	summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	summary_label.add_theme_font_size_override("font_size", 18)
	layout.add_child(summary_label)
	layout.add_child(_make_button("RESTART RUN", game_manager.restart_run))
	layout.add_child(_make_button("MAIN MENU", game_manager.return_to_main_menu))
	return overlay


func _make_overlay() -> Control:
	var overlay := Control.new()
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color(0.015, 0.02, 0.035, 0.9)
	overlay.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return overlay


func _make_centered_layout(overlay: Control) -> VBoxContainer:
	var center := CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	layout.custom_minimum_size = Vector2(460, 0)
	layout.add_theme_constant_override("separation", 16)
	center.add_child(layout)
	return layout


func _make_button(text_value: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text_value
	button.custom_minimum_size = Vector2(420, 60)
	button.add_theme_font_size_override("font_size", 20)
	button.pressed.connect(callback)
	return button


func _on_state_changed(_previous: GameManager.GameState, current: GameManager.GameState) -> void:
	_refresh_state(current)


func _refresh_state(state: GameManager.GameState) -> void:
	main_menu.visible = state == GameManager.GameState.MENU and not selecting_character and not showing_missions
	character_menu.visible = state == GameManager.GameState.MENU and selecting_character
	missions_menu.visible = state == GameManager.GameState.MENU and showing_missions
	loading_screen.visible = state == GameManager.GameState.LOADING
	pause_menu.visible = state == GameManager.GameState.PAUSED and game_manager.pause_reason == &"regular"
	game_over_menu.visible = state in [GameManager.GameState.GAME_OVER, GameManager.GameState.RUN_COMPLETED]
	if game_over_menu.visible:
		_refresh_summary(state == GameManager.GameState.RUN_COMPLETED)


func _refresh_summary(completed: bool) -> void:
	game_over_title.text = "RUN COMPLETED" if completed else "GAME OVER"
	var weapon_lines := PackedStringArray()
	for entry: Dictionary in game_manager.final_weapons:
		weapon_lines.append("%s Lv.%d" % [entry["name"], entry["level"]])
	var item_lines := PackedStringArray()
	for entry: Dictionary in game_manager.final_items:
		item_lines.append("%s Lv.%d" % [entry["name"], entry["level"]])
	summary_label.text = "Survival: %s\nLevel: %d\nEnemies defeated: %d\nBosses defeated: %d\nWeapon fusions: %d\nDamage dealt: %.0f\nDamage received: %.0f\nXP collected: %d\n\nWeapons: %s\nItems: %s" % [
		game_manager.get_formatted_time(),
		game_manager.highest_player_level,
		game_manager.enemies_killed,
		game_manager.bosses_killed,
		game_manager.fusions_completed,
		game_manager.total_damage_dealt,
		game_manager.total_damage_received,
		game_manager.total_xp_collected,
		", ".join(weapon_lines) if not weapon_lines.is_empty() else "None",
		", ".join(item_lines) if not item_lines.is_empty() else "None",
	]
