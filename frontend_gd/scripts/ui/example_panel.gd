class_name ExamplePanel
extends ComponentBase

const EXAMPLE_SUB_SCENE_PATH := "res://scenes/example_sub_scene.tscn"
const BTN_CONFIRM_PATH := NodePath("Dialog/Margin/VBox/Buttons/btn_confirm")
const BTN_GOTO_SUB_PATH := NodePath("Dialog/Margin/VBox/Buttons/btn_goto_sub")


func _on_ready_after() -> void:
	# 根节点直接子节点 btn_close 由 ComponentBase._ready() 自动绑定关闭弹窗
	bind_button_click(BTN_CONFIRM_PATH, _on_confirm)
	bind_button_click(BTN_GOTO_SUB_PATH, _on_goto_sub_scene)


func _on_confirm() -> void:
	var suffix: int = Time.get_ticks_msec() % 10000
	App.event_bus.emit_event(ExampleEvents.ITEM_CREATED, ["本地示例 %d" % suffix])
	App.ui.close_panel(self)


func _on_goto_sub_scene() -> void:
	# 演示切换场景时 UIService 自动关闭当前弹窗层上的所有打开面板
	await App.ui.switch_scene(EXAMPLE_SUB_SCENE_PATH)
