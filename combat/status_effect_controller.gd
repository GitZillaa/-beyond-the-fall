class_name StatusEffectController
extends Node

@export_range(0.0, 0.95, 0.05) var slow_resistance: float = 0.0

var slows: Dictionary = {}


func _ready() -> void:
	EventBus.run_ended.connect(_on_run_ended)


func _process(delta: float) -> void:
	var expired: Array[StringName] = []
	for source_id: StringName in slows:
		var state: Dictionary = slows[source_id]
		state["remaining"] = maxf(float(state["remaining"]) - delta, 0.0)
		slows[source_id] = state
		if float(state["remaining"]) <= 0.0:
			expired.append(source_id)
	for source_id: StringName in expired:
		slows.erase(source_id)


func apply_slow(source_id: StringName, speed_multiplier: float, duration: float) -> void:
	if source_id == StringName() or duration <= 0.0:
		return
	var strength: float = (1.0 - clampf(speed_multiplier, 0.05, 1.0)) * (1.0 - slow_resistance)
	slows[source_id] = {"multiplier": 1.0 - strength, "remaining": duration}


func get_movement_multiplier() -> float:
	var result: float = 1.0
	for state: Dictionary in slows.values():
		result = minf(result, float(state["multiplier"]))
	return result


func clear_effects() -> void:
	slows.clear()


func _on_run_ended(_reason: String) -> void:
	clear_effects()
