
const RayTool = preload("res://addons/ray_tool/plugin.gd")
const Gui = preload("res://addons/ray_tool/src/gui/rt_gui.gd")
const ToolBelt = preload("res://addons/ray_tool/src/gui/tool_belt.gd")
const UtilsLocal = preload("res://addons/ray_tool/src/util/utils_local.gd")

const GRID_PLANE_MATERIAL = preload("res://addons/ray_tool/src/util/grid.gdshader")
const GRID_TERRAIN_MATERIAL = preload("res://addons/ray_tool/src/util/grid_terrain.gdshader")
const CURSOR_TEXTURE = preload("res://addons/ray_tool/src/util/cursor.tres")


const LineSlider = ALibRuntime.UICustom.LineSlider
const FoldContainer = ALibRuntime.UICustom.FoldContainer
const PluginButton = ALibEditor.UIHelpers.Buttons.PluginButton
const VectorContainer = ALibRuntime.UICustom.VectorContainer
const Vector3Container = VectorContainer.Vector3Container


class Tools:
	const StandardPlace = preload("res://addons/ray_tool/src/tool/standard_place.gd")
	const MultiMeshPlace = preload("res://addons/ray_tool/src/tool/multimesh.gd")
