--!strict
-- Manning your bow net cannon (the redo, docs/REDO_PLAN.md stage 4). The "Man the cannon" prompt on
-- your own bow puts the camera behind the cannon looking down the lane.
--   PC      mouse turns (locked to the centre), left click fires
--   touch   drag to turn, tap a monster to fire at it, or the big FIRE button
--   pad     right stick turns, RT / A fires
--   leave   LEAVE, Space or B
-- Aim assist: the crosshair locks onto the leaping monster nearest it (a gold ring shows the lock).
-- A hit rolls two luck dice over the netted monster while it drifts in slow motion, then it reels
-- in and a CAUGHT card shows what you got. A gold line on the water marks how far your rank reaches.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Stats = require(Shared.Stats)
local Lane = require(Shared.Lane)

local UI = require(script.Parent.Kit.UI)
local State = require(script.Parent.State)
local Sound = require(script.Parent.Sound)
local Platform = require(script.Parent.Platform)
local Hud = require(script.Parent.Hud)
local LaneView = require(script.Parent.LaneView)
local CannonDeploy = require(script.Parent.CannonDeploy)

local NetCannon = {}

local player = Players.LocalPlayer
local C = UI.Colors
local MOUSE_SENS = 0.0022
local TOUCH_SENS = 0.004
local PAD_SPEED = 1.1
local YAW_MAX = math.rad(75)
local PITCH_MIN, PITCH_MAX = math.rad(-32), math.rad(-0.8)
-- First person, looking down the barrel like a scope: the eye sits in the breech (cannon space,
-- from the barrel pivot), the barrel itself is hidden for us, and a round scope darkens the edges.
local EYE = Vector3.new(0, 4, 1) -- (high enough that the bow deck stays below the scope)
local FOV_WIDE, FOV_ZOOM = 48, 16 -- zoom: hold right mouse / LT, or the ZOOM button on touch
local LOCK_PX = 70 -- aim assist reach on screen (pixels, plus the monster's own size)

local active = false

function NetCannon.isActive(): boolean
	return active
end

local function snap(): any
	return State.snapshot or {}
end

local function rankCap(): number
	return Stats.rankCap(snap().rank or 1)
end

-- the airborne leap nearest a screen point, within reach of this rank (nil = none close enough)
local function pick(screen: Vector2, idx: number): Lane.Leap?
	local cam = workspace.CurrentCamera
	local cap = rankCap()
	local range = Stats.cannonRange(snap().rank or 1)
	local muzzle = Lane.muzzle(idx)
	local t = workspace:GetServerTimeNow()
	local best, bestD = nil, math.huge
	for _, leap in LaneView.live() do
		if leap.sea <= cap then
			local p = Lane.position(leap, t)
			if Lane.distOut(p) <= range + 8 then
				local v, on = cam:WorldToViewportPoint(p)
				if on then
					local depth = math.max(1, v.Z)
					local px = Lane.radius(leap) * cam.ViewportSize.Y / (2 * math.tan(math.rad(cam.FieldOfView) / 2) * depth)
					local d = (Vector2.new(v.X, v.Y) - screen).Magnitude
					-- only if the net can still reach it before it dives
					if d < LOCK_PX + px and d < bestD and Lane.intercept(leap, muzzle, t + 0.1) then
						best, bestD = leap, d
					end
				end
			end
		end
	end
	return best
end

-- hide the rest of the game while manning (HUD, prompts, our own body); returns the undo
local function hideWorld(char: Model?): () -> ()
	local hidden: { ScreenGui } = {}
	for _, g in player.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled and g.Name ~= "NetCannonUI" then
			table.insert(hidden, g)
			g.Enabled = false
		end
	end
	local oldMax = ProximityPromptService.MaxPromptsVisible
	ProximityPromptService.MaxPromptsVisible = 0
	local faded: { BasePart } = {}
	local tags: { BillboardGui } = {}
	if char then
		for _, d in char:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(faded, d)
			elseif d:IsA("BillboardGui") and d.Enabled then
				d.Enabled = false -- (our name tag: VIP CAPTAIN ...)
				table.insert(tags, d)
			end
		end
	end
	local keep = RunService.RenderStepped:Connect(function()
		for _, p in faded do
			p.LocalTransparencyModifier = 1
		end
	end)
	return function()
		keep:Disconnect()
		for _, g in tags do
			if g.Parent then
				g.Enabled = true
			end
		end
		for _, p in faded do
			if p.Parent then
				p.LocalTransparencyModifier = 0
			end
		end
		for _, g in hidden do
			if g.Parent then
				g.Enabled = true
			end
		end
		ProximityPromptService.MaxPromptsVisible = oldMax
	end
end

-- a die face: "x1", "x1.5", "x2", "x3"
local function faceText(v: number): string
	return "x" .. (if v == math.floor(v) then tostring(v) else string.format("%.1f", v))
end

-- the two luck dice over the netted monster: they tumble, land one after the other, then the total
local function rollDice(gui: ScreenGui, result: any, at: number)
	local holder = UI.new("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(300, 150),
		Position = UDim2.fromScale(0.5, 0.3),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Parent = gui,
	})
	local dice = {}
	for i = 1, 2 do
		local box = UI.new("Frame", {
			BackgroundColor3 = C.Cream,
			Size = UDim2.fromOffset(92, 92),
			Position = UDim2.fromOffset(if i == 1 then 50 else 160, 0),
			Visible = false,
			Parent = holder,
		}, { UI.corner(18), UI.stroke(4, C.Ink) })
		local face = UI.label({ Dark = true, Text = "x1", Size = UDim2.fromScale(0.86, 0.6), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Parent = box })
		dice[i] = { box = box, face = face }
	end
	local total = UI.new("Frame", {
		BackgroundColor3 = C.Duck,
		Size = UDim2.fromOffset(240, 46),
		Position = UDim2.fromOffset(30, 104),
		Visible = false,
		Parent = holder,
	}, { UI.corner(14), UI.stroke(3, C.Ink) })
	local mult = result.dice[1] * result.dice[2]
	UI.label({ Dark = true, Text = "LUCK " .. faceText(mult), Size = UDim2.fromScale(0.9, 0.78), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Parent = total })
	task.spawn(function()
		task.wait(math.max(0, at - workspace:GetServerTimeNow()))
		if not holder.Parent then
			return
		end
		local faces = Config.CANNON.dice
		for i = 1, 2 do
			dice[i].box.Visible = true
			UI.bounceIn(dice[i].box)
		end
		-- tumble, then settle: die 1 first, die 2 a beat later
		local t0 = os.clock()
		while os.clock() - t0 < 0.75 and holder.Parent do
			for i = 1, 2 do
				if os.clock() - t0 < 0.4 + i * 0.17 then
					dice[i].face.Text = faceText(faces[math.random(1, #faces)])
					dice[i].box.Rotation = math.random(-14, 14)
				elseif dice[i].box.Rotation ~= 0 then
					dice[i].box.Rotation = 0
					dice[i].face.Text = faceText(result.dice[i])
					dice[i].box.BackgroundColor3 = if result.dice[i] >= 3 then C.Duck elseif result.dice[i] >= 2 then C.Foam else C.Cream
					UI.pop(dice[i].box, 1.25)
					Sound.play("Click", 0.6, 0.9 + i * 0.2)
				end
			end
			task.wait(0.06)
		end
		for i = 1, 2 do
			dice[i].box.Rotation = 0
			dice[i].face.Text = faceText(result.dice[i])
		end
		total.Visible = true
		UI.bounceIn(total)
		if mult >= 4 then
			Sound.play("DiveGem", 0.6, 1)
		end
		task.wait(1.2)
		UI.shrinkOut(holder, 0.25, function()
			holder:Destroy()
		end)
	end)
end

-- the CAUGHT card once the monster lands on the ship
local function caughtCard(gui: ScreenGui, result: any, at: number)
	task.delay(math.max(0, at - workspace:GetServerTimeNow()), function()
		if not gui.Parent then
			return
		end
		local stars = math.min(result.stars, #Config.RARITY)
		local rarity = Config.RARITY[stars]
		local card = UI.new("Frame", {
			BackgroundColor3 = UI.Theme.Slate,
			Size = UDim2.fromOffset(380, 118),
			Position = UDim2.new(0.5, 0, 0, 96),
			AnchorPoint = Vector2.new(0.5, 0),
			Parent = gui,
		}, { UI.corner(20), UI.stroke(4, C.Ink) })
		local strip = UI.new("Frame", { BackgroundColor3 = rarity.color, Size = UDim2.new(1, 0, 0, 34), Parent = card }, { UI.corner(20), UI.stroke(3, C.Ink) })
		local title = (if result.starUp then "STAR UP! " else "") .. "CAUGHT " .. string.upper(rarity.name)
		UI.label({ Text = title, Size = UDim2.new(1, -20, 0, 28), Position = UDim2.fromOffset(10, 3), Parent = strip })
		local name = Config.MONSTERS[result.sp] and Config.MONSTERS[result.sp].name or result.sp
		local v = if result.v then string.upper(result.v) .. " " else ""
		UI.label({ Text = v .. string.upper(name), Size = UDim2.new(1, -24, 0, 38), Position = UDim2.fromOffset(12, 40), Parent = card })
		UI.label({
			Text = "LV " .. result.lvl .. "   " .. string.rep("*", result.stars),
			TextColor3 = rarity.color,
			Size = UDim2.new(1, -24, 0, 30),
			Position = UDim2.fromOffset(12, 80),
			Parent = card,
		})
		UI.bounceIn(card)
		Sound.play(if result.stars >= 3 then "Hatch" else "EggPop", 0.7, 1)
		task.wait(2.2)
		UI.shrinkOut(card, 0.25, function()
			card:Destroy()
		end)
	end)
end

local function buildUi(): any
	local gui = UI.new("ScreenGui", { Name = "NetCannonUI", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 50, Parent = player.PlayerGui })
	local scale = UI.new("UIScale", { Parent = gui })
	Platform.bindScale(gui, scale)
	-- the scope: a round window (a huge outer stroke darkens everything outside it), a gold rim and
	-- thin cross hairs right across it
	local scope = UI.new("Frame", {
		Name = "Scope",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(0.94, 0.94),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = 0,
		Parent = gui,
	}, { UI.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	UI.new("UIStroke", { Thickness = 4000, Color = Color3.fromRGB(6, 12, 24), Transparency = 0.04, Parent = scope })
	local rim = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 0, Parent = scope }, { UI.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	UI.new("UIStroke", { Thickness = 7, Color = C.Duck, Parent = rim })
	for _, horiz in { true, false } do
		UI.new("Frame", {
			BackgroundColor3 = C.Ink,
			BackgroundTransparency = 0.35,
			BorderSizePixel = 0,
			Size = if horiz then UDim2.new(1, 0, 0, 2) else UDim2.new(0, 2, 1, 0),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			ZIndex = 0,
			Parent = scope,
		})
	end
	local cross = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(64, 64), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Parent = gui })
	for _, r in { { 0, -18, 3, 14 }, { 0, 18, 3, 14 }, { -18, 0, 14, 3 }, { 18, 0, 14, 3 } } do
		UI.new(
			"Frame",
			{ BackgroundColor3 = C.Cream, BorderSizePixel = 0, Size = UDim2.fromOffset(r[3], r[4]), Position = UDim2.new(0.5, r[1], 0.5, r[2]), AnchorPoint = Vector2.new(0.5, 0.5), Parent = cross },
			{ UI.stroke(1.5, C.Ink) }
		)
	end
	local ring = UI.new(
		"Frame",
		{ BackgroundTransparency = 1, Size = UDim2.fromOffset(52, 52), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Parent = cross },
		{ UI.corner(26) }
	)
	local ringStroke = UI.new("UIStroke", { Thickness = 3, Color = C.Duck, Parent = ring })
	-- the lock: a gold ring that sits on the monster the net will go for
	local lock = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(80, 80), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, Parent = gui }, { UI.corner(40) })
	UI.new("UIStroke", { Thickness = 4, Color = C.Duck, Parent = lock })
	local lockName = UI.label({ Text = "", Size = UDim2.fromOffset(220, 26), Position = UDim2.new(0.5, 0, 0, -8), AnchorPoint = Vector2.new(0.5, 1), Parent = lock })
	local leave = UI.button({ Text = "LEAVE", Variant = "coral", Size = UDim2.fromOffset(150, 56), Position = UDim2.new(1, -24, 1, -24), AnchorPoint = Vector2.new(1, 1), Parent = gui })
	local mode = Platform.mode()
	local fire: GuiObject? = nil
	if mode == "touch" or mode == "pad" then
		fire = UI.button({ Text = "FIRE", Variant = "duck", Size = UDim2.fromOffset(150, 150), Position = UDim2.new(1, -40, 1, -100), AnchorPoint = Vector2.new(1, 1), Parent = gui })
	end
	local zoom: GuiObject? = nil
	if mode == "touch" then
		zoom = UI.button({ Text = "ZOOM", Variant = "water", Size = UDim2.fromOffset(130, 62), Position = UDim2.new(1, -50, 1, -270), AnchorPoint = Vector2.new(1, 1), Parent = gui })
	end
	local info = UI.label({ Text = "", Size = UDim2.fromOffset(560, 34), Position = UDim2.new(0.5, 0, 1, -24), AnchorPoint = Vector2.new(0.5, 1), Parent = gui })
	return { gui = gui, scope = scope, cross = cross, ringStroke = ringStroke, lock = lock, lockName = lockName, leave = leave, fire = fire, zoom = zoom, info = info }
end

-- a short message at the bottom of the cannon screen
local function say(ui: any, text: string, color: Color3?)
	ui.info.Text = text
	ui.info.TextColor3 = color or C.Cream
	local token = {}
	ui.sayToken = token
	task.delay(2.2, function()
		if ui.sayToken == token and ui.info.Parent then
			ui.info.Text = ""
		end
	end)
end

function NetCannon.enter()
	if active then
		return
	end
	local idx = player:GetAttribute("Ship") :: number?
	if not idx then
		return
	end
	active = true
	local cam = workspace.CurrentCamera
	local base = Lane.cannonCf(idx)
	local cannonModel: Model? = nil
	for _, m in workspace:GetDescendants() do
		if m.Name == "NetCannon" and m:GetAttribute("ShipIndex") == idx then
			cannonModel = m :: Model
			break
		end
	end
	local barrel = if cannonModel then cannonModel:FindFirstChild("Barrel") :: Model? else nil
	local barrelPivot = if barrel then barrel:GetPivot() else nil
	local yaw, pitch = 0, math.rad(-3)
	local lastShot, reload = -math.huge, Stats.reloadSeconds(snap().cannon)
	local kick = 0
	local target: Lane.Leap? = nil
	local touch = Platform.mode() == "touch"
	local conns: { RBXScriptConnection } = {}
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local oldSpeed, oldJump = 16, 50
	if hum then
		oldSpeed, oldJump = hum.WalkSpeed, hum.JumpPower
		hum.WalkSpeed, hum.JumpPower = 0, 0
	end
	-- the mini cannon leaves your back and grows into the big one, then the scope comes up
	Remotes.event("Manning"):FireServer(true)
	if cannonModel then
		CannonDeploy.set(cannonModel, true)
		task.wait(0.85)
	end
	local restore = hideWorld(char)
	-- the cannon's own floating name would sit right in the view
	local signs: { BillboardGui } = {}
	if cannonModel then
		for _, d in cannonModel:GetDescendants() do
			if d:IsA("BillboardGui") and d.Enabled then
				d.Enabled = false
				table.insert(signs, d)
			end
		end
	end
	local oldFov = cam.FieldOfView
	cam.CameraType = Enum.CameraType.Scriptable
	local ui = buildUi()

	-- how far this rank reaches: a gold line across the lane, and a grey one where the next rank goes
	local function rangeLine(dist: number, color: Color3, transparency: number): BasePart
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Material = Enum.Material.Neon
		p.Color = color
		p.Transparency = transparency
		p.Size = Vector3.new(Config.LANE.halfWidth * 2, 0.2, 1.6)
		p.CFrame = CFrame.new(Config.lanePoint(0, dist, Config.SEA_LEVEL + 0.4))
		p.Parent = cam
		return p
	end
	local reach = rangeLine(Stats.cannonRange(snap().rank or 1), C.Duck, 0.25)

	local function stop()
		if not active then
			return
		end
		active = false
		for _, c in conns do
			c:Disconnect()
		end
		reach:Destroy()
		ui.gui:Destroy()
		restore()
		for _, g in signs do
			if g.Parent then
				g.Enabled = true
			end
		end
		if barrel and barrelPivot and barrel.Parent then
			barrel:PivotTo(barrelPivot)
		end
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
		cam.CameraType = Enum.CameraType.Custom
		cam.FieldOfView = oldFov
		-- and back onto your back it goes
		Remotes.event("Manning"):FireServer(false)
		if cannonModel then
			CannonDeploy.set(cannonModel, false)
		end
		if hum and hum.Parent then
			hum.WalkSpeed, hum.JumpPower = oldSpeed, oldJump
			cam.CameraSubject = hum
		end
	end

	-- The chase: after a locked shot the camera follows the net out to the monster, watches the
	-- slow-motion dice there, then swings back to the scope. nil = in the scope.
	-- { leap, from, to, t, tl, back } (back = when to return; server time)
	local chase: any = nil
	local blending = false -- easing the camera between the scope and the chase
	local flash = UI.new("Frame", { BackgroundColor3 = Color3.fromRGB(255, 244, 214), BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 20, Parent = ui.gui })

	-- fire at a leap (or the water under the crosshair)
	local function fire(at: Lane.Leap?)
		if not active or chase then
			return
		end
		if os.clock() - lastShot < reload then
			Sound.play("Click", 0.4, 0.7)
			return
		end
		lastShot = os.clock()
		kick = 1
		Sound.play("NetCannon" .. ((cannonModel and cannonModel:GetAttribute("Tier")) or 1), 0.9)
		local leapId = if at then at.id else nil
		-- the water point under the crosshair (for a miss)
		local ray = cam:ViewportPointToRay(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
		local aim = ray.Origin + ray.Direction * 300
		if ray.Direction.Y < -0.001 then
			aim = ray.Origin + ray.Direction * ((Config.SEA_LEVEL - ray.Origin.Y) / ray.Direction.Y)
		end
		-- BOOM: the blast out of the muzzle, a white flash on screen, and the net is away at once
		local muzzle = Lane.muzzle(idx)
		local t = workspace:GetServerTimeNow()
		local tl = if at then Lane.intercept(at, muzzle, t) else nil
		local to = if at and tl then Lane.position(at, tl) else aim
		if not tl then
			local d = math.clamp(Lane.distOut(aim), 5, Stats.cannonRange(snap().rank or 1))
			to = Config.lanePoint(aim.X, d, Config.SEA_LEVEL)
			tl = t + Lane.flightTime(muzzle, to)
		end
		local fly = (to - muzzle).Unit
		LaneView.blast(muzzle + fly * 12, fly, true) -- (out in front, so the smoke doesn't bury our own view)
		flash.BackgroundTransparency = 0.25
		UI.tween(flash, 0.3, { BackgroundTransparency = 1 })
		local shot = LaneView.localShot(muzzle, to, t, tl :: number)
		-- LOCKED: the ring snaps onto the monster as the net leaves, and the camera chases it
		if at then
			chase = { leap = at, from = muzzle, to = to, t = t, tl = tl, back = (tl :: number) + Config.CANNON.holdSeconds }
			blending = true
			ui.lockName.Text = "LOCKED!"
			ui.lockName.TextColor3 = C.Coral
			UI.pop(ui.lock, 1.5)
			Sound.play("DiveRing", 0.5, 1.3)
		end
		task.spawn(function()
			local ok, res = pcall(function()
				return Remotes.func("NetFire"):InvokeServer(leapId, aim)
			end)
			if not ok or type(res) ~= "table" or not active then
				return
			end
			if res.ok and not res.hit and chase then
				-- the server says it got away: the net splashes where it says, back to the scope
				shot.to, shot.tl = res.to, res.tl
				chase = nil
				blending = true
			elseif res.ok and res.hit and chase then
				chase.to, chase.tl, chase.t = res.to, res.tl, res.t
				chase.back = res.tl + Config.CANNON.holdSeconds
			end
			if not res.ok then
				LaneView.cancelShot(shot)
				if chase then
					chase = nil
					blending = true
				end
				lastShot = -math.huge
				if res.reason == "full" then
					say(ui, "YOUR SHIP IS FULL! SELL OR FUSE TO MAKE ROOM", C.Coral)
				elseif res.reason == "far" then
					say(ui, "STAND AT YOUR CANNON", C.Coral)
				elseif res.reason == "reload" then
					lastShot = os.clock() - reload + (res.wait or 0)
				end
				return
			end
			reload = res.reload or reload
			if res.hit and res.result then
				rollDice(ui.gui, res.result, res.tl)
				caughtCard(ui.gui, res.result, res.tl + Config.CANNON.reelSeconds)
			elseif at then
				say(ui, "MISSED! LEAD IT A LITTLE", C.CreamDark)
			end
		end)
	end

	ui.leave.Activated:Connect(stop)
	local zoomed, zoomToggle = false, false
	local fov = FOV_WIDE
	if ui.zoom then
		(ui.zoom :: any).Activated:Connect(function()
			zoomToggle = not zoomToggle
			Sound.play("Click", 0.5, if zoomToggle then 1.2 else 0.9)
		end)
	end
	-- hide our own barrel: we are looking out of it
	local barrelParts: { BasePart } = {}
	if barrel then
		for _, p in barrel:GetDescendants() do
			if p:IsA("BasePart") then
				table.insert(barrelParts, p)
				p.LocalTransparencyModifier = 1
			end
		end
	end
	table.insert(
		conns,
		{
			Disconnect = function()
				for _, p in barrelParts do
					p.LocalTransparencyModifier = 0
				end
			end,
		} :: any
	)
	if ui.fire then
		(ui.fire :: any).Activated:Connect(function()
			fire(target)
		end)
	end

	pcall(function()
		game:GetService("GamepadService"):DisableGamepadCursor()
	end)
	local dragged = 0
	table.insert(
		conns,
		UserInputService.InputChanged:Connect(function(input, processed)
			local z = fov / FOV_WIDE -- zoomed in: slower, finer aim
			if input.UserInputType == Enum.UserInputType.MouseMovement and Platform.mode() ~= "pad" then
				yaw -= input.Delta.X * MOUSE_SENS * z
				pitch -= input.Delta.Y * MOUSE_SENS * z
			elseif input.UserInputType == Enum.UserInputType.Touch and not processed then
				yaw -= input.Delta.X * TOUCH_SENS * z
				pitch -= input.Delta.Y * TOUCH_SENS * z
				dragged += input.Delta.Magnitude
			end
			yaw = math.clamp(yaw, -YAW_MAX, YAW_MAX)
			pitch = math.clamp(pitch, PITCH_MIN, PITCH_MAX)
		end)
	)
	table.insert(
		conns,
		UserInputService.InputBegan:Connect(function(input, processed)
			if processed then
				return
			end
			local k = input.KeyCode
			if input.UserInputType == Enum.UserInputType.Touch then
				dragged = 0
			elseif input.UserInputType == Enum.UserInputType.MouseButton1 or k == Enum.KeyCode.ButtonR2 or k == Enum.KeyCode.ButtonA then
				fire(target)
			elseif k == Enum.KeyCode.Space or k == Enum.KeyCode.ButtonB then
				stop()
			end
		end)
	)
	-- touch: a tap (not a drag) fires at the monster under the finger
	table.insert(
		conns,
		UserInputService.InputEnded:Connect(function(input, processed)
			if processed or input.UserInputType ~= Enum.UserInputType.Touch or dragged > 14 then
				return
			end
			local at = pick(Vector2.new(input.Position.X, input.Position.Y + 0), idx)
			if at then
				fire(at)
			end
		end)
	)
	if hum then
		table.insert(conns, hum.Died:Connect(stop))
	end
	-- Studio testing only: changing the DevFire attribute fires at whatever is locked right now
	if RunService:IsStudio() then
		table.insert(
			conns,
			player:GetAttributeChangedSignal("DevFire"):Connect(function()
				if target then
					fire(target)
				end
			end)
		)
	end

	table.insert(
		conns,
		RunService.RenderStepped:Connect(function(dt)
			local sx, sy = 0, 0
			for _, st in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
				if st.KeyCode == Enum.KeyCode.Thumbstick2 then
					sx, sy = st.Position.X, st.Position.Y
				end
			end
			local function ease(v: number): number
				local a = math.abs(v)
				if a < 0.25 then
					return 0
				end
				local u = (a - 0.25) / 0.75
				return math.sign(v) * u * u
			end
			sx, sy = ease(sx), ease(sy)
			if sx ~= 0 or sy ~= 0 then
				yaw = math.clamp(yaw - sx * PAD_SPEED * dt, -YAW_MAX, YAW_MAX)
				pitch = math.clamp(pitch + sy * PAD_SPEED * dt * 0.5, PITCH_MIN, PITCH_MAX)
			end
			if cam.CameraType ~= Enum.CameraType.Scriptable then
				cam.CameraType = Enum.CameraType.Scriptable -- (something reset it: take it back)
			end
			if not touch then
				UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
				UserInputService.MouseIconEnabled = false
			end
			kick = math.max(0, kick - dt * 3)
			local now = workspace:GetServerTimeNow()
			if chase and now > chase.back then
				chase = nil -- the dice are done: back to the scope while it reels in
				blending = true
			end
			-- the scope: first person from the breech, turning with the cannon (a shake on firing)
			local turn = base * CFrame.Angles(0, yaw, 0)
			local pivotPos = (base * CFrame.new(0, Config.REDO.cannon.Y, 0)).Position
			local aimRot = (turn - turn.Position) * CFrame.Angles(pitch, 0, 0)
			local shake = if kick > 0 then CFrame.Angles((math.random() - 0.5) * kick * 0.04, (math.random() - 0.5) * kick * 0.04, 0) else CFrame.identity
			local want: CFrame
			local wantFov: number
			if chase then
				local u = math.clamp((now - chase.t) / math.max(0.05, chase.tl - chase.t), 0, 1)
				local mon = if now < chase.tl then Lane.position(chase.leap, now) else Lane.position(chase.leap, chase.tl + (now - chase.tl) * 0.12)
				if u < 1 then
					-- riding just behind the net, looking at the monster
					local ball = Lane.netPoint(chase.from, chase.to, u)
					local back = (ball - chase.from).Unit
					if back.Magnitude ~= back.Magnitude then
						back = -Vector3.zAxis
					end
					local eye = ball - back * 16 + Vector3.new(0, 5, 0)
					want = CFrame.lookAt(eye, mon)
				else
					-- close on the netted monster, from the ship's side, while the dice roll
					local r = Lane.radius(chase.leap)
					local toShip = (chase.from - mon) * Vector3.new(1, 0, 1)
					toShip = if toShip.Magnitude > 0.01 then toShip.Unit else Vector3.zAxis
					local eye = mon + toShip * (10 + r * 4) + Vector3.new(0, 3 + r, 0)
					want = CFrame.lookAt(eye, mon)
				end
				wantFov = 55
			else
				want = CFrame.new(pivotPos) * aimRot * CFrame.new(EYE.X, EYE.Y, EYE.Z + kick * 0.6) * shake
				zoomed = zoomToggle or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
				for _, st in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
					if st.KeyCode == Enum.KeyCode.ButtonL2 and st.Position.Z > 0.5 then
						zoomed = true
					end
				end
				wantFov = (if zoomed then FOV_ZOOM else FOV_WIDE) + kick * 6
			end
			if blending then
				local a = 1 - math.exp(-dt * 9)
				cam.CFrame = cam.CFrame:Lerp(want, a)
				if (cam.CFrame.Position - want.Position).Magnitude < 0.4 and cam.CFrame.LookVector:Dot(want.LookVector) > 0.999 then
					blending = false
				end
			else
				cam.CFrame = want
			end
			fov += (wantFov - fov) * (1 - math.exp(-dt * 12))
			cam.FieldOfView = fov
			local scopeOn = not chase and not blending
			ui.scope.Visible = scopeOn
			ui.cross.Visible = scopeOn
			-- the barrel follows the aim (seen by us only after leaving; hidden while looking out of it)
			if barrel and barrelPivot then
				barrel:PivotTo(CFrame.new(barrelPivot.Position) * aimRot * CFrame.new(0, 0, kick * 0.8))
			end
			-- aim assist: lock onto the leap nearest the crosshair (during a chase: the locked one)
			local centre = cam.ViewportSize / 2
			target = if chase then nil else pick(centre, idx)
			local shown = if chase then chase.leap else target
			if shown and not (chase and now > chase.tl) then
				-- (raised to the middle of its body: the model stands on its leap point)
				local v, on = cam:WorldToViewportPoint(Lane.position(shown, now) + Vector3.new(0, Lane.radius(shown) * 0.8, 0))
				ui.lock.Visible = on
				ui.lock.Position = UDim2.fromOffset(v.X, v.Y)
				if not chase then
					local m = Config.MONSTERS[shown.sp]
					ui.lockName.Text = string.upper(if m then m.name else shown.sp)
					ui.lockName.TextColor3 = Config.RARITY[math.min(shown.stars, #Config.RARITY)].color
				end
			else
				ui.lock.Visible = false
			end
			-- reload ring: grey while loading, gold when ready
			local r = math.clamp((os.clock() - lastShot) / reload, 0, 1)
			ui.ringStroke.Color = if r >= 1 then C.Duck else C.Muted
			ui.ringStroke.Transparency = if r >= 1 then 0 else 0.6 - r * 0.4
		end)
	)
end

function NetCannon.init()
	if not Config.REDO.world then
		return
	end
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		if prompt.Name ~= "CannonPrompt" then
			return
		end
		local model = prompt:FindFirstAncestor("NetCannon")
		if not model or model:GetAttribute("ShipIndex") ~= player:GetAttribute("Ship") then
			Hud.toast("Use the net cannon on your own cliff!", C.Coral)
			Sound.play("Click", 0.5, 0.7)
			return
		end
		NetCannon.enter()
	end)
end

return NetCannon
