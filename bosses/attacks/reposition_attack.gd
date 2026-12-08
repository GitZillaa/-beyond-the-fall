class_name BossRepositionAttack
extends BossAttack


func execute(boss: BossController, attack: BossAttackData) -> void:
	var angle: float = boss.attack_sequence * 2.39996
	var distance: float = minf(attack.attack_range, boss.arena_radius * 0.75)
	var destination: Vector3 = boss.arena_center + Vector3(cos(angle), 0.0, sin(angle)) * distance
	destination.y += boss.data.hover_height
	await boss.move_to_position(destination, float(attack.parameters.get("speed_multiplier", 2.1)))
