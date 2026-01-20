## Central modifier system that handles dynamic value calculation.
## All values (damage, range, stats) should be queried through this system.
## Accessible globally as ModifierSystem singleton (no class_name needed for autoloads)
extends Node

## Maps entities to their active modifiers
var active_modifiers: Dictionary = {}  # Variant (Unit/Entity) → Array[Modifier]

## Cache for calculated values to avoid recalculation
var _cache: Dictionary = {}  # String (cache_key) → float

## Debug flag
var debug_queries: bool = false


## Adds a modifier to an entity (unit, relic, etc.)
func add_modifier(owner: Variant, modifier: Modifier) -> void:
	if not owner:
		push_error("Cannot add modifier: owner is null")
		return

	if owner not in active_modifiers:
		active_modifiers[owner] = []

	modifier.source = owner
	active_modifiers[owner].append(modifier)

	# Invalidate cache for this query type
	invalidate_cache_for(owner, modifier.query_type)

	if OS.is_debug_build():
		print("[ModifierSystem] Added modifier: %s" % modifier.get_debug_string())


## Removes a specific modifier from an entity
func remove_modifier(owner: Variant, modifier: Modifier) -> void:
	if owner not in active_modifiers:
		return

	active_modifiers[owner].erase(modifier)

	if active_modifiers[owner].is_empty():
		active_modifiers.erase(owner)

	invalidate_cache_for(owner, modifier.query_type)

	if OS.is_debug_build():
		print("[ModifierSystem] Removed modifier: %s" % modifier.get_debug_string())


## Removes ALL modifiers from an entity
func clear_modifiers(owner: Variant) -> void:
	if owner in active_modifiers:
		active_modifiers.erase(owner)
		_cache.clear()  # Full cache clear when removing all

	if OS.is_debug_build():
		print("[ModifierSystem] Cleared all modifiers for: %s" % owner)


## Queries a value with all applicable modifiers applied.
## This is the MAIN function - use this everywhere instead of direct value access!
##
## Example:
## var damage = ModifierSystem.query_value(
##     ModifierQuery.Type.DAMAGE,
##     base_value = 10,
##     context = {"source": caster, "target": target, "ability": ability}
## )
func query_value(query: ModifierQuery.Type, base_value: float, context: Dictionary) -> float:
	# Build cache key
	var cache_key = _make_cache_key(query, context)

	# Check cache
	if cache_key in _cache:
		if debug_queries:
			print("[ModifierSystem] Cache hit for %s: %s" % [ModifierQuery.get_query_name(query), _cache[cache_key]])
		return _cache[cache_key]

	# Get owner from context (modifiers are stored per-owner)
	var owner = context.get("owner") if "owner" in context else context.get("caster")
	if not owner or owner not in active_modifiers:
		# No modifiers, return base value
		return base_value

	# Gather all modifiers for this query type
	var modifiers = _get_modifiers_for_query(owner, query, context)

	if modifiers.is_empty():
		return base_value

	# Sort by priority (higher = earlier)
	modifiers.sort_custom(func(a, b): return a.get_effective_priority() > b.get_effective_priority())

	if debug_queries:
		print("[ModifierSystem] Query: %s, Base: %s, Modifiers: %d" % [ModifierQuery.get_query_name(query), base_value, modifiers.size()])

	var result = base_value

	# ===== PHASE 1: Flat Additions (+5, +10, +3) =====
	for mod in modifiers:
		if mod.modifier_type == Modifier.ModifierType.FLAT_ADD:
			result += mod.value
			if debug_queries:
				print("  [FLAT_ADD] %s → %s" % [mod.get_debug_string(), result])

	# ===== PHASE 2: Percent Additions (+20%, +15% of BASE) =====
	for mod in modifiers:
		if mod.modifier_type == Modifier.ModifierType.PERCENT_ADD:
			result += base_value * (mod.value / 100.0)
			if debug_queries:
				print("  [PERCENT_ADD] %s → %s" % [mod.get_debug_string(), result])

	# ===== PHASE 3: Multipliers (*1.5, *2.0) =====
	for mod in modifiers:
		if mod.modifier_type == Modifier.ModifierType.FLAT_MULTIPLY:
			result *= mod.value
			if debug_queries:
				print("  [MULTIPLY] %s → %s" % [mod.get_debug_string(), result])

	# ===== PHASE 4: Overrides (set to X, clamp to Y) =====
	for mod in modifiers:
		if mod.modifier_type == Modifier.ModifierType.OVERRIDE:
			result = mod.value
			if debug_queries:
				print("  [OVERRIDE] %s → %s" % [mod.get_debug_string(), result])

	# Cache result
	_cache[cache_key] = result

	if debug_queries:
		print("[ModifierSystem] Final value: %s" % result)

	return result


## Gets all modifiers for a specific query type that apply to the context.
func _get_modifiers_for_query(owner: Variant, query: ModifierQuery.Type, context: Dictionary) -> Array[Modifier]:
	var result: Array[Modifier] = []

	if owner not in active_modifiers:
		return result

	for mod in active_modifiers[owner]:
		# Check if this modifier affects this query type
		if mod.query_type != query:
			continue

		# Check if conditional modifier applies
		if not mod.applies_to_context(context):
			continue

		result.append(mod)

	return result


## Invalidates cache for a specific owner and query type.
func invalidate_cache_for(owner: Variant, query_type: ModifierQuery.Type) -> void:
	# Simple approach: clear entire cache
	# TODO: Optimize to only clear relevant entries
	_cache.clear()


## Clears the entire cache (useful when many modifiers change at once).
func clear_cache() -> void:
	_cache.clear()


## Builds a cache key from query type and context.
func _make_cache_key(query: ModifierQuery.Type, context: Dictionary) -> String:
	# Include relevant context in key
	var owner = context.get("owner") if "owner" in context else context.get("caster")
	var ability = context.get("ability")
	var target = context.get("target")

	var key = "%d_%s" % [query, hash(owner)]

	if ability:
		key += "_%s" % hash(ability)
	if target:
		key += "_%s" % hash(target)

	return key


## Debug: Print all active modifiers
func debug_print_all_modifiers() -> void:
	print("=== Active Modifiers ===")
	for owner in active_modifiers:
		print("Owner: %s" % owner)
		for mod in active_modifiers[owner]:
			print("  - %s" % mod.get_debug_string())


## Debug: Print all modifiers for a specific owner
func debug_print_modifiers_for(owner: Variant) -> void:
	if owner not in active_modifiers:
		print("No modifiers for: %s" % owner)
		return

	print("=== Modifiers for %s ===" % owner)
	for mod in active_modifiers[owner]:
		print("  - %s" % mod.get_debug_string())
