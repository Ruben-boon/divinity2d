# Clean Rebuild Plan: Delete Old, Build New
**Aggressive Ground-Up Rebuild with Testing Checkpoints**

---

## Philosophy

**Delete the old, build the new. No coexistence, no legacy cruft.**

### Approach
1. **Identify what to keep** - Core that doesn't need changing
2. **Identify what to delete** - Systems that need replacement
3. **Build new systems in parallel branch** - Don't break main
4. **Test thoroughly on branch**
5. **Big swap** - Delete old, merge new
6. **Fix remaining issues**

### Why This Works
- ✅ **Cleaner code** - No adapters, no feature flags
- ✅ **Faster long-term** - No technical debt
- ✅ **Clear architecture** - Everything follows new patterns
- ✅ **Forces good design** - Can't fall back to old habits

### Risk Management
- 🟡 **Higher short-term risk** - Bigger changes at once
- ✅ **Branch protection** - Can always rollback via Git
- ✅ **Testing** - Validate everything before merge
- ✅ **Parallel development** - Main branch stays stable

---

## What to Keep vs Delete

### ✅ KEEP (Core Systems)
These are well-designed and don't need changing:

```
✅ Units/Unit.gd                      # Entity system works
✅ Units/PlayerUnit.gd                # AP system is fine
✅ GameBoard/Grid.gd                  # Grid math is solid
✅ GameBoard/Pathfinder.gd            # A* is good
✅ GameBoard/TurnManager.gd           # Initiative queue works
✅ GameBoard/GameState.gd             # Snapshot pattern is good
✅ GameBoard/MovementType.gd          # Enum is fine
✅ autoload/EventBus.gd               # Keep but enhance
✅ UI/                                # UI works, just needs updates
✅ Background/                        # Visuals are fine
```

### 🔄 REPLACE (Refactor & Rebuild)
These need new architecture:

```
🔄 Abilities/Ability.gd               # Needs tags, modifiers, hooks
🔄 Abilities/AbilityEffects/*.gd      # Needs effect queue
🔄 Actions/                           # Command pattern is good, needs hooks
🔄 GameBoard/GameBoard.gd             # Orchestrator needs simplification
🔄 GameBoard/AIController.gd          # Good AI, needs query system
🔄 GameBoard/IntentManager.gd         # Good intents, needs event hooks
```

### ❌ DELETE (Start Fresh)
These are too coupled to old architecture:

```
❌ Abilities/AbilityModifiers/        # Exists but NEVER USED - delete
❌ Abilities/AbilityConditions/       # Too rigid - replace with tags
❌ Any "legacy" or "OLD" files        # Clean house
```

### ➕ CREATE (Brand New)
```
➕ core/ModifierSystem.gd             # New
➕ core/Modifier.gd                   # New
➕ core/ModifierQuery.gd              # New
➕ events/*.gd                        # New typed events
➕ relics/                            # New
➕ queries/WorldQuery.gd              # New
➕ effects/EffectQueue.gd             # New
```

---

## Rebuild Plan: 4 Weeks

### Week 1: Foundation (Branch: `feature/new-architecture`)

#### Day 1: Setup & Core Systems
```bash
# Create feature branch
git checkout -b feature/new-architecture

# 1. Create new core systems
mkdir -p core/ events/ relics/ queries/ effects/

# 2. Create ModifierSystem (from IDEAL_ARCHITECTURE.md)
# Copy ideal architecture code directly

# 3. Enhance EventBus with typed events
# Add new signal declarations, keep old ones for now
```

**Files Created:**
- `core/Modifier.gd`
- `core/ModifierQuery.gd`
- `autoload/ModifierSystem.gd`
- `events/GameEvent.gd`
- `events/DamageEvent.gd`
- `events/AbilityEvent.gd`
- `events/MovementEvent.gd`

**Testing Checkpoint 1.1:**
```gdscript
# tests/CoreSystemTests.gd
func test_modifier_system():
    var mod = Modifier.new()
    mod.value = 5
    assert(mod.value == 5)

func test_events():
    var event = DamageEvent.new(null, null, 10, 0)
    assert(event.base_damage == 10)
```

**Commit:**
```bash
git add core/ events/ autoload/ModifierSystem.gd
git commit -m "Week 1 Day 1: Core modifier system and typed events"
```

---

#### Day 2: Query System
**Goal:** Create WorldQuery for decoupled world access

