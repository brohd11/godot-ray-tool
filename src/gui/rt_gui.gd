extends VBoxContainer

#! gdp-strip-cast SettingHelper

const FileSystemItemList = UIPlugin.FileSystemItemListSimple
const EditorRaycast3D = preload("uid://lndh784iqe2c") #! resolve EditorRaycast.Singleton

const RaycastMode = EditorRaycast3D.Raycast.RaycastMode

const RTClasses = preload("res://addons/ray_tool/src/classes.gd")
const RayTool = RTClasses.RayTool
const Settings = RayTool.Settings
const ToolBelt = RTClasses.ToolBelt
const UtilsLocal = RTClasses.UtilsLocal

const PluginButton = RTClasses.PluginButton
const VectorContainer = RTClasses.VectorContainer
const Vector3Container = RTClasses.Vector3Container
const LineSlider = RTClasses.LineSlider
const FoldContainer = RTClasses.FoldContainer
const SetNodeContainer = RTClasses.SetNodeContainer
const EditorIcons = RTClasses.EditorIcons

enum PlaceMode{
	FREE,
	PLANE,
	TERRAIN_3D
}

var _dock_data:Dictionary
var dock_button:Button



var settings_helper:SettingHelper.Json

var rt_instance:RayTool

var tool_gui_elements:={}
var tool_overlays:={}

var right_click_handler:UtilR.Nodes.PopupMenus.Placer

var enable_button:Button

var options_button:Button


var scroll_vbox:VBoxContainer

var tool_container:FoldContainer
var tool_option:OptionButton

var raycast_container:FoldContainer
var raycast_option:OptionButton
var align_to_normal_check:CheckBox

var cursor_container:FoldContainer
var cursor_size_slider:LineSlider

var grid_container:FoldContainer
var grid_show_check:CheckBox
var grid_snap_check:CheckBox
var grid_size_slider:LineSlider
var grid_line_thickness_slider:LineSlider
var grid_visible_size_slider:LineSlider

var plane_container:FoldContainer
var plane_orientation_option:OptionButton
var plane_direction_container:Vector3Container
var plane_offset_slider:LineSlider
var offset_step_slider:LineSlider


var terrain_3D_container:FoldContainer
var terrain_3D_name_label:Label
var terrain_3D_node_set:SetNodeContainer
var snap_to_terrain_height_check:CheckBox
var use_all_collision_shapes_check:CheckBox

var transform_container:FoldContainer
var rotation_container:Vector3Container
var scale_container:Vector3Container
var position_container:Vector3Container

var rotation_step_slider:LineSlider
var scale_step_slider:LineSlider

var randomize_container:FoldContainer
var randomize_rot_container:Vector3Container
var rand_rot_enable_button:Button
var randomize_scale_container:Vector3Container
var rand_scale_enable_button:Button
var randomize_pos_container:Vector3Container
var rand_pos_enable_button:Button

var current_assets_container:FoldContainer
var current_asset_sel_rand_check:CheckBox
var current_asset_item_list:FileSystemItemList



func get_dock_data():
	var data = {}
	var folded_containers = {}
	for fold_con:FoldContainer in _get_fold_containers():
		folded_containers[fold_con.get_title()] = fold_con.is_folded()
	
	data[Keys.FOLDED_CONTAINERS] = folded_containers
	data[Keys.CURRENT_TOOL] = _get_current_tool()
	data[Keys.OVERLAY_DATA] = _get_overlay_data(Keys.PERSISTENT_DATA_GET)
	
	return data

func set_dock_data(dock_data:Dictionary):
	_dock_data = dock_data
	
	_build_nodes()
	var folded_containers = _dock_data.get(Keys.FOLDED_CONTAINERS, {})
	for fold_con:FoldContainer in _get_fold_containers():
		var title = fold_con.get_title()
		if folded_containers.has(title):
			fold_con.set_folded(folded_containers[title])
	
	var current_tool_path = _dock_data.get(Keys.CURRENT_TOOL, "")
	if current_tool_path:
		_set_current_tool_by_path(current_tool_path)
	
	var overlay_data = _dock_data.get(Keys.OVERLAY_DATA, {})
	if not overlay_data.is_empty():
		_set_overlay_data(Keys.PERSISTENT_DATA_SET, overlay_data)

func get_state() -> Dictionary:
	var state = {}
	state[Keys.STATE_OVERLAYS] = _get_overlay_data(Keys.STATE_GET)
	return state

func set_state(state_data:Dictionary):
	var overlay_data = state_data.get(Keys.STATE_OVERLAYS)
	if overlay_data != null:
		_set_overlay_data(Keys.STATE_SET, overlay_data)


