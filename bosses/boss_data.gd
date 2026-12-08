class_name BossData
extends Resource

@export_group("Identity")
@export var id: StringName
@export var display_name: String

@export_group("Stats")
@export var max_health: float = 1000.0
@export var contact_damage: float = 15.0
@export_range(0.0, 0.95, 0.01) var damage_resistance: float = 0.15
@export_range(0.0, 1.0, 0.01) var knockback_resistance: float = 0.9
@export var resistances: Dictionary = {}
@export var movement_speed: float = 4.0
@export var acceleration: float = 12.0

@export_group("Encounter")
@export var activation_radius: float = 22.0
@export var disengage_radius: float = 38.0
@export var arena_radius: float = 14.0
@export var is_flying: bool = false
@export var hover_height: float = 6.0
@export var placeholder_size: Vector3 = Vector3(2.5, 3.5, 2.5)
@export var placeholder_color: Color = Color("#D84A3A")

@export_group("Phases")
@export_range(0.05, 0.95, 0.05) var enrage_health_ratio: float = 0.4
@export var enrage_cooldown_multiplier: float = 0.65
@export var enrage_movement_multiplier: float = 1.35
@export var phase_one_attacks: Array[BossAttackData] = []
@export var enrage_attacks: Array[BossAttackData] = []

@export_group("Rewards")
@export var xp_reward: int = 250
@export var minimum_gold_reward: int = 75
@export var maximum_gold_reward: int = 120
@export var loot_id: StringName
@export var loot_color: Color = Color("#FFD166")