**Files Created:**
- `queries/WorldQuery.gd`
- `queries/RelationQuery.gd`
- `queries/PathQuery.gd`

```gdscript
# queries/WorldQuery.gd
class_name WorldQuery
extends RefCounted

# Single entry point to game world
static var world: Node = null  # Set by GameBoard

static func get_unit_at(cell: Vector2) -> Unit:
    return world._units.get(cell) if world else null

static func get_all_units() -> Array[Unit]:
    return world._units.values() if world else []

static func get_allies_of(unit: Unit) -> Array[Unit]:
    var allies = []
    for u in get_all_units():
        if u.team == unit.team and u != unit:
            allies.append(u)
    return allies

# ... more queries
```

**Testing Checkpoint 1.2:**
- [ ] Can query units from world
- [ ] Can find allies/enemies
- [ ] Works without GameBoard reference

**Commit:**
```bash
git commit -m "Week 1 Day 2: Query system for decoupled world access"
```

---

#### Day 3-4: Tag System & Ability Refactor
**Goal:** Add tags to abilities, refactor Ability.execute()

**Changes to Ability.gd:**
```gdscript
# Abilities/Ability.gd

# ADD:
@export var tags: Array[String] = []

# CHANGE execute() to have modifier hooks
func execute(caster: Unit, target_cell: Vector2, game_board: Node):
    # ===== NEW: Calculate effective values with modifiers =====
    var context = {
        "caster": caster,
        "ability": self,
        "target_cell": target_cell
    }

    var effective_cost = ModifierSystem.query_value(
        ModifierQuery.Type.ABILITY_COST,
        action_point_cost,
        context
    )

    var effective_range = ModifierSystem.query_value(
        ModifierQuery.Type.ABILITY_RANGE,
        range,
        context
    )

    # ===== NEW: Emit typed events =====
    var event = AbilityEvent.new(caster, self, target_cell)
    event.base_cost = action_point_cost
    event.final_cost = effective_cost
    event.base_range = range
    event.final_range = effective_range

    EventBus.before_ability_used.emit(event)
    if event.cancelled:
        return

    # ... rest of execution ...

    EventBus.after_ability_used.emit(event)
```

**Testing Checkpoint 1.3:**
- [ ] Abilities have tags
- [ ] Modifiers affect range/cost
- [ ] Events are emitted correctly

**Commit:**
```bash
git commit -m "Week 1 Day 3-4: Tag system and ability refactor with hooks"
```

---

#### Day 5: Relic System
**Goal:** Create relic base class and manager

**Files Created:**
- `relics/Relic.gd` (from IDEAL_ARCHITECTURE.md)
- `autoload/RelicManager.gd`

**Testing Checkpoint 1.4:**
- [ ] Can create relic
- [ ] Can equip relic
- [ ] Modifiers activate/deactivate

**Commit:**
```bash
git commit -m "Week 1 Day 5: Relic system foundation"
```

---

### Week 2: First Relics & Validation

#### Day 1-2: Create 3 Test Relics
**Goal:** Prove the architecture works with real examples

**Relics to Create:**
1. **Archer's Focus** - +1 range to ranged abilities (modifier)
2. **Burn on Hit** - Fire damage applies burn (event listener)
3. **Pack Tactics** - +5% crit per nearby ally (query + modifier)

**Testing Checkpoint 2.1:**
- [ ] All 3 relics compile
- [ ] Can equip relics to units
- [ ] Modifiers show up in ModifierSystem

**Commit:**
```bash
git commit -m "Week 2 Day 1-2: Three test relics"
```

---

#### Day 3: Integration Test
**Goal:** Actually use a relic in the game

**Changes:**
```gdscript
# GameBoard/_ready()
func _ready():
    # ... existing setup ...

    # TEST: Equip relic to Cat
    var cat = get_node("Cat")
    var archers_focus = load("res://relics/ArchersFocus.tres")
    RelicManager.equip_relic(cat, archers_focus)
```

**Manual Test:**
1. Load game
2. Select Cat
3. Click Quick Shot ability
4. **VERIFY: Range is 7 instead of 6** ✅
5. Fire ability
6. **VERIFY: Works at extended range** ✅

**THIS IS THE BIG VALIDATION MOMENT!**

If this works → Architecture is validated! ✅
If this fails → Debug before continuing

**Commit:**
```bash
git commit -m "Week 2 Day 3: Integration test - first relic working in-game!"
```

---

#### Day 4-5: Effect Queue & DamageEffect Refactor
**Goal:** Make damage flow through effect queue

