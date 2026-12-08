class_name BossShockwaveAttack
extends BossAttack


func execute(boss: BossController, attack: BossAttackData) -> void:
	var wave := BossShockwave.new()
	boss.get_parent().add_child(wave)
	wave.global_position = boss.arena_floor_position(boss.global_position) + Vector3.UP * 0.12
	wave.configure(boss.target, attack.damage, attack.attack_range, float(attack.parameters.get("duration", 1.25)), attack.telegraph_color)
