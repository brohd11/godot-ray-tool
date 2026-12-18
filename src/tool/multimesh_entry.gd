@tool
extends PanelContainer
## One MultiMesh target in the MultiMesh tool's list: node, enable, per-mesh density and min distance.
## Data lives in plain vars so it can be set before the controls are ready; _ready pushes it to the controls.

const RTClasses = preload("res://addons/ray_tool/src/classes.gd")
const UtilsLocal = RTClasses.UtilsLocal
const SetNodeContainer = RTClasses.SetNodeContainer
const PluginButton = RTClasses.PluginButton

const DEFAULT_DENSITY = 1.0
const DEFAULT_MIN_DISTANCE = 0.1

var density:float = DEFAULT_DENSITY
var min_distance:float = DEFAULT_MIN_DISTANCE
var enabled:bool = true
var folded:bool = false

var _node:MultiMeshInstance3D

var _fold_button:Button
var _enable_check:CheckBox
var _body:MarginContainer
var _set_node_container:SetNodeContainer
var _density_slider
var _min_distance_slider

signal remove_requested
signal node_set(node)


func _ready() -> void:
	var theme = EditorInterface.get_editor_theme()
	add_theme_stylebox_override("panel", theme.get_stylebox("panel", "ItemList"))
	size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 0)
	add_child(vbox)

	var header = HBoxContainer.new()
	vbox.add_child(header)

	_fold_button = Button.new()
	_fold_button.flat = true
	_fold_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_fold_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fold_button.clip_text = true
	_fold_button.icon = theme.get_icon("MultiMeshInstance3D", "EditorIcons")
	_fold_button.focus_mode = Control.FOCUS_NONE
	_fold_button.pressed.connect(func(): set_folded(not folded))
	header.add_child(_fold_button)

	_enable_check = CheckBox.new()
	_enable_check.tooltip_text = "Paint into this MultiMesh."
	_enable_check.focus_mode = Control.FOCUS_NONE
	_enable_check.toggled.connect(func(state): enabled = state)
	header.add_child(_enable_check)

	var remove_button = PluginButton.new("Remove", func(): remove_requested.emit(), "Remove from list.").get_button()
	remove_button.flat = true
	header.add_child(remove_button)

	_body = MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_bottom"]:
		_body.add_theme_constant_override(side, 4)
	vbox.add_child(_body)
	var body_vbox = VBoxContainer.new()
	_body.add_child(body_vbox)

	_set_node_container = SetNodeContainer.new()
	_set_node_container.node_type = "MultiMeshInstance3D"
	_set_node_container.node_set.connect(_on_container_node_set)
	body_vbox.add_child(_set_node_container)

	var density_data = UtilsLocal.get_slider_container("Density", func(v): density = v, DEFAULT_DENSITY)
	_density_slider = density_data.get(UtilsLocal.Keys.SLIDER)
	_density_slider.tooltip_text = "Instances per square metre (Scatter fills the cursor to this; Precise uses it as pick weight)."
	_density_slider.step = 0.05
	_density_slider.show_slider = false
	_density_slider.min_value = 0
	_density_slider.max_value = 100
	_density_slider.allow_greater = true
	_density_slider.allow_lesser = false
	_density_slider.suffix = "/m²"
	body_vbox.add_child(density_data.get(UtilsLocal.Keys.ROOT))

	var min_dist_data = UtilsLocal.get_slider_container("Min Distance", func(v): min_distance = v, DEFAULT_MIN_DISTANCE)
	_min_distance_slider = min_dist_data.get(UtilsLocal.Keys.SLIDER)
	_min_distance_slider.tooltip_text = "Closest any instance in the list may be to one of this MultiMesh."
	_min_distance_slider.step = 0.01
	_min_distance_slider.show_slider = false
	_min_distance_slider.min_value = 0
	_min_distance_slider.max_value = 10
	_min_distance_slider.allow_greater = true
	_min_distance_slider.allow_lesser = false
	_min_distance_slider.suffix = "m"
	body_vbox.add_child(min_dist_data.get(UtilsLocal.Keys.ROOT))

	_apply_to_controls.call_deferred() # SetNodeContainer builds its button in its own _ready


func _apply_to_controls():
	if not is_node_ready():
		return
	_enable_check.set_pressed_no_signal(enabled)
	_density_slider.set_value_no_signal(density)
	_min_distance_slider.set_value_no_signal(min_distance)
	_body.visible = not folded
	if _set_node_container.is_node_ready():
		_set_node_container.set_node(_node)
	_update_title()

func _update_title():
	if not is_node_ready():
		return
	_fold_button.text = _node.name if is_instance_valid(_node) else "Unset"
	_fold_button.tooltip_text = String(UtilsLocal.get_scene_node_path(_node))


func _on_container_node_set(node):
	_node = node
	_update_title()
	node_set.emit(node)


func get_node_target() -> MultiMeshInstance3D:
	return _node if is_instance_valid(_node) else null

func set_node_target(node:MultiMeshInstance3D):
	_node = node
	_apply_to_controls()

func is_enabled() -> bool:
	return enabled

## Has a node with a MultiMesh resource to write into.
func is_usable() -> bool:
	return is_instance_valid(_node) and _node.is_inside_tree() and is_instance_valid(_node.multimesh)

func set_folded(state:bool):
	folded = state
	if is_node_ready():
		_body.visible = not folded


func to_dict() -> Dictionary:
	return {
		Data.NODE_PATH: String(UtilsLocal.get_scene_node_path(_node)),
		Data.ENABLED: enabled,
		Data.DENSITY: density,
		Data.MIN_DISTANCE: min_distance,
		Data.FOLDED: folded,
	}

func from_dict(data:Dictionary):
	var path = data.get(Data.NODE_PATH, "")
	var node = UtilsLocal.get_node_by_path(path) if path != "" else null
	_node = node if node is MultiMeshInstance3D else null
	enabled = data.get(Data.ENABLED, true)
	density = data.get(Data.DENSITY, DEFAULT_DENSITY)
	min_distance = data.get(Data.MIN_DISTANCE, DEFAULT_MIN_DISTANCE)
	folded = data.get(Data.FOLDED, false)
	_apply_to_controls()


class Data:
	const NODE_PATH = &"multimesh_entry.data.node_path"
	const ENABLED = &"multimesh_entry.data.enabled"
	const DENSITY = &"multimesh_entry.data.density"
	const MIN_DISTANCE = &"multimesh_entry.data.min_distance"
	const FOLDED = &"multimesh_entry.data.folded"
