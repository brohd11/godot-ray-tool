@tool
extends EditorPlugin

const UFile = ALibRuntime.Utils.UFile
const EditorRaycast3D = ALibEditor.Singletons.EditorRaycast3D
const Settings = EditorRaycast3D.Raycast.Settings

const RTClasses = preload("res://addons/ray_tool/src/classes.gd")
const Gui = RTClasses.Gui
const UtilsLocal = RTClasses.UtilsLocal

const GRID_MATERIAL = RTClasses.GRID_MATERIAL
const CONFIG_PATH = "user://addons/ray_tool/config.json"

const SEND_TO_RT_SIGNAL = &"rt_send_asset"
const SEND_TO_RT_INTERNAL = &"rt_send_asset_internal"

enum RTEvent{
	SCALE_UP,
	SCALE_DOWN,
	ROTATION_LEFT,
	ROTATION_RIGHT,
	PLANE_OFFSET_INCREASE,
	PLANE_OFFSET_DECREASE,
	DISABLE,
}

static func register_tool(tool_instance:RefCounted, tool_path:String):
	instance._register_tool(tool_instance, tool_path)

static func get_registered_tools():
	return instance._registered_tools

static var instance:RTClasses.RayTool


var _registered_tools:= {}

var dm_instance:DockManager.InstanceManager
var settings_helper:ALibRuntime.Settings.SettingHelperJson

var signal_enabled:bool = false
var tool_enabled:bool = false

var terrain_3D_node

var gui_instance:Gui
var _gui_update_queued:=false

var selected_asset:String
var current_assets = []

var current_tool


#^r working

#var grid_offset: Node3D
var grid: MeshInstance3D
var grid_mat:ShaderMaterial
var grid_display_enabled := true
var grid_size:= 1


var rotation_step:float = 15
var plane_offset_step:float = 0.25












func _get_plugin_name() -> String:
	return "RayTool"
func _get_plugin_icon() -> Texture2D:
	return EditorInterface.get_base_control().get_theme_icon("Object", &"EditorIcons")


func _enable_plugin() -> void:
	pass

func _disable_plugin() -> void:
	pass



func _enter_tree() -> void:
	instance = self
	_instance_tools()
	
	add_tool_menu_item(_get_plugin_name(), _instance_gui)
	
	settings_helper = ALibRuntime.Settings.SettingHelperSingleton.get_file_helper(CONFIG_PATH)
	settings_helper.convert_str_to_var = true
	settings_helper.set_save_to_file_on_change(false)
	settings_helper.settings_changed.connect(_on_settings_changed, 1)
	
	EditorGlobalSignals.subscribe(SEND_TO_RT_SIGNAL, _on_send_to_rt_external)
	EditorGlobalSignals.subscribe(SEND_TO_RT_INTERNAL, _on_send_to_rt_internal)
	
	dm_instance = DockManager.InstanceManager.new(self, true, true)
	
	scene_changed.connect(_on_scene_changed)
	scene_closed.connect(_on_scene_closed)
	#
	#
	#EditorInterface.get_selection().selection_changed.connect(_on_editor_selection_changed, 1)
	
	setup_grid_mesh()
	
	_on_settings_changed.call_deferred() #^ this is causing issues



func _exit_tree() -> void:
	remove_tool_menu_item(_get_plugin_name())
	
	settings_helper.save_to_file()
	_clean_up_tools()
	
	if is_instance_valid(dm_instance):
		dm_instance.clean_up()





func _instance_tools():
	RTClasses.Tools.StandardPlace.new()
	RTClasses.Tools.MultiMeshPlace.new()

func _clean_up_tools():
	for tool in _registered_tools.values():
		tool.clean_up()

func _register_tool(tool_instance:RefCounted, tool_path:String):
	_registered_tools[tool_path] = tool_instance
	tool_instance.cursor_draw.connect(_on_tool_cursor_drawn)

func _instance_gui():
	var dock_manager = dm_instance.new_freeable_dock_manager(Gui.new(), DockManager.Slot.DOCK_SLOT_LEFT_BR)
	if not is_instance_valid(dock_manager):
		return
	dock_manager.allow_scene_reload = true


func _update_gui():
	if _gui_update_queued:
		return
	_gui_update_queued = true
	if is_instance_valid(gui_instance):
		gui_instance.read_plugin_vars()
	_gui_update_queued = false



func _on_settings_changed():
	if grid.is_inside_tree():
		adjust_grid_position()
	EditorRaycast3D.set_raycast_settings(settings_helper.get_all_settings())


func _get_setting(setting_name:String, default=null):
	var val = settings_helper.get_setting(setting_name)
	if val == null:
		val = default
	return val

func _set_setting(setting_name:String, val):
	settings_helper.set_setting(setting_name,val)


func set_signal_enabled(state:bool):
	signal_enabled = state
	if state:
		pass
	else:
		set_tool_enabled(false)


