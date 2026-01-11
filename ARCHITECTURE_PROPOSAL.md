# Proposed Architecture - Scalable Tactical RPG

This document outlines the recommended architecture to support combat, abilities, tile effects, and pushing mechanics.

---

## Current vs Proposed Architecture

### Current (Simplified)
```
┌─────────────────────────────────────────────────┐
│              GameBoard (God Object)              │
│  - Spatial indexing                              │
│  - Movement execution                            │
│  - Turn coordination                             │
│  - Player input                                  │
│  - UI updates                                    │
│  - AI coordination                               │
└────────┬────────────────────────────────┬────────┘
         │                                │
    ┌────▼─────┐                    ┌────▼─────┐
    │TurnMgr   │                    │   AI     │
    └──────────┘                    └──────────┘
```

### Proposed (Modular)
```
┌──────────────────────────────────────────────────┐
│           EventBus (Autoload Singleton)          │
│  Signals: unit_damaged, tile_entered, etc.      │
└───────────────────┬──────────────────────────────┘
                    │ (all systems listen)
                    ▼
┌───────────────────────────────────────────────────┐
│              GameBoard (Coordinator)              │
│  - Initializes systems                            │
│  - Connects signals                               │
│  - Minimal logic                                  │
└──┬──┬──┬──┬──┬──┬──┬──┬──┐
   │  │  │  │  │  │  │  │  │
   ▼  ▼  ▼  ▼  ▼  ▼  ▼  ▼  ▼
  ┌──┴┐┌┴──┐┌┴──┐┌┴──┐┌┴──┐┌┴──┐┌┴──┐┌┴──┐┌┴──┐
  │Trn││Ent││Mvt││Cbt││Abl││AI ││Sel││Tgt││Tl ││
  │Mgr││Mgr││Sys││Sys││Sys││Ctr││Sys││Sys││Sys││
  └───┘└───┘└───┘└───┘└───┘└───┘└───┘└───┘└───┘
   │     │    │    │    │    │    │    │    │
   └─────┴────┴────┴────┴────┴────┴────┴────┴──────►
              All emit events to EventBus
```

---

## Core Systems Overview

### 1. EventBus (Autoload)
**Purpose**: Central event system for loose coupling

**Responsibilities**:
- Define game-wide signals
- Allow any system to emit events
- Allow any system to listen to events

**Why**: Decouples systems, enables features like:
- Sound effects when damage occurs
- Particle effects on critical hits
- UI updates on status changes
- Achievement tracking
- Analytics/logging

---

### 2. EntityManager
**Purpose**: Track all game entities (units, items, traps, etc.)

**Responsibilities**:
- Register/unregister entities
- Spatial queries (entities at cell, in range)
- Multi-layer support (ground, flying)
- Entity lifecycle management

**Replaces**: `GameBoard._units: Dictionary`

---

### 3. MovementSystem
**Purpose**: Handle all movement logic

**Responsibilities**:
- Calculate walkable cells (Dijkstra with terrain costs)
- Execute movement with collision detection
- Emit movement events
- Handle forced movement (push, pull, teleport)

**API**:
```gdscript
func get_walkable_cells(unit: Unit) -> Dictionary  # cell -> cost
func execute_move(unit: Unit, target: Vector2) -> bool
func can_reach(unit: Unit, target: Vector2) -> bool
```

---

### 4. CombatSystem
**Purpose**: Handle combat calculations and execution

**Responsibilities**:
- Damage calculation (with armor, resistances)
- Attack resolution (hit/miss/crit)
- Attack range checking
- Counter-attack logic
- Death handling

**API**:
```gdscript
func execute_attack(attacker: Unit, defender: Unit, skill: Skill) -> CombatResult
func calculate_damage(attacker: Unit, defender: Unit) -> int
func calculate_hit_chance(attacker: Unit, defender: Unit) -> float
func get_attackable_targets(unit: Unit) -> Array[Unit]
```

---

### 5. AbilitySystem
**Purpose**: Manage abilities, skills, and spells

