class_name JumperBehavior
extends EnemyBehavior

var jump_cooldown_remaining: float = 0.0


func update(enemy: BasicEnemy, delta: float, target_direction: Vector3) -> void:
	jump_cooldown_remaining = maxf(jump_cooldown_remaining - delta, 0.0)
	if not enemy.is_on_floor() or jump_cooldown_remaining > 0.0:
		return
	if not is_instance_valid(enemy.target):
		return
	var height_difference: float = enemy.target.global_position.y - enemy.global_position.y
	var horizontal_distance: float = Vector2(
		enemy.target.global_position.x - enemy.global_position.x,
		enemy.target.global_position.z - enemy.global_position.z
	).length()
	var blocked: bool = enemy.is_on_wall()
	if not blocked and height_difference < 0.6:
		return
	if horizontal_distance > float(enemy.enemy_data.behavior_parameters.get("jump_trigger_range", 7.0)):
		return
	enemy.velocity.y = float(enemy.enemy_data.behavior_parameters.get("jump_force", 8.0))
	if target_direction.length_squared() > 0.0:
		enemy.velocity.x += target_direction.x * 2.0
		enemy.velocity.z += target_direction.z * 2.0
	jump_cooldown_remaining = float(enemy.enemy_data.behavior_parameters.get("jump_cooldown", 2.2))
