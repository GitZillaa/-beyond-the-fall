class_name BossRadialAttack
extends BossAttack


func execute(boss: BossController, attack: BossAttackData) -> void:
	var center: Vector3 = boss.global_position
	if bool(attack.parameters.get("targeted", false)):
		center = boss.clamp_to_arena(boss.locked_target_position)
	boss.spawn_impact(center, attack.attack_range, attack.telegraph_color)
	boss.damage_player_in_radius(center, attack.attack_range, attack.damage)
