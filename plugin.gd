@tool
extends EditorPlugin

#! gdp-strip-cast SettingHelper

const EditorRaycast3D = preload("uid://lndh784iqe2c") #! resolve EditorRaycast.Singleton
const RaycastMode = EditorRaycast3D.Raycast.RaycastMode

const RTClasses = preload("res://addons/ray_tool/src/classes.gd")
const Gui = RTClasses.Gui
const UtilsLocal = RTClasses.UtilsLocal

const CONFIG_PATH = "user://addons/ray_tool/config.json"

const EditorGlobalSignals = preload("uid://0q57q1dlbmxy") #! resolve UtilE.EditorGlobalSignals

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
	NEXT_ASSET,
	CURSOR_SIZE_INCREASE,
	CURSOR_SIZE_DECREASE,
}

static func register_tool(tool_instance:RefCounted, tool_path:String):
	instance._register_tool(tool_instance, tool_path)

static func get_registered_tools():
	return instance._registered_tools

static var instance:RTClasses.RayTool


var _registered_tools:= {}

var dm_instance:DockManager.InstanceManager
var settings_helper:SettingHelper.Json

var settings_helper_editor:SettingHelper.Editor

var signal_enabled:bool = false
var tool_enabled:bool = false

var terrain_3D_node

var gui_instance:Gui
var _gui_update_queued:=false

var selected_asset:String
var current_assets:Array = []

var current_tool


#^r working

#var grid_offset: Node3D
var grid: MeshInstance3D
var grid_plane_mat:ShaderMaterial
var grid_plane_mesh:PlaneMesh
var grid_terrain_mat:ShaderMaterial
var grid_terrain_mesh:BoxMesh

var grid_fill_color:Color = Color(0.192, 0.749, 0.957, 0.059)
var grid_line_color:Color = Color(0.729, 0.557, 0.039, 0.349)
var cursor_color:Color = Color(1,1,1,1)

var cursor:MeshInstance3D
var cursor_plane_mesh:Mesh
var cursor_plane_mat:ShaderMaterial
var cursor_terrain_mesh:Mesh
var cursor_terrain_mat:ShaderMaterial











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
	
	EditorNodeRef.get_instance()
	
	if not EditorPanelSingleton.get_registered_panels().has("Collection"):
		var collections_path = (Collections.CollectionPanel as GDScript).resource_path
		EditorPanelSingleton.register_tab("Collection", collections_path)
		EditorPanelSingleton.register_panel("Collection", collections_path)
	
	_instance_tools()
	
	add_tool_menu_item(_get_plugin_name(), _instance_gui)
	
	settings_helper = SettingHelper.Singleton.get_file_helper(CONFIG_PATH)
	settings_helper.convert_str_to_var = true
	settings_helper.set_save_to_file_on_change(false)
	settings_helper.settings_changed.connect(_on_settings_changed, 1)
	
	settings_helper_editor = SettingHelper.Editor.new()
	settings_helper_editor.subscribe_property(self, EditorSet.GRID_FILL_COLOR_PROP, EditorSet.GRID_FILL_COLOR)
	settings_helper_editor.subscribe_property(self, EditorSet.GRID_LINE_COLOR_PROP, EditorSet.GRID_LINE_COLOR)
	settings_helper_editor.subscribe_property(self, EditorSet.CURSOR_COLOR_PROP, EditorSet.CURSOR_COLOR)
	settings_helper_editor.initialize()
	
	
	EditorGlobalSignals.subscribe(SEND_TO_RT_SIGNAL, _on_send_to_rt_external)
	EditorGlobalSignals.subscribe(SEND_TO_RT_INTERNAL, _on_send_to_rt_internal)
	
	dm_instance = DockManager.InstanceManager.new(self, true, true)
	
	scene_changed.connect(_on_scene_changed)
	scene_closed.connect(_on_scene_closed)
	#
	#
	#EditorInterface.get_selection().selection_changed.connect(_on_editor_selection_changed, 1)
	
	_setup_grid_meshes()
	_setup_cursor_meshes()
	_set_guides_mesh_size()
	_adjust_guide_shaders()
	#_add_guides_to_tree()
	
	_on_settings_changed.call_deferred() #^ this is causing issues



func _exit_tree() -> void:
	remove_tool_menu_item(_get_plugin_name())
	
	settings_helper.save_to_file()
	_clean_up_tools()
	
	if is_instance_valid(dm_instance):
		dm_instance.clean_up()





