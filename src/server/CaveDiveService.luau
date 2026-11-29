--!strict
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Dive = require(Shared.CaveDive)
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)
local Stats = require(Shared.Stats)
local DataService = require(script.Parent.DataService)
local FarmService = require(script.Parent.FarmService)
local Analytics = require(script.Parent.Analytics)
local ExtrasService = require(script.Parent.ExtrasService)
local MissionService = require(script.Parent.MissionService)

local Service = {}
local rng = Random.new()
local fields = Enum.AnalyticsCustomFieldKeys
local remote: RemoteEvent

type Run = {
	origin: Vector3, input: Vector2, course: { Dive.Section }, race: Dive.Run,
	started: number, lastInput: number, lastPacket: number, lastBoost: number,
	root: BasePart, hum: Humanoid, back: CFrame, anchored: boolean, autoRotate: boolean, lastBody: number?,
	finishAt: number?, held: boolean?, reward: string?,
}
local runs: { [Player]: Run } = {}

local function entry(): BasePart?
	local world = workspace:FindFirstChild("World")
	local harbour = world and world:FindFirstChild("Harbour")
	local cave = harbour and harbour:FindFirstChild("CaveDiveEntrance")
	return if cave then cave:FindFirstChild("Anchor") :: BasePart? else nil
end

local function close(player: Player, reason: string, leaving: boolean?)
	local run = runs[player]
	if not run then return end
	runs[player] = nil
	if run.root.Parent then
		if not leaving and run.hum.Health > 0 then run.root.CFrame = run.back end
		run.root.AssemblyLinearVelocity = Vector3.zero
		run.root.Anchored = run.anchored
		run.hum.AutoRotate = run.autoRotate
	end
	player:SetAttribute("InCaveDive", nil)
	if not leaving then remote:FireClient(player, "end", reason, run.reward, run.held) end
	Analytics.event(player, "CaveDiveEnd", math.floor(run.race.along / Dive.LENGTH * 100), {
		[fields.CustomField01.Name] = "Result " .. reason,
	})
end

function Service.start(player: Player): (boolean, string?)
	local data, session = DataService.get(player), DataService.session(player)
	local anchor = entry()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not data or not session or not anchor or not root or not hum or hum.Health <= 0 or (root.Position - anchor.Position).Magnitude > 19 then
		return false, "Walk up to the cave entrance"
	end
	if runs[player] or session.inBattle or session.fishing or player:GetAttribute("InCannon") or player:GetAttribute("InCrabCove") or root.Anchored then
		return false, "Finish your current activity first"
	end
	if (data.totalHatches or 0) == 0 and next(data.monsters) == nil and data.tutorial < Config.TUTORIAL_DONE then
		return false, "Hatch your first egg to unlock Cave Rush"
	end
	if data.caveEgg then return false, "Collect your last cave egg first" end
	local refill = (data.caveRefillAt or 0) - os.time()
	if refill > 0 then return false, "Refilling oxygen tank · " .. Format.time(refill) end
	local now = workspace:GetServerTimeNow()
	local seed = rng:NextInteger(1, 2147483646)
	local origin = Vector3.new((session.shipIndex or 0) * 180, -560, -360)
	local race = Dive.run(now + Dive.ENTRY + Dive.COUNTDOWN)
	local run: Run = {
		origin = origin, input = Vector2.zero, course = Dive.course(seed), race = race,
		started = now, lastInput = 0, lastPacket = 0, lastBoost = 0,
		root = root, hum = hum, back = root.CFrame, anchored = root.Anchored, autoRotate = hum.AutoRotate,
	}
	runs[player] = run
	data.caveRefillAt = os.time() + Dive.REFILL
	player:SetAttribute("InCaveDive", true)
	player:SetAttribute("SwimEndsAt", nil)
	root.Anchored = true
	hum.AutoRotate = false
	root.CFrame = Dive.diverFrame(Dive.entryPosition(origin, 0), 0, Vector2.zero)
	DataService.changed(player)
	remote:FireClient(player, "start", { seed = seed, origin = origin, started = now, deadline = race.deadline, goAt = race.goAt })
	Analytics.event(player, "CaveDiveStart", 1, {})
	return true
end

function Service.leave(player: Player): (boolean, string?)
	local run = runs[player]
	if not run then return false, nil end
	close(player, if run.reward then "cleared" else "left")
	return true
end

function Service.visit(player: Player): (boolean, string?)
	local data = DataService.get(player)
	local anchor = entry()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not data or not anchor or not root or (root.Position - anchor.Position).Magnitude > 19 then return false, nil end
	if data.tutorial < Config.TUTORIAL_DONE or data.caveVisited then return true end
	MissionService.ensure(player)
	data.caveVisited = true
	MissionService.record(player, "visitCave", 1)
	return true
end

function Service.claim(player: Player): (boolean, string?)
	local data = DataService.get(player)
	local anchor = entry()
	local root = player.Character and player.Character.PrimaryPart
	if not data or not data.caveEgg or not root or not anchor or (root.Position - anchor.Position).Magnitude > 19 then
		return false, "Collect your cave egg at the dive shop"
	end
	if not FarmService.giveEgg(player, data.caveEgg, 45) then return false, "Make room in a nest first" end
	data.caveEgg = nil
	DataService.changed(player)
	return true, "Cave egg sent to a nest on your ship!"
