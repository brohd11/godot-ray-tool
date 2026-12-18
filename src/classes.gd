
const RayTool = preload("res://addons/ray_tool/plugin.gd")
const Gui = preload("res://addons/ray_tool/src/gui/rt_gui.gd")
const ToolBelt = preload("res://addons/ray_tool/src/gui/tool_belt.gd")
const UtilsLocal = preload("res://addons/ray_tool/src/util/utils_local.gd")


const LineSlider = preload("uid://dgkq7atn21a7j") #! resolve UIRuntime.LineSlider
const FoldContainer = preload("uid://cired8e0beo1l") #! resolve UIRuntime.FoldContainer
const PluginButton = preload("uid://redtm8tuamgm") #! resolve UIPlugin.PluginButton
const VectorContainer = preload("uid://dmxa5afpv756t") #! resolve UIRuntime.VectorContainer
const Vector3Container = VectorContainer.Vector3Container
const SetNodeContainer = preload("uid://bu0fnn4xu58hp") #! resolve UIPlugin.SetNodeContainer
const EditorIcons = preload("uid://viocyrti6wce") #! resolve UIPlugin.EditorIcons
const LineSubmit = preload("uid://vtkuh2gtwy1b") #! resolve Dialogs.Handlers.LineSubmit
const Confirmation = preload("uid://dwhlbgevd62gg") #! resolve Dialogs.Handlers.Confirmation

class Shaders:
	const CURSOR_PLANE = preload("res://addons/ray_tool/src/util/cursor_plane.gdshader")
	const CURSOR_TERRAIN = preload("res://addons/ray_tool/src/util/cursor_terrain.gdshader")
	const GRID_PLANE = preload("res://addons/ray_tool/src/util/grid_plane.gdshader")
	const GRID_TERRAIN = preload("res://addons/ray_tool/src/util/grid_terrain.gdshader")

class Tools:
	const StandardPlace = preload("res://addons/ray_tool/src/tool/standard_place.gd")
	const MultiMeshPlace = preload("res://addons/ray_tool/src/tool/multimesh.gd")
