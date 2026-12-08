extends CanvasLayer

@onready var player: CharacterBody3D = $"../Entities/Player"
@onready var health: HealthComponent = $"../Entities/Player/HealthComponent"
@onready var xp: XPComponent = $"../Entities/Player/XPComponent"
@onready var inventory: BuildInventory = $"../Entities/Player/BuildInventory"
@onready var stats: PlayerStats = $"../Entities/Player/PlayerStats"
@onready var weapon_controller: WeaponController = $"../Entities/Player/WeaponController"
@onready var game_manager: GameManager = $"../Systems/GameManager"

var health_bar: ProgressBar
var health_label: Label
var xp_bar: ProgressBar
var xp_label: Label
var weapon_labels: Array[Label] = []
var item_labels: Array[Label] = []
var overview: PanelContainer
var overview_text: Label
var cooldown_refresh: float = 0.0
var run_time_label: Label
var run_stats_label: Label
var boss_panel: VBoxContainer
var boss_name_label: Label
var boss_health_bar: ProgressBar
var boss_phase_label: Label
var active_boss: BossController


func _ready() -> void:
	layer = 2
	process_mode = Node.PROCESS_MODE_ALWAYS
	create_health_bar()
	create_xp_display()
	create_slot_display()
	create_inventory_overview()
	create_run_display()
	create_boss_display()
	health.health_changed.connect(_on_health_changed)
	xp.xp_changed.connect(_on_xp_changed)
	inventory.inventory_changed.connect(_refresh_inventory)
	stats.stats_changed.connect(_on_stats_changed)
	EventBus.run_time_changed.connect(_on_run_time_changed)
	EventBus.run_stats_changed.connect(_refresh_run_stats)
	EventBus.run_state_changed.connect(_on_run_state_changed)
	EventBus.boss_encounter_started.connect(_on_boss_encounter_started)
	EventBus.boss_encounter_ended.connect(_on_boss_encounter_ended)
	EventBus.boss_health_changed.connect(_on_boss_health_changed)
	EventBus.boss_phase_changed.connect(_on_boss_phase_changed)
	_on_health_changed(health.current_health, health.max_health)
	_on_xp_changed(xp.current_xp, xp.required_xp, xp.level)
	_refresh_inventory()


func _process(delta: float) -> void:
	cooldown_refresh -= delta
	if cooldown_refresh <= 0.0:
		cooldown_refresh = 0.1
		_refresh_weapon_slots()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory"):
		if overview.visible:
			overview.hide()
			EventBus.inventory_closed.emit()
		elif game_manager.current_state == GameManager.GameState.PLAYING:
			overview.show()
			_refresh_overview()
			EventBus.inventory_opened.emit()
		get_viewport().set_input_as_handled()


func create_run_display() -> void:
	run_time_label = Label.new()
	run_time_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	run_time_label.position = Vector2(-210, 18)
	run_time_label.size = Vector2(185, 30)
	run_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	run_time_label.add_theme_font_size_override("font_size", 22)
	add_child(run_time_label)
	run_stats_label = Label.new()
	run_stats_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	run_stats_label.position = Vector2(-285, 52)
	run_stats_label.size = Vector2(260, 60)
	run_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(run_stats_label)
	_on_run_time_changed(0.0)
	_refresh_run_stats()


func create_health_bar() -> void:
	health_label = Label.new()
	health_label.position = Vector2(25, 18)
	health_label.add_theme_font_size_override("font_size", 18)
	add_child(health_label)
	health_bar = _make_bar(Vector2(25, 45), Vector2(280, 22), Color("#D93636"), 4)
	add_child(health_bar)


func create_boss_display() -> void:
	boss_panel = VBoxContainer.new()
	boss_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	boss_panel.position = Vector2(-300, 18)
	boss_panel.size = Vector2(600, 82)
	boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_name_label = Label.new()
	boss_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_name_label.add_theme_font_size_override("font_size", 22)
	boss_panel.add_child(boss_name_label)
	boss_health_bar = _make_bar(Vector2.ZERO, Vector2(600, 22), Color("#D63447"), 5)
	boss_health_bar.custom_minimum_size = Vector2(600, 22)
	boss_panel.add_child(boss_health_bar)
	boss_phase_label = Label.new()
	boss_phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_phase_label.add_theme_font_size_override("font_size", 15)
	boss_panel.add_child(boss_phase_label)
	add_child(boss_panel)
	boss_panel.hide()


