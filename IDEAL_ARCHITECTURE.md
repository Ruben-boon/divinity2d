# Ideal Scalable Architecture for Tactical RPG
**Ultra-Scalable System Design for Relics, Modifiers, and Complex Interactions**

---

## Design Philosophy

### Core Principles
1. **Event-Driven Architecture** - All state changes flow through events
2. **Modifier Pipeline Pattern** - All values are calculated dynamically through pipelines
3. **Component-Based Design** - Systems are loosely coupled, communicate via interfaces
4. **Data-Driven Content** - Relics/effects are data configurations, not code
5. **Hookable Decision Points** - Every calculation has hooks for modification
6. **Query-Based World Access** - Read game state through queries, not direct references
7. **Effect Queue Pattern** - Effects execute in controlled sequence with interception points

### What This Enables
- ✅ "Add +1 range to all fire abilities" - Modifier pipeline
- ✅ "On damage dealt, apply burn" - Event listeners
- ✅ "On defensive ability, create explosion" - Tag system + event listeners
- ✅ "First attack costs 0 AP" - Modifier pipeline + tracking
- ✅ "+2 defense on fire tiles" - Context-aware modifiers
- ✅ "Crit chance increases by 5% per nearby ally" - Query system + modifiers
- ✅ "When HP below 50%, abilities cost 1 less AP" - Conditional modifiers
- ✅ "Enemies killed by fire explode" - Event listeners with conditions

---

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────────┐
│                    GAME LAYER (Turn Management, AI)              │
│  - TurnManager: Handles initiative, turn progression            │
│  - AIController: Makes decisions, returns Commands              │
│  - GameState: Immutable snapshot for queries                    │
└─────────────────────────────────────────────────────────────────┘
                              ↓ Uses
┌─────────────────────────────────────────────────────────────────┐
│                 COMMAND LAYER (Actions/Abilities)                │
│  - MoveCommand, AttackCommand, AbilityCommand                   │
│  - Validation before execution                                  │
│  - Undo/redo support (optional)                                 │
│  - Emits events at each phase                                   │
└─────────────────────────────────────────────────────────────────┘
                              ↓ Emits Events
┌─────────────────────────────────────────────────────────────────┐
│                    EVENT SYSTEM (Message Bus)                    │
│  - Typed events: DamageEvent, MovementEvent, AbilityUsedEvent  │
│  - "Before" and "After" phases for everything                   │
│  - Priority-ordered listeners                                   │
│  - Cancellable events                                           │
│  - Event history/replay for debugging                           │
└─────────────────────────────────────────────────────────────────┘
                              ↓ Triggers
┌─────────────────────────────────────────────────────────────────┐
│              MODIFIER SYSTEM (Value Pipeline)                    │
│  - ModifierQuery: "What is the effective damage?"               │
│  - ModifierContext: Who, what, when, where, why                 │
│  - ModifierPipeline: base → +flat → *mult → override            │
│  - Cached with invalidation                                     │
└─────────────────────────────────────────────────────────────────┘
                              ↓ Modifies
┌─────────────────────────────────────────────────────────────────┐
│                ENTITY SYSTEM (Units, Tiles, World)               │
│  - Entity: Base class with ID, tags, components                │
│  - UnitEntity: HP, stats, position, inventory                  │
│  - TileEntity: Position, type, effects                         │
│  - AbilityEntity: Cost, range, effects, tags                   │
└─────────────────────────────────────────────────────────────────┘
                              ↓ Queried By
┌─────────────────────────────────────────────────────────────────┐
│                  QUERY SYSTEM (World Inspection)                 │
│  - WorldQuery: Find entities by criteria                        │
│  - PathQuery: Pathfinding, LOS checks                          │
│  - RelationQuery: Allies, enemies, adjacency                   │
│  - StatQuery: Get effective stats with context                 │
└─────────────────────────────────────────────────────────────────┘
                              ↑ Used By
