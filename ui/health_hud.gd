extends CanvasLayer

@onready var player: CharacterBody3D = $"../Entities/Player"
@onready var health: HealthComponent = $"../Entities/Player/HealthComponent"
@onready var xp: XPComponent = $"../Entities/Player/XPComponent"
@onready var inventory: BuildInventory = $"../Entities/Player/BuildInventory"
@onready var stats: PlayerStats = $"../Entities/Player/PlayerStats"
@onready var weapon_controller: WeaponController = $"../Entities/Player/WeaponController"
@onready var game_manager: GameManager = $"../Systems/GameManager"
@onready var consumables: ConsumableController = $"../Entities/Player/ConsumableController"
@onready var movement: MovementController = $"../Entities/Player/MovementController"
@onready var arcana: ArcanaController = $"../Entities/Player/ArcanaController"
@onready var zapper: ZapperController = $"../Entities/Player/ZapperController"

var health_bar: ProgressBar
var health_label: Label
var xp_bar: ProgressBar
var xp_label: Label
var weapon_labels: Array[Label] = []
var item_labels: Array[Label] = []
var overview: PanelContainer
var overview_text: Label
var cooldown_refresh: float = 0.0
var run_info_refresh: float = 0.0
var run_time_label: Label
var run_stats_label: Label
var boss_frame: PanelContainer
var boss_panel: VBoxContainer
var boss_name_label: Label
var boss_health_bar: ProgressBar
var boss_phase_label: Label
var active_boss: BossController
var gold_label: Label
var consumable_labels: Array[Label] = []
var active_effects_label: Label
var fusion_banner: Label
var glide_label: Label
var arcana_status_label: Label
var zapper_status_label: Label

# Shared HUD layout and styles. No gameplay state is stored here.
const HUD_MARGIN: float = 16.0
const HUD_TEXT := Color("#F0F5FA")
const HUD_MUTED := Color("#B9CAD5")
const HUD_CYAN := Color("#79DEEE")
const HUD_GOLD := Color("#FFD166")

var hud_root: Control
var empty_slot_style: StyleBoxFlat
var weapon_slot_style: StyleBoxFlat
var ultra_slot_style: StyleBoxFlat
var item_slot_style: StyleBoxFlat
var consumable_slot_style: StyleBoxFlat


func _ready() -> void:
	layer = 2
	process_mode = Node.PROCESS_MODE_ALWAYS
	_create_hud_root()
	create_player_status_display()
	create_slot_display()
	create_inventory_overview()
	create_run_display()
	create_boss_display()
	create_consumable_display()
	create_fusion_banner()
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
	EventBus.gold_changed.connect(_on_gold_changed)
	EventBus.weapon_fused.connect(_on_weapon_fused)
	consumables.slots_changed.connect(_on_consumable_slots_changed)
	consumables.effects_changed.connect(_on_consumable_effects_changed)
	_on_health_changed(health.current_health, health.max_health)
	_on_xp_changed(xp.current_xp, xp.required_xp, xp.level)
	_refresh_inventory()
	_on_gold_changed(game_manager.gold)
	_on_consumable_slots_changed(consumables.slots)
	_on_consumable_effects_changed(consumables.get_active_effects(), consumables.second_chance_ready)


func _process(delta: float) -> void:
	if glide_label != null:
		glide_label.visible = movement.glide_enabled
		if glide_label.visible:
			glide_label.text = "GLIDE  %.1f / %.1fs%s" % [movement.glide_remaining, movement.glide_max_duration + movement.glide_bonus_duration, "  ACTIVE" if movement.gliding else ""]
	if arcana_status_label != null:
		arcana_status_label.visible = arcana.active
		if arcana_status_label.visible:
			arcana_status_label.text = "OVERFLOW  %.1fs" % arcana.overflow_remaining if arcana.overflow_active else "OVERFLOW  %d / %d KILLS" % [arcana.kill_charge, arcana.kills_required]
	if zapper_status_label != null:
		zapper_status_label.visible = zapper.active
		if zapper_status_label.visible:
			zapper_status_label.text = "STATIC CHARGE  %d%%" % floori(zapper.static_charge)
	cooldown_refresh -= delta
	if cooldown_refresh <= 0.0:
		cooldown_refresh = 0.1
		_refresh_weapon_slots()
	run_info_refresh -= delta
	if run_info_refresh <= 0.0:
		run_info_refresh = 0.5
		_refresh_run_stats()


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
	var layout := _make_hud_block(Control.PRESET_TOP_RIGHT, 184.0)
	layout.add_theme_constant_override("separation", 3)

	run_time_label = _make_text(25, HUD_TEXT)
	run_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	layout.add_child(run_time_label)

	gold_label = _make_text(17, HUD_GOLD)
	gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	layout.add_child(gold_label)

	run_stats_label = _make_text(12, HUD_MUTED)
	run_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	layout.add_child(run_stats_label)

	_on_run_time_changed(0.0)
	_refresh_run_stats()


