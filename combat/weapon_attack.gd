class_name WeaponAttack
extends RefCounted


func execute(
	_controller: WeaponController,
	_weapon: WeaponInstance,
	_enemies: Array[Node3D]
) -> bool:
	return false


func execute_movement_bonus(
	_controller: WeaponController,
	_weapon: WeaponInstance,
	_enemies: Array[Node3D]
) -> bool:
	return false
