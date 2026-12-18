extends RayToolBase

const EditorIcons = RTClasses.EditorIcons
const MultiMeshEntry = preload("res://addons/ray_tool/src/tool/multimesh_entry.gd")
const LineSubmit = RTClasses.LineSubmit
const Confirmation = RTClasses.Confirmation

enum Placement {
	PRECISE, ## place exactly at the mouse hit
	SCATTER, ## fill the cursor area to each entry's density
}

const SCATTER_MAX_TRIES_PER_FRAME = 64

var mm_container:FoldContainer
var _sets_option:OptionButton
var _placement_option:OptionButton
var _entries_vbox:VBoxContainer

var placement:Placement = Placement.PRECISE
## Saved sets ("brushes"). The active one lives in the UI; _store_current_set() writes it back here.
var _sets:Array = []
var _current_set:int = 0
## State to apply once the GUI exists (set_state can run before get_gui_elements).
var _pending_state = null

var _mouse_pressed:=false


func get_tool_name():
	return "MultiMesh"

func get_tool_icon():
	return EditorIcons.get_icon_white("MultiMeshInstance3D")

## Paints the MultiMesh's own mesh, so Current Assets is unused (and no asset is required).
func _uses_current_assets() -> bool:
	return false

func _init_callback():
	asset_preview_cursor = false


#region Keys

const CURSOR_KEY_DOWN = "BracketLeft"
const CURSOR_KEY_UP = "BracketRight"

## Adds [ / ] (cursor size) on top of the base keys. Echo is allowed so holding keeps resizing.
func handle_key_input(event:InputEvent) -> EventType:
	if event is InputEventKey and event.is_pressed():
		var key = event.as_text_keycode()
		if key == CURSOR_KEY_DOWN or key == CURSOR_KEY_UP:
			return EventType.CUSTOM
	return super(event)

func intercept_handled_event(event_type:EventType, event:InputEvent, viewport:Viewport):
	if event_type == EventType.CUSTOM and event is InputEventKey:
		var key = event.as_text_keycode()
		if key == CURSOR_KEY_DOWN:
			rt_event.emit(RTEvent.CURSOR_SIZE_DECREASE)
			return
		elif key == CURSOR_KEY_UP:
			rt_event.emit(RTEvent.CURSOR_SIZE_INCREASE)
			return
	super(event_type, event, viewport)

#endregion


#region GUI

func get_gui_elements():
	# A rebuilt dock calls this again: carry the current list over.
	var state = _pending_state
	if state == null and is_instance_valid(_entries_vbox):
		state = get_state()
	_pending_state = null

	mm_container = FoldContainer.new()
	mm_container.set_title("MultiMesh")
	mm_container.set_icon(get_tool_icon())

	var sets_hbox = HBoxContainer.new()
	_sets_option = OptionButton.new()
	_sets_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sets_option.clip_text = true
	_sets_option.tooltip_text = "MultiMesh set: its MultiMeshes, their settings and the placement mode."
	_sets_option.item_selected.connect(_on_set_selected)
	sets_hbox.add_child(_sets_option)
	for b in [
		PluginButton.new("Add", _on_new_set_pressed, "New set.").get_button(),
		PluginButton.new("Edit", _on_rename_set_pressed, "Rename set.").get_button(),
		PluginButton.new("Remove", _on_delete_set_pressed, "Delete set.").get_button(),
	]:
		b.flat = true
		sets_hbox.add_child(b)
	mm_container.add_content(sets_hbox)

	var placement_hbox = HBoxContainer.new()
	var placement_label = Label.new()
	placement_label.text = "Placement"
	placement_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	placement_hbox.add_child(placement_label)
	_placement_option = OptionButton.new()
	_placement_option.add_item("Precise", Placement.PRECISE)
	_placement_option.add_item("Scatter", Placement.SCATTER)
	var erase_mod = "Cmd" if OS.has_feature("macos") else "Ctrl"
	_placement_option.tooltip_text = "Precise: place at the mouse hit.\nScatter: fill the cursor radius to each MultiMesh's density.\n%s+drag: erase within the cursor.\n[ / ]: cursor size." % erase_mod
	_placement_option.item_selected.connect(func(idx): placement = _placement_option.get_item_id(idx))
	placement_hbox.add_child(_placement_option)
	mm_container.add_content(placement_hbox)

	_entries_vbox = VBoxContainer.new()
	mm_container.add_content(_entries_vbox)

	var add_button = PluginButton.new("Add", _on_add_pressed, "Add the selected MultiMeshInstance3D nodes, or an empty entry.").get_button()
	add_button.text = "Add MultiMesh"
	mm_container.add_content(add_button)

	_apply_state(state if state != null else {})

	return [mm_container]

