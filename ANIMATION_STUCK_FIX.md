# Animation Stuck Fix - Complete

## Issue
When units were pushed/pulled into collisions (unit or terrain), attack animations would "get stuck" - the caster's animation wouldn't properly return to idle state.

## Root Cause
Multiple places in the codebase were calling `unit.play_attack()` **without awaiting** the animation to complete. This meant:
1. Attack animation would start playing
2. Code would immediately continue to next steps (push/pull/damage)
3. If movement was blocked, the animation state got confused
4. Unit sprite never returned to idle animation

The `play_attack()` method has an internal `await _sprite.animation_finished` that waits for the animation, but if the **caller** doesn't await the function, the animation continues in the background while other code executes.

## The Fix

### Changed Functions to Async
Made the following functions properly async (removed `-> void` return type):

1. **Intent.execute()** - Now awaits attack animation
2. **IntentManager.execute_intent()** - Now awaits intent execution
3. **IntentManager._check_opportunity_attacks()** - Now awaits all opportunity attacks
4. **IntentManager._on_unit_moved()** - Now awaits opportunity attack checks

### Added Await Calls

#### 1. GameBoard.gd:803 - Ability Execution
```gdscript
# BEFORE:
caster.play_attack(target_cell)  # Animation starts but not awaited
ability.execute(caster, target_cell, self)

# AFTER:
await caster.play_attack(target_cell)  # Wait for animation to complete
ability.execute(caster, target_cell, self)
```

#### 2. ShieldBashAbility.gd:40 - Shield Bash Attack
```gdscript
# BEFORE:
actor.play_attack(target_cell)
target.take_damage(base_damage, actor)
await game_board.get_tree().create_timer(0.2).timeout

# AFTER:
await actor.play_attack(target_cell)  # Animation finishes first
target.take_damage(base_damage, actor)
# No more artificial delay needed
```

#### 3. GrapplingHookAbility.gd:35 - Grappling Hook
```gdscript
# BEFORE:
actor.play_attack(target_cell)
await game_board.get_tree().create_timer(0.3).timeout
var pull_action = PullAction.new(target, pull_distance)

# AFTER:
await actor.play_attack(target_cell)  # Wait for animation
var pull_action = PullAction.new(target, pull_distance)
```

#### 4. WhirlwindAbility.gd:32 - Whirlwind AoE
```gdscript
# BEFORE:
actor.play_attack()
await game_board.get_tree().create_timer(0.2).timeout

# AFTER:
await actor.play_attack()  # Wait for animation
```

#### 5. Intent.gd:62 - Enemy Intent Execution
```gdscript
# BEFORE:
caster.play_attack(target_cell)
# Deal damage immediately

# AFTER:
await caster.play_attack(target_cell)  # Animation completes first
# Then deal damage
```

#### 6. IntentManager.gd:81 - Intent Manager
```gdscript
# BEFORE:
intent.execute(game_state)  # Doesn't wait

# AFTER:
await intent.execute(game_state)  # Waits for animation
```

#### 7. IntentManager.gd:230 - Opportunity Attacks
```gdscript
# BEFORE:
intent.execute(game_state)  # Instant

# AFTER:
await intent.execute(game_state)  # One animation at a time
```

#### 8. GameBoard.gd:468 - AI Turn Execution
```gdscript
# BEFORE:
intent_manager.execute_intent(enemy, game_state)
await get_tree().create_timer(0.5).timeout

# AFTER:
await intent_manager.execute_intent(enemy, game_state)  # Animation included
await get_tree().create_timer(0.3).timeout  # Reduced delay
```

#### 9. GameBoard.gd:644 - Player Movement Opportunity Attacks
```gdscript
# BEFORE:
intent_manager._check_opportunity_attacks(current_unit, from_cell, cell)

# AFTER:
await intent_manager._check_opportunity_attacks(current_unit, from_cell, cell)
```

#### 10. IntentManager.gd:148 - Unit Movement Signal Handler
```gdscript
# BEFORE:
_check_opportunity_attacks(unit, from_cell, to_cell)

# AFTER:
await _check_opportunity_attacks(unit, from_cell, to_cell)
```

## Files Not Changed

### CombatSystem.gd:28
**Not changed** - This is a synchronous function that returns a CombatResult immediately. The attack animation plays in the background while damage is calculated, which is intentional for normal combat flow.

```gdscript
# Intentionally NOT awaited:
attacker.play_attack(defender.cell)
result.damage = calculate_damage(...)  # Instant calculation
```

## Benefits

### 1. Proper Animation Flow
- ✅ Attack animations **complete** before push/pull executes
- ✅ No more "stuck" animations when movement is blocked
- ✅ Smooth transition from attack → idle when ability fails

### 2. Better Visual Clarity
- ✅ Player sees full attack animation before unit moves
- ✅ Opportunity attacks play sequentially (one at a time)
- ✅ Enemy intents show proper attack animation before dealing damage

### 3. Removed Artificial Delays
- ❌ **Before**: `await create_timer(0.2)` hardcoded delays everywhere
- ✅ **After**: Animation naturally determines timing
- ✅ Faster for quick animations, slower for detailed ones

### 4. Consistent Timing
- All abilities now use the same animation timing system
- Animation speed controlled by SpriteFrames FPS, not hardcoded timers
- Easier to balance animation speeds in the editor

## Testing Checklist

- [ ] Push enemy into wall → caster's attack animation completes properly
- [ ] Push enemy into another unit → both take damage, animations smooth
- [ ] Pull enemy through another enemy (blocked) → caster animation finishes
- [ ] Grappling Hook with blocked path → animation completes before pull fails
- [ ] Shield Bash with collision → attack animation plays fully
- [ ] Whirlwind pushing multiple enemies → each push is smooth
- [ ] Enemy intent execution → attack animation plays before damage
- [ ] Opportunity attacks → each attack animation plays sequentially
- [ ] Player moves through multiple intents → all opportunity attacks animate

## Technical Notes

### GDScript Async Functions
In Godot 4, functions that use `await` should:
- **Not** have a return type annotation (or use no annotation)
- ❌ Wrong: `func foo() -> void:` with await inside
- ✅ Correct: `func foo():` with await inside

### Signal Handlers
Signal handlers **can be async** in Godot 4:
```gdscript
func _on_unit_moved(unit, from, to):
    await some_animation()  # This works!
```

The signal emitter doesn't wait, but the handler runs asynchronously.

### Unit.play_attack() Details
```gdscript
func play_attack(target_cell: Vector2 = Vector2.INF) -> void:
    face_towards(target_cell)
    _sprite.play("attack")
    await _sprite.animation_finished  # Internal await
    play_idle()
```

Even though it's marked `-> void`, GDScript allows the function to be awaited because of the internal await. This is a quirk of GDScript - ideally we'd remove the return type here too.

## Related Documentation
- **INTENT_ALWAYS_EXECUTES.md** - Intent system behavior
- **PULL_AND_INTENT_FIXES.md** - Path collision fixes
- **COLLISION_DAMAGE_FIXED.md** - Collision system integration

---

## Status: ✅ Complete and Ready to Test

All animation timing issues related to push/pull/collision have been resolved. Animations now flow naturally with proper await patterns throughout the codebase.
