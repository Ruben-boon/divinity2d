# Incremental Migration Plan: Current → Ideal Architecture
**Safe, Testable, Step-by-Step Migration with Rollback Points**

---

## Migration Philosophy

### Core Principles
1. **New code lives alongside old** - No "big bang" rewrite
2. **Test after every step** - Game must stay playable
3. **Feature flags** - Toggle new systems on/off
4. **Adapters** - Bridge old and new code
5. **One system at a time** - Never migrate 2+ systems simultaneously
6. **Validation gates** - Automated tests for each step
7. **Easy rollback** - Can revert any step without breaking game

### Success Criteria for Each Step
✅ Game runs without errors
✅ Existing features still work
✅ New system can be demonstrated
✅ Performance is equal or better
✅ Can commit and rollback safely

---

## Migration Steps Overview

| Step | System | Duration | Risk | Rollback |
|------|--------|----------|------|----------|
| 0 | **Preparation** - Tests & feature flags | 2 days | ⚪ None | N/A |
| 1 | **EventBus Enhancement** - Add typed events | 3 days | 🟢 Low | Delete new files |
| 2 | **Tag System** - Add tags to abilities | 2 days | 🟢 Low | Remove @export |
| 3 | **Modifier System** - Base infrastructure | 5 days | 🟡 Medium | Feature flag off |
| 4 | **First Relic** - One working example | 3 days | 🟡 Medium | Feature flag off |
| 5 | **Query System** - World inspection | 4 days | 🟡 Medium | Adapter keeps old |
| 6 | **Effect Queue** - Controlled sequencing | 4 days | 🟠 High | Keep old path |
| 7 | **Relic Manager** - Full relic support | 3 days | 🟢 Low | Feature flag off |
| 8 | **Mass Migration** - Convert abilities | 10 days | 🟠 High | Git branches |

**Total:** ~5-6 weeks

---

## Step 0: Preparation (2 Days)

### Goal
Set up infrastructure for safe migration.

### Tasks

#### 1. Create Feature Flag System
```gdscript
# autoload/FeatureFlags.gd
class_name FeatureFlags
extends Node

# Migration feature flags
var use_event_system: bool = true  # EventBus already exists, keep on
var use_typed_events: bool = false # NEW - typed event classes
var use_modifier_system: bool = false
var use_query_system: bool = false
var use_effect_queue: bool = false
var use_relic_system: bool = false

# Debug flags
var debug_events: bool = false
var debug_modifiers: bool = false
var debug_relics: bool = false

func is_enabled(feature: String) -> bool:
    return get(feature) as bool
```

#### 2. Create Test Harness
```gdscript
# tests/MigrationTests.gd
extends Node

func run_all_tests():
    test_game_starts()
    test_player_can_move()
    test_abilities_work()
    test_damage_calculation()
    test_enemy_ai()
    test_intents_display()
    print("✅ All migration tests passed!")

func test_game_starts():
    assert(GameBoard != null, "GameBoard must exist")
    assert(TurnManager != null, "TurnManager must exist")

func test_player_can_move():
    # Simulate player movement
    pass

# ... more tests
```

#### 3. Create Adapter Pattern Base
```gdscript
# core/Adapter.gd
class_name Adapter
extends RefCounted

## Base class for adapters that bridge old and new systems
## Adapters allow new code to work with old code without modification

static func call_with_fallback(new_method: Callable, old_method: Callable, args: Array = []):
    """Try new method, fall back to old if feature flag is off"""
    if FeatureFlags.is_enabled("use_new_method"):
        return new_method.callv(args)
    else:
        return old_method.callv(args)
```

### Testing Checkpoint 0
- [ ] Feature flags toggle without errors
- [ ] Test harness runs successfully
- [ ] Game plays normally with all flags OFF

### Commit Point
```bash
git add autoload/FeatureFlags.gd tests/MigrationTests.gd core/Adapter.gd
git commit -m "Migration: Step 0 - Add feature flags and test harness"
git tag migration-step-0
```

---

## Step 1: EventBus Enhancement (3 Days)

### Goal
Add typed event classes WITHOUT breaking existing EventBus signals.

