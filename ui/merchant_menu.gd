extends CanvasLayer

var overlay: Control
var title_label: Label
var gold_label: Label
var offers_container: VBoxContainer
var reroll_button: Button
var active_merchant: Merchant

@onready var game_manager: GameManager = $"../Systems/GameManager"


func _ready() -> void:
	layer = 11
	process_mode = Node.PROCESS_MODE_ALWAYS
	_create_interface()
	EventBus.merchant_open_requested.connect(_on_merchant_open_requested)
	EventBus.gold_changed.connect(_on_gold_changed)
	EventBus.run_ended.connect(_on_run_ended)


func _create_interface() -> void:
	overlay = Control.new()
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color(0.02, 0.04, 0.05, 0.92)
	overlay.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	center.add_child(layout)
	title_label = Label.new()
	title_label.text = "FRACTURED MERCHANT"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 34)
	title_label.add_theme_color_override("font_color", Color("#4DE1C1"))
	layout.add_child(title_label)
	gold_label = Label.new()
	gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gold_label.add_theme_color_override("font_color", Color("#FFD166"))
	layout.add_child(gold_label)
	offers_container = VBoxContainer.new()
	offers_container.add_theme_constant_override("separation", 7)
	layout.add_child(offers_container)
	reroll_button = Button.new()
	reroll_button.custom_minimum_size = Vector2(560, 48)
	reroll_button.pressed.connect(_on_reroll_pressed)
	layout.add_child(reroll_button)
	var close := Button.new()
	close.text = "LEAVE"
	close.custom_minimum_size = Vector2(560, 45)
	close.pressed.connect(_close_menu)
	layout.add_child(close)
	overlay.hide()


func _on_merchant_open_requested(merchant: Node) -> void:
	if overlay.visible or game_manager.current_state != GameManager.GameState.PLAYING:
		return
	active_merchant = merchant as Merchant
	if active_merchant == null:
		return
	active_merchant.set_menu_open(true)
	EventBus.upgrade_selection_started.emit()
	overlay.show()
	_refresh_offers()


func _refresh_offers() -> void:
	for child: Node in offers_container.get_children():
		offers_container.remove_child(child)
		child.queue_free()
	if not is_instance_valid(active_merchant):
		_close_menu()
		return
	gold_label.text = "GOLD: %d" % game_manager.gold
	for index: int in range(active_merchant.offers.size()):
		var offer: Dictionary = active_merchant.offers[index]
		var button := Button.new()
		var sold: bool = active_merchant.purchased[index]
		button.text = "%s\n%d GOLD%s" % [active_merchant.stock_table.get_reward_label(offer, active_merchant.target), int(offer["price"]), "  -  SOLD" if sold else ""]
		button.custom_minimum_size = Vector2(560, 66)
		button.add_theme_color_override("font_color", LootTable.rarity_color(int(offer.get("rarity", 0))))
		button.disabled = sold or not active_merchant.is_offer_available(index) or not game_manager.can_afford(int(offer["price"]))
		button.pressed.connect(_on_offer_pressed.bind(index))
		offers_container.add_child(button)
	reroll_button.text = "REROLL STOCK - %d GOLD" % active_merchant.get_reroll_cost()
	reroll_button.disabled = not game_manager.can_afford(active_merchant.get_reroll_cost())


func _on_offer_pressed(index: int) -> void:
	if active_merchant.offer_requires_replacement(index):
		_show_replacement_confirmation(index)
		return
	_purchase(index, -1)


func _show_replacement_confirmation(index: int) -> void:
	for child: Node in offers_container.get_children():
		offers_container.remove_child(child)
		child.queue_free()
	var kind: int = int(active_merchant.offers[index].get("kind", -1))
	if kind == LootTable.RewardKind.NEW_WEAPON:
		_show_weapon_replacement(index)
		return
	var controller := active_merchant.target.get_node_or_null("ConsumableController") as ConsumableController
	var definition: ConsumableData = controller.get_definition(active_merchant.offers[index].get("id", &""))
	for slot_index: int in range(ConsumableController.SLOT_COUNT):
		var confirm := Button.new()
		confirm.text = "REPLACE SLOT %d: %s WITH %s" % [slot_index + 1, controller.slots[slot_index].display_name, definition.display_name]
		confirm.custom_minimum_size = Vector2(560, 62)
		confirm.pressed.connect(_purchase.bind(index, slot_index))
		offers_container.add_child(confirm)
	var cancel := Button.new()
	cancel.text = "KEEP CURRENT CONSUMABLE"
	cancel.custom_minimum_size = Vector2(560, 55)
	cancel.pressed.connect(_refresh_offers)
	offers_container.add_child(cancel)


func _show_weapon_replacement(offer_index: int) -> void:
	var inventory := active_merchant.target.get_node_or_null("BuildInventory") as BuildInventory
	var definition: WeaponData = inventory.get_weapon_definition(active_merchant.offers[offer_index].get("id", &""))
	for slot_index: int in range(inventory.weapons.size()):
		var current: WeaponInstance = inventory.weapons[slot_index]
		var confirm := Button.new()
		confirm.text = "REPLACE SLOT %d: %s%s WITH %s" % [slot_index + 1, "[ULTRA] " if current.data.is_ultra else "", current.data.display_name, definition.display_name]
		confirm.custom_minimum_size = Vector2(560, 62)
		confirm.pressed.connect(_purchase.bind(offer_index, slot_index))
		offers_container.add_child(confirm)
	var cancel := Button.new()
	cancel.text = "CANCEL - KEEP CURRENT WEAPONS"
	cancel.custom_minimum_size = Vector2(560, 55)
	cancel.pressed.connect(_refresh_offers)
	offers_container.add_child(cancel)


func _purchase(index: int, replacement_slot: int) -> void:
	if not is_instance_valid(active_merchant) or not active_merchant.purchase(index, replacement_slot):
		push_warning("Merchant purchase rejected without charging gold")
	_refresh_offers()


func _on_reroll_pressed() -> void:
	if is_instance_valid(active_merchant) and not active_merchant.reroll():
		push_warning("Merchant reroll rejected")
	_refresh_offers()


func _on_gold_changed(_amount: int) -> void:
	if overlay.visible:
		_refresh_offers()


func _close_menu() -> void:
	if not overlay.visible:
		return
	overlay.hide()
	if is_instance_valid(active_merchant):
		active_merchant.set_menu_open(false)
	active_merchant = null
	EventBus.upgrade_selection_finished.emit()


func _on_run_ended(_reason: String) -> void:
	overlay.hide()
	if is_instance_valid(active_merchant):
		active_merchant.set_menu_open(false)
	active_merchant = null
