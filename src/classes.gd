
const RayTool = preload("res://addons/ray_tool/plugin.gd")
const Gui = preload("res://addons/ray_tool/src/gui/rt_gui.gd")
const ToolBelt = preload("res://addons/ray_tool/src/gui/tool_belt.gd")
const UtilsLocal = preload("res://addons/ray_tool/src/util/utils_local.gd")


const LineSlider = preload("uid://dgkq7atn21a7j") #! resolve ALibRuntime.UICustom.LineSlider
const FoldContainer = preload("uid://cired8e0beo1l") #! resolve ALibRuntime.UICustom.FoldContainer
const PluginButton = preload("uid://cwiqk1fttu0sy").PluginButton #! resolve ALibEditor.UIHelpers.Buttons.PluginButton
const VectorContainer = preload("uid://dmxa5afpv756t") #! resolve ALibRuntime.UICustom.VectorContainer
const Vector3Container = VectorContainer.Vector3Container
const SetNodeContainer = preload("uid://hadeagqc3elw") #! resolve ALibEditor.UIHelpers.SetNodeContainer
const EditorIcons = preload("uid://viocyrti6wce") #! resolve PluginUI.EditorIcons

class Shaders:
	const CURSOR_PLANE = preload("res://addons/ray_tool/src/util/cursor_plane.gdshader")
	const CURSOR_TERRAIN = preload("res://addons/ray_tool/src/util/cursor_terrain.gdshader")
	const GRID_PLANE = preload("res://addons/ray_tool/src/util/grid_plane.gdshader")
	const GRID_TERRAIN = preload("res://addons/ray_tool/src/util/grid_terrain.gdshader")

class Tools:
	const StandardPlace = preload("res://addons/ray_tool/src/tool/standard_place.gd")
	const MultiMeshPlace = preload("res://addons/ray_tool/src/tool/multimesh.gd")