func _sync_placement_option():
	if is_instance_valid(_placement_option):
		_placement_option.select(_placement_option.get_item_index(placement))

func _get_entries() -> Array:
	if not is_instance_valid(_entries_vbox):
		return []
	return _entries_vbox.get_children().filter(func(c): return c is MultiMeshEntry and not c.is_queued_for_deletion())

func _add_entry(node:MultiMeshInstance3D=null) -> MultiMeshEntry:
	var entry = MultiMeshEntry.new()
	entry.set_node_target(node)
	entry.remove_requested.connect(func(): entry.queue_free())
	entry.node_set.connect(func(_n): _clear_selection())
	_entries_vbox.add_child(entry)
	return entry

func _clear_entries():
	for e in _get_entries():
		_entries_vbox.remove_child(e)
		e.queue_free()

func _on_add_pressed():
	var listed = _get_entries().map(func(e): return e.get_node_target())
	var added = false
	for node in EditorInterface.get_selection().get_selected_nodes():
		if node is MultiMeshInstance3D and not node in listed:
			_add_entry(node)
			added = true
	if not added:
		_add_entry()
	_clear_selection()

## Setting the node leaves it selected, and its AABB gizmo grows to cover the whole painted area.
func _clear_selection():
	EditorInterface.get_selection().clear()

#endregion


#region State

func get_state() -> Dictionary:
	if not is_instance_valid(_entries_vbox):
		return _pending_state if _pending_state != null else {}
	_store_current_set()
	return {
		State.SETS: _sets.duplicate(true),
		State.CURRENT_SET: _current_set,
	}

func set_state(state:Dictionary):
	if not is_instance_valid(_entries_vbox):
		_pending_state = state
		return
	_apply_state(state)

func _apply_state(state:Dictionary):
	var sets = state.get(State.SETS)
	if sets == null: # pre-sets state: one list of entries
		sets = [_make_set("Default", state.get(State.PLACEMENT, Placement.PRECISE), state.get(State.ENTRIES, []))]
	_sets = (sets as Array).duplicate(true)
	if _sets.is_empty():
		_sets.append(_make_set("Default"))
	_current_set = clampi(state.get(State.CURRENT_SET, 0), 0, _sets.size() - 1)
	_refresh_sets_option()
	_load_set(_current_set)

## Entries point at nodes of the scene they were set in; unset any that aren't in the new scene.
func scene_changed(new_root):
	for e in _get_entries():
		var node = e.get_node_target()
		if node != null and not (is_instance_valid(new_root) and (node == new_root or new_root.is_ancestor_of(node))):
			e.set_node_target(null)

#endregion


#region Sets

func _make_set(set_name:String, placement_mode:=Placement.PRECISE, entries:=[]) -> Dictionary:
	return {Set.NAME: set_name, Set.PLACEMENT: placement_mode, Set.ENTRIES: entries}

func _store_current_set():
	if _current_set < 0 or _current_set >= _sets.size():
		return
	_sets[_current_set][Set.PLACEMENT] = placement
	_sets[_current_set][Set.ENTRIES] = _get_entries().map(func(e): return e.to_dict())

func _load_set(idx:int):
	_current_set = idx
	var set_data:Dictionary = _sets[idx]
	placement = set_data.get(Set.PLACEMENT, Placement.PRECISE)
	_sync_placement_option()
	_clear_entries()
	for data in set_data.get(Set.ENTRIES, []):
		_add_entry().from_dict(data)

func _refresh_sets_option():
	if not is_instance_valid(_sets_option):
		return
	_sets_option.clear()
	for s in _sets:
		_sets_option.add_item(s.get(Set.NAME, "Set"))
	_sets_option.select(_current_set)

