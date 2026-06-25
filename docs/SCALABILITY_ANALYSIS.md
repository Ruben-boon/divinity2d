# Tactical RPG - Scalability & Architecture Analysis

**Analysis Date**: January 2026
**Godot Version**: 4.5
**Codebase Status**: MVP with movement, turns, and basic AI

---

## Executive Summary

The current codebase has a **solid foundation** with good separation of concerns and clean signal-based communication. However, it faces **critical scalability challenges** when adding complex systems like combat, abilities, tile effects, and pushing mechanics.

**Overall Grade**: 6.5/10 for scalability

**Key Strengths**:
- ✅ Signal-based architecture (loose coupling)
- ✅ Manager pattern (TurnManager, AIController)
- ✅ Immutable GameState for AI
- ✅ Clean pathfinding abstraction

**Critical Weaknesses**:
- ❌ No Action/Command system
- ❌ No Effect/Modifier system
- ❌ No Event Bus for game events
- ❌ GameBoard is becoming a God Object
- ❌ Flood fill doesn't support terrain costs
- ❌ Primitive spatial indexing

---

## Detailed Analysis by System

### 1. Combat System Readiness ⚠️ **4/10**

#### Current State
- Health system exists (`current_health`, `max_health`)
- Damage/heal methods present but unused
- No attack mechanics, no range checking
- AI has `ActionType.ATTACK` enum but not implemented

#### Scalability Issues

**Issue 1.1: No Action System**
```gdscript
# Current: Hardcoded movement in GameBoard
func _on_Cursor_accept_pressed(cell: Vector2):
    if cell in _walkable_cells:
        await _execute_move(current_unit, cell, _walkable_cells)

# Problem: How to add Attack, UseItem, CastSpell?
# Will become massive if/else chain or match statement
```

**Recommendation**: Implement **Action/Command Pattern**
```gdscript
# Proposed architecture
class_name Action
extends RefCounted

func can_execute(actor: Unit, game_state: GameState) -> bool:
    pass

func execute(actor: Unit, target, game_board: GameBoard) -> void:
    pass

func get_valid_targets(actor: Unit, game_state: GameState) -> Array:
    pass

# Concrete actions
class_name MoveAction extends Action
class_name AttackAction extends Action
class_name UseItemAction extends Action
```

**Issue 1.2: No Range/Targeting System**
- Flood fill is movement-only
- No "attack range" calculation
- No line-of-sight checking
- No AoE/cone/line targeting patterns

**Recommendation**: Create **TargetingSystem**
```gdscript
class_name TargetingSystem
extends Node

enum TargetType {
    SINGLE_UNIT,
    AOE_CIRCLE,
    AOE_LINE,
    AOE_CONE,
    SELF
}

func get_valid_targets(
    origin: Vector2,
    range: int,
    target_type: TargetType,
    pattern_data: Dictionary
) -> Array[Vector2]:
    pass
```

**Issue 1.3: No Damage Calculation System**
- `take_damage(amount)` is too simple
- No armor, defense, resistances
- No critical hits, elemental types
- No damage formulas

**Recommendation**: Create **DamageSystem**
```gdscript
class_name DamageSystem
extends Node

class DamageInstance:
    var base_damage: int
    var damage_type: DamageType
    var is_critical: bool
    var attacker: Unit
    var defender: Unit

func calculate_damage(attacker: Unit, defender: Unit, skill: Skill) -> DamageInstance:
    # Consider: attack stat, defense stat, type effectiveness, crits
    pass

func apply_damage(instance: DamageInstance) -> void:
    # Trigger events, update health, check death
    pass
```

---

### 2. Tile Effects System Readiness ⚠️ **3/10**

#### Current State
- Grid only tracks position/size
- No tile properties (terrain type, effects)
- Flood fill ignores terrain completely
- No hooks for "unit entered tile" events

#### Scalability Issues