┌─────────────────────────────────────────────────────────────────┐
│                 RELIC/EFFECT SYSTEM (Behaviors)                  │
│  - Relic: Collection of modifiers + event listeners            │
│  - PassiveEffect: Always active modifiers                      │
│  - TriggeredEffect: Event listeners with conditions            │
│  - StatusEffect: Time-limited effects                          │
└─────────────────────────────────────────────────────────────────┘
```

---

## System 1: Event System (Message Bus)

### Purpose
**Every state change in the game flows through events.** This allows relics/modifiers to react to anything that happens.

### Event Types & Phases

#### Damage Events
```gdscript
# BEFORE events - can be modified or cancelled
EventBus.before_damage_calculated.emit(DamageEvent)
EventBus.before_damage_applied.emit(DamageEvent)

# AFTER events - for reactions
EventBus.after_damage_calculated.emit(DamageEvent)
EventBus.after_damage_applied.emit(DamageEvent)
EventBus.unit_damaged.emit(DamageEvent)
EventBus.unit_died.emit(DeathEvent)
```

#### Ability Events
```gdscript
EventBus.before_ability_used.emit(AbilityEvent)
EventBus.before_ability_cost_calculated.emit(AbilityEvent)
EventBus.after_ability_used.emit(AbilityEvent)
EventBus.ability_hit.emit(AbilityEvent)  # Per target hit
```

#### Movement Events
```gdscript
EventBus.before_movement.emit(MovementEvent)
EventBus.tile_entered.emit(MovementEvent)
EventBus.tile_exited.emit(MovementEvent)
EventBus.after_movement.emit(MovementEvent)
```

#### Turn Events
```gdscript
EventBus.turn_started.emit(TurnEvent)
EventBus.turn_ended.emit(TurnEvent)
EventBus.round_started.emit(RoundEvent)
```

#### Status Effect Events
```gdscript
EventBus.before_status_applied.emit(StatusEvent)
EventBus.status_applied.emit(StatusEvent)
EventBus.status_removed.emit(StatusEvent)
EventBus.status_tick.emit(StatusEvent)
```

### Event Data Classes

```gdscript
class_name DamageEvent
extends GameEvent

var source: Entity          # Who/what caused damage
var target: Entity          # Who is taking damage
var base_damage: int        # Before modifiers
var final_damage: int       # After modifiers (can be modified)
var damage_type: DamageType # Physical, magical, fire, poison, etc.
var is_crit: bool           # Was this a crit?
var source_ability: Ability # What ability caused this?
var context: Dictionary     # Additional context (distance, flanking, etc.)
var cancelled: bool = false # Can listeners cancel this?

func cancel():
    cancelled = true

func modify_damage(amount: int):
    final_damage += amount

func multiply_damage(multiplier: float):
    final_damage = int(final_damage * multiplier)
```

```gdscript
class_name AbilityEvent
extends GameEvent

var caster: Entity
var ability: Ability
var target_cell: Vector2
var affected_units: Array[Entity]
var base_cost: int          # Base AP cost
var final_cost: int         # After modifiers
var base_range: int
var final_range: int
var cancelled: bool = false
var context: Dictionary

func get_tags() -> Array[String]:
    return ability.tags  # ["offensive", "fire", "aoe"]
```

### Event Priority System

```gdscript
# Priority levels (higher = earlier)
enum EventPriority {
    HIGHEST = 100,  # Cancellation, blocking
    HIGH = 50,      # Major modifications
    NORMAL = 0,     # Most relics/effects
    LOW = -50,      # Reactions, cleanup
    LOWEST = -100   # Logging, UI updates
}

# Usage:
EventBus.before_damage_applied.connect(_on_damage, EventPriority.HIGH)
```

### Example: "On Damage Dealt, Apply Burn" Relic

```gdscript
class_name BurnOnHitRelic
extends Relic

var owner: Entity