func _ready() -> void:
	_build_nodes()
	
	if not is_instance_valid(RayTool.instance):
		printerr("Plugin not instanced.")
		return
	
	rt_instance = RayTool.instance
	rt_instance.gui_instance = self
	
	terrain_3D_node_set.node_set.connect(rt_instance.set_terrain_3D_node)
	
	settings_helper = SettingHelper.Singleton.get_file_helper(RayTool.CONFIG_PATH)
	settings_helper.convert_str_to_var = true
	settings_helper.set_save_to_file_on_change(false)
	settings_helper.settings_changed.connect(_on_settings_changed, 1)
	
	_on_settings_changed()
	
	change_mode(_get_setting(Settings.RAYCAST_MODE, RaycastMode.FREE))
	
	dock_button.hide.call_deferred()
	read_plugin_vars.call_deferred()


func get_settings():
	var data = {}
	data[Settings.RAYCAST_MODE] = raycast_option.selected
	
	data[Settings.ALIGN_TO_NORMAL] = align_to_normal_check.button_pressed
	
	data[Settings.TRANSFORM_ROTATION] = rotation_container.get_value()
	data[Settings.TRANSFORM_SCALE] = scale_container.get_value()
	
	data[Settings.TERRAIN_SNAP_TO] = snap_to_terrain_height_check.button_pressed
	data[Settings.TERRAIN_USE_ALL_COL] = use_all_collision_shapes_check.button_pressed
	
	return data

func _get_setting(setting_name:StringName, default=null):
	var val = settings_helper.get_setting(setting_name)
	if val != null:
		return val
	return default

func _set_setting(setting_name:StringName, val):
	settings_helper.set_setting(setting_name, val)

func _on_settings_changed():
	raycast_option.selected = _get_setting(Settings.RAYCAST_MODE, RaycastMode.FREE)
	align_to_normal_check.set_pressed_no_signal(_get_setting(Settings.ALIGN_TO_NORMAL, true))
	
	rotation_container.set_value_no_signal(_get_setting(Settings.TRANSFORM_ROTATION, Vector3.ZERO))
	scale_container.set_value_no_signal(_get_setting(Settings.TRANSFORM_SCALE, Vector3(1,1,1)))
	
	rotation_step_slider.set_value_no_signal(_get_setting(Settings.ROTATION_STEP, 15))
	scale_step_slider.set_value_no_signal(_get_setting(Settings.SCALE_STEP, 0.1))
	
	cursor_size_slider.set_value_no_signal(_get_setting(Settings.CURSOR_SIZE, 0.5))
	
	grid_show_check.set_pressed_no_signal(_get_setting(Settings.GRID_SHOW, true))
	grid_snap_check.set_pressed_no_signal(_get_setting(Settings.GRID_SNAP, false))
	grid_size_slider.set_value_no_signal(_get_setting(Settings.GRID_SIZE, 1))
	grid_line_thickness_slider.set_value_no_signal(_get_setting(Settings.GRID_LINE_THICKNESS, 0.02))
	grid_visible_size_slider.set_value_no_signal(_get_setting(Settings.GRID_VISIBLE_SIZE, 16))
	
	snap_to_terrain_height_check.set_pressed_no_signal(_get_setting(Settings.TERRAIN_SNAP_TO, true))
	use_all_collision_shapes_check.set_pressed_no_signal(_get_setting(Settings.TERRAIN_USE_ALL_COL, false))
	
	plane_direction_container.set_value_no_signal(_get_setting(Settings.PLANE_DIRECTION, Vector3.UP))
	plane_offset_slider.set_value_no_signal(_get_setting(Settings.PLANE_OFFSET, 0))
	offset_step_slider.set_value_no_signal(_get_setting(Settings.PLANE_OFFSET_STEP, 0.25))
	
	
	randomize_rot_container.set_value_no_signal(_get_setting(Settings.RANDOMIZE_ROTATION, Vector3.ZERO))
	randomize_scale_container.set_value_no_signal(_get_setting(Settings.RANDOMIZE_SCALE, Vector3(1,1,1)))
	
	rand_rot_enable_button.set_pressed_no_signal(_get_setting(Settings.RANDOMIZE_ROTATION_ENABLE, false))
	rand_scale_enable_button.set_pressed_no_signal(_get_setting(Settings.RANDOMIZE_SCALE_ENABLE, false))
	#rand_pos_enable_button.button_pressed = _get_setting(Settings.RANDOMIZE_SCALE_ENABLE, false)
	
	current_asset_sel_rand_check.set_pressed_no_signal(_get_setting(Settings.CURRENT_ASSET_RAND, false))
	
	
	
	_set_current_tool(tool_option.selected)


func read_plugin_vars():
	enable_button.button_pressed = rt_instance.signal_enabled
	set_terrain_3D_node(rt_instance.terrain_3D_node)

func _on_tool_option_selected(index:int):
	_set_current_tool(index)

func _set_current_tool_by_path(path:String):
	for i in range(tool_option.item_count):
		var meta_path = tool_option.get_item_metadata(i)
		if path == meta_path:
			tool_option.selected = i
			_set_current_tool(i)
			return
	print("Could not set tool: %s" % path)