**Issue 2.1: No Tile Data Structure**
```gdscript
# Current Grid.gd
class_name Grid
extends Resource

@export var size := Vector2(20, 20)
@export var cell_size := Vector2(80, 80)

# Problem: Where to store tile properties?
# - Terrain type (grass, water, lava)
# - Movement cost (1 for normal, 2 for forest, impassable for walls)
# - Active effects (poison cloud, healing fountain)
# - Hazards (spike trap, fire)
```

**Recommendation**: Create **TileData** system
```gdscript
class_name TileData
extends Resource

enum TerrainType {
    GRASS, FOREST, MOUNTAIN, WATER, LAVA, ICE
}

@export var terrain_type: TerrainType = TerrainType.GRASS
@export var movement_cost: int = 1
@export var is_passable: bool = true
@export var defense_bonus: int = 0
@export var avoid_bonus: int = 0

# Active effects on this tile
var active_effects: Array[TileEffect] = []

# New Grid system
class_name Grid
extends Resource

var tiles: Dictionary = {}  # Vector2 -> TileData

func get_tile(cell: Vector2) -> TileData:
    return tiles.get(cell, _default_tile)
```

**Issue 2.2: Flood Fill Ignores Terrain Costs**
```gdscript
# Current _flood_fill in GameBoard.gd:94
func _flood_fill(cell: Vector2, max_distance: int) -> Array:
    # Uses Manhattan distance only
    var distance := int(difference.x + difference.y)
    if distance > max_distance:
        continue

# Problem:
# - Treats all tiles equally
# - Can't handle forests costing 2 movement
# - Can't handle impassable terrain
# - Can't handle flying units ignoring terrain
```

**Recommendation**: Rewrite as **Dijkstra's Algorithm** with movement costs
```gdscript
func get_walkable_cells(unit: Unit) -> Dictionary:
    # Returns: Dictionary[Vector2, int]  (cell -> movement_cost_to_reach)
    var costs: Dictionary = {unit.cell: 0}
    var frontier: Array = [{cell: unit.cell, cost: 0}]

    while not frontier.is_empty():
        var current = frontier.pop_front()

        for direction in DIRECTIONS:
            var next_cell = current.cell + direction
            var tile = grid.get_tile(next_cell)

            # Calculate cost considering terrain and unit properties
            var move_cost = _get_movement_cost(unit, tile)
            var new_cost = costs[current.cell] + move_cost

            if new_cost <= unit.move_range:
                if not costs.has(next_cell) or new_cost < costs[next_cell]:
                    costs[next_cell] = new_cost
                    frontier.append({cell: next_cell, cost: new_cost})

    return costs

func _get_movement_cost(unit: Unit, tile: TileData) -> int:
    # Consider:
    # - Base terrain cost
    # - Unit movement type (infantry, cavalry, flying)
    # - Status effects (slowed, hasted)
    var cost = tile.movement_cost

    if unit.has_ability("flying"):
        return 1  # Flying ignores terrain

    if unit.has_status("slowed"):
        cost *= 2

    return cost
```

**Issue 2.3: No Tile Effect Triggers**
```gdscript
# Current: No hooks for tile events
# Needed:
# - on_unit_enter(unit, tile)
# - on_unit_exit(unit, tile)
# - on_turn_start(unit, tile)
# - on_turn_end(unit, tile)
```

**Recommendation**: Create **TileEffectSystem**
```gdscript
class_name TileEffect
extends Resource

signal effect_triggered(unit: Unit)

@export var effect_name: String
@export var duration: int = -1  # -1 = permanent

func on_unit_enter(unit: Unit) -> void:
    pass

func on_unit_stay(unit: Unit) -> void:
    pass

func on_turn_end(unit: Unit) -> void:
    pass

# Concrete effects
class_name LavaTileEffect extends TileEffect:
    func on_unit_enter(unit: Unit) -> void:
        unit.take_damage(10)
        print(unit.unit_name, " burned by lava!")

class_name HealingTileEffect extends TileEffect:
    func on_turn_end(unit: Unit) -> void:
        unit.heal(5)
```

---

### 3. Pushing Mechanics Readiness ⚠️ **2/10**

#### Current State
- Movement checks `is_occupied()` and blocks
- No collision resolution
- No concept of "move unit to cell"
- Spatial index (`_units`) updated manually