end

local function reward(player: Player, run: Run, now: number)
	local data = DataService.get(player)
	if not data then close(player, "left") return end
	local race = run.race
	local stars = Dive.stars(race, now)
	local total, weights = 0, {}
	for i, item in Dive.REWARDS do
		local weight = item.weight * (if stars == 3 and Stats.stars(item.sp) >= 3 then 2 else 1)
		weights[i] = weight
		total += weight
	end
	local roll = rng:NextInteger(1, total)
	local sp = Dive.REWARDS[1].sp
	for i, item in Dive.REWARDS do
		roll -= weights[i]
		if roll <= 0 then sp = item.sp break end
	end
	local egg = { sp = sp, lvl = 1, stars = Stats.stars(sp), v = "Normal" }
	local held = not FarmService.giveEgg(player, egg, 45)
	if held then data.caveEgg = egg end
	run.reward, run.held, run.finishAt = sp, held, now + Dive.REVEAL
	local coins = math.floor(Stats.killCoins(data.bestDepth, "mob") * race.points / 5)
	local pearls = race.points // 20 + (if stars >= 2 then 10 else 0)
	Analytics.tag(player, "Gameplay", "CaveRush")
	data.coins += coins
	data.pearls += pearls
	local spell = if stars == 3 then ExtrasService.giveSpell(player, "miniboss", false) else nil
	MissionService.record(player, "dive", 1)
	DataService.changed(player)
	local seconds = math.floor(now - race.goAt + 0.5)
	Analytics.event(player, "CaveRushClear", seconds, {
		[fields.CustomField01.Name] = "Stars " .. stars,
		[fields.CustomField02.Name] = "Hits " .. race.hits,
		[fields.CustomField03.Name] = "Boosts " .. race.boostUses,
	})
	remote:FireClient(player, "found", {
		sp = sp, held = held, stars = stars, seconds = seconds, gems = race.gems, hits = race.hits, coins = coins, pearls = pearls,
		spell = spell and spell.name, at = now,
	})
end

local function update(player: Player, run: Run, now: number, dt: number)
	if not run.root.Parent or run.hum.Health <= 0 then
		close(player, if run.reward then "cleared" else "left")
		return
	end
	if run.finishAt then
		if now >= run.finishAt then
			close(player, "cleared")
		end
		return
	end
	-- (the diver's body is drawn by its own client every frame: the server only runs the race. Writing
	-- the anchored root here too fought the client's smooth movement and made steering choppy.)
	local elapsed = now - run.started
	if elapsed < Dive.ENTRY then
		return
	end
	local race = run.race
	if now < race.goAt then
		return
	end
	if now >= race.deadline then close(player, "oxygen") return end
	local steering = if now - run.lastInput <= 0.45 then run.input else Vector2.zero
	local bumped = false
	Dive.advance(race, run.course, now, math.min(dt, 0.1), steering, function(kind, a, b)
		if kind == "hit" then bumped = true end
		remote:FireClient(player, "cue", kind, a, b)
	end)
	if race.along >= Dive.LENGTH and race.offset.Magnitude > 0.1 then
		race.offset = Vector2.zero
	end
	-- other players see the diver too: move the body a few times a second only (the owner draws it smoothly)
	if now - (run.lastBody or 0) >= 0.25 then
		run.lastBody = now
		run.root.CFrame = Dive.diverFrame(Dive.pos(run.origin, race.along, race.offset), elapsed, race.steering)
	end
	if now >= race.deadline then close(player, "oxygen") return end
	if race.along >= Dive.LENGTH then reward(player, run, now) return end
	if bumped or now - run.lastPacket >= 0.075 then
		run.lastPacket = now
		remote:FireClient(player, "state", race.along, race.offset, race.deadline, race.speed, race.meter, race.gems, Dive.combo(race), race.nextWall)
	end
end

function Service.init()
	remote = Remotes.event("CaveDive")
	remote.OnServerEvent:Connect(function(player, x, y)
		local run = runs[player]
		local now = workspace:GetServerTimeNow()
		if not run or run.finishAt then return end
		if x == "boost" then
			if now - run.lastBoost >= 0.2 then
				run.lastBoost = now
				if Dive.boost(run.race, now) then remote:FireClient(player, "cue", "boost") end
			end
			return
		end
		if now - run.lastInput < 0.045 or typeof(x) ~= "number" or typeof(y) ~= "number" or not (math.abs(x) <= 1 and math.abs(y) <= 1) then return end
		local input = Vector2.new(x, y)
		run.input = if input.Magnitude > 1 then input.Unit else input
		run.lastInput = now
	end)
	DataService.Leaving:Connect(function(player) close(player, "left", true) end)
	RunService.Heartbeat:Connect(function(dt)
		local now = workspace:GetServerTimeNow()
		for player, run in runs do update(player, run, now, dt) end
	end)
end

return Service