### Current State
```gdscript
# autoload/EventBus.gd
signal unit_damaged(target, damage, attacker, damage_type)  # ← Simple params
signal ability_used(user, ability, hit_units)
```

### New Code (Coexists!)
```gdscript
# events/GameEvent.gd
class_name GameEvent
extends RefCounted

var timestamp: float
var cancelled: bool = false

func _init():
    timestamp = Time.get_ticks_msec()

func cancel():
    cancelled = true
```

```gdscript
# events/DamageEvent.gd
class_name DamageEvent
extends GameEvent

var source: Entity
var target: Entity
var base_damage: int
var final_damage: int
var damage_type: int
var is_crit: bool
var source_ability: Ability

func _init(p_source, p_target, p_damage, p_type):
    super._init()
    source = p_source
    target = p_target
    base_damage = p_damage
    final_damage = p_damage
    damage_type = p_type
```

```gdscript
# autoload/EventBus.gd - ADD NEW SIGNALS (keep old ones!)
# ===== LEGACY SIGNALS (keep for compatibility) =====
signal unit_damaged(target, damage, attacker, damage_type)
signal ability_used(user, ability, hit_units)

# ===== NEW TYPED SIGNALS (add alongside) =====
signal damage_event(event: DamageEvent)  # ← New typed version
signal ability_event(event: AbilityEvent)
```

### Adapter Pattern - Emit Both
```gdscript
# Abilities/AbilityEffects/DamageEffect.gd

func execute(caster, target, game_state, game_board):
    # ... existing damage calculation ...

    # Emit OLD signal (existing listeners)
    EventBus.unit_damaged.emit(target, final_damage, caster, damage_type)

    # Emit NEW signal (if feature enabled)
    if FeatureFlags.use_typed_events:
        var event = DamageEvent.new(caster, target, final_damage, damage_type)
        event.is_crit = is_crit
        event.source_ability = caster.last_used_ability
        EventBus.damage_event.emit(event)
```

### Testing Checkpoint 1
```gdscript
# tests/Step1Tests.gd
func test_old_signals_still_work():
    var damage_received = false
    EventBus.unit_damaged.connect(func(t, d, a, dt): damage_received = true)

    # Trigger damage
    EventBus.unit_damaged.emit(player, 10, enemy, 0)

    assert(damage_received, "Old signals must still work")

func test_new_typed_events_work():
    FeatureFlags.use_typed_events = true

    var typed_event_received = false
    EventBus.damage_event.connect(func(event): typed_event_received = true)

    # Trigger typed event
    var event = DamageEvent.new(enemy, player, 10, DamageType.PHYSICAL)
    EventBus.damage_event.emit(event)

    assert(typed_event_received, "New typed events must work")
    assert(event.final_damage == 10, "Event data must be accessible")
```

### Manual Test
- [ ] Play the game - no errors
- [ ] Toggle `FeatureFlags.use_typed_events` on/off - still works
- [ ] Damage numbers appear correctly
- [ ] Status effects still apply

### Commit Point
```bash
git add events/ autoload/EventBus.gd
git commit -m "Migration: Step 1 - Add typed event classes (coexisting with old)"
git tag migration-step-1
```

### Rollback Strategy
If this breaks:
```bash
git reset --hard migration-step-0  # Back to previous tag
# OR
FeatureFlags.use_typed_events = false  # Just turn it off
```

---

## Step 2: Tag System (2 Days)

### Goal
Add tags to Ability without breaking existing code.

### Changes
```gdscript
# Abilities/Ability.gd

# NEW - Add tags (backward compatible!)
@export var tags: Array[String] = []

# NEW - Helper methods
func has_tag(tag: String) -> bool:
    return tag in tags

func has_any_tag(check_tags: Array[String]) -> bool:
    for tag in check_tags:
        if tag in tags:
            return true
    return false
```

### Add Tags to Existing Abilities
```gdscript
# Abilities/Enemies/Bear/BearSwipe.tres
# (Edit in Godot editor or .tres file)

ability_name = "Bear Swipe"
tags = ["offensive", "melee", "physical"]  # ← Add this
```