#### Scalability Issues

**Issue 3.1: No Collision System**
```gdscript
# Current: GameBoard.gd:176
func _execute_move(unit: Unit, target_cell: Vector2, walkable_cells: Array):
    if is_occupied(target_cell) or target_cell not in walkable_cells:
        return  # Hard block, no pushing

# Problem: How to:
# - Push unit into occupied cell
# - Chain push (A pushes B pushes C)
# - Push into walls/hazards (damage?)
# - Stop push if blocked
```

**Recommendation**: Create **CollisionSystem** with push resolution
```gdscript
class_name CollisionSystem
extends Node

enum CollisionResult {
    SUCCESS,        # Move succeeded
    BLOCKED,        # Impassable obstacle
    PUSHED,         # Unit pushed another unit
    CHAIN_PUSHED    # Multiple units pushed
}

func resolve_move_collision(
    mover: Unit,
    target_cell: Vector2,
    push_force: int,
    game_board: GameBoard
) -> CollisionResult:

    var occupant = game_board.get_unit_at(target_cell)

    if not occupant:
        return CollisionResult.SUCCESS

    # Try to push the occupant
    var push_direction = (target_cell - mover.cell).normalized()
    var push_target = target_cell + push_direction

    if can_push(occupant, push_target, game_board):
        # Recursively resolve push
        var push_result = resolve_move_collision(
            occupant, push_target, push_force - 1, game_board
        )

        if push_result == CollisionResult.SUCCESS:
            # Move occupant, then mover
            game_board.move_unit(occupant, push_target)
            return CollisionResult.PUSHED

    return CollisionResult.BLOCKED

func can_push(unit: Unit, target: Vector2, game_board: GameBoard) -> bool:
    # Check:
    # - Is target in bounds?
    # - Is target passable?
    # - Does unit have heavy trait (unpushable)?
    pass
```

**Issue 3.2: Spatial Index Update is Manual**
```gdscript
# Current: GameBoard.gd:184
_units.erase(unit.cell)
_units[target_cell] = unit

# Problem:
# - Easy to forget update in new code
# - No notification when units move
# - Can't track "unit entered tile" for effects
```

**Recommendation**: Encapsulate spatial index
```gdscript
class_name SpatialIndex
extends RefCounted

signal unit_moved(unit: Unit, from: Vector2, to: Vector2)

var _units: Dictionary = {}  # Vector2 -> Unit

func move_unit(unit: Unit, from: Vector2, to: Vector2) -> bool:
    if _units.get(to) != null:
        return false  # Occupied

    _units.erase(from)
    _units[to] = unit
    unit.cell = to

    emit_signal("unit_moved", unit, from, to)
    return true

func get_unit_at(cell: Vector2) -> Unit:
    return _units.get(cell)

func is_occupied(cell: Vector2) -> bool:
    return _units.has(cell)
```

---

### 4. Status Effects / Buffs System Readiness ⚠️ **3/10**

#### Current State
- No concept of temporary stat modifications
- No status effect storage on Unit
- No turn-based effect processing
- Turn system has no hooks for "process effects"

#### Scalability Issues

**Issue 4.1: No Effect Storage**
```gdscript
# Current Unit.gd has direct properties:
var current_health: int
var speed: int

# Problem: How to handle:
# - Poisoned (take damage each turn)
# - Hasted (double speed for 3 turns)
# - Stunned (skip turn)
# - Buffed (+5 attack for 2 turns)
```

