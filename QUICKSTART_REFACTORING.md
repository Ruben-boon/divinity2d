# Quick Start - Using the New Systems

**Phase 1 Complete!** Here's how to use the new Event Bus, Action System, and Status Effects.

---

## 🎮 Try It Now - Add Poison to an Enemy

Add this to `GameBoard.gd` in the `_start_game()` function:

```gdscript
func _start_game() -> void:
	var all_units = _units.values()
	turn_manager.initialize(all_units)

	# 🆕 TEST: Poison an enemy!
	await get_tree().create_timer(1.0).timeout
	for unit in all_units:
		if unit.team == Unit.Team.ENEMY and unit.unit_name == "Enemy1":
			unit.add_status_effect(PoisonEffect.new(10, 5))
			print("💀 Poisoned ", unit.unit_name, "! Will take 10 damage per turn for 5 turns")
			break

	# Start first turn
	turn_manager.advance_turn()
```

**Result**: Enemy1 will take 10 damage at the start of each turn for 5 turns!

---

## 🎮 Try It Now - Haste the Player

Add this to give the Cat super speed:

```gdscript
func _start_game() -> void:
	var all_units = _units.values()
	turn_manager.initialize(all_units)

	# 🆕 TEST: Haste the cat!
	await get_tree().create_timer(1.0).timeout
	for unit in all_units:
		if unit.unit_name == "Cat":
			unit.add_status_effect(HasteEffect.new(5, 3))
			print("⚡ Hasted ", unit.unit_name, "! +5 speed for 3 turns")
			# Cat will now have speed 13 instead of 8!
			# Will go FIRST in turn order
			break

	# Start first turn
	turn_manager.advance_turn()
```

**Result**: Cat gets +5 speed (13 total) and will act first!

---

## 🎮 Try It Now - Stun an Enemy

Make an enemy skip their turn:

```gdscript
func _start_game() -> void:
	var all_units = _units.values()
	turn_manager.initialize(all_units)

	# 🆕 TEST: Stun Enemy2!
	await get_tree().create_timer(1.0).timeout
	for unit in all_units:
		if unit.unit_name == "Enemy2":
			unit.add_status_effect(StunEffect.new(2))
			print("😵 Stunned ", unit.unit_name, "! Will skip next 2 turns")
			break

	# Start first turn
	turn_manager.advance_turn()
```

**Result**: Enemy2's turns will be skipped with message "Enemy2 is stunned!"

---

## 🎮 Try It Now - Listen to Damage Events

Create a simple sound effect manager:

**Create**: `autoload/SoundManager.gd`

```gdscript
extends Node

func _ready():
	# Listen to damage events
	EventBus.unit_damaged.connect(_on_unit_damaged)
	EventBus.unit_healed.connect(_on_unit_healed)
	EventBus.attack_hit.connect(_on_attack_hit)
	EventBus.critical_hit.connect(_on_critical_hit)
	EventBus.unit_died.connect(_on_unit_died)

func _on_unit_damaged(unit: Unit, damage: int, attacker, damage_type: String):
	print("🔊 SOUND: Hit sound (", damage, " damage)")
	# play_sound("res://sounds/hit.wav")

func _on_unit_healed(unit: Unit, amount: int, source):
	print("🔊 SOUND: Heal sound (", amount, " HP)")
	# play_sound("res://sounds/heal.wav")

func _on_attack_hit(attacker: Unit, defender: Unit, damage: int, is_critical: bool):
	if is_critical:
		print("🔊 SOUND: Critical hit!")
		# play_sound("res://sounds/critical.wav")

func _on_critical_hit(attacker: Unit, defender: Unit, damage: int):
	print("🔊 SOUND: Critical hit effect!")

func _on_unit_died(unit: Unit, killer):
	print("🔊 SOUND: Death sound")
	# play_sound("res://sounds/death.wav")
```

**Add to project.godot**:
```ini
[autoload]
EventBus="*res://autoload/EventBus.gd"
SoundManager="*res://autoload/SoundManager.gd"
```

**Result**: Console will log all combat events! Replace print statements with actual sound playback later.

---

## 🎮 Try It Now - Test Attack Action

Add this to test the new AttackAction:

```gdscript
# In GameBoard.gd
func test_attack_action():
	# Wait for game to initialize
	await get_tree().create_timer(2.0).timeout

	# Get units
	var cat: Unit = null
	var enemy: Unit = null

	for unit in _units.values():
		if unit.unit_name == "Cat":
			cat = unit
		elif unit.unit_name == "Enemy1":
			enemy = unit

	if not cat or not enemy:
		print("❌ Could not find units for test")
		return

	# Create attack action
	var attack = AttackAction.new(1, 20)  # Range 1, 20 damage

	# Build game state
	var game_state = GameState.new(_units.values(), grid, 0)

	# Check if cat can attack enemy (they're far apart, so no)
	if attack.can_execute(cat, enemy, game_state):
		print("✅ Cat CAN attack Enemy1")
		attack.execute(cat, enemy, self)
	else:
		print("❌ Cat CANNOT attack Enemy1 (out of range)")
		print("   Cat at: ", cat.cell)
		print("   Enemy at: ", enemy.cell)
		print("   Distance: ", game_state.get_distance(cat.cell, enemy.cell))

# Call in _ready():
func _ready():
	# ... existing code ...
	_start_game()

	# Test attack after game starts
	test_attack_action()
```

