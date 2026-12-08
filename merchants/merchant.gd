class_name Merchant
extends StaticBody3D

@export var interaction_range: float = 3.0
@export var base_reroll_cost: int = 25

var merchant_id: StringName
var stock_table: LootTable
var stock_seed: int
var target: CharacterBody3D
var offers: Array[Dictionary] = []
var purchased: Array[bool] = []
var reroll_count: int = 0
var rng := RandomNumberGenerator.new()

@onready var prompt: Label3D = $Prompt


func configure(id: StringName, table: LootTable, seed_value: int, player: CharacterBody3D) -> void:
	merchant_id = id
	stock_table = table
	stock_seed = seed_value
	target = player


func _ready() -> void:
	add_to_group("merchants")
	rng.seed = stock_seed
	if not is_instance_valid(target):
		target = get_tree().current_scene.get_node_or_null("Entities/Player") as CharacterBody3D
	_generate_stock()
	prompt.hide()


func _process(_delta: float) -> void:
	prompt.visible = is_instance_valid(target) and global_position.distance_to(target.global_position) <= interaction_range


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or not is_instance_valid(target):
		return
	if global_position.distance_to(target.global_position) > interaction_range:
		return
	var manager := get_tree().current_scene.get_node_or_null("Systems/GameManager") as GameManager
	if manager == null or manager.current_state != GameManager.GameState.PLAYING or not manager.run_active:
		return
	EventBus.merchant_open_requested.emit(self)
	get_viewport().set_input_as_handled()


func get_reroll_cost() -> int:
	return base_reroll_cost * (reroll_count + 1)


func is_offer_available(index: int) -> bool:
	return index >= 0 and index < offers.size() and not purchased[index] and stock_table != null and stock_table.is_reward_valid(offers[index], target)


func offer_requires_replacement(index: int) -> bool:
	if not is_offer_available(index) or int(offers[index].get("kind", -1)) != LootTable.RewardKind.CONSUMABLE:
		return false
	var controller := target.get_node_or_null("ConsumableController") as ConsumableController
	var definition: ConsumableData = controller.get_definition(offers[index].get("id", &"")) if controller != null else null
	return controller != null and controller.requires_replacement(definition)


func purchase(index: int, replacement_slot: int = -1) -> bool:
	if not is_offer_available(index):
		return false
	if offer_requires_replacement(index) and replacement_slot < 0:
		return false
	var manager := get_tree().current_scene.get_node_or_null("Systems/GameManager") as GameManager
	var price: int = int(offers[index].get("price", 0))
	if manager == null or not manager.can_afford(price):
		return false
	if not stock_table.apply_reward(offers[index], target, manager, replacement_slot):
		return false
	if not manager.spend_gold(price):
		push_error("Atomic merchant purchase invariant failed")
		return false
	purchased[index] = true
	return true


func reroll() -> bool:
	var manager := get_tree().current_scene.get_node_or_null("Systems/GameManager") as GameManager
	var cost: int = get_reroll_cost()
	if manager == null or not manager.can_afford(cost) or not manager.spend_gold(cost):
		return false
	reroll_count += 1
	_generate_stock()
	return true


func _generate_stock() -> void:
	offers = stock_table.roll_rewards(target, rng, 5) if stock_table != null else []
	purchased.clear()
	for index: int in range(offers.size()):
		var offer: Dictionary = offers[index]
		offer["price"] = _calculate_price(offer)
		offers[index] = offer
		purchased.append(false)


func _calculate_price(offer: Dictionary) -> int:
	var rarity: int = int(offer.get("rarity", LootTable.Rarity.COMMON))
	var multiplier: float = [1.0, 1.35, 1.8, 2.5, 4.0][clampi(rarity, 0, 4)]
	var base: float = float(offer.get("base_price", 20))
	if int(offer.get("kind", -1)) == LootTable.RewardKind.CONSUMABLE:
		var controller := target.get_node_or_null("ConsumableController") as ConsumableController
		var definition: ConsumableData = controller.get_definition(offer.get("id", &"")) if controller != null else null
		if definition != null:
			base = definition.base_price
	elif int(offer.get("kind", -1)) == LootTable.RewardKind.FUSION:
		base = maxf(base, 180.0)
	elif int(offer.get("kind", -1)) == LootTable.RewardKind.HEAL:
		base += float(offer.get("amount", 0)) * 0.6
	elif int(offer.get("kind", -1)) == LootTable.RewardKind.WEAPON_UPGRADE:
		var weapon_inventory := target.get_node_or_null("BuildInventory") as BuildInventory
		var weapon: WeaponInstance = weapon_inventory.get_weapon(offer.get("id", &"")) if weapon_inventory != null else null
		if weapon != null:
			base *= 1.0 + weapon.level * 0.25
	elif int(offer.get("kind", -1)) == LootTable.RewardKind.ITEM_UPGRADE:
		var item_inventory := target.get_node_or_null("BuildInventory") as BuildInventory
		var item: ItemInstance = item_inventory.get_item(offer.get("id", &"")) if item_inventory != null else null
		if item != null:
			base *= 1.0 + item.level * 0.25
	return maxi(roundi(base * multiplier), 1)