**Recommendation**: Create **StatusEffect** system
```gdscript
class_name StatusEffect
extends Resource

@export var effect_name: String
@export var duration: int  # -1 = permanent, 0 = expired
@export var is_buff: bool = true
@export var icon: Texture

# Effect modifiers
@export var speed_modifier: int = 0
@export var attack_modifier: int = 0
@export var defense_modifier: int = 0
@export var movement_modifier: int = 0

# Behaviors
@export var prevents_action: bool = false  # Stun
@export var damage_per_turn: int = 0  # Poison
@export var heal_per_turn: int = 0  # Regeneration

func on_turn_start(unit: Unit) -> void:
    if damage_per_turn > 0:
        unit.take_damage(damage_per_turn)
    if heal_per_turn > 0:
        unit.heal(heal_per_turn)

func on_turn_end(unit: Unit) -> void:
    duration -= 1

func is_expired() -> bool:
    return duration == 0

# Add to Unit.gd
class_name Unit:
    var status_effects: Array[StatusEffect] = []

    func add_status(effect: StatusEffect) -> void:
        status_effects.append(effect)
        print(unit_name, " affected by ", effect.effect_name)

    func get_effective_speed() -> int:
        var total_speed = speed
        for effect in status_effects:
            total_speed += effect.speed_modifier
        return max(1, total_speed)

    func can_act() -> bool:
        for effect in status_effects:
            if effect.prevents_action:
                return false
        return true

    func process_status_effects_start_turn() -> void:
        for effect in status_effects:
            effect.on_turn_start(self)

    func process_status_effects_end_turn() -> void:
        for effect in status_effects:
            effect.on_turn_end(self)

        # Remove expired effects
        status_effects = status_effects.filter(
            func(e): return not e.is_expired()
        )
```

**Issue 4.2: Turn System Has No Effect Processing Hooks**
```gdscript
# Current TurnManager.advance_turn() just changes turns
# No processing of:
# - Poison damage at turn start
# - Buff expiration at turn end
# - Regeneration healing
```

**Recommendation**: Add effect processing to turn cycle
```gdscript
# TurnManager.gd
func advance_turn() -> void:
    var previous_unit = get_current_unit()

    if previous_unit:
        previous_unit.process_status_effects_end_turn()
        emit_signal("turn_ended", previous_unit)

    current_unit_index += 1
    # ... (wrap around logic)

    var next_unit = get_current_unit()
    if next_unit:
        next_unit.process_status_effects_start_turn()

        # Check if unit can act (not stunned)
        if not next_unit.can_act():
            print(next_unit.unit_name, " is stunned! Skipping turn...")
            advance_turn()  # Skip to next unit
            return

        emit_signal("turn_started", next_unit)
```

---

### 5. Ability/Skill System Readiness ⚠️ **2/10**

#### Current State
- Units only have movement
- No concept of abilities, skills, or spells
- No targeting system
- No resource costs (mana, stamina, cooldowns)

#### Scalability Issues

**Issue 5.1: No Skill Architecture**
```gdscript
# Where do abilities go?
# - Hardcoded in Unit.gd? (Bad: tight coupling)
# - External Skill resources? (Better)
# - Component system? (Best)

# What about:
# - Skill targeting (AoE, line, self-target)
# - Skill costs (mana, HP, cooldown)
# - Skill effects (damage, heal, buff, debuff, summon)
# - Skill animations
```

**Recommendation**: Create **Skill System**
```gdscript
class_name Skill
extends Resource

@export var skill_name: String
@export var description: String
@export var icon: Texture

# Costs
@export var mana_cost: int = 0
@export var hp_cost: int = 0
@export var cooldown: int = 0

# Targeting
@export var min_range: int = 1
@export var max_range: int = 1
@export var target_type: TargetingSystem.TargetType
@export var requires_line_of_sight: bool = true
@export var target_filter: TargetFilter = TargetFilter.ENEMIES

# Effects (multiple effects per skill)
@export var effects: Array[SkillEffect] = []

func can_use(actor: Unit, game_state: GameState) -> bool:
    if actor.current_mana < mana_cost:
        return false
    if actor.current_health <= hp_cost:
        return false
    if is_on_cooldown(actor):
        return false
    return true

func get_valid_targets(actor: Unit, game_state: GameState) -> Array[Vector2]:
    # Use TargetingSystem to calculate valid target cells
    pass

func use(actor: Unit, target: Vector2, game_board: GameBoard) -> void:
    # Deduct costs
    actor.current_mana -= mana_cost
    if hp_cost > 0:
        actor.take_damage(hp_cost)

    # Apply effects
    for effect in effects:
        effect.apply(actor, target, game_board)

    # Start cooldown
    _start_cooldown(actor)

# Concrete skill effects
class_name SkillEffect
extends Resource

func apply(actor: Unit, target: Vector2, game_board: GameBoard) -> void:
    pass

class_name DamageEffect extends SkillEffect:
    @export var base_damage: int = 10
    @export var damage_type: DamageSystem.DamageType

    func apply(actor: Unit, target: Vector2, game_board: GameBoard):
        var target_unit = game_board.get_unit_at(target)
        if target_unit:
            var damage_instance = DamageSystem.calculate_damage(
                actor, target_unit, base_damage, damage_type
            )
            DamageSystem.apply_damage(damage_instance)

class_name HealEffect extends SkillEffect:
    @export var heal_amount: int = 20

    func apply(actor: Unit, target: Vector2, game_board: GameBoard):
        var target_unit = game_board.get_unit_at(target)
        if target_unit:
            target_unit.heal(heal_amount)

class_name StatusEffect extends SkillEffect:
    @export var status: StatusEffect

    func apply(actor: Unit, target: Vector2, game_board: GameBoard):
        var target_unit = game_board.get_unit_at(target)
        if target_unit:
            target_unit.add_status(status.duplicate())
```