## Space over a 3D viewport toggles the current tool, resuming with the last selected asset.
## Handled here, not in the editor_raycast intercept, since that ignores input while disabled.
func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode != KEY_SPACE:
		return
	if event.shift_pressed or event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return
	if EditorRaycast3D.get_current_viewport() == null or not UtilsLocal.is_node3d_editor_open():
		return
	var focus_owner = get_viewport().gui_get_focus_owner()
	if focus_owner is LineEdit or focus_owner is TextEdit:
		return

	if tool_enabled:
		set_tool_enabled(false)
	elif _can_reactivate():
		set_tool_enabled(true)
		current_tool.refresh_cursor.call_deferred()
	else:
		return
	get_viewport().set_input_as_handled()

func _can_reactivate() -> bool:
	if not is_instance_valid(current_tool):
		return false
	return not current_tool.requires_asset() or selected_asset != ""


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
	var dock_manager = dm_instance.new_freeable_dock_manager(Gui.new(), EditorPlugin.DOCK_SLOT_LEFT_BR)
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
		_adjust_grid_orientation()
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
	tool_enabled = state
	if not is_instance_valid(current_tool):
		tool_enabled = false
		_update_gui()
		return
	_set_tool_enabled(tool_enabled)

func _set_tool_enabled(state:bool):
	if state:
		_set_tool_refs()
		current_tool.set_as_current_tool()
		current_tool.enable(true)
	else:
		current_tool.enable(false)
		current_tool.remove_cursor()
	_set_guides_visible(state)
	_update_gui()

func set_current_tool(tool_ins_or_path):
	if tool_ins_or_path is String:
		current_tool = _registered_tools[tool_ins_or_path]
	elif tool_ins_or_path is RayToolBase:
		current_tool = tool_ins_or_path
	else:
		printerr("Unsupported tool: %s" % tool_ins_or_path)
	
	if tool_enabled:
		_set_tool_enabled(true)

func current_tool_uses_cursor():
	return is_instance_valid(current_tool) and current_tool.use_standard_cursor()

func _set_tool_refs():
	for tool in _registered_tools.values():
		tool.selected_asset = selected_asset
		tool.current_assets = current_assets


func set_terrain_3D_node(node=null):
	if node == null:
		node = UtilsLocal.get_single_sel_node()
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
	var valid_paths = []
	var scnroot = EditorInterface.get_edited_scene_root()
	var scn_path = ""
	if is_instance_valid(scnroot):
		scn_path = scnroot.scene_file_path
	
	for path in paths:
		if scn_path and path == scn_path:
			print("Path is the current scene.")
			continue
		if not UtilsLocal.is_file_node3D(path):
			print("File does not appear to be Node3D: %s" % path)
			continue
		valid_paths.append(path)
	
	set_current_assets(valid_paths)


func set_current_assets(array:Array): # Maybe have a history or multiselect
	current_assets = array
	if is_instance_valid(gui_instance):
		gui_instance.send_current_assets(current_assets)
	if current_assets.is_empty():
		select_asset("")
		return
	select_from_current_assets(0)

func select_from_current_assets(index:=-1):
	if index == -1:
		index = 0
		var selected = current_assets[index]
		if _get_setting(Settings.CURRENT_ASSET_RAND, false):
			selected = current_assets.pick_random()
		select_asset(selected)
	else:
		select_asset(current_assets[min(current_assets.size() - 1, index)])

func select_asset(path:String):
	selected_asset = path
	_set_tool_refs()
	if is_instance_valid(gui_instance):
		gui_instance.set_current_asset(selected_asset)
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
	elif event == RTEvent.NEXT_ASSET:
		select_from_current_assets()
	elif event == RTEvent.CURSOR_SIZE_INCREASE:
		adjust_cursor_size(true)
	elif event == RTEvent.CURSOR_SIZE_DECREASE:
		adjust_cursor_size(false)
	
	_adjust_grid_orientation()
	if is_instance_valid(current_tool):
		current_tool.refresh_cursor.call_deferred()


func adjust_transform_scale(increase:bool):
	var transform_scale = _get_setting(Settings.TRANSFORM_SCALE, Vector3(1,1,1))
	var adjust_amount = _get_setting(Settings.SCALE_STEP, 0.1)
	var adjust_vector = Vector3(adjust_amount,adjust_amount,adjust_amount)
	if increase:
		transform_scale += adjust_vector
	else:
		transform_scale -= adjust_vector
	if transform_scale < Vector3(0.05,0.05,0.05):
		transform_scale = Vector3(0.05,0.05,0.05)
	_set_setting(Settings.TRANSFORM_SCALE, transform_scale)

