@tool
extends RayToolBase

var scene_target_container:SetNodeContainer

var scene_target:Node

func _init_callback():
	asset_preview_cursor = true

func get_tool_icon():
	return EditorInterface.get_editor_theme().get_icon("Node", "EditorIcons")

func get_gui_elements():
	var container = FoldContainer.new()
	container.set_title("Standard Place")
	container.set_icon(EditorInterface.get_editor_theme().get_icon("ToolSelect", "EditorIcons"))
	
	scene_target_container = SetNodeContainer.new()
	scene_target_container.node_set.connect(_on_scene_target_set)
	scene_target_container.set_current_node_icon = true
	container.add_content(scene_target_container)
	
	if is_instance_valid(scene_target):
		scene_target_container.set_node.call_deferred(scene_target)
	
	return [container]


func get_overlay():
	return RTClasses.ToolBelt

func use_standard_cursor():
	return false

func _on_scene_target_set(node):
	scene_target = node


func get_state() -> Dictionary:
	var state = {}
	if not is_instance_valid(scene_target): # freed when its scene closes
		return state
	var scene_target_scene_path = UtilsLocal.get_scene_node_path(scene_target)
	if not scene_target_scene_path.is_empty():
		state[State.SCENE_TARGET] = scene_target_scene_path
	
	return state

func set_state(state:Dictionary):
	var node_path = state.get(State.SCENE_TARGET, "")
	if not node_path.is_empty():
		var node = UtilsLocal.get_node_by_path(node_path)
		if is_instance_valid(node):
			scene_target = node
			if is_instance_valid(scene_target_container):
				scene_target_container.set_node.call_deferred(node)

func scene_changed(_new_root):
	if not is_instance_valid(scene_target_container): return
	if not scene_target_container.scene_has_current_node_path():
		scene_target_container.reset()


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
	
	var unique_name = UtilR.Strings.UName.incremental_name_check_in_nodes(instance.name, scene_target)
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


func erase_node(_viewport:Viewport) -> void:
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
		printerr("Scene target not set. Must set first.")
		return false
	return true

class State:
	const SCENE_TARGET = &"standard_place.state.scene_target"
