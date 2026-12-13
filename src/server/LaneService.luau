--!strict
-- The redo's catching (docs/REDO_PLAN.md): monsters leap out of the shared LANE in front of the six
-- ships and anyone can net them from their bow cannon.
--   * Leaps are rolled here (species and stars from the sea's odds, luck-neutral, so everyone sees
--     the same monster) and sent to every client as records (shared/Lane), which they animate.
--   * NetFire: a player fires at a leap (or at open water). The server leads the leap from its own
--     clock (Lane.intercept); if the net meets it in the air and within the player's rank range, it
--     is a catch. The catch's luck roll (Net Luck, the luck dice) can lift it a star, Golden Net rolls
--     the variant, and the monster lands in a free nest once the reel-in finishes.
-- Only runs in the redo world (Config.REDO.world).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Stats = require(ReplicatedStorage.Shared.Stats)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Lane = require(ReplicatedStorage.Shared.Lane)

local DataService = require(script.Parent.DataService)
local FarmService = require(script.Parent.FarmService)
local MissionService = require(script.Parent.MissionService)
local WorldBuilder = require(script.Parent.WorldBuilder)
local RedoWorld = require(script.Parent.RedoWorld)

local LaneService = {}

local rng = Random.new()
local leaps: { [number]: Lane.Leap } = {}
local nextId = 1
local lastShot: { [Player]: number } = {}
local pending: { [Player]: number } = {} -- catches still reeling in (each will take a nest)

local function now(): number
	return workspace:GetServerTimeNow()
end

local function pickWeighted(weights: { number }): number
	local total = 0
	for _, w in weights do
		total += w
	end
	local r = rng:NextNumber() * total
	for i, w in weights do
		r -= w
		if r <= 0 then
			return i
		end
	end
	return #weights
end

local ELEMENTS = { "Tide", "Coral", "Storm", "Abyss" }
local HYBRIDS = {}
for h in Config.HYBRID_UP do
	table.insert(HYBRIDS, h)
end
table.sort(HYBRIDS)
local WILD_FOUR = { "Leviathan", "PearlDragon" }