func _set_current_tool(index:int):
	rt_instance.set_current_tool(tool_option.get_item_metadata(index))
	_refresh_builtin_containers()
	_toggle_tool_gui_elements()


func _get_current_tool(return_path:bool=true):
	var tool = rt_instance.current_tool
	if not is_instance_valid(tool):
		return
	if return_path:
		return tool.get_script().resource_path
	return tool

func _toggle_tool_gui_elements():
	var current_tool_path = _get_current_tool()
	for path in tool_gui_elements.keys():
		var array = tool_gui_elements[path]
		var show_gui = path == current_tool_path
		for e in array:
			e.visible = show_gui
		
		var overlay_array = tool_overlays.get(path)
		if overlay_array != null:
			for overlay in overlay_array:
				overlay.visible = show_gui

## Shows each built-in section if the current tool uses it (RayToolBase._uses_*) and the raycast mode allows it.
func _refresh_builtin_containers():
	var tool = _get_current_tool(false)
	var uses = func(method:StringName) -> bool:
		return not is_instance_valid(tool) or tool.call(method)
	var mode = raycast_option.selected as RaycastMode
	
	raycast_container.visible = uses.call(&"_uses_raycast")
	cursor_container.visible = uses.call(&"_uses_cursor")
	transform_container.visible = uses.call(&"_uses_transform")
	randomize_container.visible = uses.call(&"_uses_randomize")
	current_assets_container.visible = uses.call(&"_uses_current_assets")
	plane_container.visible = mode == RaycastMode.PLANE and uses.call(&"_uses_plane")
	terrain_3D_container.visible = mode == RaycastMode.TERRAIN_3D and uses.call(&"_uses_terrain_3d")
	grid_container.visible = mode in [RaycastMode.PLANE, RaycastMode.TERRAIN_3D] and uses.call(&"_uses_grid")


func _on_enable_button_toggled(state:bool):
	rt_instance.set_signal_enabled(state)

func _on_set_terrain_3D_pressed():
	rt_instance.set_terrain_3D_node()

func set_terrain_3D_node(node:Node):
	terrain_3D_node_set.set_node(node)
	return
	if not is_instance_valid(node):
		terrain_3D_name_label.text = "Null"
		return
	terrain_3D_name_label.text = node.name
	var path = EditorInterface.get_edited_scene_root().get_path_to(node)
	terrain_3D_name_label.tooltip_text = path

func _on_options_button_pressed():
	var options = UtilR.Nodes.PopupMenus.Placer.Options.new()
	options.add_option("DockManager",dock_button.pressed.emit,["MakeFloating"])
	right_click_handler.display_on_control(options, options_button)
	pass


func change_mode(new_mode:RaycastMode) -> void:
	raycast_option.selected = new_mode as int
	_refresh_builtin_containers()
	_toggle_tool_gui_elements()


func _on_raycast_mode_changed(sel:int):
	settings_helper.set_setting(Settings.RAYCAST_MODE, sel)
	change_mode(sel)

func _on_rotation_changed(new_val):
	settings_helper.set_setting(Settings.TRANSFORM_ROTATION, new_val)

func _on_scale_changed(new_val):
	settings_helper.set_setting(Settings.TRANSFORM_SCALE, new_val)

func _on_position_changed(new_val):
	pass
	#settings_helper.set_setting(Settings.TRA, new_val)

func _on_rotation_step_changed(new_val:float):
	_set_setting(Settings.ROTATION_STEP, new_val)

func _on_scale_step_changed(new_val:float):
	_set_setting(Settings.SCALE_STEP, new_val)


func _on_plane_orientation_option_changed(sel:int):
	if sel == 3:
		return
	if plane_orientation_option.item_count == 4:
		plane_orientation_option.remove_item(3)
	
	var new_dir:Vector3
	match sel:
		0:new_dir = Vector3.UP
		1:new_dir = Vector3.BACK
		2:new_dir = Vector3.RIGHT
	
	settings_helper.set_setting(Settings.PLANE_DIRECTION, new_dir)

func _on_plane_direction_changed(new_value:Vector3):
	if new_value.is_zero_approx():
		new_value = Vector3.UP
	settings_helper.set_setting(Settings.PLANE_DIRECTION, new_value)
	if new_value.is_equal_approx(Vector3.UP):
		if plane_orientation_option.item_count == 4:
			plane_orientation_option.remove_item(3)
		plane_orientation_option.selected = 0
		return
	if plane_orientation_option.item_count == 4:
		return
	plane_orientation_option.add_item("Custom")
	plane_orientation_option.selected = 3

func _on_plane_offset_changed(new_value:float):
	_set_setting(Settings.PLANE_OFFSET, new_value)

func _on_plane_offset_step_changed(new_val:float):
	_set_setting(Settings.PLANE_OFFSET_STEP, new_val)

