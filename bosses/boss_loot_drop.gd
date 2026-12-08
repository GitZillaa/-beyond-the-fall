class_name BossLootDrop
extends Area3D

var loot_id: StringName


func configure(id: StringName, color: Color) -> void:
	loot_id = id
	collision_layer = 0
	collision_mask = 1
	var collision := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.75
	collision.shape = shape
	add_child(collision)
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.8, 0.8, 0.8)
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 1.4
	visual.material_override = material
	add_child(visual)
	body_entered.connect(_on_body_entered)
	add_to_group("boss_loot")


func _process(delta: float) -> void:
	rotate_y(delta * 1.8)


func _on_body_entered(body: Node3D) -> void:
	if body.get_node_or_null("XPComponent") == null:
		return
	EventBus.item_collected.emit(loot_id)
	queue_free()
