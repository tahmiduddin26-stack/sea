--!strict
-- Derived numbers used by both sides: monster stats, enemy stats per depth, prices,
-- timers and fuse odds. Pure functions of Config + the values passed in.

local Config = require(script.Parent.Config)

local Stats = {}

export type MonsterStats = { hp: number, atk: number, interval: number }

-- Rarity of a species (its star count). The per-monster `stars` value is legacy and
-- ignored: stars always come from the species, like the reference game.
function Stats.stars(sp: string): number
	local def = Config.MONSTERS[sp]
	return if def then def.stars else 1
end

function Stats.variant(id: string?): any
	for _, v in Config.VARIANTS do
		if v.id == id then
			return v
		end
	end
	return Config.VARIANTS[1]
end

-- Stars to show on a monster: its species rarity (1-6, 6 = Divine). The very rare sixth-star fuse
-- bonus (x6) is shown as a separate sparkle badge, so it never looks like the Divine rarity.
function Stats.shownStars(sp: string, _sixth: boolean?): number
	return Stats.stars(sp)
end

-- Divine species (Config.MONSTERS[..].divine): Abyss Rod only, fuse only with their own species
function Stats.isDivine(sp: string?): boolean
	local def = sp and Config.MONSTERS[sp]
	return def ~= nil and def.divine == true
end

-- The highest level this species can ever reach
function Stats.maxLevel(sp: string?): number
	local def = sp and Config.MONSTERS[sp]
	return if def and def.maxLevel then def.maxLevel else Config.MAX_LEVEL
end

-- The highest level this species can be fused up to right now: Divine monsters ignore the boss cap
function Stats.capFor(sp: string?, bestDepth: number): number
	if Stats.isDivine(sp) then
		return Stats.maxLevel(sp)
	end
	return Stats.levelCap(bestDepth)
end

-- Monsters can fuse together only if their keys match: normal monsters need the same level; a
-- Divine monster fuses only with its own species, at ANY level (so two catches are never stuck)
function Stats.fuseKey(sp: string?, lvl: number): string
	return if Stats.isDivine(sp) then sp :: string else "L" .. lvl
end

-- The level a fuse makes: one above the highest monster going in (normal fuses are all one level)
function Stats.fuseLevel(levels: { number }): number
	local top = 1
	for _, l in levels do
		top = math.max(top, l)
	end
	return top + 1
end

function Stats.abilityHits(power: string?): number
	return if power == "Kraken" then 2 else Config.ABILITY_HITS
end

function Stats.attackDps(atk: number, interval: number, power: string?): number
	return atk / interval * (1 + (Config.ABILITY_MULT - 1) / Stats.abilityHits(power))
end