func adjust_tranform_rotation(increase:bool):
	var transform_rotation = _get_setting(Settings.TRANSFORM_ROTATION, Vector3.ZERO)
	var adjust_amount = _get_setting(Settings.ROTATION_STEP, 15)
	if increase:
		transform_rotation.y = wrapf(transform_rotation.y + adjust_amount, -360, 360.0)
	else:
		transform_rotation.y = wrapf(transform_rotation.y - adjust_amount, -360, 360.0)
	_set_setting(Settings.TRANSFORM_ROTATION, transform_rotation)

func adjust_plane_offset(increase:bool):
	var plane_offset = _get_setting(Settings.PLANE_OFFSET, 0)
	var adjust_amount = _get_setting(Settings.PLANE_OFFSET_STEP, 0.25)
	if increase:
		plane_offset += adjust_amount
	else:
		plane_offset -= adjust_amount
	_set_setting(Settings.PLANE_OFFSET, plane_offset)

## Scales the cursor radius (fine steps when small, fast when large), snapped to 0.05, min 0.05.
func adjust_cursor_size(increase:bool):
	var radius:float = _get_setting(Settings.CURSOR_SIZE, 0.5)
	if increase:
		radius = maxf(snappedf(radius * 1.25, 0.05), radius + 0.05)
	else:
		radius = maxf(minf(snappedf(radius / 1.25, 0.05), radius - 0.05), 0.05)
	_set_setting(Settings.CURSOR_SIZE, radius)
	_resize_cursor_mesh()

## Cursor mesh footprint only (height kept), so the shader circle isn't clipped after a resize.
func _resize_cursor_mesh():
	if not is_instance_valid(cursor):
		return
	var diameter = _get_setting(Settings.CURSOR_SIZE, 0.5) * 2
	if cursor.mesh is BoxMesh:
		cursor.mesh.size = Vector3(diameter, cursor.mesh.size.y, diameter)
	elif cursor.mesh is PlaneMesh:
		cursor.mesh.size = Vector2(diameter, diameter)



func _on_tool_cursor_drawn(raycast_data:Dictionary):
	var position = raycast_data.get(EditorRaycast3D.Raycast.POSITION) as Vector3
	_set_guides_position(position)


func _set_guides_visible(visible: bool) -> void:
	_add_guides_to_tree()
	var show_grid = _get_setting(Settings.GRID_SHOW, true)
	var ray_mode = _get_setting(Settings.RAYCAST_MODE, RaycastMode.FREE) as RaycastMode
	
	if ray_mode == RaycastMode.PLANE:
		grid.mesh = grid_plane_mesh
		cursor.mesh = cursor_plane_mesh
	elif ray_mode == RaycastMode.TERRAIN_3D:
		grid.mesh = grid_terrain_mesh
		cursor.mesh = cursor_terrain_mesh
		show_grid = show_grid and EditorInterface.is_plugin_enabled(Keys.TERRAIN_3D_PLUGIN_NAME)
	elif ray_mode == RaycastMode.FREE:
		show_grid = false
	
	grid.visible = visible and show_grid
	cursor.visible = visible and current_tool_uses_cursor()
	
	if visible:
		_adjust_grid_orientation()
		_adjust_guide_shaders()
		_set_guides_mesh_size()


func _setup_cursor_meshes():
	cursor = MeshInstance3D.new()
	
	cursor_plane_mesh = PlaneMesh.new()
	cursor_plane_mesh.size = Vector2(64, 64)
	cursor_plane_mat = ShaderMaterial.new()
	cursor_plane_mat.shader = RTClasses.Shaders.CURSOR_PLANE
	cursor_plane_mesh.material = cursor_plane_mat
	
	cursor_terrain_mesh = BoxMesh.new()
	cursor_terrain_mat = ShaderMaterial.new()
	cursor_terrain_mat.shader = RTClasses.Shaders.CURSOR_TERRAIN
	cursor_terrain_mesh.material = cursor_terrain_mat
	
	cursor.mesh = cursor_plane_mesh
	cursor.hide()

