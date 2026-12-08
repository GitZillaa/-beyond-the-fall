class_name LootTable
extends Resource

enum Rarity { COMMON, UNCOMMON, RARE, EPIC, LEGENDARY }
enum RewardKind { GOLD, HEAL, XP, NEW_WEAPON, WEAPON_UPGRADE, PASSIVE_ITEM, ITEM_UPGRADE, CONSUMABLE, FUSION }

@export var id: StringName
@export var entries: Array[Dictionary] = []


func roll_rewards(player: CharacterBody3D, rng: RandomNumberGenerator, count: int = 3) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	for entry: Dictionary in entries:
		if _is_valid(entry, player):
			candidates.append(entry)
	_append_character_weapon_candidates(candidates, player)
	_append_new_item_and_fusion_candidates(candidates, player)
	var result: Array[Dictionary] = []
	while not candidates.is_empty() and result.size() < count:
		var selected: Dictionary = _weighted_pick(candidates, rng)
		result.append(_make_roll(selected, rng))
		candidates.erase(selected)
	if result.size() < count:
		var reusable: Array[Dictionary] = []
		for entry: Dictionary in entries:
			if int(entry.get("kind", -1)) in [RewardKind.GOLD, RewardKind.XP] and _is_valid(entry, player):
				reusable.append(entry)
		while not reusable.is_empty() and result.size() < count:
			result.append(_make_roll(_weighted_pick(reusable, rng), rng))
	return result


func _append_character_weapon_candidates(candidates: Array[Dictionary], player: CharacterBody3D) -> void:
	var inventory := player.get_node_or_null("BuildInventory") as BuildInventory
	if inventory == null:
		return
	for definition: WeaponData in BuildInventory.WEAPON_DEFINITIONS:
		var shared_addition: bool = definition.id in [&"death_spinner", &"duck_destroy", &"ricochet"]
		if not shared_addition and (definition.allowed_character_ids.is_empty() or not definition.is_available_to(inventory.active_character_id)):
			continue
		var kind: int = RewardKind.NEW_WEAPON if inventory.get_weapon(definition.id) == null else RewardKind.WEAPON_UPGRADE
		var duplicate: bool = false
		for entry: Dictionary in candidates:
			if entry.get("id", &"") == definition.id and int(entry.get("kind", -1)) == kind:
				duplicate = true
				break
		if duplicate:
			continue
		var generated := {"id": definition.id, "kind": kind, "rarity": Rarity.RARE if definition.rarity == &"rare" else Rarity.UNCOMMON, "weight": 7.0, "base_price": 48 if kind == RewardKind.NEW_WEAPON else 38}
		if _is_valid(generated, player):
			candidates.append(generated)


func _append_new_item_and_fusion_candidates(candidates: Array[Dictionary], player: CharacterBody3D) -> void:
	var inventory := player.get_node_or_null("BuildInventory") as BuildInventory
	if inventory == null: return
	for item_id: StringName in [&"sticky_clay", &"wind_feather", &"ancient_grimoire", &"soul_crystal"]:
		var kind: int = RewardKind.PASSIVE_ITEM if inventory.get_item(item_id) == null else RewardKind.ITEM_UPGRADE
		var entry := {"id": item_id, "kind": kind, "rarity": Rarity.RARE, "weight": 6.0, "base_price": 58 if kind == RewardKind.PASSIVE_ITEM else 48}
		if _is_valid(entry, player): candidates.append(entry)
	for recipe: FusionRecipe in BuildInventory.FUSION_RECIPES:
		var entry := {"id": recipe.id, "kind": RewardKind.FUSION, "rarity": Rarity.LEGENDARY, "weight": 5.0, "base_price": 180}
		if _is_valid(entry, player): candidates.append(entry)


func apply_reward(reward: Dictionary, player: CharacterBody3D, game_manager: GameManager, replacement_slot: int = -1) -> bool:
	var kind: int = int(reward.get("kind", -1))
	var reward_id: StringName = reward.get("id", &"")
	var amount: int = int(reward.get("amount", 0))
	var inventory := player.get_node_or_null("BuildInventory") as BuildInventory
	match kind:
		RewardKind.GOLD:
			game_manager.add_gold(amount)
			return true
		RewardKind.HEAL:
			var health := player.get_node_or_null("HealthComponent") as HealthComponent
			if health == null or health.is_dead or health.current_health >= health.max_health:
				return false
			health.heal(amount)
			return true
		RewardKind.XP:
			var xp := player.get_node_or_null("XPComponent") as XPComponent
			if xp == null:
				return false
			xp.add_xp(amount)
			return true
		RewardKind.NEW_WEAPON:
			return inventory != null and inventory.receive_weapon(reward_id, replacement_slot)
		RewardKind.WEAPON_UPGRADE:
			return inventory != null and inventory.upgrade_weapon(reward_id)
		RewardKind.PASSIVE_ITEM:
			return inventory != null and inventory.add_or_upgrade_item(reward_id)
		RewardKind.ITEM_UPGRADE:
			return inventory != null and inventory.upgrade_item(reward_id)
		RewardKind.CONSUMABLE:
			var controller := player.get_node_or_null("ConsumableController") as ConsumableController
			var definition: ConsumableData = controller.get_definition(reward_id) if controller != null else null
			return controller != null and controller.equip_consumable(definition, replacement_slot)
		RewardKind.FUSION:
			return inventory != null and inventory.fuse_weapon(reward_id)
	return false


