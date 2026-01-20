## Manages relic equipping, activation, and queries.
## Central system for tracking which units have which relics.
extends Node

## Emitted when a relic is equipped to a unit.
signal relic_equipped(unit: Variant, relic: Relic)

## Emitted when a relic is unequipped from a unit.
signal relic_unequipped(unit: Variant, relic: Relic)

## Maps units to their equipped relics.
## Key: Unit instance, Value: Array[Relic]
var _unit_relics: Dictionary = {}

## Reverse lookup: Maps relics to their owners.
## Key: Relic instance, Value: Unit
var _relic_owners: Dictionary = {}


## Equips a relic to a unit.
func equip_relic(unit: Variant, relic: Relic) -> void:
	if not unit:
		push_error("[RelicManager] Cannot equip relic: unit is null")
		return

	if not relic:
		push_error("[RelicManager] Cannot equip relic: relic is null")
		return

	# Check if relic is already equipped to this unit
	if has_relic(unit, relic):
		push_warning("[RelicManager] Relic '%s' already equipped to unit" % relic.relic_name)
		return

	# Check if relic is already equipped to another unit
	if _relic_owners.has(relic):
		push_warning("[RelicManager] Relic '%s' is already equipped to another unit. Unequipping first." % relic.relic_name)
		unequip_relic(_relic_owners[relic], relic)

	# Add to tracking dictionaries
	if not _unit_relics.has(unit):
		_unit_relics[unit] = []

	_unit_relics[unit].append(relic)
	_relic_owners[relic] = unit

	# Activate the relic
	relic.activate(unit)

	relic_equipped.emit(unit, relic)

	if OS.is_debug_build():
		print("[RelicManager] Equipped '%s' to %s" % [relic.relic_name, unit])


## Unequips a relic from a unit.
func unequip_relic(unit: Variant, relic: Relic) -> void:
	if not unit or not relic:
		return

	if not has_relic(unit, relic):
		push_warning("[RelicManager] Unit does not have relic '%s'" % relic.relic_name)
		return

	# Deactivate the relic (cleans up modifiers and events)
	relic.deactivate()

	# Remove from tracking dictionaries
	_unit_relics[unit].erase(relic)
	_relic_owners.erase(relic)

	# Clean up empty arrays
	if _unit_relics[unit].is_empty():
		_unit_relics.erase(unit)

	relic_unequipped.emit(unit, relic)

	if OS.is_debug_build():
		print("[RelicManager] Unequipped '%s' from %s" % [relic.relic_name, unit])


## Unequips all relics from a unit (useful on death).
func unequip_all_relics(unit: Variant) -> void:
	if not _unit_relics.has(unit):
		return

	# Create copy to avoid modifying array while iterating
	var relics = _unit_relics[unit].duplicate()

	for relic in relics:
		unequip_relic(unit, relic)


## Returns all relics equipped to a unit.
func get_relics(unit: Variant) -> Array[Relic]:
	if not _unit_relics.has(unit):
		return []

	var result: Array[Relic] = []
	result.assign(_unit_relics[unit])
	return result


## Checks if a unit has a specific relic equipped.
func has_relic(unit: Variant, relic: Relic) -> bool:
	if not _unit_relics.has(unit):
		return false
	return relic in _unit_relics[unit]


## Checks if a unit has a relic with a specific tag.
func has_relic_with_tag(unit: Variant, tag: String) -> bool:
	if not _unit_relics.has(unit):
		return false

	for relic in _unit_relics[unit]:
		if relic.has_tag(tag):
			return true

	return false


## Returns all relics with a specific tag on a unit.
func get_relics_with_tag(unit: Variant, tag: String) -> Array[Relic]:
	var result: Array[Relic] = []

	if not _unit_relics.has(unit):
		return result

	for relic in _unit_relics[unit]:
		if relic.has_tag(tag):
			result.append(relic)

	return result


## Counts how many relics a unit has equipped.
func get_relic_count(unit: Variant) -> int:
	if not _unit_relics.has(unit):
		return 0
	return _unit_relics[unit].size()


## Returns the unit that has a specific relic equipped (null if none).
func get_relic_owner(relic: Relic) -> Variant:
	return _relic_owners.get(relic, null)


## Clears all relic assignments (useful for scene transitions).
func clear_all() -> void:
	# Deactivate all relics
	for unit in _unit_relics.keys():
		unequip_all_relics(unit)

	_unit_relics.clear()
	_relic_owners.clear()

	if OS.is_debug_build():
		print("[RelicManager] Cleared all relics")


## Debug: Prints all equipped relics.
func print_debug_info() -> void:
	if not OS.is_debug_build():
		return

	print("\n[RelicManager] Debug Info:")
	print("  Total units with relics: %d" % _unit_relics.size())

	for unit in _unit_relics.keys():
		print("  %s:" % unit)
		for relic in _unit_relics[unit]:
			print("    - %s (rarity: %s)" % [relic.relic_name, Relic.Rarity.keys()[relic.rarity]])
