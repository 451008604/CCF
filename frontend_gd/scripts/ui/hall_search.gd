class_name HallSearch
extends PanelContainer

signal search_requested(room_id: String)
signal canceled

var _room_id_edit: LineEdit

func _ready() -> void:
	custom_minimum_size = Vector2(480, 220)
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -240.0
	offset_top = -110.0
	offset_right = 240.0
	offset_bottom = 110.0
	_build()

func _build() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.075, 0.09, 0.15, 0.98)
	style.corner_radius_top_left = 14
	style.corner_radius_top_right = 14
	style.corner_radius_bottom_left = 14
	style.corner_radius_bottom_right = 14
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.content_margin_top = 24
	style.content_margin_bottom = 24
	add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	add_child(column)
	var title := Label.new()
	title.text = App.language.text("search_room", "搜索房间")
	title.add_theme_font_size_override("font_size", 24)
	column.add_child(title)
	_room_id_edit = LineEdit.new()
	_room_id_edit.placeholder_text = App.language.text("room_id_placeholder", "请输入房间号")
	column.add_child(_room_id_edit)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 12)
	column.add_child(actions)
	var cancel_button := Button.new()
	cancel_button.text = App.language.text("cancel", "取消")
	cancel_button.pressed.connect(_on_cancel)
	actions.add_child(cancel_button)
	var confirm_button := Button.new()
	confirm_button.text = App.language.text("search", "搜索")
	confirm_button.pressed.connect(_on_confirm)
	actions.add_child(confirm_button)

func _on_confirm() -> void:
	search_requested.emit(_room_id_edit.text.strip_edges())
	queue_free()

func _on_cancel() -> void:
	canceled.emit()
	queue_free()
