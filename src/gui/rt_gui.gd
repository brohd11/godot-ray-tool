extends VBoxContainer

const EditorRaycast3D = ALibEditor.Singletons.EditorRaycast3D
const Settings = EditorRaycast3D.Raycast.Settings
const RaycastMode = EditorRaycast3D.Raycast.RaycastMode

const RTClasses = preload("res://addons/ray_tool/src/classes.gd")
const RayTool = RTClasses.RayTool
const ToolBelt = RTClasses.ToolBelt
const UtilsLocal = RTClasses.UtilsLocal

const PluginButton = RTClasses.PluginButton
const VectorContainer = RTClasses.VectorContainer
const Vector3Container = RTClasses.Vector3Container
const LineSlider = RTClasses.LineSlider
const FoldContainer = RTClasses.FoldContainer

enum PlaceMode{
	FREE,
	PLANE,
	TERRAIN_3D
}

var _dock_data:Dictionary
var dock_button:Button

var settings_helper:ALibRuntime.Settings.SettingHelperJson

var ssp_instance:RayTool

var tool_gui_elements:={}
var tool_overlays:={}

var right_click_handler:ClickHandlers.RightClickHandler

var enable_button:Button

var options_button:Button


var scroll_vbox:VBoxContainer

var tool_container:FoldContainer
var tool_option:OptionButton

var raycast_container:FoldContainer
var raycast_option:OptionButton
var align_to_normal_check:CheckBox

var plane_container:FoldContainer
var plane_orientation_option:OptionButton
var plane_direction_container:Vector3Container
var plane_offset_slider:LineSlider

var terrain_3D_container:FoldContainer
var terrain_3D_name_label:Label
var snap_to_terrain_height_check:CheckBox
var use_all_collision_shapes_check:CheckBox

var transform_container:FoldContainer
var rotation_container:Vector3Container
var scale_container:Vector3Container
var position_container:Vector3Container

var randomize_container:FoldContainer
var randomize_rot_container:Vector3Container
var rand_rot_enable_button:Button
var randomize_scale_container:Vector3Container
var rand_scale_enable_button:Button
var randomize_pos_container:Vector3Container
var rand_pos_enable_button:Button

#^ toolbelt

var _asset_tool_belts:= {}

func get_dock_data():
	var data = {}
	var folded_containers = {}
	for fold_con:FoldContainer in _get_fold_containers():
		folded_containers[fold_con.get_title()] = fold_con.is_folded()
	
	data[Keys.FOLDED_CONTAINERS] = folded_containers
	
	data[Keys.CURRENT_TOOL] = _get_current_tool()
	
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

func _ready() -> void:
	_build_nodes()
	
	if not is_instance_valid(RayTool.instance):
		printerr("Plugin not instanced.")
		return
	
	ssp_instance = RayTool.instance
	ssp_instance.gui_instance = self
	
	settings_helper = ALibRuntime.Settings.SettingHelperSingleton.get_file_helper(RayTool.CONFIG_PATH)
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
	
	snap_to_terrain_height_check.set_pressed_no_signal(_get_setting(Settings.TERRAIN_SNAP_TO, true))
	use_all_collision_shapes_check.set_pressed_no_signal(_get_setting(Settings.TERRAIN_USE_ALL_COL, false))
	
	plane_direction_container.set_value_no_signal(_get_setting(Settings.PLANE_DIRECTION, Vector3.UP))
	plane_offset_slider.set_value_no_signal(_get_setting(Settings.PLANE_OFFSET, 0))
	
	randomize_rot_container.set_value_no_signal(_get_setting(Settings.RANDOMIZE_ROTATION, Vector3.ZERO))
	randomize_scale_container.set_value_no_signal(_get_setting(Settings.RANDOMIZE_SCALE, Vector3(1,1,1)))
	
	rand_rot_enable_button.set_pressed_no_signal(_get_setting(Settings.RANDOMIZE_ROTATION_ENABLE, false))
	rand_scale_enable_button.set_pressed_no_signal(_get_setting(Settings.RANDOMIZE_SCALE_ENABLE, false))
	#rand_pos_enable_button.button_pressed = _get_setting(Settings.RANDOMIZE_SCALE_ENABLE, false)
	
	_set_current_tool(tool_option.selected)


func read_plugin_vars():
	enable_button.button_pressed = ssp_instance.signal_enabled
	set_terrain_3D_node(ssp_instance.terrain_3D_node)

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
	ssp_instance.set_current_tool(tool_option.get_item_metadata(index))
	_toggle_tool_gui_elements()


