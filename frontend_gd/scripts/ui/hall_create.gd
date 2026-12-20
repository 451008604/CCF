class_name HallCreate
extends PanelContainer

signal create_requested(room_name: String, max_people: int)
signal canceled

var _name_edit: LineEdit
var _people_spin: SpinBox

func _ready() -> void:
	custom_minimum_size = Vector2(480, 300)
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -240.0
	offset_top = -150.0
	offset_right = 240.0
	offset_bottom = 150.0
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
	title.text = App.language.text("create_room", "创建房间")
	title.add_theme_font_size_override("font_size", 24)
	column.add_child(title)
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = App.language.text("room_name_placeholder", "房间名称")
	column.add_child(_name_edit)
	_people_spin = SpinBox.new()
	_people_spin.min_value = 2
	_people_spin.max_value = 8
	_people_spin.step = 1
	_people_spin.value = 4
	_people_spin.prefix = App.language.text("players_prefix", "人数 ")
	column.add_child(_people_spin)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 12)
	column.add_child(actions)
	var cancel_button := Button.new()
	cancel_button.text = App.language.text("cancel", "取消")
	cancel_button.pressed.connect(_on_cancel)
	actions.add_child(cancel_button)
	var confirm_button := Button.new()
	confirm_button.text = App.language.text("confirm", "确定")
	confirm_button.pressed.connect(_on_confirm)
	actions.add_child(confirm_button)

func _on_confirm() -> void:
	var room_name := _name_edit.text.strip_edges()
	if room_name.is_empty():
		room_name = App.language.text("default_room_name", "我的房间")
	create_requested.emit(room_name, int(_people_spin.value))
	queue_free()

func _on_cancel() -> void:
	canceled.emit()
	queue_free()