**Result**: Will test if Cat can attack Enemy1 (they're far apart, so it will fail with "out of range")

---

## 🎮 Try It Now - Multiple Status Effects

Stack multiple effects on one unit:

```gdscript
func _start_game() -> void:
	var all_units = _units.values()
	turn_manager.initialize(all_units)

	await get_tree().create_timer(1.0).timeout

	# Find Cat
	for unit in all_units:
		if unit.unit_name == "Cat":
			# Stack multiple effects!
			unit.add_status_effect(HasteEffect.new(3, 3))
			unit.add_status_effect(RegenerationEffect.new(5, 5))

			print("⚡ Cat has Haste (+3 speed)")
			print("💚 Cat has Regeneration (+5 HP per turn)")
			print("   Total speed: ", unit.get_effective_speed())
			break

	turn_manager.advance_turn()
```

**Result**: Cat will have +3 speed AND heal 5 HP every turn!

---

## 🔧 Debugging Tips

### See All EventBus Events

Add this to any script:

```gdscript
func _ready():
	# Connect to EVERY EventBus signal
	for signal_name in EventBus.get_signal_list():
		EventBus.connect(signal_name.name, _on_event.bind(signal_name.name))

func _on_event(event_name: String):
	print("📡 EVENT: ", event_name)
```

### Check Status Effects

```gdscript
# Check what effects a unit has
for effect in unit.status_effects:
	print("- ", effect.effect_name, " (", effect.duration, " turns left)")

# Check if has specific effect
if unit.has_status_effect("Poison"):
	print("Unit is poisoned!")
```

### Test Actions

```gdscript
var move = MoveAction.new()
var attack = AttackAction.new()
var wait = WaitAction.new()

var game_state = GameState.new(_units.values(), grid, 0)

# Get valid targets
var attackable = attack.get_valid_targets(unit, game_state)
print("Can attack ", attackable.size(), " enemies")

# Check if can execute
if attack.can_execute(unit, target, game_state):
	print("Can attack!")
	var preview = attack.get_preview_info(unit, target, game_state)
	print("Damage: ", preview.damage)
	print("Will kill: ", preview.will_kill)
```

---

## 📋 Common Patterns

### Pattern: Apply Effect When Hit

```gdscript
# In future: PoisonAttackAction
class_name PoisonAttackAction extends AttackAction

func execute(actor: Unit, target: Variant, game_board: GameBoard) -> void:
	super.execute(actor, target, game_board)

	# Add poison after attacking
	if target is Unit:
		target.add_status_effect(PoisonEffect.new(5, 3))
```

### Pattern: Conditional Effect

```gdscript
# Heal when waiting (meditation ability)
class_name MeditateAction extends WaitAction

func execute(actor: Unit, target: Variant, game_board: GameBoard) -> void:
	super.execute(actor, target, game_board)

	# Heal when waiting
	actor.heal(10)
	print(actor.unit_name, " meditates and heals 10 HP")
```

### Pattern: Event Logger

```gdscript
# Log all events to file
extends Node

var log_file: FileAccess

func _ready():
	log_file = FileAccess.open("user://game_log.txt", FileAccess.WRITE)

	EventBus.unit_damaged.connect(_log_damage)
	EventBus.unit_moved.connect(_log_movement)
	# etc.

func _log_damage(unit, damage, attacker, type):
	log_file.store_line("[DAMAGE] %s took %d %s damage" % [unit.unit_name, damage, type])

func _exit_tree():
	log_file.close()
```

---

## 🚀 Next Steps

**Test Phase 1**:
1. Try the examples above
2. Experiment with different effects
3. Combine multiple effects
4. Test edge cases

**Ready for Phase 2?**:
- Create CombatSystem for proper damage calculation
- Create TargetingSystem for range/LOS
- Create more actions (heal, buff, debuff)

**Or Continue Phase 3?**:
- Create TileData system for terrain
- Rewrite movement with Dijkstra + costs
- Add tile effects (lava damage, healing tiles)

---

## 📚 Full Documentation

- `REFACTORING_LOG.md` - Complete changelog
- `SCALABILITY_ANALYSIS.md` - Architecture analysis
- `ARCHITECTURE_PROPOSAL.md` - Detailed system designs
- `claude.md` - Updated project documentation

---

**Have fun! The foundation is solid and ready to build on! 🎮**
