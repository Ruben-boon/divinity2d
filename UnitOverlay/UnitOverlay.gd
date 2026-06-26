## Draws a selected unit's walkable tiles with AP costs and color-coded modes.
## Supports different visual modes: movement (blue), abilities (yellow), AoE (orange).
class_name UnitOverlay
extends TileMapLayer

## Color modulation for different overlay modes
const COLOR_MOVEMENT = Color(1.0, 1.0, 1.0, 0.2)      # White - movement range
const COLOR_ABILITY = Color(1.0, 0.9, 0.3, 0.4)       # Yellow - ability targets
const COLOR_AOE = Color(1.0, 0.5, 0.0, 0.6)           # Orange - AoE preview
const COLOR_FRIENDLY = Color(0.3, 1.0, 0.3, 0.4)      # Green - friendly targets
const COLOR_ABILITY_RANGE = Color(1.0, 0.2, 0.2, 0.35) # Red - ability range / targetable cells

## Target marker colors
const TARGET_MARKER_ENEMY = Color(1.0, 0.0, 0.0, 0.85)   # Red for enemy targets
const TARGET_MARKER_FRIENDLY = Color(0.3, 0.5, 1.0, 0.85) # Blue for friendly targets

## Cursor texture for target markers
const CURSOR_TEXTURE = preload("res://UI Elements/Cursors/Cursor_04.png")

## Danger indicator texture (for opportunity attacks)
const DANGER_TEXTURE = preload("res://UI Elements/Cursors/danger_damage.svg")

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

## Target marker sprites (cursor icons for valid targets)
var _target_markers: Array[Sprite2D] = []
var _active_target_markers: int = 0
var _marker_container: Node2D = null
var _cell_to_marker: Dictionary = {}  # Vector2 -> Sprite2D for quick lookup

## Danger indicator sprites (for opportunity attack warnings)
var _danger_indicators: Array[Sprite2D] = []
var _active_danger_indicators: int = 0
var _danger_container: Node2D = null

## Danger damage labels (show damage numbers on danger tiles)
var _danger_labels: Array[Label] = []
var _active_danger_labels: int = 0
var _danger_label_container: Node2D = null

## Spawn-telegraph markers (persist across overlay redraws; cleared only by draw_spawn_markers).
var _spawn_markers: Array[Sprite2D] = []
var _active_spawn_markers: int = 0
var _spawn_marker_container: Node2D = null

## Color used to tint spawn-telegraph markers (purple = "enemy incoming here").
const COLOR_SPAWN_MARKER = Color(0.8, 0.3, 1.0, 0.85)

## Persistent terrain-surface tints (fire/water/oil). Drawn once at setup and
## kept in their own container so normal overlay redraws never clear them.
var _terrain_indicators: Array[ColorRect] = []
var _active_terrain_indicators: int = 0
var _terrain_container: Node2D = null

## Per-surface tint colors (semi-transparent so the background reads through).
const COLOR_SURFACE_FIRE = Color(1.0, 0.35, 0.1, 0.5)   # Orange-red
const COLOR_SURFACE_WATER = Color(0.25, 0.5, 1.0, 0.45) # Blue
const COLOR_SURFACE_OIL = Color(0.15, 0.12, 0.18, 0.55) # Dark slick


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
		5:  # ABILITY_RANGE
			modulate = COLOR_ABILITY_RANGE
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


## Draws the targetable cells (red) with target markers on units that can be hit.
## Only the cells the ability is actually allowed to hit are tinted, so direction-
## restricted abilities (e.g. diagonal-only) show just their valid tiles.
## @param range_cells: All cells within ability range (kept for API compatibility; unused for the tint)
## @param target_cells: Valid targetable cells (what gets drawn)
## @param game_state: GameState for checking unit teams
func draw_ability_range_with_targets(range_cells: Array[Vector2], target_cells: Array[Vector2], game_state = null) -> void:
	clear_overlay()

	# Create marker container if needed
	if not _marker_container:
		_marker_container = Node2D.new()
		_marker_container.name = "TargetMarkers"
		_marker_container.z_index = 10  # Above everything
		get_parent().add_child(_marker_container)

	# Set red color for the targetable tiles
	modulate = COLOR_ABILITY_RANGE

	# Draw only the cells the ability can actually target
	for cell in target_cells:
		set_cell(cell, 0, Vector2i(0, 0))

	# Draw target markers on valid targets
	if game_state:
		_draw_target_markers(target_cells, game_state)

	# Draw borders around the targetable area
	_draw_borders(target_cells)