func create_xp_display() -> void:
	xp_label = Label.new()
	xp_label.position = Vector2(25, 78)
	xp_label.add_theme_font_size_override("font_size", 16)
	add_child(xp_label)
	xp_bar = _make_bar(Vector2(25, 105), Vector2(280, 12), Color("#00C8FF"), 3)
	add_child(xp_bar)


func create_slot_display() -> void:
	var weapon_title := Label.new()
	weapon_title.position = Vector2(25, 135)
	weapon_title.text = "WEAPONS"
	weapon_title.add_theme_font_size_override("font_size", 15)
	add_child(weapon_title)
	for i: int in range(inventory.weapon_slot_count):
		var label := _make_slot_label(Vector2(25, 160 + i * 36), Vector2(280, 30))
		weapon_labels.append(label)
		add_child(label)
	var item_title := Label.new()
	item_title.position = Vector2(25, 275)
	item_title.text = "PASSIVE ITEMS"
	item_title.add_theme_font_size_override("font_size", 15)
	add_child(item_title)
	for i: int in range(inventory.item_slot_count):
		var label := _make_slot_label(Vector2(25, 300 + i * 36), Vector2(280, 30))
		item_labels.append(label)
		add_child(label)


func create_inventory_overview() -> void:
	overview = PanelContainer.new()
	overview.set_anchors_preset(Control.PRESET_CENTER)
	overview.position = Vector2(-310, -260)
	overview.custom_minimum_size = Vector2(620, 520)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.04, 0.07, 0.94)
	style.border_color = Color("#00C8FF")
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	overview.add_theme_stylebox_override("panel", style)
	add_child(overview)
	overview_text = Label.new()
	overview_text.add_theme_font_size_override("font_size", 17)
	overview_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	overview_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	overview_text.text = "Inventory"
	overview.add_child(overview_text)
	overview.hide()


func _make_bar(position_value: Vector2, size_value: Vector2, color: Color, radius: int) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.position = position_value
	bar.size = size_value
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background := StyleBoxFlat.new()
	background.bg_color = Color("#252525")
	background.set_corner_radius_all(radius)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(radius)
	bar.add_theme_stylebox_override("background", background)
	bar.add_theme_stylebox_override("fill", fill)
	return bar


func _make_slot_label(position_value: Vector2, size_value: Vector2) -> Label:
	var label := Label.new()
	label.position = position_value
	label.size = size_value
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color("#E7F5FF"))
	return label


func _on_health_changed(current: float, maximum: float) -> void:
	health_bar.max_value = maximum
	health_bar.value = current
	health_label.text = "HP  %d / %d" % [int(current), int(maximum)]


func _on_xp_changed(current: int, required: int, level: int) -> void:
	xp_bar.max_value = required
	xp_bar.value = current
	xp_label.text = "LEVEL %d   |   XP %d / %d" % [level, current, required]


func _refresh_inventory() -> void:
	_refresh_weapon_slots()
	for i: int in range(item_labels.size()):
		if i < inventory.items.size():
			var item: ItemInstance = inventory.items[i]
			item_labels[i].text = "[%d] %s  Lv.%d" % [i + 1, item.data.display_name, item.level]
		else:
			item_labels[i].text = "[%d] -- Empty --" % [i + 1]
	if overview.visible:
		_refresh_overview()


func _refresh_weapon_slots() -> void:
	for i: int in range(weapon_labels.size()):
		if i < inventory.weapons.size():
			var weapon: WeaponInstance = inventory.weapons[i]
			weapon_labels[i].text = "[%d] %s  Lv.%d  %.1fs" % [
				i + 1,
				weapon.data.display_name,
				weapon.level,
				weapon.cooldown_remaining,
			]
		else:
			weapon_labels[i].text = "[%d] -- Empty --" % [i + 1]


