class_name LoadingPanel
extends Control

@onready var progress_bar: ProgressBar = $Progress
@onready var status_label: Label = $Status

func _ready() -> void:
	visible = true
	set_progress(0.0)

func set_progress(value: float) -> void:
	var progress := clampf(value, 0.0, 1.0)
	if progress_bar:
		progress_bar.value = progress * 100.0
	if status_label:
		status_label.text = "%s%%" % int(progress * 100.0)

func hide_when_ready() -> void:
	set_progress(1.0)
	visible = false