**Files Created:**
- `effects/EffectQueue.gd`

**Changes to DamageEffect:**
```gdscript
# Abilities/AbilityEffects/DamageEffect.gd

func execute(caster, target, game_state, game_board):
    # ===== NEW: Create DamageEvent BEFORE applying =====
    var event = DamageEvent.new(caster, target, amount, damage_type)
    event.source_ability = caster.last_used_ability  # Track source

    EventBus.before_damage_calculated.emit(event)
    if event.cancelled:
        return

    # Calculate with modifiers
    var context = {
        "source": caster,
        "target": target,
        "damage_type": damage_type
    }

    event.final_damage = int(ModifierSystem.query_value(
        ModifierQuery.Type.DAMAGE,
        event.base_damage,
        context
    ))

    # Crit check
    if _should_crit(caster):
        event.final_damage = int(event.final_damage * 1.5)
        event.is_crit = true

    EventBus.before_damage_applied.emit(event)
    if event.cancelled:
        return

    # Apply damage
    target.take_damage(event.final_damage)

    EventBus.after_damage_applied.emit(event)
```

**Testing Checkpoint 2.2:**
- [ ] Damage events fire correctly
- [ ] "Burn on Hit" relic triggers
- [ ] Burn effect applies to target

**Commit:**
```bash
git commit -m "Week 2 Day 4-5: Effect queue and damage event hooks"
```

---

### Week 3: Delete Old Code & Mass Migration

#### Day 1: Delete Unused Systems
**Goal:** Remove old cruft

```bash
# Delete unused systems
rm -rf Abilities/AbilityModifiers/
rm -rf Abilities/AbilityConditions/  # Replaced by tags

# Clean up old files
find . -name "*_OLD.gd" -delete
find . -name "*_DEPRECATED.gd" -delete
```

**Commit:**
```bash
git commit -m "Week 3 Day 1: Delete unused/deprecated systems"
```

---

#### Day 2-5: Convert All Abilities
**Goal:** Add tags and modifiers to every ability

**Batch 1: Enemy Abilities**
- BearSwipe.tres → Add tags: ["offensive", "melee", "physical"]
- StunningRoar.tres → Add tags: ["utility", "aoe", "stun"]
- EnragedStance.tres → Add tags: ["defensive", "buff", "self"]

**Batch 2: Player Abilities**
- QuickShot.tres → Add tags: ["offensive", "ranged", "physical", "projectile"]
- PushBack.gd → Add tags: ["offensive", "melee", "push"]
- Blink.gd → Add tags: ["utility", "teleport", "movement"]

**Testing Checkpoint 3:**
- [ ] All abilities have tags
- [ ] All abilities compile
- [ ] Can use each ability in game
- [ ] Relics affect abilities correctly

**Commit per batch:**
```bash
git commit -m "Week 3: Convert enemy abilities to new system"
git commit -m "Week 3: Convert player abilities to new system"
```

---

### Week 4: Create More Relics & Polish

#### Day 1-3: Create 10 Production Relics
1. **Archer's Focus** - +1 range to ranged ✅ (done)
2. **Burn on Hit** - Fire applies burn ✅ (done)
3. **Pack Tactics** - +5% crit per ally ✅ (done)
4. **First Strike** - First attack costs 0 AP
5. **Firewalker** - +2 def on fire tiles
6. **Explosive Defense** - Defensive abilities explode
7. **Lifesteal Aura** - Heal allies when enemy dies
8. **Chain Lightning** - Lightning bounces to nearby enemies
9. **Berserker** - +dmg when HP < 50%
10. **Momentum** - +1 range per kill this turn

**Commit:**
```bash
git commit -m "Week 4: Create 10 production relics"
```

---

#### Day 4-5: UI & Polish
- Create relic display UI
- Show active relics on units
- Add relic icons
- Tooltip showing relic effects

**Commit:**
```bash
git commit -m "Week 4: Relic UI and polish"
```

---

## The Big Merge

### Pre-Merge Checklist
```
[ ] All abilities work
[ ] All relics work
[ ] AI still functions
[ ] Intents still display
[ ] Combat works
[ ] Movement works
[ ] No console errors
[ ] Performance acceptable
[ ] Manual playthrough complete
```