**Issue 5.2: Unit Can't Store Abilities**
```gdscript
# Need to add to Unit.gd:
class_name Unit:
    @export var skills: Array[Skill] = []
    @export var max_mana: int = 50
    var current_mana: int = 50

    var skill_cooldowns: Dictionary = {}  # Skill -> turns_remaining

    func get_usable_skills(game_state: GameState) -> Array[Skill]:
        return skills.filter(func(s): return s.can_use(self, game_state))
```

---

### 6. God Object Problem ⚠️ **5/10**

#### Current State
GameBoard.gd currently handles:
- Unit spatial indexing
- Movement execution
- Turn coordination
- Player input
- Unit selection
- UI updates
- AI coordination

This will become **unmaintainable** when adding:
- Combat system
- Ability system
- Item system
- Dialogue system
- Quest system

#### Scalability Issues

**Current GameBoard responsibilities**:
```gdscript
class_name GameBoard:
    # Spatial management
    var _units: Dictionary
    func is_occupied()
    func get_walkable_cells()

    # Movement execution
    func _execute_move()
    func _flood_fill()

    # Turn coordination
    func _on_turn_started()
    func _on_turn_ended()
    func _execute_ai_turn()

    # UI management
    func _select_unit()
    func _deselect_unit()

    # Input handling
    func _on_Cursor_accept_pressed()
    func _on_Cursor_moved()
```

**Recommendation**: Extract systems
```gdscript
# New architecture:

class_name GameBoard:
    # Coordinators only
    var turn_manager: TurnManager
    var spatial_index: SpatialIndex
    var combat_system: CombatSystem
    var ability_system: AbilitySystem
    var movement_system: MovementSystem
    var selection_system: SelectionSystem

    func _ready():
        _initialize_systems()
        _connect_signals()

# New MovementSystem
class_name MovementSystem
extends Node

signal movement_started(unit: Unit, path: PackedVector2Array)
signal movement_completed(unit: Unit, destination: Vector2)

func get_walkable_cells(unit: Unit, grid: Grid, spatial_index: SpatialIndex) -> Dictionary:
    # Dijkstra with terrain costs
    pass

func execute_move(unit: Unit, target: Vector2, game_board: GameBoard) -> bool:
    # Handle movement logic
    pass

# New SelectionSystem
class_name SelectionSystem
extends Node

signal unit_selected(unit: Unit)
signal unit_deselected(unit: Unit)
signal action_selected(action: Action)

var selected_unit: Unit = null
var selected_action: Action = null

func select_unit(unit: Unit) -> void:
    if selected_unit:
        deselect_unit()

    selected_unit = unit
    unit.is_selected = true
    emit_signal("unit_selected", unit)

func get_available_actions(unit: Unit) -> Array[Action]:
    var actions: Array[Action] = []
    actions.append(MoveAction.new())
    actions.append(WaitAction.new())

    for skill in unit.skills:
        actions.append(SkillAction.new(skill))

    return actions
```

