class_name DamageContext
extends RefCounted
## Entrada de DamageCalc.

var db: GameData
var cfg: Dictionary = {}
var level: int = 1
var power: int = 0
var move_type: StringName = &""
var category: StringName = &"physical"  # physical | special
var attack: int = 1  # stat base (sin etapas)
var defense: int = 1
var attack_stage: int = 0
var defense_stage: int = 0
var user_types: Array = []
var target_types: Array = []
var crit_ratio: int = 1
var burned: bool = false
var fixed_damage: Variant = null  # int o "level"
var no_crit: bool = false
var crit_override: int = -1  # -1 al azar, 0 nunca, 1 siempre
var fixed_roll: float = -1.0  # >= 0 fija el factor aleatorio (tests/IA)
var no_stab: bool = false