func _on_cursor_size_changed(new_val:float):
	_set_setting(Settings.CURSOR_SIZE, new_val)

func _on_grid_size_changed(new_val:float):
	_set_setting(Settings.GRID_SIZE, new_val)

func _on_grid_line_thick_changed(new_val:float):
	_set_setting(Settings.GRID_LINE_THICKNESS, new_val)

func _on_grid_visible_size_changed(new_val:float):
	_set_setting(Settings.GRID_VISIBLE_SIZE, new_val)

func _on_rand_rotation_changed(new_val):
	_set_setting(Settings.RANDOMIZE_ROTATION, new_val)

func _on_rand_rotation_toggled(state:bool):
	_set_setting(Settings.RANDOMIZE_ROTATION_ENABLE, state)

func _on_rand_scale_changed(new_val):
	_set_setting(Settings.RANDOMIZE_SCALE, new_val)

func _on_rand_scale_toggled(state:bool):
	_set_setting(Settings.RANDOMIZE_SCALE_ENABLE, state)

func _on_rand_position_changed(new_val):
	pass
	#_set_setting(Settings.TRA, new_val)

func send_current_assets(assets:PackedStringArray):
	current_asset_item_list.clear()
	for path in assets:
		current_asset_item_list.add_fs_item(path)

func set_current_asset(path:String):
	current_asset_item_list.select_paths([path])

func _on_current_asset_item_list_selected():
	var paths = current_asset_item_list.get_selected_paths()
	rt_instance.select_asset(paths[0])


func _get_fold_containers():
	var containers = []
	for c in scroll_vbox.get_children():
		if c is FoldContainer:
			containers.append(c)
	return containers


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		#_remove_viewport_guis()
		_remove_overlays()


func _add_overlay(tool_path, overlay_object):
	tool_overlays[tool_path] = []
	for i in range(4):
		var viewport = EditorInterface.get_editor_viewport_3d(i)
		var viewport_control = EditorRaycast3D.get_viewport_control(i)
		
		var overlay:RTOverlay
		if overlay_object is Script:
			overlay = overlay_object.new()
		
		overlay.viewport = viewport
		
		overlay.rt_event.connect(RayTool.instance._on_rt_event)
		tool_overlays[tool_path].append(overlay)
		
		var target_index = 0
		while target_index < viewport_control.get_child_count():
			var child = viewport_control.get_child(target_index)
			if not child is EditorRaycast3D.Intercept3D:
				break
			target_index += 1
		
		viewport_control.add_child(overlay)
		viewport_control.move_child(overlay, target_index)

func _remove_overlays():
	for path in tool_overlays.keys():
		var array = tool_overlays[path]
		for control in array:
			control.queue_free()


func _get_overlay_data(callable_name:StringName):
	var overlay_data = {}
	for path in tool_overlays.keys():
		var overlay_tool_data = {}
		var overlay_array = tool_overlays.get(path)
		var viewport_count = 0
		for overlay:RTOverlay in overlay_array:
			var overlay_vp_data = overlay.call(callable_name)
			if overlay_vp_data != null:
				overlay_tool_data[str(viewport_count)] = overlay_vp_data
			viewport_count += 1
		overlay_data[path] = overlay_tool_data
	return overlay_data

func _set_overlay_data(callable_name:StringName, overlay_data:Dictionary):
	for path in overlay_data.keys():
		var overlay_tool_data = overlay_data.get(path)
		if overlay_tool_data == null: continue
		var overlay_array = tool_overlays.get(path, [])
		var viewport_count = 0
		for overlay:RTOverlay in overlay_array:
			var overlay_vp_data = overlay_tool_data.get(str(viewport_count), {})
			if callable_name == Keys.PERSISTENT_DATA_SET:
				overlay.set_persistent_data(overlay_vp_data)
			elif callable_name == Keys.STATE_SET:
				overlay.set_state(overlay_vp_data)
			viewport_count += 1



