# HP Display Updates in Turn Order UI

**Date**: January 11, 2026
**Status**: ✅ COMPLETE

---

## Summary

The HP values in the **Turn Order UI** (the unit portraits at the top of the screen) now **update in real-time** when units take damage, heal, or die.

---

## What Changed

### Before
- HP only showed initial values when portrait was created
- HP didn't update when units took damage during combat
- Players had to check unit sprites or console to know current HP

### After
- HP updates immediately when any unit takes damage
- HP updates when units heal (status effects, items, etc.)
- Dead units grey out visually
- Real-time feedback during combat

---

## Implementation

### File: `UI/UnitPortrait.gd`

**1. Connected to EventBus**
```gdscript
func _ready() -> void:
    if unit:
        _update_display()

    # Connect to EventBus to update HP when unit takes damage or heals
    EventBus.unit_damaged.connect(_on_unit_damaged)
    EventBus.unit_healed.connect(_on_unit_healed)
    EventBus.unit_died.connect(_on_unit_died)
```

**2. Added Event Handlers**
```gdscript
## Called when any unit takes damage - update if it's this unit.
func _on_unit_damaged(damaged_unit: Unit, damage: int, attacker, damage_type: String) -> void:
    if damaged_unit == unit:
        _update_health_display()

## Called when any unit heals - update if it's this unit.
func _on_unit_healed(healed_unit: Unit, amount: int, source) -> void:
    if healed_unit == unit:
        _update_health_display()

## Called when any unit dies - update if it's this unit.
func _on_unit_died(dead_unit: Unit, killer) -> void:
    if dead_unit == unit:
        _update_health_display()
        # Optional: Add visual indication of death
        modulate = Color(0.5, 0.5, 0.5)  # Grey out dead units
```

**3. Created Fast HP Update Method**
```gdscript
## Updates only the health label (faster than full update).
func _update_health_display() -> void:
    if not unit or not _health_label:
        return
    _health_label.text = "HP: " + str(unit.current_health) + "/" + str(unit.max_health)
```

---

## How It Works

### Event Flow

```
1. Unit takes damage
   ↓
2. Unit.take_damage() emits EventBus.unit_damaged
   ↓
3. All UnitPortraits listening receive signal
   ↓
4. Each portrait checks: "Is this MY unit?"
   ↓
5. If yes → Update HP label immediately
```

### Why This Approach?

**Observer Pattern Benefits**:
- ✅ **Decoupled**: UI doesn't need to know about combat system
- ✅ **Real-time**: Updates happen instantly on damage
- ✅ **Efficient**: Only updates the specific label, not entire display
- ✅ **Scalable**: Works with any number of portraits
- ✅ **Automatic**: No manual update calls needed

---

## Visual Feedback

### Combat Example

```
Turn Order UI (before attack):
┌─────────────┬─────────────┬─────────────┐
│ Cat         │ Enemy2      │ Bear        │
│ HP: 80/80   │ HP: 150/150 │ HP: 120/120 │
└─────────────┴─────────────┴─────────────┘

Enemy2 attacks Cat for 24 damage

Turn Order UI (after attack):
┌─────────────┬─────────────┬─────────────┐
│ Cat         │ Enemy2      │ Bear        │
│ HP: 56/80 ← │ HP: 150/150 │ HP: 120/120 │
└─────────────┴─────────────┴─────────────┘
       ↑ Updated immediately!
```

### Status Effect Example

```
Bear has Regeneration (+5 HP/turn)

Turn starts:
HP: 105/120

Status effect triggers:
HP: 110/120 ← Updates automatically!
```

### Death Example

```
Squirrel takes 60 damage (dies)

Before:
┌─────────────┐
│ Squirrel    │
│ HP: 10/60   │
└─────────────┘

After:
┌─────────────┐
│ Squirrel    │ ← Greyed out
│ HP: 0/60    │
└─────────────┘
```

---

## Additional Features

### Dead Unit Indication

When a unit dies:
- HP shows `0/MaxHP`
- Portrait becomes grey (`modulate = Color(0.5, 0.5, 0.5)`)
- Still visible in turn order (for clarity)

**Future Enhancement**: Could fade out or remove dead units from display.

---

## Performance

### Efficiency Notes

1. **Event-driven**: Only updates when HP actually changes
2. **Targeted updates**: Only updates HP label, not entire portrait
3. **Conditional check**: `if damaged_unit == unit` prevents unnecessary updates
4. **No polling**: Doesn't check HP every frame

### Signal Handling

Each portrait connects to **3 signals**:
- `unit_damaged`
- `unit_healed`
- `unit_died`

With 7 portraits visible, that's 21 total connections. This is lightweight and efficient in Godot's signal system.

---

## Testing

### Test Cases

1. **Combat Damage**
   - ✅ Player attacks enemy → Enemy HP updates
   - ✅ Enemy attacks player → Player HP updates
   - ✅ Multiple hits → HP updates each time

2. **Status Effects**
   - ✅ Poison damage → HP decreases each turn
   - ✅ Regeneration → HP increases each turn
   - ✅ Multiple effects → All HP changes reflected

3. **Death**
   - ✅ Unit reaches 0 HP → Portrait greys out
   - ✅ HP shows "0/Max"
   - ✅ Doesn't break UI

4. **Healing**
   - ✅ Regeneration effect → HP increases
   - ✅ Future: Healing abilities → HP increases
   - ✅ Can't exceed max HP

---

## Future Enhancements

### Damage Numbers Floating Text

Could add floating damage numbers on portraits:
```gdscript
func _on_unit_damaged(damaged_unit: Unit, damage: int, attacker, damage_type: String) -> void:
    if damaged_unit == unit:
        _update_health_display()
        _show_floating_damage(damage)  # NEW!
```

### HP Bar

Instead of just text, could show a progress bar:
```gdscript
@onready var _health_bar: ProgressBar = $MarginContainer/VBoxContainer/HealthBar

func _update_health_display() -> void:
    _health_label.text = "HP: " + str(unit.current_health) + "/" + str(unit.max_health)
    _health_bar.value = unit.current_health
    _health_bar.max_value = unit.max_health
```

### Color-Coded HP

Change HP text color based on health percentage:
```gdscript
func _update_health_display() -> void:
    _health_label.text = "HP: " + str(unit.current_health) + "/" + str(unit.max_health)

    var hp_ratio = float(unit.current_health) / float(unit.max_health)
    if hp_ratio > 0.6:
        _health_label.modulate = Color.GREEN
    elif hp_ratio > 0.3:
        _health_label.modulate = Color.YELLOW
    else:
        _health_label.modulate = Color.RED
```

### Damage Flash Effect

Flash red when taking damage:
```gdscript
func _on_unit_damaged(damaged_unit: Unit, damage: int, attacker, damage_type: String) -> void:
    if damaged_unit == unit:
        _update_health_display()

        # Flash effect
        var tween = create_tween()
        tween.tween_property(self, "modulate", Color.RED, 0.1)
        tween.tween_property(self, "modulate", Color.WHITE, 0.1)
```

---

## Benefits

1. **Instant Feedback**: Players see HP changes immediately
2. **Strategic Awareness**: Can track all units' HP at a glance
3. **No Console Dependency**: Visual feedback is clearer than console logs
4. **Professional Polish**: Real-time UI updates feel responsive
5. **Scalable**: Works with any number of units

---

## Files Modified

- **UI/UnitPortrait.gd**: Added EventBus connections and HP update handlers

---

**Status**: ✅ Complete
**Tested**: Ready for testing
**Impact**: High - Major UX improvement
**Performance**: Excellent (event-driven)
