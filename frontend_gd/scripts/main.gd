extends Control

func _ready() -> void:
	App.ui.initialize(self)
	App.log.info("启动游戏")
	App.ui.set_loading_progress(0.2)
	await get_tree().process_frame
	App.ui.set_loading_progress(0.65)
	await App.ui.switch_scene("res://scenes/main_scene.tscn")
	App.ui.set_loading_progress(1.0)
	await get_tree().process_frame
	$LoadingPanel.hide_when_ready()
