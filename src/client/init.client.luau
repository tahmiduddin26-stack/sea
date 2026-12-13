--!strict
-- Merge Sea Monsters client bootstrap: builds the UI root, starts every view, wires the HUD
-- buttons to actions, and plays the intro cinematic on a player's first visit.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local UI = require(script.UI)
local State = require(script.State)
local Sound = require(script.Sound)
local Hud = require(script.Hud)
local Menus = require(script.Menus)
local Cinema = require(script.Cinema)
local ShipView = require(script.ShipView)
local BattleView = require(script.BattleView)
local Guide = require(script.Guide)
local NpcView = require(script.NpcView)
local MiniGames = require(script.MiniGames)
local Platform = require(script.Platform)
local PadStickers = require(script.PadStickers)

local player = Players.LocalPlayer
local C = UI.Colors

pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
end)
player:WaitForChild("PlayerGui").ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor

local screen = UI.new("ScreenGui", {
	Name = "TideUI",
	ResetOnSpawn = false,
	IgnoreGuiInset = false,
	ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})

-- scale the whole UI from a 1280x720 design so it fits phones, tablets, PC and TV
-- (Platform owns the rule: PC / console fit 1280x720, phones fit 1180x540, safe-area aware)
local uiScale = UI.new("UIScale", { Parent = screen })
Platform.bindScale(screen, uiScale)

State.init()
require(script.PerfView).init() -- cull far lights, no shadows on phones
Cinema.init(screen)
Hud.init(screen)
Platform.onMode = Hud.setMode
Platform.init()
Menus.init(screen)
ShipView.init()
BattleView.init()
local TapFight = require(script.TapFight)
TapFight.init(screen) -- tap to help in fights: rage meter, SUPER SPLASH, combo, enrage drama
Guide.init(screen)
NpcView.init()
require(script.AdminPanel).init(screen)
-- the old world's extras (missions, rods, ship stages, Cave Rush, crates) are not in the redo
local REDO = Config.REDO.world
if not REDO then
	require(script.MissionView).init(screen)
end
require(script.InviteTask).init(screen) -- daily "invite a friend" pop-up after 5 minutes
if not REDO then
	require(script.RodSkip).init(screen) -- pay coins to shorten a rod cooldown, next to the rod
	require(script.ShipUpgrade).init(screen) -- "Upgrade your ship!" the moment you can afford the next stage
	require(script.CaveInvite).init(screen) -- until you've tried Cave Rush: an invite that flies you there
	require(script.SwimTimer).init(screen)
	require(script.CrateView).init(screen)
end
local CannonView = require(script.CannonView)
local CaveDiveView = require(script.CaveDiveView)
CaveDiveView.init(screen)
require(script.LaneView).init() -- the redo: monsters leaping in the lane, nets in flight
local NetCannon = require(script.NetCannon)
NetCannon.init() -- the redo: man your cliff net cannon
if REDO then
	require(script.CannonDeploy).init() -- the mini cannon on your back grows into the big one at your cliff
end

-- the redo's kit HUD and menus (docs/REDO_PLAN.md stage 5)
if Config.REDO.world then
	local SeaHud = require(script.SeaHud)
	local SeaMenus = require(script.SeaMenus)
	SeaMenus.init()
	SeaHud.on("open", SeaMenus.open)
	SeaHud.on("menuOpen", SeaMenus.isOpen)
	SeaHud.on("cannonActive", NetCannon.isActive)
	SeaHud.on("inBattle", function()
		return Hud.inBattle
	end)
	local fighting = false
	SeaHud.on("battle", function()
		if fighting then
			return
		end
		fighting = true
		local ok, msg = State.action("Fight")
		if not ok and msg then
			Hud.toast(msg, C.Coral)
		end
		fighting = false
	end)
	-- NET CANNON: step up to your own bow cannon and man it
	SeaHud.on("cannon", function()
		local idx = player:GetAttribute("Ship")
		local cannon: Model? = nil
		for _, d in workspace:GetDescendants() do
			if d.Name == "NetCannon" and d:IsA("Model") and d:GetAttribute("ShipIndex") == idx then
				cannon = d
				break
			end
		end
		local pivot = cannon and cannon:GetAttribute("Pivot")
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if typeof(pivot) ~= "CFrame" or not hrp then
			Hud.toast("Your ship isn't ready yet", C.Coral)
			return
		end
		local pos = (pivot * CFrame.new(0, -0.5, 9)).Position
		hrp.CFrame = CFrame.lookAt(pos, pos + pivot.LookVector)
		hrp.AssemblyLinearVelocity = Vector3.zero
		task.wait(0.1)
		NetCannon.enter()
	end)
	task.spawn(SeaHud.init)