## base, or base + " 2", " 3"... so it doesn't clash with another set's name (skip_idx is the set being renamed).
func _unique_set_name(base:String, skip_idx:=-1) -> String:
	var names = []
	for i in _sets.size():
		if i != skip_idx:
			names.append(_sets[i].get(Set.NAME, ""))
	if not base in names:
		return base
	var n = 2
	while "%s %d" % [base, n] in names:
		n += 1
	return "%s %d" % [base, n]

func _on_set_selected(idx:int):
	if idx == _current_set:
		return
	_store_current_set()
	_load_set(idx)

func _on_new_set_pressed():
	_store_current_set()
	_sets.append(_make_set(_unique_set_name("Set")))
	_current_set = _sets.size() - 1
	_refresh_sets_option()
	_load_set(_current_set)

func _on_rename_set_pressed():
	var set_data:Dictionary = _sets[_current_set]
	var line = LineSubmit.on_control(_sets_option, false)
	line.set_text(set_data.get(Set.NAME, ""), LineSubmit.SelectMode.ALL)
	var resp = await line.handled
	if resp.cancelled or not resp.payload is String:
		return
	var new_name = resp.payload.strip_edges()
	var idx = _sets.find_custom(func(s): return is_same(s, set_data))
	if new_name.is_empty() or idx == -1:
		return
	set_data[Set.NAME] = _unique_set_name(new_name, idx)
	_refresh_sets_option()

func _on_delete_set_pressed():
	_store_current_set()
	var set_data:Dictionary = _sets[_current_set]
	if not set_data.get(Set.ENTRIES, []).is_empty():
		var confirmed = await Confirmation.confirm("Delete set '%s'?" % set_data.get(Set.NAME, ""), _sets_option)
		if not confirmed:
			return
		_store_current_set() # the active set may have changed while the dialog was open
	var idx = _sets.find_custom(func(s): return is_same(s, set_data))
	if idx == -1:
		return
	var was_current = idx == _current_set
	_sets.remove_at(idx)
	if _sets.is_empty():
		_sets.append(_make_set("Default"))
	if was_current:
		_current_set = mini(idx, _sets.size() - 1)
		_refresh_sets_option()
		_load_set(_current_set)
	else:
		if idx < _current_set:
			_current_set -= 1
		_refresh_sets_option()

#endregion


#region Painting

func _on_lmb_pressed():
	if _mouse_pressed:
		return
	var group:Array = _get_entries().filter(func(e): return e.is_usable())
	var paint_idx:Array = []
	for i in group.size():
		if group[i].is_enabled():
			paint_idx.append(i)
	if paint_idx.is_empty():
		printerr("No enabled MultiMesh to paint. Add one, set its node (with a MultiMesh resource) and enable it.")
		return
	_clear_selection()

	# Snapshot every listed MultiMesh: all of them count for spacing, only enabled ones get painted.
	var targets:Array[Target] = []
	var max_min_distance = 0.0
	for e in group:
		targets.append(Target.new(e))
		max_min_distance = maxf(max_min_distance, e.min_distance)
	var min_distances = targets.map(func(t): return t.min_distance)
	var spatial = SpatialHash.new(maxf(max_min_distance, 0.01), min_distances)
	for i in targets.size():
		for p in targets[i].world_positions:
			spatial.insert(p, i)
	for i in paint_idx:
		targets[i].ensure_format()

	_mouse_pressed = true
	while _mouse_pressed:
		var changed:= {}
		if placement == Placement.SCATTER:
			_scatter_frame(targets, paint_idx, spatial, changed)
		else:
			_precise_frame(targets, paint_idx, spatial, changed)
		for i in changed:
			targets[i].write()
		await (Engine.get_main_loop() as SceneTree).process_frame

	_commit_action(targets.filter(func(t): return t.is_changed()))

func _on_lmb_released():
	_mouse_pressed = false