func create_player_status_display() -> void:
	var layout := _make_hud_block(Control.PRESET_TOP_LEFT, 218.0)
	layout.add_theme_constant_override("separation", 4)

	health_label = _make_text(15, HUD_TEXT)
	layout.add_child(health_label)
	health_bar = _make_bar(Vector2(0, 7), Color("#EF5259"), 2)
	layout.add_child(health_bar)

	xp_label = _make_text(12, HUD_MUTED)
	layout.add_child(xp_label)
	xp_bar = _make_bar(Vector2(0, 4), Color("#40C8E8"), 1)
	layout.add_child(xp_bar)

	glide_label = _make_text(11, HUD_CYAN)
	glide_label.hide()
	layout.add_child(glide_label)
	arcana_status_label = _make_text(11, Color("#B48CFF"))
	arcana_status_label.hide()
	layout.add_child(arcana_status_label)
	zapper_status_label = _make_text(11, Color("#77DFFF"))
	zapper_status_label.hide()
	layout.add_child(zapper_status_label)


func create_boss_display() -> void:
	boss_frame = PanelContainer.new()
	boss_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	hud_root.add_child(boss_frame)
	boss_frame.set_anchors_preset(Control.PRESET_CENTER_TOP)
	boss_frame.grow_horizontal = Control.GROW_DIRECTION_BOTH
	boss_frame.grow_vertical = Control.GROW_DIRECTION_END

	boss_panel = VBoxContainer.new()
	boss_panel.add_theme_constant_override("separation", 3)
	boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_frame.add_child(boss_panel)

	boss_name_label = _make_text(16, HUD_TEXT)
	boss_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_name_label.clip_text = true
	boss_panel.add_child(boss_name_label)

	boss_health_bar = _make_bar(Vector2(0, 8), Color("#D63447"), 2)
	boss_panel.add_child(boss_health_bar)

	boss_phase_label = _make_text(11, HUD_MUTED)
	boss_phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_panel.add_child(boss_phase_label)

	_layout_boss_display()
	get_viewport().size_changed.connect(_layout_boss_display)
	boss_frame.hide()


func _layout_boss_display() -> void:
	var viewport_width: float = get_viewport().get_visible_rect().size.x
	var width: float = clampf(viewport_width - 480.0, 140.0, 340.0)
	var top: float = HUD_MARGIN if viewport_width >= 650.0 else 116.0
	boss_frame.offset_left = -width * 0.5
	boss_frame.offset_right = width * 0.5
	boss_frame.offset_top = top
	boss_frame.offset_bottom = top + 44.0


func create_fusion_banner() -> void:
	fusion_banner = _make_text(32, HUD_GOLD)
	add_child(fusion_banner)
	fusion_banner.set_anchors_preset(Control.PRESET_CENTER)
	fusion_banner.offset_left = -300.0
	fusion_banner.offset_right = 300.0
	fusion_banner.offset_top = -65.0
	fusion_banner.offset_bottom = 65.0
	fusion_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fusion_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fusion_banner.pivot_offset = fusion_banner.size * 0.5
	fusion_banner.hide()


