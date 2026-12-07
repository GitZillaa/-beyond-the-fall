
extends CanvasLayer

@export_group("Speed Thresholds")
@export var minimum_speed: float = 7.0
@export var maximum_speed: float = 35.0

@export_group("Effect Settings")
@export var effect_strength: float = 1.0
@export var distortion_strength: float = 0.16
@export var line_strength: float = 0.65
@export var line_count: float = 80.0

@export_group("Smoothing")
@export var acceleration: float = 12.0
@export var deceleration: float = 5.0

@export var effects_enabled: bool = true

const SPEED_SHADER = preload(
	"res://shaders/speed_vision.gdshader"
)

var speed_rect: ColorRect
var shader_material: ShaderMaterial

var current_speed: float = 0.0
var current_intensity: float = 0.0
var target_intensity: float = 0.0
var effect_time: float = 0.0


func _ready() -> void:

	layer = 1

	create_screen_effect()

	EventBus.player_speed_changed.connect(
		_on_player_speed_changed
	)

	print("[SpeedVision] Initialized")


func create_screen_effect() -> void:
	
	var screen_copy := BackBufferCopy.new()
	screen_copy.name = "ScreenCopy"
	screen_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(screen_copy)

	speed_rect = ColorRect.new()
	speed_rect.name = "SpeedVisionRect"

	speed_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed_rect.color = Color.WHITE

	add_child(speed_rect)

	speed_rect.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	shader_material = ShaderMaterial.new()
	shader_material.shader = SPEED_SHADER

	speed_rect.material = shader_material

	speed_rect.hide()


func _on_player_speed_changed(speed: float) -> void:

	current_speed = speed


func _process(delta: float) -> void:

	# Geschwindigkeit in Effektintensitaet umwandeln
	target_intensity = clampf(
		(current_speed - minimum_speed)
		/ maxf(maximum_speed - minimum_speed, 0.01),
		0.0,
		1.0
	)

	target_intensity *= effect_strength

	if not effects_enabled:
		target_intensity = 0.0

	target_intensity = clampf(
		target_intensity,
		0.0,
		1.0
	)

	# Schnelles Einblenden, langsameres Abklingen
	var smoothing: float = deceleration

	if target_intensity > current_intensity:
		smoothing = acceleration

	current_intensity = lerpf(
		current_intensity,
		target_intensity,
		1.0 - exp(-smoothing * delta)
	)

	# Bei Stillstand nicht rendern
	if current_intensity < 0.005:
		speed_rect.hide()
		return

	speed_rect.show()

	effect_time += delta * lerpf(
		0.4,
		2.5,
		current_intensity
	)

	# Shader aktualisieren
	shader_material.set_shader_parameter(
		"intensity",
		current_intensity
	)

	shader_material.set_shader_parameter(
		"distortion_strength",
		distortion_strength
	)

	shader_material.set_shader_parameter(
		"line_strength",
		line_strength
	)

	shader_material.set_shader_parameter(
		"line_count",
		line_count
	)

	shader_material.set_shader_parameter(
		"effect_time",
		effect_time
	)
