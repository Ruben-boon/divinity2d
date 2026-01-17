# Forced Movement System - Developer Guide

## Overview

This guide explains the new **Forced Movement System** that enables **pushing, pulling, teleporting, and charging** mechanics in your tactical RPG. The system is designed to be **scalable, collision-safe, and easy to use**.

---

## 🎯 Key Features

✅ **Centralized Movement** - Single source of truth (`move_unit_to_cell()`)
✅ **Collision Detection** - Automatic terrain and unit collision handling
✅ **Collision Damage** - Units take damage when pushed into walls or other units
✅ **Event System** - All movement emits EventBus signals for other systems
✅ **No Desyncs** - Spatial index (`_units` dictionary) always stays updated
✅ **Multiple Movement Types** - Walk, push, pull, teleport, charge
✅ **Extensible** - Easy to add new movement abilities

---

## 📁 New Files

### Core Systems

| File | Purpose |
|------|---------|
| `GameBoard/CollisionSystem.gd` | Detects and resolves collisions |
| `GameBoard/GameBoard.gd` | Added `move_unit_to_cell()` function |

### Actions

| File | Purpose |
|------|---------|
| `Actions/PushAction.gd` | Pushes target unit away |
| `Actions/PullAction.gd` | Pulls target unit toward caster |
| `Actions/TeleportAction.gd` | Instantly teleports caster |
| `Actions/ChargeAction.gd` | Charges forward, dealing damage |

### Example Abilities

| File | Description |
|------|-------------|
| `Abilities/ShieldBashAbility.gd` | Attack + Push 1 cell |
| `Abilities/GrapplingHookAbility.gd` | Pull enemy 2 cells toward you |
| `Abilities/BlinkAbility.gd` | Teleport self 4 cells |
| `Abilities/ChargeStrikeAbility.gd` | Rush forward 3 cells, damage first enemy |
| `Abilities/WhirlwindAbility.gd` | Push all adjacent enemies away (AoE) |

---

## 🔧 How It Works

### Architecture Diagram

```
┌─────────────────────┐
│   Ability           │
│  (User Facing)      │
└──────────┬──────────┘
           │ execute()
           ▼
┌─────────────────────┐
│   Action            │
│ (PushAction, etc.)  │
└──────────┬──────────┘
           │ uses
           ▼
┌─────────────────────┐      ┌──────────────────┐
│ move_unit_to_cell() │◄─────┤ CollisionSystem  │
│   (GameBoard)       │      │ (Collision Check)│
└──────────┬──────────┘      └──────────────────┘
           │
           ├─> Update _units dictionary
           ├─> Emit EventBus signals
           ├─> Animate movement
           └─> Apply collision damage
```

---

## 🚀 Usage Guide

### 1. Using Actions Directly

Actions are the building blocks. Use them when you need fine-grained control.

```gdscript
# Example: Push an enemy away
var push_action = PushAction.new(target_unit, 2)  # Push 2 cells
var success = await push_action.execute(caster, target_cell, game_board)

if success:
    print("Push succeeded!")
else:
    print("Blocked by collision!")
```

**Available Actions:**

```gdscript
# Push
var push = PushAction.new(target_unit, distance)
await push.execute(caster, target_cell, game_board)

# Pull
var pull = PullAction.new(target_unit, distance)
await pull.execute(caster, target_cell, game_board)

# Teleport (self)
var teleport = TeleportAction.new(allow_occupied)
await teleport.execute(caster, target_cell, game_board)

# Charge
var charge = ChargeAction.new(damage, max_distance)
await charge.execute(caster, target_cell, game_board)
```

---

### 2. Creating Custom Abilities

To create a new movement ability, extend `Ability` and override `execute()`.

**Template:**

