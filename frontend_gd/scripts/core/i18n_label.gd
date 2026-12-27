class_name I18nLabel
extends Label

@export var translation_key := ""
@export var fallback_text := ""

func _ready() -> void:
	if App.event_bus:
		App.event_bus.subscribe(FrameEvents.LANGUAGE_CHANGED, _on_language_changed)
	_on_language_changed()

func _exit_tree() -> void:
	if App.event_bus:
		App.event_bus.unsubscribe(FrameEvents.LANGUAGE_CHANGED, _on_language_changed)

func _on_language_changed(_language_code := "") -> void:
	if translation_key.is_empty():
		return
	text = App.language.text(translation_key, {}, fallback_text)
