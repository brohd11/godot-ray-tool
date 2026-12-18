extends RayToolBase

const EditorIcons = RTClasses.EditorIcons

var mm_container:FoldContainer
var mm_set_node_container:SetNodeContainer
var mm_node:MultiMeshInstance3D

var _mouse_pressed:=false
var _old_transforms:Array = []
var _new_transforms:Array = []


func get_tool_name():
	return "MultiMesh"

func get_tool_icon():
	return EditorIcons.get_icon_white("MultiMeshInstance3D")

## Paints the MultiMesh's own mesh, so Current Assets is unused (and no asset is required).
func _uses_current_assets() -> bool:
	return false

func get_gui_elements():
	mm_container = FoldContainer.new()
	mm_container.set_title("MultiMesh")
	mm_container.set_icon(get_tool_icon())
	
	
	mm_set_node_container = SetNodeContainer.new()
	mm_set_node_container.node_type = "MultiMeshInstance3D"
	mm_set_node_container.node_set.connect(_on_mm_node_set)
	mm_container.add_content(mm_set_node_container)
	
	#var mm_node_hbox = HBoxContainer.new()
	#var set_mm_button:Button = PluginButton.new("MultiMeshInstance3D", _set_multi_mesh_node).get_button()
	#mm_node_hbox.add_child(set_mm_button)
	#var mm_label = Label.new()
	#mm_label.text = "Set MultiMesh Node"
	#mm_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	#mm_node_hbox.add_child(mm_label)
	#mm_container.add_content(mm_node_hbox)
	
	var elements = [mm_container]
	return elements

func _on_mm_node_set(node):
	mm_node = node
	_clear_selection()

## Setting the node leaves it selected, and its AABB gizmo grows to cover the whole painted area.
func _clear_selection():
	EditorInterface.get_selection().clear()

func _mm_node_valid() -> bool:
	if not is_instance_valid(mm_node) or not is_instance_valid(mm_node.multimesh):
		printerr("MultiMesh node not set, or it has no MultiMesh. Must set first.")
		return false
	return true

#func _set_multi_mesh_node():
	#var node = UtilsLocal.get_single_sel_node()
	#print(node)
	#if is_instance_valid(node):
		#if node is MultiMeshInstance3D:
			#mm_node = node
		#else:
			#printerr("Must be MultiMeshInstance3D")

func _init_callback():
	asset_preview_cursor = false

#func draw_cursor():
	#
	#var last_raycast_result = _get_last_raycast_result()
	#if last_raycast_result == null:
		#remove_cursor()
		#return
	#
	#asset_preview_cursor = false
	#super()
	#print("DRAW MM")
	#return
	#
	#_change_cursor_instance(_get_selected_asset())
	#var final_transform = _get_raycast_transform(false)
	#cursor_instance.transform = final_transform
	#var scene_root = EditorInterface.get_edited_scene_root()
	#if not cursor_instance.get_parent() == scene_root:
		#if cursor_instance.get_parent() == null:
			#scene_root.add_child(cursor_instance)
		#else:
			#cursor_instance.reparent(scene_root)
	#
	#cursor_draw.emit(last_raycast_result)
#
#func remove_cursor(free_instance:=false):
	#return
	#if not is_instance_valid(cursor_instance):
		#return
	#if cursor_instance.is_inside_tree():
		#cursor_instance.get_parent().remove_child(cursor_instance)
	#if free_instance:
		#cursor_instance.queue_free()
#
#func _change_cursor_instance(new_scene_path:String):
	#return
	#if is_instance_valid(cursor_instance):
		#if UtilR.Objects.UObject.get_object_file_path(cursor_instance) == new_scene_path:
			#return
		#cursor_instance.queue_free()
	#
	#_instance_cursor()
	#var preview_material = UtilsLocal.get_preview_material()
	#var meshes = UtilR.UNode.get_all_nodes_of_type(cursor_instance, MeshInstance3D)
	#for m:MeshInstance3D in meshes:
		#m.set_surface_override_material(0, preview_material)
	#var colliders = UtilR.UNode.get_all_nodes_of_type(cursor_instance, CollisionShape3D)
	#for c:CollisionShape3D in colliders:
		#c.disabled = true
		#c.hide()
#
#func _instance_cursor():
	#return
	#cursor_instance = UtilsLocal.instance_file(_get_selected_asset())



#func handle_key_input(event:InputEvent) -> EventType:
	#if not event is InputEventKey or not event.is_pressed():
		#return EventType.NONE
	#
	#if event.keycode == KEY_ESCAPE:
		#return EventType.DISABLE_TOOL
	#var event_text = event.as_text_keycode()
	#if event_text in SSPKeys.TEXT_KEYCODES:
		#return EventType.CUSTOM
	#return EventType.NONE
