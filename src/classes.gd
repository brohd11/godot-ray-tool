
const RayTool = preload("res://addons/ray_tool/plugin.gd")
const Gui = preload("res://addons/ray_tool/src/gui/rt_gui.gd")
const ToolBelt = preload("res://addons/ray_tool/src/gui/tool_belt.gd")
const UtilsLocal = preload("res://addons/ray_tool/src/util/utils_local.gd")


const LineSlider = ALibRuntime.UICustom.LineSlider
const FoldContainer = ALibRuntime.UICustom.FoldContainer
const PluginButton = ALibEditor.UIHelpers.Buttons.PluginButton
const VectorContainer = ALibRuntime.UICustom.VectorContainer
const Vector3Container = VectorContainer.Vector3Container
const SetNodeContainer = ALibEditor.UIHelpers.SetNodeContainer

class Shaders:
	const CURSOR_PLANE = preload("res://addons/ray_tool/src/util/cursor_plane.gdshader")
	const CURSOR_TERRAIN = preload("res://addons/ray_tool/src/util/cursor_terrain.gdshader")
	const GRID_PLANE = preload("res://addons/ray_tool/src/util/grid_plane.gdshader")
	const GRID_TERRAIN = preload("res://addons/ray_tool/src/util/grid_terrain.gdshader")

class Tools:
	const StandardPlace = preload("res://addons/ray_tool/src/tool/standard_place.gd")
	const MultiMeshPlace = preload("res://addons/ray_tool/src/tool/multimesh.gd")