```gdscript
class_name MyCustomAbility
extends Ability

func _init() -> void:
    ability_name = "My Ability"
    description = "Does something cool"
    action_point_cost = 2
    range = 3
    cooldown_turns = 2

func execute(actor: Unit, target_cell: Vector2, game_board) -> void:
    # 1. Validate
    var game_state = GameState.new(game_board.get_all_units(), game_board.grid, game_board.turn_manager.round_number)
    if not can_use(actor, game_state):
        return

    # 2. Pay costs
    actor.spend_action_points(action_point_cost)
    current_cooldown = cooldown_turns

    # 3. Use Actions
    var target = game_state.get_unit_at(target_cell)
    var push = PushAction.new(target, 1)
    await push.execute(actor, target_cell, game_board)

    # 4. Emit event
    EventBus.ability_used.emit(actor, self, [target])

func get_valid_targets(actor: Unit, game_state: GameState) -> Array[Vector2]:
    # Return array of valid target cells
    return []

func get_affected_cells(target_cell: Vector2, caster_cell: Vector2, game_state: GameState) -> Array[Vector2]:
    # Return array of cells that will be affected
    return [target_cell]
```

---

### 3. Using the Centralized Movement Function

If you need to move units programmatically (outside of abilities), use:

```gdscript
# In GameBoard or any system with access to it
var success = await game_board.move_unit_to_cell(
    unit,           # Unit to move
    target_cell,    # Destination
    "push",         # Movement type: "walk", "push", "pull", "teleport", "charge"
    true,           # is_forced (for collision damage)
    false           # skip_animation (set true for instant movement)
)

if success:
    print("Movement succeeded!")
else:
    print("Movement blocked!")
```

**Movement Types:**

| Type | Description | Emits Signal |
|------|-------------|--------------|
| `"walk"` | Normal pathfinding movement | `unit_moved` |
| `"push"` | Forced movement away | `unit_pushed` |
| `"pull"` | Forced movement toward | `unit_pulled` |
| `"teleport"` | Instant movement | `unit_teleported` |
| `"charge"` | Fast linear movement | `unit_moved` |

---

## 🎮 Example Abilities Explained

### Shield Bash (Attack + Push)

```gdscript
# 1. Deal damage
target.take_damage(base_damage, actor)

# 2. Push target
var push = PushAction.new(target, 1)
await push.execute(actor, target_cell, game_board)
```

**Use Case:** Melee ability that knocks enemies back

---

### Grappling Hook (Pull)

```gdscript
var pull = PullAction.new(target, 2)
await pull.execute(actor, target_cell, game_board)
```

**Use Case:** Ranged ability to reposition enemies closer

---

### Blink (Self Teleport)

```gdscript
var teleport = TeleportAction.new(false)  # false = can't teleport into units
await teleport.execute(actor, target_cell, game_board)
```

**Use Case:** Mobility/escape ability

---

### Charge Strike (Move + Damage)

```gdscript
var charge = ChargeAction.new(damage, max_distance)
await charge.execute(actor, target_cell, game_board)
```

**Use Case:** Gap-closer that deals damage on impact

---

### Whirlwind (AoE Push)

```gdscript
for cell in adjacent_cells:
    var unit = game_state.get_unit_at(cell)
    if unit and unit.team != actor.team:
        var push = PushAction.new(unit, 1)
        await push.execute(actor, cell, game_board)
```

**Use Case:** Crowd control to push multiple enemies away

---

## ⚙️ Collision System Details

### Collision Detection

The `CollisionSystem` checks collisions in this order:

1. **Bounds Check** - Is target cell within grid?
2. **Terrain Check** - Is target cell walkable?
3. **Unit Check** - Is target cell occupied by another unit?

### Collision Resolution

When a collision occurs:

```gdscript
# Terrain collision
- Unit takes 10 damage
- Unit stays in original position
- Emits unit_damaged event

# Unit collision (forced movement)
- Both units take 5 damage each
- Moving unit stays in original position
- Emits unit_damaged events for both units
```

### Collision Damage Constants

```gdscript
# In CollisionSystem.gd
const TERRAIN_COLLISION_DAMAGE = 10
const UNIT_COLLISION_DAMAGE = 5
```

**To customize:** Edit these constants in `GameBoard/CollisionSystem.gd`.

---

## 🔌 EventBus Signals

All movement emits events that other systems can listen to:

```gdscript
# Movement events
EventBus.unit_moved.connect(_on_unit_moved)
EventBus.unit_pushed.connect(_on_unit_pushed)
EventBus.unit_pulled.connect(_on_unit_pulled)
EventBus.unit_teleported.connect(_on_unit_teleported)

# Collision events
EventBus.unit_damaged.connect(_on_unit_damaged)

# Tile events
EventBus.tile_entered.connect(_on_tile_entered)
EventBus.tile_exited.connect(_on_tile_exited)
```

