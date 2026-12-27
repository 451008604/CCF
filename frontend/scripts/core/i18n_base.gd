class_name I18nBase
extends Control

func _ready() -> void:
	if App.event_bus:
		App.event_bus.subscribe(FrameEvents.LANGUAGE_CHANGED, _on_language_changed)
	refresh()

func _exit_tree() -> void:
	if App.event_bus:
		App.event_bus.unsubscribe(FrameEvents.LANGUAGE_CHANGED, _on_language_changed)

func _on_language_changed(_language_code := "") -> void:
	refresh()

func refresh() -> void:
	pass
