class_name ExampleScene
extends ComponentBase

const MAIN_SCENE_PATH := "res://scenes/main_scene.tscn"
const MVVM_SCENE_PATH := "res://scenes/example_mvvm_scene.tscn"
const SUB_SCENE_PATH := "res://scenes/example_sub_scene.tscn"
const PANEL_SCENE_PATH := "res://scenes/example_panel.tscn"
const ITEM_SCENE_PATH := "res://scenes/example_item.tscn"

const BTN_BACK_PATH := NodePath("RootVBox/TopBar/Margin/HBox/btn_back")
const LBL_TITLE_PATH := NodePath("RootVBox/TopBar/Margin/HBox/lbl_title")
const BTN_MVVM_PATH := NodePath("RootVBox/TopBar/Margin/HBox/btn_mvvm_scene")
const BTN_SUB_PATH := NodePath("RootVBox/TopBar/Margin/HBox/btn_sub_scene")
const LBL_STATUS_PATH := NodePath("RootVBox/StatusBar/Margin/lbl_status")
const LIST_PATH := NodePath("RootVBox/BodyPanel/Margin/Scroll/list")
const BTN_REFRESH_PATH := NodePath("RootVBox/BottomBar/Margin/HBox/btn_refresh")
const BTN_CREATE_PATH := NodePath("RootVBox/BottomBar/Margin/HBox/btn_create")
const BTN_TIPS_PATH := NodePath("RootVBox/BottomBar/Margin/HBox/btn_tips")
const BTN_LANG_PATH := NodePath("RootVBox/BottomBar/Margin/HBox/btn_lang")
const BTN_LOG_PATH := NodePath("RootVBox/BottomBar/Margin/HBox/btn_log")

var _refresh_version: int = 0
var _tips_index: int = 0


func _on_ready_after() -> void:
	bind_button_click(BTN_BACK_PATH, _on_back)
	bind_button_click(^"RootVBox/TopBar/Margin/HBox/btn_rooms", _on_rooms)
	bind_button_click(BTN_MVVM_PATH, _on_goto_mvvm)
	bind_button_click(BTN_SUB_PATH, _on_goto_sub)
	bind_button_click(BTN_REFRESH_PATH, refresh)
	bind_button_click(BTN_CREATE_PATH, _on_open_create_panel)
	bind_button_click(BTN_TIPS_PATH, _on_show_tips)
	bind_button_click(BTN_LANG_PATH, _on_toggle_lang)
	bind_button_click(BTN_LOG_PATH, _on_test_log)

	listen(ExampleEvents.ITEM_CREATED, _on_item_created)
	listen(FrameEvents.LANGUAGE_CHANGED, _refresh_lang_ui)

	_refresh_lang_ui()
	refresh()


func _on_back() -> void:
	await App.ui.switch_scene(MAIN_SCENE_PATH)


func _on_rooms() -> void:
	await App.ui.switch_scene("res://scenes/example_rooms.tscn")


func _on_goto_mvvm() -> void:
	await App.ui.switch_scene(MVVM_SCENE_PATH)


func _on_goto_sub() -> void:
	await App.ui.switch_scene(SUB_SCENE_PATH)


func _on_open_create_panel() -> void:
	await App.ui.open_panel(PANEL_SCENE_PATH)


func refresh() -> void:
	_refresh_version += 1
	var version: int = _refresh_version
	_clear_list()
	_set_status("正在异步加载本地示例列表...")

	for i: int in range(1, 4):
		await _add_item(
			"本地示例 %d" % i,
			"mock 数据（ResourceService.instantiate_scene_async 异步实例化）",
			version
		)
		if not is_instance_valid(self) or version != _refresh_version:
			return

	if is_instance_valid(self) and version == _refresh_version:
		var lang_code: String = App.language.current_language
		_set_status("当前展示本地 mock 数据 (3 项) | 语言: %s" % lang_code)


func _clear_list() -> void:
	var list_node: Node = child(LIST_PATH)
	if not is_instance_valid(list_node):
		return
	for item_child: Node in list_node.get_children():
		list_node.remove_child(item_child)
		item_child.queue_free()


func _add_item(title: String, desc: String, expected_version: int = -1) -> void:
	var item_node: Node = await App.resource.instantiate_scene_async(ITEM_SCENE_PATH)
	if item_node == null:
		return
	if not is_instance_valid(self):
		item_node.queue_free()
		return
	if expected_version >= 0 and expected_version != _refresh_version:
		item_node.queue_free()
		return
	var list_node: Node = child(LIST_PATH)
	if not is_instance_valid(list_node):
		item_node.queue_free()
		return
	var item: ExampleItem = item_node as ExampleItem
	if item != null:
		item.set_data(title, desc)
	list_node.add_child(item_node)


func _on_item_created(item_name: String) -> void:
	_add_item(item_name, "由弹窗通过 EventBus 创建")
	_set_status("收到 EventBus 事件：新增「%s」" % item_name)


func _on_show_tips() -> void:
	var idx: int = _tips_index % 3
	_tips_index += 1
	var pos: StringName = FrameEvents.TIPS_TOP
	var label_text: String = "顶部提示 (TOP)"
	var bg_color: Color = Color(0.16, 0.50, 0.73, 0.92)
	if idx == 1:
		pos = FrameEvents.TIPS_CENTER
		label_text = "居中提示 (CENTER)"
		bg_color = Color(0.15, 0.68, 0.38, 0.92)
	elif idx == 2:
		pos = FrameEvents.TIPS_BOTTOM
		label_text = "底部提示 (BOTTOM)"
		bg_color = Color(0.75, 0.22, 0.17, 0.92)
	App.ui.show_tips(label_text, 1.2, pos, bg_color)
	_set_status("已触发 UIService.show_tips：%s" % label_text)


func _on_toggle_lang() -> void:
	var next_lang: String = "zh" if App.language.current_language == "en" else "en"
	App.language.change_language(next_lang)
	if not is_instance_valid(self):
		return
	var lang_name: String = App.language.text("example_lang_name", {}, next_lang)
	App.ui.show_tips("当前语言: %s" % lang_name)


func _refresh_lang_ui(_lang: String = "") -> void:
	if not is_instance_valid(self):
		return
	var title: String = App.language.text("example_title", {}, "CCF 框架示例 - 列表与通信")
	var lang_name: String = App.language.text("example_lang_name", {}, App.language.current_language)
	var title_label: Label = child(LBL_TITLE_PATH) as Label
	if title_label != null:
		title_label.text = title
	_set_status("当前语言: %s（支持 LanguageService.change_language 动态切换）" % lang_name)


func _on_test_log() -> void:
	App.log.info("ExampleScene 测试 info 日志", {"time": TimeUtil.now_seconds()})
	App.log.warn("ExampleScene 测试 warn 日志")
	App.log.error("ExampleScene 测试 error 日志（仅用于演示输出格式）")
	App.ui.show_tips("已输出 info / warn / error 日志，请查看控制台")
	_set_status("已通过 LogService 输出 3 级日志到控制台")


func _set_status(text: String) -> void:
	if not is_instance_valid(self):
		return
	var status_label: Label = child(LBL_STATUS_PATH) as Label
	if status_label != null:
		status_label.text = text
