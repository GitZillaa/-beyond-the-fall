extends CanvasLayer

@onready var inventory: BuildInventory = $"../Entities/Player/BuildInventory"
@onready var game_manager: GameManager = $"../Systems/GameManager"

var overlay: Control
var title_label: Label
var options_container: VBoxContainer
var pending_levels: Array[int] = []
var active_level: int = -1

const GENERAL_UPGRADES: Dictionary = {
	&"damage": "OVERCHARGE\n+20% global weapon damage",
	&"speed": "VELOCITY\n+10% movement speed",
	&"health": "VITALITY\n+25 maximum health",
	&"attack_speed": "RAPID FIRE\n+15% attack speed",
	&"range": "EXTENDED REACH\n+15% attack range",
	&"critical": "PRECISION\n+5% critical chance",
	&"xp_gain": "INSIGHT\n+10% XP gained",
}


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	create_interface()
	EventBus.player_level_up.connect(_on_level_up)
	EventBus.run_ended.connect(_on_run_ended)
	print("[UpgradeMenu] Initialized")


func create_interface() -> void:
	overlay = Control.new()
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color(0.02, 0.03, 0.05, 0.88)
	overlay.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 20)
	center.add_child(layout)
	title_label = Label.new()
	title_label.text = "LEVEL UP!"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 42)
	title_label.add_theme_color_override("font_color", Color("#FFD43B"))
	layout.add_child(title_label)
	var subtitle := Label.new()
	subtitle.text = "Choose your upgrade"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(subtitle)
	options_container = VBoxContainer.new()
	options_container.add_theme_constant_override("separation", 12)
	layout.add_child(options_container)
	overlay.hide()


func _on_level_up(new_level: int) -> void:
	if not game_manager.run_active:
		return
	pending_levels.append(new_level)
	if overlay.visible:
		return
	EventBus.upgrade_selection_started.emit()
	overlay.show()
	show_next_upgrade()


func show_next_upgrade() -> void:
	for child: Node in options_container.get_children():
		options_container.remove_child(child)
		child.queue_free()
	if active_level < 0:
		if pending_levels.is_empty():
			_finish_selection()
			return
		active_level = pending_levels.pop_front()
	title_label.text = "LEVEL %d!" % active_level
	var candidates: Array[Dictionary] = _build_candidates()
	candidates.shuffle()
	for i: int in range(mini(3, candidates.size())):
		var candidate: Dictionary = candidates[i]
		var button := Button.new()
		button.text = String(candidate["label"])
		button.custom_minimum_size = Vector2(460, 85)
		button.add_theme_font_size_override("font_size", 20)
		button.pressed.connect(_choose_upgrade.bind(candidate))
		options_container.add_child(button)


func _build_candidates() -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	if inventory.has_free_weapon_slot():
		for definition: WeaponData in BuildInventory.WEAPON_DEFINITIONS:
			if inventory.get_weapon(definition.id) == null:
				candidates.append({
					"key": "new_weapon:%s" % definition.id,
					"kind": &"new_weapon",
					"id": definition.id,
					"label": "NEW WEAPON: %s\n%s" % [definition.display_name, definition.description],
				})
	for weapon: WeaponInstance in inventory.weapons:
		if weapon.can_level_up():
			candidates.append({
				"key": "weapon_level:%s" % weapon.data.id,
				"kind": &"weapon_level",
				"id": weapon.data.id,
				"label": "UPGRADE %s\nLevel %d -> %d" % [weapon.data.display_name, weapon.level, weapon.level + 1],
			})
	if inventory.has_free_item_slot():
		for definition: ItemData in BuildInventory.ITEM_DEFINITIONS:
			if inventory.get_item(definition.id) == null:
				candidates.append({
					"key": "new_item:%s" % definition.id,
					"kind": &"new_item",
					"id": definition.id,
					"label": "NEW ITEM: %s\n%s" % [definition.display_name, definition.description],
				})
	for item: ItemInstance in inventory.items:
		if item.can_level_up():
			candidates.append({
				"key": "item_level:%s" % item.data.id,
				"kind": &"item_level",
				"id": item.data.id,
				"label": "UPGRADE %s\nLevel %d -> %d" % [item.data.display_name, item.level, item.level + 1],
			})
	for id: StringName in GENERAL_UPGRADES:
		candidates.append({
			"key": "general:%s" % id,
			"kind": &"general",
			"id": id,
			"label": GENERAL_UPGRADES[id],
		})
	return candidates


func _choose_upgrade(candidate: Dictionary) -> void:
	var kind: StringName = candidate["kind"]
	var id: StringName = candidate["id"]
	var applied: bool = false
	match kind:
		&"new_weapon": applied = inventory.add_weapon(id)
		&"weapon_level": applied = inventory.upgrade_weapon(id)
		&"new_item": applied = inventory.add_or_upgrade_item(id)
		&"item_level": applied = inventory.upgrade_item(id)
		&"general": applied = inventory.apply_general_upgrade(id)
	if not applied:
		push_warning("Upgrade could not be applied: %s" % candidate.get("key", "unknown"))
		show_next_upgrade()
		return
	print("[Upgrade] Selected: ", candidate["key"])
	active_level = -1
	if not pending_levels.is_empty():
		show_next_upgrade()
		return
	_finish_selection()


func _finish_selection() -> void:
	active_level = -1
	overlay.hide()
	EventBus.upgrade_selection_finished.emit()


func _on_run_ended(_reason: String) -> void:
	pending_levels.clear()
	active_level = -1
	overlay.hide()