**Example Listener:**

```gdscript
func _ready():
    EventBus.unit_pushed.connect(_on_unit_pushed)

func _on_unit_pushed(pusher: Unit, pushed: Unit, to_cell: Vector2, distance: int):
    print(pushed.unit_name, " was pushed ", distance, " cells!")
    # Trigger trap, special effects, etc.
```

---

## 📋 Best Practices

### ✅ DO

- Use `move_unit_to_cell()` for ALL unit movement
- Let CollisionSystem handle collision detection
- Emit EventBus signals when creating custom movement
- Test collision scenarios (unit collision, terrain collision, out of bounds)

### ❌ DON'T

- Directly modify `unit.cell` or `unit.position` (breaks spatial index)
- Bypass the collision system
- Forget to update `GameBoard._units` dictionary
- Create movement without collision checks

---

## 🧪 Testing Checklist

- [ ] Push unit into another unit (both take damage)
- [ ] Push unit into terrain (unit takes damage, stays in place)
- [ ] Push unit off map edge (unit takes damage, stays in place)
- [ ] Pull unit through empty cells (moves successfully)
- [ ] Pull unit with obstacle in path (stops before obstacle)
- [ ] Teleport to occupied cell (fails, unit stays)
- [ ] Teleport to empty cell (succeeds)
- [ ] Charge through empty cells (moves max distance)
- [ ] Charge into enemy (deals damage, stops at enemy)
- [ ] Charge into terrain (stops before terrain)

---

## 🔮 Future Enhancements

### Chain Pushing

When a pushed unit hits another unit, the second unit is also pushed:

```gdscript
# TODO: Implement in CollisionSystem.check_collision()
if collision.collision_type == "unit":
    # Recursively push the collided unit
    var chain_push = check_collision(collision.collided_unit, ...)
    if not chain_push.blocks_movement:
        # Second unit can be pushed, allow chain
```

### Terrain-Specific Damage

```gdscript
# Example: Lava does more damage than walls
if terrain_layer.get_terrain_type(cell) == TerrainType.LAVA:
    collision.damage_to_moving = 20
else:
    collision.damage_to_moving = 10
```

### Status Immunity

```gdscript
# Example: Heavy units can't be pushed
if target.has_status_effect("Heavy"):
    return false  # Push fails
```

### Projectile Collision

```gdscript
# Example: Arrow collision with terrain/units
var collision = collision_system.check_projectile_collision(start, end)
```

---

## 📚 Related Documentation

- **[CLAUDE.md](CLAUDE.md)** - Main project documentation
- **[EventBus.gd](autoload/EventBus.gd)** - All available events
- **[CollisionSystem.gd](GameBoard/CollisionSystem.gd)** - Collision logic
- **[GameBoard.gd](GameBoard/GameBoard.gd)** - Centralized movement function

---

## 🆘 Troubleshooting

### Problem: Units not updating on map

**Cause:** Spatial index (`_units` dictionary) not updated
**Solution:** Always use `move_unit_to_cell()` instead of modifying `unit.cell` directly

---

### Problem: Units take unexpected damage

**Cause:** Collision damage is being applied
**Solution:** Check if `is_forced` parameter is set correctly (should be `true` for push/pull)

---

### Problem: Movement blocked when it shouldn't be

**Cause:** Terrain or unit collision
**Solution:** Debug with `print(collision.collision_type)` to see what blocked movement

---

### Problem: EventBus signals not firing

**Cause:** Movement bypassing `move_unit_to_cell()`
**Solution:** Ensure all movement goes through the centralized function

---

## 💡 Quick Reference

### Minimal Push Example

```gdscript
var push = PushAction.new(target_unit, 1)
await push.execute(caster, target.cell, game_board)
```

### Minimal Pull Example

```gdscript
var pull = PullAction.new(target_unit, 2)
await pull.execute(caster, target.cell, game_board)
```

### Minimal Teleport Example

```gdscript
var teleport = TeleportAction.new()
await teleport.execute(caster, destination_cell, game_board)
```

### Minimal Charge Example

```gdscript
var charge = ChargeAction.new(20, 3)  # 20 damage, 3 cells
await charge.execute(caster, target_cell, game_board)
```

---

**That's it!** You now have a robust, scalable forced movement system. Happy game developing! 🎮✨