func create_consumable_display() -> void:
	var layout := _make_hud_block(Control.PRESET_BOTTOM_RIGHT, 250.0)
	layout.add_theme_constant_override("separation", 4)

	var title := _make_section_title("CONSUMABLES")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	layout.add_child(title)

	var slots_row := HBoxContainer.new()
	slots_row.alignment = BoxContainer.ALIGNMENT_END
	slots_row.add_theme_constant_override("separation", 5)
	slots_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(slots_row)

	for index: int in range(ConsumableController.SLOT_COUNT):
		var label := _make_slot_label(Vector2(80, 42))
		consumable_labels.append(label)
		slots_row.add_child(label)

	# Separate anchored label: hiding inactive effects leaves no empty panel.
	active_effects_label = _make_text(12, HUD_CYAN)
	active_effects_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	active_effects_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	hud_root.add_child(active_effects_label)
	active_effects_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	active_effects_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	active_effects_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	active_effects_label.offset_left = -266.0
	active_effects_label.offset_right = -HUD_MARGIN
	active_effects_label.offset_top = -88.0
	active_effects_label.offset_bottom = -88.0
	active_effects_label.hide()


func create_slot_display() -> void:
	var layout := _make_hud_block(Control.PRESET_BOTTOM_LEFT, 320.0)
	layout.add_theme_constant_override("separation", 4)

	layout.add_child(_make_section_title("WEAPONS"))
	var weapons_row := HBoxContainer.new()
	weapons_row.add_theme_constant_override("separation", 5)
	weapons_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(weapons_row)

	for i: int in range(inventory.weapon_slot_count):
		var label := _make_slot_label(Vector2(76, 43))
		weapon_labels.append(label)
		weapons_row.add_child(label)

	layout.add_child(_make_section_title("PASSIVES"))
	var items_row := HBoxContainer.new()
	items_row.add_theme_constant_override("separation", 5)
	items_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(items_row)

	for i: int in range(inventory.item_slot_count):
		var label := _make_slot_label(Vector2(56, 35))
		label.add_theme_font_size_override("font_size", 11)
		item_labels.append(label)
		items_row.add_child(label)


func create_inventory_overview() -> void:
	overview = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.045, 0.065, 0.95)
	style.border_color = Color(0.35, 0.65, 0.75, 0.7)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 12.0
	style.content_margin_bottom = 12.0
	overview.add_theme_stylebox_override("panel", style)
	add_child(overview)
	overview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overview.anchor_left = 0.18
	overview.anchor_right = 0.82
	overview.anchor_top = 0.07
	overview.anchor_bottom = 0.93
	overview.offset_left = 0.0
	overview.offset_right = 0.0
	overview.offset_top = 0.0
	overview.offset_bottom = 0.0

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	overview.add_child(scroll)
	overview_text = _make_text(15, HUD_TEXT)
	overview_text.text = "Inventory"
	overview_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(overview_text)
	overview.hide()


func _create_hud_root() -> void:
	hud_root = Control.new()
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud_root)
	hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	empty_slot_style = _make_slot_style(Color(0.6, 0.7, 0.8, 0.20))
	weapon_slot_style = _make_slot_style(Color(0.32, 0.66, 0.86, 0.65))
	ultra_slot_style = _make_slot_style(Color(0.95, 0.72, 0.31, 0.85))
	item_slot_style = _make_slot_style(Color(0.42, 0.72, 0.66, 0.52))
	consumable_slot_style = _make_slot_style(Color(0.8, 0.72, 0.42, 0.60))


func _make_hud_block(preset: Control.LayoutPreset, width: float) -> VBoxContainer:
	var layout := VBoxContainer.new()
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(layout)
	layout.set_anchors_preset(preset)

	var right: bool = preset == Control.PRESET_TOP_RIGHT or preset == Control.PRESET_BOTTOM_RIGHT
	var bottom: bool = preset == Control.PRESET_BOTTOM_LEFT or preset == Control.PRESET_BOTTOM_RIGHT

	layout.grow_horizontal = Control.GROW_DIRECTION_BEGIN if right else Control.GROW_DIRECTION_END
	layout.grow_vertical = Control.GROW_DIRECTION_BEGIN if bottom else Control.GROW_DIRECTION_END

	layout.offset_left = -HUD_MARGIN - width if right else HUD_MARGIN
	layout.offset_right = -HUD_MARGIN if right else HUD_MARGIN + width
	layout.offset_top = -HUD_MARGIN if bottom else HUD_MARGIN
	layout.offset_bottom = -HUD_MARGIN if bottom else HUD_MARGIN
	return layout


