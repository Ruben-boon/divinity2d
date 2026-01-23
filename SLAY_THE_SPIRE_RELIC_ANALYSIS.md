# Slay the Spire Relic Integration Analysis

**Date**: January 2026
**Purpose**: Analyze StS relics for integration potential in our tactical RPG system

---

## 🎯 Executive Summary

**Immediately Implementable**: **~40%** (60+ relics)
**Needs Minor Additions**: **~30%** (45+ relics)
**Requires Major Systems**: **~30%** (45+ relics)

Your current architecture already supports **many** StS-style relics! The ModifierSystem and EventBus provide excellent hooks. The main gaps are:
1. **Combat start/end signals** (easy to add)
2. **Turn action tracking** (cards/abilities played per turn)
3. **Block system** (they have block, you have damage reduction)

---

## 📊 Feasibility Categories

### ✅ **Category 1: READY NOW** (40% - ~60 relics)

These work with your current systems immediately:

#### **1.1 Stat Modifiers** ✅
**Your Support**: ModifierQuery (ATTACK, DEFENSE, SPEED, MAX_HP, MOVE_RANGE)

| StS Relic | Your Equivalent | Implementation |
|-----------|----------------|----------------|
| **Vajra** (Start with +1 Strength) | Start with +1 Attack | `add_flat_modifier(ATTACK, 1.0)` on combat_start |
| **Oddly Smooth Stone** (Start with +1 Dex) | Start with +1 Defense | `add_flat_modifier(DEFENSE, 1.0)` on combat_start |
| **Strawberry** (+7 Max HP) | +7 Max HP | `add_flat_modifier(MAX_HP, 7.0)` |
| **Pear** (+10 Max HP) | +10 Max HP | `add_flat_modifier(MAX_HP, 10.0)` |
| **Mango** (+14 Max HP) | +14 Max HP | `add_flat_modifier(MAX_HP, 14.0)` |
| **Mutagenic Strength** (+3 Strength, lost at turn end) | +3 Attack temporary | Modifier with turn_ended cleanup |
| **Red Skull** (+3 Strength at ≤50% HP) | +3 Attack at low HP | Conditional modifier checking HP% |
| **Du-Vu Doll** (+1 Str per Curse) | N/A | Not applicable (no curses) |

**Implementation Example**:
```gdscript
class_name Vajra
extends Relic

func _on_activate() -> void:
    connect_event(EventBus.combat_started, _on_combat_started)  # ⚠️ Need to add signal

func _on_combat_started() -> void:
    add_flat_modifier(ModifierQuery.Type.ATTACK, 1.0)
```

---

#### **1.2 Damage Modifiers** ✅
**Your Support**: ModifierQuery (DAMAGE, DAMAGE_TAKEN, CRIT_CHANCE, CRIT_MULTIPLIER)

| StS Relic | Your Equivalent | Implementation |
|-----------|----------------|----------------|
| **The Boot** (Min damage 5) | Min damage threshold | OVERRIDE modifier in damage query |
| **Tungsten Rod** (-1 damage taken) | -1 damage taken | `add_flat_modifier(DAMAGE_TAKEN, -1.0)` |
| **Torii** (Reduce ≤5 damage to 1) | Same | Conditional modifier on DAMAGE_TAKEN |
| **Odd Mushroom** (Vulnerable 25% instead of 50%) | Custom vulnerable | Modify vulnerable status effect |
| **Paper Phrog** (Vulnerable 75% instead of 50%) | Custom vulnerable | Modify vulnerable status effect |
| **Paper Krane** (Weak 40% instead of 25%) | Custom weak | Modify weak status effect |

**Implementation Example**:
```gdscript
class_name TungstenRod
extends Relic

func _on_activate() -> void:
    # Reduce all incoming damage by 1
    add_flat_modifier(ModifierQuery.Type.DAMAGE_TAKEN, -1.0)
```

---

#### **1.3 Healing Modifiers** ✅
**Your Support**: ModifierQuery (HEALING)

