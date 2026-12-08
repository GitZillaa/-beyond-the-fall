class_name BossBeamAttack
extends BossAttack


func execute(boss: BossController, attack: BossAttackData) -> void:
	boss.fire_beam(boss.locked_target_position, attack.attack_range, attack.damage, attack.telegraph_color, float(attack.parameters.get("width", 0.35)))
