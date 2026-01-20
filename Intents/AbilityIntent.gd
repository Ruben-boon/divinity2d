## Intent for enemy abilities - telegraphs ability usage.
## Shows what ability will be used and where it will hit.
class_name AbilityIntent
extends Intent

## The ability that will be executed.
var ability: Ability

## Index of the ability in the enemy's ability array.
var ability_index: int

## Reference to the game board for ability execution.
var game_board: Node

## Indicator sprites/nodes for visualization (multiple for AoE).
## Changed from Array[Sprite2D] to Array[Node2D] to support self-buff icon containers.
var indicator_sprites: Array[Node2D] = []


## Constructor.
func _init(p_caster: Unit, p_ability: Ability, p_ability_index: int, p_target_cell: Vector2, p_game_board: Node) -> void:
	caster = p_caster
	ability = p_ability
	ability_index = p_ability_index
	target_cell = p_target_cell
	game_board = p_game_board

	# Set damage to 0 for non-damage abilities, or estimate for damage abilities
	damage = _estimate_damage()

	# Determine color based on ability type
	indicator_color = _get_ability_color()


## Determines the appropriate color for this ability intent.
func _get_ability_color() -> Color:
	# Check if this is a melee-range damage ability
	var is_melee_damage = false
	var has_damage = false

	for effect in ability.effects:
		if effect is DamageEffect:
			has_damage = true
			break

	# Melee abilities (range 0-1) with damage use RED (like melee attacks)
	if has_damage and ability.range <= 1:
		return Color(1.0, 0.0, 0.0, 0.6)  # Red - melee damage

	# Self-buffs/debuffs use GREEN
	if ability.range == 0 and not has_damage:
		return Color(0.2, 0.8, 0.2, 0.7)  # Green - buff/utility

	# Ranged damage abilities use YELLOW
	if has_damage and ability.range > 1:
		return Color(1.0, 1.0, 0.0, 0.7)  # Yellow - ranged damage

	# Everything else (healing, special) uses PURPLE
	return Color(0.8, 0.2, 0.8, 0.7)  # Purple - special


## Determines the appropriate texture for this ability intent.
func _get_ability_texture() -> Texture:
	var has_damage = false
	for effect in ability.effects:
		if effect is DamageEffect:
			has_damage = true
			break

	# Melee abilities use red striped pattern
	if has_damage and ability.range <= 1:
		return load("res://UI Elements/Cursors/danger_red.png")

	# Ranged abilities use yellow pattern (default)
	return load("res://UI Elements/Cursors/danger_yellow.png")


## Estimates damage for preview (checks first DamageEffect).
func _estimate_damage() -> int:
	for effect in ability.effects:
		if effect is DamageEffect:
			var damage = effect.amount
			# Add stat scaling if applicable
			if effect.scales_with_stat == "attack" and caster:
				damage += caster.get_effective_attack()
			return damage
	return 0  # No damage (buff/heal/etc)


## Returns all units that will be affected by this ability.
func get_affected_units(game_state: GameState) -> Array[Unit]:
	if not ability or not ability.targeting_pattern:
		return []

	# Get all affected cells from the targeting pattern
	var affected_cells = ability.targeting_pattern.get_affected_cells(
		target_cell, caster.cell, game_state
	)

	# Get units at those cells
	var result: Array[Unit] = []
	for cell in affected_cells:
		var unit_at_cell = game_state.get_unit_at(cell)
		if unit_at_cell:
			result.append(unit_at_cell)

	return result


## Executes the ability intent.
func execute(game_state: GameState):
	if not is_valid():
		if OS.is_debug_build():
			print("[AbilityIntent] ", caster.unit_name, "'s ability intent is invalid")
		return

	if OS.is_debug_build():
		print("[AbilityIntent] ", caster.unit_name, " executes ability: ", ability.ability_name)

	# For self-buffs, play flash animation instead of attack animation
	if _is_self_buff():
		if caster.has_method("play_buff_flash"):
			await caster.play_buff_flash()

	# Execute the ability through the ability system
	# Ability.execute() now handles movement for movement-based abilities
	# Pass target_cell as-is (for movement-based abilities, it's the position to move to)
	await ability.execute(caster, target_cell, game_board)

	# Set cooldown (handled by ability.execute for PlayerUnit, but we need it for EnemyUnit)
	if caster is EnemyUnit:
		caster.set_ability_cooldown(ability_index)

	# Mark as executed
	has_been_executed = true

	# Get affected units for event (rebuild game_state after movement)
	var updated_game_state = GameState.new(
		game_board.get_all_units(),
		game_board.grid,
		game_board.turn_manager.round_number
	)
	var hit_units = get_affected_units(updated_game_state)

	# Emit event
	EventBus.intent_executed.emit(caster, self, hit_units)

	if OS.is_debug_build():
		print("[AbilityIntent] Ability hit ", hit_units.size(), " unit(s)")


## Checks if intent is still valid.
func is_valid() -> bool:
	if not super.is_valid():
		return false

	if not ability:
		return false

	# Check if ability can still be used (targets still valid, etc)
	var temp_game_state = GameState.new(
		game_board.get_all_units(),
		game_board.grid,
		game_board.turn_manager.round_number
	)

	return ability.can_use(caster, temp_game_state)