func set_tool_enabled(state:bool):
	if not is_instance_valid(current_tool):
		tool_enabled = false
		_update_gui()
		return
	
	tool_enabled = true
	if state:
		_set_tool_refs()
		current_tool.set_as_current_tool()
		current_tool.enable(true)
	else:
		current_tool.enable(false)
		current_tool.remove_cursor()
	set_grid_visible(state)
	_update_gui()

func set_current_tool(tool_ins_or_path):
	if tool_ins_or_path is String:
		current_tool = _registered_tools[tool_ins_or_path]
	elif tool_ins_or_path is RayToolBase:
		current_tool = tool_ins_or_path
	else:
		printerr("Unsupported tool: %s" % tool_ins_or_path)
	
	_set_tool_refs()

func _set_tool_refs():
	for tool in _registered_tools.values():
		tool.selected_asset = selected_asset
		tool.current_assets = current_assets


func set_terrain_3D_node():
	var node = UtilsLocal.get_single_sel_node()
	if is_instance_valid(node):
		_set_terrain_3D_node(node)

func _set_terrain_3D_node(node:Node):
	terrain_3D_node = node
	if is_instance_valid(node):
		EditorRaycast3D.set_terrain_3D(node)
	_update_gui()


func _on_send_to_rt_external(paths):
	if not signal_enabled: return
	if paths is String:
		paths = [paths]
	_recieve_paths(paths)

func _on_send_to_rt_internal(paths):
	_recieve_paths(paths)

func send_paths(paths:Array):
	_recieve_paths(paths)

func _recieve_paths(paths:Array):
	if paths.is_empty():
		set_current_assets([])
		return
	var path = paths[0]
	if path == EditorInterface.get_edited_scene_root().scene_file_path:
		print("Path is the current scene.")
		return
	if not UtilsLocal.is_file_node3D(path):
		printerr("File does not appear to be Node3D: %s" % path)
		return
	print("SETTING PATH")
	set_current_assets([path])


func set_current_assets(array:PackedStringArray): # Maybe have a history or multiselect
	current_assets = array
	if current_assets.is_empty():
		select_asset("")
		return
	select_asset(current_assets[0])

func select_asset(path:String):
	selected_asset = path
	_set_tool_refs()
	if selected_asset == "":
		set_tool_enabled(false)
		return
	
	if is_instance_valid(current_tool) and UtilsLocal.is_node3d_editor_open():
		set_tool_enabled(true)
		UtilsLocal.editor_grab_focus()



func _on_rt_event(event:RTEvent):
	if event == RTEvent.DISABLE:
		set_tool_enabled(false)
		return
	if event == RTEvent.ROTATION_LEFT:
		adjust_tranform_rotation(false)
	elif event == RTEvent.ROTATION_RIGHT:
		adjust_tranform_rotation(true)
	elif event == RTEvent.SCALE_UP:
		adjust_transform_scale(true)
	elif event == RTEvent.SCALE_DOWN:
		adjust_transform_scale(false)
	elif event == RTEvent.PLANE_OFFSET_INCREASE:
		adjust_plane_offset(true)
	elif event == RTEvent.PLANE_OFFSET_DECREASE:
		adjust_plane_offset(false)
	
	adjust_grid_position()
	if is_instance_valid(current_tool):
		current_tool.refresh_cursor.call_deferred()


func adjust_transform_scale(increase:bool):
	var transform_scale = _get_setting(Settings.TRANSFORM_SCALE, Vector3(1,1,1))
	if increase:
		transform_scale += Vector3(0.1,0.1,0.1)
	else:
		transform_scale -= Vector3(0.1,0.1,0.1)
	if transform_scale <= Vector3(0.05,0.05,0.05):
		transform_scale = Vector3(0.1,0.1,0.1)
	_set_setting(Settings.TRANSFORM_SCALE, transform_scale)

func adjust_tranform_rotation(increase:bool):
	var transform_rotation = _get_setting(Settings.TRANSFORM_ROTATION, Vector3.ZERO)
	if increase:
		transform_rotation.y = wrapf(transform_rotation.y + rotation_step, -360, 360.0)
	else:
		transform_rotation.y = wrapf(transform_rotation.y - rotation_step, -360, 360.0)
	_set_setting(Settings.TRANSFORM_ROTATION, transform_rotation)

func adjust_plane_offset(increase:bool):
	var plane_offset = _get_setting(Settings.PLANE_OFFSET, 0)
	if increase:
		plane_offset += plane_offset_step
	else:
		plane_offset -= plane_offset_step
	_set_setting(Settings.PLANE_OFFSET, plane_offset)



#region To be built



func _on_tool_cursor_drawn(raycast_data:Dictionary):
	var position = raycast_data.get(EditorRaycast3D.Raycast.POSITION) as Vector3
	_set_grid_position(position)

func set_grid_visible(visible: bool) -> void:
	if _get_setting(Settings.RAYCAST_MODE, EditorRaycast3D.Raycast.RaycastMode.FREE) == EditorRaycast3D.Raycast.RaycastMode.PLANE:
		grid.visible = visible
	else:
		grid.visible = false


