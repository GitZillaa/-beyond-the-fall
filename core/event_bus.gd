@warning_ignore_start("unused_signal")
extends Node

# Run Events
signal run_started(seed_value: int)
signal run_ended(reason: String)
signal run_time_changed(elapsed_time: float)
signal run_state_changed(previous_state: int, current_state: int)
signal run_stats_changed
signal difficulty_changed(level: int, values: Dictionary)
signal world_generation_started(seed_value: int)
signal world_generation_finished(success: bool, generation_ms: float)

# Player Events
signal player_died
signal player_revived
signal player_health_changed(current: float, maximum: float)
signal player_level_up(level: int)
signal player_speed_changed(speed: float)
signal player_stats_changed(stat_id: StringName, value: float)
signal xp_collected(amount: int)
signal gold_changed(amount: int)

# Combat Events
signal enemy_killed(enemy_id: StringName)
signal boss_defeated(boss_id: StringName)
signal boss_encounter_started(boss: Node)
signal boss_encounter_ended(boss: Node)
signal boss_health_changed(boss: Node, current: float, maximum: float)
signal boss_phase_changed(boss: Node, phase: int)
signal damage_dealt(amount: float, position: Vector3, critical: bool)

# Loot Events
signal item_collected(item_id: StringName)
signal item_upgraded(item_id: StringName, level: int)
signal weapon_upgraded(weapon_id: StringName, level: int)
signal weapon_fused(weapon_id: StringName)
signal chest_opened
signal loot_selection_requested(source: Node, rewards: Array[Dictionary])
signal merchant_open_requested(merchant: Node)
signal build_inventory_changed

# Modal UI Events
signal upgrade_selection_started
signal upgrade_selection_finished
signal inventory_opened
signal inventory_closed

# Progression Events
signal mission_completed(mission_id: StringName)
signal biome_unlocked(biome_id: StringName)
signal character_unlocked(character_id: StringName)