```gdscript
# Abilities/Cat/QuickShot.tres
ability_name = "Quick Shot"
tags = ["offensive", "ranged", "physical", "projectile"]
```

```gdscript
# Abilities/ShieldBashAbility.gd
func _init():
    # ... existing code ...
    tags = ["offensive", "melee", "physical", "push"]
```

### Testing Checkpoint 2
```gdscript
func test_tags_work():
    var fireball = load("res://Abilities/Examples/Fireball.tres")
    fireball.tags = ["offensive", "fire", "aoe"]

    assert(fireball.has_tag("fire"))
    assert(fireball.has_any_tag(["ice", "fire"]))
    assert(not fireball.has_tag("healing"))

func test_old_abilities_without_tags_work():
    var old_ability = Ability.new()
    # No tags set - should default to empty
    assert(old_ability.tags.is_empty())
    assert(not old_ability.has_tag("anything"))
```

### Manual Test
- [ ] Load all ability .tres files - no errors
- [ ] Use abilities in game - still work
- [ ] Check tags in inspector - show up correctly

### Commit Point
```bash
git add Abilities/
git commit -m "Migration: Step 2 - Add tag system to abilities"
git tag migration-step-2
```

---

## Step 3: Modifier System (5 Days)

### Goal
Implement modifier system that coexists with old direct value access.

### Phase 3A: Create Base Infrastructure (2 days)

```gdscript
# core/ModifierQuery.gd
class_name ModifierQuery
extends RefCounted

enum Type {
    DAMAGE,
    CRIT_CHANCE,
    ABILITY_COST,
    ABILITY_RANGE,
    MOVE_RANGE,
    DEFENSE,
    # ... more
}
```

```gdscript
# core/Modifier.gd
class_name Modifier
extends Resource

enum ModifierType {
    FLAT_ADD,
    PERCENT_ADD,
    FLAT_MULTIPLY,
    OVERRIDE
}

@export var query_type: ModifierQuery.Type
@export var modifier_type: ModifierType
@export var value: float
@export var priority: int = 0

var source: Entity
var condition: Callable  # Optional condition check

func applies_to_context(context: Dictionary) -> bool:
    if condition:
        return condition.call(context)
    return true
```

```gdscript
# autoload/ModifierSystem.gd (NEW AUTOLOAD)
class_name ModifierSystem
extends Node

var active_modifiers: Dictionary = {}  # Entity → Array[Modifier]
var cache: Dictionary = {}  # Cache key → value

func add_modifier(owner: Entity, modifier: Modifier):
    if owner not in active_modifiers:
        active_modifiers[owner] = []
    active_modifiers[owner].append(modifier)
    _invalidate_cache(owner, modifier.query_type)

func remove_modifier(owner: Entity, modifier: Modifier):
    if owner in active_modifiers:
        active_modifiers[owner].erase(modifier)
        _invalidate_cache(owner, modifier.query_type)

func query_value(query: ModifierQuery.Type, base_value: float, context: Dictionary) -> float:
    # Cache key
    var cache_key = _make_cache_key(query, context)
    if cache_key in cache:
        return cache[cache_key]

    # Gather modifiers
    var owner = context.get("owner")
    if not owner or owner not in active_modifiers:
        return base_value

    var modifiers = active_modifiers[owner]
    var result = base_value

    # Phase 1: Flat additions
    for mod in modifiers:
        if mod.query_type == query and mod.modifier_type == Modifier.ModifierType.FLAT_ADD:
            if mod.applies_to_context(context):
                result += mod.value

    # Phase 2: Percent additions
    for mod in modifiers:
        if mod.query_type == query and mod.modifier_type == Modifier.ModifierType.PERCENT_ADD:
            if mod.applies_to_context(context):
                result += base_value * (mod.value / 100.0)

    # Phase 3: Multipliers
    for mod in modifiers:
        if mod.query_type == query and mod.modifier_type == Modifier.ModifierType.FLAT_MULTIPLY:
            if mod.applies_to_context(context):
                result *= mod.value

    # Phase 4: Overrides
    for mod in modifiers:
        if mod.query_type == query and mod.modifier_type == Modifier.ModifierType.OVERRIDE:
            if mod.applies_to_context(context):
                result = mod.value

    # Cache result
    cache[cache_key] = result
    return result

func _make_cache_key(query: ModifierQuery.Type, context: Dictionary) -> String:
    return "%s_%s" % [query, hash(context)]

func _invalidate_cache(owner: Entity, query_type: ModifierQuery.Type):
    # Clear cache entries for this owner/query
    pass  # Simple: just clear all cache
```