## Draws AoE preview with the targetable cells (red) and target markers.
## Only the cells the ability can actually target are tinted, matching
## draw_ability_range_with_targets so direction-restricted abilities read correctly.
func draw_aoe_with_range_and_targets(range_cells: Array[Vector2], target_cells: Array[Vector2], aoe_cells: Array[Vector2], game_state = null) -> void:
	clear_overlay()

	# Create marker container if needed
	if not _marker_container:
		_marker_container = Node2D.new()
		_marker_container.name = "TargetMarkers"
		_marker_container.z_index = 10  # Above everything
		get_parent().add_child(_marker_container)

	# Set red color for the targetable tiles
	modulate = COLOR_ABILITY_RANGE

	# Draw only the cells the ability can actually target
	for cell in target_cells:
		set_cell(cell, 0, Vector2i(0, 0))

	# Draw target markers on valid targets
	if game_state:
		_draw_target_markers(target_cells, game_state)

	# Draw borders around the targetable area
	_draw_borders(target_cells)


## Draws AoE preview with valid targets (yellow) and AoE explosion area (orange overlay).
## Uses ColorRect overlays to show AoE in orange while keeping targets yellow.
## Legacy function - prefer draw_aoe_with_range_and_targets for full range visualization.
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
	_hide_all_target_markers()
	_hide_all_danger_indicators()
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


## Draws target markers on valid target cells.
## Shows red cursors for enemies, blue cursors for friendlies.
## Markers are always visible to show valid targets at a glance.
func _draw_target_markers(target_cells: Array[Vector2], game_state) -> void:
	if not game_state:
		return

	var cell_size_i = tile_set.tile_size if tile_set else Vector2i(80, 80)
	var cell_size = Vector2(cell_size_i)

	for cell in target_cells:
		# Check if there's a unit at this cell
		var unit = game_state.get_unit_at(cell)
		if not unit:
			continue

		# Determine marker color based on unit team
		var marker_color = TARGET_MARKER_ENEMY if unit.team == Unit.Team.ENEMY else TARGET_MARKER_FRIENDLY

		# Get or create marker sprite
		var marker = _get_or_create_target_marker()
		# Center the marker on the cell (cell * size + half size)
		marker.position = cell * cell_size + cell_size / 2
		marker.modulate = marker_color
		marker.visible = true  # Always visible to show valid targets

		# Store mapping for quick lookup
		_cell_to_marker[cell] = marker


## Gets or creates a target marker sprite from the pool.
func _get_or_create_target_marker() -> Sprite2D:
	var marker: Sprite2D = null

	# Reuse existing marker or create new one
	if _active_target_markers < _target_markers.size():
		marker = _target_markers[_active_target_markers]
	else:
		marker = Sprite2D.new()
		marker.texture = CURSOR_TEXTURE
		marker.centered = true

		# Use the same scale as the cursor in Cursor.tscn (0.64062494)
		var base_scale = Vector2(0.64062494, 0.64062494)
		marker.scale = base_scale

		# Add pulsing animation for ability targeting (scale only)
		var animation_player = AnimationPlayer.new()
		animation_player.name = "AnimationPlayer"
		marker.add_child(animation_player)

		# Create pulsing animation (scale only)
		var animation = Animation.new()
		animation.length = 1.0  # 1.0 second cycle
		animation.loop_mode = Animation.LOOP_LINEAR

		# Animate scale (grow and shrink)
		var scale_track = animation.add_track(Animation.TYPE_VALUE)
		animation.track_set_path(scale_track, ".:scale")
		var small_scale = base_scale * 0.9   # 90% of base size
		var large_scale = base_scale * 1.1   # 110% of base size
		animation.track_insert_key(scale_track, 0.0, small_scale)   # Start small
		animation.track_insert_key(scale_track, 0.5, large_scale)   # Grow to large
		animation.track_insert_key(scale_track, 1.0, small_scale)   # Shrink back

		# Add animation to library and play
		var library = AnimationLibrary.new()
		library.add_animation("pulse", animation)
		animation_player.add_animation_library("", library)
		animation_player.play("pulse")

		# Add to container
		if _marker_container:
			_marker_container.add_child(marker)
		else:
			add_child(marker)
		_target_markers.append(marker)

	_active_target_markers += 1
	return marker


## Hides all active target markers.
func _hide_all_target_markers() -> void:
	for marker in _target_markers:
		marker.visible = false
	_active_target_markers = 0
	_cell_to_marker.clear()


## Shows the target marker at a specific cell (call on cursor hover).
## Returns true if a marker was shown, false otherwise.
func show_marker_at(cell: Vector2) -> bool:
	# Hide all markers first
	for marker in _target_markers:
		marker.visible = false

	# Show only the marker at the hovered cell
	if _cell_to_marker.has(cell):
		_cell_to_marker[cell].visible = true
		return true

	return false


## Hides all target markers (call when cursor leaves targeting area).
func hide_all_markers() -> void:
	for marker in _target_markers:
		marker.visible = false


