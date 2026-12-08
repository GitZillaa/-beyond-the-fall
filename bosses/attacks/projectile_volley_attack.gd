class_name BossProjectileVolleyAttack
extends BossAttack


func execute(boss: BossController, attack: BossAttackData) -> void:
	var count: int = int(attack.parameters.get("count", 5))
	var spread: float = float(attack.parameters.get("spread_degrees", 24.0))
	var speed: float = float(attack.parameters.get("speed", 11.0))
	var interval: float = float(attack.parameters.get("interval", 0.12))
	for index: int in range(count):
		if not is_instance_valid(boss) or not is_instance_valid(boss.target):
			return
		var base_direction: Vector3 = (boss.locked_target_position - boss.global_position).normalized()
		var offset: float = 0.0 if count <= 1 else lerpf(-spread * 0.5, spread * 0.5, float(index) / float(count - 1))
		var direction: Vector3 = base_direction.rotated(Vector3.UP, deg_to_rad(offset))
		boss.spawn_projectile(boss.global_position + Vector3.UP * 0.5, boss.global_position + direction * 20.0, speed, attack.damage, attack.telegraph_color)
		if interval > 0.0:
			await boss.get_tree().create_timer(interval, false).timeout
