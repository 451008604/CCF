class_name I18nSprite
extends TextureRect

@export var language_textures: Dictionary = {}

func _ready() -> void:
	if App.event_bus:
		App.event_bus.subscribe(FrameEvents.LANGUAGE_CHANGED, _on_language_changed)
	_on_language_changed()

func _exit_tree() -> void:
	if App.event_bus:
		App.event_bus.unsubscribe(FrameEvents.LANGUAGE_CHANGED, _on_language_changed)

func _on_language_changed(_language_code := "") -> void:
	var resource_path := str(language_textures.get(App.language.current_language, ""))
	if resource_path.is_empty() or not ResourceLoader.exists(resource_path):
		return
	texture = ResourceLoader.load(resource_path) as Texture2D