### Phase 3B: Adapter - Dual Access Pattern (1 day)

```gdscript
# Abilities/Ability.gd

# OLD way (still works!)
@export var range: int = 1

# NEW way - Add helper function
func get_effective_range(caster: Entity) -> int:
    if not FeatureFlags.use_modifier_system:
        return range  # ← Fallback to old way

    # NEW: Query with modifiers
    return int(ModifierSystem.query_value(
        ModifierQuery.Type.ABILITY_RANGE,
        range,
        {"owner": caster, "ability": self}
    ))
```

### Phase 3C: Retrofit ONE Ability (2 days)

Pick the simplest ability to test with - let's say "Quick Shot"

```gdscript
# Abilities/Ability.gd - execute() method

func execute(caster, target_cell, game_board):
    # OLD CODE:
    # var effective_range = range  # ← Direct access

    # NEW CODE (with fallback):
    var effective_range = get_effective_range(caster)  # ← Uses modifiers if enabled

    # Rest of code stays the same!
    # ...
```

### Testing Checkpoint 3

```gdscript
func test_modifier_system_disabled():
    FeatureFlags.use_modifier_system = false

    var ability = Ability.new()
    ability.range = 5

    var unit = Unit.new()
    assert(ability.get_effective_range(unit) == 5, "Should return base range")

func test_modifier_system_enabled():
    FeatureFlags.use_modifier_system = true

    var ability = Ability.new()
    ability.range = 5

    var unit = Unit.new()

    # Add a +2 range modifier
    var modifier = Modifier.new()
    modifier.query_type = ModifierQuery.Type.ABILITY_RANGE
    modifier.modifier_type = Modifier.ModifierType.FLAT_ADD
    modifier.value = 2

    ModifierSystem.add_modifier(unit, modifier)

    assert(ability.get_effective_range(unit) == 7, "Should add modifier")

func test_modifier_with_condition():
    FeatureFlags.use_modifier_system = true

    var fireball = Ability.new()
    fireball.range = 6
    fireball.tags = ["fire"]

    var unit = Unit.new()

    # Modifier only applies to fire abilities
    var modifier = Modifier.new()
    modifier.query_type = ModifierQuery.Type.ABILITY_RANGE
    modifier.modifier_type = Modifier.ModifierType.FLAT_ADD
    modifier.value = 1
    modifier.condition = func(ctx): return ctx.ability.has_tag("fire")

    ModifierSystem.add_modifier(unit, modifier)

    assert(fireball.get_effective_range(unit) == 7, "Fire ability gets +1 range")
```

### Manual Test
- [ ] Toggle `FeatureFlags.use_modifier_system` on/off
- [ ] Play game with Quick Shot - range works normally (off)
- [ ] Turn on modifier system - Quick Shot still works (on)
- [ ] Add a test modifier in code - Quick Shot range changes!

### Commit Point
```bash
git add core/Modifier*.gd autoload/ModifierSystem.gd Abilities/Ability.gd
git commit -m "Migration: Step 3 - Add modifier system with dual access"
git tag migration-step-3
```

### Rollback Strategy
```gdscript
# If broken, just disable:
FeatureFlags.use_modifier_system = false
# Game falls back to old behavior automatically!
```

---

## Step 4: First Relic (3 Days)

### Goal
Create ONE working relic that uses the new systems. Prove the architecture works!

### Create Relic Base Class