## Erase stroke: remove enabled MultiMeshes' instances inside the cursor radius, one undo step.
func _on_lmb_ctrl_pressed():
	if _mouse_pressed:
		return
	var group:Array = _get_entries().filter(func(e): return e.is_usable() and e.is_enabled())
	if group.is_empty():
		printerr("No enabled MultiMesh to erase from. Add one, set its node (with a MultiMesh resource) and enable it.")
		return
	_clear_selection()

	var targets:Array[Target] = []
	for e in group:
		targets.append(Target.new(e))

	_mouse_pressed = true
	while _mouse_pressed:
		var hit = _get_last_raycast_result()
		if hit != null:
			var center:Vector3 = hit.get(EditorRaycast3D.Raycast.POSITION)
			var radius:float = RayTool.instance._get_setting(RayTool.Settings.CURSOR_SIZE, 0.5)
			for t in targets:
				if t.remove_within(center, radius * radius):
					t.write()
		await (Engine.get_main_loop() as SceneTree).process_frame

	_commit_action(targets.filter(func(t): return t.is_changed()), "Erase MultiMesh")

## Cmd may be let go before the button, so _on_lmb_released ends the stroke too.
func _on_lmb_ctrl_released():
	_mouse_pressed = false


func _precise_frame(targets:Array, paint_idx:Array, spatial:SpatialHash, changed:Dictionary):
	var world_t = _get_raycast_transform(true)
	if world_t == null:
		return
	var i = _pick_weighted(targets, paint_idx)
	if spatial.is_clear(world_t.origin, i):
		targets[i].add(world_t)
		spatial.insert(world_t.origin, i)
		changed[i] = true

func _scatter_frame(targets:Array, paint_idx:Array, spatial:SpatialHash, changed:Dictionary):
	var center_hit = _get_last_raycast_result()
	if center_hit == null:
		return
	var center:Vector3 = center_hit.get(EditorRaycast3D.Raycast.POSITION)
	var normal:Vector3 = (center_hit.get(EditorRaycast3D.Raycast.NORMAL) as Vector3).normalized()
	var radius:float = RayTool.instance._get_setting(RayTool.Settings.CURSOR_SIZE, 0.5)
	var radius_sq = radius * radius
	var tangent = normal.cross(Vector3.UP if absf(normal.y) < 0.99 else Vector3.RIGHT).normalized()
	var bitangent = normal.cross(tangent)
	var reach = maxf(radius, 1.0)
	var area = PI * radius_sq

	for i in paint_idx:
		var target:Target = targets[i]
		var existing = 0
		for p in target.world_positions:
			if p.distance_squared_to(center) <= radius_sq:
				existing += 1
		var deficit = floori(target.density * area - existing + randf())
		if deficit <= 0:
			continue
		var tries = mini(deficit * 4, SCATTER_MAX_TRIES_PER_FRAME)
		var placed = 0
		for _t in tries:
			if placed >= deficit:
				break
			var angle = randf() * TAU
			var dist = sqrt(randf()) * radius
			var point = center + (tangent * cos(angle) + bitangent * sin(angle)) * dist
			var hit = EditorRaycast3D.get_raycast_at_point(point, normal, reach)
			if hit == null:
				continue
			if (hit.get(EditorRaycast3D.Raycast.POSITION) as Vector3).distance_to(center) > radius * 1.5:
				continue
			var world_t = EditorRaycast3D.get_transformed_result(hit, true)
			if world_t == null or not spatial.is_clear(world_t.origin, i):
				continue
			target.add(world_t)
			spatial.insert(world_t.origin, i)
			changed[i] = true
			placed += 1

## One of paint_idx, picked at random weighted by density (uniform if all densities are 0).
func _pick_weighted(targets:Array, paint_idx:Array) -> int:
	var total = 0.0
	for i in paint_idx:
		total += maxf(targets[i].density, 0.0)
	if total <= 0.0:
		return paint_idx.pick_random()
	var roll = randf() * total
	for i in paint_idx:
		roll -= maxf(targets[i].density, 0.0)
		if roll <= 0.0:
			return i
	return paint_idx[-1]


func _set_transforms(multimesh_node:MultiMeshInstance3D, transforms:Array):
	if not is_instance_valid(multimesh_node) or not is_instance_valid(multimesh_node.multimesh):
		return
	multimesh_node.multimesh.instance_count = transforms.size()
	for i in range(transforms.size()):
		multimesh_node.multimesh.set_instance_transform(i, transforms[i])

