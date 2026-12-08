class_name BuildInventory
extends Node

signal inventory_changed

@export_range(1, 12, 1) var weapon_slot_count: int = 4
@export_range(1, 12, 1) var item_slot_count: int = 4

const WEAPON_DEFINITIONS: Array[WeaponData] = [
	preload("res://resources/weapons/mudball.tres"),
	preload("res://resources/weapons/wind_blades.tres"),
	preload("res://resources/weapons/arcane_orb.tres"),
	preload("res://resources/weapons/angry_turnip.tres"),
	preload("res://resources/weapons/pocket_mole.tres"),
	preload("res://resources/weapons/paper_squadron.tres"),
	preload("res://resources/weapons/killer_kite.tres"),
	preload("res://resources/weapons/deck_of_chaos.tres"),
	preload("res://resources/weapons/arcane_familiar.tres"),
	preload("res://resources/weapons/battery_bomb.tres"),
	preload("res://resources/weapons/static_fur.tres"),
	preload("res://resources/weapons/death_spinner.tres"),
	preload("res://resources/weapons/duck_destroy.tres"),
	preload("res://resources/weapons/ricochet.tres"),
	preload("res://resources/weapons/pulse.tres"),
	preload("res://resources/weapons/shockwave.tres"),
	preload("res://resources/weapons/chain_lightning.tres"),
]
const ULTRA_WEAPON_DEFINITIONS: Array[WeaponData] = [
	preload("res://resources/weapons/nuclear_pulse.tres"),
	preload("res://resources/weapons/sonic_devastator.tres"),
	preload("res://resources/weapons/thunderstorm.tres"),
	preload("res://resources/weapons/mud_avalanche.tres"),
	preload("res://resources/weapons/blade_tempest.tres"),
	preload("res://resources/weapons/arcane_cataclysm.tres"),
	preload("res://resources/weapons/arcane_legion.tres"),
	preload("res://resources/weapons/vegetable_apocalypse.tres"),
	preload("res://resources/weapons/mole_mafia.tres"),
	preload("res://resources/weapons/paper_air_force.tres"),
	preload("res://resources/weapons/dragonstorm.tres"),
	preload("res://resources/weapons/house_always_wins.tres"),
	preload("res://resources/weapons/power_grid_collapse.tres"),
	preload("res://resources/weapons/angry_hedgehog_protocol.tres"),
	preload("res://resources/weapons/lawnmower_of_doom.tres"),
	preload("res://resources/weapons/motherquacker.tres"),
	preload("res://resources/weapons/return_to_sender.tres"),
]
const FUSION_RECIPES: Array[FusionRecipe] = [
	preload("res://resources/fusions/nuclear_pulse.tres"),
	preload("res://resources/fusions/sonic_devastator.tres"),
	preload("res://resources/fusions/thunderstorm.tres"),
	preload("res://resources/fusions/mud_avalanche.tres"),
	preload("res://resources/fusions/blade_tempest.tres"),
	preload("res://resources/fusions/arcane_cataclysm.tres"),
	preload("res://resources/fusions/arcane_legion.tres"),
	preload("res://resources/fusions/vegetable_apocalypse.tres"),
	preload("res://resources/fusions/mole_mafia.tres"),
	preload("res://resources/fusions/paper_air_force.tres"),
	preload("res://resources/fusions/dragonstorm.tres"),
	preload("res://resources/fusions/house_always_wins.tres"),
	preload("res://resources/fusions/power_grid_collapse.tres"),
	preload("res://resources/fusions/angry_hedgehog_protocol.tres"),
	preload("res://resources/fusions/lawnmower_of_doom.tres"),
	preload("res://resources/fusions/motherquacker.tres"),
	preload("res://resources/fusions/return_to_sender.tres"),
]
const ITEM_DEFINITIONS: Array[ItemData] = [
	preload("res://resources/items/power_core.tres"),
	preload("res://resources/items/swift_boots.tres"),
	preload("res://resources/items/vital_core.tres"),
	preload("res://resources/items/accelerator.tres"),
	preload("res://resources/items/magnet_core.tres"),
	preload("res://resources/items/precision_lens.tres"),
	preload("res://resources/items/troll_heart.tres"),
	preload("res://resources/items/sticky_clay.tres"),
	preload("res://resources/items/wind_feather.tres"),
	preload("res://resources/items/ancient_grimoire.tres"),
	preload("res://resources/items/soul_crystal.tres"),
]

var weapons: Array[WeaponInstance] = []
var items: Array[ItemInstance] = []
var general_upgrade_levels: Dictionary = {}
var completed_fusions: Dictionary = {}
var active_character_id: StringName = &"mudling"