---

### 7. Event System Readiness ⚠️ **4/10**

#### Current State
- Godot signals used for some events (turn_started, walk_finished)
- But many game events have no notification system:
  - Unit took damage
  - Unit died
  - Tile entered/exited
  - Status effect applied/expired
  - Combat hit/miss/crit

#### Scalability Issues

**Issue 7.1: No Central Event Bus**
```gdscript
# Current: Signals scattered across classes
# TurnManager emits turn_started
# Unit emits walk_finished
# But: No way for unrelated systems to listen

# Example: Sound system wants to play damage sound
# Currently: Would need direct reference to every Unit
# Better: Listen to global "unit_damaged" event
```

**Recommendation**: Create **EventBus** singleton
```gdscript
# autoload/EventBus.gd
extends Node

# Combat events
signal unit_damaged(unit: Unit, damage: int, attacker: Unit)
signal unit_healed(unit: Unit, amount: int, source: Unit)
signal unit_died(unit: Unit, killer: Unit)

# Movement events
signal unit_moved(unit: Unit, from: Vector2, to: Vector2)
signal unit_pushed(pusher: Unit, pushed: Unit, to: Vector2)

# Tile events
signal tile_entered(unit: Unit, tile: Vector2)
signal tile_exited(unit: Unit, tile: Vector2)

# Status events
signal status_applied(unit: Unit, status: StatusEffect)
signal status_expired(unit: Unit, status: StatusEffect)

# Combat events
signal attack_executed(attacker: Unit, defender: Unit, damage: int)
signal attack_missed(attacker: Unit, defender: Unit)
signal critical_hit(attacker: Unit, defender: Unit, damage: int)

# Turn events
signal turn_started(unit: Unit)
signal turn_ended(unit: Unit)
signal round_completed(round: int)

# Ability events
signal ability_used(user: Unit, ability: Skill, target: Vector2)
signal ability_failed(user: Unit, ability: Skill, reason: String)

# Usage in systems:
# Unit.gd
func take_damage(amount: int, attacker: Unit = null):
    current_health -= amount
    EventBus.emit_signal("unit_damaged", self, amount, attacker)

    if current_health <= 0:
        die(attacker)

func die(killer: Unit = null):
    EventBus.emit_signal("unit_died", self, killer)

# SoundManager.gd (separate system, no coupling!)
func _ready():
    EventBus.unit_damaged.connect(_on_unit_damaged)
    EventBus.attack_executed.connect(_on_attack)
    EventBus.critical_hit.connect(_on_crit)

func _on_unit_damaged(unit, damage, attacker):
    play_sound("res://sounds/hit.wav")

func _on_crit(attacker, defender, damage):
    play_sound("res://sounds/critical.wav")
```

---

### 8. Data Structure Limitations ⚠️ **5/10**

#### Current State
- `_units: Dictionary` is simple but limiting
- No concept of other entities (chests, traps, NPCs)
- No layering (ground items, flying units)
- No efficient range queries

#### Scalability Issues

**Issue 8.1: Single Entity Type**
```gdscript
# Current: Only tracks units
var _units: Dictionary = {}  # Vector2 -> Unit

# Problem: Where to track:
# - Chests
# - Destructible objects
# - Traps
# - NPCs
# - Dropped items
```

**Recommendation**: Generic entity system
```gdscript
class_name Entity
extends Node2D

enum EntityType {
    UNIT,
    OBSTACLE,
    ITEM,
    TRAP,
    NPC,
    DECORATION
}

var entity_type: EntityType
var cell: Vector2
var is_solid: bool  # Blocks movement
var layer: int = 0  # 0 = ground, 1 = flying

class_name EntityManager
extends Node

var entities: Dictionary = {}  # Vector2 -> Array[Entity]

func add_entity(entity: Entity) -> void:
    if not entities.has(entity.cell):
        entities[entity.cell] = []
    entities[entity.cell].append(entity)

func get_entities_at(cell: Vector2, layer: int = -1) -> Array[Entity]:
    if not entities.has(cell):
        return []

    var result = entities[cell]
    if layer >= 0:
        result = result.filter(func(e): return e.layer == layer)
    return result

func get_solid_entity_at(cell: Vector2, layer: int = 0) -> Entity:
    for entity in get_entities_at(cell, layer):
        if entity.is_solid:
            return entity
    return null

func is_cell_blocked(cell: Vector2, layer: int = 0) -> bool:
    return get_solid_entity_at(cell, layer) != null
```

