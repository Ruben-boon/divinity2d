## Draws a selected unit's walkable tiles with AP costs and color-coded modes.
## Supports different visual modes: movement (blue), abilities (yellow), AoE (orange).
class_name UnitOverlay
extends TileMapLayer

## Color modulation for different overlay modes
const COLOR_MOVEMENT = Color(0.3, 0.5, 1.0, 0.4)      # Blue - movement range
const COLOR_ABILITY = Color(1.0, 0.9, 0.3, 0.4)       # Yellow - ability targets
const COLOR_AOE = Color(1.0, 0.5, 0.0, 0.6)           # Orange - AoE preview
const COLOR_FRIENDLY = Color(0.3, 1.0, 0.3, 0.4)      # Green - friendly targets

## Label pool for AP cost numbers
var _ap_labels: Array[Label] = []
var _active_labels: int = 0

## Label mapping for quick cell -> label lookup
var _cell_to_label: Dictionary = {}  # Vector2 -> Label

## Stored costs dictionary for hover lookups
var _costs: Dictionary = {}  # Vector2 -> int

## Line2D pool for border drawing
var _border_lines: Array[Line2D] = []
var _active_lines: int = 0

## Separate container for labels (not affected by overlay opacity)
var _label_container: Node2D = null

## AoE indicator overlays (semi-transparent colored rectangles)
var _aoe_indicators: Array[ColorRect] = []
var _active_aoe_indicators: int = 0
var _aoe_container: Node2D = null


## Draws overlay with AP cost numbers and color-coded mode.
func draw_with_costs(cells: Array, costs: Dictionary, mode: int) -> void:
	clear_overlay()

	# Create label container if needed (as sibling to avoid opacity inheritance)
	if not _label_container:
		_label_container = Node2D.new()
		_label_container.name = "APCostLabels"
		_label_container.z_index = 10  # Above overlay
		get_parent().add_child(_label_container)

	# Store costs for hover lookups
	_costs = costs.duplicate()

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

		# Add AP cost label if cost > 0 (but hidden by default)
		if costs.has(cell) and costs[cell] > 0:
			_create_ap_label(cell, costs[cell], false)  # false = hidden by default

	# Draw borders around walkable area
	_draw_borders(cells)


## Legacy method for simple overlay (no costs).
func draw(cells: Array) -> void:
	clear_overlay()
	modulate = COLOR_MOVEMENT
	for cell in cells:
		set_cell(cell, 0, Vector2i(0, 0))

	# Draw borders around walkable area
	_draw_borders(cells)


## Draws AoE preview with valid targets (yellow) and AoE explosion area (orange overlay).
## Uses ColorRect overlays to show AoE in orange while keeping targets yellow.
func draw_aoe_with_targets(target_cells: Array[Vector2], aoe_cells: Array[Vector2]) -> void:
	clear_overlay()

	# Create AoE container if needed
	if not _aoe_container:
		_aoe_container = Node2D.new()
		_aoe_container.name = "AoEIndicators"
		_aoe_container.z_index = 5  # Above overlay tiles but below labels
		get_parent().add_child(_aoe_container)

	# FIRST: Draw all valid target cells in YELLOW
	modulate = COLOR_ABILITY
	for cell in target_cells:
		set_cell(cell, 0, Vector2i(0, 0))

	# SECOND: Add orange ColorRect overlays for AoE explosion cells
	var cell_size_i = tile_set.tile_size if tile_set else Vector2i(80, 80)
	var cell_size = Vector2(cell_size_i)

	for cell in aoe_cells:
		var indicator = _get_or_create_aoe_indicator()
		indicator.position = cell * cell_size
		indicator.size = cell_size
		indicator.color = COLOR_AOE
		indicator.visible = true

	# Draw borders around the explosion area specifically
	_draw_borders(aoe_cells)


## Clears overlay and hides all labels (renamed to avoid native method override).
func clear_overlay() -> void:
	super.clear()  # Call TileMapLayer's native clear method
	_hide_all_labels()
	_hide_all_borders()
	_hide_all_aoe_indicators()
	_cell_to_label.clear()
	_costs.clear()


