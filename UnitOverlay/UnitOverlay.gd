## Draws a selected unit's walkable tiles with AP costs and color-coded modes.
## Supports different visual modes: movement (blue), abilities (yellow), AoE (red).
class_name UnitOverlay
extends TileMapLayer

## Color modulation for different overlay modes
const COLOR_MOVEMENT = Color(0.3, 0.5, 1.0, 0.4)      # Blue - movement range
const COLOR_ABILITY = Color(1.0, 0.9, 0.3, 0.4)       # Yellow - ability targets
const COLOR_AOE = Color(1.0, 0.3, 0.3, 0.4)           # Red - AoE preview
const COLOR_FRIENDLY = Color(0.3, 1.0, 0.3, 0.4)      # Green - friendly targets

## Label pool for AP cost numbers
var _ap_labels: Array[Label] = []
var _active_labels: int = 0


## Draws overlay with AP cost numbers and color-coded mode.
func draw_with_costs(cells: Array, costs: Dictionary, mode: int) -> void:
	clear_overlay()

	# Set color based on mode
	match mode:
		1:  # MOVEMENT
			modulate = COLOR_MOVEMENT
		2:  # ABILITY_TARGET
			modulate = COLOR_ABILITY
		3:  # AOE_PREVIEW
			modulate = COLOR_AOE
		4:  # FRIENDLY_TARGET
			modulate = COLOR_FRIENDLY
		_:
			modulate = COLOR_MOVEMENT

	# Draw tiles
	for cell in cells:
		set_cell(cell, 0, Vector2i(0, 0))

		# Add AP cost label if cost > 0
		if costs.has(cell) and costs[cell] > 0:
			_create_ap_label(cell, costs[cell])


## Legacy method for simple overlay (no costs).
func draw(cells: Array) -> void:
	clear_overlay()
	modulate = COLOR_MOVEMENT
	for cell in cells:
		set_cell(cell, 0, Vector2i(0, 0))


## Clears overlay and hides all labels (renamed to avoid native method override).
func clear_overlay() -> void:
	super.clear()  # Call TileMapLayer's native clear method
	_hide_all_labels()


## Creates or reuses an AP cost label at the specified cell.
func _create_ap_label(cell: Vector2, cost: int) -> void:
	var label: Label = null

	# Reuse existing label or create new one
	if _active_labels < _ap_labels.size():
		label = _ap_labels[_active_labels]
	else:
		label = Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 16)
		label.add_theme_color_override("font_color", Color.WHITE)
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 2)
		label.z_index = 10  # Render above tiles
		add_child(label)
		_ap_labels.append(label)

	# Position label at cell center
	var cell_size_i = tile_set.tile_size if tile_set else Vector2i(80, 80)
	var cell_size = Vector2(cell_size_i)  # Convert Vector2i to Vector2
	label.position = cell * cell_size + cell_size / 2 - Vector2(10, 10)
	label.size = Vector2(20, 20)
	label.text = str(cost)
	label.visible = true

	_active_labels += 1


## Hides all active labels.
func _hide_all_labels() -> void:
	for label in _ap_labels:
		label.visible = false
	_active_labels = 0
