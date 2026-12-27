class_name MainScene
extends ComponentBase

const EXAMPLE_SCENE_PATH := "res://scenes/example_scene.tscn"
const TITLE_PATH := NodePath("Center/Card/Margin/VBox/lbl_title")
const BTN_START_PATH := NodePath("Center/Card/Margin/VBox/btn_start")


func _on_ready_after() -> void:
	bind_button_click(BTN_START_PATH, _on_enter_example)
	listen(FrameEvents.LANGUAGE_CHANGED, _refresh_lang_ui)
	_refresh_lang_ui()


func _on_enter_example() -> void:
	await App.ui.switch_scene(EXAMPLE_SCENE_PATH)


func _refresh_lang_ui(_lang: String = "") -> void:
	if not is_instance_valid(self):
		return
	var title_label: Label = child(TITLE_PATH) as Label
	if title_label != null:
		title_label.text = App.language.text("main_title", {}, "CCF 游戏框架 (Godot 4)")
	var start_button: Button = child(BTN_START_PATH) as Button
	if start_button != null:
		start_button.text = App.language.text("main_btn_enter", {}, "进入示例")
