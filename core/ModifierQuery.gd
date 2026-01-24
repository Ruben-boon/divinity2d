## Query types for the modifier system.
## Each query type represents a value that can be modified by relics/effects.
class_name ModifierQuery
extends RefCounted

enum Type {
	# ===== COMBAT =====
	DAMAGE,              ## Base damage dealt
	CRIT_CHANCE,         ## Critical hit chance (0-100)
	CRIT_MULTIPLIER,     ## Critical damage multiplier (default 1.5)
	ARMOR,               ## Physical damage reduction
	RESISTANCE,          ## Magical damage reduction

	# ===== ABILITIES =====
	ABILITY_COST,        ## Action point cost
	ABILITY_RANGE,       ## Targeting range (maximum)
	ABILITY_MIN_RANGE,   ## Minimum targeting range
	ABILITY_AOE_SIZE,    ## Area of effect radius
	ABILITY_COOLDOWN,    ## Cooldown turns

	# ===== STATS =====
	MAX_HP,              ## Maximum health
	ATTACK,              ## Base attack power
	DEFENSE,             ## Base defense
	SPEED,               ## Initiative/turn order
	MOVE_RANGE,          ## Movement distance

	# ===== RESOURCES =====
	ACTION_POINTS,       ## Current AP (rarely modified)
	AP_REGEN_PER_TURN,   ## AP restored each turn

	# ===== DAMAGE TYPES (for resistance/weakness) =====
	PHYSICAL_DAMAGE,     ## Physical damage dealt/taken
	MAGICAL_DAMAGE,      ## Magical damage dealt/taken
	FIRE_DAMAGE,         ## Fire damage dealt/taken
	ICE_DAMAGE,          ## Ice damage dealt/taken
	POISON_DAMAGE,       ## Poison damage dealt/taken
	LIGHTNING_DAMAGE,    ## Lightning damage dealt/taken

	# ===== HEALING & DEFENSE =====
	HEALING,             ## Healing amount (outgoing heals)
	DAMAGE_TAKEN,        ## Damage taken (incoming damage reduction)

	# ===== STATUS EFFECTS =====
	STATUS_EFFECT_DURATION,  ## Duration of applied status effects
}

## Returns a human-readable name for a query type.
static func get_query_name(query: Type) -> String:
	match query:
		Type.DAMAGE: return "Damage"
		Type.CRIT_CHANCE: return "Crit Chance"
		Type.CRIT_MULTIPLIER: return "Crit Multiplier"
		Type.ARMOR: return "Armor"
		Type.RESISTANCE: return "Resistance"
		Type.ABILITY_COST: return "Ability Cost"
		Type.ABILITY_RANGE: return "Ability Range"
		Type.ABILITY_MIN_RANGE: return "Min Range"
		Type.ABILITY_AOE_SIZE: return "AoE Size"
		Type.ABILITY_COOLDOWN: return "Cooldown"
		Type.MAX_HP: return "Max HP"
		Type.ATTACK: return "Attack"
		Type.DEFENSE: return "Defense"
		Type.SPEED: return "Speed"
		Type.MOVE_RANGE: return "Move Range"
		Type.ACTION_POINTS: return "Action Points"
		Type.AP_REGEN_PER_TURN: return "AP Regen"
		Type.PHYSICAL_DAMAGE: return "Physical Damage"
		Type.MAGICAL_DAMAGE: return "Magical Damage"
		Type.FIRE_DAMAGE: return "Fire Damage"
		Type.ICE_DAMAGE: return "Ice Damage"
		Type.POISON_DAMAGE: return "Poison Damage"
		Type.LIGHTNING_DAMAGE: return "Lightning Damage"
		Type.HEALING: return "Healing"
		Type.DAMAGE_TAKEN: return "Damage Taken"
		Type.STATUS_EFFECT_DURATION: return "Status Effect Duration"
		_: return "Unknown"
