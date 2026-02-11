@tool
extends RTOverlay

const CollectionSingleton = preload("res://addons/addon_lib/brohd/collections/collection_singleton.gd")

const FileCollection = preload("res://addons/addon_lib/brohd/manager/collection/file_collection.gd")


var right_click_handler := ClickHandlers.RightClickHandler.new()

var settings_helper:ALibRuntime.Settings.SettingHelperJson
var file_collections:Dictionary[String, FileCollection] = {}
var current_collection:CollectionSingleton.CollectionManager.CollectionBase

var collection_manager:= CollectionSingleton.get_manager(CollectionSingleton.CollectionType.STANDARD)

var tools_main_container
var enable_button:Button = PluginButton.new("Object", null, "").get_button()
var tools_controls_hbox:= HBoxContainer.new()
var collections_button:Button

var panel_container:= PanelContainer.new()
var item_list:= ItemList.new()
var item_list_sel_flag:=false

var enabled:bool

func _overlay_ready() -> void:
	_build_nodes()
	collection_manager.collections_updated.connect(_on_collections_updated)

func _on_enable_toggled(state:bool):
	set_enable(state)

func set_enable(state:bool):
	enabled = state
	if enabled:
		panel_container.show()
		tools_controls_hbox.show()
	else:
		panel_container.hide()
		tools_controls_hbox.hide()
	
	tools_main_container.set_anchors_and_offsets_preset.call_deferred(PRESET_BOTTOM_LEFT)

func _on_vp_resized():
	var new_size = Vector2(viewport.get_parent().size.x * 0.6, 64)
	panel_container.custom_minimum_size = new_size

func _resize_toolbelt():
	if item_list.item_count == 0:return
	item_list.custom_minimum_size.y = item_list.get_item_rect(0, false).size.y + (4 * EditorInterface.get_editor_scale())


func _on_item_clicked(idx, _pos, mouse_button):
	if mouse_button == 1:
		#_on_left_click.call_deferred()
		pass
	elif mouse_button == 2:
		if not idx in item_list.get_selected_items():
			item_list.select(idx)
		_on_right_click.call_deferred()

func _on_item_multi_select(_idx:int, _selected:bool):
	if item_list_sel_flag:
		return
	item_list_sel_flag = true
	await get_tree().process_frame
	_on_left_click()
	item_list_sel_flag = false


func _on_left_click():
	RayTool.instance.send_paths(_get_selected_paths())


func _on_right_click():
	var options = ClickHandlers.RightClickHandler.Options.new()
	options.add_option("Remove Asset(s)", _remove_item.bind(item_list.get_selected_items()), ["Clear"])
	options.add_option("Sort/Ascending", _sort_items.bind(true), ["Sort", null])
	options.add_option("Sort/Descending", _sort_items.bind(false), ["Sort", null])
	right_click_handler.display_popup(options)


func _sort_items(ascending:=true): #^ this no longer works, but it would make sense to move to collection
	#var items = _get_current_item_data()
	#item_list.clear()
	item_list.sort_items_by_text()
	if not ascending:
		var items = _get_current_item_paths()
		items.reverse()
		item_list.clear()
		for path in items:
			_add_tool_belt_item(path)
		_save_current_collection()


func _get_current_item_data():
	var data = {}
	for i in range(item_list.item_count):
		data[i] = item_list.get_item_metadata(i)
	return data

func _get_current_item_paths():
	return _get_current_item_data().values()

func _get_selected_paths():
	var paths = []
	for i in item_list.get_selected_items():
		paths.append(item_list.get_item_metadata(i))
	return paths


func _preview_generated(path, preview, _thumbnail, item:int):
	if preview == null:
		if path.ends_with(".tscn"):
			pass #^ get the preview somehow
		return
	item_list.set_item_icon(item, preview)

func _on_tool_belt_get_drag_data(at_position: Vector2):
	var idx = item_list.get_item_at_position(at_position)
	if idx == -1:
		return
	var path = item_list.get_item_metadata(idx)
	return {"type":"item_list", "files":[path], "from":item_list, "from_item":idx}