end

-- HUD buttons
local busy = false
Hud.on("Fight", function()
	if busy then
		return
	end
	busy = true
	local ok, msg = State.action("Fight")
	if not ok and msg then
		Hud.toast(msg, C.Coral)
	end
	busy = false
end)
Hud.on("Retreat", function()
	State.action("Retreat")
end)
Hud.on("Speed", function()
	local snap = State.snapshot
	local next = if (snap.battleSpeed or 1) == 1 then 2 else 1
	State.action("Speed", next)
end)
-- fusing is in the world now; the heart button just shows how
local FuseView = require(script.FuseView)
FuseView.init()
require(script.FittingView).init()
if not REDO then
	require(script.Travel).init(screen) -- fast travel: HUD button + the bow launch cannon
	require(script.VendorMarks).init()
	require(script.LighthouseView).init(screen) -- climb timer + chest countdowns
	require(script.DigView).init() -- the treasure-dig cinematic
end
Hud.on("Fuse", FuseView.hint)
Hud.on("Shop", Menus.shop)
Hud.on("Index", Menus.index)
Hud.on("Team", Menus.team)
Hud.on("Sell", Menus.sell)
Hud.on("Event", Menus.event)
Hud.on("Gifts", Menus.gifts)
Hud.on("Powers", Menus.powers)
Hud.on("Settings", Menus.settings)
Hud.on("InfoPearls", function()
	Menus.currencyInfo("Pearls")
end)
Hud.on("InfoCoins", function()
	Menus.currencyInfo("Coins")
end)
Hud.on("InfoShells", function()
	Menus.currencyInfo("Shells")
end)