---

### 9. AI System Readiness ⚠️ **6/10**

#### Current State
- AIController is well-separated ✅
- GameState snapshot prevents cheating ✅
- Support for multiple behaviors ✅
- But: Limited to movement decisions

#### Scalability Issues

**Issue 9.1: No Combat Decision Making**
```gdscript
# Current: Only decides MOVE or WAIT
func decide_action() -> Dictionary:
    return {
        "type": ActionType.MOVE,
        "target_cell": best_cell
    }

# Need:
# - Attack vs Move decision
# - Heal ally vs attack enemy
# - Use item vs use ability
# - Retreat when low HP
# - Kiting (hit and run)
```

**Recommendation**: Utility AI system
```gdscript
class_name AIAction
extends Resource

@export var action_name: String
@export var action_type: AIController.ActionType

# Override in subclasses
func calculate_utility(actor: Unit, game_state: GameState) -> float:
    return 0.0

func execute(actor: Unit, game_board: GameBoard) -> void:
    pass

# Concrete actions
class_name AttackAction extends AIAction:
    var target: Unit

    func calculate_utility(actor: Unit, game_state: GameState) -> float:
        if not target or not target.is_alive():
            return 0.0

        var distance = game_state.get_distance(actor.cell, target.cell)
        var health_ratio = float(actor.current_health) / actor.max_health

        # Prefer attacking when:
        # - Target is close
        # - We have high HP
        # - Target has low HP
        var utility = 0.5
        utility += (1.0 - distance / 10.0) * 0.3  # Closer = better
        utility += health_ratio * 0.2  # Healthy = more aggressive
        utility += (1.0 - float(target.current_health) / target.max_health) * 0.3

        return utility

class_name HealAction extends AIAction:
    var target: Unit

    func calculate_utility(actor: Unit, game_state: GameState) -> float:
        if not target or target.current_health == target.max_health:
            return 0.0

        var health_missing = target.max_health - target.current_health
        var health_ratio = float(target.current_health) / target.max_health

        # Critical HP = very high utility
        if health_ratio < 0.3:
            return 0.9

        return health_missing / float(target.max_health) * 0.7

# Updated AIController
func decide_action(actor: Unit, game_state: GameState) -> Dictionary:
    var possible_actions = _get_possible_actions(actor, game_state)

    # Calculate utility for each action
    var best_action: AIAction = null
    var best_utility := -INF

    for action in possible_actions:
        var utility = action.calculate_utility(actor, game_state)
        if utility > best_utility:
            best_utility = utility
            best_action = action

    if best_action:
        return best_action.to_action_dict()

    return {"type": ActionType.WAIT}
```

---

### 10. Performance Considerations ⚠️ **6/10**

#### Current Bottlenecks

**Flood Fill Performance**
```gdscript
# Current: O(n) where n = grid size
# For 20x20 grid = 400 cells checked
# Fine for small grids, but:
# - 50x50 grid = 2500 cells
# - 100x100 grid = 10000 cells
```

**Recommendation**: Cache walkable cells
```gdscript
class_name Unit:
    var _cached_walkable_cells: Dictionary = {}
    var _cache_valid: bool = false

    func get_walkable_cells(game_board: GameBoard) -> Dictionary:
        if _cache_valid:
            return _cached_walkable_cells

        _cached_walkable_cells = game_board.calculate_walkable_cells(self)
        _cache_valid = true
        return _cached_walkable_cells

    func invalidate_movement_cache():
        _cache_valid = false

# Invalidate when:
# - Unit moves
# - Unit's move_range changes
# - Terrain changes
# - Other units move (blocks paths)
```