func _on_tool_belt_can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if not (data.get("type", "") == "files" or data.get("type", "") == "item_list"):
		return false
	var valid = false
	var current_paths = _get_current_item_paths()
	var files = data.get("files")
	var from = data.get("from")
	if from == item_list:
		if files.size() != 1:
			return false
		var to_item = item_list.get_item_at_position(at_position, true)
		if to_item == -1:
			return false
		if item_list.get_item_metadata(to_item) == files[0]:
			return false
		return true
	
	for f in files:
		if not f in current_paths:
			valid = true
			break
	return valid

func _on_tool_belt_drop_data(at_position: Vector2, data: Variant) -> void:
	var from = data.get("from")
	var item_at_pos = item_list.get_item_at_position(at_position, true)
	if from == item_list:
		var from_item = data.get("from_item")
		_move_item(from_item, item_at_pos)
	else:
		var current_paths = _get_current_item_paths()
		var files = data.get("files", [])
		var move_items = item_at_pos != -1
		for path in files:
			if not path in current_paths:
				_add_tool_belt_item(path)
				if move_items:
					print("MOVING %s -> %s" % [item_list.item_count - 1, item_at_pos])
					_move_item(item_list.item_count - 1, item_at_pos, false)
					item_at_pos += 1
		
		_save_current_collection()



func _add_tool_belt_item(asset_path="", icon=null):
	_add_file_to_collection(asset_path)
	item_list.add_icon_item(icon, true)
	var idx = item_list.item_count - 1
	if icon == null:
		EditorInterface.get_resource_previewer().queue_resource_preview(asset_path, self, &"_preview_generated", idx)
		icon = ALibEditor.Singletons.EditorIcons.get_icon("Object")
	item_list.set_item_text(idx, asset_path.get_file().get_basename())
	item_list.set_item_metadata(idx, asset_path)
	
	_resize_toolbelt.call_deferred()

func _move_item(from_idx, to_idx, save:=true):
	item_list.move_item(from_idx, to_idx)
	if current_collection == null:
		return
	current_collection.move_file(from_idx, to_idx)
	if save:
		_save_current_collection()

func _remove_item(idxes:Array):
	idxes.reverse()
	for i in idxes:
		_remove_file_from_collection(item_list.get_item_metadata(i))
		item_list.remove_item(i)
	_save_current_collection()



func _on_collections_updated():
	_load_current_collection()

func _set_current_collection(collection):
	current_collection = collection
	if is_instance_valid(collection):
		collections_button.text = current_collection.get_collection_name()
	_load_current_collection()

func _load_current_collection():
	if not collection_manager.collection_valid(current_collection):
		collections_button.text = "Collections"
		current_collection = null
		return
	
	_refresh_current_collection()
	item_list.clear()
	for path in current_collection.get_file_paths():
		_add_tool_belt_item(path)


func _add_file_to_collection(file_path):
	if current_collection == null: return
	current_collection.new_file(file_path)

func _remove_file_from_collection(file_path):
	if current_collection == null: return
	current_collection.remove_file(file_path)


func _on_collections_pressed():
	var options = ClickHandlers.RightClickHandler.Options.new()
	var collections = collection_manager.collections
	if not collections.is_empty():
		for collection in collections.values():
			options.add_option(collection.get_collection_name(), _set_current_collection.bind(collection))
	
	options.add_option("New Collection", _new_collection, ["Add"])
	
	if not collections.is_empty():
		for collection in collections.values():
			var _name:String = collection.get_collection_name()
			var icons = ["Remove"]
			for i in range(_name.get_slice_count("/")):
				icons.append(null)
			options.add_option("Delete/" + _name, _erase_collection.bind(collection), icons)

	right_click_handler.display_on_control(options, collections_button)

func _new_collection():
	var new_collection = await CollectionSingleton.new_collection_dialog(CollectionSingleton.CollectionType.STANDARD)
	if new_collection == null: return
	print("NEW CURRENT ", current_collection, " valid ", collection_manager.collection_valid(current_collection))
	if not collection_manager.collection_valid(current_collection):
		print("ADDING")
		for path in _get_current_item_paths():
			new_collection.new_file(path)
		collection_manager.save_collection(new_collection)
	
	
	_set_current_collection(new_collection)

func _erase_collection(collection):
	collection_manager.erase_collection(collection)