-- world prompts that open menus or Robux prompts (the server never needs to see these)
local ProximityPromptService = game:GetService("ProximityPromptService")
local VENDOR_OF = {
	EventPrompt = "Event",
	SpellPrompt = "Spellbook",
	ShopPrompt = "Shop",
	MuseumPrompt = "Index",
	PowerPrompt = "Powers",
	GiftPrompt = "Gifts",
	TeamPrompt = "Team",
	EggShopPrompt = "EggShop",
	GuidePrompt = "Guide",
	DockyardPrompt = "Dockyard",
	CardsPrompt = "Cards",
	CannonGamePrompt = "Cannon",
	RebirthPrompt = "Rebirth",
	QuestPrompt = "Quests",
}
-- a prompt on screen owns the X button (its default gamepad key), so X-to-fight waits
local shownPrompts = 0
ProximityPromptService.PromptShown:Connect(function()
	shownPrompts += 1
end)
ProximityPromptService.PromptHidden:Connect(function()
	shownPrompts = math.max(0, shownPrompts - 1)
end)
ProximityPromptService.PromptTriggered:Connect(function(pp: ProximityPrompt, who: Player)
	if who ~= player then
		return
	end
	local vendor = VENDOR_OF[pp.Name]
	if vendor then
		Remotes.event("Track"):FireServer("vendor", vendor)
	end
	if pp.Name == "EventPrompt" then
		Menus.event()
	elseif pp.Name == "SpellPrompt" then
		Menus.spellbook()
	elseif pp.Name == "ShopPrompt" then
		Menus.shop()
	elseif pp.Name == "MuseumPrompt" then
		Menus.index()
	elseif pp.Name == "PowerPrompt" then
		Menus.powers()
	elseif pp.Name == "QuestPrompt" then
		Menus.quests()
	elseif pp.Name == "RebirthPrompt" then
		Menus.rebirth()
	elseif pp.Name == "GiftPrompt" then
		Menus.gifts()
	elseif pp.Name == "TeamPrompt" then
		Menus.team()
	elseif pp.Name == "EggShopPrompt" then
		Menus.eggShop()
	elseif pp.Name == "DockyardPrompt" then
		Menus.dockyard()
	elseif pp.Name == "GuidePrompt" then
		Menus.guide()
	elseif pp.Name == "CardsPrompt" and State.snapshot and not (State.snapshot.drip and State.snapshot.drip.cove) then
		-- not open yet (staggered unlocks): the server says when
		local ok, msg = State.action("DripCheck", "cove")
		if ok then
			MiniGames.cove()
		else
			Hud.toast(msg or "Not open yet", C.Gold)
		end
	elseif pp.Name == "CardsPrompt" then
		MiniGames.cove()
	elseif pp.Name == "CaveDivePrompt" then
		CaveDiveView.open()
	elseif pp.Name == "CannonGamePrompt" then -- (not "CannonPrompt": that is the Workshop cannon's Load Cannonball prompt)
		CannonView.enter((pp.Parent :: Instance):GetAttribute("Side") :: string)
	elseif pp.Name == "BundlePrompt" then
		Menus.prompt("Product", "ElementBundle")
	elseif pp.Name == "PassPrompt" then
		local pass = pp:GetAttribute("Pass") :: string
		if State.hasPass(pass) then
			Hud.toast("You already have this pass!", C.Kelp)
		else
			Menus.prompt("Pass", pass)
		end
	elseif pp.Name == "RobuxPrompt" then
		Menus.prompt("Product", pp:GetAttribute("Product") :: string)
	elseif pp.Name == "FlagPrompt" then
		local ship = pp:FindFirstAncestorOfClass("Model")
		if ship and ship:GetAttribute("Owner") == player.UserId then
			Menus.shipFlag()
		end
	end
end)
-- controller shortcuts (with on-screen hints while a pad is used)
local Gamepad = require(script.Gamepad)
Gamepad.init()
-- the pad's button pictures sit on the two HUD buttons that have one (only while a pad is used)
PadStickers.attach(Hud.fightButton(), Enum.KeyCode.ButtonX, { keep = true, size = 36 })
PadStickers.attach(Hud.fuseButton(), Enum.KeyCode.ButtonY, { keep = true, size = 36 })
PadStickers.attach(Hud.sellButton(), Enum.KeyCode.ButtonR1, { keep = true, size = 36 })
PadStickers.attach(Hud.teamButton(), Enum.KeyCode.ButtonR2, { keep = true, size = 36 })
Gamepad.bind(Enum.KeyCode.ButtonX, function()
	if shownPrompts > 0 or Menus.isOpen() then
		return
	end
	if Hud.inBattle then
		State.action("Retreat")
	else
		Hud.press("Fight")
	end
end)
-- Y: SUPER SPLASH in a fight (when the rage meter is full), otherwise the fuse hint
Gamepad.bind(Enum.KeyCode.ButtonY, function()
	if Hud.inBattle then
		TapFight.super()
	elseif not Config.REDO.world then -- (in the redo, Y is the HUD's action button)
		FuseView.hint()
	end
end)
-- RT opens Pick Team (same as the button beside FIGHT)
Gamepad.bind(Enum.KeyCode.ButtonR2, function()
	if Hud.teamButton().Visible and not Menus.isOpen() then
		Hud.press("Team")
	end
end)
-- RB opens Sell (same as the coin button, which only shows once the tutorial is done)
-- in a fight RB is the tap button instead (each press is one tap)
Gamepad.bind(Enum.KeyCode.ButtonR1, function()
	if Hud.inBattle then
		TapFight.tap()
	elseif Hud.sellButton().Visible and not Menus.isOpen() then
		Hud.press("Sell")
	end
end)
Gamepad.bind(Enum.KeyCode.ButtonL1, function()
	Remotes.event("Track"):FireServer("vendor", "Shop")
	Menus.shop()
end)
Gamepad.bind(Enum.KeyCode.ButtonB, Menus.close)
-- View / touchpad is the free-cursor toggle (Platform); opening a menu turns the cursor on

BattleView.onMyEnd = function(p)
	task.delay(1.2, function()
		Menus.battleEnd(p)
	end)
end

Remotes.event("Toast").OnClientEvent:Connect(function(text, color)
	Hud.toast(text, color)
end)
-- a new activity just opened (staggered unlocks, server/DripService)
Remotes.event("Drip").OnClientEvent:Connect(function(_id, name, blurb)
	Sound.play("Win", 0.6)
	Hud.splash("NEW: " .. string.upper(tostring(name)) .. "!", C.Gold)
	Hud.toast(tostring(blurb), C.Gold)
end)
-- server-wide brags (big hatches, fuses, first boss kills)
Remotes.event("Announce").OnClientEvent:Connect(function(text, color)
	Hud.announce(text, color)
end)
-- Your ship grew a stage: a CONSTRUCTION SHOW. The camera pulls back to watch, and every part the new
-- stage adds (deck planks, hull, rails, mast, the new Blender hull...) flies in from the sky and lands in
-- place with a little bounce, one after another, spreading outward from the old boat, with thuds and
-- dust. The server fires ShipStage just before it adds the new sections, so for a few seconds any new
-- section folder (and the new StageHull) of my ship is built this way as it arrives.
local RunService = game:GetService("RunService")
local growUntil = 0
local growShip: Instance? = nil
local growOrigin = Vector3.zero
local SPREAD = 2.8 -- seconds from the first piece to the last (nearest the old boat first)
local FLIGHT = 0.55 -- each piece's flight
local lastThud = 0
local function dust(at: Vector3)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 1
	p.Size = Vector3.one
	p.Position = at
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
	pe.Color = ColorSequence.new(Color3.fromRGB(235, 220, 195))
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 5) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(0.6, 0.9)
	pe.Speed = NumberRange.new(6, 10)
	pe.SpreadAngle = Vector2.new(180, 30)
	pe.Rate = 0
	pe.Parent = p
	p.Parent = workspace
	pe:Emit(10)
	game:GetService("Debris"):AddItem(p, 1.5)
end
local function easeOutBack(a: number): number
	local c1 = 1.70158
	local c3 = c1 + 1
	return 1 + c3 * (a - 1) ^ 3 + c1 * (a - 1) ^ 2
end
local function build(folder: Instance)
	local items = {}
	local maxDist = 1
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") then
			local dist = (d.Position - growOrigin).Magnitude
			maxDist = math.max(maxDist, dist)
			local rnd = Random.new()
			local from = d.CFrame
				* CFrame.new(rnd:NextNumber(-8, 8), rnd:NextNumber(24, 44), rnd:NextNumber(-8, 8))
				* CFrame.Angles(rnd:NextNumber(-1.2, 1.2), rnd:NextNumber(-1.2, 1.2), rnd:NextNumber(-1.2, 1.2))
			table.insert(items, { p = d, cf = d.CFrame, tr = d.Transparency, dist = dist, from = from, landed = false, jitter = rnd:NextNumber(0, 0.25) })
		end
	end
	for _, it in items do
		it.delay = it.dist / maxDist * SPREAD + it.jitter
		it.p.Transparency = 1
		it.p.CFrame = it.from
	end
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local now = os.clock() - t0
		local done = true
		for _, it in items do
			local p = it.p
			if p.Parent then
				local a = math.clamp((now - it.delay) / FLIGHT, 0, 1)
				if a <= 0 then
					done = false
				elseif a < 1 then
					done = false
					p.CFrame = it.from:Lerp(it.cf, easeOutBack(a))
					p.Transparency = 1 - (1 - it.tr) * math.clamp(a * 3, 0, 1)
				elseif not it.landed then
					it.landed = true
					p.CFrame = it.cf
					p.Transparency = it.tr
					-- a thud and a puff of dust now and then (not for every one of hundreds of planks)
					if os.clock() - lastThud > 0.09 and it.tr < 1 then
						lastThud = os.clock()
						Sound.play("Place", 0.5, 0.8 + math.random() * 0.5)
						if math.random() < 0.35 then
							dust(it.cf.Position)
						end
					end
				end
			end
		end
		if done then
			conn:Disconnect()
		end
	end)