func _setup_grid_meshes() -> void:
	grid = MeshInstance3D.new()
	grid.position.y = 0.05
	grid_plane_mesh = PlaneMesh.new()
	grid_plane_mesh.size = Vector2(64, 64)
	grid_plane_mat = ShaderMaterial.new()
	grid_plane_mat.shader = RTClasses.Shaders.GRID_PLANE
	grid_plane_mesh.material = grid_plane_mat
	
	grid_terrain_mesh = BoxMesh.new()
	grid_terrain_mat = ShaderMaterial.new()
	grid_terrain_mat.shader = RTClasses.Shaders.GRID_TERRAIN
	grid_terrain_mesh.material = grid_terrain_mat
	
	grid.mesh = grid_plane_mesh
	grid.hide()
	


func _set_guides_mesh_size():
	var final_height = 64
	if is_instance_valid(terrain_3D_node):
		terrain_3D_node.data.calc_height_range(true) #^ this may need to be cached, need to profile
		var height_range = terrain_3D_node.data.get_height_range()
		var clamped_height = max(10, height_range.y - height_range.x)
		final_height = clamped_height * 1.5
	
	
	var grid_vis_size = _get_setting(Settings.GRID_VISIBLE_SIZE, 16)
	grid_vis_size *= 2
	if is_instance_valid(grid):
		if grid.mesh is BoxMesh:
			grid.mesh.size = Vector3(grid_vis_size, final_height, grid_vis_size)
		elif grid.mesh is PlaneMesh:
			grid.mesh.size = Vector2(grid_vis_size, grid_vis_size)
	
	var cursor_rad = _get_setting(Settings.CURSOR_SIZE, 0.5)
	cursor_rad *= 2
	if is_instance_valid(cursor):
		if cursor.mesh is BoxMesh:
			cursor.mesh.size = Vector3(cursor_rad, final_height, cursor_rad)
		elif cursor.mesh is PlaneMesh:
			cursor.mesh.size = Vector2(cursor_rad, cursor_rad)
	

func _add_guides_to_tree():
	var scene_root = EditorInterface.get_edited_scene_root()
	if not is_instance_valid(scene_root):
		return
	_remove_guides_from_tree()
	if is_instance_valid(grid):
		scene_root.add_child(grid)
	if is_instance_valid(cursor):
		scene_root.add_child(cursor)

func _remove_guides_from_tree():
	if is_instance_valid(grid):
		if grid.get_parent() != null:
			grid.get_parent().remove_child(grid)
	if is_instance_valid(cursor):
		if cursor.get_parent() != null:
			cursor.get_parent().remove_child(cursor)

func _adjust_grid_orientation():
	var ray_mode = _get_setting(Settings.RAYCAST_MODE, RaycastMode.FREE) as RaycastMode
	if ray_mode == RaycastMode.TERRAIN_3D:
		grid.global_rotation = Vector3.ZERO #^ set to up in terrain 3d mode
		cursor.global_rotation = Vector3.ZERO
		_adjust_guide_shaders()
		return
		
	var plane_orientation = _get_setting(Settings.PLANE_DIRECTION, Vector3.UP) as Vector3
	var plane_offset = _get_setting(Settings.PLANE_OFFSET, 0)
	if is_zero_approx(plane_offset):
		plane_offset = 0.025
	if plane_orientation.is_zero_approx():
		plane_orientation = Vector3(0,0.05,0)
	
	plane_orientation = plane_orientation * (1 / plane_orientation.length())
	
	_set_guides_position(plane_orientation * plane_offset)
	if plane_orientation.is_equal_approx(Vector3.UP):
		var val = Vector3.ZERO
		grid.global_rotation = val
		cursor.global_rotation = val
	elif plane_orientation.is_equal_approx(Vector3.DOWN):
		var val = Vector3(180, 0, 0)
		grid.global_rotation_degrees = val
		cursor.global_rotation_degrees = val
	else:
		var q = Quaternion(Vector3.UP, plane_orientation)
		var val = Basis(q)
		grid.global_transform.basis = val
		cursor.global_transform.basis = val
	
	_adjust_guide_shaders()

func _set_guides_position(position:Vector3):
	if is_zero_approx(position.y):
		position.y = 0.02
	if is_instance_valid(grid):
		grid.position = position
	if is_instance_valid(cursor):
		#var transform = EditorRaycast3D.get_transformed_raycast_result()
		#cursor.position = transform.origin
		cursor.position = position