func _build_nodes():
	if is_instance_valid(enable_button):
		return
	
	var editor_icons = EditorIcons
	var editor_scale = EditorInterface.get_editor_scale()
	
	#_create_viewport_guis()
	
	right_click_handler = UtilR.Nodes.PopupMenus.Placer.new()
	add_child(right_click_handler)
	
	var label_sb = EditorInterface.get_editor_theme().get_stylebox("panel", "ItemList").duplicate(true)
	label_sb.set_content_margin_all(4)
	
	var toolbar = HBoxContainer.new()
	add_child(toolbar)
	
	var scroll = ScrollContainer.new()
	add_child(scroll)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	
	scroll_vbox = VBoxContainer.new()
	scroll.add_child(scroll_vbox)
	scroll.scroll_hint_mode = ScrollContainer.SCROLL_HINT_MODE_ALL
	scroll_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	
	
	
	enable_button = PluginButton.new("Signals", null, "Allow to recieve files from signal.").get_button()
	toolbar.add_child(enable_button)
	enable_button.add_theme_stylebox_override("pressed", enable_button.get_theme_stylebox("normal"))
	#enable_button.text = "Tool"
	enable_button.toggle_mode = true
	enable_button.toggled.connect(_on_enable_button_toggled)
	#enable_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	
	toolbar.add_spacer(false)
	toolbar.add_child(_get_tools_options())
	toolbar.add_spacer(false)
	
	options_button = PluginButton.new("TripleBar", _on_options_button_pressed, "Misc options.").get_button()
	toolbar.add_child(options_button)
	
	dock_button = PluginButton.new("", null).get_button()
	toolbar.add_child(dock_button)
	
	#dock_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	
	
	
	
	
	
	
	raycast_container = FoldContainer.new()
	raycast_container.set_title("Raycast")
	raycast_container.set_icon(editor_icons.get_icon_white("RayCast3D"))
	scroll_vbox.add_child(raycast_container)
	
	
	var mode_hbox = HBoxContainer.new()
	var mode_label = Label.new()
	mode_label.text = "Raycast Mode:"
	mode_hbox.add_child(mode_label)
	raycast_option = OptionButton.new()
	mode_hbox.add_child(raycast_option)
	raycast_option.tooltip_text = "Set raycast mode."
	raycast_option.item_selected.connect(_on_raycast_mode_changed)
	raycast_option.allow_reselect = true
	raycast_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for mode:StringName in RaycastMode.keys():
		var string = mode.capitalize()
		if mode == "TERRAIN_3D":
			string = "Terrain 3D"
		raycast_option.add_item(string)
	
	raycast_container.add_content(mode_hbox)
	
	align_to_normal_check = CheckBox.new()
	align_to_normal_check.text = "Align To Normal"
	align_to_normal_check.toggled.connect(func(tog):_set_setting(Settings.ALIGN_TO_NORMAL, tog))
	raycast_container.add_content(align_to_normal_check)
	
	
	plane_container = FoldContainer.new()
	plane_container.set_title("Plane")
	plane_container.set_icon(editor_icons.get_icon_white("PlaneMesh"))
	scroll_vbox.add_child(plane_container)
	
	var plane_orientation_h = HBoxContainer.new()
	var plane_orientation_lab = Label.new()
	plane_orientation_lab.text = "Plane Orientation"
	plane_orientation_h.add_child(plane_orientation_lab)
	plane_orientation_option = OptionButton.new()
	plane_orientation_option.item_selected.connect(_on_plane_orientation_option_changed)
	plane_orientation_option.add_item("XZ")
	plane_orientation_option.add_item("XY")
	plane_orientation_option.add_item("ZY")
	
	plane_orientation_h.add_child(plane_orientation_option)
	
	plane_container.add_content(plane_orientation_h)
	
	var plane_rot_data = UtilsLocal.get_vector_container(VectorContainer.Mode.DIRECTION)
	plane_direction_container = plane_rot_data.get(UtilsLocal.Keys.VECTOR)
	plane_direction_container.value_changed.connect(_on_plane_direction_changed)
	plane_container.add_content(plane_rot_data.get(UtilsLocal.Keys.ROOT))
	
	var plane_position_container_data = UtilsLocal.get_slider_container("Offset", _on_plane_offset_changed, 0)
	var plane_position_hbox = plane_position_container_data.get(UtilsLocal.Keys.ROOT)
	plane_offset_slider = plane_position_container_data.get(UtilsLocal.Keys.SLIDER)
	plane_offset_slider.step = 0.25
	plane_offset_slider.show_slider = false
	plane_offset_slider.min_value = -64
	plane_offset_slider.max_value = 64
	plane_offset_slider.allow_greater = true
	plane_offset_slider.allow_lesser = true
	plane_offset_slider.suffix = "m"
	
	plane_container.add_content(plane_position_hbox)
	
	plane_container.add_content(HSeparator.new())
	
	var plane_offset_step_data = UtilsLocal.get_slider_container("Offset Adjust Step", _on_plane_offset_step_changed, 0.25)
	offset_step_slider = plane_offset_step_data.get(UtilsLocal.Keys.SLIDER)
	offset_step_slider.step = 0.25
	offset_step_slider.show_slider = false
	offset_step_slider.min_value = 0
	offset_step_slider.max_value = 100
	offset_step_slider.allow_greater = true
	offset_step_slider.allow_lesser = false
	offset_step_slider.suffix = "m"
	plane_container.add_content(plane_offset_step_data.get(UtilsLocal.Keys.ROOT))
	
	
	terrain_3D_container = FoldContainer.new()
	terrain_3D_container.set_title("Terrain 3D")
	terrain_3D_container.set_icon(_get_terrain_icon(true))
	scroll_vbox.add_child(terrain_3D_container)
	
	#var terrain_3D_hbox = HBoxContainer.new()
	#terrain_3D_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	#var terrain_3d_button = PluginButton.new(_get_terrain_icon(), _on_set_terrain_3D_pressed).get_button()
	#terrain_3D_hbox.add_child(terrain_3d_button)
	#terrain_3d_button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	#terrain_3d_button.text = ""
	#if terrain_3d_button.icon == null:
		#terrain_3d_button.text = "Set Terrain 3D"
	#
	#terrain_3D_name_label = Label.new()
	#terrain_3D_hbox.add_child(terrain_3D_name_label)
	#terrain_3D_name_label.text = "Set Terrain 3D Node"
	#terrain_3D_name_label.mouse_filter = Control.MOUSE_FILTER_STOP
	#terrain_3D_name_label.add_theme_stylebox_override("normal", label_sb)
	#terrain_3D_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	#terrain_3D_container.add_content(terrain_3D_hbox)
	
	terrain_3D_node_set = SetNodeContainer.new()
	terrain_3D_node_set.icon = _get_terrain_icon()
	terrain_3D_node_set.node_type = UtilsLocal.Keys.TERRAIN_3D
	terrain_3D_container.add_content(terrain_3D_node_set)
	
	
	
	snap_to_terrain_height_check = CheckBox.new()
	snap_to_terrain_height_check.text = "Snap to Terrain"
	snap_to_terrain_height_check.toggled.connect(func(state):_set_setting(Settings.TERRAIN_SNAP_TO, state))
	terrain_3D_container.add_content(snap_to_terrain_height_check)
	
	use_all_collision_shapes_check = CheckBox.new()
	use_all_collision_shapes_check.text = "Use All Collision Shapes"
	use_all_collision_shapes_check.toggled.connect(func(state):_set_setting(Settings.TERRAIN_USE_ALL_COL, state))
	terrain_3D_container.add_content(use_all_collision_shapes_check)
	
	
	cursor_container = FoldContainer.new()
	cursor_container.set_title("Cursor")
	cursor_container.set_icon(_get_icon("GuiSliderGrabber"))
	scroll_vbox.add_child(cursor_container)
	
	var cursor_size_slider_container_data = UtilsLocal.get_slider_container("Cursor Radius", _on_cursor_size_changed, 0.5)
	cursor_size_slider = cursor_size_slider_container_data.get(UtilsLocal.Keys.SLIDER)
	cursor_size_slider.step = 0.05
	cursor_size_slider.show_slider = false
	cursor_size_slider.min_value = 0.05
	cursor_size_slider.max_value = 16
	cursor_size_slider.allow_greater = true
	cursor_size_slider.allow_lesser = false
	cursor_size_slider.suffix = "m"
	cursor_container.add_content(cursor_size_slider_container_data.get(UtilsLocal.Keys.ROOT))
	
	
	
	grid_container = FoldContainer.new()
	grid_container.set_title("Grid")
	grid_container.set_icon(_get_icon("Grid"))
	scroll_vbox.add_child(grid_container)
	
	grid_show_check = CheckBox.new()
	grid_show_check.text = "Show Grid"
	grid_show_check.toggled.connect(func(tog):_set_setting(Settings.GRID_SHOW, tog))
	grid_container.add_content(grid_show_check)
	
	grid_snap_check = CheckBox.new()
	grid_snap_check.text = "Snap to Grid"
	grid_snap_check.toggled.connect(func(tog):_set_setting(Settings.GRID_SNAP, tog))
	grid_container.add_content(grid_snap_check)
	
	var grid_size_container_data = UtilsLocal.get_slider_container("Grid Size", _on_grid_size_changed, 1)
	grid_size_slider = grid_size_container_data.get(UtilsLocal.Keys.SLIDER)
	grid_size_slider.step = 0.25
	grid_size_slider.show_slider = false
	grid_size_slider.min_value = 0.25
	grid_size_slider.max_value = 16
	grid_size_slider.allow_greater = true
	grid_size_slider.allow_lesser = false
	grid_size_slider.suffix = "m"
	grid_container.add_content(grid_size_container_data.get(UtilsLocal.Keys.ROOT))
	
	var grid_line_container_data = UtilsLocal.get_slider_container("Line Thickness", _on_grid_line_thick_changed, 0.02)
	grid_line_thickness_slider = grid_line_container_data.get(UtilsLocal.Keys.SLIDER)
	grid_line_thickness_slider.step = 0.001
	grid_line_thickness_slider.show_slider = false
	grid_line_thickness_slider.min_value = 0.001
	grid_line_thickness_slider.max_value = 2
	grid_line_thickness_slider.allow_greater = false
	grid_line_thickness_slider.allow_lesser = false
	grid_line_thickness_slider.suffix = "m"
	grid_container.add_content(grid_line_container_data.get(UtilsLocal.Keys.ROOT))
	
	var grid_vis_size_container_data = UtilsLocal.get_slider_container("Visible Size", _on_grid_visible_size_changed, 16)
	grid_visible_size_slider = grid_vis_size_container_data.get(UtilsLocal.Keys.SLIDER)
	grid_visible_size_slider.step = 1
	grid_visible_size_slider.show_slider = false
	grid_visible_size_slider.min_value = 1
	grid_visible_size_slider.max_value = 32
	grid_visible_size_slider.allow_greater = true
	grid_visible_size_slider.allow_lesser = false
	grid_visible_size_slider.suffix = "m"
	grid_container.add_content(grid_vis_size_container_data.get(UtilsLocal.Keys.ROOT))
	
	grid_container.set_folded(true)
	
	
	transform_container = FoldContainer.new()
	transform_container.set_title("Transform")
	transform_container.set_icon(_get_icon("ToolMove"))
	scroll_vbox.add_child(transform_container)
	transform_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	
	var _rot_data = UtilsLocal.get_vector_container(VectorContainer.Mode.ROTATION)
	rotation_container = _rot_data.get(UtilsLocal.Keys.VECTOR)
	transform_container.add_content(_rot_data.get(UtilsLocal.Keys.ROOT))
	
	var _scale_data = UtilsLocal.get_vector_container(VectorContainer.Mode.SCALE)
	scale_container = _scale_data.get(UtilsLocal.Keys.VECTOR)
	transform_container.add_content(_scale_data.get(UtilsLocal.Keys.ROOT))
	
	var _pos_data = UtilsLocal.get_vector_container(VectorContainer.Mode.POSITION)
	position_container = _pos_data.get(UtilsLocal.Keys.VECTOR)
	transform_container.add_content(_pos_data.get(UtilsLocal.Keys.ROOT))
	
	rotation_container.value_changed.connect(_on_rotation_changed)
	scale_container.value_changed.connect(_on_scale_changed)
	position_container.value_changed.connect(_on_position_changed)
	
	transform_container.add_content(HSeparator.new())
	var shortcut_label = Label.new()
	shortcut_label.text = "Shortcut Step"
	transform_container.add_content(shortcut_label)
	
	var rotation_step_data = UtilsLocal.get_slider_container("Rotation", _on_rotation_step_changed, 15)
	rotation_step_slider = rotation_step_data.get(UtilsLocal.Keys.SLIDER) as LineSlider
	rotation_step_slider.allow_lesser = false
	rotation_step_slider.allow_greater = false
	rotation_step_slider.step = 1
	rotation_step_slider.suffix = "°"
	rotation_step_slider.min_value = 1
	rotation_step_slider.max_value = 360
	rotation_step_slider.show_slider = false
	
	transform_container.add_content(rotation_step_data.get(UtilsLocal.Keys.ROOT))
	
	var scale_step_data = UtilsLocal.get_slider_container("Rotation", _on_scale_step_changed, 0.1)
	scale_step_slider = scale_step_data.get(UtilsLocal.Keys.SLIDER) as LineSlider
	scale_step_slider.allow_lesser = false
	scale_step_slider.allow_greater = false
	scale_step_slider.step = 0.05
	scale_step_slider.min_value = 0.05
	scale_step_slider.max_value = 1
	scale_step_slider.show_slider = false
	
	transform_container.add_content(scale_step_data.get(UtilsLocal.Keys.ROOT))
	
	transform_container.set_folded(true)
	
	randomize_container = FoldContainer.new()
	randomize_container.set_title("Randomize")
	randomize_container.set_icon(_get_icon("RandomNumberGenerator"))
	scroll_vbox.add_child(randomize_container)
	
	var _rand_rot_data = UtilsLocal.get_vector_container(VectorContainer.Mode.ROTATION)
	randomize_rot_container = _rand_rot_data.get(UtilsLocal.Keys.VECTOR)
	randomize_container.add_content(_rand_rot_data.get(UtilsLocal.Keys.ROOT))
	for slider in randomize_rot_container.get_sliders():
		slider.allow_lesser = false
		slider.min_value = 0
	rand_rot_enable_button = _rand_rot_data.get(UtilsLocal.Keys.ENABLE)
	rand_rot_enable_button.toggled.connect(_on_rand_rotation_toggled)
	rand_rot_enable_button.show()
	
	var _rand_scale_data = UtilsLocal.get_vector_container(VectorContainer.Mode.SCALE, Vector3.ZERO)
	randomize_scale_container = _rand_scale_data.get(UtilsLocal.Keys.VECTOR)
	randomize_container.add_content(_rand_scale_data.get(UtilsLocal.Keys.ROOT))
	for slider in randomize_scale_container.get_sliders():
		slider.allow_lesser = false
		slider.min_value = 0
		slider.set_value_no_signal(0)
	rand_scale_enable_button = _rand_scale_data.get(UtilsLocal.Keys.ENABLE)
	rand_scale_enable_button.toggled.connect(_on_rand_scale_toggled)
	rand_scale_enable_button.show()
	
	var _rand_pos_data = UtilsLocal.get_vector_container(VectorContainer.Mode.POSITION)
	randomize_pos_container = _rand_pos_data.get(UtilsLocal.Keys.VECTOR)
	randomize_container.add_content(_rand_pos_data.get(UtilsLocal.Keys.ROOT))
	for slider in randomize_pos_container.get_sliders():
		slider.allow_lesser = false
		slider.min_value = 0
	
	randomize_rot_container.value_changed.connect(_on_rand_rotation_changed)
	randomize_scale_container.value_changed.connect(_on_rand_scale_changed)
	randomize_pos_container.value_changed.connect(_on_rand_position_changed)
	
	randomize_container.set_folded(true)
	
	
	current_assets_container = FoldContainer.new()
	current_assets_container.set_title("Current Assets")
	current_assets_container.set_icon(_get_icon("PackedScene"))
	scroll_vbox.add_child(current_assets_container)
	
	current_asset_sel_rand_check = CheckBox.new()
	current_asset_sel_rand_check.text = "Select Random Asset"
	current_asset_sel_rand_check.icon = EditorInterface.get_editor_theme().get_icon("RandomNumberGenerator", "EditorIcons")
	current_asset_sel_rand_check.toggled.connect(func(tog):_set_setting(Settings.CURRENT_ASSET_RAND, tog))
	current_assets_container.add_content(current_asset_sel_rand_check)
	
	current_assets_container.add_content(HSeparator.new())
	
	current_asset_item_list = FileSystemItemList.new()
	current_asset_item_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	current_asset_item_list.custom_minimum_size.y = 128 * editor_scale
	current_asset_item_list.fixed_column_width = 64 * editor_scale
	current_asset_item_list.max_columns = 0
	current_asset_item_list.icon_mode = ItemList.ICON_MODE_TOP
	current_asset_item_list.max_text_lines = 2
	current_asset_item_list.left_clicked.connect(_on_current_asset_item_list_selected)
	current_assets_container.add_content(current_asset_item_list)
	
	current_assets_container.set_folded(true)


