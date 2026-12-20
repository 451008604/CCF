class_name HallTable
extends PanelContainer

var room: Dictionary = {}
var _join_callback: Callable

func setup(room_data: Dictionary, join_callback: Callable) -> void:
	room = room_data.duplicate(true)
	_join_callback = join_callback
	_build()

func _build() -> void:
	custom_minimum_size = Vector2(0, 78)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.12, 0.20, 0.94)
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_left = 10
	style.corner_radius_bottom_right = 10
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	add_child(row)
	var name_label := Label.new()
	name_label.text = str(room.get("name", ""))
	name_label.custom_minimum_size = Vector2(220, 0)
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 20)
	row.add_child(name_label)
	var room_id := Label.new()
	room_id.text = "%s  ·  %s/%s" % [room.get("room_id", ""), room.get("people", 0), room.get("max_people", 4)]
	room_id.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room_id.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	room_id.add_theme_color_override("font_color", Color(0.68, 0.73, 0.82))
	row.add_child(room_id)
	var join_button := Button.new()
	join_button.text = App.language.text("join_room", "进入房间")
	join_button.custom_minimum_size = Vector2(120, 42)
	join_button.pressed.connect(_on_join_pressed)
	row.add_child(join_button)

func _on_join_pressed() -> void:
	if _join_callback.is_valid():
		_join_callback.call(room)
