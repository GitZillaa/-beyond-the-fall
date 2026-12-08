class_name WeaponAttack
extends RefCounted

func tick(_controller: WeaponController, _weapon: WeaponInstance, _delta: float) -> void:
	pass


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
