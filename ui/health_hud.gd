
extends CanvasLayer

@onready var xp: XPComponent = $"../Entities/Player/XPComponent"

var xp_bar: ProgressBar
var xp_label: Label

@onready var health: HealthComponent = $"../Entities/Player/HealthComponent"

var health_bar: ProgressBar
var health_label: Label


func _ready() -> void:

	layer = 2

	create_health_bar()

	health.health_changed.connect(_on_health_changed)

	_on_health_changed(
		health.current_health,
		health.max_health
	)

	create_xp_display()

func create_health_bar() -> void:

	health_bar = ProgressBar.new()
	health_bar.position = Vector2(25, 45)
	health_bar.size = Vector2(280, 22)
	health_bar.show_percentage = false
	health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var background := StyleBoxFlat.new()
	background.bg_color = Color("#252525")
	background.set_corner_radius_all(4)

	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#D93636")
	fill.set_corner_radius_all(4)

	health_bar.add_theme_stylebox_override(
		"background", background
	)

	health_bar.add_theme_stylebox_override(
		"fill", fill
	)

	add_child(health_bar)

	health_label = Label.new()
	health_label.position = Vector2(25, 18)
	health_label.add_theme_font_size_override(
		"font_size", 18
	)

	add_child(health_label)


func _on_health_changed(
	current: float,
	maximum: float
) -> void:

	health_bar.max_value = maximum
	health_bar.value = current

	health_label.text = "HP  %d / %d" % [
		int(current),
		int(maximum)
	]


func create_xp_display() -> void:

	xp_label = Label.new()
	xp_label.position = Vector2(25, 78)
	xp_label.add_theme_font_size_override("font_size", 16)

	add_child(xp_label)

	xp_bar = ProgressBar.new()
	xp_bar.position = Vector2(25, 105)
	xp_bar.size = Vector2(280, 12)
	xp_bar.show_percentage = false
	xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var background := StyleBoxFlat.new()

	background.bg_color = Color("#252525")
	background.set_corner_radius_all(3)

	var fill := StyleBoxFlat.new()

	fill.bg_color = Color("#00C8FF")
	fill.set_corner_radius_all(3)

	xp_bar.add_theme_stylebox_override(
		"background", background
	)

	xp_bar.add_theme_stylebox_override(
		"fill", fill
	)

	add_child(xp_bar)

	xp.xp_changed.connect(_on_xp_changed)

	_on_xp_changed(
		xp.current_xp,
		xp.required_xp,
		xp.level
	)


func _on_xp_changed(
	current: int,
	required: int,
	level: int
) -> void:

	xp_bar.max_value = required
	xp_bar.value = current

	xp_label.text = "LEVEL %d   |   XP %d / %d" % [
		level,
		current,
		required
	]