func _commit_action(changed_targets:Array, action_name:="Paint MultiMesh") -> void:
	if changed_targets.is_empty():
		return
	var undo_redo = EditorInterface.get_editor_undo_redo()
	undo_redo.create_action(action_name, UndoRedo.MergeMode.MERGE_DISABLE, EditorInterface.get_edited_scene_root())
	for t:Target in changed_targets:
		undo_redo.add_do_method(self, &"_set_transforms", t.node, t.transforms.duplicate())
		undo_redo.add_undo_method(self, &"_set_transforms", t.node, t.old_transforms)
	undo_redo.commit_action(false)

#endregion


## One listed MultiMesh for the length of a stroke: its transforms (local) and their world positions.
class Target:
	var node:MultiMeshInstance3D
	var density:float
	var min_distance:float
	var old_transforms:Array = []
	var transforms:Array = []
	var world_positions:Array[Vector3] = []
	var _to_local:Transform3D
	var _changed:= false

	func _init(entry) -> void:
		node = entry.get_node_target()
		density = entry.density
		min_distance = entry.min_distance
		var mm = node.multimesh
		var to_world = node.global_transform
		_to_local = to_world.affine_inverse()
		for i in mm.instance_count:
			var t = mm.get_instance_transform(i)
			old_transforms.append(t)
			world_positions.append(to_world * t.origin)
		transforms = old_transforms.duplicate()

	## Painting needs 3D transforms with custom data; changing the format clears the buffer, so restore it.
	func ensure_format():
		var mm = node.multimesh
		if mm.use_custom_data and mm.transform_format == MultiMesh.TRANSFORM_3D:
			return
		mm.instance_count = 0
		mm.use_custom_data = true
		mm.transform_format = MultiMesh.TRANSFORM_3D
		write()

	func add(world_t:Transform3D):
		transforms.append(_to_local * world_t)
		world_positions.append(world_t.origin)
		_changed = true

	## Drops every instance within sqrt(radius_sq) of center (world space). Returns whether any were removed.
	func remove_within(center:Vector3, radius_sq:float) -> bool:
		var removed = false
		for i in range(world_positions.size() - 1, -1, -1):
			if world_positions[i].distance_squared_to(center) <= radius_sq:
				world_positions.remove_at(i)
				transforms.remove_at(i)
				removed = true
		if removed:
			_changed = true
		return removed

	func is_changed() -> bool:
		return _changed

	func write():
		var mm = node.multimesh
		mm.instance_count = transforms.size()
		for i in transforms.size():
			mm.set_instance_transform(i, transforms[i])


## World-space grid for min-distance checks across every listed MultiMesh.
## Two points clash if closer than the larger of their two entries' min distances;
## cell size is the largest min distance, so the 27 neighbouring cells cover every possible clash.
class SpatialHash:
	var cell_size:float
	var min_distances:Array
	var _cells:= {}

	func _init(_cell_size:float, _min_distances:Array) -> void:
		cell_size = _cell_size
		min_distances = _min_distances

	func _key(p:Vector3) -> Vector3i:
		return Vector3i((p / cell_size).floor())

	func insert(p:Vector3, entry_idx:int):
		var key = _key(p)
		if not _cells.has(key):
			_cells[key] = []
		_cells[key].append([p, entry_idx])

	func is_clear(p:Vector3, entry_idx:int) -> bool:
		var own_min:float = min_distances[entry_idx]
		var key = _key(p)
		for x in range(-1, 2):
			for y in range(-1, 2):
				for z in range(-1, 2):
					var cell = _cells.get(key + Vector3i(x, y, z))
					if cell == null:
						continue
					for item in cell:
						var d = maxf(own_min, min_distances[item[1]])
						if p.distance_squared_to(item[0]) < d * d:
							return false
		return true


class State:
	const SETS = &"multimesh.state.sets"
	const CURRENT_SET = &"multimesh.state.current_set"
	# pre-sets keys, read for migration only
	const ENTRIES = &"multimesh.state.entries"
	const PLACEMENT = &"multimesh.state.placement"

class Set:
	const NAME = &"multimesh.set.name"
	const PLACEMENT = &"multimesh.set.placement"
	const ENTRIES = &"multimesh.set.entries"
