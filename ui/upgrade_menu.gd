
extends CanvasLayer

@onready var health: HealthComponent = $"../Entities/Player/HealthComponent"
@onready var weapon: Node = $"../Entities/Player/WeaponController"
@onready var movement: Node = $"../Entities/Player/MovementController"

var overlay: Control
var title_label: Label
var options_container: VBoxContainer

var pending_levels: Array[int] = []

var previous_mouse_mode := Input.MOUSE_MODE_CAPTURED
var previously_paused: bool = false

const UPGRADES = {
	"damage": "OVERCHARGE\n+20% Damage",
	"speed": "VELOCITY\n+10% Movement Speed",
	"health": "VITALITY\n+25 Max HP",
	"attack_speed": "RAPID FIRE\n+15% Attack Speed",
	"range": "EXTENDED REACH\n+1 Meter Range",
	"critical": "PRECISION\n+5% Critical Chance"
}


func _ready() -> void:

	layer = 10

	process_mode = Node.PROCESS_MODE_ALWAYS

	create_interface()

	EventBus.player_level_up.connect(_on_level_up)

	print("[UpgradeMenu] Initialized")


func create_interface() -> void:

	overlay = Control.new()

	add_child(overlay)

	overlay.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	var background := ColorRect.new()

	background.color = Color(0.02, 0.03, 0.05, 0.85)

	overlay.add_child(background)

	background.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	var center := CenterContainer.new()

	overlay.add_child(center)

	center.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	var layout := VBoxContainer.new()

	layout.add_theme_constant_override(
		"separation", 20
	)

	center.add_child(layout)

	title_label = Label.new()
	title_label.text = "LEVEL UP!"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	title_label.add_theme_font_size_override(
		"font_size", 42
	)

	title_label.add_theme_color_override(
		"font_color", Color("#FFD43B")
	)

	layout.add_child(title_label)

	var subtitle := Label.new()

	subtitle.text = "Choose your upgrade"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	layout.add_child(subtitle)

	options_container = VBoxContainer.new()

	options_container.add_theme_constant_override(
		"separation", 12
	)

	layout.add_child(options_container)

	overlay.hide()


func _on_level_up(new_level: int) -> void:

	pending_levels.append(new_level)

	if overlay.visible:
		return

	previous_mouse_mode = Input.mouse_mode
	previously_paused = get_tree().paused

	get_tree().paused = true

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	overlay.show()

	show_next_upgrade()


func show_next_upgrade() -> void:

	for child in options_container.get_children():

		options_container.remove_child(child)

		child.queue_free()

	var current_level: int = pending_levels.pop_front()

	title_label.text = "LEVEL %d!" % current_level

	var available: Array[String] = [
		"damage",
		"speed",
		"health",
		"attack_speed",
		"range",
		"critical"
	]

	# Keine bereits ausgereizten Upgrades anbieten
	if float(weapon.get("critical_chance")) >= 0.75:
		available.erase("critical")

	if float(weapon.get("attack_interval")) <= 0.15:
		available.erase("attack_speed")

	available.shuffle()

	for i in range(3):

		var upgrade_id: String = available[i]

		var button := Button.new()

		button.text = UPGRADES[upgrade_id]

		button.custom_minimum_size = Vector2(420, 85)

		button.add_theme_font_size_override(
			"font_size", 22
		)

		button.pressed.connect(
			_choose_upgrade.bind(upgrade_id)
		)

		options_container.add_child(button)


func _choose_upgrade(upgrade_id: String) -> void:

	match upgrade_id:

		"damage":

			weapon.set(
				"damage",
				float(weapon.get("damage")) * 1.2
			)

		"speed":

			movement.set(
				"speed_multiplier",
				float(movement.get("speed_multiplier")) * 1.1
			)

		"health":

			health.increase_max_health(25.0)

		"attack_speed":

			weapon.set(
				"attack_interval",
				maxf(
					float(weapon.get("attack_interval")) / 1.15,
					0.15
				)
			)

		"range":

			weapon.set(
				"attack_range",
				float(weapon.get("attack_range")) + 1.0
			)

		"critical":

			weapon.set(
				"critical_chance",
				minf(
					float(weapon.get("critical_chance")) + 0.05,
					0.75
				)
			)

	print("[Upgrade] Selected: ", upgrade_id)

	# Mehrere Level-Ups nacheinander abarbeiten
	if not pending_levels.is_empty():

		show_next_upgrade()

		return

	overlay.hide()

	Input.mouse_mode = previous_mouse_mode

	get_tree().paused = previously_paused