# ============================================================================
# DANGER INDICATORS (Opportunity Attack Warnings)
# ============================================================================

## Draws danger indicators on tiles where opportunity attacks will trigger.
## Shows danger icon + damage number for each dangerous tile.
## @param danger_tiles: Dictionary of Vector2 -> int (tile -> total damage)
func draw_danger_indicators(danger_tiles: Dictionary) -> void:
	# Clear old indicators first to prevent overlapping
	_hide_all_danger_indicators()

	# Create containers if needed
	if not _danger_container:
		_danger_container = Node2D.new()
		_danger_container.name = "DangerIndicators"
		_danger_container.z_index = 15  # Above everything else
		get_parent().add_child(_danger_container)

	if not _danger_label_container:
		_danger_label_container = Node2D.new()
		_danger_label_container.name = "DangerLabels"
		_danger_label_container.z_index = 16  # Above danger icons
		get_parent().add_child(_danger_label_container)

	var cell_size_i = tile_set.tile_size if tile_set else Vector2i(80, 80)
	var cell_size = Vector2(cell_size_i)

	# Draw danger indicator for each dangerous tile
	for cell in danger_tiles.keys():
		var damage = danger_tiles[cell]

		# Get or create danger sprite
		var danger_sprite = _get_or_create_danger_indicator()
		# Center on cell
		danger_sprite.position = cell * cell_size + cell_size / 2
		danger_sprite.visible = true

		# Get or create damage label
		var damage_label = _get_or_create_danger_label()
		# Position label centered below the danger icon
		# Cell center - half label width for horizontal centering, + offset down for vertical
		var cell_center = cell * cell_size + cell_size / 2
		damage_label.position = cell_center - Vector2(30, -25)  # 30 = half of label width (60/2), 25 = offset below icon
		damage_label.text = str(damage)
		damage_label.visible = true


## Gets or creates a danger indicator sprite from the pool.
func _get_or_create_danger_indicator() -> Sprite2D:
	var indicator: Sprite2D = null

	# Reuse existing indicator or create new one
	if _active_danger_indicators < _danger_indicators.size():
		indicator = _danger_indicators[_active_danger_indicators]
	else:
		indicator = Sprite2D.new()
		indicator.texture = DANGER_TEXTURE
		indicator.centered = true

		# Scale to fit nicely on tile (danger icon is bigger than cursor)
		indicator.scale = Vector2(0.5, 0.5)

		# Add pulsing animation (scale only)
		var animation_player = AnimationPlayer.new()
		animation_player.name = "AnimationPlayer"
		indicator.add_child(animation_player)

		# Create pulsing animation
		var animation = Animation.new()
		animation.length = 0.8  # Faster pulse for danger (0.8s cycle)
		animation.loop_mode = Animation.LOOP_LINEAR

		# Animate scale (grow and shrink)
		var base_scale = Vector2(0.5, 0.5)
		var scale_track = animation.add_track(Animation.TYPE_VALUE)
		animation.track_set_path(scale_track, ".:scale")
		var small_scale = base_scale * 0.9
		var large_scale = base_scale * 1.15  # Bigger pulse for attention
		animation.track_insert_key(scale_track, 0.0, small_scale)
		animation.track_insert_key(scale_track, 0.4, large_scale)
		animation.track_insert_key(scale_track, 0.8, small_scale)

		# Add animation to library and play
		var library = AnimationLibrary.new()
		library.add_animation("pulse", animation)
		animation_player.add_animation_library("", library)
		animation_player.play("pulse")

		# Add to container
		if _danger_container:
			_danger_container.add_child(indicator)
		else:
			add_child(indicator)
		_danger_indicators.append(indicator)

	_active_danger_indicators += 1
	return indicator


## Gets or creates a danger damage label from the pool.
func _get_or_create_danger_label() -> Label:
	var label: Label = null

	# Reuse existing label or create new one
	if _active_danger_labels < _danger_labels.size():
		label = _danger_labels[_active_danger_labels]
	else:
		label = Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 32)  # Medium-large font
		# Match the danger icon color (#E84C4C from danger_damage.svg)
		label.add_theme_color_override("font_color", Color(0.91, 0.3, 0.3))  # Red matching danger icon
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 8)  # Thick outline
		label.z_index = 16
		label.size = Vector2(60, 40)

		# Add to container
		if _danger_label_container:
			_danger_label_container.add_child(label)
		else:
			add_child(label)
		_danger_labels.append(label)

	_active_danger_labels += 1
	return label


## Hides all active danger indicators.
func _hide_all_danger_indicators() -> void:
	for indicator in _danger_indicators:
		indicator.visible = false
	_active_danger_indicators = 0

	for label in _danger_labels:
		label.visible = false
	_active_danger_labels = 0


# ============================================================================
# SPAWN TELEGRAPH MARKERS (Wave System)
# ============================================================================

