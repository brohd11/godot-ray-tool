class_name RTOverlay
extends Control

const RTClasses = preload("res://addons/ray_tool/src/classes.gd")
const RayTool = RTClasses.RayTool
const UtilsLocal = RTClasses.UtilsLocal

const RTEvent = RTClasses.RayTool.RTEvent

const PluginButton = RTClasses.PluginButton
const VectorContainer = RTClasses.VectorContainer
const Vector3Container = RTClasses.Vector3Container
const LineSlider = RTClasses.LineSlider
const FoldContainer = RTClasses.FoldContainer

var viewport:Viewport

signal rt_event(_rt_event)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_overlay_ready()

func _overlay_ready():
	
	pass

func _emit_event(_rt_event:RTEvent):
	rt_event.emit(_rt_event)

func _get_viewport_index():
	for i in range(4):
		if EditorInterface.get_editor_viewport_3d(i) == viewport:
			return i
	return -1

func get_state() -> Dictionary:
	return {}

func set_state(_state:Dictionary):
	return

func get_persistent_data():
	return

func set_persistent_data(data:Dictionary):
	pass