func _init(p_owner: Entity):
    owner = p_owner
    # Listen to damage events
    EventBus.after_damage_applied.connect(_on_damage_dealt)

func _on_damage_dealt(event: DamageEvent):
    # Only trigger if owner dealt the damage
    if event.source != owner:
        return

    # Only trigger on fire damage
    if event.damage_type != DamageType.FIRE:
        return

    # Apply burn status effect
    var burn = BurnEffect.new(duration = 3, damage_per_turn = 2)
    event.target.add_status_effect(burn)
```

---

## System 2: Modifier System (Value Pipeline)

### Purpose
**All dynamic values (damage, range, cost, stats) are calculated through modifier pipelines.** This allows relics to modify any value in the game.

### Modifier Query Pattern

```gdscript
# Instead of accessing values directly:
var damage = ability.damage  # ❌ WRONG - ignores modifiers

# Query the effective value with context:
var damage = ModifierSystem.query_value(
    ModifierQuery.DAMAGE,
    base_value = ability.damage,
    context = {
        "source": caster,
        "target": target,
        "ability": ability,
        "damage_type": DamageType.PHYSICAL
    }
)  # ✅ RIGHT - includes all modifiers
```

### Query Types

```gdscript
enum ModifierQuery {
    # Combat
    DAMAGE,
    CRIT_CHANCE,
    CRIT_MULTIPLIER,
    ARMOR,
    RESISTANCE,

    # Abilities
    ABILITY_COST,
    ABILITY_RANGE,
    ABILITY_AOE_SIZE,
    ABILITY_COOLDOWN,

    # Stats
    MAX_HP,
    ATTACK,
    DEFENSE,
    SPEED,
    MOVE_RANGE,

    # Resources
    ACTION_POINTS,
    AP_REGEN_PER_TURN,
}
```

### Modifier Types & Priority

```gdscript
class_name Modifier
extends Resource

enum Type {
    FLAT_ADD,      # +5 damage (priority: 100)
    PERCENT_ADD,   # +20% damage (priority: 200)
    FLAT_MULTIPLY, # *1.5 damage (priority: 300)
    OVERRIDE       # Set to 10 (priority: 400)
}

var query_type: ModifierQuery
var modifier_type: Type
var value: float
var condition: Callable  # Optional: Only apply if condition(context) returns true
var priority: int        # Custom priority override
var source: Entity       # Who provides this modifier?
var tags: Array[String]  # For filtering ("fire_damage", "first_attack")
```

### Modifier Pipeline Execution

```gdscript
class_name ModifierSystem
extends Node

static func query_value(query: ModifierQuery, base_value: float, context: Dictionary) -> float:
    # Get all active modifiers for this query
    var modifiers = _get_active_modifiers(query, context)

    var result = base_value

    # Phase 1: Flat additions (+5, +10, +3)
    for mod in _filter_by_type(modifiers, Modifier.Type.FLAT_ADD):
        if _check_condition(mod, context):
            result += mod.value

    # Phase 2: Percent additions (+20%, +15%)
    for mod in _filter_by_type(modifiers, Modifier.Type.PERCENT_ADD):
        if _check_condition(mod, context):
            result += base_value * (mod.value / 100.0)

    # Phase 3: Multipliers (*1.5, *2.0)
    for mod in _filter_by_type(modifiers, Modifier.Type.FLAT_MULTIPLY):
        if _check_condition(mod, context):
            result *= mod.value

    # Phase 4: Overrides (set to X, max of Y)
    for mod in _filter_by_type(modifiers, Modifier.Type.OVERRIDE):
        if _check_condition(mod, context):
            result = mod.value

    return result
```

### Example: "+1 Range to All Fire Abilities" Relic

```gdscript
class_name FireRangeRelic
extends Relic

var owner: Entity