end
task.spawn(function()
	local world = workspace:WaitForChild("World")
	local function watch(ship: Instance)
		ship.ChildAdded:Connect(function(c)
			if os.clock() < growUntil and ship == growShip and (c.Name == "StageHull" or (c:IsA("Folder") and string.sub(c.Name, 1, 3) == "Sec")) then
				build(c)
			end
		end)
	end
	for _, s in world:GetChildren() do
		if string.sub(s.Name, 1, 4) == "Ship" and s:GetAttribute("ShipIndex") then
			watch(s)
		end
	end
	world.ChildAdded:Connect(function(s)
		if string.sub(s.Name, 1, 4) == "Ship" then
			watch(s)
		end
	end)
end)
Remotes.event("ShipStage").OnClientEvent:Connect(function(stage: number, name: string)
	local ship = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Ship" .. tostring(player:GetAttribute("Ship")))
	if not ship then
		return
	end
	local cf = ship:GetAttribute("ShipCf") :: CFrame
	growShip = ship
	growUntil = os.clock() + 3
	-- build outward from the old boat (the raft sits near the bow; later stages start mid-ship)
	growOrigin = if stage <= 2 then (cf * CFrame.new(-16, 9, -36)).Position else (cf * CFrame.new(0, 9, 0)).Position
	Sound.play("ZoneChime", 1, 1.2)
	Hud.splash("BUILDING YOUR " .. string.upper(name) .. "!", Color3.fromRGB(255, 205, 60))
	-- hold the captain still while the deck is built under them (the raft goes away before the new
	-- planks have landed: without this you drop into the sea)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.Anchored = true
		task.delay(SPREAD + FLIGHT + 0.3, function()
			if root.Parent then
				root.Anchored = false
			end
		end)
	end
	-- the camera pulls back and slowly circles while it is built (not during a fight)
	if not Hud.inBattle and not State.cinematic then
		local cam = workspace.CurrentCamera
		local t0 = os.clock()
		local HOLD = SPREAD + FLIGHT + 1.4
		local radius = if stage <= 2 then 150 else 210
		RunService:BindToRenderStep("ShipBuildCam", Enum.RenderPriority.Camera.Value + 5, function()
			local t = os.clock() - t0
			local ang = math.rad(-120 + t * 9)
			local eye = cf * CFrame.new(math.sin(ang) * radius, radius * 0.45, math.cos(ang) * radius)
			cam.CameraType = Enum.CameraType.Scriptable
			cam.CFrame = CFrame.lookAt(eye.Position, (cf * CFrame.new(0, 10, -5)).Position)
		end)
		task.delay(HOLD, function()
			RunService:UnbindFromRenderStep("ShipBuildCam")
			cam.CameraType = Enum.CameraType.Custom
			Sound.play("Upgrade", 1)
			Hud.splash("SHIP UPGRADED: " .. string.upper(name) .. "!", Color3.fromRGB(255, 205, 60))
		end)
	else
		task.delay(SPREAD + FLIGHT, function()
			Hud.splash("SHIP UPGRADED: " .. string.upper(name) .. "!", Color3.fromRGB(255, 205, 60))
		end)
	end
end)

