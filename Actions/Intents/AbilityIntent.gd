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

## Indicator sprites for visualization (multiple for AoE).
var indicator_sprites: Array[Sprite2D] = []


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
			return effect.amount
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

	# Execute the ability through the ability system
	await ability.execute(caster, target_cell, game_board)

	# Set cooldown (handled by ability.execute for PlayerUnit, but we need it for EnemyUnit)
	if caster is EnemyUnit:
		caster.set_ability_cooldown(ability_index)

	# Mark as executed
	has_been_executed = true

	# Get affected units for event
	var hit_units = get_affected_units(game_state)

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


## Visualizes the ability intent on the game board.
## Shows ALL affected cells for AoE abilities.
func visualize() -> void:
	if not indicator_sprites.is_empty():
		hide()  # Clean up old sprites

	# Get all cells that will be affected
	var temp_game_state = GameState.new(
		game_board.get_all_units(),
		game_board.grid,
		game_board.turn_manager.round_number
	)

	var affected_cells = ability.targeting_pattern.get_affected_cells(
		target_cell, caster.cell, temp_game_state
	)

	# Get appropriate danger texture based on ability type
	var danger_texture = _get_ability_texture()

	# Create indicator for each affected cell
	for cell in affected_cells:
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
		print("[AbilityIntent] Visualized ", ability.ability_name, " intent - ", affected_cells.size(), " cells affected")


## Hides the visual indicators.
func hide() -> void:
	for indicator in indicator_sprites:
		if indicator:
			indicator.queue_free()
	indicator_sprites.clear()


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


## Melee ability intents move with the caster (Into the Breach style).
## When the caster moves, all intent targets update to maintain relative positions.
func on_unit_moved(moved_unit: Unit, from_cell: Vector2, to_cell: Vector2) -> void:
	# Only melee abilities move with caster
	if not is_melee_ability():
		return

	# Check if the moved unit is the caster
	if moved_unit != caster:
		return

	# Calculate relative offset from old caster position to target
	var offset = target_cell - from_cell

	# Update target to maintain same relative position
	var new_target = to_cell + offset

	if OS.is_debug_build():
		print("[AbilityIntent] ", caster.unit_name, " moved from ", from_cell, " to ", to_cell)
		print("[AbilityIntent] Ability intent target updated: ", target_cell, " → ", new_target)

	# Update target cell
	target_cell = new_target

	# Re-visualize at new position
	hide()  # Hide old indicators
	visualize()  # Show new indicators
