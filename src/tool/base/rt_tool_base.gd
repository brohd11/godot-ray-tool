class_name RayToolBase
extends "res://addons/_lib/editor_raycast/src/component/tool_3D.gd"

const RTClasses = preload("res://addons/ray_tool/src/classes.gd")
const RayTool = RTClasses.RayTool
const UtilsLocal = RTClasses.UtilsLocal

const FoldContainer = RTClasses.FoldContainer
const PluginButton = RTClasses.PluginButton
const VectorContainer = RTClasses.VectorContainer
const Vector3Container = RTClasses.Vector3Container
const SetNodeContainer = RTClasses.SetNodeContainer

const RTEvent = RayTool.RTEvent

var asset_preview_cursor:= false

var cursor_instance:Node3D
var _cursor_asset_path:String ## asset the cursor was built from (wrapped meshes have no scene_file_path)

var selected_asset:String
var current_assets:Array

var _settings:Dictionary

signal rt_event(event:RTEvent)
signal cursor_draw(raycast:Dictionary)

## do not overide this function, instead use '_init_callback'
func _init() -> void:
	_ssp_register()
	_init_callback()

func _ssp_register():
	var instance = RayTool.instance
	if not is_instance_valid(instance):
		printerr("RayTool instance not valid, not adding to tools.")
		return false
	RayTool.register_tool(self, get_script().resource_path)
	rt_event.connect(instance._on_rt_event)
	_register_self()
	return true

func _init_callback():
	pass

func use_standard_cursor():
	return true

## Whether the tool needs a selected asset to run (checked when reactivating with Space).
func requires_asset() -> bool:
	return _uses_current_assets()

#region Built-in dock sections (override to hide ones the tool ignores)
func _uses_raycast() -> bool: return true
func _uses_plane() -> bool: return true
func _uses_terrain_3d() -> bool: return true
func _uses_cursor() -> bool: return use_standard_cursor()
func _uses_grid() -> bool: return true
func _uses_transform() -> bool: return true
func _uses_randomize() -> bool: return true
func _uses_current_assets() -> bool: return true
#endregion


func get_tool_name():
	return ""

func get_tool_icon():
	return

func get_gui_elements():
	return

func get_overlay():
	return

func _get_preview_instance():
	return cursor_instance

func _get_selected_asset():
	return selected_asset

func _get_current_assets():
	return current_assets

func _get_setting(setting_name:StringName):
	return _settings.get(setting_name)

func scene_changed(new_root):
	pass

func get_state() -> Dictionary:
	return {}

func set_state(_state:Dictionary):
	return

func get_persistent_data():
	return

func set_persistent_data(data:Dictionary):
	pass

func refresh_cursor():
	EditorRaycast3D.get_last_raycast_refreshed()
	draw_cursor()

func draw_cursor():
	var last_raycast_result = _get_last_raycast_result()
	if last_raycast_result == null:
		remove_cursor()
		return
	if asset_preview_cursor:
		_draw_asset_preview_cursor()
	else:
		_draw_custom_cursor()
	
	cursor_draw.emit(last_raycast_result)

func _draw_asset_preview_cursor():
	_change_asset_preview_instance(_get_selected_asset())
	if not is_instance_valid(cursor_instance):
		remove_cursor()
		return
	var final_transform = _get_raycast_transform(false)
	cursor_instance.transform = final_transform
	var scene_root = EditorInterface.get_edited_scene_root()
	if not cursor_instance.get_parent() == scene_root:
		if cursor_instance.get_parent() == null:
			scene_root.add_child(cursor_instance)
		else:
			cursor_instance.reparent(scene_root)

func _draw_custom_cursor():
	pass

func remove_cursor(free_instance:=false):
	if not is_instance_valid(cursor_instance):
		return
	if cursor_instance.is_inside_tree():
		cursor_instance.get_parent().remove_child(cursor_instance)
	if free_instance:
		cursor_instance.queue_free()
		cursor_instance = null
		_cursor_asset_path = ""

func _change_asset_preview_instance(new_scene_path:String):
	if asset_preview_cursor:
		if new_scene_path == _cursor_asset_path:
			return # same asset; a failed instance stays null instead of retrying each frame
		if is_instance_valid(cursor_instance):
			cursor_instance.queue_free()

		_cursor_asset_path = new_scene_path
		cursor_instance = UtilsLocal.instance_file(new_scene_path)
		if not is_instance_valid(cursor_instance):
			cursor_instance = null
			return
		var preview_material = UtilsLocal.get_preview_material()
		var meshes = UtilR.UNode.get_all_nodes_of_type(cursor_instance, MeshInstance3D)
		for m:MeshInstance3D in meshes:
			for i in range(m.get_surface_override_material_count()):
				m.set_surface_override_material(i, preview_material)
		var colliders = UtilR.UNode.get_all_nodes_of_type(cursor_instance, CollisionShape3D)
		for c:CollisionShape3D in colliders:
			c.disabled = true
			c.hide()


func handle_key_input(event:InputEvent) -> EventType:
	if not event is InputEventKey or not event.is_pressed():
		return EventType.NONE
	
	if event.keycode == KEY_ESCAPE:
		return EventType.DISABLE_TOOL
	var event_text = event.as_text_keycode()
	if event_text in RTKeys.TEXT_KEYCODES:
		return EventType.CUSTOM
	return EventType.NONE


func intercept_handled_event(event_type:EventType, event:InputEvent, _viewport:Viewport):
	if event_type == EventType.DISABLE_TOOL:
		remove_cursor()
		enable(false)
		rt_event.emit(RTEvent.DISABLE)
	elif event_type == EventType.LMB_PRESSED:
		_on_lmb_pressed()
	elif event_type == EventType.LMB_PRESSED_CTRL:
		_on_lmb_ctrl_pressed()
	elif event_type == EventType.LMB_RELEASED:
		_on_lmb_released()
	elif event_type == EventType.LMB_RELEASED_CTRL:
		_on_lmb_ctrl_released()
	elif event_type == EventType.WHEEL_UP_CTRL:
		rt_event.emit(RTEvent.PLANE_OFFSET_INCREASE)
	elif event_type == EventType.WHEEL_DOWN_CTRL:
		rt_event.emit(RTEvent.PLANE_OFFSET_DECREASE)
	elif event_type == EventType.CUSTOM:
		if not event is InputEventKey:
			return
		#print("CUSTOM: ", event.as_text_keycode())
		var event_as_text = event.as_text_keycode()
		if event_as_text == RTKeys.E:
			rt_event.emit(RTEvent.ROTATION_LEFT)
		elif event_as_text == RTKeys.Q:
			rt_event.emit(RTEvent.ROTATION_RIGHT)
		elif event_as_text == RTKeys.E_SHIFT:
			rt_event.emit(RTEvent.SCALE_UP)
		elif event_as_text == RTKeys.Q_SHIFT:
			rt_event.emit(RTEvent.SCALE_DOWN)


func _on_lmb_pressed():
	pass

func _on_lmb_ctrl_pressed():
	pass

func _on_lmb_released():
	pass

func _on_lmb_ctrl_released():
	pass

func _clean_up():
	if is_instance_valid(cursor_instance):
		cursor_instance.queue_free()
	cursor_instance = null
	_cursor_asset_path = ""



class RTKeys:
	const Q = "Q"
	const Q_SHIFT = "Shift+Q"
	const E = "E"
	const E_SHIFT = "Shift+E"
	const TEXT_KEYCODES = [Q, E, E_SHIFT, Q_SHIFT]