func _init(p_owner: Entity):
    owner = p_owner

    # Create a range modifier
    var modifier = Modifier.new()
    modifier.query_type = ModifierQuery.ABILITY_RANGE
    modifier.modifier_type = Modifier.Type.FLAT_ADD
    modifier.value = 1
    modifier.source = owner
    modifier.condition = func(context):
        # Only apply to fire abilities
        var ability = context.get("ability")
        return ability and ability.has_tag("fire")

    # Register modifier
    ModifierSystem.add_modifier(owner, modifier)
```

### Example: "First Attack Each Turn Costs 0 AP" Relic

```gdscript
class_name FreeFirstAttackRelic
extends Relic

var owner: Entity
var attacks_this_turn: int = 0

func _init(p_owner: Entity):
    owner = p_owner

    # Reset counter on turn start
    EventBus.turn_started.connect(_on_turn_start)

    # Count attacks
    EventBus.after_ability_used.connect(_on_ability_used)

    # Modify AP cost
    var modifier = Modifier.new()
    modifier.query_type = ModifierQuery.ABILITY_COST
    modifier.modifier_type = Modifier.Type.FLAT_ADD
    modifier.value = -999  # Effectively 0
    modifier.source = owner
    modifier.condition = func(context):
        # Only first attack
        if attacks_this_turn > 0:
            return false
        # Only offensive abilities
        var ability = context.get("ability")
        return ability and ability.has_tag("offensive")

    ModifierSystem.add_modifier(owner, modifier)

func _on_turn_start(event: TurnEvent):
    if event.unit == owner:
        attacks_this_turn = 0

func _on_ability_used(event: AbilityEvent):
    if event.caster == owner and event.ability.has_tag("offensive"):
        attacks_this_turn += 1
```

---

## System 3: Tag System (Classification)

### Purpose
**Tag everything** - abilities, damage types, units, tiles. This allows relics to filter what they affect.

### Ability Tags

```gdscript
class_name Ability
extends Resource

@export var tags: Array[String] = []

# Common tags:
# - "offensive", "defensive", "utility", "movement"
# - "melee", "ranged", "projectile", "aoe"
# - "fire", "ice", "poison", "physical", "magical"
# - "healing", "buff", "debuff", "control"
# - "dash", "teleport", "push", "pull"

func has_tag(tag: String) -> bool:
    return tag in tags

func has_any_tag(tags_to_check: Array[String]) -> bool:
    for tag in tags_to_check:
        if tag in tags:
            return true
    return false

func has_all_tags(tags_to_check: Array[String]) -> bool:
    for tag in tags_to_check:
        if tag not in tags:
            return false
    return true
```

### Unit Tags

```gdscript
class_name Unit
extends Entity

@export var tags: Array[String] = []

# Common tags:
# - "player", "enemy", "boss", "minion", "summon"
# - "humanoid", "beast", "elemental", "undead"
# - "flying", "grounded", "aquatic"
# - "leader", "support", "tank", "damage_dealer"
```

### Tile Tags

```gdscript
class_name Tile
extends Entity

@export var tags: Array[String] = []

# Common tags:
# - "ground", "water", "lava", "ice", "void"
# - "difficult_terrain", "blocking", "high_ground"
# - "burning", "frozen", "electrified", "poisoned"
```

### Damage Tags

```gdscript
enum DamageType {
    PHYSICAL,
    MAGICAL,
    FIRE,
    ICE,
    POISON,
    LIGHTNING,
    HOLY,
    DARK
}
```

---

## System 4: Query System (World Inspection)

### Purpose
**Decouple game logic from world access.** Systems query the world without needing direct references.

### World Query Interface

```gdscript
class_name WorldQuery
extends RefCounted

static func get_all_units() -> Array[Entity]:
    return GameWorld.get_entities_by_type(Entity.Type.UNIT)

static func get_unit_at(cell: Vector2) -> Entity:
    return GameWorld.get_entity_at(cell)

static func get_units_in_radius(center: Vector2, radius: int) -> Array[Entity]:
    return GameWorld.get_entities_in_radius(center, radius)