func _on_stats_changed(_stat_id: StringName, _value: float) -> void:
	if overview.visible:
		_refresh_overview()


func _on_run_time_changed(elapsed_time: float) -> void:
	var seconds: int = floori(elapsed_time)
	run_time_label.text = "%02d:%02d" % [seconds / 60, seconds % 60]


func _refresh_run_stats() -> void:
	var text: String = "Kills: %d   Bosses: %d   Difficulty: %d" % [
		game_manager.enemies_killed,
		game_manager.bosses_killed,
		game_manager.difficulty_level,
	]
	if OS.is_debug_build():
		text += "\nActive enemies: %d" % get_tree().get_nodes_in_group("enemies").size()
	run_stats_label.text = text


func _on_run_state_changed(_previous: int, current: int) -> void:
	if overview.visible and current != GameManager.GameState.PAUSED:
		overview.hide()


func _on_boss_encounter_started(boss: Node) -> void:
	active_boss = boss as BossController
	if active_boss == null:
		return
	boss_name_label.text = active_boss.data.display_name
	boss_phase_label.text = "PHASE 1"
	boss_phase_label.add_theme_color_override("font_color", Color.WHITE)
	boss_health_bar.max_value = active_boss.health.max_health
	boss_health_bar.value = active_boss.health.current_health
	boss_panel.show()


func _on_boss_encounter_ended(boss: Node) -> void:
	if boss != active_boss:
		return
	active_boss = null
	boss_panel.hide()


func _on_boss_health_changed(boss: Node, current: float, maximum: float) -> void:
	if boss != active_boss:
		return
	boss_health_bar.max_value = maximum
	boss_health_bar.value = current


func _on_boss_phase_changed(boss: Node, new_phase: int) -> void:
	if boss != active_boss:
		return
	boss_phase_label.text = "PHASE %d  -  ENRAGED" % new_phase
	boss_phase_label.add_theme_color_override("font_color", Color("#FF9F1C"))
	var tween := boss_phase_label.create_tween()
	tween.tween_property(boss_phase_label, "modulate", Color.WHITE * 1.6, 0.15)
	tween.tween_property(boss_phase_label, "modulate", Color.WHITE, 0.45)


func _refresh_overview() -> void:
	var lines: PackedStringArray = ["BUILD OVERVIEW  (Tab to close)", "", "Weapons"]
	for weapon: WeaponInstance in inventory.weapons:
		lines.append("  %s Lv.%d  |  %.1f dmg  |  %.2fs  |  %.1fm" % [
			weapon.data.display_name,
			weapon.level,
			weapon_controller.get_damage(weapon),
			weapon_controller.get_attack_interval(weapon),
			weapon_controller.get_attack_range(weapon),
		])
	lines.append("")
	lines.append("Passive Items")
	for item: ItemInstance in inventory.items:
		lines.append("  %s Lv.%d/%d" % [item.data.display_name, item.level, item.data.max_level])
	lines.append("")
	lines.append("Effective Stats")
	lines.append("  Damage x%.2f    Attack speed x%.2f" % [
		stats.get_value(PlayerStats.WEAPON_DAMAGE),
		stats.get_value(PlayerStats.ATTACK_SPEED),
	])
	lines.append("  Range x%.2f     Crit +%.0f%%" % [
		stats.get_value(PlayerStats.WEAPON_RANGE),
		stats.get_value(PlayerStats.CRITICAL_CHANCE) * 100.0,
	])
	lines.append("  Move x%.2f      Max HP %.0f" % [
		stats.get_value(PlayerStats.MOVEMENT_SPEED),
		stats.get_value(PlayerStats.MAX_HEALTH),
	])
	lines.append("  Magnet %.1fm    XP x%.2f" % [
		stats.get_value(PlayerStats.XP_MAGNET_RADIUS),
		stats.get_value(PlayerStats.XP_GAIN),
	])
	overview_text.text = "\n".join(lines)
