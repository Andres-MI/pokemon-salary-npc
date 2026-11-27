class_name DamageCalc
extends RefCounted
## Formula de dano (puro). Cada multiplicacion se trunca (floor).


static func compute(ctx: DamageContext, rng: RandomNumberGenerator) -> DamageResult:
	var res := DamageResult.new()
	var cfg: Dictionary = ctx.cfg
	res.effectiveness = ctx.db.type_multiplier(ctx.move_type, ctx.target_types)
	if res.effectiveness <= 0.0:
		res.damage = 0
		return res
	if ctx.fixed_damage != null:
		if ctx.fixed_damage is String:  # "level"
			res.damage = ctx.level
		else:
			res.damage = int(ctx.fixed_damage)
		return res

	res.crit = _roll_crit(ctx, rng)
	var atk_stage: int = ctx.attack_stage
	var def_stage: int = ctx.defense_stage
	if res.crit:
		atk_stage = maxi(atk_stage, 0)
		def_stage = mini(def_stage, 0)
	var a: int = int(floor(ctx.attack * StatCalc.stage_multiplier(atk_stage, cfg)))
	var d: int = maxi(1, int(floor(ctx.defense * StatCalc.stage_multiplier(def_stage, cfg))))

	var base: int = ((2 * ctx.level / 5 + 2) * ctx.power * a / d) / 50 + 2
	var dmg: int = base
	if res.crit:
		dmg = int(floor(dmg * float(cfg.get("crit_mult", 1.5))))
	var roll: float = ctx.fixed_roll
	if roll < 0.0:
		roll = rng.randf_range(float(cfg.get("roll_min", 0.85)), 1.0)
	dmg = int(floor(dmg * roll))
	if not ctx.no_stab and ctx.user_types.has(String(ctx.move_type)):
		dmg = int(floor(dmg * float(cfg.get("stab", 1.5))))
	dmg = int(floor(dmg * res.effectiveness))
	if ctx.burned and ctx.category == &"physical":
		dmg = int(floor(dmg * float(cfg.get("burn_physical_mult", 0.5))))
	res.damage = maxi(1, dmg)
	return res


static func _roll_crit(ctx: DamageContext, rng: RandomNumberGenerator) -> bool:
	if ctx.no_crit or ctx.crit_override == 0:
		return false
	if ctx.crit_override == 1:
		return true
	var probs: Array = ctx.cfg.get("crit_stage_probs", [0.0416667, 0.125, 0.5, 1.0])
	var idx: int = clampi(ctx.crit_ratio, 1, probs.size()) - 1
	return rng.randf() < float(probs[idx])