| StS Relic | Your Equivalent | Implementation |
|-----------|----------------|----------------|
| **Magic Flower** (+50% healing in combat) | +50% healing | `add_percent_modifier(HEALING, 50.0)` |
| **Toy Ornithopter** (Heal 5 when using potion) | Heal on item use | EventBus listener |
| **Blood Vial** (Heal 2 at combat start) | Heal 2 at combat start | `owner.heal(2)` on combat_started |
| **Regal Pillow** (+15 HP at rest) | N/A | No rest system (yet) |

---

#### **1.4 Status Effect Modifiers** ✅
**Your Support**: EventBus (status_effect_applied), ModifierQuery (STATUS_EFFECT_DURATION)

| StS Relic | Your Equivalent | Implementation |
|-----------|----------------|----------------|
| **Bag of Marbles** (Apply 1 Vulnerable at combat start) | Same | Apply vulnerable on combat_started |
| **Ginger** (Can't become Weak) | Immunity to Weak | Prevent status in before_status_applied |
| **Turnip** (Can't become Frail) | Immunity to Frail | Prevent status in before_status_applied |
| **Snecko Skull** (+1 Poison when applying) | +1 Poison | Modifier on poison application |
| **Eternal Feather** (already made!) | +1 buff duration | ModifierQuery.STATUS_EFFECT_DURATION |

**Implementation Example**:
```gdscript
class_name BagOfMarbles
extends Relic

func _on_activate() -> void:
    connect_event(EventBus.combat_started, _on_combat_started)

func _on_combat_started() -> void:
    var game_state = get_game_state()  # Helper function
    for enemy in game_state.enemy_units:
        var vulnerable = preload("res://StatusEffects/VulnerableEffect.tres").duplicate()
        enemy.add_status_effect(vulnerable)
```

---

#### **1.5 Ability Modifiers** ✅
**Your Support**: ModifierQuery (ABILITY_COST, ABILITY_RANGE, ABILITY_COOLDOWN, ABILITY_AOE_SIZE)

| StS Relic | Your Equivalent | Implementation |
|-----------|----------------|----------------|
| **Chemical X** (+2 to X cost cards) | +2 to variable effects | Conditional modifier on specific abilities |
| **Strike Dummy** (+3 damage to Strikes) | +3 damage to basic attacks | Conditional on ability tags |
| **Archer's Focus** (already made!) | +1 range to ranged | ModifierQuery.ABILITY_RANGE |
| **Arcane Amplifier** (already made!) | +1 AoE radius | ModifierQuery.ABILITY_AOE_SIZE |

---

#### **1.6 Reactive Effects (On Damage/Heal)** ✅
**Your Support**: EventBus (after_damage_applied, unit_healed, unit_died)

| StS Relic | Your Equivalent | Implementation |
|-----------|----------------|----------------|
| **Charon's Ashes** (Deal 3 AOE when exhausting) | N/A | No exhaust mechanic |
| **Gremlin Horn** (+1 Energy on enemy death) | +1 AP on enemy death | EventBus.unit_died listener |
| **Tingsha** (Deal 3 damage when discarding) | N/A | No discard mechanic |
| **Champion Belt** (Apply Weak when applying Vulnerable) | Same | EventBus.status_effect_applied listener |
| **Meat on the Bone** (Heal 12 if ≤50% at combat end) | Same | EventBus.combat_ended + HP check |

**Implementation Example**:
```gdscript
class_name GremlinHorn
extends Relic

func _on_activate() -> void:
    connect_event(EventBus.unit_died, _on_unit_died)

func _on_unit_died(unit: Unit, killer: Unit) -> void:
    # If an enemy dies and owner is the killer
    if unit.team != owner.team and killer == owner:
        owner.restore_action_points(1)
        # Also draw 1 card (you'd need ability selection system)
```

---

### ⚠️ **Category 2: NEEDS MINOR ADDITIONS** (30% - ~45 relics)

These require **1-3 new EventBus signals** or simple turn tracking.

#### **2.1 Combat Start/End Signals** ⚠️ (HIGH PRIORITY)

**Missing**: `EventBus.combat_started`, `EventBus.combat_ended`
**Impact**: **~20 relics** depend on this!

| StS Relic | Your Equivalent | What's Needed |
|-----------|----------------|---------------|
| **Akabeko** (First attack +8 damage) | First attack bonus | combat_started + turn counter |
| **Anchor** (Start with 10 Block) | Start with defense buff | combat_started signal |
| **Bag of Preparation** (Draw 2 extra cards at start) | N/A | No card draw system |
| **Bronze Scales** (Start with 3 Thorns) | Start with thorns | combat_started + thorns status |
| **Centennial Puzzle** (First time lose HP, draw 3) | First damage taken bonus | combat_started + flag tracking |
| **Lantern** (+1 Energy on turn 1) | +1 AP on turn 1 | combat_started + turn counter |
| **Pantograph** (Heal 25 at boss start) | Heal at combat start vs bosses | combat_started + enemy type check |
| **Thread and Needle** (Start with 4 Plated Armor) | Start with armor | combat_started + armor status |
| **Clockwork Souvenir** (Start with 1 Artifact) | Start with debuff immunity | combat_started + artifact status |

**Recommended Addition**:
```gdscript
# In EventBus.gd
## Emitted when combat/encounter begins (all units initialized).
signal combat_started()

## Emitted when combat/encounter ends (all enemies defeated or fled).
## Parameters: (victory: bool, rewards: Dictionary)
signal combat_ended(victory: bool, rewards: Dictionary)
```

**Implementation Example**:
```gdscript
class_name Anchor
extends Relic

func _on_activate() -> void:
    connect_event(EventBus.combat_started, _on_combat_started)

func _on_combat_started() -> void:
    # Apply defense buff equivalent to 10 block
    var defense_buff = preload("res://StatusEffects/DefenseBoost.tres").duplicate()
    defense_buff.flat_defense = 10
    defense_buff.duration = 1  # Just for first turn
    owner.add_status_effect(defense_buff)
```

---

#### **2.2 Turn Action Tracking** ⚠️ (MEDIUM PRIORITY)

**Missing**: Track abilities used per turn (by type/tag)
**Impact**: **~15 relics** use this pattern!

| StS Relic | Your Equivalent | What's Needed |
|-----------|----------------|---------------|
| **Nunchaku** (Every 10 attacks, +1 Energy) | Every 10 attacks, +1 AP | Attack counter |
| **Pen Nib** (Every 10th attack, x2 damage) | Same | Attack counter |
| **Ink Bottle** (Every 10 cards, draw 1) | Every 10 abilities, bonus | Ability counter |
| **Kunai** (3 Attacks/turn, +1 Dex) | 3 Attacks/turn, +1 Defense | Per-turn attack counter |
| **Shuriken** (3 Attacks/turn, +1 Str) | 3 Attacks/turn, +1 Attack | Per-turn attack counter |
| **Letter Opener** (3 Skills/turn, 5 AOE damage) | 3 Skills/turn, damage | Per-turn skill counter |
| **Ornamental Fan** (3 Attacks/turn, +4 Block) | 3 Attacks/turn, defense | Per-turn attack counter |
| **Sundial** (Every 3 shuffles, +2 Energy) | N/A | No deck shuffle |
| **Mummified Hand** (Playing Power, random 0 cost) | N/A | No hand/power distinction |
| **Happy Flower** (Every 3 turns, +1 Energy) | Every 3 turns, +1 AP | Global turn counter |

**Recommended Addition**:
```gdscript
# In TurnManager.gd or new TurnTracker.gd
var global_turn_counter: int = 0  # Total turns across all units
var turn_actions: Dictionary = {}  # unit -> {attacks: int, skills: int, abilities: int}

func _on_turn_started(unit: Unit) -> void:
    global_turn_counter += 1
    turn_actions[unit] = {
        "attacks": 0,
        "skills": 0,
        "abilities": 0
    }

func _on_ability_used(user: Unit, ability: Ability) -> void:
    if user not in turn_actions:
        return

    turn_actions[user]["abilities"] += 1

    if "melee" in ability.tags or "ranged" in ability.tags:
        turn_actions[user]["attacks"] += 1
    elif "support" in ability.tags or "buff" in ability.tags:
        turn_actions[user]["skills"] += 1

    # Emit signal for relics to listen
    EventBus.turn_action_count_changed.emit(user, turn_actions[user])
```

**Implementation Example**:
```gdscript
class_name Nunchaku
extends Relic

var attack_counter: int = 0

func _on_activate() -> void:
    connect_event(EventBus.ability_used, _on_ability_used)

func _on_ability_used(user: Unit, ability: Ability, hit_units: Array) -> void:
    if user != owner:
        return

    # Check if it's an attack ability
    if "melee" in ability.tags or "ranged" in ability.tags:
        attack_counter += 1

        if attack_counter >= 10:
            attack_counter = 0
            owner.restore_action_points(1)

            if OS.is_debug_build():
                print("[Nunchaku] Triggered! +1 AP from 10 attacks")
```

---

#### **2.3 Turn Number Tracking** ⚠️ (LOW PRIORITY)

**Missing**: Track turn number within current combat
**Impact**: **~5 relics** use specific turn triggers

| StS Relic | Your Equivalent | What's Needed |
|-----------|----------------|---------------|
| **Horn Cleat** (Turn 2, +14 Block) | Turn 2, defense buff | Combat turn counter |
| **Captain's Wheel** (Turn 3, +18 Block) | Turn 3, defense buff | Combat turn counter |
| **Stone Calendar** (Turn 7, 52 AOE damage) | Turn 7, nuke | Combat turn counter |
| **Mercury Hourglass** (Start of turn, 3 AOE damage) | Start of turn, damage | EventBus.turn_started |
| **Incense Burner** (Every 6 turns, Intangible) | Every 6 turns, invulnerable | Combat turn counter |

**Recommended Addition**:
```gdscript
# In GameBoard.gd or TurnManager.gd
var combat_turn_counter: int = 0  # Resets each combat

signal combat_turn_advanced(turn_number: int)

func _on_round_completed(round_num: int) -> void:
    combat_turn_counter += 1
    EventBus.combat_turn_advanced.emit(combat_turn_counter)
```

---

#### **2.4 Thorns/Reflect Damage System** ⚠️ (MEDIUM PRIORITY)

**Missing**: Thorns status effect (attacker takes damage)
**Impact**: **2 relics** + interesting mechanic

| StS Relic | Your Equivalent | What's Needed |
|-----------|----------------|----------------|
| **Bronze Scales** (3 Thorns at combat start) | Reflect 3 damage | Thorns status effect |

**Recommended Addition**:
```gdscript
# New StatusEffect: ThornsEffect.gd
class_name ThornsEffect
extends StatusEffect

@export var reflect_damage: int = 3

func _on_activate() -> void:
    connect_event(EventBus.after_damage_applied, _on_damage_taken)

func _on_damage_taken(event: DamageEvent) -> void:
    if event.target != owner:
        return

    # Reflect damage back to attacker
    if event.source and event.source.is_alive():
        event.source.take_damage(reflect_damage)

        if OS.is_debug_build():
            print("[Thorns] %s reflects %d damage to %s" % [
                owner.unit_name, reflect_damage, event.source.unit_name
            ])
```

---

### ❌ **Category 3: REQUIRES MAJOR SYSTEMS** (30% - ~45 relics)

These need game systems you don't have (and may not want).

#### **3.1 Card/Deck System** ❌
**Missing**: Entire deck/draw/discard system
**Impact**: **~30 relics** tied to deck manipulation

**StS Relics Not Applicable**:
- Dead Branch (Exhaust → add card)
- Bag of Preparation (Draw extra cards)
- Gambling Chip (Discard/redraw at start)
- Ink Bottle (Every 10 cards, draw 1)
- Bottled relics (Start with specific card in hand)
- Question Card (Extra card choice)
- Nilry's Codex (Choose card to shuffle in)
- Prismatic Shard (Cards from any class)
- Enchiridion (Add random Power)
- Warped Tongs (Upgrade card in hand each turn)

**Why Not Applicable**: Your game uses abilities, not cards. No deck, no draw, no discard.

---

#### **3.2 Rest Site / Meta Progression** ❌
**Missing**: Rest sites, campfire, upgrades outside combat
**Impact**: **~10 relics** for meta progression

**StS Relics Not Applicable**:
- Regal Pillow (Extra rest healing)
- Dream Catcher (Add card at rest)
- Girya (Gain Strength at rest, max 3)
- Peace Pipe (Remove cards at rest)
- Shovel (Dig for relics at rest)
- Ancient Tea Set (Start next combat with +2 Energy)
- Eternal Feather (Heal based on deck size at rest)

**Why Not Applicable**: Your game is combat-focused without rest/campfire mechanics.

---

#### **3.3 Shop System** ❌
**Missing**: Merchant, gold economy, shop rooms
**Impact**: **~15 relics** for shop/gold

**StS Relics Not Applicable**:
- Maw Bank (Gain gold climbing floors, lose on shop visit)
- Membership Card (50% shop discount)
- The Courier (Shop never runs out, 20% discount)
- Ceramic Fish (+9 Gold when adding cards)
- Old Coin (+300 Gold)
- Golden Idol (+25% enemy gold)
- Smiling Mask (Card removal costs 50 Gold)
- Ssserpent Head (+50 Gold in ? rooms)

**Possible Adaptation**: If you add a shop/currency system later, these could work.

---

#### **3.4 Block System (Different from Damage Reduction)** ⚠️
**Missing**: Temporary shield that decays
**Impact**: **~8 relics** specifically about block

| StS Relic | Your Equivalent | Adaptation |
|-----------|----------------|------------|
| **Calipers** (Lose 15 Block/turn, not all) | Persistent defense buff | Use temp defense status |
| **Orichalcum** (If no Block, gain 6) | If no def buff, gain 6 | Conditional status |

**Why Different**: Block decays to 0 each turn; your system uses status effects. Can adapt but not 1:1.

**Possible Adaptation**:
- Map "Block" to temporary defense status effects
- "Gain Block" → Apply defense buff with duration=1
- "Lose Block" → Status expires at turn end

---

#### **3.5 Orb System (Defect-specific)** ❌
**Missing**: Orb slots, channeling, evoke
**Impact**: **~8 relics** for Defect class

**StS Relics Not Applicable**:
- Symbiotic Virus (Channel Dark Orb)
- Gold-Plated Cables (Rightmost orb triggers twice)
- Frozen Core (Channel Frost if empty slot)
- Inserter (+1 Orb slot every 2 turns)
- Nuclear Battery (Channel Plasma at start)
- Runic Capacitor (+3 Orb slots at start)
- Emotion Chip (If damaged, trigger all orbs)

**Why Not Applicable**: Orbs are a Defect-specific mechanic, not in your game.

---

#### **3.6 Stance System (Watcher-specific)** ❌
**Missing**: Calm/Wrath/Divinity stance system
**Impact**: **~5 relics** for Watcher class

**StS Relics Not Applicable**:
- Teardrop Locket (Start in Calm)
- Duality (+1 Temp Dex when playing Attack)
- Violet Lotus (+1 Energy when exiting Calm)

**Why Not Applicable**: Stances are Watcher-specific, not in your game.

---

## 🎯 Priority Recommendations

### **High Priority (Do First)**
1. ✅ **Add combat_started / combat_ended signals** (EventBus.gd)
   - Impact: Unlocks ~20 relics immediately
   - Effort: 30 minutes
   - Examples: Anchor, Vajra, Bronze Scales, Bag of Marbles

2. ⚠️ **Add Thorns status effect** (StatusEffects/ThornsEffect.gd)
   - Impact: Unlocks 2 relics + interesting defensive mechanic
   - Effort: 1 hour
   - Examples: Bronze Scales

3. ⚠️ **Add combat turn counter** (GameBoard.gd)
   - Impact: Unlocks ~5 relics with turn-specific triggers
   - Effort: 30 minutes
   - Examples: Horn Cleat, Captain's Wheel, Stone Calendar

### **Medium Priority (Optional)**
4. ⚠️ **Add turn action tracking** (TurnManager.gd)
   - Impact: Unlocks ~15 relics with "every X attacks" patterns
   - Effort: 2-3 hours
   - Examples: Nunchaku, Pen Nib, Kunai, Shuriken
   - Note: More complex, but enables cool combos

5. ⚠️ **Adapt Block → Defense Status** (StatusEffects/)
   - Impact: Unlocks ~8 relics
   - Effort: 2 hours
   - Examples: Orichalcum, Calipers
   - Note: Philosophical choice - is temporary defense different enough?

### **Low Priority (Nice to Have)**
6. ⚠️ **Add HP threshold relics** (Already partially supported)
   - Impact: ~5 relics
   - Effort: 1 hour (conditional modifiers)
   - Examples: Red Skull, Meat on the Bone

### **Not Recommended (Out of Scope)**
- ❌ Card/deck system - Fundamentally different game
- ❌ Rest site system - Not needed for combat-focused game
- ❌ Shop system - Could add later if monetization/progression needed
- ❌ Orb/Stance systems - Class-specific mechanics not in your game

---

## 📝 Implementation Checklist

### **Quick Wins (Can Do Today)** ✅
- [ ] Add `EventBus.combat_started` signal
- [ ] Add `EventBus.combat_ended` signal
- [ ] Add combat turn counter in GameBoard
- [ ] Create Vajra relic (Start with +1 Attack)
- [ ] Create Anchor relic (Start with defense buff)
- [ ] Create Bag of Marbles relic (Apply Vulnerable to all enemies)

### **Weekend Project** ⚠️
- [ ] Create ThornsEffect status effect
- [ ] Create Bronze Scales relic (3 Thorns at start)
- [ ] Add turn action tracking system
- [ ] Create Nunchaku relic (Every 10 attacks, +1 AP)
- [ ] Create Pen Nib relic (Every 10th attack, x2 damage)

### **Future Enhancements** 💡
- [ ] Add more HP-based relics (Red Skull, Meat on the Bone)
- [ ] Create "first hit per combat" tracking (Akabeko, Centennial Puzzle)
- [ ] Add temp stat system for Mutagenic Strength
- [ ] Consider Block → Defense Status adaptation

---

## 🎮 Example Implementations

### **Vajra (Ready Now)** ✅
```gdscript
class_name Vajra
extends Relic

func _on_activate() -> void:
    connect_event(EventBus.combat_started, _on_combat_started)

func _on_combat_started() -> void:
    add_flat_modifier(ModifierQuery.Type.ATTACK, 1.0)

    if OS.is_debug_build():
        print("[Vajra] %s gains +1 Attack" % owner.unit_name)
```

### **Gremlin Horn (Ready Now)** ✅
```gdscript
class_name GremlinHorn
extends Relic

func _on_activate() -> void:
    connect_event(EventBus.unit_died, _on_unit_died)

func _on_unit_died(unit: Unit, killer: Unit) -> void:
    if unit.team != owner.team and killer == owner:
        owner.restore_action_points(1)
        # TODO: Also draw 1 ability card when ability selection exists
```

### **Pen Nib (Needs Turn Tracking)** ⚠️
```gdscript
class_name PenNib
extends Relic

var attack_counter: int = 0
var next_attack_double: bool = false

func _on_activate() -> void:
    connect_event(EventBus.ability_used, _on_ability_used)
    connect_event(EventBus.before_damage_calculated, _on_before_damage)

func _on_ability_used(user: Unit, ability: Ability, hit_units: Array) -> void:
    if user != owner:
        return

    if "melee" in ability.tags or "ranged" in ability.tags:
        attack_counter += 1

        if attack_counter >= 10:
            attack_counter = 0
            next_attack_double = true
            # Show VFX indicator

func _on_before_damage(event: DamageEvent) -> void:
    if event.source != owner or not next_attack_double:
        return

    event.damage *= 2
    next_attack_double = false

    if OS.is_debug_build():
        print("[Pen Nib] DOUBLE DAMAGE! %d → %d" % [event.damage / 2, event.damage])
```

### **Anchor (Needs combat_started)** ⚠️
```gdscript
class_name Anchor
extends Relic

func _on_activate() -> void:
    connect_event(EventBus.combat_started, _on_combat_started)

func _on_combat_started() -> void:
    # Apply 10 Block equivalent (defense buff)
    var defense = preload("res://StatusEffects/DefenseBoost.tres").duplicate()
    defense.duration = 1  # Just for first turn
    defense.flat_defense = 10
    owner.add_status_effect(defense)
```

---

## 🔥 Hot Takes / Design Considerations

### **What Translates Well**:
- ✅ Stat modifiers (Strength/Dex → Attack/Defense)
- ✅ Status effects (Vulnerable, Weak, Poison)
- ✅ Damage modifiers (Damage dealt/taken)
- ✅ Healing modifiers (Already perfect)
- ✅ Combat start effects (Need signal only)
- ✅ Reactive effects (On damage, on death)

### **What Needs Adaptation**:
- ⚠️ Block system → Temporary defense status effects
- ⚠️ Card play → Ability use (similar but not 1:1)
- ⚠️ Energy → Action Points (you have this!)
- ⚠️ Turn-based triggers (Need turn counter)

### **What Doesn't Fit**:
- ❌ Deck manipulation (No deck)
- ❌ Card draw (No cards)
- ❌ Exhaust (No discard pile)
- ❌ Rest sites (No meta structure)
- ❌ Shop (No economy... yet)
- ❌ Class-specific mechanics (Orbs, Stances)

### **Philosophy Question**:
**Should you adapt everything?** No! StS is a deckbuilder; yours is a tactical RPG. Pick relics that:
1. Enhance tactical decisions (positioning, ability choice)
2. Create interesting build variety (crit builds, tank builds, etc.)
3. Feel natural in real-time(ish) tactical combat

Don't force StS mechanics just because they exist. Your game has unique strengths (positioning, ability combos, terrain) that StS doesn't - lean into those!

---

## 📊 Summary Table

| Category | Count | Status | Effort | Impact |
|----------|-------|--------|--------|--------|
| **Ready Now** | ~60 | ✅ | 0 hours | HIGH |
| **Need combat signals** | ~20 | ⚠️ | 0.5 hours | HIGH |
| **Need turn tracking** | ~15 | ⚠️ | 3 hours | MEDIUM |
| **Need block system** | ~8 | ⚠️ | 2 hours | LOW |
| **Not applicable** | ~45 | ❌ | N/A | N/A |

**Total Adaptable**: ~100 relics (65%)
**Immediately Ready**: ~60 relics (40%)

---

## 🎯 Next Steps

1. **Add missing signals** (30 minutes):
   - `combat_started`
   - `combat_ended`
   - `combat_turn_advanced`

2. **Create 5 example relics** (2 hours):
   - Vajra (stat modifier)
   - Anchor (combat start effect)
   - Gremlin Horn (reactive effect)
   - Tungsten Rod (damage reduction)
   - Magic Flower (healing boost)

3. **Decide on turn action tracking** (philosophical):
   - Do you want "every X attacks" patterns?
   - How important are combo relics (Kunai, Shuriken)?
   - Trade-off: Complexity vs. build variety

4. **Test integration** (1 hour):
   - Verify relics work with ModifierSystem
   - Check stacking (multiple relics)
   - Balance values for your game (StS values may be too strong/weak)

---

Your system is **already 40% compatible** with StS relics, which is impressive! With 30 minutes of signal additions, you can bump that to **60%**. The remaining 30% are tied to card-specific mechanics you don't need.

**Focus on what makes tactical RPGs great**: positioning bonuses, terrain effects, ability synergies, and reactive combat relics. Those are more interesting than direct StS ports anyway! 🎯