func _get_tools_options():
	var tool_hbox = HBoxContainer.new()
	tool_hbox.add_theme_constant_override("separation", 0)
	
	#var tool_label = Label.new()
	#tool_label.text = "Tool:"
	#tool_hbox.add_child(tool_label)
	#tool_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	
	tool_option = OptionButton.new()
	tool_hbox.add_child(tool_option)
	tool_option.theme_type_variation = &"FlatButton"
	tool_option.tooltip_text = "Current selected tool."
	tool_option.item_selected.connect(_on_tool_option_selected)
	tool_option.allow_reselect = true
	tool_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tool_dict = RayTool.get_registered_tools()
	for path:String in tool_dict:
		var ins = tool_dict[path]
		var _name = ""
		if ins.has_method("get_tool_name"):
			_name = ins.get_tool_name()
		if _name == "":
			_name = path.get_basename().get_file().capitalize()
		tool_option.add_item(_name)
		var curr_idx = tool_option.item_count - 1
		tool_option.set_item_metadata(curr_idx, path)
		
		if ins.has_method("get_tool_icon"):
			tool_option.set_item_icon(curr_idx, ins.get_tool_icon())
		
		if ins.has_method("get_gui_elements"):
			var gui_elements = ins.get_gui_elements()
			if gui_elements != null:
				if gui_elements is not Array:
					gui_elements = [gui_elements]
				tool_gui_elements[path] = gui_elements
				for element in gui_elements:
					scroll_vbox.add_child(element)
		
		if ins.has_method("get_overlay"):
			var overlay = ins.get_overlay()
			if overlay != null:
				_add_overlay(path, overlay)
				#tool_overlays[path] = overlay
				
	
	return tool_hbox

func _get_icon(string:String):
	return EditorInterface.get_editor_theme().get_icon(string, "EditorIcons")

static func _get_terrain_icon(white:=false):
	var icon_path = "res://addons/terrain_3d/icons/terrain3d.svg"
	if FileAccess.file_exists(icon_path):
		var texture = load(icon_path)
		if white:
			texture = UtilR.Resources.UTexture.get_modulated_icon(texture)
		return texture


class Keys:
	const STATE_OVERLAYS = &"rt_gui.keys.state_overlays"
	const CURRENT_TOOL = &"rt_gui.keys.current_tool"
	const FOLDED_CONTAINERS = &"rt_gui.keys.folded_containers"
	const OVERLAY_DATA = &"rt_gui.keys.overlay_data"
	
	const STATE_GET = &"get_state"
	const STATE_SET = &"set_state"
	const PERSISTENT_DATA_GET = &"get_persistent_data"
	const PERSISTENT_DATA_SET = &"set_persistent_data"