func _adjust_guide_shaders(_position=null):
	for mat in [grid_plane_mat, grid_terrain_mat]:
		mat.set_shader_parameter("line_color", grid_line_color)
		mat.set_shader_parameter("fill_color", grid_fill_color)
		mat.set_shader_parameter("grid_size", _get_setting(Settings.GRID_SIZE, 1))
		mat.set_shader_parameter("line_thickness", _get_setting(Settings.GRID_LINE_THICKNESS, 0.02))
		mat.set_shader_parameter("projection_range", _get_setting(Settings.GRID_VISIBLE_SIZE, 16))
	
	for mat in [cursor_plane_mat, cursor_terrain_mat]:
		mat.set_shader_parameter("cursor_color", cursor_color)
		mat.set_shader_parameter("radius", _get_setting(Settings.CURSOR_SIZE, 0.5))
		




func _on_scene_changed(scene_root) -> void:
	if not is_instance_valid(terrain_3D_node) or not terrain_3D_node.is_part_of_edited_scene():
		_set_terrain_3D_node(null)
	
	for tool in _registered_tools.values():
		tool.scene_changed(scene_root)
	
	_add_guides_to_tree.call_deferred()

func _on_scene_closed(_scene_path) -> void:
	_remove_guides_from_tree()


func _set_state(state: Dictionary) -> void:
	_set_terrain_3D_node(UtilsLocal.get_node_by_path(state.get(Keys.STATE_TERRAIN_3D, "")))
	
	for tool in _registered_tools.values():
		tool.set_state(state)
	
	var gui_state = state.get(Keys.STATE_GUI)
	if gui_state != null and is_instance_valid(gui_instance):
		gui_instance.set_state(gui_state)
	
	#print("SET STATE: ", state)

func _get_state():
	var state = {}
	
	var terrain_path = UtilsLocal.get_scene_node_path(terrain_3D_node)
	if not terrain_path.is_empty():
		state[Keys.STATE_TERRAIN_3D] = terrain_path
	
	for tool in _registered_tools.values():
		state.merge(tool.get_state())
	
	if is_instance_valid(gui_instance):
		state[Keys.STATE_GUI] = gui_instance.get_state()
	
	#print("GET STATE ", state)
	return state


#func _initialize_settings():
	#


static func get_tool_persistent_data(tool_dict):
	var all_data = {}
	for path in tool_dict.keys():
		var overlay_data = {}
		
		var overlay_array = tool_dict.get(path)
		var viewport_count = 0
		for overlay:RTOverlay in overlay_array:
			var persistent_data = overlay.get_persistent_data()
			if persistent_data != null:
				overlay_data[viewport_count] = persistent_data
			viewport_count += 1
		all_data[path] = overlay_data
	return all_data

static func set_tool_persistent_data(all_tool_data:Dictionary):
	for path in all_tool_data.keys():
		var tool_data = all_tool_data.get(path)
		if tool_data == null: continue
		var tool_ins_array = tool_data.get(path, [])
		var viewport_count = 0
		for tool in tool_ins_array:
			var tool_vp_data = tool_data.get(viewport_count, {})
			tool.set_persistent_data(tool_vp_data)
			viewport_count += 1


class Keys:
	const TERRAIN_3D_PLUGIN_NAME = "terrain_3d"
	const TERRAIN_3D = "Terrain3D"
	
	const STATE_TERRAIN_3D = &"plugin.keys.state_terrain_3d"
	const STATE_GUI = &"plugin.keys.state_gui"

class EditorSet:
	const GRID_FILL_COLOR = &"plugin/ray_tool/grid_fill_color"
	const GRID_LINE_COLOR = &"plugin/ray_tool/grid_line_color"
	
	const GRID_FILL_COLOR_PROP = &"grid_fill_color"
	const GRID_LINE_COLOR_PROP = &"grid_line_color"
	
	const CURSOR_COLOR = &"plugin/ray_tool/cursor_color"
	const CURSOR_COLOR_PROP = &"cursor_color"

class Settings extends EditorRaycast3D.Raycast.Settings:
	const ROTATION_STEP = &"plugin.settings.rotation_step"
	const SCALE_STEP = &"plugin.settings.scale_step"
	
	const CURSOR_SIZE = &"plugin.settings.cursor_size"
	
	const GRID_SHOW = &"plugin.settings.grid_show"
	const GRID_LINE_THICKNESS = &"plugin.settings.grid_line_thickness"
	const GRID_VISIBLE_SIZE = &"plugin.settings.grid_visible_size"
	
	const CURRENT_ASSET_RAND = &"plugin.settings.current_asset_rand"
