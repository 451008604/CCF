class_name UIService
extends RefCounted

var root: Control
var background: Control
var scene_layer: Control
var menu_layer: Control
var panel_layer: Control
var tips_layer: Control
var top_layer: Control
var loading_panel: Control
var current_scene: Node

func initialize(root_node: Control) -> void:
	if root:
		return
	root = root_node
	background = root.get_node_or_null("Background")
	scene_layer = root.get_node_or_null("SceneLayer")
	menu_layer = root.get_node_or_null("MenuLayer")
	panel_layer = root.get_node_or_null("PanelLayer")
	tips_layer = root.get_node_or_null("TipsLayer")
	top_layer = root.get_node_or_null("TopLayer")
	loading_panel = root.get_node_or_null("LoadingPanel")

func switch_scene(scene_path: String) -> Node:
	if scene_layer == null:
		App.log.error("UI 尚未初始化")
		return null
	if panel_layer:
		for child_node in panel_layer.get_children():
			child_node.queue_free()
	if current_scene:
		current_scene.queue_free()
		current_scene = null
	var packed_scene := App.resource.load_scene(scene_path)
	if packed_scene == null:
		return null
	current_scene = packed_scene.instantiate()
	scene_layer.add_child(current_scene)
	return current_scene

func open_node(panel: Node) -> Node:
	if panel_layer == null or panel == null:
		return null
	panel_layer.add_child(panel)
	return panel

func open_panel(scene_path: String) -> Node:
	var packed_scene := App.resource.load_scene(scene_path)
	if packed_scene == null:
		return null
	return open_node(packed_scene.instantiate())

func close_panel(panel: Node) -> void:
	if is_instance_valid(panel):
		panel.queue_free()

func show_tips(message: String, duration := 1.5, gravity := "center") -> void:
	if message.is_empty() or tips_layer == null:
		return
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(360, 64)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.10, 0.16, 0.94)
	style.corner_radius_top_left = 12
	style.corner_radius_top_right = 12
	style.corner_radius_bottom_left = 12
	style.corner_radius_bottom_right = 12
	style.content_margin_left = 20
	style.content_margin_right = 20
	panel.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.text = message
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(label)
	tips_layer.add_child(panel)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -180.0
	panel.offset_top = -32.0
	panel.offset_right = 180.0
	panel.offset_bottom = 32.0
	var offset := Vector2.ZERO
	if gravity == "top":
		offset.y = -220.0
	elif gravity == "bottom":
		offset.y = 220.0
	panel.position += offset
	var tween := panel.create_tween()
	tween.tween_interval(duration)
	tween.tween_property(panel, "modulate:a", 0.0, 0.35)
	tween.tween_callback(panel.queue_free)

func set_loading_progress(progress: float) -> void:
	if loading_panel and loading_panel.has_method("set_progress"):
		loading_panel.set_progress(progress)