## Creates or reuses an AP cost label at the specified cell.
func _create_ap_label(cell: Vector2, cost: int, show_label: bool = true) -> void:
	var label: Label = null

	# Reuse existing label or create new one
	if _active_labels < _ap_labels.size():
		label = _ap_labels[_active_labels]
	else:
		label = Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 42)  # Bigger font
		label.add_theme_color_override("font_color", Color.WHITE)
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 10)  # Very thick black border
		label.z_index = 10  # Render above tiles

		# Add to separate container (not affected by overlay's low opacity)
		if _label_container:
			_label_container.add_child(label)
		else:
			add_child(label)
		_ap_labels.append(label)

	# Position label at cell center
	var cell_size_i = tile_set.tile_size if tile_set else Vector2i(80, 80)
	var cell_size = Vector2(cell_size_i)  # Convert Vector2i to Vector2
	label.position = cell * cell_size + cell_size / 2 - Vector2(25, 25)  # Adjusted for bigger size
	label.size = Vector2(50, 50)  # Bigger label size
	label.text = str(cost)
	label.visible = show_label  # Honor the visibility parameter

	# Store mapping for quick lookup
	_cell_to_label[cell] = label

	_active_labels += 1


## Hides all active labels.
func _hide_all_labels() -> void:
	for label in _ap_labels:
		label.visible = false
	_active_labels = 0


## Draws white borders around the perimeter of walkable cells.
func _draw_borders(cells: Array) -> void:
	# Convert cells array to a set for fast lookup
	var cell_set = {}
	for cell in cells:
		cell_set[cell] = true

	# Get cell size
	var cell_size_i = tile_set.tile_size if tile_set else Vector2i(80, 80)
	var cell_size = Vector2(cell_size_i)

	# Check each cell's neighbors
	for cell in cells:
		var cell_pos = cell * cell_size

		# Check top neighbor
		if not cell_set.has(cell + Vector2.UP):
			_create_border_line(cell_pos, cell_pos + Vector2(cell_size.x, 0))

		# Check bottom neighbor
		if not cell_set.has(cell + Vector2.DOWN):
			_create_border_line(cell_pos + Vector2(0, cell_size.y), cell_pos + cell_size)

		# Check left neighbor
		if not cell_set.has(cell + Vector2.LEFT):
			_create_border_line(cell_pos, cell_pos + Vector2(0, cell_size.y))

		# Check right neighbor
		if not cell_set.has(cell + Vector2.RIGHT):
			_create_border_line(cell_pos + Vector2(cell_size.x, 0), cell_pos + cell_size)


## Creates or reuses a border line between two points.
func _create_border_line(from: Vector2, to: Vector2) -> void:
	var line: Line2D = null

	# Reuse existing line or create new one
	if _active_lines < _border_lines.size():
		line = _border_lines[_active_lines]
	else:
		line = Line2D.new()
		line.default_color = Color.WHITE
		line.width = 4.0
		line.antialiased = true
		line.z_index = 11  # Render above everything in overlay
		add_child(line)
		_border_lines.append(line)

	# Set line points
	line.clear_points()
	line.add_point(from)
	line.add_point(to)
	line.visible = true

	_active_lines += 1


## Hides all active border lines.
func _hide_all_borders() -> void:
	for line in _border_lines:
		line.visible = false
	_active_lines = 0


## Shows the AP cost label for a specific cell (call on cursor hover).
func show_label_at(cell: Vector2) -> void:
	# Hide all labels first
	for label in _ap_labels:
		label.visible = false

	# Show only the label at the hovered cell
	if _cell_to_label.has(cell):
		_cell_to_label[cell].visible = true


## Hides all AP cost labels (call when cursor leaves overlay area).
func hide_all_labels() -> void:
	for label in _ap_labels:
		label.visible = false


## Gets or creates an AoE indicator ColorRect from the pool.
func _get_or_create_aoe_indicator() -> ColorRect:
	var indicator: ColorRect = null

	# Reuse existing indicator or create new one
	if _active_aoe_indicators < _aoe_indicators.size():
		indicator = _aoe_indicators[_active_aoe_indicators]
	else:
		indicator = ColorRect.new()
		indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE  # Don't block mouse input

		# Add to container
		if _aoe_container:
			_aoe_container.add_child(indicator)
		else:
			add_child(indicator)
		_aoe_indicators.append(indicator)

	_active_aoe_indicators += 1
	return indicator


## Hides all active AoE indicators.
func _hide_all_aoe_indicators() -> void:
	for indicator in _aoe_indicators:
		indicator.visible = false
	_active_aoe_indicators = 0
