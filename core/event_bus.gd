@warning_ignore_start("unused_signal")
extends Node

# Run Events
signal run_started(seed_value: int)
signal run_ended(reason: String)
signal run_time_changed(elapsed_time: float)

# Player Events
signal player_died
signal player_health_changed(current: float, maximum: float)
signal player_level_up(level: int)
signal player_speed_changed(speed: float)

# Combat Events
signal enemy_killed(enemy_id: StringName)
signal boss_defeated(boss_id: StringName)
signal damage_dealt(amount: float, position: Vector3, critical: bool)

# Loot Events
signal item_collected(item_id: StringName)
signal weapon_upgraded(weapon_id: StringName, level: int)
signal weapon_fused(weapon_id: StringName)
signal chest_opened

# Progression Events
signal mission_completed(mission_id: StringName)
signal biome_unlocked(biome_id: StringName)
signal character_unlocked(character_id: StringName)
