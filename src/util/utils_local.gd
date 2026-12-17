
const RTClasses = preload("res://addons/ray_tool/src/classes.gd")
const RayTool = RTClasses.RayTool

const PluginButton = RTClasses.PluginButton
const VectorContainer = RTClasses.VectorContainer
const Vector3Container = RTClasses.Vector3Container
const LineSlider = RTClasses.LineSlider
const FoldContainer = RTClasses.FoldContainer

static var preview_material:StandardMaterial3D

static func get_preview_material():
	#if is_instance_valid(preview_material):
		#return preview_material
	preview_material = StandardMaterial3D.new()
	preview_material.albedo_color = Color.CADET_BLUE
	preview_material.albedo_color.a = 0.7
	preview_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return preview_material

static func get_scene_node_path(node): # untyped: a freed Node errors on a typed param
	var editor_scene_root = EditorInterface.get_edited_scene_root()
	if is_instance_valid(editor_scene_root) and is_instance_valid(node):
		#if node == editor_scene_root or node.owner == editor_scene_root: #^ this should be fine to remove, you may want to place under editable for example
		if editor_scene_root.is_ancestor_of(node):
			return NodePath(editor_scene_root.get_path_to(node))
	return ""

static func scene_has_node_path(node_path:NodePath):
	if is_instance_valid(EditorInterface.get_edited_scene_root()):
		return EditorInterface.get_edited_scene_root().has_node(node_path)
	return false

static func get_node_by_path(node_path:NodePath):
	if is_instance_valid(EditorInterface.get_edited_scene_root()):
		return EditorInterface.get_edited_scene_root().get_node_or_null(node_path)


static func instance_file(file_path:String):
	var res = load(file_path)
	if res is PackedScene:
		return res.instantiate()
	elif res is Mesh:
		var mesh_instance = MeshInstance3D.new()
		mesh_instance.mesh = res
		mesh_instance.name = file_path.get_file().get_basename()
		return mesh_instance
	printerr("Unsupported file: %s" % file_path)
	return null

static func is_file_node3D(file_path:String):
	var file_type = EditorInterface.get_resource_filesystem().get_file_type(file_path)
	if file_type == "PackedScene":
		if not file_path.ends_with(".tscn"):
			return true #^ if not tscn, just send it
		else:
			var root = UtilR.Resources.Read.Tscn.get_root_type(file_path, true)
			if ClassDB.is_parent_class(root, "Node3D"):
				return true
			else:
				return false
		
	elif ClassDB.is_parent_class(file_type, "Mesh"):
		return true
	elif file_type == "Script": #^ could handle these too
		pass
	
	return false

static func get_selected_nodes():
	var editor_sel = EditorInterface.get_selection()
	return editor_sel.get_selected_nodes()

static func get_single_sel_node():
	var nodes = get_selected_nodes()
	if nodes.size() != 1:
		printerr("Pick one node.")
		return
	return nodes[0]

static func editor_grab_focus():
	if not EditorInterface.get_base_control().get_window().has_focus():
		EditorInterface.get_base_control().get_window().grab_focus()

static func check_terrain_3D_node(node):
	if not EditorInterface.is_plugin_enabled(Keys.TERRAIN_3D_PLUGIN_NAME):
		return false
	return node.get_class() == Keys.TERRAIN_3D

static func is_node3d_editor_open() -> bool:
	var viewport := EditorInterface.get_editor_viewport_3d(0)
	if viewport == null:
		return false
	var container := viewport.get_parent()
	return container is CanvasItem and container.is_visible_in_tree()

static func get_vector_container(type:VectorContainer.Mode=VectorContainer.Mode.POSITION, default_val=null):
	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 0)
	var hbox = HBoxContainer.new()
	vbox.add_child(hbox)
	var label = Label.new()
	label.text = "Position"
	if type == VectorContainer.Mode.ROTATION:
		label.text = "Rotation"
	elif type == VectorContainer.Mode.SCALE:
		label.text = "Scale"
	elif type == VectorContainer.Mode.DIRECTION:
		label.text = "Direction"
	
	hbox.add_child(label)
	hbox.add_spacer(false)
	var en_button = CheckBox.new()
	en_button.text = "Enable"
	hbox.add_child(en_button)
	en_button.hide()
	
	var vector_container = VectorContainer.vector3(type)
	vbox.add_child(vector_container)
	if default_val == null:
		default_val = Vector3.ZERO
		if type == VectorContainer.Mode.SCALE:
			default_val = Vector3(1,1,1)
		elif type == VectorContainer.Mode.DIRECTION:
			default_val = Vector3.UP
	
	var reset_button = PluginButton.new("Reload", vector_container.set_value.bind(default_val), "Reset values.").get_button()
	hbox.add_child(reset_button)
	
	return { Keys.ROOT:vbox, Keys.VECTOR: vector_container, Keys.ENABLE: en_button }

static func get_slider_container(text:="", value_changed_call=null, default_val=null):
	var hbox = HBoxContainer.new()
	hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var label = Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(label)
	var slider = LineSlider.new()
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hbox.add_child(slider)
	slider.value_changed.connect(value_changed_call)
	if default_val == null:
		default_val = 0
	var reset_button = PluginButton.new("Reload", slider.set_value.bind(default_val), "Reset values.").get_button()
	hbox.add_child(reset_button)
	return {Keys.ROOT: hbox, Keys.SLIDER:slider, Keys.RESET:reset_button}


class Keys:
	const ROOT = &"utils_local.keys.root"
	const VECTOR = &"utils_local.keys.vector"
	const ENABLE = &"utils_local.keys.enable"
	const RESET = &"utils_local.keys.reset"
	const SLIDER = &"utils_local.keys.slider"
	
	
	const TERRAIN_3D_PLUGIN_NAME = "terrain_3d"
	const TERRAIN_3D = "Terrain3D"