**GameState Creation Cost**
```gdscript
# Current: Creates new GameState every AI turn
var game_state = GameState.new(_units.values(), grid, turn_manager.round_number)

# For 100 units: Creates arrays, builds spatial index each time
# Solution: Reuse GameState between AI decisions in same turn
```

---

## Recommended Refactoring Roadmap

### Phase 1: Foundation Systems (Week 1-2)
1. ✅ **EventBus** - Central event system
2. ✅ **TileData** - Tile properties and terrain
3. ✅ **EntityManager** - Generic entity system
4. ✅ **SpatialIndex** - Encapsulated spatial tracking

### Phase 2: Combat Basics (Week 3-4)
5. ✅ **Action System** - Command pattern for actions
6. ✅ **TargetingSystem** - Range and target calculation
7. ✅ **DamageSystem** - Damage calculation and application
8. ✅ **StatusEffect System** - Buffs/debuffs

### Phase 3: Advanced Mechanics (Week 5-6)
9. ✅ **Skill System** - Abilities and spells
10. ✅ **CollisionSystem** - Pushing and displacement
11. ✅ **TileEffectSystem** - Terrain effects
12. ✅ **Improved Movement** - Dijkstra with costs

### Phase 4: Polish & Optimization (Week 7-8)
13. ✅ **Utility AI** - Better AI decisions
14. ✅ **Performance** - Caching and optimization
15. ✅ **Separation of Concerns** - Extract systems from GameBoard
16. ✅ **Testing** - Unit tests for core systems

---

## Critical Refactoring Priority

### Must Do Before Adding Combat:
1. **Action/Command System** - Required for any action variety
2. **EventBus** - Required for loose coupling of combat events
3. **StatusEffect System** - Required for buffs/debuffs
4. **DamageSystem** - Required for combat calculations

### Must Do Before Tile Effects:
1. **TileData System** - Required to store tile properties
2. **Movement Cost Rewrite** - Dijkstra instead of flood fill
3. **TileEffectSystem** - Required for effect triggers
4. **EntityManager** - Required to track non-unit entities

### Must Do Before Pushing:
1. **CollisionSystem** - Required for push resolution
2. **SpatialIndex Encapsulation** - Required for safe movement
3. **EventBus** - Required for movement notifications

---

## Code Quality Assessment

### Strengths
- ✅ Signal-based architecture
- ✅ Clean separation (TurnManager, AIController)
- ✅ GameState immutability
- ✅ Resource-based Grid sharing
- ✅ Good documentation

### Weaknesses
- ❌ No automated tests
- ❌ Magic numbers scattered (0.5 delay, etc)
- ❌ Limited error handling
- ❌ No debug visualization tools
- ❌ Hardcoded constants

---

## Final Recommendations

### Short Term (Next Sprint)
1. Implement **EventBus** - Foundation for everything
2. Create **Action base class** - Required for combat
3. Add **StatusEffect** to Unit - Quick win for buffs

### Medium Term (Next Month)
4. Rewrite movement with **Dijkstra + terrain costs**
5. Implement **DamageSystem** and basic combat
6. Create **TileData** system and effects

### Long Term (Next Quarter)
7. Full **Ability System** with targeting
8. **Collision/Pushing** mechanics
9. **Utility AI** for complex decisions
10. **Performance optimization** and testing

---

## Conclusion

The codebase has a **solid foundation** but needs **significant refactoring** before scaling to complex systems. The current architecture will **not scale** gracefully to combat, abilities, tile effects, and pushing without the recommended changes.

**Key Takeaway**: Invest time in the **Action System, EventBus, and StatusEffect system** before adding more features. These three systems will provide the foundation for everything else.

**Estimated Refactoring Cost**: 6-8 weeks for a single developer to implement all recommended systems while maintaining feature development.

**Risk if Not Refactored**: Technical debt will compound, leading to brittle code, difficult debugging, and eventually requiring a complete rewrite.

---

**Next Steps**: Review this document with the team, prioritize systems, and create implementation tickets.