func _get_current_tool(return_path:bool=true):
	var tool = ssp_instance.current_tool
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


func _on_enable_button_toggled(state:bool):
	ssp_instance.set_signal_enabled(state)




func _on_set_terrain_3D_pressed():
	ssp_instance.set_terrain_3D_node()

func set_terrain_3D_node(node:Node):
	if not is_instance_valid(node):
		terrain_3D_name_label.text = "Null"
		return
	terrain_3D_name_label.text = node.name
	var path = EditorInterface.get_edited_scene_root().get_path_to(node)
	terrain_3D_name_label.tooltip_text = path

func _on_options_button_pressed():
	var options = ClickHandlers.RightClickHandler.Options.new()
	options.add_option("DockManager",dock_button.pressed.emit,["MakeFloating"])
	right_click_handler.display_on_control(options, options_button)
	pass

func _update_buttons():
	
	
	pass

func change_mode(new_mode:RaycastMode) -> void:
	raycast_option.selected = new_mode as int
	terrain_3D_container.hide()
	plane_container.hide()
	_toggle_tool_gui_elements()

	#set_grid_visible(false)
	
	if new_mode == RaycastMode.FREE:
		#plugin.gui_instance.surface_container.show()
		pass
		
	elif new_mode == RaycastMode.PLANE:
		plane_container.show()
		pass
		#plugin.gui_instance.plane_container.show()
		#if snapping_enabled:
			#show_grid = true
			#set_grid_visible(grid_display_enabled)
		
		#^r FILL
		#plugin.gui_instance.plane_container.show()
		#plugin.gui_instance.chance_to_spawn_container.show()
		#if snapping_enabled:
			#show_grid = true
			##set_grid_visible(grid_display_enabled)
	elif new_mode == RaycastMode.TERRAIN_3D:
		terrain_3D_container.show()
	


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



func _get_fold_containers():
	var containers = []
	for c in scroll_vbox.get_children():
		if c is FoldContainer:
			containers.append(c)
	return containers


func _on_mouse_entered_viewport(viewport):
	return
	#if not enable_button.button_pressed:
		#return
	#var tool_belt = _asset_tool_belts.get(viewport)
	#tool_belt.show()

func _on_mouse_exited_viewport(viewport:Viewport):
	return
	#var current_tool_belt = _asset_tool_belts.get(viewport) as Control
	#var panel = current_tool_belt.panel_container
	#print(panel.get_rect())
	#print(panel.get_local_mouse_position())
	#var panel_rect = panel.get_rect()
	#panel_rect.position.x = 0
	#if panel_rect.has_point(panel.get_local_mouse_position()):
		#print("ABORT")
		#return
	#print("HIDE")
	#for tool_belt in _asset_tool_belts.values():
		#tool_belt.hide()

func _on_mouse_exited_tool_belt(viewport:Viewport):
	return
	#print(viewport.get_visible_rect())
	#print(DisplayServer.mouse_get_position())
	#if viewport.get_visible_rect().has_point(DisplayServer.mouse_get_position()):
		#return
	#for tool_belt in _asset_tool_belts.values():
		#tool_belt.hide()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		#_remove_viewport_guis()
		_remove_overlays()


func _create_viewport_guis():
	for i in range(4):
		var viewport = EditorInterface.get_editor_viewport_3d(i)
		var viewport_control = EditorRaycast3D.get_viewport_control(i)
		
		var tool_belt = ToolBelt.new()
		tool_belt.viewport = viewport
		tool_belt.item_selected.connect(RayTool.instance.send_paths)
		_asset_tool_belts[viewport] = tool_belt
		
		var target_index = 0
		while target_index < viewport_control.get_child_count():
			var child = viewport_control.get_child(target_index)
			if not child is EditorRaycast3D.Intercept3D:
				break
			target_index += 1
		
		viewport_control.add_child(tool_belt)
		viewport_control.move_child(tool_belt, target_index)
		
		viewport_control.mouse_entered.connect(_on_mouse_entered_viewport.bind(viewport))
		viewport_control.mouse_exited.connect(_on_mouse_exited_viewport.bind(viewport))
		tool_belt.panel_container.mouse_exited.connect(_on_mouse_exited_tool_belt.bind(viewport))

