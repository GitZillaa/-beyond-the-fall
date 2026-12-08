class_name BiomeData
extends Resource

@export var id: StringName = &"fractured_lands"
@export var display_name: String = "Fractured Lands"
@export_multiline var description: String = "A broken archipelago of ruins and floating combat spaces."
@export var ambient_color: Color = Color("#9BB7D4")
@export var module_definitions: Array[WorldModuleData] = []


func is_valid_definition() -> bool:
	return id != StringName() and not display_name.is_empty() and not module_definitions.is_empty()
