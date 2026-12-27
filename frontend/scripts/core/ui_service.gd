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

var _scene_request_id: int = 0
var _ui_version: int = 0

func initialize(root_node: Control) -> void:
	if is_instance_valid(root):
		return
	if not is_instance_valid(root_node):
		if App.log:
			App.log.error("初始化场景根节点失败：节点无效")
		return
	_scene_request_id += 1
	_ui_version += 1
	root = root_node
	background = root.get_node_or_null("Background") as Control
	scene_layer = root.get_node_or_null("SceneLayer") as Control
	menu_layer = root.get_node_or_null("MenuLayer") as Control
	panel_layer = root.get_node_or_null("PanelLayer") as Control
	tips_layer = root.get_node_or_null("TipsLayer") as Control
	top_layer = root.get_node_or_null("TopLayer") as Control
	loading_panel = root.get_node_or_null("LoadingPanel") as Control
	_sync_panel_layer_mouse_filter()

func switch_scene(scene_path: String) -> Node:
	if not is_instance_valid(scene_layer):
		if App.log:
			App.log.error("UI 尚未初始化")
		return null
	_scene_request_id += 1
	_ui_version += 1
	var request_id: int = _scene_request_id
	var version: int = _ui_version
	var target_scene_layer: Control = scene_layer

	if is_instance_valid(panel_layer):
		for child_node: Node in panel_layer.get_children():
			panel_layer.remove_child(child_node)
			child_node.queue_free()
		panel_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var packed_scene: PackedScene = await App.resource.load_scene_async(scene_path, func(progress: float) -> void:
		if request_id != _scene_request_id or version != _ui_version:
			return
		if is_instance_valid(loading_panel) and loading_panel.visible:
			set_loading_progress(progress)
	)
	if request_id != _scene_request_id or version != _ui_version or not is_instance_valid(target_scene_layer) or target_scene_layer != scene_layer or packed_scene == null:
		return null

	if is_instance_valid(current_scene):
		if current_scene.get_parent() == target_scene_layer:
			target_scene_layer.remove_child(current_scene)
		current_scene.queue_free()
		current_scene = null

	var scene_node: Node = packed_scene.instantiate()
	target_scene_layer.add_child(scene_node)
	current_scene = scene_node
	return current_scene

func open_node(panel: Node) -> Node:
	if not is_instance_valid(panel_layer) or not is_instance_valid(panel):
		return null
	panel_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	if not panel.tree_exited.is_connected(_sync_panel_layer_mouse_filter):
		panel.tree_exited.connect(_sync_panel_layer_mouse_filter, CONNECT_ONE_SHOT)
	panel_layer.add_child(panel)
	return panel

func open_panel(scene_path: String) -> Node:
	if not is_instance_valid(panel_layer):
		if App.log:
			App.log.error("PanelLayer 尚未初始化")
		return null
	var version: int = _ui_version
	var target_panel_layer: Control = panel_layer
	var packed_scene: PackedScene = await App.resource.load_scene_async(scene_path)
	if version != _ui_version or not is_instance_valid(target_panel_layer) or target_panel_layer != panel_layer or packed_scene == null:
		return null
	return open_node(packed_scene.instantiate())

func close_panel(panel: Node) -> void:
	if is_instance_valid(panel):
		if is_instance_valid(panel_layer) and panel.get_parent() == panel_layer:
			panel_layer.remove_child(panel)
		panel.queue_free()
	_sync_panel_layer_mouse_filter()

func _sync_panel_layer_mouse_filter() -> void:
	if not is_instance_valid(panel_layer):
		return
	var active_count: int = 0
	for child_node: Node in panel_layer.get_children():
		if is_instance_valid(child_node) and not child_node.is_queued_for_deletion():
			active_count += 1
	panel_layer.mouse_filter = Control.MOUSE_FILTER_STOP if active_count > 0 else Control.MOUSE_FILTER_IGNORE

func set_background(texture_path: String) -> void:
	if texture_path.is_empty() or not is_instance_valid(background):
		return
	var version: int = _ui_version
	var target_bg: Control = background
	var resource: Resource = await App.resource.load_resource_async(texture_path)
	if version != _ui_version or not is_instance_valid(target_bg) or target_bg != background:
		return
	var tex: Texture2D = resource as Texture2D
	if tex == null:
		if App.log:
			App.log.error("背景资源不是有效贴图", texture_path)
		return
	if target_bg is TextureRect:
		(target_bg as TextureRect).texture = tex
		return
	var tex_rect: TextureRect = target_bg.get_node_or_null("Texture") as TextureRect
	if tex_rect == null:
		tex_rect = TextureRect.new()
		tex_rect.name = "Texture"
		tex_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		target_bg.add_child(tex_rect)
	tex_rect.texture = tex
	tex_rect.visible = true

func show_tips(message: String, duration: float = 1.5, gravity: StringName = FrameEvents.TIPS_CENTER, bg_color: Color = Color(0.08, 0.10, 0.16, 0.94)) -> void:
	if message.is_empty() or not is_instance_valid(tips_layer):
		return
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(360, 64)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = bg_color
	style.corner_radius_top_left = 12
	style.corner_radius_top_right = 12
	style.corner_radius_bottom_left = 12
	style.corner_radius_bottom_right = 12
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.text = message
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(label)
	tips_layer.add_child(panel)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	var y_offset: float = 0.0
	var gravity_key: String = str(gravity).to_lower()
	if gravity_key == str(FrameEvents.TIPS_TOP):
		y_offset = -220.0
	elif gravity_key == str(FrameEvents.TIPS_BOTTOM):
		y_offset = 220.0
	panel.offset_left = -180.0
	panel.offset_top = -32.0 + y_offset
	panel.offset_right = 180.0
	panel.offset_bottom = 32.0 + y_offset
	var tween: Tween = panel.create_tween()
	tween.tween_interval(duration)
	tween.tween_property(panel, "modulate:a", 0.0, 0.35)
	tween.tween_callback(panel.queue_free)

func set_loading_progress(progress: float) -> void:
	if is_instance_valid(loading_panel) and loading_panel.has_method("set_progress"):
		loading_panel.set_progress(progress)