**Responsibilities**:
- Skill validation (can use, costs, cooldowns)
- Target validation (range, line of sight)
- Effect application (damage, heal, buff, summon)
- Resource management (mana, stamina)

**API**:
```gdscript
func use_ability(user: Unit, ability: Skill, target: Vector2) -> bool
func get_usable_abilities(unit: Unit) -> Array[Skill]
func get_valid_targets(unit: Unit, ability: Skill) -> Array[Vector2]
```

---

### 6. TargetingSystem
**Purpose**: Calculate valid targets for actions

**Responsibilities**:
- Range calculation (circle, line, cone, custom)
- Line of sight checking
- Target filtering (allies, enemies, empty)
- AoE pattern generation

**API**:
```gdscript
func get_cells_in_range(origin: Vector2, range: int, pattern: Pattern) -> Array[Vector2]
func has_line_of_sight(from: Vector2, to: Vector2) -> bool
func get_aoe_cells(center: Vector2, radius: int, shape: AoEShape) -> Array[Vector2]
```

---

### 7. TileSystem
**Purpose**: Manage tile properties and effects

**Responsibilities**:
- Store tile terrain types
- Store movement costs per terrain
- Apply tile effects (lava damage, healing)
- Trigger tile events (enter, exit, turn_start)

**Data Structure**:
```gdscript
class TileData:
    var terrain_type: TerrainType
    var movement_cost: int
    var defense_bonus: int
    var active_effects: Array[TileEffect]
```

---

### 8. CollisionSystem
**Purpose**: Handle unit collisions and pushing

**Responsibilities**:
- Detect collisions during movement
- Resolve push chains (A pushes B pushes C)
- Handle push damage
- Check push validity (heavy units, walls)

**API**:
```gdscript
func resolve_collision(mover: Unit, target_cell: Vector2) -> CollisionResult
func push_unit(pusher: Unit, target: Unit, direction: Vector2) -> bool
func can_push(target: Unit) -> bool
```

---

### 9. SelectionSystem
**Purpose**: Handle unit/action selection

**Responsibilities**:
- Track selected unit
- Track selected action
- Show available actions
- Manage action menu UI

**API**:
```gdscript
func select_unit(unit: Unit)
func deselect_unit()
func get_available_actions(unit: Unit) -> Array[Action]
func execute_selected_action(target: Vector2)
```

---

## Action System (Core Pattern)

All player and AI actions flow through the Action pattern:

```gdscript
class_name Action
extends RefCounted

# Abstract interface
func can_execute(actor: Unit, target: Variant, game_state: GameState) -> bool
func get_valid_targets(actor: Unit, game_state: GameState) -> Array
func execute(actor: Unit, target: Variant, game_board: GameBoard) -> void
func get_preview_info(actor: Unit, target: Variant) -> Dictionary

# Concrete implementations
class MoveAction extends Action
class AttackAction extends Action
class AbilityAction extends Action
class ItemAction extends Action
class WaitAction extends Action
```

**Usage Flow**:
```
1. Player selects unit
2. SelectionSystem shows available actions
3. Player selects action (e.g., Attack)
4. Action provides valid targets
5. UI highlights valid targets
6. Player selects target
7. Action.execute() runs
8. Action emits events to EventBus
9. Systems respond to events
```

---

## Data Flow Examples

### Example 1: Unit Attacks Another Unit

```
1. Player clicks enemy (input)
   ↓
2. SelectionSystem: Is AttackAction available?
   ↓
3. CombatSystem: Get attackable targets
   ↓
4. TargetingSystem: Check range & LOS
   ↓
5. AttackAction.execute(attacker, defender)
   ↓
6. CombatSystem.calculate_damage()
   ↓
7. defender.take_damage(amount)
   ↓
8. EventBus.emit("unit_damaged", defender, amount, attacker)
   ↓
9. Listeners respond:
   - SoundManager: Play hit sound
   - VFXManager: Show damage number
   - UIManager: Update health bar
   - TurnManager: Check if unit died
   - AchievementManager: Track damage dealt
```