local snap = State.waitForData()
Hud.refresh()
-- the player's saved Settings volumes, before the music starts
if typeof(snap.volume) == "table" then
	Sound.setVolume("music", tonumber(snap.volume.music) or 1)
	Sound.setVolume("sfx", tonumber(snap.volume.sfx) or 1)
end
Sound.music("Music")

-- first visit: wait for the character on the ship, then roll the intro. Also plays again the
-- moment introSeen goes back to false (admin "Reset to new" / "Play intro"), without a rejoin.
local introQueued = false
local likesShown = false
local pvpDueAt = os.clock() + 120
task.spawn(function()
	while os.clock() < pvpDueAt do
		task.wait(math.min(1, pvpDueAt - os.clock()))
	end
	local quietSince = os.clock()
	while player.Parent do
		task.wait(0.25)
		if introQueued or State.cinematic or State.revealing or Menus.isOpen() or not screen.Enabled or Hud.hasToasts() then
			quietSince = os.clock()
		elseif os.clock() - quietSince >= 2 then
			Hud.toast("PVP coming soon. Train up!", C.Gold)
			break
		end
	end
end)

local function showLikesMilestone()
	if not likesShown then
		likesShown = true
		Hud.toast("Admin Abuse at 100 Likes!", C.Gold)
	end
