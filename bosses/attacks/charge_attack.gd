class_name BossChargeAttack
extends BossAttack


func execute(boss: BossController, attack: BossAttackData) -> void:
	var direction: Vector3 = boss.locked_target_position - boss.global_position
	direction.y = 0.0
	if direction.length_squared() < 0.01:
		return
	await boss.perform_charge(direction.normalized(), attack.attack_range, float(attack.parameters.get("speed", 18.0)), attack.damage)