static func get_allies_of(unit: Entity) -> Array[Entity]:
    return GameWorld.get_entities_by_team(unit.team)

static func get_enemies_of(unit: Entity) -> Array[Entity]:
    return GameWorld.get_entities_by_opposing_team(unit.team)

static func get_tile_at(cell: Vector2) -> Tile:
    return GameWorld.get_tile_at(cell)

static func get_tiles_in_area(cells: Array[Vector2]) -> Array[Tile]:
    return GameWorld.get_tiles_at(cells)

static func count_nearby_allies(unit: Entity, radius: int) -> int:
    var allies = get_allies_of(unit)
    var count = 0
    for ally in allies:
        if ally != unit and ally.distance_to(unit) <= radius:
            count += 1
    return count

static func is_on_tile_type(unit: Entity, tile_tag: String) -> bool:
    var tile = get_tile_at(unit.cell)
    return tile and tile.has_tag(tile_tag)
```

### Example: "Crit Chance +5% Per Nearby Ally" Relic

```gdscript
class_name PackTacticsRelic
extends Relic

var owner: Entity

func _init(p_owner: Entity):
    owner = p_owner

    var modifier = Modifier.new()
    modifier.query_type = ModifierQuery.CRIT_CHANCE
    modifier.modifier_type = Modifier.Type.FLAT_ADD
    modifier.source = owner
    modifier.condition = func(context):
        # Count allies within 2 cells
        var nearby_allies = WorldQuery.count_nearby_allies(owner, 2)
        # Set modifier value dynamically
        modifier.value = nearby_allies * 5
        return true

    ModifierSystem.add_modifier(owner, modifier)
```

### Example: "+2 Defense on Fire Tiles" Relic

```gdscript
class_name FireWalkerRelic
extends Relic

var owner: Entity

func _init(p_owner: Entity):
    owner = p_owner

    var modifier = Modifier.new()
    modifier.query_type = ModifierQuery.DEFENSE
    modifier.modifier_type = Modifier.Type.FLAT_ADD
    modifier.value = 2
    modifier.source = owner
    modifier.condition = func(context):
        # Only active when standing on fire tile
        return WorldQuery.is_on_tile_type(owner, "fire")

    ModifierSystem.add_modifier(owner, modifier)

    # Invalidate defense cache when moving
    EventBus.after_movement.connect(func(event):
        if event.unit == owner:
            ModifierSystem.invalidate_cache(owner, ModifierQuery.DEFENSE)
    )
```

---

## System 5: Relic System (Behavior Injection)

### Relic Base Class

```gdscript
class_name Relic
extends Resource

@export var relic_name: String
@export var description: String
@export var icon: Texture2D
@export var rarity: Rarity = Rarity.COMMON
@export var tags: Array[String] = []

var owner: Entity  # Set when equipped
var active_modifiers: Array[Modifier] = []
var event_connections: Array[Dictionary] = []

enum Rarity {
    COMMON,
    UNCOMMON,
    RARE,
    EPIC,
    LEGENDARY
}

## Called when relic is equipped to a unit
func activate(p_owner: Entity):
    owner = p_owner
    _on_activate()

## Called when relic is unequipped
func deactivate():
    # Disconnect all events
    for conn in event_connections:
        conn.signal.disconnect(conn.callable)
    event_connections.clear()

    # Remove all modifiers
    for mod in active_modifiers:
        ModifierSystem.remove_modifier(owner, mod)
    active_modifiers.clear()

    _on_deactivate()
    owner = null

## Override in subclasses
func _on_activate():
    pass

## Override in subclasses
func _on_deactivate():
    pass

## Helper: Add a modifier to owner
func add_modifier(modifier: Modifier):
    modifier.source = owner
    ModifierSystem.add_modifier(owner, modifier)
    active_modifiers.append(modifier)

## Helper: Connect to event with cleanup tracking
func connect_event(event_signal: Signal, callable: Callable, priority: int = 0):
    event_signal.connect(callable, priority)
    event_connections.append({
        "signal": event_signal,
        "callable": callable
    })