@onready var stats: PlayerStats = $"../PlayerStats"


func _ready() -> void:
	add_weapon(&"pulse")


func reset_for_run(starting_weapon_id: StringName = &"pulse", character_id: StringName = &"mudling") -> void:
	weapons.clear()
	items.clear()
	general_upgrade_levels.clear()
	completed_fusions.clear()
	active_character_id = character_id
	add_weapon(starting_weapon_id)


func get_weapon_definition(id: StringName) -> WeaponData:
	for definition: WeaponData in WEAPON_DEFINITIONS:
		if definition.id == id:
			return definition
	for definition: WeaponData in ULTRA_WEAPON_DEFINITIONS:
		if definition.id == id:
			return definition
	return null


func get_fusion_recipe(id: StringName) -> FusionRecipe:
	for recipe: FusionRecipe in FUSION_RECIPES:
		if recipe.id == id:
			return recipe
	return null


func is_weapon_compatible(id: StringName) -> bool:
	var definition: WeaponData = get_weapon_definition(id)
	return definition != null and definition.is_available_to(active_character_id)


func is_fusion_compatible(recipe: FusionRecipe) -> bool:
	return recipe != null and recipe.result_weapon != null and recipe.is_available_to(active_character_id) and recipe.result_weapon.is_available_to(active_character_id)


func can_fuse(id: StringName) -> bool:
	var recipe: FusionRecipe = get_fusion_recipe(id)
	if recipe == null or not recipe.is_valid_definition() or not is_fusion_compatible(recipe) or completed_fusions.has(id):
		return false
	var weapon: WeaponInstance = get_weapon(recipe.weapon_id)
	var item: ItemInstance = get_item(recipe.required_item_id)
	return weapon != null and weapon.level >= weapon.data.max_level and item != null and item.level >= item.data.max_level


func fuse_weapon(id: StringName) -> bool:
	if not can_fuse(id):
		return false
	var recipe: FusionRecipe = get_fusion_recipe(id)
	for index: int in range(weapons.size()):
		if weapons[index].data.id != recipe.weapon_id:
			continue
		weapons[index] = WeaponInstance.new(recipe.result_weapon)
		completed_fusions[id] = true
		EventBus.weapon_fused.emit(recipe.result_weapon.id)
		_emit_inventory_changed()
		return true
	return false


func get_fusion_progress(recipe: FusionRecipe) -> String:
	var weapon: WeaponInstance = get_weapon(recipe.weapon_id)
	var item: ItemInstance = get_item(recipe.required_item_id)
	var weapon_text: String = "missing"
	var item_text: String = "missing"
	if weapon != null:
		weapon_text = "%d/%d" % [weapon.level, weapon.data.max_level]
	if item != null:
		item_text = "%d/%d" % [item.level, item.data.max_level]
	return "%s %s + %s %s" % [String(recipe.weapon_id).capitalize(), weapon_text, String(recipe.required_item_id).replace("_", " ").capitalize(), item_text]


func get_item_fusion_hint(item_id: StringName, prospective_level: int = -1) -> String:
	var lines: PackedStringArray = []
	var item: ItemInstance = get_item(item_id)
	var definition: ItemData = get_item_definition(item_id)
	var level: int = prospective_level if prospective_level >= 0 else (item.level if item != null else 1)
	for recipe: FusionRecipe in FUSION_RECIPES:
		if recipe.required_item_id != item_id or not is_fusion_compatible(recipe): continue
		var weapon: WeaponInstance = get_weapon(recipe.weapon_id)
		if weapon == null: continue
		var ready: bool = weapon.level >= weapon.data.max_level and definition != null and level >= definition.max_level
		lines.append("%s %s -> %s" % ["🟡" if ready else "🟢", weapon.data.display_name, recipe.display_name])
	return "" if lines.is_empty() else "Fusion item for:\n%s" % "\n".join(lines)


func get_item_definition(id: StringName) -> ItemData:
	for definition: ItemData in ITEM_DEFINITIONS:
		if definition.id == id:
			return definition
	return null


func get_weapon(id: StringName) -> WeaponInstance:
	for weapon: WeaponInstance in weapons:
		if weapon.data.id == id:
			return weapon
	return null


func get_item(id: StringName) -> ItemInstance:
	for item: ItemInstance in items:
		if item.data.id == id:
			return item
	return null


func has_free_weapon_slot() -> bool:
	return weapons.size() < weapon_slot_count


func has_free_item_slot() -> bool:
	return items.size() < item_slot_count