```gdscript
# relics/Relic.gd
class_name Relic
extends Resource

@export var relic_name: String
@export var description: String
@export var icon: Texture2D

var owner: Entity
var active_modifiers: Array[Modifier] = []
var event_connections: Array[Dictionary] = []

func activate(p_owner: Entity):
    owner = p_owner
    _on_activate()

func deactivate():
    # Clean up modifiers
    for mod in active_modifiers:
        ModifierSystem.remove_modifier(owner, mod)
    active_modifiers.clear()

    # Clean up events
    for conn in event_connections:
        conn.signal.disconnect(conn.callable)
    event_connections.clear()

    _on_deactivate()
    owner = null

## Override in subclasses
func _on_activate():
    pass

func _on_deactivate():
    pass

## Helper
func add_modifier(modifier: Modifier):
    modifier.source = owner
    ModifierSystem.add_modifier(owner, modifier)
    active_modifiers.append(modifier)

func connect_event(sig: Signal, callable: Callable):
    sig.connect(callable)
    event_connections.append({"signal": sig, "callable": callable})
```

### Create Simple Relic - "Archer's Focus" (+1 range to ranged abilities)

```gdscript
# relics/ArchersFocus.gd
class_name ArchersFocusRelic
extends Relic

func _init():
    relic_name = "Archer's Focus"
    description = "+1 range to all ranged abilities"

func _on_activate():
    # Only active if modifier system enabled
    if not FeatureFlags.use_modifier_system:
        push_warning("Relic requires modifier system to be enabled")
        return

    var modifier = Modifier.new()
    modifier.query_type = ModifierQuery.Type.ABILITY_RANGE
    modifier.modifier_type = Modifier.ModifierType.FLAT_ADD
    modifier.value = 1
    modifier.condition = func(ctx):
        var ability = ctx.get("ability")
        return ability and ability.has_tag("ranged")

    add_modifier(modifier)

    if OS.is_debug_build():
        print("[Relic] Archer's Focus activated for ", owner.unit_name)
```

### Create Relic Manager (Simple Version)

```gdscript
# autoload/RelicManager.gd (NEW AUTOLOAD)
class_name RelicManager
extends Node

var unit_relics: Dictionary = {}  # Unit → Array[Relic]

func equip_relic(unit: Entity, relic: Relic):
    if not FeatureFlags.use_relic_system:
        push_warning("Relic system disabled")
        return

    if unit not in unit_relics:
        unit_relics[unit] = []

    relic.activate(unit)
    unit_relics[unit].append(relic)

    print("[RelicManager] Equipped '%s' to %s" % [relic.relic_name, unit.unit_name])

func unequip_relic(unit: Entity, relic: Relic):
    if unit not in unit_relics:
        return

    relic.deactivate()
    unit_relics[unit].erase(relic)

func get_relics(unit: Entity) -> Array[Relic]:
    return unit_relics.get(unit, [])
```

### Test Relic in Game

```gdscript
# Add to GameBoard._ready() for testing:
func _ready():
    # ... existing code ...

    # TEST RELIC (remove after validation)
    if FeatureFlags.use_relic_system:
        var cat = get_node("Cat")  # Your archer unit
        var relic = ArchersFocusRelic.new()
        RelicManager.equip_relic(cat, relic)
        print("✅ Test relic equipped to Cat")
```

### Testing Checkpoint 4

```gdscript
func test_relic_activation():
    FeatureFlags.use_modifier_system = true
    FeatureFlags.use_relic_system = true

    var unit = Unit.new()
    unit.unit_name = "Archer"

    var relic = ArchersFocusRelic.new()
    RelicManager.equip_relic(unit, relic)

    # Check modifier was added
    assert(relic.active_modifiers.size() > 0, "Relic should add modifiers")

func test_relic_deactivation():
    FeatureFlags.use_modifier_system = true
    FeatureFlags.use_relic_system = true

    var unit = Unit.new()
    var relic = ArchersFocusRelic.new()

    RelicManager.equip_relic(unit, relic)
    RelicManager.unequip_relic(unit, relic)

    # Check modifier was removed
    assert(relic.active_modifiers.is_empty(), "Relic should remove modifiers")

func test_relic_affects_ability_range():
    FeatureFlags.use_modifier_system = true
    FeatureFlags.use_relic_system = true

    var archer = Unit.new()
    var quick_shot = Ability.new()
    quick_shot.range = 6
    quick_shot.tags = ["ranged"]

    # Before relic
    assert(quick_shot.get_effective_range(archer) == 6)

    # Equip relic
    var relic = ArchersFocusRelic.new()
    RelicManager.equip_relic(archer, relic)

    # After relic
    assert(quick_shot.get_effective_range(archer) == 7, "Relic should add +1 range!")
```