func _refresh_current_collection():
	current_collection = collection_manager.refresh_collection(current_collection)

func _save_current_collection():
	if collection_manager.collection_valid(current_collection):
		collection_manager.save_collection(current_collection)
		_refresh_current_collection()


func _build_nodes():
	add_child(right_click_handler)
	
	var full_vbox:= VBoxContainer.new()
	add_child(full_vbox)
	full_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	full_vbox.add_theme_constant_override("separation", 0)
	full_vbox.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	
	var spacer = full_vbox.add_spacer(true)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	var bottom_wide_hbox = HBoxContainer.new()
	full_vbox.add_child(bottom_wide_hbox)
	bottom_wide_hbox.mouse_filter = Control.MOUSE_FILTER_STOP #^ this will stop the side panels from passing
	
	bottom_wide_hbox.add_child(panel_container)
	panel_container.mouse_filter = Control.MOUSE_FILTER_STOP
	panel_container.gui_input.connect(func(_event):accept_event())
	panel_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_container.custom_minimum_size = Vector2(0, 64)
	_set_style_box()
	
	
	panel_container.add_child(item_list)
	item_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	#item_list.select_mode = ItemList.SELECT_SINGLE
	item_list.select_mode = ItemList.SELECT_MULTI
	item_list.max_columns = 0
	item_list.icon_mode = ItemList.ICON_MODE_TOP
	item_list.multi_selected.connect(_on_item_multi_select)
	
	item_list.item_clicked.connect(_on_item_clicked)
	#item_list.allow_reselect = true
	item_list.max_text_lines = 2
	item_list.fixed_column_width = 64
	#item_list.allow_rmb_select = true
	item_list.wraparound_items = false
	item_list.set_drag_forwarding(_on_tool_belt_get_drag_data, _on_tool_belt_can_drop_data, _on_tool_belt_drop_data)
	
	
	bottom_wide_hbox.add_spacer(true).mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_wide_hbox.add_spacer(false).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bottom_spacer = Control.new()
	bottom_spacer.mouse_filter = Control.MOUSE_FILTER_STOP
	bottom_spacer.custom_minimum_size.y = 4
	full_vbox.add_child(bottom_spacer) #^ this is to add a small space
	
	panel_container.hide()
	_on_vp_resized()
	viewport.size_changed.connect(_on_vp_resized)
	
	#^ tools hbox
	tools_main_container = MarginContainer.new()
	add_child(tools_main_container)
	tools_main_container.mouse_filter = Control.MOUSE_FILTER_STOP
	ALibRuntime.NodeUtils.NUMarginContainer.set_margins(tools_main_container, 4)
	
	var tools_main_hbox = HBoxContainer.new()
	tools_main_container.add_child(tools_main_hbox)
	tools_main_hbox.size_flags_vertical = Control.SIZE_SHRINK_END
	
	
	enable_button.toggle_mode = true
	enable_button.toggled.connect(_on_enable_toggled)
	enable_button.flat = true
	enable_button.size_flags_vertical = Control.SIZE_SHRINK_END
	tools_main_hbox.add_child(enable_button)
	
	tools_controls_hbox = HBoxContainer.new()
	tools_main_hbox.add_child(tools_controls_hbox)
	tools_controls_hbox.hide()
	
	collections_button = PluginButton.new("FileThumbnail", _on_collections_pressed).get_button()
	collections_button.flat = true
	collections_button.text = "Collections"
	tools_controls_hbox.add_child(collections_button)
	
	tools_main_container.set_anchors_and_offsets_preset.call_deferred(PRESET_BOTTOM_LEFT)#, Control.PRESET_MODE_KEEP_SIZE)


func _set_style_box():
	var base_color = ALibEditor.Utils.UEditorTheme.ThemeColor.get_theme_color(ALibEditor.Utils.UEditorTheme.ThemeColor.Type.BASE)
	var sb = StyleBoxFlat.new()
	sb.bg_color = base_color
	#sb.border_color = Color.TRANSPARENT
	#sb.border_width_bottom = 4
	sb.set_content_margin_all(int(4 * EditorInterface.get_editor_scale()))
	panel_container.add_theme_stylebox_override("panel", sb)


class Keys:
	const COLLECTION_DATA = &"tool_belt.keys.collection_data"