#
#
#func intercept_handled_event(event_type:EventType, event:InputEvent, _viewport:Viewport):
	#if event_type == EventType.DISABLE_TOOL:
		#remove_preview()
		#enable(false)
	#elif event_type == EventType.LMB_PRESSED:
		#_on_lmb_pressed()
	#elif event_type == EventType.LMB_PRESSED_CTRL:
		#_on_lmb_ctrl_pressed()
	#elif event_type == EventType.LMB_RELEASED:
		#_on_lmb_released()
	#elif event_type == EventType.LMB_RELEASED_CTRL:
		#_on_lmb_ctrl_released()
	#elif event_type == EventType.WHEEL_UP_CTRL:
		#ssp_event.emit(RTEvent.PLANE_OFFSET_INCREASE)
	#elif event_type == EventType.WHEEL_DOWN_CTRL:
		#ssp_event.emit(RTEvent.PLANE_OFFSET_DECREASE)
	#elif event_type == EventType.CUSTOM:
		#if not event is InputEventKey:
			#return
		#print("CUSTOM: ", event.as_text_keycode())
		#var event_as_text = event.as_text_keycode()
		#if event_as_text == SSPKeys.E:
			#ssp_event.emit(RTEvent.ROTATION_LEFT)
		#elif event_as_text == SSPKeys.Q:
			#ssp_event.emit(RTEvent.ROTATION_RIGHT)
		#elif event_as_text == SSPKeys.E_SHIFT:
			#ssp_event.emit(RTEvent.SCALE_UP)
		#elif event_as_text == SSPKeys.Q_SHIFT:
			#ssp_event.emit(RTEvent.SCALE_DOWN)


func _on_lmb_pressed():
	if not _mm_node_valid(): return
	_clear_selection()
	var multimesh = mm_node.multimesh as MultiMesh
	
	var ins_count = multimesh.instance_count
	var transforms = []
	for i in range(multimesh.instance_count):
		transforms.append(multimesh.get_instance_transform(i))
	
	_old_transforms = transforms.duplicate()
	
	if multimesh.use_custom_data == false or multimesh.transform_format != MultiMesh.TRANSFORM_3D:
		multimesh.instance_count = 0
		multimesh.use_custom_data = true
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.instance_count = ins_count
	
	_mouse_pressed = true
	while _mouse_pressed:
		var new_transform = _get_raycast_transform(true)
		if new_transform != null and is_position_valid(new_transform.origin, transforms, 0.1):
			transforms.append(new_transform)
			multimesh.instance_count += 1
			for i in range(transforms.size()):
				multimesh.set_instance_transform(i, transforms[i])
		
		await mm_node.get_tree().process_frame
	
	_new_transforms = transforms.duplicate()
	_commit_action(_old_transforms, _new_transforms)
	_old_transforms = []
	_new_transforms = []

func _on_lmb_released():
	_mouse_pressed = false

func _on_lmb_ctrl_pressed():
	pass



func _set_transforms(multimesh_node:MultiMeshInstance3D, transforms:Array):
	multimesh_node.multimesh.instance_count = transforms.size()
	for i in range(transforms.size()):
		multimesh_node.multimesh.set_instance_transform(i, transforms[i])


func _commit_action(old_transforms:Array, new_transforms:Array) -> void:
	var undo_redo = EditorInterface.get_editor_undo_redo()
	undo_redo.create_action("Add MultiMesh Instances", UndoRedo.MergeMode.MERGE_DISABLE, mm_node)
	undo_redo.add_do_method(self, &"_set_transforms",mm_node, new_transforms)
	undo_redo.add_undo_method(self, &"_set_transforms",mm_node, old_transforms)
	undo_redo.commit_action(false)


func is_position_valid(new_pos: Vector3, existing_transforms: Array, min_spacing: float) -> bool:
	var min_spacing_sq = min_spacing * min_spacing
	# Loop through all existing items
	# For 2000 items, this loop takes microseconds.
	for t in existing_transforms:
		# Check squared distance (Very fast)
		if new_pos.distance_squared_to(t.origin) < min_spacing_sq:
			return false # Too close!
			
	return true

func get_pushed_position(new_pos: Vector3, existing_transforms: Array, push_radius: float) -> Vector3:
	var push_radius_sq = push_radius * push_radius
	var push_vector = Vector3.ZERO
	var neighbors_found = 0
	
	for t in existing_transforms:
		var dist_sq = new_pos.distance_squared_to(t.origin)
		
		if dist_sq < push_radius_sq:
			# Calculate direction AWAY from the neighbor
			var dir = new_pos - t.origin
			
			# The closer they are, the harder we push
			# (Avoid division by zero)
			var force = 1.0 - (dist_sq / push_radius_sq)
			
			push_vector += dir.normalized() * force * push_radius
			neighbors_found += 1
	
	if neighbors_found > 0:
		# Apply the push
		return new_pos + (push_vector / neighbors_found)
	
	return new_pos



#func erase_node(_viewport:Viewport) -> void:
	#var node_to_delete = _visual_instance_raycast(cursor_instance, [scene_target])
	#if is_instance_valid(node_to_delete):
		#var scene_root = EditorInterface.get_edited_scene_root()
		#var parent = node_to_delete.get_parent()
		#var undo_redo = EditorInterface.get_editor_undo_redo()
		#undo_redo.create_action("Erase node", UndoRedo.MERGE_DISABLE, scene_root)
		#undo_redo.add_do_method(parent, &"remove_child", node_to_delete)
		#undo_redo.add_undo_method(parent, &"add_child", node_to_delete)
		#undo_redo.add_undo_property(node_to_delete, &"owner", scene_root)
		#undo_redo.add_undo_reference(node_to_delete)
		#undo_redo.commit_action()