## Checks if this is a self-buff ability (range 0, no damage).
func _is_self_buff() -> bool:
	if ability.range != 0:
		return false

	# Check if it has any damage effects
	for effect in ability.effects:
		if effect is DamageEffect:
			return false

	return true


## Visualizes the ability intent on the game board.
## Shows ALL affected cells for AoE abilities.
## For self-buffs, shows an icon on the unit instead of a tile indicator.
func visualize() -> void:
	if not indicator_sprites.is_empty():
		hide()  # Clean up old sprites

	# Check if this is a self-buff ability
	if _is_self_buff():
		_visualize_self_buff()
		return

	# Get all cells that will be affected
	var temp_game_state = GameState.new(
		game_board.get_all_units(),
		game_board.grid,
		game_board.turn_manager.round_number
	)

	var affected_cells = ability.targeting_pattern.get_affected_cells(
		target_cell, caster.cell, temp_game_state
	)

	# For movement-based abilities (Into the Breach style):
	# Also show the position the enemy will move to
	var cells_to_visualize = affected_cells.duplicate()
	var is_movement_ability = (target_cell != caster.cell)

	if is_movement_ability and target_cell not in cells_to_visualize:
		# Add the movement destination as a cell to visualize
		cells_to_visualize.append(target_cell)
		if OS.is_debug_build():
			print("[AbilityIntent] Adding movement position %s to visualization" % target_cell)

	# Get appropriate danger texture based on ability type
	var danger_texture = _get_ability_texture()

	# Create indicator for each cell (affected cells + movement position)
	for cell in cells_to_visualize:
		var indicator = Sprite2D.new()

		# Use danger texture
		if danger_texture:
			indicator.texture = danger_texture

		# Position at cell
		var map_position = game_board.grid.calculate_map_position(cell)
		indicator.position = map_position
		indicator.modulate = indicator_color
		indicator.z_index = 10

		# Scale to fit cell
		if indicator.texture:
			var texture_size = indicator.texture.get_size()
			var cell_size = game_board.grid.cell_size
			var scale_factor = min(cell_size.x / texture_size.x, cell_size.y / texture_size.y) * 0.8
			indicator.scale = Vector2(scale_factor, scale_factor)

		# Add to game board
		game_board.add_child(indicator)
		indicator_sprites.append(indicator)

	if OS.is_debug_build():
		var movement_str = " (includes movement position)" if is_movement_ability else ""
		print("[AbilityIntent] Visualized ", ability.ability_name, " intent - ", cells_to_visualize.size(), " cells total", movement_str)


## Visualizes a self-buff ability as an icon on the unit.
func _visualize_self_buff() -> void:
	# Create container for the icon and hover detection
	var container = Node2D.new()
	container.name = "SelfBuffIndicator_" + ability.ability_name

	# Position at caster's location
	var map_position = game_board.grid.calculate_map_position(caster.cell)
	container.position = map_position

	# Add metadata for tooltip
	container.set_meta("intent", self)
	container.set_meta("target_cell", caster.cell)
	container.set_meta("ability_name", ability.ability_name)  # For debugging

	# Create icon sprite
	var icon = Sprite2D.new()
	icon.texture = load("res://UI Elements/Icons/Icon_08.png")
	icon.centered = true
	icon.z_index = 15  # Above units

	# Rotate 90 degrees to point upward (icon points left by default)
	icon.rotation_degrees = 90

	# Position above the unit (offset upward)
	icon.position = Vector2(0, -game_board.grid.cell_size.y * 0.4)

	# Scale to appropriate size
	if icon.texture:
		var texture_size = icon.texture.get_size()
		var desired_size = game_board.grid.cell_size.x * 0.5  # 50% of cell size
		var scale_factor = desired_size / max(texture_size.x, texture_size.y)
		icon.scale = Vector2(scale_factor, scale_factor)

	container.add_child(icon)

	# Add Area2D for mouse detection - cover the WHOLE TILE
	var area = Area2D.new()
	area.input_pickable = true
	area.monitorable = false
	area.monitoring = false

	var collision = CollisionShape2D.new()
	var shape = RectangleShape2D.new()
	# Make hitbox cover the entire tile
	shape.size = game_board.grid.cell_size
	collision.shape = shape
	# No position offset - centered on the container (which is at the tile position)

	area.add_child(collision)
	container.add_child(area)

	# Connect mouse signals for tooltip
	area.mouse_entered.connect(_on_self_buff_icon_mouse_entered.bind(container))
	area.mouse_exited.connect(_on_self_buff_icon_mouse_exited)

	# Add to game board
	game_board.add_child(container)

	# Add to tracking array
	indicator_sprites.append(container)

	if OS.is_debug_build():
		print("[AbilityIntent] Visualized self-buff ", ability.ability_name, " as icon on unit")


