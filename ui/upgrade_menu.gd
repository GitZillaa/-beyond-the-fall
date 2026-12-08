extends CanvasLayer

@onready var inventory: BuildInventory = $"../Entities/Player/BuildInventory"
@onready var game_manager: GameManager = $"../Systems/GameManager"

var overlay: Control
var title_label: Label
var options_container: VBoxContainer
var pending_levels: Array[int] = []
var active_level: int = -1
var loot_source: Node
var loot_options: Array[Dictionary] = []

const GENERAL_UPGRADES: Dictionary = {
	&"damage": "OVERCHARGE\n+20% global weapon damage",
	&"speed": "VELOCITY\n+10% movement speed",
	&"health": "VITALITY\n+25 maximum health",
	&"attack_speed": "RAPID FIRE\n+15% attack speed",
	&"range": "EXTENDED REACH\n+15% attack range",
	&"critical": "PRECISION\n+5% critical chance",
	&"xp_gain": "INSIGHT\n+10% XP gained",
	&"regeneration": "RENEWAL\n+10% health regeneration",
}


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	create_interface()
	EventBus.player_level_up.connect(_on_level_up)
	EventBus.run_ended.connect(_on_run_ended)
	EventBus.loot_selection_requested.connect(_on_loot_selection_requested)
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


func _on_loot_selection_requested(source: Node, rewards: Array[Dictionary]) -> void:
	if not game_manager.run_active or overlay.visible or not is_instance_valid(source):
		return
	loot_source = source
	loot_options.assign(rewards)
	EventBus.upgrade_selection_started.emit()
	overlay.show()
	_render_loot_options()


func _render_loot_options() -> void:
	title_label.text = "TREASURE FOUND"
	for child: Node in options_container.get_children():
		options_container.remove_child(child)
		child.queue_free()
	var table: LootTable = loot_source.get("loot_table") as LootTable if is_instance_valid(loot_source) else null
	for reward: Dictionary in loot_options:
		var button := Button.new()
		button.text = table.get_reward_label(reward, inventory.get_parent() as CharacterBody3D) if table != null else "Reward"
		button.custom_minimum_size = Vector2(460, 85)
		button.add_theme_font_size_override("font_size", 20)
		button.add_theme_color_override("font_color", LootTable.rarity_color(int(reward.get("rarity", 0))))
		button.pressed.connect(_choose_loot.bind(reward))
		options_container.add_child(button)


func _choose_loot(reward: Dictionary) -> void:
	var controller := inventory.get_parent().get_node_or_null("ConsumableController") as ConsumableController
	if int(reward.get("kind", -1)) == LootTable.RewardKind.CONSUMABLE and controller != null:
		var definition: ConsumableData = controller.get_definition(reward.get("id", &""))
		if controller.requires_replacement(definition):
			_show_consumable_replacement(reward, definition)
			return
	if int(reward.get("kind", -1)) == LootTable.RewardKind.NEW_WEAPON and not inventory.has_free_weapon_slot():
		var weapon_definition: WeaponData = inventory.get_weapon_definition(reward.get("id", &""))
		_show_loot_weapon_replacement(reward, weapon_definition)
		return
	_complete_loot_choice(reward, -1)


func _show_consumable_replacement(reward: Dictionary, definition: ConsumableData) -> void:
	title_label.text = "REPLACE CONSUMABLE?"
	for child: Node in options_container.get_children():
		options_container.remove_child(child)
		child.queue_free()
	var controller := inventory.get_parent().get_node_or_null("ConsumableController") as ConsumableController
	for index: int in range(ConsumableController.SLOT_COUNT):
		var confirm := Button.new()
		confirm.text = "REPLACE SLOT %d: %s WITH %s" % [index + 1, controller.slots[index].display_name, definition.display_name]
		confirm.custom_minimum_size = Vector2(460, 62)
		confirm.pressed.connect(_complete_loot_choice.bind(reward, index))
		options_container.add_child(confirm)
	var cancel := Button.new()
	cancel.text = "KEEP CURRENT CONSUMABLES"
	cancel.custom_minimum_size = Vector2(460, 60)
	cancel.pressed.connect(_render_loot_options)
	options_container.add_child(cancel)


