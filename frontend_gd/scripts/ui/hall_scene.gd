class_name HallScene
extends Control

var _hall_manager: HallManager
var _room_list: VBoxContainer
var _status_label: Label
var _title_label: Label
var _user_label: Label
var _refresh_button: Button
var _create_button: Button
var _search_button: Button
var _language_button: Button
var _empty_hint: Label

func _ready() -> void:
	_build_ui()
	_hall_manager = HallManager.new()
	add_child(_hall_manager)
	_hall_manager.setup(_room_list, _status_label)
	App.event_bus.subscribe(FrameEvents.LANGUAGE_CHANGED, _on_language_changed)
	_refresh_text()

func _exit_tree() -> void:
	if App.event_bus:
		App.event_bus.unsubscribe(FrameEvents.LANGUAGE_CHANGED, _on_language_changed)

func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 30)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	margin.add_child(column)

	var header := PanelContainer.new()
	header.custom_minimum_size = Vector2(0, 76)
	header.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.11, 0.19, 0.96), 14))
	column.add_child(header)
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 14)
	header.add_child(header_row)
	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", 28)
	header_row.add_child(_title_label)
	var header_spacer := Control.new()
	header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(header_spacer)
	_user_label = Label.new()
	header_row.add_child(_user_label)
	_language_button = Button.new()
	_language_button.custom_minimum_size = Vector2(92, 40)
	_language_button.pressed.connect(_toggle_language)
	header_row.add_child(_language_button)

	var content := HBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 18)
	column.add_child(content)
	var menu_panel := PanelContainer.new()
	menu_panel.custom_minimum_size = Vector2(210, 0)
	menu_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.09, 0.15, 0.96), 14))
	content.add_child(menu_panel)
	var menu := VBoxContainer.new()
	menu.add_theme_constant_override("separation", 12)
	menu_panel.add_child(menu)
	_create_button = _make_action_button()
	_create_button.pressed.connect(_open_create)
	menu.add_child(_create_button)
	_search_button = _make_action_button()
	_search_button.pressed.connect(_open_search)
	menu.add_child(_search_button)
	_refresh_button = _make_action_button()
	_refresh_button.pressed.connect(_refresh_rooms)
	menu.add_child(_refresh_button)
	var menu_hint := Label.new()
	menu_hint.text = App.language.text("local_mode_hint", "本地演示模式\n网络通信暂未迁移")
	menu_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu_hint.add_theme_color_override("font_color", Color(0.6, 0.66, 0.76))
	menu_hint.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu.add_child(menu_hint)

	var list_panel := PanelContainer.new()
	list_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.08, 0.14, 0.96), 14))
	content.add_child(list_panel)
	var list_column := VBoxContainer.new()
	list_column.add_theme_constant_override("separation", 12)
	list_panel.add_child(list_column)
	var list_title := Label.new()
	list_title.text = App.language.text("room_list", "房间列表")
	list_title.add_theme_font_size_override("font_size", 22)
	list_column.add_child(list_title)
	_status_label = Label.new()
	_status_label.add_theme_color_override("font_color", Color(0.65, 0.7, 0.8))
	list_column.add_child(_status_label)
	var separator := HSeparator.new()
	list_column.add_child(separator)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_column.add_child(scroll)
	_room_list = VBoxContainer.new()
	_room_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_room_list.add_theme_constant_override("separation", 10)
	scroll.add_child(_room_list)

func _make_panel_style(color: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_left = radius
	style.corner_radius_bottom_right = radius
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 18
	style.content_margin_bottom = 18
	return style

func _make_action_button() -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 48)
	return button

func _refresh_text(_language_code := "") -> void:
	if not is_instance_valid(_title_label):
		return
	_title_label.text = App.language.text("hall_title", "游戏大厅")
	_user_label.text = App.language.text("welcome", "欢迎，玩家").replace("{name}", str(App.data.self_model.get("user_name", "玩家")))
	_language_button.text = App.language.text("switch_language", "English" if App.language.current_language == "zh" else "中文")
	_create_button.text = App.language.text("create_room", "创建房间")
	_search_button.text = App.language.text("search_room", "搜索房间")
	_refresh_button.text = App.language.text("refresh_rooms", "刷新房间")
	_hall_manager.refresh_rooms()

func _on_language_changed(_language_code := "") -> void:
	_refresh_text()

func _toggle_language() -> void:
	var next_language := "en" if App.language.current_language == "zh" else "zh"
	App.language.change_language(next_language)

func _refresh_rooms() -> void:
	if _hall_manager:
		_hall_manager.refresh_rooms()

func _open_create() -> void:
	var panel := HallCreate.new()
	panel.create_requested.connect(_hall_manager.create_room)
	App.ui.open_node(panel)

func _open_search() -> void:
	var panel := HallSearch.new()
	panel.search_requested.connect(_hall_manager.search_room)
	App.ui.open_node(panel)