```

### Relic Manager

```gdscript
class_name RelicManager
extends Node

# Track all equipped relics
var unit_relics: Dictionary = {}  # Unit → Array[Relic]

func equip_relic(unit: Entity, relic: Relic):
    if unit not in unit_relics:
        unit_relics[unit] = []

    # Activate relic
    relic.activate(unit)
    unit_relics[unit].append(relic)

    # Emit event
    EventBus.relic_equipped.emit(unit, relic)

func unequip_relic(unit: Entity, relic: Relic):
    if unit not in unit_relics:
        return

    # Deactivate relic
    relic.deactivate()
    unit_relics[unit].erase(relic)

    # Emit event
    EventBus.relic_unequipped.emit(unit, relic)

func get_relics(unit: Entity) -> Array[Relic]:
    return unit_relics.get(unit, [])

func has_relic(unit: Entity, relic_name: String) -> bool:
    for relic in get_relics(unit):
        if relic.relic_name == relic_name:
            return true
    return false
```

---

## System 6: Effect Queue (Sequencing)

### Purpose
**Effects execute in a controlled sequence** with hooks at every step. This prevents infinite loops and allows "before effect" reactions.

### Effect Queue Pattern

```gdscript
class_name EffectQueue
extends Node

var queue: Array[QueuedEffect] = []
var is_processing: bool = false

class QueuedEffect:
    var effect: Callable
    var source: Entity
    var target: Entity
    var priority: int
    var context: Dictionary

func enqueue(effect: Callable, source: Entity, target: Entity, priority: int = 0, context: Dictionary = {}):
    var queued = QueuedEffect.new()
    queued.effect = effect
    queued.source = source
    queued.target = target
    queued.priority = priority
    queued.context = context

    queue.append(queued)

func process():
    if is_processing:
        push_warning("Effect queue is already processing!")
        return

    is_processing = true

    # Sort by priority
    queue.sort_custom(func(a, b): return a.priority > b.priority)

    # Execute each effect
    while not queue.is_empty():
        var queued = queue.pop_front()

        # Emit before event
        EventBus.before_effect_executed.emit(queued)

        # Execute effect
        queued.effect.call()

        # Emit after event
        EventBus.after_effect_executed.emit(queued)

        # Note: Effects might enqueue MORE effects!
        # They'll be processed in order

    is_processing = false

func clear():
    queue.clear()
```

### Example: Chaining Effects

```gdscript
# Relic: "When enemy dies, heal all allies for 5 HP"
class_name LifeStealAuraRelic
extends Relic

func _on_activate():
    connect_event(EventBus.unit_died, _on_enemy_died)

func _on_enemy_died(event: DeathEvent):
    if event.unit.is_enemy():
        # Enqueue heal effects for all allies
        for ally in WorldQuery.get_allies_of(owner):
            EffectQueue.enqueue(
                func(): ally.heal(5),
                owner,
                ally,
                priority = 0
            )

        # Process effects
        EffectQueue.process()
```

---

## System 7: Ability Execution with Full Hooks

### Complete Ability Execution Flow

```gdscript
class_name Ability
extends Resource