### Manual Test - THE BIG VALIDATION!

1. **Enable systems:**
   ```gdscript
   FeatureFlags.use_modifier_system = true
   FeatureFlags.use_relic_system = true
   ```

2. **Play the game:**
   - [ ] Cat has "Archer's Focus" relic equipped
   - [ ] Select Cat
   - [ ] Press Quick Shot ability button
   - [ ] **CHECK: Yellow target overlay shows 1 extra cell of range!** 🎯
   - [ ] Fire Quick Shot at the extended range
   - [ ] **CHECK: It works! Arrow hits target at range 7 instead of 6!** ✅

3. **Disable relic system:**
   ```gdscript
   FeatureFlags.use_relic_system = false
   ```
   - [ ] Game still works normally
   - [ ] Quick Shot returns to base range 6

**IF THIS WORKS → THE ARCHITECTURE IS VALIDATED! 🎉**

### Commit Point
```bash
git add relics/ autoload/RelicManager.gd
git commit -m "Migration: Step 4 - First working relic (Archer's Focus)"
git tag migration-step-4
```

---

## Step 5-8: Remaining Steps (Summary)

### Step 5: Query System (4 days)
- Create WorldQuery interface
- Adapter pattern for GameBoard queries
- Test with "nearby ally" modifiers

### Step 6: Effect Queue (4 days)
- Create EffectQueue system
- Integrate with one ability
- Test effect chaining

### Step 7: Relic Manager UI (3 days)
- Create relic display UI
- Show active relics on units
- Equip/unequip interface

### Step 8: Mass Migration (10 days)
- Convert 5 abilities at a time
- Test each batch thoroughly
- Create 10 more relics

---

## Testing Strategy for Each Step

### Automated Tests (Run After Every Commit)
```gdscript
# tests/TestRunner.gd
extends Node

func _ready():
    run_all_tests()

func run_all_tests():
    print("=== Running Migration Tests ===")

    test_game_starts()
    test_player_movement()
    test_abilities()
    test_damage()
    test_ai()

    # New system tests
    if FeatureFlags.use_typed_events:
        test_typed_events()

    if FeatureFlags.use_modifier_system:
        test_modifiers()

    if FeatureFlags.use_relic_system:
        test_relics()

    print("✅ All tests passed!")
```

### Manual Test Checklist (After Every Step)
```
[ ] Game starts without errors
[ ] Player can move unit
[ ] Player can use ability
[ ] Enemy AI takes turn
[ ] Intents display correctly
[ ] Damage numbers appear
[ ] Units can die
[ ] Turn order works
[ ] Performance is acceptable
[ ] New feature works (if applicable)
[ ] Old features still work
```

---

## Rollback Procedures

### Quick Rollback (Feature Flag)
```gdscript
# If something breaks, instantly disable:
FeatureFlags.use_modifier_system = false
# Game immediately reverts to old behavior
```

### Full Rollback (Git)
```bash
# See all migration checkpoints:
git tag -l "migration-step-*"

# Rollback to step 3:
git reset --hard migration-step-3

# Or create rollback branch:
git checkout -b rollback-investigate migration-step-3
```

### Partial Rollback (Keep Some, Revert Some)
```bash
# Keep new files but revert changes to old files:
git checkout migration-step-3 -- Abilities/Ability.gd
git commit -m "Revert Ability.gd changes, keep new systems"
```

---

## Progress Tracking

### Weekly Milestones

**Week 1:**
- Day 1-2: Step 0 (Preparation)
- Day 3-5: Step 1 (EventBus)

**Week 2:**
- Day 1-2: Step 2 (Tags)
- Day 3-7: Step 3 (Modifiers)

