class_name HallItem
extends Label

# 用于需要单独展示房间字段的列表项，保留原 HallItem 组件的替换位置。
func set_item(text_value: String) -> void:
	text = text_value