### Example 2: Unit Walks on Lava Tile

```
1. Unit moves to lava tile
   ↓
2. MovementSystem.execute_move()
   ↓
3. EntityManager.move_entity(unit, new_cell)
   ↓
4. EventBus.emit("tile_entered", unit, new_cell)
   ↓
5. TileSystem listens, checks tile effects
   ↓
6. LavaTileEffect.on_unit_enter(unit)
   ↓
7. unit.take_damage(10)
   ↓
8. EventBus.emit("unit_damaged", unit, 10, null)
   ↓
9. UI shows "-10 HP" popup
```

### Example 3: Unit Uses Heal Spell

```
1. Player selects "Heal" ability
   ↓
2. AbilitySystem.get_valid_targets(heal_spell)
   ↓
3. TargetingSystem.get_cells_in_range(user, 3)
   ↓
4. UI highlights valid targets
   ↓
5. Player clicks wounded ally
   ↓
6. AbilityAction.execute(caster, ally, heal_spell)
   ↓
7. Check mana cost, deduct mana
   ↓
8. Apply HealEffect
   ↓
9. ally.heal(30)
   ↓
10. EventBus.emit("unit_healed", ally, 30, caster)
    ↓
11. VFXManager shows healing particles
12. SoundManager plays healing sound
```

---

## Status Effect System

### Architecture
```
Unit
└─ status_effects: Array[StatusEffect]

StatusEffect (Resource)
├─ effect_name: String
├─ duration: int
├─ stat_modifiers: Dictionary
├─ prevents_action: bool
└─ on_turn_start(unit)
```

### Example Status Effects

**Poison**
```gdscript
class PoisonEffect extends StatusEffect:
    @export var damage_per_turn: int = 5

    func on_turn_start(unit: Unit):
        unit.take_damage(damage_per_turn)
        EventBus.emit("poison_damage", unit, damage_per_turn)
```

**Haste**
```gdscript
class HasteEffect extends StatusEffect:
    @export var speed_bonus: int = 3

    func get_speed_modifier() -> int:
        return speed_bonus
```

**Stun**
```gdscript
class StunEffect extends StatusEffect:
    func prevents_action() -> bool:
        return true
```

### Integration with Turn System
```gdscript
func advance_turn():
    var next_unit = get_current_unit()

    # Process status effects
    next_unit.process_status_effects_start_turn()

    # Check if unit can act
    if not next_unit.can_act():
        print(next_unit.unit_name, " is stunned!")
        advance_turn()  # Skip to next unit
        return

    emit_signal("turn_started", next_unit)
```

---

## Tile System Architecture

### TileData Structure
```gdscript
class TileData extends Resource:
    enum TerrainType {
        GRASS, FOREST, MOUNTAIN, WATER, LAVA, ICE
    }

    @export var terrain_type: TerrainType
    @export var movement_cost: int = 1
    @export var is_passable: bool = true
    @export var defense_bonus: int = 0

    var active_effects: Array[TileEffect] = []
```

### Movement Cost Calculation
```gdscript
func get_walkable_cells(unit: Unit) -> Dictionary:
    # Dijkstra's algorithm with terrain costs
    var costs: Dictionary = {}
    var frontier: Array = [{cell: unit.cell, cost: 0}]

    while not frontier.is_empty():
        var current = frontier.pop_front()

        for direction in DIRECTIONS:
            var next_cell = current.cell + direction
            var tile = grid.get_tile(next_cell)

            # Calculate cost based on terrain and unit type
            var move_cost = _calculate_movement_cost(unit, tile)
            var new_cost = costs[current.cell] + move_cost

            if new_cost <= unit.move_range:
                if not costs.has(next_cell) or new_cost < costs[next_cell]:
                    costs[next_cell] = new_cost
                    frontier.append({cell: next_cell, cost: new_cost})

    return costs

func _calculate_movement_cost(unit: Unit, tile: TileData) -> int:
    # Base cost
    var cost = tile.movement_cost

    # Unit abilities modify cost
    if unit.has_ability("flying"):
        return 1  # Flying ignores terrain

    if unit.has_ability("mountaineer"):
        if tile.terrain_type == TileData.TerrainType.MOUNTAIN:
            return 1  # Mountains cost 1 for mountaineer

    # Status effects
    if unit.has_status("slowed"):
        cost *= 2

    if unit.has_status("hasted"):
        cost = max(1, cost - 1)

    return cost
```