func setup_grid_mesh() -> void:
	grid = MeshInstance3D.new()
	var mesh = PlaneMesh.new()
	mesh.size = Vector2(64, 64)
	grid.mesh = mesh
	grid_mat = ShaderMaterial.new()
	grid_mat.shader = GRID_MATERIAL
	mesh.material = grid_mat
	grid.hide()
	_adjust_grid_shader()
	_add_grid_to_tree()

func _add_grid_to_tree():
	if not is_instance_valid(grid):
		print("FREED MESH")
		#setup_grid_mesh() # need to track visibilty or better handle a scene closing
		return
	_remove_grid_from_tree()
	var scene_root = EditorInterface.get_edited_scene_root()
	if is_instance_valid(scene_root):
		scene_root.add_child(grid)
	#if is_instance_valid(scene_root):
		#scene_root.add_child(grid)

func _remove_grid_from_tree():
	if not is_instance_valid(grid):
		return
	if grid.get_parent() != null:
		grid.get_parent().remove_child(grid)

func adjust_grid_position():
	var plane_orientation = _get_setting(Settings.PLANE_DIRECTION, Vector3.UP) as Vector3
	var plane_offset = _get_setting(Settings.PLANE_OFFSET, 0)
	if is_zero_approx(plane_offset):
		plane_offset = 0.025
	if plane_orientation.is_zero_approx():
		plane_orientation = Vector3(0,0.05,0)
	
	plane_orientation = plane_orientation * (1 / plane_orientation.length())
	
	_set_grid_position(plane_orientation * plane_offset)
	if plane_orientation.is_equal_approx(Vector3.UP):
		grid.global_rotation = Vector3.ZERO
	elif plane_orientation.is_equal_approx(Vector3.DOWN):
		grid.global_rotation_degrees = Vector3(180, 0, 0)
	else:
		var q = Quaternion(Vector3.UP, plane_orientation)
		grid.global_transform.basis = Basis(q)
	
	_adjust_grid_shader()

func _set_grid_position(position:Vector3):
	if is_zero_approx(position.y):
		position.y = 0.02
	grid.position = position

func _adjust_grid_shader(_position=null):
	grid_mat.set_shader_parameter("line_color", Color.DARK_GOLDENROD)
	var fill_color = Color.CADET_BLUE
	fill_color.a = 0.1
	grid_mat.set_shader_parameter("fill_color", fill_color)
	grid_mat.set_shader_parameter("grid_size", grid_size)
	#if position != null:
		#grid_mat.set_shader_parameter("mouse_world_position", position)


func setup_fill_mesh() -> void:
	pass
	#fill_mesh = MeshInstance3D.new()
	#fill_mesh.mesh = BoxMesh.new()
	#var material := StandardMaterial3D.new()
	#material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	#material.albedo_color.a = 0.1
	#fill_mesh.mesh.surface_set_material(0, material)
	#fill_mesh.hide()
	#plugin.add_child(fill_mesh)

func set_snapping_step(value: float) -> void:
	pass
	#snapping_step = maxf(0.1, value)
	#if is_instance_valid(grid_mesh):
		#grid_mesh.mesh.surface_get_material(0).set_shader_parameter("grid_step", snapping_step)

func set_plane_normal(normal: int) -> void:
	pass
	#plane_normal = normal
	#if not is_instance_valid(grid_mesh):
		#return
	#match plane_normal:
		#0:
			#plane.normal = Vector3.UP
			#grid_mesh.rotation = Vector3.ZERO
		#1:
			#plane.normal = Vector3.BACK
			#grid_mesh.rotation = Vector3(PI/2.0, 0.0, 0.0)
		#2:
			#plane.normal = Vector3.RIGHT
			#grid_mesh.rotation = Vector3(0.0, 0.0, PI/2.0)








#endregion

func _on_scene_changed(scene_root) -> void:
	if not is_instance_valid(terrain_3D_node) or not terrain_3D_node.is_part_of_edited_scene():
		_set_terrain_3D_node(null)
	
	for tool in _registered_tools.values():
		tool.scene_changed(scene_root)
	
	_add_grid_to_tree.call_deferred()

func _on_scene_closed(_scene_path) -> void:
	_remove_grid_from_tree()


func _set_state(state: Dictionary) -> void:
	_set_terrain_3D_node(UtilsLocal.get_node_by_path(state.get(Keys.STATE_TERRAIN_3D, "")))
	
	for tool in _registered_tools.values():
		tool.set_state(state)
	
	print("SET STATE: ", state)

func _get_state():
	var state = {}
	
	var terrain_path = UtilsLocal.get_scene_node_path(terrain_3D_node)
	if not terrain_path.is_empty():
		state[Keys.STATE_TERRAIN_3D] = terrain_path
	
	for tool in _registered_tools.values():
		state.merge(tool.get_state())
	
	print("GET STATE ", state)
	return state


#func _initialize_settings():
	#



class Keys:
	const TERRAIN_3D_PLUGIN_NAME = "terrain_3d"
	const TERRAIN_3D = "Terrain3D"
	
	const STATE_TERRAIN_3D = &"plugin.keys.state_terrain_3d"
