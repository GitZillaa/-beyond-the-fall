class_name DifficultyProfile
extends Resource

@export var profile_id: StringName = &"standard"
@export var duration_seconds: float = 1800.0
@export var health_curve: Curve
@export var damage_curve: Curve
@export var speed_curve: Curve
@export var spawn_interval_curve: Curve
@export var enemy_limit_curve: Curve
@export var grunt_weight_curve: Curve
@export var runner_weight_curve: Curve
@export var brute_weight_curve: Curve
@export var jumper_weight_curve: Curve
@export var sky_stalker_weight_curve: Curve
@export var wisp_weight_curve: Curve
@export var flying_enemy_limit_curve: Curve
@export var elite_chance_curve: Curve
@export var elite_health_multiplier: float = 2.5
@export var elite_damage_multiplier: float = 1.6
@export var elite_xp_multiplier: float = 3.0
@export var elite_size_multiplier: float = 1.2


func sample(curve: Curve, elapsed_time: float, fallback: float) -> float:
	if curve == null:
		return fallback
	var progress: float = clampf(elapsed_time / maxf(duration_seconds, 1.0), 0.0, 1.0)
	return curve.sample_baked(progress)