---

## Pushing System Architecture

### CollisionSystem Implementation
```gdscript
class CollisionSystem extends Node:

    func try_move_with_push(
        mover: Unit,
        target_cell: Vector2,
        push_strength: int = 1
    ) -> MoveResult:

        var occupant = entity_manager.get_unit_at(target_cell)

        if not occupant:
            # Cell is empty, move freely
            return movement_system.execute_move(mover, target_cell)

        # Check if occupant can be pushed
        if not can_push(occupant, mover):
            return MoveResult.BLOCKED

        # Calculate push direction and target
        var push_direction = (target_cell - mover.cell).normalized()
        var push_target = target_cell + push_direction

        # Recursively resolve push chain
        var push_result = try_move_with_push(
            occupant,
            push_target,
            push_strength - 1
        )

        if push_result == MoveResult.SUCCESS:
            # Occupant was pushed, now move mover
            movement_system.execute_move(mover, target_cell)
            EventBus.emit("unit_pushed", mover, occupant, push_target)
            return MoveResult.SUCCESS_WITH_PUSH

        return MoveResult.BLOCKED

    func can_push(target: Unit, pusher: Unit) -> bool:
        # Check push immunity
        if target.has_ability("immovable"):
            return false

        # Check weight difference
        if target.weight > pusher.weight * 2:
            return false

        return true
```

### Push Damage Example
```gdscript
# Listen to push events
func _ready():
    EventBus.unit_pushed.connect(_on_unit_pushed)

func _on_unit_pushed(pusher: Unit, pushed: Unit, landing_cell: Vector2):
    # Check if pushed into wall
    if not grid.is_within_bounds(landing_cell):
        pushed.take_damage(10)
        print(pushed.unit_name, " slammed into wall!")

    # Check if pushed into hazard
    var tile = grid.get_tile(landing_cell)
    if tile.terrain_type == TileData.TerrainType.LAVA:
        pushed.take_damage(20)
        print(pushed.unit_name, " pushed into lava!")
```

---

## AI System with Combat

### Utility AI for Combat Decisions
```gdscript
class AIAction:
    func calculate_utility(actor: Unit, game_state: GameState) -> float:
        return 0.0

class AttackEnemyAction extends AIAction:
    var target: Unit

    func calculate_utility(actor: Unit, game_state: GameState) -> float:
        # Factors:
        # - Distance to target (closer = better)
        # - Target health (lower = better to finish off)
        # - Own health (higher = more aggressive)
        # - Damage potential

        var distance = game_state.get_distance(actor.cell, target.cell)
        var health_ratio = float(actor.current_health) / actor.max_health
        var target_health_ratio = float(target.current_health) / target.max_health

        var utility = 0.5

        # Closer enemies are more attractive
        utility += (1.0 - distance / 10.0) * 0.2

        # Low health enemies are attractive (finish them off)
        if target_health_ratio < 0.3:
            utility += 0.4

        # High health self = more aggressive
        utility += health_ratio * 0.2

        # Can kill in one hit? Very attractive
        var predicted_damage = combat_system.predict_damage(actor, target)
        if predicted_damage >= target.current_health:
            utility += 0.5

        return utility

class HealAllyAction extends AIAction:
    var target: Unit

    func calculate_utility(actor: Unit, game_state: GameState) -> float:
        if target.current_health == target.max_health:
            return 0.0

        var health_ratio = float(target.current_health) / target.max_health

        # Critical HP allies are high priority
        if health_ratio < 0.25:
            return 0.95

        if health_ratio < 0.5:
            return 0.7

        return 0.3 * (1.0 - health_ratio)

class RetreatAction extends AIAction:
    func calculate_utility(actor: Unit, game_state: GameState) -> float:
        var health_ratio = float(actor.current_health) / actor.max_health

        # Low health = high retreat utility
        if health_ratio < 0.2:
            return 0.9

        # Count nearby enemies
        var nearby_enemies = game_state.get_units_in_range(actor.cell, 3)
        nearby_enemies = nearby_enemies.filter(func(u): return u.team != actor.team)

        # Outnumbered = retreat
        if nearby_enemies.size() >= 3:
            return 0.6

        return 0.0
```

