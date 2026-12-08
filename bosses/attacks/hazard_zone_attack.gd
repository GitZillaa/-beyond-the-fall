class_name BossHazardZoneAttack
extends BossAttack


func execute(boss: BossController, attack: BossAttackData) -> void:
	var count: int = int(attack.parameters.get("count", 2))
	var radius: float = float(attack.parameters.get("radius", 2.4))
	var duration: float = float(attack.parameters.get("duration", 4.0))
	var interval: float = float(attack.parameters.get("tick_interval", 0.9))
	for index: int in range(count):
		var offset := Vector3.ZERO
		if index > 0:
			var angle: float = TAU * float(index) / float(maxi(count - 1, 1)) + boss.attack_sequence * 0.7
			offset = Vector3(cos(angle), 0.0, sin(angle)) * radius * 1.7
		var position: Vector3 = boss.clamp_to_arena(boss.locked_target_position + offset)
		var hazard := BossHazard.new()
		boss.get_parent().add_child(hazard)
		hazard.global_position = boss.arena_floor_position(position) + Vector3.UP * 0.08
		hazard.configure(boss.target, attack.damage, radius, duration, interval, attack.telegraph_color)