func get_reward_label(reward: Dictionary, player: CharacterBody3D = null) -> String:
	var rarity: int = int(reward.get("rarity", Rarity.COMMON))
	var prefix: String = rarity_name(rarity).to_upper()
	var amount: int = int(reward.get("amount", 0))
	var reward_id: StringName = reward.get("id", &"")
	match int(reward.get("kind", -1)):
		RewardKind.GOLD: return "%s\n%d GOLD" % [prefix, amount]
		RewardKind.HEAL: return "%s\nRESTORE %d HEALTH" % [prefix, amount]
		RewardKind.XP: return "%s\n%d XP" % [prefix, amount]
		RewardKind.NEW_WEAPON: return "%s\nNEW WEAPON: %s" % [prefix, _display_id(reward_id)]
		RewardKind.WEAPON_UPGRADE: return "%s\nUPGRADE WEAPON: %s" % [prefix, _display_id(reward_id)]
		RewardKind.PASSIVE_ITEM, RewardKind.ITEM_UPGRADE:
			var hint: String = ""
			if player != null:
				var inventory := player.get_node_or_null("BuildInventory") as BuildInventory
				if inventory != null:
					var equipped: ItemInstance = inventory.get_item(reward_id)
					hint = inventory.get_item_fusion_hint(reward_id, equipped.level + 1 if equipped != null else 1)
			return "%s\n%s ITEM: %s%s" % [prefix, "UPGRADE" if int(reward.get("kind", -1)) == RewardKind.ITEM_UPGRADE else "NEW", _display_id(reward_id), "\n" + hint if not hint.is_empty() else ""]
		RewardKind.CONSUMABLE: return "%s\nCONSUMABLE: %s" % [prefix, _display_id(reward_id)]
		RewardKind.FUSION: return "%s\nULTRA FUSION: %s" % [prefix, _display_id(reward_id)]
	return "UNKNOWN REWARD"


func _is_valid(entry: Dictionary, player: CharacterBody3D) -> bool:
	var kind: int = int(entry.get("kind", -1))
	var reward_id: StringName = entry.get("id", &"")
	var inventory := player.get_node_or_null("BuildInventory") as BuildInventory
	match kind:
		RewardKind.GOLD, RewardKind.XP:
			return true
		RewardKind.HEAL:
			var health := player.get_node_or_null("HealthComponent") as HealthComponent
			return health != null and not health.is_dead and health.current_health < health.max_health
		RewardKind.NEW_WEAPON:
			return inventory != null and inventory.get_weapon(reward_id) == null and inventory.is_weapon_compatible(reward_id)
		RewardKind.WEAPON_UPGRADE:
			var weapon: WeaponInstance = inventory.get_weapon(reward_id) if inventory != null else null
			return weapon != null and weapon.can_level_up()
		RewardKind.PASSIVE_ITEM:
			return inventory != null and inventory.has_free_item_slot() and inventory.get_item(reward_id) == null and inventory.get_item_definition(reward_id) != null
		RewardKind.ITEM_UPGRADE:
			var item: ItemInstance = inventory.get_item(reward_id) if inventory != null else null
			return item != null and item.can_level_up()
		RewardKind.CONSUMABLE:
			var controller := player.get_node_or_null("ConsumableController") as ConsumableController
			var definition: ConsumableData = controller.get_definition(reward_id) if controller != null else null
			return controller != null and controller.can_receive(definition)
		RewardKind.FUSION:
			return inventory != null and inventory.can_fuse(reward_id)
	return false


func is_reward_valid(reward: Dictionary, player: CharacterBody3D) -> bool:
	return _is_valid(reward, player)


func _weighted_pick(candidates: Array[Dictionary], rng: RandomNumberGenerator) -> Dictionary:
	var total: float = 0.0
	for entry: Dictionary in candidates:
		total += maxf(float(entry.get("weight", 1.0)), 0.0)
	if total <= 0.0:
		return candidates[0]
	var roll: float = rng.randf_range(0.0, total)
	for entry: Dictionary in candidates:
		roll -= maxf(float(entry.get("weight", 1.0)), 0.0)
		if roll <= 0.0:
			return entry
	return candidates.back()


func _make_roll(entry: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var reward: Dictionary = entry.duplicate(true)
	var minimum: int = int(entry.get("minimum", 0))
	var maximum: int = maxi(int(entry.get("maximum", minimum)), minimum)
	reward["amount"] = rng.randi_range(minimum, maximum) if maximum > 0 else 0
	return reward


static func rarity_name(rarity: int) -> String:
	return ["Common", "Uncommon", "Rare", "Epic", "Legendary"][clampi(rarity, 0, 4)]


static func rarity_color(rarity: int) -> Color:
	return [Color("#D9DEE5"), Color("#52D273"), Color("#3C8DFF"), Color("#A855F7"), Color("#FFD166")][clampi(rarity, 0, 4)]


func _display_id(value: StringName) -> String:
	return String(value).replace("_", " ").capitalize()