---

## Migration Path

### Step 1: Add EventBus (No Breaking Changes)
```gdscript
# Create autoload EventBus
# Update existing code to emit events
# Keep old signals working

func take_damage(amount: int, attacker: Unit = null):
    current_health -= amount
    EventBus.emit("unit_damaged", self, amount, attacker)  # New
    # Old signal still works for compatibility
```

### Step 2: Extract EntityManager
```gdscript
# Create EntityManager
# Migrate _units dict to EntityManager
# Update all references

# Before:
if is_occupied(cell):
    return

# After:
if entity_manager.is_cell_blocked(cell):
    return
```

### Step 3: Extract MovementSystem
```gdscript
# Move movement logic from GameBoard to MovementSystem
# GameBoard delegates to MovementSystem

# Before:
func _execute_move(unit, target):
    _units.erase(unit.cell)
    _units[target] = unit
    unit.walk_along(path)

# After:
func _execute_move(unit, target):
    movement_system.execute_move(unit, target)
```

### Step 4: Add Combat Systems
```gdscript
# Create CombatSystem, DamageSystem
# Add AttackAction
# Integrate with AI
```

---

## Testing Strategy

### Unit Tests Needed
```gdscript
# test_movement_system.gd
func test_dijkstra_with_terrain_costs():
    var unit = Unit.new()
    unit.move_range = 5

    var grid = create_test_grid()
    grid.set_tile(Vector2(2, 0), forest_tile)  # cost 2

    var walkable = movement_system.get_walkable_cells(unit)

    assert_eq(walkable[Vector2(1, 0)], 1)  # normal terrain
    assert_eq(walkable[Vector2(2, 0)], 2)  # forest
    assert_false(walkable.has(Vector2(6, 0)))  # out of range

# test_combat_system.gd
func test_damage_calculation():
    var attacker = create_unit({attack: 10})
    var defender = create_unit({defense: 5})

    var damage = combat_system.calculate_damage(attacker, defender)

    assert_eq(damage, 5)  # 10 - 5

# test_status_effects.gd
func test_poison_effect():
    var unit = create_unit({health: 100})
    var poison = PoisonEffect.new(5, 3)  # 5 damage, 3 turns

    unit.add_status(poison)

    unit.process_status_effects_start_turn()
    assert_eq(unit.current_health, 95)

    unit.process_status_effects_start_turn()
    assert_eq(unit.current_health, 90)
```

---

## Performance Targets

### Acceptable Benchmarks
- **Grid Size**: Support up to 100x100 without lag
- **Unit Count**: Support 50+ units on screen
- **Pathfinding**: < 16ms (1 frame at 60fps)
- **AI Decision**: < 100ms per unit
- **Status Effect Processing**: < 1ms per unit

### Optimization Strategies
1. **Cache walkable cells** - Invalidate only when needed
2. **Spatial partitioning** - QuadTree for large maps
3. **Lazy evaluation** - Only calculate when requested
4. **Object pooling** - Reuse effect instances
5. **Incremental updates** - Don't rebuild everything each frame

---

## Conclusion

This architecture provides:
- ✅ **Modularity** - Easy to add new systems
- ✅ **Testability** - Each system can be tested independently
- ✅ **Scalability** - Supports complex features without refactoring
- ✅ **Maintainability** - Clear separation of concerns
- ✅ **Performance** - Optimized data structures and algorithms

**Next Steps**:
1. Review with team
2. Prioritize systems (EventBus first!)
3. Create implementation tickets
4. Refactor incrementally (no big bang rewrite)