func _make_text(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.04, 0.92))
	label.add_theme_constant_override("outline_size", 4)
	return label


func _make_slot_style(border_color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.05, 0.075, 0.72)
	style.border_color = border_color
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 3.0
	style.content_margin_right = 3.0
	style.content_margin_top = 2.0
	style.content_margin_bottom = 2.0
	return style


func _set_slot_appearance(label: Label, style: StyleBoxFlat, color: Color) -> void:
	if label.get_theme_stylebox("normal") != style:
		label.add_theme_stylebox_override("normal", style)
	if label.get_theme_color("font_color") != color:
		label.add_theme_color_override("font_color", color)


func _short_slot_name(display_name: String) -> String:
	# Full names and stats remain available in the Tab inventory.
	match display_name.to_lower():
		"nuclear pulse":
			return "NUCLEAR"
		"sonic devastator":
			return "SONIC"
		"thunderstorm":
			return "THUNDER"
		"chain lightning":
			return "CHAIN"
		"precision lens":
			return "PREC"
		"health potion":
			return "HEAL"
		"guardian shield":
			return "SHIELD"
		"xp magnet":
			return "XP MAG"
		"accelerator":
			return "ACCEL"
	var words := display_name.split(" ", false)
	if words.is_empty():
		return "?"
	return words[0].to_upper().left(8)


func _make_section_title(text: String) -> Label:
	var label := _make_text(10, HUD_MUTED)
	label.text = text
	return label


func _make_bar(size_value: Vector2, color: Color, radius: int) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = size_value
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.04, 0.06, 0.09, 0.82)
	background.set_corner_radius_all(radius)
	background.content_margin_top = 0.0
	background.content_margin_bottom = 0.0
	background.content_margin_left = 0.0
	background.content_margin_right = 0.0

	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(radius)
	fill.content_margin_top = 0.0
	fill.content_margin_bottom = 0.0
	fill.content_margin_left = 0.0
	fill.content_margin_right = 0.0

	bar.add_theme_stylebox_override("background", background)
	bar.add_theme_stylebox_override("fill", fill)
	return bar


func _make_slot_label(slot_size: Vector2) -> Label:
	var label := _make_text(12, HUD_TEXT)
	label.custom_minimum_size = slot_size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.add_theme_constant_override("outline_size", 2)
	label.add_theme_stylebox_override("normal", empty_slot_style)
	return label


func _on_health_changed(current: float, maximum: float) -> void:
	health_bar.max_value = maximum
	health_bar.value = current
	health_label.text = "HP  %d / %d" % [int(current), int(maximum)]


func _on_xp_changed(current: int, required: int, level: int) -> void:
	xp_bar.max_value = required
	xp_bar.value = current
	xp_label.text = "LVL %d   ·   XP %d / %d" % [level, current, required]


func _refresh_inventory() -> void:
	_refresh_weapon_slots()
	for i: int in range(item_labels.size()):
		var label: Label = item_labels[i]
		if i < inventory.items.size():
			var item: ItemInstance = inventory.items[i]
			label.text = "%s\nLv.%d" % [_short_slot_name(item.data.display_name), item.level]
			_set_slot_appearance(label, item_slot_style, HUD_TEXT)
		else:
			label.text = "—"
			_set_slot_appearance(label, empty_slot_style, HUD_MUTED)
	if overview.visible:
		_refresh_overview()


func _refresh_weapon_slots() -> void:
	for i: int in range(weapon_labels.size()):
		var label: Label = weapon_labels[i]
		if i < inventory.weapons.size():
			var weapon: WeaponInstance = inventory.weapons[i]
			var cooldown_text: String = "%.1fs" % weapon.cooldown_remaining if weapon.cooldown_remaining > 0.05 else "RDY"
			var next_text: String = "%s\nL%d  %s" % [
				_short_slot_name(weapon.data.display_name),
				weapon.level,
				cooldown_text,
			]
			if label.text != next_text:
				label.text = next_text
			_set_slot_appearance(label, ultra_slot_style if weapon.data.is_ultra else weapon_slot_style, HUD_GOLD if weapon.data.is_ultra else HUD_TEXT)
		else:
			label.text = "—"
			_set_slot_appearance(label, empty_slot_style, HUD_MUTED)