## Draws spawn-telegraph markers on cells where enemies will appear next round.
## These persist across normal overlay redraws (their own container, not cleared by
## clear_overlay). Call again to refresh the full set.
func draw_spawn_markers(cells: Array) -> void:
	# Hide the previous set first (full refresh each call).
	for marker in _spawn_markers:
		marker.visible = false
	_active_spawn_markers = 0

	if not _spawn_marker_container:
		_spawn_marker_container = Node2D.new()
		_spawn_marker_container.name = "SpawnMarkers"
		_spawn_marker_container.z_index = 14  # Above tiles, near danger indicators
		get_parent().add_child(_spawn_marker_container)

	var cell_size_i = tile_set.tile_size if tile_set else Vector2i(80, 80)
	var cell_size = Vector2(cell_size_i)

	for cell in cells:
		var marker = _get_or_create_spawn_marker()
		marker.position = cell * cell_size + cell_size / 2
		marker.modulate = COLOR_SPAWN_MARKER
		marker.visible = true


## Gets or creates a spawn marker sprite from the pool.
func _get_or_create_spawn_marker() -> Sprite2D:
	var marker: Sprite2D = null

	if _active_spawn_markers < _spawn_markers.size():
		marker = _spawn_markers[_active_spawn_markers]
	else:
		marker = Sprite2D.new()
		marker.texture = CURSOR_TEXTURE
		marker.centered = true
		marker.scale = Vector2(0.64062494, 0.64062494)

		# Pulsing animation to read as an imminent threat.
		var animation_player = AnimationPlayer.new()
		animation_player.name = "AnimationPlayer"
		marker.add_child(animation_player)

		var animation = Animation.new()
		animation.length = 1.0
		animation.loop_mode = Animation.LOOP_LINEAR
		var base_scale = Vector2(0.64062494, 0.64062494)
		var scale_track = animation.add_track(Animation.TYPE_VALUE)
		animation.track_set_path(scale_track, ".:scale")
		animation.track_insert_key(scale_track, 0.0, base_scale * 0.85)
		animation.track_insert_key(scale_track, 0.5, base_scale * 1.15)
		animation.track_insert_key(scale_track, 1.0, base_scale * 0.85)

		var library = AnimationLibrary.new()
		library.add_animation("pulse", animation)
		animation_player.add_animation_library("", library)
		animation_player.play("pulse")

		if _spawn_marker_container:
			_spawn_marker_container.add_child(marker)
		else:
			add_child(marker)
		_spawn_markers.append(marker)

	_active_spawn_markers += 1
	return marker


# ============================================================================
# TERRAIN SURFACE TINTS (fire / water / oil)
# ============================================================================

## Draws persistent colored tints on surface cells so the player can see which
## tiles are on fire, wet, or oiled. Cells are grouped by surface type; pass the
## cell arrays from GameBoard (read from the TerrainLayer). Call again to refresh
## if terrain ever changes at runtime.
func draw_terrain_surfaces(fire_cells: Array, water_cells: Array, oil_cells: Array) -> void:
	# Hide the previous set (full refresh each call).
	for indicator in _terrain_indicators:
		indicator.visible = false
	_active_terrain_indicators = 0

	if not _terrain_container:
		_terrain_container = Node2D.new()
		_terrain_container.name = "TerrainSurfaces"
		# Below units (which sit at z 0) but above the background, matching the
		# intent visualizer's "render below units" convention.
		_terrain_container.z_index = -1
		get_parent().add_child(_terrain_container)

	_draw_surface_group(fire_cells, COLOR_SURFACE_FIRE)
	_draw_surface_group(water_cells, COLOR_SURFACE_WATER)
	_draw_surface_group(oil_cells, COLOR_SURFACE_OIL)


## Tints one group of cells with a single color.
func _draw_surface_group(cells: Array, color: Color) -> void:
	var cell_size_i = tile_set.tile_size if tile_set else Vector2i(80, 80)
	var cell_size = Vector2(cell_size_i)

	for cell in cells:
		var indicator = _get_or_create_terrain_indicator()
		indicator.position = cell * cell_size
		indicator.size = cell_size
		indicator.color = color
		indicator.visible = true


## Gets or creates a terrain-surface ColorRect from the pool.
func _get_or_create_terrain_indicator() -> ColorRect:
	var indicator: ColorRect = null

	if _active_terrain_indicators < _terrain_indicators.size():
		indicator = _terrain_indicators[_active_terrain_indicators]
	else:
		indicator = ColorRect.new()
		indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE  # Don't block input

		if _terrain_container:
			_terrain_container.add_child(indicator)
		else:
			add_child(indicator)
		_terrain_indicators.append(indicator)

	_active_terrain_indicators += 1
	return indicator