### Merge Process
```bash
# 1. Make sure feature branch is clean
git checkout feature/new-architecture
git status  # Should be clean

# 2. Merge main into feature (resolve conflicts)
git merge main

# 3. Test again after merge
# Run full test suite

# 4. Switch to main and merge
git checkout main
git merge feature/new-architecture

# 5. Tag the release
git tag v2.0-new-architecture

# 6. Push
git push origin main --tags
```

### Post-Merge
- [ ] Game runs on main branch
- [ ] No regressions
- [ ] Celebrate! 🎉

---

## Testing Strategy

### Automated Tests
```gdscript
# tests/SystemTests.gd
extends Node

func _ready():
    test_core_systems()
    test_abilities()
    test_relics()
    test_combat()
    print("✅ All tests passed!")

func test_core_systems():
    assert(ModifierSystem != null)
    assert(RelicManager != null)
    assert(WorldQuery.world != null)

func test_abilities():
    # Test each ability can be used
    for ability_path in get_all_ability_paths():
        var ability = load(ability_path)
        assert(ability.tags.size() > 0, "Ability must have tags")

func test_relics():
    # Test each relic can be equipped
    for relic in get_all_relics():
        var unit = Unit.new()
        RelicManager.equip_relic(unit, relic)
        assert(RelicManager.get_relics(unit).size() > 0)
        RelicManager.unequip_relic(unit, relic)
        assert(RelicManager.get_relics(unit).is_empty())
```

### Manual Test Protocol
**After every major commit, test these:**
1. **Start game** - Loads without errors
2. **Player turn** - Can move, can use ability
3. **Enemy turn** - AI takes turn, shows intent
4. **Combat** - Damage works, units can die
5. **Relics** - Equip relic, see effect
6. **Performance** - 60fps maintained

---

## Rollback Plan

### If Things Go Wrong
```bash
# Feature branch protects main!
# If feature branch is broken, just debug there
# Main branch stays stable

# Worst case: abandon feature branch
git checkout main  # Back to stable
git branch -D feature/new-architecture  # Delete broken branch
# Start over with lessons learned
```

### If Merge Causes Issues
```bash
# Revert the merge
git revert -m 1 HEAD

# Or hard reset (nuclear option)
git reset --hard HEAD^

# Fix issues on feature branch, merge again
```

---

## Timeline

### Aggressive (4 weeks)
```
Week 1: Foundation (core systems, events, tags, relics)
Week 2: Validation (3 test relics, integration test, effect queue)
Week 3: Migration (delete old, convert abilities, test everything)
Week 4: Polish (10 relics, UI, final testing)
```

### Conservative (6 weeks)
```
Week 1-2: Foundation (extra time for core systems)
Week 3: Validation (more testing)
Week 4-5: Migration (careful ability conversion)
Week 6: Polish + buffer
```

### Realistic (5 weeks)
```
Week 1: Foundation
Week 2: Validation + start migration
Week 3: Complete migration
Week 4: Relics + UI
Week 5: Testing + polish + merge
```

---

## Key Differences from Migration Plan

| Aspect | Migration Plan | Clean Rebuild |
|--------|---------------|---------------|
| **Approach** | Gradual, coexistence | Clean slate |
| **Complexity** | High (adapters, flags) | Low (direct build) |
| **Risk** | Low (easy rollback) | Medium (bigger changes) |
| **Timeline** | 6-8 weeks | 4-5 weeks |
| **Final Code** | Some legacy cruft | Clean architecture |
| **Testing** | Continuous | Batch on branch |
| **Merge** | Many small merges | One big merge |

---

## Success Criteria

### Week 2 Gate: "Does It Work?"
- ✅ One relic works in actual gameplay
- ✅ Modifiers affect ability behavior
- ✅ Events trigger correctly

**If NO → Debug, don't continue**
**If YES → Full speed ahead!**

### Week 4 Gate: "Can We Ship?"
- ✅ All abilities converted
- ✅ 10 relics working
- ✅ No regressions
- ✅ Performance good
- ✅ Manual playthrough successful

**If NO → Extra week for polish**
**If YES → MERGE TO MAIN!**

---

## Next Steps

**Option 1: Start Week 1**
I can create the core systems right now:
- ModifierSystem autoload
- Typed event classes
- Query system
- Relic base class

**Option 2: Validate One Piece First**
Pick ONE system to prototype:
- Just modifiers (prove they work)
- Just events (prove they trigger)
- Just one relic (end-to-end test)

**Option 3: Review & Adjust**
Discuss any concerns about:
- Timeline too aggressive?
- Want to keep something I marked for deletion?
- Different testing strategy?

**What would you like to do?**