func _on_stats_changed(_stat_id: StringName, _value: float) -> void:
	if overview.visible:
		_refresh_overview()


func _on_run_time_changed(elapsed_time: float) -> void:
	var seconds: int = floori(elapsed_time)
	run_time_label.text = "%02d:%02d" % [floori(elapsed_time / 60.0), seconds % 60]


func _on_gold_changed(amount: int) -> void:
	gold_label.text = "GOLD  %d" % amount


func _on_consumable_slots_changed(slots: Array[ConsumableData]) -> void:
	for index: int in range(consumable_labels.size()):
		var data: ConsumableData = slots[index] if index < slots.size() else null
		var label: Label = consumable_labels[index]
		if data != null:
			label.text = "%d\n%s" % [index + 1, _short_slot_name(data.display_name)]
			_set_slot_appearance(label, consumable_slot_style, HUD_GOLD)
		else:
			label.text = "%d\n—" % (index + 1)
			_set_slot_appearance(label, empty_slot_style, HUD_MUTED)
	if overview.visible:
		_refresh_overview()


func _on_consumable_effects_changed(effects: Array[Dictionary], second_chance_ready: bool) -> void:
	var lines := PackedStringArray()
	for effect: Dictionary in effects:
		lines.append("%s  %.1fs" % [effect["name"], float(effect["remaining"])])
	if second_chance_ready:
		lines.append("SECOND CHANCE READY")
	active_effects_label.text = "\n".join(lines)
	active_effects_label.visible = not lines.is_empty()


func _refresh_run_stats() -> void:
	run_stats_label.text = "KILLS %d  ·  BOSSES %d\nFUSIONS %d  ·  DIFF %d\nENEMIES %d" % [
		game_manager.enemies_killed,
		game_manager.bosses_killed,
		game_manager.fusions_completed,
		game_manager.difficulty_level,
		get_tree().get_nodes_in_group("enemies").size(),
	]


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
	boss_frame.show()


func _on_boss_encounter_ended(boss: Node) -> void:
	if boss != active_boss:
		return
	active_boss = null
	boss_frame.hide()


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
		lines.append("  %s%s Lv.%d  |  %.1f dmg  |  %.2fs  |  %.1fm" % [
			"[ULTRA] " if weapon.data.is_ultra else "",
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
		var hint: String = inventory.get_item_fusion_hint(item.data.id)
		if not hint.is_empty():
			for hint_line: String in hint.split("\n"):
				lines.append("    %s" % hint_line)
	lines.append("")
	lines.append("Consumables")
	for index: int in range(consumables.slots.size()):
		var data: ConsumableData = consumables.slots[index]
		lines.append("  [%d] %s" % [index + 1, data.display_name if data != null else "EMPTY"])
	lines.append("")
	lines.append("Fusion Recipes")
	for recipe: FusionRecipe in BuildInventory.FUSION_RECIPES:
		if not inventory.is_fusion_compatible(recipe):
			continue
		var marker: String = "READY" if inventory.can_fuse(recipe.id) else ("FUSED" if inventory.completed_fusions.has(recipe.id) else "")
		lines.append("  %s%s -> %s  %s" % ["[AVAILABLE] " if marker == "READY" else "", inventory.get_fusion_progress(recipe), recipe.display_name, marker])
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
	lines.append("  Health regeneration %.2f HP/s" % stats.get_value(PlayerStats.HEALTH_REGENERATION))
	overview_text.text = "\n".join(lines)


func _on_weapon_fused(weapon_id: StringName) -> void:
	var definition: WeaponData = inventory.get_weapon_definition(weapon_id)
	fusion_banner.text = "WEAPON EVOLUTION\n%s" % [definition.display_name if definition != null else String(weapon_id).capitalize()]
	fusion_banner.modulate = Color(1.0, 1.0, 1.0, 0.0)
	fusion_banner.scale = Vector2(0.7, 0.7)
	fusion_banner.show()
	var tween := fusion_banner.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(fusion_banner, "modulate", Color.WHITE, 0.25)
	tween.parallel().tween_property(fusion_banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK)
	tween.tween_interval(1.0)
	tween.tween_property(fusion_banner, "modulate:a", 0.0, 0.45)
	tween.tween_callback(fusion_banner.hide)
