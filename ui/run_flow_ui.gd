extends CanvasLayer

@onready var game_manager: GameManager = $"../Systems/GameManager"

var main_menu: Control
var character_menu: Control
var pause_menu: Control
var game_over_menu: Control
var loading_screen: Control
var game_over_title: Label
var summary_label: Label
var selecting_character: bool = false


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	main_menu = _create_main_menu()
	character_menu = _create_character_menu()
	loading_screen = _create_loading_screen()
	pause_menu = _create_pause_menu()
	game_over_menu = _create_game_over_menu()
	game_manager.state_changed.connect(_on_state_changed)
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
	main_menu.visible = state == GameManager.GameState.MENU and not selecting_character
	character_menu.visible = state == GameManager.GameState.MENU and selecting_character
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