func execute(caster: Entity, target_cell: Vector2, world: World) -> bool:
    # ========== PHASE 1: PRE-VALIDATION ==========
    var context = {
        "caster": caster,
        "ability": self,
        "target_cell": target_cell,
        "affected_units": []
    }

    # Event: Before ability used (cancellable)
    var event = AbilityEvent.new(context)
    EventBus.before_ability_used.emit(event)
    if event.cancelled:
        return false

    # ========== PHASE 2: COST CALCULATION ==========
    # Query effective cost (includes modifiers!)
    var effective_cost = ModifierSystem.query_value(
        ModifierQuery.ABILITY_COST,
        base_value = action_point_cost,
        context = context
    )
    context["final_cost"] = effective_cost

    # Event: Before AP spent (cancellable)
    EventBus.before_ap_spent.emit(caster, effective_cost, self)

    # Spend AP
    if not caster.spend_action_points(effective_cost):
        return false

    EventBus.after_ap_spent.emit(caster, effective_cost, self)

    # ========== PHASE 3: RANGE CALCULATION ==========
    # Query effective range (includes modifiers!)
    var effective_range = ModifierSystem.query_value(
        ModifierQuery.ABILITY_RANGE,
        base_value = range,
        context = context
    )

    # Validate range
    if not _is_in_range(caster.cell, target_cell, effective_range):
        return false

    # ========== PHASE 4: MOVEMENT (if needed) ==========
    if targeting_pattern.requires_movement_to(target_cell, caster.cell):
        var move_event = MovementEvent.new(caster, caster.cell, target_cell)
        EventBus.before_movement.emit(move_event)
        if move_event.cancelled:
            return false

        await world.move_unit(caster, target_cell)

        EventBus.after_movement.emit(move_event)

    # ========== PHASE 5: ATTACK ANIMATION ==========
    await caster.play_attack_animation(target_cell)

    # ========== PHASE 6: EFFECT EXECUTION ==========
    # Get affected cells (with effective range!)
    var affected_cells = targeting_pattern.get_affected_cells(
        target_cell,
        caster.cell,
        world,
        effective_range  # ← Modified range!
    )

    # Execute effects on each cell
    for cell in affected_cells:
        var target_unit = world.get_unit_at(cell)
        if not target_unit:
            continue

        context["affected_units"].append(target_unit)

        # Execute each effect
        for effect in effects:
            EffectQueue.enqueue(
                func(): effect.execute(caster, target_unit, world, context),
                caster,
                target_unit
            )

    # Process effect queue
    EffectQueue.process()

    # ========== PHASE 7: POST-ABILITY ==========
    # Set cooldown
    current_cooldown = cooldown_turns

    # Event: After ability used
    var post_event = AbilityEvent.new(context)
    EventBus.after_ability_used.emit(post_event)

    return true
```

---

## Complete Example: Complex Relic Chain

### Example Setup
```gdscript
# Unit has 3 relics equipped:
# 1. "+1 range to fire abilities"
# 2. "Fire abilities apply burn"
# 3. "When burning enemy dies, explode for 5 damage"

# Player uses "Fireball" ability (fire, aoe, offensive)
```

### Execution Trace

```
1. Player clicks Fireball → GameBoard._execute_ability()

2. Ability.execute() starts
   ├─ Create context: {caster: player, ability: fireball, target: (10,5)}
   └─ EventBus.before_ability_used.emit(event)
      └─ No listeners cancel

3. Calculate effective cost
   ├─ ModifierSystem.query_value(ABILITY_COST, base=3)
   ├─ No cost modifiers active
   └─ Effective cost = 3

4. Calculate effective range
   ├─ ModifierSystem.query_value(ABILITY_RANGE, base=6, context={ability: fireball})
   ├─ Relic #1 modifier fires:
   │  └─ condition: fireball.has_tag("fire") → TRUE
   │  └─ Add +1 range
   └─ Effective range = 7  ← MODIFIED!

5. Get affected cells (using range 7 instead of 6!)
   └─ TargetingPattern returns [(10,5), (11,5), (9,5), (10,6), (10,4)]

6. Execute DamageEffect on each cell
   For enemy at (10,5):
   ├─ EventBus.before_damage_calculated.emit(DamageEvent)
   ├─ Calculate damage with modifiers
   ├─ enemy.take_damage(25)
   ├─ EventBus.after_damage_applied.emit(DamageEvent)
   └─ Relic #2 listener fires:
      └─ condition: event.source == player AND event.damage_type == FIRE
      └─ Apply BurnEffect to enemy
          └─ EventBus.status_applied.emit(StatusEvent)

