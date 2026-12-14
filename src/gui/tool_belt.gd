@tool
extends RTOverlay

const CollectionContainer = preload("uid://xet37p8u2gvo") #! resolve Collections.CollectionContainer
const CollectionPanel = preload("uid://c87w1a3d745fa") #! resolve Collections.CollectionPanel
const EditorPreviewAdapter = preload("res://addons/_lib/collections/src/class/editor_preview_adapter.gd") #! resolve Collections.EditorPreviewAdapter

var right_click_handler := UtilR.Nodes.PopupMenus.Placer.new()
var collection_container = CollectionContainer.new()

var tools_main_container:MarginContainer
var enable_button:Button = PluginButton.new("Object", null, "").get_button()
var collections_button:Button = PluginButton.new("FileThumbnail", null, "").get_button()
var tools_controls_hbox:= HBoxContainer.new()

var enabled:bool

func get_persistent_data():
	var data = {}
	var current_collection = collection_container.get_current_collection_name()
	if current_collection != null:
		data[Data.CURRENT_COLLECTION] = current_collection
	return data

func set_persistent_data(data:Dictionary):
	var current_collection = data.get(Data.CURRENT_COLLECTION)
	if current_collection != null:
		collection_container.set_current_collection_by_name(current_collection)

func _overlay_ready() -> void:
	_build_nodes()

func _on_enable_toggled(state:bool):
	set_enable(state)

func set_enable(state:bool):
	enabled = state
	if enabled:
		collection_container.show()
		tools_controls_hbox.show()
	else:
		collection_container.hide()
		tools_controls_hbox.hide()
	
	tools_main_container.set_anchors_and_offsets_preset.call_deferred(PRESET_BOTTOM_LEFT)


func _on_left_click():
	RayTool.instance.send_paths(collection_container.get_selected_paths())

func _on_right_click():
	var options = UtilR.Nodes.PopupMenus.Placer.Options.new()
	options.add_option("Remove Asset(s)", collection_container.remove_item.bind(collection_container.get_selected_indexes()), ["Clear"])
	right_click_handler.display_popup(options)

func _on_collections_button_pressed():
	var options = CollectionPanel.get_collections_options(collection_container)
	right_click_handler.display_on_control(options, collections_button)

func _update_collections_button():
	var display_name = collection_container.get_current_collection_display_name()
	collections_button.text = display_name
	collections_button.tooltip_text = display_name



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
	
	collection_container.viewport = viewport
	bottom_wide_hbox.add_child(collection_container)
	EditorPreviewAdapter.attach(collection_container)
	collection_container.current_collection_changed.connect(_update_collections_button)
	collection_container.left_clicked.connect(_on_left_click)
	collection_container.right_clicked.connect(_on_right_click)
	
	
	bottom_wide_hbox.add_spacer(true).mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_wide_hbox.add_spacer(false).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bottom_spacer = Control.new()
	bottom_spacer.mouse_filter = Control.MOUSE_FILTER_STOP
	bottom_spacer.custom_minimum_size.y = 4
	full_vbox.add_child(bottom_spacer) #^ this is to add a small space
	
	collection_container.hide()
	
	#^ tools hbox
	tools_main_container = MarginContainer.new()
	add_child(tools_main_container)
	tools_main_container.mouse_filter = Control.MOUSE_FILTER_STOP
	UtilR.Nodes.Margin.set_margins(tools_main_container, 4)
	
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
	tools_controls_hbox.size_flags_vertical = Control.SIZE_SHRINK_END
	tools_controls_hbox.hide()
	
	collections_button.flat = true
	collections_button.pressed.connect(_on_collections_button_pressed)
	collections_button.size_flags_vertical = Control.SIZE_SHRINK_END
	tools_controls_hbox.add_child(collections_button)
	_update_collections_button()
	
	tools_main_container.set_anchors_and_offsets_preset.call_deferred(PRESET_BOTTOM_LEFT)#, Control.PRESET_MODE_KEEP_SIZE)

class Data:
	const CURRENT_COLLECTION = &"tool_belt.data.current_collection"