function Stats.monster(sp: string, lvl: number, _stars: number?, variant: string?, sixth: boolean?, profile: any?): MonsterStats
	local def = Config.MONSTERS[sp]
	local role = Config.ROLES[def and def.role or "balanced"]
	local grow = Config.LEVEL_STAT_GROWTH ^ (lvl - 1)
	local star = Config.STAR_MULT[math.clamp(Stats.stars(sp), 1, #Config.STAR_MULT)] * (def and def.power or 1) * Stats.variant(variant).mult * (if sixth then Config.SIXTH_STAR_MULT else 1)
	local k = Config.NUMBER_SCALE -- inflation, matched in Stats.enemy
	local interval = Config.BASE_ATTACK_INTERVAL / role.rate
	local hp = math.floor(Config.BASE_HP * role.hp * grow * star * k)
	local atk = math.max(1, math.floor(Config.BASE_ATK * role.atk * grow * star * k))
	local fusion = profile and profile.fusion
	if fusion then
		hp = math.max(hp, fusion.hp)
		atk = math.max(atk, math.ceil(fusion.dps * interval))
	end
	local power = profile and profile.power
	if power == "Fierce" then
		atk = math.floor(atk * 1.3)
	elseif power == "Tough" then
		hp = math.floor(hp * 1.4)
	elseif power == "Swift" then
		interval /= 1.3
	elseif power == "Titan" then
		atk = math.floor(atk * 1.6)
		hp = math.floor(hp * 1.6)
	end
	return { hp = hp, atk = atk, interval = interval }
end

-- How big a monster of this level looks, as a multiplier on its species size: it grows a little with every
-- level (so every fuse makes it slightly bigger) up to Config.SIZE_MAX_BONUS (+25%) at MAX_LEVEL.
function Stats.sizeMult(lvl: number): number
	local t = math.clamp((lvl - 1) / math.max(1, Config.MAX_LEVEL - 1), 0, 1)
	return 1 + Config.SIZE_MAX_BONUS * t
end

-- One number for "how strong is this team" (shown as Team Power)
function Stats.power(sp: string, lvl: number, stars: number?, variant: string?, sixth: boolean?, profile: any?): number
	local s = Stats.monster(sp, lvl, stars, variant, sixth, profile)
	return math.floor(s.hp * 0.2 + Stats.attackDps(s.atk, s.interval, profile and profile.power) * 8)
end

-- Damage per second of a monster on its own (what the damage sticker and the hatch card show)
function Stats.dps(sp: string, lvl: number, stars: number?, variant: string?, sixth: boolean?, profile: any?): number
	local s = Stats.monster(sp, lvl, stars, variant, sixth, profile)
	return Stats.attackDps(s.atk, s.interval, profile and profile.power)
end

function Stats.fusionFloor(parents: { any }): { hp: number, dps: number }
	local hp, regularDps, sustainedDps = 0, 0, 0
	for _, parent in parents do
		local s = Stats.monster(parent.sp, parent.lvl, parent.stars, parent.v, parent.x6, parent)
		hp += s.hp
		regularDps += s.atk / s.interval
		sustainedDps += Stats.attackDps(s.atk, s.interval, parent.power)
	end
	-- Powers aren't copied to the child. Account for a parent's extra ability hits in the floor.
	return { hp = hp, dps = math.max(regularDps, sustainedDps / Stats.attackDps(1, 1, nil)) }
end

function Stats.stageOf(depth: number): number
	return (depth - 1) // Config.STAGE_LENGTH + 1
end

function Stats.stageInfo(depth: number)
	local stage = Stats.stageOf(depth)
	return Config.STAGES[(stage - 1) % #Config.STAGES + 1]
end

function Stats.waveKind(depth: number): string
	local inStage = (depth - 1) % Config.STAGE_LENGTH + 1
	if depth == Config.FINAL_DEPTH then
		return "final"
	elseif inStage == Config.STAGE_LENGTH then
		return "boss"
	elseif inStage == Config.MINIBOSS_AT then
		return "miniboss"
	end
	return "mob"
end

-- Cumulative enemy growth up to `stage`. Each stage change multiplies by a step that rises
-- from ENEMY_HP_STEP_FIRST to ENEMY_HP_STEP_LAST (x ratio), so early stages stay easy and the
-- climb gets steadily longer. Stage 1 = 1.
function Stats.stageScale(stage: number, ratio: number): number
	local scale = 1
	local changes = math.max(2, Config.STAGE_COUNT - 1) -- stage changes from stage 2 to the last stage
	for k = 1, stage - 1 do
		local t = math.clamp((k - 1) / (changes - 1), 0, 1)
		local step = Config.ENEMY_HP_STEP_FIRST + (Config.ENEMY_HP_STEP_LAST - Config.ENEMY_HP_STEP_FIRST) * t
		scale *= step * ratio
	end
	return scale
end

export type EnemyStats ={ id: string, hp: number, atk: number, interval: number, kind: string, scale: number }

-- Which enemy appears at a depth, and its stats. `pick` (0..1) chooses the mob.
function Stats.enemy(depth: number, pick: number): EnemyStats
	local stage = Stats.stageOf(depth)
	local info = Stats.stageInfo(depth)
	local kind = Stats.waveKind(depth)
	local inStage = (depth - 1) % Config.STAGE_LENGTH
	local hp = Config.ENEMY_BASE_HP * Stats.stageScale(stage, 1) * (1 + Config.ENEMY_HP_PER_DEPTH * inStage)
	local atk = Config.ENEMY_BASE_ATK * Stats.stageScale(stage, Config.ENEMY_ATK_STEP_RATIO) * (1 + Config.ENEMY_ATK_PER_DEPTH * inStage)
	local id: string
	local scale = 1
	if kind == "final" then
		id = Config.FINAL_BOSS
		hp *= Config.BOSS_HP_MULT
		atk *= Config.BOSS_ATK_MULT * Config.FINAL_ATK_EXTRA
	elseif kind == "boss" then
		id = info.boss
		hp *= Config.BOSS_HP_MULT
		atk *= Config.BOSS_ATK_MULT
	elseif kind == "miniboss" then
		-- the stage's mini-boss mob, in its dressed-up mini-boss form when it has one
		local base = Config.ENEMIES[info.miniboss]
		id = if base and base.mini then base.mini else info.miniboss
		hp *= Config.MINIBOSS_HP_MULT
		atk *= Config.MINIBOSS_ATK_MULT
		scale = 1.7
	else
		id = info.mobs[math.clamp(math.floor(pick * #info.mobs) + 1, 1, #info.mobs)]
	end
	local def = Config.ENEMIES[id]
	-- the same inflation as the monsters (Stats.monster), so the fight itself is unchanged
	hp *= Config.NUMBER_SCALE
	atk *= Config.NUMBER_SCALE
	return {
		id = id,
		hp = math.max(1, math.floor(hp)),
		atk = math.max(1, math.floor(atk)),
		interval = Config.ENEMY_ATTACK_INTERVAL,
		kind = kind,
		scale = (def and def.scale or 1) * scale,
	}
end

-- Bigger teams (Config.BIG_TEAM): enemies per normal wave, and the HP multiplier for single bosses
function Stats.waveSize(fighters: number): number
	local B = Config.BIG_TEAM
	return Config.WAVE_SIZE + math.floor(math.max(0, fighters - B.from) * B.wavePerFighter)
end

function Stats.bossHpMult(fighters: number): number
	local B = Config.BIG_TEAM
	return 1 + math.max(0, fighters - B.from) * B.bossHpPerFighter
end

-- Seconds to beat the boss at a depth (longer in the late stages, Config.BOSS_TIME_PER_STAGE)
function Stats.bossTime(depth: number): number
	return Config.BOSS_TIME + math.max(0, Stats.stageOf(depth) - 10) * Config.BOSS_TIME_PER_STAGE
end

function Stats.killCoins(depth: number, kind: string): number
	local stage = Stats.stageOf(depth)
	local c = (Config.COINS_BASE + Config.COINS_PER_DEPTH * depth) * (Config.COINS_STAGE_MULT ^ (stage - 1))
	if kind == "boss" or kind == "final" then
		c += Config.BOSS_COIN_BONUS * (Config.COINS_STAGE_MULT ^ (stage - 1)) * stage
	elseif kind == "miniboss" then
		c *= 3
	end
	return math.floor(c)
end

-- Element multiplier of attacker element(s) vs defender element
function Stats.elementMult(attacker: { string }, defender: string): number
	local best = 1
	for _, e in attacker do
		local info = Config.ELEMENTS[e]
		if info and info.beats == defender then
			best = math.max(best, Config.SUPER_MULT)
		end
	end
	if best == 1 then
		local d = Config.ELEMENTS[defender]
		for _, e in attacker do
			if d and d.beats == e and #attacker == 1 then
				return Config.WEAK_MULT
			end
		end
	end
	return best
end

function Stats.eggPrice(sp: string, lvl: number, _stars: number?, jitter: number): number
	local def = Config.MONSTERS[sp]
	local el = def and def.elements[1] or "Tide"
	local p = Config.EGG_PRICE_BASE * (Config.EGG_PRICE_LEVEL_GROWTH ^ (lvl - 1)) * Config.EGG_PRICE_STAR[Stats.stars(sp)] * (Config.EGG_PRICE_ELEMENT[el] or 1)
	p *= 1 + (jitter * 2 - 1) * Config.EGG_PRICE_JITTER
	if p > 1000 then
		return math.floor(p / 50) * 50
	end
	return math.floor(p / 10) * 10
end

-- Timers grow with level AND rarity (stars): higher levels and rarer eggs take far longer
local function starMult(stars: number?): number
	return Config.TIMER_STAR_MULT[math.clamp(stars or 1, 1, #Config.TIMER_STAR_MULT)]
end

-- Shipwright tiers (Config.SHIP_TIERS). Tier N unlocks after clearing stage 2N - 2 and costs about
-- Config.SHIPWRIGHT.minutes of battling at the stage 2N, so the price tracks your income all game.
function Stats.shipTierStage(tier: number): number
	return 2 * tier
end

-- the best depth that unlocks a tier (its stage's predecessor cleared)
function Stats.shipTierDepth(tier: number): number
	return (Stats.shipTierStage(tier) - 2) * Config.STAGE_LENGTH
end

function Stats.shipTierPrice(tier: number): number
	local stage = Stats.shipTierStage(tier)
	local depth = (stage - 1) * Config.STAGE_LENGTH + Config.MINIBOSS_AT
	local perKill = (Config.COINS_BASE + Config.COINS_PER_DEPTH * depth) * Config.COINS_STAGE_MULT ^ (stage - 1)
	return math.floor(perKill * 10 * Config.SHIPWRIGHT.minutes / 50) * 50
end

-- How long a monster of this level sleeps after fainting: 20 s at Lv1 up to 3 min at the top level
function Stats.restSeconds(lvl: number): number
	local t = math.clamp((lvl - 1) / math.max(1, Config.MAX_LEVEL - 1), 0, 1)
	return math.floor(Config.REST_MIN_SECONDS + (Config.REST_MAX_SECONDS - Config.REST_MIN_SECONDS) * t + 0.5)
end

-- Coins from a Robux coin pack (Config.COIN_PACK_MINUTES of battle income at your best depth,
-- with a floor). The shop card shows this same number, so it is what the purchase pays.
function Stats.coinPack(name: string, bestDepth: number): number
	local minutes = Config.COIN_PACK_MINUTES[name] or 0
	local coins = math.floor(Stats.coinsPerMinute(bestDepth) * minutes)
	return math.max(coins, if name == "CoinsSmall" then 5000 * Config.COIN_SCALE else 25000 * Config.COIN_SCALE)
end

-- What a harbour mini game pays for a run of this quality (0..1): `minutes` of battle income at your best depth
function Stats.miniGameCoins(game: string, bestDepth: number, quality: number): number
	local g = Config.MINIGAMES[game]
	return if g then math.floor(Stats.coinsPerMinute(bestDepth) * g.minutes * quality) else 0
end

-- Ship upgrades (Config.SHIP_STAGES): the price of reaching `stage`
function Stats.shipStagePrice(stage: number): number
	local s = Config.SHIP_STAGES[stage]
	if not s then
		return 0
	end
	if s.coins then
		return s.coins
	end
	return math.floor(Stats.coinsPerMinute(s.depth or 0) * (s.minutes or 5) / 50) * 50
end

-- What stops this player from buying the next stage: nil = ready (coins aside), else a short reason
function Stats.shipStageBlock(stage: number, bestDepth: number, fuses: number): string?
	local s = Config.SHIP_STAGES[stage]
	if not s then
		return "Your ship is a Flagship!"
	end
	if bestDepth < (s.depth or 0) then
		return "Reach Depth " .. s.depth
	end
	if fuses < (s.fuses or 0) then
		return "Fuse " .. (s.fuses - fuses) .. " more times"
	end
	return nil
end

-- Floor 3 costs Config.FLOOR3.minutes of battle income at the stage it unlocks
function Stats.floor3Price(): number
	return math.floor(Stats.coinsPerMinute(Config.FLOOR3.depth) * Config.FLOOR3.minutes / 50) * 50
end

-- What a hatched monster sells for: half an egg's price, but never more than SELL_CAP_KILLS kills'
-- worth of coins at your best depth (so selling one rare monster can't beat fighting). Pass the
-- player's best depth; without it there is no cap.
function Stats.sellPrice(sp: string, lvl: number, variant: string?, bestDepth: number?): number
	local v = if variant == "Rainbow" then 6 elseif variant == "Golden" then 2.5 else 1
	local price = Stats.eggPrice(sp, lvl, Stats.stars(sp), 0.5) * v * Config.SELL_RATIO
	if bestDepth then
		price = math.min(price, Stats.killCoins(math.max(5, bestDepth), "mob") * Config.SELL_CAP_KILLS)
	end
	return math.max(1, math.floor(price))
end

-- The shortest an egg / fuse timer can be for a player who has played `playSeconds` so far: it stays
-- at HATCH_CURVE.min for the whole fast start, then rises smoothly to TIMER_FLOOR_SECONDS.
function Stats.timerFloor(playSeconds: number?): number
	local t = math.clamp(((playSeconds or 0) - Config.TIMER_FAST_MINUTES * 60) / (Config.TIMER_RAMP_MINUTES * 60), 0, 1)
	return Config.HATCH_CURVE.min + (Config.TIMER_FLOOR_SECONDS - Config.HATCH_CURVE.min) * t
end

-- floor: the player's current Stats.timerFloor (omit it for the plain curve)
function Stats.hatchSeconds(lvl: number, stars: number?, floor: number?): number
	local c = Config.HATCH_CURVE
	return math.min(Config.TIMER_MAX_SECONDS, math.floor(math.max(floor or c.min, c.a * lvl ^ c.p) * starMult(stars)))
end

-- A fuse's rarity is the rarer parent's stars (so the client can show the time up front)
-- (lvl = the parents' level; the fuse makes lvl + 1)
function Stats.fuseSeconds(_lvl: number, _stars: number?, _floor: number?): number
	-- fusing is instant: just long enough for the swoop and hearts to play (Config.FUSE_SECONDS)
	return Config.FUSE_SECONDS
end

-- Highest level a monster can be fused up to: 3 + the stages you have cleared (bosses beaten)
-- How many monsters of level `lvl` a fuse takes: Lv1 and Lv2 need 2, then it's the level itself
-- (Lv3 needs 3, Lv4 needs 4, Lv5 needs 5 -> one Lv6, and so on). Divine monsters always need 2.
function Stats.fuseNeeded(lvl: number, sp: string?): number
	if Stats.isDivine(sp) then
		return 2
	end
	return math.clamp(lvl, 2, Config.FUSE_NEEDED_MAX)
end

function Stats.levelCap(bestDepth: number): number
	return math.min(Config.MAX_LEVEL, Config.LEVEL_CAP_BASE + bestDepth // Config.STAGE_LENGTH)
end

-- Tide Rebirth: the best depth needed for the next rebirth, given how many you have done (nil = all done)
function Stats.rebirthDepth(done: number): number?
	local R = Config.REBIRTH
	if done >= R.max then
		return nil
	end
	return math.min(Config.FINAL_DEPTH, R.firstDepth + done * R.perRebirth)
end

-- the permanent battle-coin bonus from Tide Marks (0.4 = +40%)
function Stats.rebirthBonus(done: number): number
	return done * Config.REBIRTH.coinBonus
end

function Stats.skipPearls(secondsLeft: number): number
	return math.max(1, math.ceil(secondsLeft / 60 * Config.SKIP_PEARLS_PER_MINUTE))
end

-- Price of the n-th extra nest (owned = how many nests you have now)
-- THE price rule: a coin sink costs about `minutes` of battle income at the stage a player is
-- expected to be at when they reach it. Income grows with the stage (Config.COINS_STAGE_MULT),
-- so every price keeps pace with it instead of becoming pocket change (a fixed 30K price is
-- 6 minutes of income at stage 3 but 0.01 minutes at stage 12). Rounded to 2 significant digits.
function Stats.stagePrice(stage: number, minutes: number): number
	local depth = (stage - 1) * Config.STAGE_LENGTH + Config.MINIBOSS_AT
	local perKill = (Config.COINS_BASE + Config.COINS_PER_DEPTH * depth) * Config.COINS_STAGE_MULT ^ (stage - 1)
	local n = perKill * 14 * minutes -- 14 kills a minute, as Stats.coinsPerMinute assumes
	local unit = 10 ^ (math.floor(math.log10(math.max(n, 10))) - 1)
	return math.max(Config.NEST_BASE_PRICE, math.floor(n / unit + 0.5) * unit)
end

-- nest N costs about Config.NEST_MINUTES of income at stage N+1
function Stats.nestPrice(owned: number): number
	local extra = math.max(0, owned - Config.START_NESTS)
	return Stats.stagePrice(1 + extra, Config.NEST_MINUTES)
end

-- Ship Workshop fittings: level L is priced for stage 1 + L * stageStep
function Stats.fittingPrice(id: string, level: number): number
	local def = Config.FITTINGS[id]
	return Stats.stagePrice(1 + level * def.stageStep, def.minutes)
end

function Stats.upgradePrice(id: string, level: number): number?
	local u = Config.UPGRADES[id]
	if not u then
		return nil
	end
	if u.prices then
		return u.prices[level + 1]
	end
	if level >= u.max then
		return nil
	end
	if u.minutes then
		return Stats.stagePrice(1 + level * (u.stageStep or 2), u.minutes)
	end
	return math.floor(u.base * u.growth ^ level / 100) * 100
end

-- Hybrid species for a pair of elements (nil if the pair is the same element)
function Stats.hybridOf(a: string, b: string): string?
	if a == b then
		return nil
	end
	for _, id in Config.MONSTER_ORDER do
		local def = Config.MONSTERS[id]
		if not def.secret and #def.elements == 2 then
			local e1, e2 = def.elements[1], def.elements[2]
			if (e1 == a and e2 == b) or (e1 == b and e2 == a) then
				return id
			end
		end
	end
	return nil
end

export type Outcome = { sp: string, chance: number }

-- The next species up an element's line (nil past 3 stars)
function Stats.tierUp(element: string, stars: number): string?
	local line = Config.TIER_OF[element]
	return line and line[stars + 1] or nil
end

-- Possible fuse results of two species at a level, with chances that add up to 1.
-- Simple rules a kid can learn from the odds row:
--   same element      -> chance to climb that element's line (1* -> 2* -> 3*)
--   different elements -> mostly their 2* hybrid, small chance to climb either line
--   Lv5+ with an Epic  -> tiny chance of a Legendary
-- luckMult (Fuse Luck) boosts every "better" outcome.
function Stats.fuseOutcomes(spA: string, spB: string, lvl: number, luckMult: number): { Outcome }
	local out: { Outcome } = {}
	local function add(sp: string?, chance: number)
		if not sp or chance <= 0 then
			return
		end
		for _, o in out do
			if o.sp == sp then
				o.chance += chance
				return
			end
		end
		table.insert(out, { sp = sp, chance = chance })
	end
	local a, b = Config.MONSTERS[spA], Config.MONSTERS[spB]
	-- Divine: two of the same species always make its evolution, or (no evolution left) itself
	if a.divine or b.divine then
		return { { sp = if spA == spB then (a.evolvesTo or spA) else spA, chance = 1 } }
	end
	local ea, eb = a.elements[1], b.elements[1]
	local top = math.max(a.stars, b.stars)
	local good = 0 -- total weight given to upgrades
	local function try(sp: string?, c: number)
		if sp then
			add(sp, c)
			good += c
		end
	end
	-- two Legendaries+ at a high level: a whisper of a Mythic
	if top >= 4 and lvl + 1 >= 8 then
		try(Config.MYTHIC_OF[ea], math.min(0.1, 0.015 * luckMult))
	end
	-- mixed Epics at Lv5+: the hybrid Legendaries
	if top >= 3 and ea ~= eb and lvl + 1 >= Config.FUSE_SECRET_MIN_LEVEL then
		local legend = if ea == "Abyss" or eb == "Abyss" or ea == "Storm" or eb == "Storm" then "Leviathan" else "PearlDragon"
		try(legend, math.min(0.25, 0.04 * luckMult))
	end
	-- the same 2* hybrid twice: its 3* evolution
	if spA == spB and Config.HYBRID_UP[spA] then
		try(Config.HYBRID_UP[spA], math.min(0.7, 0.35 * luckMult))
	end
	if ea == eb then
		local up = Stats.tierUp(ea, top)
		local base = if top <= 2 then 0.3 elseif top == 3 then 0.12 else 0
		try(up, math.min(0.7, base * luckMult))
	else
		local hybrid = Stats.hybridOf(ea, eb)
		if hybrid and top <= 2 then
			local c = math.min(0.75, 0.55 * math.sqrt(luckMult))
			add(hybrid, c)
			good += c
		end
		for _, e in { ea, eb } do
			local up = Stats.tierUp(e, top)
			local c = if up then math.min(0.2, 0.06 * luckMult) else 0
			add(up, c)
			good += c
		end
	end
	local rest = math.max(0, 1 - good)
	add(spA, rest / 2)
	add(spB, rest / 2)
	table.sort(out, function(x, y)
		return x.chance > y.chance
	end)
	return out
end

-- How hard a species hits at a level, before its finish (Golden / Rainbow) and sixth star
local function speciesDps(sp: string, lvl: number): number
	return Stats.dps(sp, lvl)
end

-- The fuse odds for EVERY monster going in (a Lv3+ fuse eats 3-4), so the result is never weaker
-- than what went in:
--   * the odds come from the two strongest species picked (not just the first two),
--   * when nothing upgrades, the child keeps the STRONGER parent's species (not a 50/50),
--   * any result that would hit softer at the new level than the strongest monster fed in hits now
--     becomes that strongest species instead.
-- The child also keeps the best finish and a sixth star from any of them (FarmService.fuse), so its
-- damage is always above every monster it was made from. Client odds rows use this too.
function Stats.fuseOdds(species: { string }, lvl: number, luckMult: number): { Outcome }
	local sorted = table.clone(species)
	table.sort(sorted, function(x, y)
		return speciesDps(x, lvl) > speciesDps(y, lvl)
	end)
	local top = sorted[1]
	local second = sorted[2] or top
	local raw = Stats.fuseOutcomes(top, second, lvl, luckMult)
	local floor = speciesDps(top, lvl)
	local out: { Outcome } = {}
	local function add(sp: string, chance: number)
		for _, o in out do
			if o.sp == sp then
				o.chance += chance
				return
			end
		end
		table.insert(out, { sp = sp, chance = chance })
	end
	for _, o in raw do
		local sp = o.sp
		if sp == second and second ~= top then
			sp = top -- no upgrade: keep the stronger parent
		elseif speciesDps(sp, lvl + 1) < floor then
			sp = top -- would hit softer than the strongest monster fed in
		end
		add(sp, o.chance)
	end
	-- with a lot of luck the upgrade chances can add up to more than 100%: scale them back so the
	-- odds shown are true and every outcome keeps its share of the roll
	local total = 0
	for _, o in out do
		total += o.chance
	end
	if total > 1 then
		for _, o in out do
			o.chance /= total
		end
	end
	table.sort(out, function(x, y)
		return x.chance > y.chance
	end)
	return out
end


-- Coins per minute a run around this depth earns (coin packs + offline use it)
function Stats.coinsPerMinute(bestDepth: number): number
	local d = math.max(5, bestDepth)
	return Stats.killCoins(d, "mob") * 14
end

-- Coins to shave Config.ROD_SKIP.seconds off a rod's cooldown
function Stats.rodSkipPrice(bestDepth: number): number
	local R = Config.ROD_SKIP
	return math.max(R.minPrice, math.floor(Stats.coinsPerMinute(bestDepth) * R.incomeShare))
end

---------------------------------------------------------------------------
-- The redo: net cannon, seas and ranks (Config.REDO). Shared so the HUD shows the same numbers
-- the server uses.
---------------------------------------------------------------------------

-- The furthest sea this rank can net in
function Stats.rankCap(rank: number?): number
	local R = Config.RANK
	return math.clamp(R.firstCap + R.step * ((rank or 1) - 1), 1, #Config.SEAS)
end

-- The top rank (its cap is the last sea)
function Stats.rankMax(): number
	local R = Config.RANK
	return 1 + math.ceil((#Config.SEAS - R.firstCap) / R.step)
end

-- Coins to go from this rank to the next
function Stats.rankCost(rank: number): number
	local R = Config.RANK
	return Stats.stagePrice(1 + (rank - 1) * R.stagePerRank, R.minutes)
end

-- Best depth needed to go from this rank to the next
function Stats.rankNeedDepth(rank: number): number
	return math.max(0, rank - 1) * Config.RANK.depthPerRank
end

-- Why this rank can't rank up yet ("max", "depth", "coins") or nil when it can
function Stats.rankBlock(rank: number, bestDepth: number, coins: number): string?
	if rank >= Stats.rankMax() then
		return "max"
	elseif bestDepth < Stats.rankNeedDepth(rank) then
		return "depth"
	elseif coins < Stats.rankCost(rank) then
		return "coins"
	end
	return nil
end

function Stats.rankTitle(rank: number?): string
	return Config.RANK_TITLES[math.clamp(rank or 1, 1, #Config.RANK_TITLES)]
end

-- Price of a cannon upgrade's next level (nil = maxed)
function Stats.cannonPrice(id: string, level: number): number?
	local u = Config.CANNON_UPGRADES[id]
	if not u or level >= u.max then
		return nil
	end
	return Stats.stagePrice(1 + level * u.stageStep, u.minutes)
end

local function cannonLevel(cannon: any?, id: string): number
	return if cannon then cannon[id] or 0 else 0
end

-- Seconds between shots
function Stats.reloadSeconds(cannon: any?): number
	return Config.CANNON.reload * (1 - Config.CANNON_UPGRADES.Reload.per) ^ cannonLevel(cannon, "Reload")
end

-- Net hit radius in studs
function Stats.netRadius(cannon: any?): number
	return Config.CANNON.netRadius * (1 + Config.CANNON_UPGRADES.NetSize.per * cannonLevel(cannon, "NetSize"))
end

-- Star luck multiplier from Net Luck (multiplies the 2-star-and-up weights)
function Stats.netLuck(cannon: any?): number
	return 1 + Config.CANNON_UPGRADES.Luck.per * cannonLevel(cannon, "Luck")
end

-- Golden / Rainbow chance multiplier from Golden Net
function Stats.goldenMult(cannon: any?): number
	return 1 + Config.CANNON_UPGRADES.Golden.per * cannonLevel(cannon, "Golden")
end

-- Which bow cannon look you have (1..5, Config.CANNON.tiers): from your total upgrade levels
function Stats.cannonTier(cannon: any?): number
	local total = 0
	for _, k in Config.CANNON_UPGRADE_ORDER do
		total += cannonLevel(cannon, k)
	end
	local tier = 1
	for i, t in Config.CANNON.tiers do
		if total >= t.from then
			tier = i
		end
	end
	return tier
end

-- Distance from the bow line where sea i starts and ends
function Stats.seaSpan(i: number): (number, number)
	local L = Config.LANE
	local a = L.start + (i - 1) * L.seaLength
	return a, a + L.seaLength
end

-- Which sea a distance from the bow line falls in (0 = short of sea 1, #SEAS + 1 = past the last)
function Stats.seaAt(dist: number): number
	local L = Config.LANE
	if dist < L.start then
		return 0
	end
	return math.min(#Config.SEAS + 1, 1 + math.floor((dist - L.start) / L.seaLength))
end

-- The furthest a cannon of this rank can shoot (end of its last sea)
function Stats.cannonRange(rank: number?): number
	local _, b = Stats.seaSpan(Stats.rankCap(rank))
	return b
end

-- Star weights (1..4 stars) for a leaper in sea i, before luck
function Stats.seaStarWeights(i: number): { number }
	local n = #Config.SEAS
	local t = if n > 1 then (math.clamp(i, 1, n) - 1) / (n - 1) else 0
	local out = {}
	for k, near in Config.SEA_STARS_NEAR do
		out[k] = near + (Config.SEA_STARS_FAR[k] - near) * t
	end
	return out
end

-- Star weights with luck applied: luck multiplies every weight past 1 star
function Stats.luckyStarWeights(i: number, luck: number): { number }
	local w = Stats.seaStarWeights(i)
	for k = 2, #w do
		w[k] *= luck
	end
	return w
end

return Stats
