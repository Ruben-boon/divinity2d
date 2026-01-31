extends Node2D

func _ready() -> void:
	# Ensure default system cursor is used
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	# Debug: Check relics after scene is loaded
	await get_tree().process_frame
	_debug_check_relics()


func _debug_check_relics() -> void:
	if not OS.is_debug_build():
		return

	print("\n=== RELIC DEBUG CHECK ===")
	var game_board = $GameBoard

	for unit_name in ["Knight", "Rogue", "Monk"]:

		var unit = game_board.get_node_or_null(unit_name)
		if not unit:
			continue

		print("\n%s:" % unit_name)
		var relics = RelicManager.get_relics(unit)
		print("  Relics equipped: %d" % relics.size())

		for relic in relics:
			print("    - %s (active: %s)" % [relic.relic_name, relic.is_active])

		# Check modifiers
		if ModifierSystem.active_modifiers.has(unit):
			print("  Modifiers in system: %d" % ModifierSystem.active_modifiers[unit].size())
			for mod in ModifierSystem.active_modifiers[unit]:
				print("    - %s" % mod.get_debug_string())
		else:
			print("  ⚠ WARNING: No modifiers found in ModifierSystem!")

		# Check status effects
		if unit.has_method("get_status_effects"):
			var effects = unit.get_status_effects()
			if effects.size() > 0:
				print("  Status effects: %d" % effects.size())
				for effect in effects:
					print("    - %s (%d turns)" % [effect.effect_name, effect.duration])
			else:
				print("  Status effects: None")

	print("=========================\n")


func _input(event: InputEvent) -> void:
	# Press T to test Iron Skin damage reduction
	if event.is_action_pressed("ui_text_completion_query") or (event is InputEventKey and event.pressed and event.keycode == KEY_T):
		_test_iron_skin_damage()


func _test_iron_skin_damage() -> void:
	print("\n=== TESTING IRON SKIN DAMAGE REDUCTION ===")

	var game_board = $GameBoard
	var knight = game_board.get_node_or_null("Knight")

	if not knight:
		print("ERROR: Knight not found!")
		return

	print("Knight: %s (HP: %d/%d)" % [knight.unit_name, knight.current_health, knight.max_health])

	# Check relics
	var relics = RelicManager.get_relics(knight)
	print("Relics: %d equipped" % relics.size())
	for relic in relics:
		print("  - %s" % relic.relic_name)

	# Test damage query
	var base_damage = 100.0
	var target_context = {
		"owner": knight,
		"caster": null,
		"target": knight,
		"damage_type": "physical",
		"element": "physical"
	}

	print("\nQuerying damage reduction...")
	print("  Base damage: %.1f" % base_damage)

	var modified_damage = ModifierSystem.query_value(
		ModifierQuery.Type.DAMAGE_TAKEN,
		base_damage,
		target_context
	)

	print("  After modifiers: %.1f" % modified_damage)
	print("  Expected: 80.0 (20%% reduction)")

	if abs(modified_damage - 80.0) < 0.1:
		print("  ✓ Iron Skin is working correctly!")
	else:
		print("  ✗ Iron Skin is NOT working! (got %.1f, expected 80.0)" % modified_damage)

	print("\n=== TEST COMPLETE (Press T to run again) ===\n")