## Called when mouse enters a self-buff icon.
func _on_self_buff_icon_mouse_entered(container: Node2D) -> void:
	if not is_instance_valid(container):
		if OS.is_debug_build():
			print("[AbilityIntent] ⚠️ Mouse entered INVALID container (already deleted)")
		return

	if not container.has_meta("intent"):
		if OS.is_debug_build():
			print("[AbilityIntent] ⚠️ Container missing intent metadata")
		return

	var ability_name = container.get_meta("ability_name") if container.has_meta("ability_name") else "Unknown"
	var intent_obj = container.get_meta("intent")

	# Find the IntentTooltip
	var tooltip = game_board.get_node_or_null("/root/Main/IntentTooltip")
	if tooltip and tooltip.has_method("show_intent"):
		tooltip.show_intent(intent_obj)

	if OS.is_debug_build():
		print("[AbilityIntent] Mouse entered self-buff icon for: ", ability_name)


## Called when mouse exits a self-buff icon.
func _on_self_buff_icon_mouse_exited() -> void:
	# Find the IntentTooltip
	var tooltip = game_board.get_node_or_null("/root/Main/IntentTooltip")
	if tooltip and tooltip.has_method("hide_tooltip"):
		tooltip.hide_tooltip()

	if OS.is_debug_build():
		print("[AbilityIntent] Mouse exited self-buff icon")


## Hides the visual indicators.
func hide() -> void:
	if OS.is_debug_build():
		print("[AbilityIntent] Hiding ", indicator_sprites.size(), " indicators")

	# Hide tooltip if it's currently showing for this intent
	if game_board:
		var tooltip = game_board.get_node_or_null("/root/Main/IntentTooltip")
		if tooltip and tooltip.has_method("hide_tooltip"):
			tooltip.hide_tooltip()

	# Clean up all visual indicators
	for indicator in indicator_sprites:
		if indicator and is_instance_valid(indicator):
			# Disconnect all signal connections before deletion
			for child in indicator.get_children():
				if child is Area2D:
					# Disconnect mouse signals
					if child.mouse_entered.is_connected(_on_self_buff_icon_mouse_entered):
						child.mouse_entered.disconnect(_on_self_buff_icon_mouse_entered)
					if child.mouse_exited.is_connected(_on_self_buff_icon_mouse_exited):
						child.mouse_exited.disconnect(_on_self_buff_icon_mouse_exited)

					# Disable Area2D to prevent mouse events before deletion
					child.input_pickable = false
					child.monitoring = false
					child.monitorable = false

			# Make invisible immediately
			indicator.visible = false

			# Remove from scene immediately
			if indicator.get_parent():
				indicator.get_parent().remove_child(indicator)
			indicator.queue_free()

	indicator_sprites.clear()

	if OS.is_debug_build():
		print("[AbilityIntent] ✅ All indicators hidden and cleaned up")


## Returns preview info including ability details.
func get_preview_info() -> Dictionary:
	var info = super.get_preview_info()
	info["ability_name"] = ability.ability_name if ability else "Unknown"
	info["description"] = ability.description if ability else ""
	info["is_ability"] = true
	return info


## Checks if this is a melee-range ability (range 0-1).
func is_melee_ability() -> bool:
	return ability and ability.range <= 1


## Intent updates when units are moved (Into the Breach style).
## - If CASTER moves: Shift target_cell by movement delta (maintains relative position)
## - If TARGET moves: Shift target_cell by movement delta (intent follows the target)
## Intent only becomes invalid if target is stunned/incapacitated, not from position changes.
func on_unit_moved(moved_unit: Unit, from_cell: Vector2, to_cell: Vector2) -> void:
	var movement_delta = to_cell - from_cell

	# Case 1: Caster moved
	if moved_unit == caster:
		# For any ability type: shift the target_cell by the movement delta
		# This maintains the relative positioning between caster and intent
		var offset = target_cell - from_cell
		var new_target = to_cell + offset

		if OS.is_debug_build():
			print("[AbilityIntent] ", caster.unit_name, " moved from ", from_cell, " to ", to_cell)
			print("[AbilityIntent] Intent target shifted: ", target_cell, " → ", new_target)

		target_cell = new_target

		# Re-visualize at new position
		hide()
		visualize()
		return

	# Case 2: Target moved (any ability)
	# Check if the moved unit was at one of the affected cells BEFORE movement
	var temp_game_state = GameState.new(
		game_board.get_all_units(),
		game_board.grid,
		game_board.turn_manager.round_number
	)

	# Get affected cells at the CURRENT target position
	var affected_cells = ability.targeting_pattern.get_affected_cells(
		target_cell, caster.cell, temp_game_state
	)

	# Check if moved_unit was at 'from_cell' and 'from_cell' is in affected_cells
	if from_cell in affected_cells:
		# The moved unit was one of the targets!
		# Move the intent target by the same delta
		var new_target = target_cell + movement_delta

		if OS.is_debug_build():
			print("[AbilityIntent] Target ", moved_unit.unit_name, " moved from ", from_cell, " to ", to_cell)
			print("[AbilityIntent] Intent target updated: ", target_cell, " → ", new_target)

		target_cell = new_target

		# Re-visualize at new position
		hide()
		visualize()
		return