func _show_loot_weapon_replacement(reward: Dictionary, definition: WeaponData) -> void:
	title_label.text = "REPLACE WEAPON?"
	_clear_options()
	for index: int in range(inventory.weapons.size()):
		var current: WeaponInstance = inventory.weapons[index]
		var confirm := Button.new()
		confirm.text = "REPLACE SLOT %d: %s%s WITH %s" % [index + 1, "[ULTRA] " if current.data.is_ultra else "", current.data.display_name, definition.display_name]
		confirm.custom_minimum_size = Vector2(460, 62)
		confirm.pressed.connect(_complete_loot_choice.bind(reward, index))
		options_container.add_child(confirm)
	var cancel := Button.new()
	cancel.text = "CANCEL - KEEP CURRENT WEAPONS"
	cancel.custom_minimum_size = Vector2(460, 60)
	cancel.pressed.connect(_render_loot_options)
	options_container.add_child(cancel)

func _complete_loot_choice(reward: Dictionary, replacement_slot: int) -> void:
	if not is_instance_valid(loot_source) or not bool(loot_source.call("claim_reward", reward, replacement_slot)):
		push_warning("Chest reward could not be applied")
		return
	loot_source = null
	loot_options.clear()
	if not pending_levels.is_empty():
		active_level = -1
		show_next_upgrade()
		return
	_finish_selection()


func _build_candidates() -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	for definition: WeaponData in BuildInventory.WEAPON_DEFINITIONS:
		if inventory.get_weapon(definition.id) == null and inventory.is_weapon_compatible(definition.id):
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
				var fusion_hint: String = inventory.get_item_fusion_hint(definition.id, 1)
				candidates.append({
					"key": "new_item:%s" % definition.id,
					"kind": &"new_item",
					"id": definition.id,
					"label": "NEW ITEM: %s\n%s%s" % [definition.display_name, definition.description, "\n" + fusion_hint if not fusion_hint.is_empty() else ""],
				})
	for item: ItemInstance in inventory.items:
		if item.can_level_up():
			var fusion_hint: String = inventory.get_item_fusion_hint(item.data.id, item.level + 1)
			candidates.append({
				"key": "item_level:%s" % item.data.id,
				"kind": &"item_level",
				"id": item.data.id,
				"label": "UPGRADE %s\nLevel %d -> %d%s" % [item.data.display_name, item.level, item.level + 1, "\n" + fusion_hint if not fusion_hint.is_empty() else ""],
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
	if kind == &"new_weapon" and not inventory.has_free_weapon_slot():
		_show_upgrade_weapon_replacement(candidate)
		return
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


func _show_upgrade_weapon_replacement(candidate: Dictionary) -> void:
	title_label.text = "CHOOSE WEAPON TO REPLACE"
	_clear_options()
	var definition: WeaponData = inventory.get_weapon_definition(candidate["id"])
	for index: int in range(inventory.weapons.size()):
		var current: WeaponInstance = inventory.weapons[index]
		var confirm := Button.new()
		confirm.text = "REPLACE SLOT %d: %s%s WITH %s" % [index + 1, "[ULTRA] " if current.data.is_ultra else "", current.data.display_name, definition.display_name]
		confirm.custom_minimum_size = Vector2(460, 62)
		confirm.pressed.connect(_complete_upgrade_weapon_replacement.bind(candidate, index))
		options_container.add_child(confirm)
	var cancel := Button.new()
	cancel.text = "CANCEL"
	cancel.custom_minimum_size = Vector2(460, 60)
	cancel.pressed.connect(show_next_upgrade)
	options_container.add_child(cancel)


func _complete_upgrade_weapon_replacement(candidate: Dictionary, slot: int) -> void:
	if not inventory.replace_weapon(slot, candidate["id"]):
		push_warning("Weapon replacement failed")
		show_next_upgrade()
		return
	active_level = -1
	if not pending_levels.is_empty():
		show_next_upgrade()
		return
	_finish_selection()


func _clear_options() -> void:
	for child: Node in options_container.get_children():
		options_container.remove_child(child)
		child.queue_free()


func _finish_selection() -> void:
	active_level = -1
	loot_source = null
	loot_options.clear()
	overlay.hide()
	EventBus.upgrade_selection_finished.emit()


func _on_run_ended(_reason: String) -> void:
	pending_levels.clear()
	active_level = -1
	loot_source = null
	loot_options.clear()
	overlay.hide()
