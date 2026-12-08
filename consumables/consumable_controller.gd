class_name ConsumableController
extends Node

signal slots_changed(slots: Array[ConsumableData])
signal effects_changed(effects: Array[Dictionary], second_chance_ready: bool)

const SLOT_COUNT: int = 3
const DEFINITIONS: Array[ConsumableData] = [
	preload("res://resources/consumables/health_potion.tres"),
	preload("res://resources/consumables/overdrive.tres"),
	preload("res://resources/consumables/berserk.tres"),
	preload("res://resources/consumables/guardian_shield.tres"),
	preload("res://resources/consumables/xp_magnet.tres"),
	preload("res://resources/consumables/second_chance.tres"),
]

var slots: Array[ConsumableData] = [null, null, null]
var second_chance_ready: bool = false
var active_effects: Dictionary = {}
var ui_refresh_timer: float = 0.0

@onready var health: HealthComponent = $"../HealthComponent"
@onready var stats: PlayerStats = $"../PlayerStats"


func _ready() -> void:
	health.died.connect(_on_player_died)
	EventBus.run_ended.connect(_on_run_ended)


func _process(delta: float) -> void:
	var manager := get_tree().current_scene.get_node_or_null("Systems/GameManager") as GameManager
	if manager == null or not manager.run_active or manager.current_state != GameManager.GameState.PLAYING:
		return
	var expired: Array[StringName] = []
	for id: StringName in active_effects:
		var state: Dictionary = active_effects[id]
		state["remaining"] = maxf(float(state["remaining"]) - delta, 0.0)
		active_effects[id] = state
		if float(state["remaining"]) <= 0.0:
			expired.append(id)
	for id: StringName in expired:
		_expire_effect(id)
	ui_refresh_timer -= delta
	if ui_refresh_timer <= 0.0:
		ui_refresh_timer = 0.1
		_emit_effects_changed()


func _unhandled_input(event: InputEvent) -> void:
	var slot_index: int = -1
	if event.is_action_pressed("consumable_slot_1"):
		slot_index = 0
	elif event.is_action_pressed("consumable_slot_2"):
		slot_index = 1
	elif event.is_action_pressed("consumable_slot_3"):
		slot_index = 2
	if slot_index < 0:
		return
	var manager := get_tree().current_scene.get_node_or_null("Systems/GameManager") as GameManager
	if manager == null or manager.current_state != GameManager.GameState.PLAYING or not manager.run_active:
		return
	if use_consumable_slot(slot_index):
		get_viewport().set_input_as_handled()


func get_definition(id: StringName) -> ConsumableData:
	for definition: ConsumableData in DEFINITIONS:
		if definition.id == id:
			return definition
	return null


func can_receive(definition: ConsumableData) -> bool:
	if definition == null or not definition.is_valid_definition():
		return false
	if definition.effect_type == "second_chance":
		return not second_chance_ready
	return true


func get_first_free_slot() -> int:
	for index: int in range(SLOT_COUNT):
		if slots[index] == null:
			return index
	return -1


func requires_replacement(definition: ConsumableData) -> bool:
	return definition != null and definition.effect_type != "second_chance" and get_first_free_slot() < 0


func equip_consumable(definition: ConsumableData, replacement_slot: int = -1) -> bool:
	if not can_receive(definition):
		return false
	if definition.effect_type == "second_chance":
		second_chance_ready = true
		_emit_effects_changed()
		return true
	var destination: int = get_first_free_slot()
	if destination < 0:
		if replacement_slot < 0 or replacement_slot >= SLOT_COUNT:
			return false
		destination = replacement_slot
	slots[destination] = definition
	slots_changed.emit(slots.duplicate())
	return true


func use_consumable_slot(index: int) -> bool:
	if index < 0 or index >= SLOT_COUNT or slots[index] == null or health.is_dead:
		return false
	var definition: ConsumableData = slots[index]
	match definition.effect_type:
		"health":
			if health.current_health >= health.max_health:
				return false
			health.heal(health.max_health * definition.magnitude)
		"overdrive":
			stats.set_modifier(PlayerStats.MOVEMENT_SPEED, &"consumable_overdrive", 0.0, definition.magnitude)
			_start_effect(definition)
		"berserk":
			stats.set_modifier(PlayerStats.WEAPON_DAMAGE, &"consumable_berserk", 0.0, definition.magnitude)
			_start_effect(definition)
		"shield":
			health.invulnerable = true
			_start_effect(definition)
		"xp_magnet":
			for node: Node in get_tree().get_nodes_in_group("xp_pickups"):
				var pickup := node as XPPickup
				if pickup != null:
					pickup.magnetized = true
		_:
			return false
	slots[index] = null
	slots_changed.emit(slots.duplicate())
	_emit_effects_changed()
	return true


func reset_for_run() -> void:
	stats.remove_modifier(PlayerStats.MOVEMENT_SPEED, &"consumable_overdrive")
	stats.remove_modifier(PlayerStats.WEAPON_DAMAGE, &"consumable_berserk")
	health.invulnerable = false
	active_effects.clear()
	for index: int in range(SLOT_COUNT):
		slots[index] = null
	second_chance_ready = false
	slots_changed.emit(slots.duplicate())
	_emit_effects_changed()


func get_active_effects() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: StringName in active_effects:
		var state: Dictionary = active_effects[id]
		result.append({"id": id, "name": (state["data"] as ConsumableData).display_name, "remaining": float(state["remaining"])})
	return result


func _start_effect(definition: ConsumableData) -> void:
	active_effects[definition.id] = {"data": definition, "remaining": definition.duration}
	_emit_effects_changed()


func _expire_effect(id: StringName) -> void:
	var state: Dictionary = active_effects.get(id, {})
	if state.is_empty():
		return
	var definition := state["data"] as ConsumableData
	match definition.effect_type:
		"overdrive": stats.remove_modifier(PlayerStats.MOVEMENT_SPEED, &"consumable_overdrive")
		"berserk": stats.remove_modifier(PlayerStats.WEAPON_DAMAGE, &"consumable_berserk")
		"shield": health.invulnerable = false
	active_effects.erase(id)
	_emit_effects_changed()


func _on_player_died() -> void:
	if not second_chance_ready:
		return
	var manager := get_tree().current_scene.get_node_or_null("Systems/GameManager") as GameManager
	if manager == null or not manager.run_active:
		return
	second_chance_ready = false
	health.revive(health.max_health * 0.3)
	EventBus.player_revived.emit()
	_emit_effects_changed()


func _on_run_ended(_reason: String) -> void:
	reset_for_run()


func _emit_effects_changed() -> void:
	effects_changed.emit(get_active_effects(), second_chance_ready)