**Week 3:**
- Day 1-3: Step 4 (First Relic) ← **VALIDATION POINT!**
- Day 4-7: Step 5 (Query System)

**Week 4:**
- Day 1-4: Step 6 (Effect Queue)
- Day 5-7: Step 7 (Relic Manager)

**Week 5-6:**
- Step 8 (Mass Migration)

### Validation Gates

**Gate 1 (End of Week 2): "Can We Query Values?"**
- ✅ Modifier system works
- ✅ Can add modifiers to units
- ✅ Abilities query modifiers
- ✅ Old code still works with flag off

**Gate 2 (End of Week 3): "Does ONE Relic Work?"** ⭐ **MOST CRITICAL**
- ✅ Relic can be equipped
- ✅ Relic modifies ability behavior
- ✅ Relic can be unequipped
- ✅ Visible effect in game (range increase)

**Gate 3 (End of Week 4): "Can Relics React to Events?"**
- ✅ Event-based relics work
- ✅ Effect chaining works
- ✅ Multiple relics coexist

**Gate 4 (End of Week 6): "Can We Ship?"**
- ✅ 10+ relics working
- ✅ All abilities migrated
- ✅ Performance acceptable
- ✅ No regressions

---

## Risk Mitigation

### High-Risk Changes
1. **Ability.execute() refactor** - Touches EVERY ability
   - **Mitigation:** Feature flag, adapter pattern, test each ability
2. **Effect Queue integration** - Changes execution order
   - **Mitigation:** Keep old execution path, parallel testing
3. **Mass migration** - Many files changed at once
   - **Mitigation:** Batch migrations, test each batch

### Contingency Plans

#### If Step 4 (First Relic) Fails
This is the critical validation step. If it fails:
1. **Don't panic** - We have rollback tags
2. **Investigate** - Use debug logging
3. **Simplify** - Maybe start with simpler modifier (damage instead of range)
4. **Iterate** - Fix issues, try again
5. **If still broken** - Rollback to step 3, re-evaluate architecture

#### If Performance Degrades
1. **Profile** - Find bottlenecks
2. **Cache** - Add caching to ModifierSystem
3. **Optimize** - Reduce query frequency
4. **If unfixable** - Feature flag off, continue old way

---

## Success Metrics

### Performance Targets
- Game startup: < 2 seconds (same as current)
- Frame rate: 60fps (same as current)
- Ability execution: < 100ms (same as current)
- Modifier query: < 1ms (new)

### Feature Completeness
- [ ] 1 working relic by Week 3
- [ ] 5 working relics by Week 4
- [ ] 10 working relics by Week 6
- [ ] All existing abilities still work
- [ ] No visual regressions

### Code Quality
- [ ] All steps have tests
- [ ] All commits are tagged
- [ ] All feature flags work
- [ ] Documentation updated

---

## Decision Points

### Week 3 Decision: "Continue or Pivot?"
After Step 4 (First Relic):

**IF Successful:**
- ✅ Continue with remaining steps
- ✅ Start planning additional relics
- ✅ Consider speeding up timeline

**IF Problems:**
- ⚠️ Debug and iterate (spend extra week)
- ⚠️ Simplify architecture if needed
- ⚠️ Re-evaluate complexity

**IF Failure:**
- 🛑 Rollback to step 3
- 🛑 Investigate root cause
- 🛑 Either fix architecture or abandon migration

---

## Communication Plan

### Daily Updates
- What was completed today
- What's blocked
- What's next

### Weekly Demo
- Show working feature
- Run tests in front of stakeholders
- Toggle feature flags to show rollback works

### Documentation
- Update this document after each step
- Add lessons learned
- Document workarounds

---

## Final Thoughts

This migration plan prioritizes **safety and validation** over speed. The critical moment is **Step 4 - First Relic**. If that works, the entire architecture is validated and the rest is just implementation.

**The beauty of this approach:**
- ✅ Game stays playable throughout
- ✅ Can demo progress weekly
- ✅ Easy to rollback any step
- ✅ New and old code coexist
- ✅ Low risk, high confidence

**Next Action:** Start with Step 0 (Preparation). Should I create the FeatureFlags autoload and test harness?
