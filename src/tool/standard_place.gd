@tool
extends RayToolBase

var scene_target:Node

var scene_target_button:Button
var scene_target_label:Label

func _init_callback():
	asset_preview_cursor = true

func get_tool_icon():
	return EditorInterface.get_editor_theme().get_icon("Node", "EditorIcons")

func get_gui_elements():
	var container = FoldContainer.new()
	container.set_title("Standard Place")
	container.set_icon(EditorInterface.get_editor_theme().get_icon("ToolSelect", "EditorIcons"))
	var hbox = HBoxContainer.new()
	scene_target_button = PluginButton.new("Node", _on_set_scene_target_pressed, "Set scene target for placement.").get_button()
	hbox.add_child(scene_target_button)
	scene_target_label = Label.new()
	if is_instance_valid(scene_target):
		_set_scene_target_node(scene_target)
	else:
		scene_target_label.text = "Set Scene Target"
	scene_target_label.mouse_filter = Control.MOUSE_FILTER_PASS
	scene_target_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(scene_target_label)
	container.add_content(hbox)
	return [container]

func _on_set_scene_target_pressed():
	var sel_node = UtilsLocal.get_single_sel_node()
	_set_scene_target_node(sel_node)


func _set_scene_target_node(node):
	scene_target = node
	_reset_label()
	var node_path = UtilsLocal.get_scene_node_path(node)
	if is_instance_valid(node) and not node_path.is_empty():
		scene_target_label.text = node.name
		scene_target_label.tooltip_text = node_path
		var node_class = node.get_class()
		if EditorInterface.get_editor_theme().has_icon(node_class, "EditorIcons"):
			scene_target_button.icon = EditorInterface.get_editor_theme().get_icon(node_class, "EditorIcons")
		else:
			scene_target_button.icon = EditorInterface.get_editor_theme().get_icon("Node", "EditorIcons")

func _check_current_node_path():
	return UtilsLocal.scene_has_node_path(scene_target_label.tooltip_text)

func _reset_label():
	scene_target_label.text = "null"
	scene_target_label.tooltip_text = "No node set."
	scene_target_button.icon = EditorInterface.get_editor_theme().get_icon("Node", "EditorIcons")

func get_overlay():
	return RTClasses.ToolBelt


func get_state() -> Dictionary:
	var state = {}
	var scene_target_scene_path = UtilsLocal.get_scene_node_path(scene_target)
	if not scene_target_scene_path.is_empty():
		state[State.SCENE_TARGET] = scene_target_scene_path
	
	return state

func set_state(state:Dictionary):
	var node_path = state.get(State.SCENE_TARGET, "")
	if not node_path.is_empty():
		var node = UtilsLocal.get_node_by_path(node_path)
		if is_instance_valid(node):
			_set_scene_target_node.call_deferred(node)

func scene_changed(_new_root):
	if not _check_current_node_path():
		_reset_label()

func _on_lmb_pressed():
	if not _scene_target_valid(): return
	var last_raycast = _get_last_raycast_result()
	if last_raycast == null:
		return
	var transform = _get_raycast_transform(true)
	place_node(selected_asset, transform)
	rt_event.emit(RTEvent.NEXT_ASSET)

func _on_lmb_ctrl_pressed():
	if not _scene_target_valid(): return
	erase_node(EditorRaycast3D.get_current_viewport())


func place_node(file_path: String, transform: Transform3D) -> void:
	var instance = UtilsLocal.instance_file(file_path)
	if not is_instance_valid(instance):
		#printerr()
		return
	#print(selected_asset, scene_target)
	
	var unique_name = ALibRuntime.Utils.UName.incremental_name_check_in_nodes(instance.name, scene_target)
	if is_instance_valid(instance):
		var scene_root = EditorInterface.get_edited_scene_root()
		var undo_redo = EditorInterface.get_editor_undo_redo()
		undo_redo.create_action("Place Node", UndoRedo.MergeMode.MERGE_DISABLE, scene_root)
		undo_redo.add_do_method(scene_target, &"add_child", instance)
		undo_redo.add_do_property(instance, &"owner", scene_root)
		undo_redo.add_do_reference(instance)
		undo_redo.add_undo_method(scene_target, &"remove_child", instance)
		undo_redo.commit_action()
		
		instance.name = unique_name
		instance.global_transform = transform


func erase_node(viewport:Viewport) -> void:
	var node_to_delete = _visual_instance_raycast(cursor_instance, [scene_target])
	if is_instance_valid(node_to_delete):
		var scene_root = EditorInterface.get_edited_scene_root()
		var parent = node_to_delete.get_parent()
		var undo_redo = EditorInterface.get_editor_undo_redo()
		undo_redo.create_action("Erase node", UndoRedo.MERGE_DISABLE, scene_root)
		undo_redo.add_do_method(parent, &"remove_child", node_to_delete)
		undo_redo.add_undo_method(parent, &"add_child", node_to_delete)
		undo_redo.add_undo_property(node_to_delete, &"owner", scene_root)
		undo_redo.add_undo_reference(node_to_delete)
		undo_redo.commit_action()

func _scene_target_valid() -> bool:
	if not is_instance_valid(scene_target):
		print("Scene target not set. Must set first.")
		return false
	return true

class State:
	const SCENE_TARGET = &"standard_place.state.scene_target"