func add_weapon(id: StringName) -> bool:
	if get_weapon(id) != null or not has_free_weapon_slot() or not is_weapon_compatible(id):
		return false
	var definition: WeaponData = get_weapon_definition(id)
	if definition == null or not definition.is_valid_definition():
		return false
	weapons.append(WeaponInstance.new(definition))
	_emit_inventory_changed()
	return true


func receive_weapon(id: StringName, replacement_slot: int = -1) -> bool:
	if get_weapon(id) != null or not is_weapon_compatible(id):
		return false
	if has_free_weapon_slot():
		return add_weapon(id)
	return replace_weapon(replacement_slot, id)


func replace_weapon(slot: int, id: StringName) -> bool:
	if slot < 0 or slot >= weapons.size() or get_weapon(id) != null or not is_weapon_compatible(id):
		return false
	var definition: WeaponData = get_weapon_definition(id)
	if definition == null or not definition.is_valid_definition():
		return false
	weapons[slot] = WeaponInstance.new(definition)
	_emit_inventory_changed()
	return true


func upgrade_weapon(id: StringName) -> bool:
	var weapon: WeaponInstance = get_weapon(id)
	if weapon == null or not weapon.level_up():
		return false
	EventBus.weapon_upgraded.emit(id, weapon.level)
	_emit_inventory_changed()
	return true


func add_or_upgrade_item(id: StringName) -> bool:
	var existing: ItemInstance = get_item(id)
	if existing != null:
		return upgrade_item(id)
	if not has_free_item_slot():
		return false
	var definition: ItemData = get_item_definition(id)
	if definition == null or not definition.is_valid_definition():
		return false
	var item := ItemInstance.new(definition)
	items.append(item)
	_apply_item_modifier(item)
	EventBus.item_collected.emit(id)
	_emit_inventory_changed()
	return true


func upgrade_item(id: StringName) -> bool:
	var item: ItemInstance = get_item(id)
	if item == null or not item.level_up():
		return false
	_apply_item_modifier(item)
	EventBus.item_upgraded.emit(id, item.level)
	_emit_inventory_changed()
	return true


func apply_general_upgrade(id: StringName) -> bool:
	var level: int = int(general_upgrade_levels.get(id, 0)) + 1
	general_upgrade_levels[id] = level
	var source_id := StringName("upgrade_%s" % id)
	match id:
		&"damage": stats.set_modifier(PlayerStats.WEAPON_DAMAGE, source_id, 0.0, 0.2 * level)
		&"speed": stats.set_modifier(PlayerStats.MOVEMENT_SPEED, source_id, 0.0, 0.1 * level)
		&"health": stats.set_modifier(PlayerStats.MAX_HEALTH, source_id, 25.0 * level)
		&"attack_speed": stats.set_modifier(PlayerStats.ATTACK_SPEED, source_id, 0.0, 0.15 * level)
		&"range": stats.set_modifier(PlayerStats.WEAPON_RANGE, source_id, 0.0, 0.15 * level)
		&"critical": stats.set_modifier(PlayerStats.CRITICAL_CHANCE, source_id, 0.05 * level)
		&"xp_gain": stats.set_modifier(PlayerStats.XP_GAIN, source_id, 0.0, 0.1 * level)
		&"regeneration": stats.set_modifier(PlayerStats.HEALTH_REGENERATION, source_id, 0.0, 0.1 * level)
		_:
			general_upgrade_levels.erase(id)
			return false
	_emit_inventory_changed()
	return true


func _apply_item_modifier(item: ItemInstance) -> void:
	var definition: ItemData = item.data
	var amount: float = definition.get_value_for_level(item.level)
	var source_id := StringName("item_%s" % definition.id)
	match definition.modifier_type:
		"flat": stats.set_modifier(definition.stat_id, source_id, amount)
		"multiplicative": stats.set_modifier(definition.stat_id, source_id, 0.0, 0.0, 1.0 + amount)
		_: stats.set_modifier(definition.stat_id, source_id, 0.0, amount)
	for extra: Dictionary in definition.additional_modifiers:
		var extra_stat: StringName = extra.get("stat_id", &"")
		var extra_amount: float = float(extra.get("value_per_level", 0.0)) * item.level
		var extra_source := StringName("item_%s_%s" % [definition.id, extra_stat])
		match String(extra.get("modifier_type", "additive")):
			"flat": stats.set_modifier(extra_stat, extra_source, extra_amount)
			"multiplicative": stats.set_modifier(extra_stat, extra_source, 0.0, 0.0, 1.0 + extra_amount)
			_: stats.set_modifier(extra_stat, extra_source, 0.0, extra_amount)


func _emit_inventory_changed() -> void:
	inventory_changed.emit()
	EventBus.build_inventory_changed.emit()