7. Ability completes
   └─ EventBus.after_ability_used.emit(event)

[Later in the game...]

8. Enemy with burn dies from poison damage
   ├─ EventBus.unit_died.emit(DeathEvent)
   └─ Relic #3 listener fires:
      └─ condition: enemy.has_status_effect(BurnEffect)
      └─ Create explosion ability at enemy position
      └─ Execute explosion.execute(dead_enemy, enemy.cell)
          ├─ Explosion hits nearby units
          └─ Chain continues...
```

---

## Implementation Phases

### Phase 1: Event Infrastructure (Week 1-2)
- [ ] Implement EventBus with typed events
- [ ] Create event data classes (DamageEvent, AbilityEvent, etc.)
- [ ] Add event priority system
- [ ] Retrofit existing code to emit events

### Phase 2: Modifier System (Week 2-3)
- [ ] Implement ModifierSystem
- [ ] Create Modifier class with types & priorities
- [ ] Implement query_value() pipeline
- [ ] Add caching with invalidation

### Phase 3: Tag System (Week 3-4)
- [ ] Add tags to Ability
- [ ] Add tags to Unit
- [ ] Add tags to Tile (create Tile class if needed)
- [ ] Define standard tag vocabulary

### Phase 4: Query System (Week 4)
- [ ] Implement WorldQuery interface
- [ ] Create query helper functions
- [ ] Decouple effects from GameBoard

### Phase 5: Relic System (Week 5-6)
- [ ] Implement Relic base class
- [ ] Implement RelicManager
- [ ] Create 10 example relics
- [ ] Create relic UI

### Phase 6: Effect Queue (Week 6)
- [ ] Implement EffectQueue
- [ ] Integrate with ability execution
- [ ] Add effect chaining support

### Phase 7: Integration & Testing (Week 7-8)
- [ ] Refactor existing abilities to use new system
- [ ] Test complex relic interactions
- [ ] Performance optimization
- [ ] Documentation

---

## Benefits of This Architecture

### ✅ Infinite Scalability
- Add 100 relics without changing core code
- Add new ability types without breaking existing code
- Add new damage types without refactoring

### ✅ Data-Driven Content
- Relics are configurations, not code
- Designers can create relics without programming
- Easy to balance (just change values)

### ✅ Debuggable
- Event history shows exactly what happened
- Can trace why a value is X (see all modifiers)
- Can replay games from event log

### ✅ Testable
- Systems are decoupled, can test in isolation
- Mock event bus for testing
- No need for full game setup

### ✅ Performant
- Modifier caching prevents recalculation
- Event listeners only fire when needed
- Effect queue prevents redundant processing

### ✅ Extensible
- New query types = new modifier targets
- New event types = new trigger points
- New tag categories = new filtering options

---

## Comparison: Old vs New

| Feature | Current Architecture | New Architecture |
|---------|---------------------|------------------|
| **Add +1 range** | 🔴 Modify every ability file | ✅ One relic class |
| **On damage, apply burn** | 🟡 Possible but messy | ✅ Event listener |
| **First attack free** | 🔴 Extremely hard | ✅ Modifier + counter |
| **+2 def on fire tiles** | 🔴 Impossible | ✅ Context modifier |
| **Scaling content** | 🔴 Linear complexity | ✅ Constant complexity |
| **Testing** | 🔴 Need full game | ✅ Isolated tests |
| **Debugging** | 🔴 "Why is damage 37?" | ✅ See all modifiers |
| **New abilities** | 🔴 Risk breaking others | ✅ No coupling |

---

## Next Steps

1. **Review this architecture** - Does it meet all requirements?
2. **Identify migration path** - How do we get from current to new?
3. **Prototype Phase 1** - Implement EventBus with one event type
4. **Validate approach** - Does it work for one relic example?
5. **Full implementation** - Follow phases 1-7

This architecture supports **EVERYTHING** you want to do with relics and scales infinitely!