end

local function maybeIntro()
	local s = State.snapshot
	if introQueued or not s or s.introSeen then
		return
	end
	introQueued = true
	task.spawn(function()
		local char = player.Character or player.CharacterAdded:Wait()
		char:WaitForChild("HumanoidRootPart", 10)
		task.wait(1.2)
		Cinema.intro()
		showLikesMilestone()
		-- allow another replay once the server has marked this one seen
		task.wait(2)
		introQueued = false
	end)
end
maybeIntro()
State.Changed:Connect(maybeIntro)

-- Give returning players' join notifications time to clear before showing the milestone.
if snap.introSeen then
	task.defer(function()
		local quietSince = os.clock()
		while os.clock() - quietSince < 3 do
			task.wait(0.25)
			if introQueued or State.cinematic or State.revealing or Hud.inBattle or Menus.isOpen() or not player.Character or Hud.hasToasts() then
				quietSince = os.clock()
			end
		end
		showLikesMilestone()
	end)
end

-- VIP Captains get a gold [VIP] tag in chat
pcall(function()
	local TextChatService = game:GetService("TextChatService")
	TextChatService.OnIncomingMessage = function(message: TextChatMessage)
		local props = Instance.new("TextChatMessageProperties")
		local src = message.TextSource
		local who = src and Players:GetPlayerByUserId(src.UserId)
		if who and who:GetAttribute("VIP") then
			props.PrefixText = '<font color="#FFCD3C">[VIP]</font> ' .. message.PrefixText
		end
		return props
	end
end)

-- Ask on a return visit, once the player has time to read the ship and join notifications.
task.spawn(function()
	if snap.tutorial < Config.TUTORIAL_DONE then
		return
	end
	local quietSince = os.clock()
	while true do
		task.wait(1)
		local s = State.snapshot
		if s and s.favAsked then
			break
		end
		if not s or s.tutorial < Config.TUTORIAL_DONE or Hud.inBattle or State.revealing or State.cinematic or Menus.isOpen() or Hud.hasToasts() then
			quietSince = os.clock()
		elseif os.clock() - quietSince >= 20 then
			local AvatarEditorService = game:GetService("AvatarEditorService")
			local done = false
			local conn = AvatarEditorService.PromptSetFavoriteCompleted:Connect(function(result)
				done = true
				State.action("Favorite", result == Enum.AvatarPromptResult.Success)
			end)
			local ok = pcall(function()
				AvatarEditorService:PromptSetFavorite(game.PlaceId, Enum.AvatarItemType.Asset, true)
			end)
			if not ok then
				State.action("Favorite", false)
				done = true
			end
			task.delay(60, function()
				conn:Disconnect()
				if not done then
					State.action("Favorite", false)
				end
			end)
			break
		end
	end
end)

local _ = Config
print("[TideTamers] client ready")