func _remove_viewport_guis():
	for i in range(4):
		var viewport_control = EditorRaycast3D.get_viewport_control(i)
		for c in viewport_control.get_children():
			if c is ToolBelt:
				c.queue_free()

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



func _build_nodes():
	if is_instance_valid(enable_button):
		return
	
	#_create_viewport_guis()
	
	right_click_handler = ClickHandlers.RightClickHandler.new()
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
	scroll_vbox.add_child(raycast_container)
	raycast_container.set_title("Raycast")
	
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
	align_to_normal_check.toggled.connect(func(tog):settings_helper.set_setting(Settings.ALIGN_TO_NORMAL, tog))
	raycast_container.add_content(align_to_normal_check)
	
	
	
	
	
	
	
	#tool_container = FoldContainer.new()
	
	
	
	
	#tool_container.set_title("Tools")
	#scroll_vbox.add_child(tool_container)
	#tool_container.add_content(_get_tools_options())
	
	
	
	
	
	
	
	plane_container = FoldContainer.new()
	plane_container.set_title("Plane")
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
	
	var plane_position_hbox = HBoxContainer.new()
	var plane_pos_label = Label.new()
	plane_pos_label.text = "Offset"
	plane_pos_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plane_position_hbox.add_child(plane_pos_label)
	plane_offset_slider = LineSlider.new()
	plane_offset_slider.step = 0.25
	plane_offset_slider.show_slider = false
	plane_offset_slider.min_value = -64
	plane_offset_slider.max_value = 64
	plane_offset_slider.allow_greater = true
	plane_offset_slider.allow_lesser = true
	plane_offset_slider.suffix = "m"
	plane_offset_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plane_position_hbox.add_child(plane_offset_slider)
	plane_offset_slider.value_changed.connect(_on_plane_offset_changed)
	var plane_pos_reset_button = PluginButton.new("Reload", plane_offset_slider.set_value.bind(0), "Reset values.").get_button()
	plane_position_hbox.add_child(plane_pos_reset_button)
	
	plane_container.add_content(plane_position_hbox)
	
	
	
	
	terrain_3D_container = FoldContainer.new()
	terrain_3D_container.set_title("Terrain 3D")
	scroll_vbox.add_child(terrain_3D_container)
	
	var terrain_3D_hbox = HBoxContainer.new()
	terrain_3D_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var terrain_3d_button = PluginButton.new(_get_terrain_icon(), _on_set_terrain_3D_pressed).get_button()
	terrain_3D_hbox.add_child(terrain_3d_button)
	terrain_3d_button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	terrain_3d_button.text = ""
	if terrain_3d_button.icon == null:
		terrain_3d_button.text = "Set Terrain 3D"
	
	terrain_3D_name_label = Label.new()
	terrain_3D_hbox.add_child(terrain_3D_name_label)
	terrain_3D_name_label.text = "Set Terrain 3D Node"
	terrain_3D_name_label.mouse_filter = Control.MOUSE_FILTER_STOP
	terrain_3D_name_label.add_theme_stylebox_override("normal", label_sb)
	terrain_3D_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	terrain_3D_container.add_content(terrain_3D_hbox)
	
	snap_to_terrain_height_check = CheckBox.new()
	snap_to_terrain_height_check.text = "Snap to Terrain"
	snap_to_terrain_height_check.toggled.connect(func(state):settings_helper.set_setting(Settings.TERRAIN_SNAP_TO, state))
	terrain_3D_container.add_content(snap_to_terrain_height_check)
	
	use_all_collision_shapes_check = CheckBox.new()
	use_all_collision_shapes_check.text = "Use All Collision Shapes"
	use_all_collision_shapes_check.toggled.connect(func(state):settings_helper.set_setting(Settings.TERRAIN_USE_ALL_COL, state))
	terrain_3D_container.add_content(use_all_collision_shapes_check)
	
	
	transform_container = FoldContainer.new()
	transform_container.set_title("Transform")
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
	
	transform_container.set_folded(true)
	
	randomize_container = FoldContainer.new()
	randomize_container.set_title("Randomize")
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





static func _get_terrain_icon():
	var icon_path = "res://addons/terrain_3d/icons/terrain3d.svg"
	if FileAccess.file_exists(icon_path):
		return load(icon_path)


class Keys:
	const CURRENT_TOOL = &"CURRENT_TOOL"
	const FOLDED_CONTAINERS = &"FOLDED_CONTAINERS"
