class_name ExampleItem
extends PanelContainer

const TITLE_PATH := NodePath("Margin/VBox/lbl_title")
const DESC_PATH := NodePath("Margin/VBox/lbl_desc")

var _title: String = ""
var _desc: String = ""


func _ready() -> void:
	_apply_text()


func set_data(title: String, desc: String) -> void:
	_title = title
	_desc = desc
	_apply_text()


func _apply_text() -> void:
	var title_label: Label = get_node_or_null(TITLE_PATH) as Label
	if title_label != null:
		title_label.text = _title
	var desc_label: Label = get_node_or_null(DESC_PATH) as Label
	if desc_label != null:
		desc_label.text = _desc