-- What leaps in sea i: a species and its stars, from the sea's odds (no player luck: everyone sees it)
local function rollSpecies(sea: number): (string, number)
	local def = Config.SEAS[sea]
	local D = Config.SEA_DIVINE
	if sea >= D.fromSea and rng:NextNumber() < D.chance then
		return Config.DIVINE.sp, Stats.stars(Config.DIVINE.sp)
	end
	local tier = pickWeighted(Stats.seaStarWeights(sea))
	local el = def.element or ELEMENTS[rng:NextInteger(1, #ELEMENTS)]
	if not def.element then
		-- the wild seas: 2-star hybrids and the 4-star wild ones can leap here too
		if tier == 2 and rng:NextNumber() < 0.4 then
			local sp = HYBRIDS[rng:NextInteger(1, #HYBRIDS)]
			return sp, Stats.stars(sp)
		elseif tier == 4 and rng:NextNumber() < 0.3 then
			local sp = WILD_FOUR[rng:NextInteger(1, #WILD_FOUR)]
			return sp, Stats.stars(sp)
		end
	end
	local sp = Config.TIER_OF[el][math.min(tier, #Config.TIER_OF[el])]
	return sp, Stats.stars(sp)
end

-- the furthest sea anyone here can reach, plus one (so you can see what ranking up opens)
local function activeSeas(): number
	local top = Config.RANK.firstCap
	for _, p in Players:GetPlayers() do
		local data = DataService.get(p)
		if data then
			top = math.max(top, Stats.rankCap(data.rank))
		end
	end
	return math.min(#Config.SEAS, top + 1)
end

local function newLeap(sea: number, delay: number): Lane.Leap
	local L = Config.LANE
	local a, b = Stats.seaSpan(sea)
	local sp, stars = rollSpecies(sea)
	local hop = rng:NextNumber(L.hop[1], L.hop[2])
	local dir = rng:NextNumber(0, math.pi * 2)
	local d = rng:NextNumber(a + 6, b - 6)
	local hd = math.cos(dir) * hop * 0.5
	if d + hd < a + 2 or d + hd > b - 2 then
		hd = -hd
	end
	local x = rng:NextNumber(-L.halfWidth + 25, L.halfWidth - 25)
	local hx = math.sin(dir) * hop
	if math.abs(x + hx) > L.halfWidth - 10 then
		hx = -hx
	end
	local leap: Lane.Leap = {
		id = nextId,
		sea = sea,
		sp = sp,
		stars = stars,
		x = x,
		d = d,
		hx = hx,
		hd = hd,
		h = rng:NextNumber(L.height[1], L.height[2]) * (1 + 0.04 * (sea - 1)),
		t0 = now() + delay,
		T = rng:NextNumber(L.airtime[1], L.airtime[2]),
		s = Lane.scale(sea),
	}
	nextId += 1
	leaps[leap.id] = leap
	return leap
end

local function spawnTick()
	local t = now()
	-- forget finished leaps
	for id, leap in leaps do
		if t > leap.t0 + leap.T + 3 then
			leaps[id] = nil
		end
	end
	local L = Config.LANE
	local want = L.alivePerSea + math.floor(L.alivePerPlayer * #Players:GetPlayers())
	local seas = activeSeas()
	local count = table.create(seas, 0)
	for _, leap in leaps do
		if leap.sea <= seas and t < leap.t0 + leap.T then
			count[leap.sea] += 1
		end
	end
	local batch = {}
	for sea = 1, seas do
		local k = 0
		while count[sea] < want do
			table.insert(batch, newLeap(sea, rng:NextNumber(L.gap[1], L.gap[2]) + k * 0.5))
			count[sea] += 1
			k += 1
		end
	end
	if #batch > 0 then
		Remotes.event("Lane"):FireAllClients("leaps", batch)
	end
end

-- The luck dice: two dice rolled on every catch (the client shows them in slow motion mid-flight)
local function rollDice(): { number }
	local faces = Config.CANNON.dice
	return { faces[rng:NextInteger(1, #faces)], faces[rng:NextInteger(1, #faces)] }
end

-- One step up the element's line (1* -> 2* ...), or nil at the top / for species off the lines
local function tierUp(sp: string): string?
	for _, line in Config.TIER_OF do
		for i, s in line do
			if s == sp then
				return line[i + 1]
			end
		end
	end
	return nil
end

local function shipIndexOf(player: Player): number?
	local ship = FarmService.shipOf(player)
	return if ship then ship.index else nil
end

-- Is the player standing at their bow cannon?
local function atCannon(player: Player, index: number): boolean
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	return (root.Position - Lane.cannonCf(index).Position).Magnitude < 30
end

local function fire(player: Player, leapId: any, aim: any): any
	local data = DataService.get(player)
	local index = shipIndexOf(player)
	if not data or not index then
		return { ok = false, reason = "noship" }
	end
	if not atCannon(player, index) then
		return { ok = false, reason = "far" }
	end
	local t = now()
	local reload = Stats.reloadSeconds(data.cannon)
	if lastShot[player] and t - lastShot[player] < reload - 0.15 then
		return { ok = false, reason = "reload", wait = reload - (t - lastShot[player]) }
	end
	-- Studio testing only: with the DevDryCatch attribute set by hand, catches play out in full but
	-- are never stored (so a tester's full ship, and their saved data, are left alone)
	local dry = RunService:IsStudio() and player:GetAttribute("DevDryCatch") == true
	if not dry and FarmService.freeNests(player) - (pending[player] or 0) <= 0 then
		return { ok = false, reason = "full" }
	end
	lastShot[player] = t
	local muzzle = Lane.muzzle(index)
	local range = Stats.cannonRange(data.rank)
	local cap = Stats.rankCap(data.rank)
	-- a hit: the named leap, still free, in a sea this rank reaches, and the net meets it in the air
	local leap = if typeof(leapId) == "number" then leaps[leapId] else nil
	local tl: number? = nil
	if leap and not leap.claimed and leap.sea <= cap then
		tl = Lane.intercept(leap, muzzle, t)
		if tl and Lane.distOut(Lane.position(leap, tl)) > range + 8 then
			tl = nil
		end
	end
	if not leap or not tl then
		-- a miss: the net splashes down where it was aimed (kept on the lane and in range)
		local p = if typeof(aim) == "Vector3" then aim else muzzle + Vector3.new(0, 0, -60)
		local dist = math.clamp(Lane.distOut(p), 5, range)
		local hw = Config.LANE.halfWidth
		local to = Config.lanePoint(math.clamp(p.X, -hw, hw), dist, 0)
		local tland = t + Lane.flightTime(muzzle, to)
		Remotes.event("Lane"):FireAllClients("shot", { uid = player.UserId, ship = index, from = muzzle, to = to, t = t, tl = tland })
		return { ok = true, hit = false, to = to, t = t, tl = tland, reload = reload }
	end
	local hitLeap = leap :: Lane.Leap
	local landAt = tl :: number
	hitLeap.claimed = player.UserId
	-- the catch: luck dice and Net Luck can lift it a star, Golden Net rolls the variant
	local dice = rollDice()
	local luck = Stats.netLuck(data.cannon) * dice[1] * dice[2] * FarmService.rollLuck(player)
	local sp = hitLeap.sp
	local starUp = false
	local up = tierUp(sp)
	if up and rng:NextNumber() < math.min(0.6, Config.CANNON.starUpChance * luck) then
		sp = up
		starUp = true
	end
	local seaDef = Config.SEAS[hitLeap.sea]
	local lvl = seaDef.level + (if rng:NextNumber() < Config.LANE.levelUpChance then 1 else 0)
	lvl = math.clamp(lvl, 1, Stats.capFor(sp, data.bestDepth))
	local v = FarmService.rollVariant(player, Stats.goldenMult(data.cannon))
	local item = { sp = sp, lvl = lvl, stars = Stats.stars(sp), v = if v ~= "Normal" then v else nil }
	pending[player] = (pending[player] or 0) + 1
	local reelDone = landAt + Config.CANNON.reelSeconds
	Remotes.event("Lane")
		:FireAllClients("shot", { uid = player.UserId, ship = index, from = muzzle, to = Lane.position(hitLeap, landAt), t = t, tl = landAt, leap = hitLeap.id, sp = item.sp, v = item.v })
	task.delay(math.max(0, reelDone - now()), function()
		pending[player] = math.max(0, (pending[player] or 1) - 1)
		if not player.Parent or not DataService.get(player) or dry then
			return
		end
		local nest = FarmService.catchMonster(player, item)
		if not nest then
			return
		end
		data.totalCatches = (data.totalCatches or 0) + 1
		data.bestSea = math.max(data.bestSea or 0, hitLeap.sea)
		MissionService.record(player, "catch", 1)
		if item.stars >= 2 then
			MissionService.record(player, "catchRare", 1)
		end
		if hitLeap.sea >= cap then
			MissionService.record(player, "catchFar", 1)
		end
		if item.v then
			MissionService.record(player, "catchGold", 1)
		end
		DataService.changed(player)
	end)
	return {
		ok = true,
		hit = true,
		leap = hitLeap.id,
		to = Lane.position(hitLeap, landAt),
		t = t,
		tl = landAt,
		reload = reload,
		result = { sp = item.sp, lvl = item.lvl, stars = item.stars, v = item.v, dice = dice, starUp = starUp, sea = hitLeap.sea },
	}
end

function LaneService.init()
	if not Config.REDO.world then
		return
	end
	Remotes.func("NetFire").OnServerInvoke = function(player, leapId, aim)
		if leapId == "sync" then
			-- a client joining: every leap still to come or in the air
			local list = {}
			local t = now()
			for _, leap in leaps do
				if t < leap.t0 + leap.T then
					table.insert(list, leap)
				end
			end
			return list
		end
		if not DataService.isLoaded(player) then
			return { ok = false }
		end
		local ok, res = pcall(fire, player, leapId, aim)
		if not ok then
			warn("[LaneService]", res)
			return { ok = false }
		end
		return res
	end
	Players.PlayerRemoving:Connect(function(p)
		lastShot[p] = nil
		pending[p] = nil
	end)
	task.spawn(function()
		while true do
			pcall(spawnTick)
			task.wait(0.25)
		end
	end)
	-- Manning: you stepped up to your cliff cannon (the mini cannon leaves your back and the big one
	-- deploys: client/CannonDeploy) or left it. Kept honest by the loop below (you must stay at it).
	local function setManning(player: Player, on: boolean)
		local index = shipIndexOf(player)
		local want = on and index ~= nil and atCannon(player, index)
		player:SetAttribute("Manning", if want then true else nil)
		local ship = index and WorldBuilder.ships[index]
		local cannon = ship and ship.model:FindFirstChild("NetCannon")
		if cannon then
			cannon:SetAttribute("Deployed", if want then true else nil)
		end
		local data = DataService.get(player)
		if player.Character and data then
			pcall(RedoWorld.holster, player.Character, Stats.cannonTier(data.cannon), want)
		end
	end
	Remotes.event("Manning").OnServerEvent:Connect(function(player, on)
		setManning(player, on == true)
	end)
	-- each cliff cannon wears its owner's tier (an empty plot shows the first); everyone carries the
	-- mini version of their tier on their back
	task.spawn(function()
		while true do
			for i, ship in WorldBuilder.ships do
				local cannon = ship.model:FindFirstChild("NetCannon")
				if cannon then
					local owner = FarmService.ownerOf(i)
					local data = owner and DataService.get(owner)
					local ok, err = pcall(RedoWorld.setCannonTier, cannon :: Model, if data then Stats.cannonTier(data.cannon) else 1)
					if not ok then
						warn("[LaneService] cannon tier", err)
					end
					if not owner or owner:GetAttribute("Manning") ~= true then
						cannon:SetAttribute("Deployed", nil)
					end
				end
			end
			for _, p in Players:GetPlayers() do
				if p:GetAttribute("Manning") == true then
					local index = shipIndexOf(p)
					if not index or not atCannon(p, index) then
						setManning(p, false)
					end
				end
				local data = DataService.get(p)
				if p.Character and data then
					local ok, err = pcall(RedoWorld.holster, p.Character, Stats.cannonTier(data.cannon), p:GetAttribute("Manning") == true)
					if not ok then
						warn("[LaneService] holster", err)
					end
				end
			end
			task.wait(1)
		end
	end)
end

return LaneService
