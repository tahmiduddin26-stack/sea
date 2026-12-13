--!strict
local CAS = game:GetService("ContextActionService")
local RS = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Dive = require(Shared.CaveDive)
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)
local UI = require(script.Parent.UI)
local State = require(script.Parent.State)
local Hud = require(script.Parent.Hud)
local Menus = require(script.Parent.Menus)
local Sound = require(script.Parent.Sound)
local Platform = require(script.Parent.Platform)
local Scene = require(script.Parent.CaveDiveScene)
local PerfView = require(script.Parent.PerfView)
local PadStickers = require(script.Parent.PadStickers)
local View = {}
local player = Players.LocalPlayer
local C = UI.Colors
local active: any = nil
local rootGui: ScreenGui
local ACTION = "CaveDiveSteer"
local BOOST = "CaveDiveBoost"
local LEAVE = "CaveDiveLeave"
local TINTS = {
	Color3.fromRGB(169, 222, 197), Color3.fromRGB(196, 197, 231),
	Color3.fromRGB(177, 198, 246), Color3.fromRGB(160, 208, 228),
}
local function play(slot: string, fallback: string, volume: number?, pitch: number?, endPitch: number?)
	Sound.play(if Sound.has(slot) then slot else fallback, volume, pitch, endPitch)
end
local KEY = {
	[Enum.KeyCode.A] = -Vector2.xAxis, [Enum.KeyCode.Left] = -Vector2.xAxis, [Enum.KeyCode.DPadLeft] = -Vector2.xAxis,
	[Enum.KeyCode.D] = Vector2.xAxis, [Enum.KeyCode.Right] = Vector2.xAxis, [Enum.KeyCode.DPadRight] = Vector2.xAxis,
	[Enum.KeyCode.W] = Vector2.yAxis, [Enum.KeyCode.Up] = Vector2.yAxis, [Enum.KeyCode.DPadUp] = Vector2.yAxis,
	[Enum.KeyCode.S] = -Vector2.yAxis, [Enum.KeyCode.Down] = -Vector2.yAxis, [Enum.KeyCode.DPadDown] = -Vector2.yAxis,
}

local function remaining(): number
	return math.max(0, ((State.snapshot and State.snapshot.caveRefillAt) or 0) - State.now())
end

local function refillDisplay(parent: Instance, size: UDim2, pos: UDim2)
	local card = UI.panel({ Color = C.Deep, Radius = 14, Size = size, Position = pos, Parent = parent })
	local text = UI.label({ Text = "OXYGEN TANK READY", Size = UDim2.new(1, -14, 0.6, 0), Position = UDim2.fromOffset(7, 1), MaxText = 22, Parent = card })
	local trough = UI.new("Frame", { BackgroundColor3 = C.Ink, BorderSizePixel = 0, Size = UDim2.new(1, -24, 0.17, 0), Position = UDim2.new(0, 12, 0.72, 0), Parent = card }, { UI.corner(7) })
	local fill = UI.new("Frame", { BackgroundColor3 = Color3.fromRGB(102, 238, 205), BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Parent = trough }, { UI.corner(7) })
	local function update()
		local left = remaining()
		text.Text = if left > 0 then "Refilling oxygen tank · " .. Format.time(left) else "Oxygen tank ready!"
		fill.Size = UDim2.fromScale(1 - math.clamp(left / Dive.REFILL, 0, 1), 1)
	end
	update()
	local connection = RS.Heartbeat:Connect(update)
	card.Destroying:Once(function() connection:Disconnect() end)
	return card
end

function View.open()
	if active then return end
	task.spawn(function() State.action("CaveDiveVisit") end)
	local _, body = Menus.openWindow("Cave Rush", Vector2.new(585, 394), C.Sea)
	UI.plank({ Text = "RARE EGG REWARD", Color = C.Gold, Size = UDim2.new(1, -80, 0, 54), Position = UDim2.fromOffset(40, 11), MaxText = 29, Parent = body })
	UI.label({ Text = "Steer through the gaps. Grab gems to charge Boost and bubbles for extra air. Reach the egg before time runs out!", TextWrapped = true, MaxText = 22, TextColor3 = C.Ink, Stroke = 0, Size = UDim2.new(1, -36, 0, 85), Position = UDim2.fromOffset(18, 75), Parent = body })
	refillDisplay(body, UDim2.new(1, -54, 0, 59), UDim2.fromOffset(27, 167))
	local button: TextButton
	local busy = false
	button = UI.button({ Text = "Start Dive", Size = UDim2.new(1, -68, 0, 57), Position = UDim2.new(0, 34, 1, -69), Color = C.Kelp, Parent = body }, function()
		if busy then return end
		local claim = State.snapshot and State.snapshot.caveEgg ~= nil
		if not claim and remaining() > 0 then
			Menus.prompt("Product", "CaveRefill")
			return
		end
		busy = true
		local ok, msg = State.action(if claim then "CaveDiveClaim" else "CaveDiveStart")
		busy = false
		if msg then Hud.toast(msg, if ok then C.Kelp else C.Coral) end
	end)
	-- while the tank refills, the button refills it now for Robux
	local function text()
		UI.setText(button, if State.snapshot and State.snapshot.caveEgg then "Collect Cave Egg" elseif remaining() > 0 then "Refill now · R$" .. Config.PRODUCTS.CaveRefill.price else "Start Dive")
	end
	text()
	local conn = RS.Heartbeat:Connect(text)
	body.Destroying:Once(function() conn:Disconnect() end)
end

local function start(packet: any)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local camera = workspace.CurrentCamera
	if not char or not root or not camera then return end
	Menus.close()
	local route = Dive.course(packet.seed)
	local view = Scene.new(packet.origin, route, char, packet.seed)
	local priorFov, priorType, priorSubject = camera.FieldOfView, camera.CameraType, camera.CameraSubject
	local priorHud = rootGui.Enabled
	rootGui.Enabled = false
	State.cinematic = true
	local touchGui = player.PlayerGui:FindFirstChild("TouchGui") :: ScreenGui?
	local previousTouch = touchGui and touchGui.Enabled
	if touchGui then touchGui.Enabled = false end
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 76
	local gui = UI.new("ScreenGui", { Name = "CaveDiveUI", DisplayOrder = 28, ResetOnSpawn = false, Parent = player.PlayerGui })
	local mobile = PerfView.mobile or Platform.mode() == "touch"
	local screen = UI.new("Frame", { Name = "DiveCanvas", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui })
	-- a slim strip at the very top (it used to be a tall box that hid the cave): one line + a thin bar
	local panel = UI.panel({ Name = "RaceStatus", Color = C.Deep, Radius = 10, Size = UDim2.new(0.5, 0, 0, 36), Position = UDim2.new(0.5, 0, 0, 2), AnchorPoint = Vector2.new(0.5, 0), Parent = screen })
	UI.new("UISizeConstraint", { MaxSize = Vector2.new(280, 36), Parent = panel })
	local title = UI.label({ Text = "", Visible = false, Size = UDim2.fromOffset(1, 1), Parent = panel }) -- (kept for the code that sets it)
	local oxygen = UI.label({ Text = "", TextColor3 = Color3.fromRGB(112, 249, 232), MaxText = 17, Size = UDim2.new(1, -12, 0, 22), Position = UDim2.fromOffset(6, 2), Parent = panel })
	local track = UI.new("Frame", { BackgroundColor3 = C.Ink, BorderSizePixel = 0, Size = UDim2.new(1, -12, 0, 5), Position = UDim2.new(0, 6, 1, -8), Parent = panel }, { UI.corner(4) })
	local fill = UI.new("Frame", { BackgroundColor3 = C.Sea, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1), Parent = track }, { UI.corner(6) })
	local instruction = UI.label({ Text = "", MaxText = 17, Size = UDim2.new(0.9, 0, 0, 26), Position = UDim2.new(0.5, 0, 1, -6), AnchorPoint = Vector2.new(0.5, 1), Parent = screen })
	local meter = UI.panel({ Name = "BoostMeter", Color = C.Deep, Radius = 12, Size = UDim2.fromOffset(144, 48), Position = UDim2.new(0.5, 0, 1, -42), AnchorPoint = Vector2.new(0.5, 1), Parent = screen })
	local chargeLabel = UI.label({ Text = "", MaxText = 17, Size = UDim2.new(1, -12, 0, 22), Position = UDim2.fromOffset(6, 3), Parent = meter })
	local chargeTrack = UI.new("Frame", { BackgroundColor3 = C.Ink, Size = UDim2.new(1, -18, 0, 9), Position = UDim2.fromOffset(9, 31), Parent = meter }, { UI.corner(5) })
	local charge = UI.new("Frame", { BorderSizePixel = 0, BackgroundColor3 = C.Sea, Size = UDim2.fromScale(0, 1), Parent = chargeTrack }, { UI.corner(5) })
	local gems = UI.label({ Name = "GemCounter", Text = "0 GEMS", TextColor3 = C.Gold, MaxText = 17, Size = UDim2.fromOffset(120, 20), Position = UDim2.new(0.5, 0, 0, 41), AnchorPoint = Vector2.new(0.5, 0), Parent = screen })
	local count = UI.label({ Name = "Countdown", Text = "", TextColor3 = C.Gold, MaxText = 66, ZIndex = 5, Size = UDim2.new(0.82, 0, 0, 82), Position = UDim2.fromScale(0.5, 0.46), AnchorPoint = Vector2.new(0.5, 0.5), Parent = screen })
	local pop = UI.label({ Name = "RushCue", Text = "", TextColor3 = C.Gold, MaxText = 30, ZIndex = 5, Size = UDim2.new(0.85, 0, 0, 42), Position = UDim2.new(0.5, 0, 0, 86), AnchorPoint = Vector2.new(0.5, 0.5), Parent = screen })
	local popStroke = pop:FindFirstChildOfClass("UIStroke") :: UIStroke
	local edge = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 4, Visible = false, Parent = screen })
	local edgeStroke = UI.new("UIStroke", { Thickness = if mobile then 5 else 8, Transparency = 1, Parent = edge })
	local streaks: { Frame } = {}
	for _ = 1, if mobile then 9 else 17 do
		table.insert(streaks, UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0, BackgroundColor3 = Color3.fromRGB(156, 240, 255), BackgroundTransparency = 1, Parent = screen }, { UI.corner(5) }))
	end
	local results = UI.panel({ Name = "FinalScore", Color = C.Deep, Radius = 16, Size = UDim2.new(0.88, 0, 0, 113), Position = UDim2.new(0.5, 0, 1, -9), AnchorPoint = Vector2.new(0.5, 1), Visible = false, Parent = screen })
	UI.new("UISizeConstraint", { MaxSize = Vector2.new(360, 113), Parent = results })
	local stars = UI.label({ Text = "", TextColor3 = C.Gold, MaxText = 30, Size = UDim2.new(1, -12, 0, 29), Position = UDim2.fromOffset(6, 4), Parent = results })
	local score = UI.label({ Text = "", MaxText = 15, TextWrapped = true, Size = UDim2.new(1, -12, 0, 44), Position = UDim2.fromOffset(6, 33), Parent = results })
	local delivery = UI.label({ Text = "", MaxText = 14, TextWrapped = true, TextColor3 = Color3.fromRGB(146, 244, 218), Size = UDim2.new(1, -12, 0, 31), Position = UDim2.fromOffset(6, 77), Parent = results })
	local conns: { RBXScriptConnection } = {}
	local steeringKeys: { Enum.KeyCode } = { Enum.KeyCode.Thumbstick1 }
	local keys: { [Enum.KeyCode]: Vector2 } = {}
	local remote = Remotes.event("CaveDive")
	local session = {
		deadline = packet.deadline, along = 0, offset = Vector2.zero, got = nil :: any, hitAt = -10,
		at = packet.goAt, speed = 0, meter = 0, gems = 0, combo = 1, wall = route[1].at - Dive.WALL_BUFFER,
		popAt = -10, shakeAt = -10, edgeAt = -10, gemAt = -10, boostAt = -10, predictedBoost = -10,
	}
	local function requestBoost()
		if session.meter >= 100 and session.speed > 0 and session.speed <= Dive.SWIM_SPEED and not session.got then
			session.predictedBoost = workspace:GetServerTimeNow()
			remote:FireServer("boost")
		end
	end
	CAS:BindActionAtPriority(BOOST, function(_, state)
		if state == Enum.UserInputState.Begin then requestBoost() end
		return Enum.ContextActionResult.Sink
	end, false, 3100, Enum.KeyCode.Space, Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift, Enum.KeyCode.ButtonR2)
	local stick = Vector2.zero
	for k in KEY do table.insert(steeringKeys, k) end
	CAS:BindActionAtPriority(ACTION, function(_, state, input)
		if input.KeyCode == Enum.KeyCode.Thumbstick1 then
			local v = Vector2.new(input.Position.X, input.Position.Y)
			stick = if state ~= Enum.UserInputState.End and state ~= Enum.UserInputState.Cancel and v.Magnitude > 0.2 then v else Vector2.zero
		else
			keys[input.KeyCode] = if state == Enum.UserInputState.Begin then KEY[input.KeyCode] else nil
		end
		return Enum.ContextActionResult.Sink
	end, false, 3100, table.unpack(steeringKeys))
	local boost = UI.button({ Name = "TouchBoost", Text = "BOOST", Color = C.Sea, Size = UDim2.fromOffset(92, 52), Position = UDim2.new(1, -10, 1, -45), AnchorPoint = Vector2.new(1, 1), Visible = false, Selectable = false, Parent = screen }, requestBoost)
	PadStickers.attach(boost, Enum.KeyCode.ButtonR2, { keep = true, size = 28 })
	local leave = UI.button({ Text = "Leave", Color = C.Coral, Size = UDim2.fromOffset(72, 33), Position = UDim2.new(1, -8, 0, 82), AnchorPoint = Vector2.new(1, 0), Parent = screen }, function() State.action("CaveDiveLeave") end)
	PadStickers.attach(leave, Enum.KeyCode.ButtonB, { keep = true, size = 25 })
	CAS:BindActionAtPriority(LEAVE, function(_, state)
		if state == Enum.UserInputState.Begin then State.action("CaveDiveLeave") end
		return Enum.ContextActionResult.Sink
	end, false, 3100, Enum.KeyCode.ButtonB)
	leave.Name = "LeaveDive"
	local thumb = UI.new("Frame", { BackgroundColor3 = C.Deep, BackgroundTransparency = 0.44, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(72, 72), Visible = false, Parent = screen }, { UI.corner(40), UI.stroke(2) })
	local knob = UI.new("Frame", { BackgroundColor3 = C.Sea, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(27, 27), Position = UDim2.fromScale(0.5, 0.5), Parent = thumb }, { UI.corner(16) })
	local touch: InputObject? = nil
	local touchStart = Vector2.zero
	local drag = Vector2.zero
	local function releaseTouch()
		touch, drag, thumb.Visible = nil, Vector2.zero, false
	end
	table.insert(conns, UIS.InputBegan:Connect(function(input, processed)
		if processed or touch or input.UserInputType ~= Enum.UserInputType.Touch or Platform.mode() ~= "touch" or session.got then return end
		touch = input
		touchStart = Vector2.new(input.Position.X, input.Position.Y)
		local point = touchStart - screen.AbsolutePosition
		thumb.Visible, thumb.Position = true, UDim2.fromOffset(point.X, point.Y)
		knob.Position = UDim2.fromScale(0.5, 0.5)
	end))
	table.insert(conns, UIS.InputChanged:Connect(function(input)
		if input ~= touch then return end
		local delta = (Vector2.new(input.Position.X, input.Position.Y) - touchStart) / 55
		if delta.Magnitude > 1 then delta = delta.Unit end
		drag = Vector2.new(delta.X, -delta.Y)
		knob.Position = UDim2.new(0.5, delta.X * 24, 0.5, delta.Y * 24)
	end))
	table.insert(conns, UIS.InputEnded:Connect(function(input) if input == touch then releaseTouch() end end))
	table.insert(conns, UIS.WindowFocusReleased:Connect(function() table.clear(keys) stick = Vector2.zero releaseTouch() end))
	local grade = Instance.new("ColorCorrectionEffect")
	grade.TintColor = Color3.fromRGB(175, 226, 244)
	grade.Brightness = -0.065
	grade.Contrast = 0.07
	grade.Parent = Lighting
	local mutedBloom: { BloomEffect } = {}
	active = session
	local lastSent = 0
	local shown = 0
	local predicted = Vector2.zero
	local motion = Vector2.zero
	local camPos: Vector3? = nil
	local pose = Scene.pose(char)
	local theme, countdown, landmark = 0, "", 0
	local goPlayed = false
	local phase = 0
	local pos = root.Position
	local lastBumper = -10
	local function popup(message: string, color: Color3, now: number, flash: boolean?)
		pop.Text, pop.TextColor3, session.popAt = message, color, now
		if flash then edgeStroke.Color, session.edgeAt = color, now end
	end
	session.cue = function(kind: string, a: number?, b: number?)
		local now = workspace:GetServerTimeNow()
		if kind == "hit" then
			session.hitAt, session.shakeAt, session.speed, session.predictedBoost, session.boostAt = now, now, 0, -10, -10
			popup("−5 SECONDS OF AIR", C.Coral, now, true)
			play("DiveBonk", "Hit", 0.62, 0.84)
			view.cue(kind, nil, pos + Vector3.new(0, 0, -3.2))
		elseif kind == "gem" then
			session.gemAt = now
			view.cue(kind, a, pos)
			play("DiveGem", "Coin", 0.43, 0.9 + math.min(b or 0, 14) * 0.045)
		elseif kind == "air" then
			view.cue(kind, a, pos)
			popup("+4s AIR", C.Sea, now)
			play("DiveAir", "Splash", 0.42, 1.45)
		elseif kind == "ring" or kind == "boost" then
			session.boostAt = now
			if kind == "ring" then view.cue(kind, a, pos) end
			popup(if kind == "ring" then "SPEED RING!" else "BOOST!", Color3.fromRGB(87, 233, 255), now, true)
			play(if kind == "ring" then "DiveRing" else "DiveBoost", "Cannon", 0.4, if kind == "ring" then 1.2 else 0.92, 1.5)
		elseif kind == "perfect" then
			popup("PERFECT GAP!", C.Gold, now, true)
			play("DivePerfect", "ZoneChime", 0.42, 1.22)
		elseif kind == "clean" then
			play("DivePerfect", "ZoneChime", 0.25, 0.95)
		elseif kind == "combo" then
			task.delay(0.28, function()
				if active == session and not session.got and workspace:GetServerTimeNow() - session.hitAt > 0.35 then
					popup("COMBO ×" .. tostring(a), C.Gold, workspace:GetServerTimeNow())
					play("DiveCombo", "ZoneChime", 0.35, 1.45)
				end
			end)
		end
	end
	session.finish = function(result)
		session.got = result
		releaseTouch()
		for _, effect in Lighting:GetChildren() do
			if effect:IsA("BloomEffect") and effect.Enabled then
				table.insert(mutedBloom, effect)
				effect.Enabled = false
			end
		end
		title.Text = Config.MONSTERS[result.sp].name .. " Egg"
		delivery.Text = if result.held then "COLLECT AT THE CAVE ENTRANCE" else "EGG SENT TO YOUR SHIP"
		score.Text = string.format("%s  ·  %d gems  ·  %d %s\n+%s coins  ·  +%d pearls%s",
			Format.time(result.seconds), result.gems, result.hits, if result.hits == 1 then "hit" else "hits", Format.abbrev(result.coins), result.pearls,
			if result.spell then "  ·  " .. result.spell else "")
		play("Win", "Win", 0.68)
		edgeStroke.Color, session.edgeAt = C.Gold, result.at
	end
	RS:BindToRenderStep(ACTION, Enum.RenderPriority.Camera.Value + 3, function(dt)
		local now = workspace:GetServerTimeNow()
		local elapsed = now - packet.started
		local input = stick + drag
		for _, v in keys do input += v end
		if input.Magnitude > 1 then input = input.Unit end
		if now - lastSent > 0.08 and not session.got then
			lastSent = now
			remote:FireServer(input.X, input.Y)
		end
		local reveal = if session.got then math.max(0, now - session.got.at) else nil
		local entry = elapsed < Dive.ENTRY
		local playing = now >= packet.goAt and not reveal
		local mode = Platform.mode()
		local speed = session.speed
		if playing and now - session.predictedBoost < 0.15 then speed = Dive.SWIM_SPEED * Dive.BOOST_SPEED end
		local rushing = playing and (speed > Dive.SWIM_SPEED or now - session.boostAt < 0.14)
		if playing then
			local lead = math.clamp(now - session.at, 0, 0.13) * speed
			local limit = math.max(session.along, math.min(Dive.LENGTH, session.along + lead, session.wall or Dive.LENGTH))
			shown = math.min(limit, shown + math.max(speed, Dive.SWIM_SPEED) * dt + math.max(0, session.along - shown) * math.min(dt * 10, 1))
			motion = motion:Lerp(input, math.min(dt * 12, 1))
			-- move with your own input right away; the server's position is always a little old, so only pull
			-- towards it gently, and harder only when the two really disagree (a hit, a bump, lag)
			predicted = Dive.move(predicted, motion, dt)
			local err = (session.offset - predicted).Magnitude
			local pull = if err > 4 then dt * 8 elseif err > 1.5 then dt * 2.5 else dt * 0.6
			predicted = predicted:Lerp(session.offset, math.min(pull, 1))
			for _, section in route do
				if section.hazard == 1 and shown > section.at - Dive.WALL_BUFFER and shown < section.at + 2 then
					local delta = predicted - section.gap
					if delta.Magnitude > Dive.GAP_RADIUS - 0.86 then predicted = section.gap + delta.Unit * (Dive.GAP_RADIUS - 0.86) end
					break
				end
			end
			if now - lastBumper > 0.6 and predicted.Magnitude >= Dive.RADIUS - 2.15 and motion:Dot(predicted) > 5 then
				lastBumper = now
				view.cue("bumper", nil, Dive.pos(packet.origin, shown, predicted))
			end
		elseif reveal then
			shown, predicted, motion = Dive.LENGTH, Vector2.zero, Vector2.zero
		end
		pos = if entry then Dive.entryPosition(packet.origin, elapsed) else Dive.pos(packet.origin, shown, predicted)
		root.CFrame = Dive.diverFrame(pos, elapsed, motion, reveal)
		pose(elapsed, reveal)
		view.step(shown, pos, session.got and session.got.sp, reveal, now - packet.goAt)
		local display = if entry or reveal then "" elseif not playing then tostring(math.ceil(packet.goAt - now)) elseif now - packet.goAt < 0.7 then "GO!" else ""
		if playing and not goPlayed then
			goPlayed = true
			Sound.music(if Sound.has("DiveMusic") then "DiveMusic" else "BattleMusic")
			play("DiveGo", "ZoneChime", 0.45, 1.45)
		end
		if display ~= countdown then
			countdown, count.Text = display, display
			if display ~= "" and display ~= "GO!" then play("DiveCount", "Place", 0.52, 1) end
		end
		local nextTheme = math.min(#Dive.THEMES, shown // (Dive.SECTION_LENGTH * 3) + 1)
		if playing and display == "" and nextTheme ~= theme then
			theme, session.shakeAt = nextTheme, now - 0.18
			popup(Dive.THEMES[theme], Color3.fromRGB(157, 243, 222), now)
			play("DiveTheme", "ZoneChime", 0.39, 0.88 + theme * 0.07)
		end
		if playing and shown >= Dive.SPRINT_AT and landmark < 2 then
			landmark, session.shakeAt = 2, now
			popup("FINAL SPRINT!", C.Gold, now, true)
			play("DiveSprint", "Super", 0.5)
			Sound.setMusicSpeed(1.15)
		elseif playing and shown >= Dive.LENGTH / 2 and landmark < 1 then
			landmark = 1
			popup("HALFWAY!", C.Gold, now)
			play("DiveTheme", "ZoneChime", 0.4, 1.22)
		end
		local air = math.clamp(session.deadline - math.max(now, packet.goAt), 0, Dive.OXYGEN)
		if not reveal then title.Text = if entry then "DIVING IN…" else if playing then Dive.THEMES[nextTheme] else "CAVE RUSH" end
		oxygen.Text = if reveal then (if session.got then title.Text .. " FOUND!" else "EGG FOUND!") else "AIR " .. Format.time(air) .. "   •   " .. math.floor(shown / Dive.LENGTH * 100) .. "%"
		oxygen.TextColor3 = if air < 30 and not reveal then C.Coral else Color3.fromRGB(112, 249, 232)
		fill.Size = UDim2.fromScale(math.min(shown / Dive.LENGTH, 1), 1)
		meter.Visible, gems.Visible, boost.Visible = playing, playing, playing and mode ~= "key"
		boost.Position = UDim2.new(1, if mode == "pad" then -25 else -10, 1, -45)
		charge.Size = UDim2.fromScale(session.meter / 100, 1)
		charge.BackgroundColor3 = if session.meter >= 100 then C.Gold else C.Sea
		chargeLabel.Text = if rushing then "BOOSTING!" elseif session.meter >= 100 then "BOOST READY!" else "BOOST " .. session.meter .. "%"
		gems.Text = session.gems .. " GEMS" .. (if session.combo > 1 then "  ·  ×" .. session.combo else "")
		gems.Size = UDim2.fromOffset(140, 24 + 6 * math.clamp(1 - (now - session.gemAt) * 5, 0, 1))
		local stoppedWall = playing and session.speed == 0 and session.wall and math.abs(shown - session.wall) <= 1.1
		instruction.Text = if not playing then "" elseif stoppedWall then "Steer into the glowing opening"
			elseif mode == "touch" then "Drag to steer  •  Tap Boost when ready"
			elseif mode == "pad" then "Left stick to steer  •  RT to boost" else "WASD or arrows to steer  •  Space to boost"
		local popAge = now - session.popAt
		local fade = math.clamp((popAge - 0.74) * 2.1, 0, 1)
		pop.Visible = not reveal and popAge < 1.25
		pop.TextTransparency, popStroke.Transparency = fade, fade
		-- (just under the gem counter at the top, clear of the diver in the middle)
		pop.Position = UDim2.new(0.5, 0, 0, 86 -math.sin(math.min(popAge * 10, math.pi)) * 10 - math.min(popAge, 1.25) * 13)
		local flash = math.clamp(1 - (now - session.edgeAt) / (if reveal then 0.15 else 0.3), 0, 1)
		edge.Visible, edgeStroke.Transparency = flash > 0, 1 - flash * 0.75
		results.Visible = reveal ~= nil and (reveal :: number) >= 1.05
		if reveal and results.Visible then
			local earned = math.min(session.got.stars, math.floor((reveal - 0.7) / 0.42))
			stars.Text = string.rep("★ ", earned) .. string.rep("☆ ", 3 - earned)
		end
		local tint = if reveal then Color3.fromRGB(163, 198, 225) else TINTS[nextTheme]
		grade.TintColor = grade.TintColor:Lerp(tint, math.min(dt * 2.7, 1))
		grade.Brightness += ((if reveal then -0.085 else -0.045) - grade.Brightness) * math.min(dt * 3, 1)
		camera.FieldOfView += ((if reveal then 66 elseif rushing then 92 elseif stoppedWall then 82 else 76) - camera.FieldOfView) * math.min(dt * 7, 1)
		phase += dt * (if rushing then 1.7 else 0.62)
		for j, line in streaks do
			local angle = (j * 2.399963) % math.tau
			local travel = (phase + j / #streaks) % 1
			local x, y = math.cos(angle), math.sin(angle)
			line.Position = UDim2.fromScale(0.5 + x * (0.27 + travel * 0.29), 0.5 + y * (0.27 + travel * 0.3))
			line.Rotation = math.deg(math.atan2(y * screen.AbsoluteSize.Y, x * screen.AbsoluteSize.X))
			line.Size = UDim2.fromOffset((if rushing then 58 else 22) * (travel + 0.25), if rushing then 2 else 1)
			line.BackgroundTransparency = if playing and speed > 0 then 1 - math.sin(travel * math.pi) * (if rushing then 0.42 else 0.12) else 1
		end
		local spin = if reveal then math.clamp(reveal / Dive.REVEAL, 0, 1) * 0.95 else 0
		local u = math.clamp(elapsed / Dive.ENTRY, 0, 1)
		local eye = pos + (if reveal then Vector3.new(5.1 + math.sin(spin) * 2.4, 2.6, 7.9 - spin * 2) else Vector3.new(2.8 + math.sin(now * 2.4) * 0.12, 2.5 + (1 - u) * 2.3, if stoppedWall then 14.2 else 10.3))
		local side = Vector2.new(eye.X - packet.origin.X, eye.Y - packet.origin.Y)
		local cameraRadius = Dive.RADIUS - 2.6
		if side.Magnitude > cameraRadius then
			side = side.Unit * cameraRadius
			eye = Vector3.new(packet.origin.X + side.X, packet.origin.Y + side.Y, eye.Z)
		end
		camPos = if camPos then camPos:Lerp(eye, math.min(dt * 11, 1)) else eye
		local shake = if reveal then 0 else math.clamp(1 - (now - session.shakeAt) / 0.32, 0, 1) * (if mobile then 0.28 else 0.46)
		local target = pos + Vector3.new(0, 0.65, if reveal then -2.3 else -11)
		if stoppedWall then
			local section = route[shown // Dive.SECTION_LENGTH + 1]
			local delta = (section.gap - predicted) * 0.42
			target += Vector3.new(delta.X, delta.Y, 4.8)
		end
		camera.CFrame = CFrame.lookAt((camPos :: Vector3) + Vector3.new(math.sin(now * 77) * shake, math.cos(now * 59) * shake, 0), target)
	end)
	session.destroy = function()
		RS:UnbindFromRenderStep(ACTION)
		CAS:UnbindAction(ACTION)
		CAS:UnbindAction(BOOST)
		CAS:UnbindAction(LEAVE)
		for _, conn in conns do conn:Disconnect() end
		pose(nil, nil)
		view.destroy()
		grade:Destroy()
		for _, effect in mutedBloom do if effect.Parent then effect.Enabled = true end end
		gui:Destroy()
		camera.FieldOfView, camera.CameraType, camera.CameraSubject = priorFov, priorType, priorSubject
		if touchGui and touchGui.Parent then touchGui.Enabled = previousTouch == true end
		State.cinematic = false
		rootGui.Enabled = priorHud
		Sound.setMusicSpeed(1)
		Sound.music("Music")
		Hud.refresh()
	end
	Sound.play("Splash", 0.65)
end

function View.init(screen: ScreenGui)
	rootGui = screen
	task.spawn(function()
		if Config.REDO.world then
			return -- (no Cave Rush in the redo)
		end
		local world = workspace:WaitForChild("World")
		local anchor = world:WaitForChild("Harbour"):WaitForChild("CaveDiveEntrance"):WaitForChild("Anchor")
		local plaque = UI.new("BillboardGui", { Name = "OxygenRefill", Size = UDim2.fromOffset(288, 55), StudsOffsetWorldSpace = Vector3.new(0, 5.7, 0), LightInfluence = 0, MaxDistance = 45, Parent = anchor })
		refillDisplay(plaque, UDim2.new(1, -8, 1, -8), UDim2.fromOffset(4, 4))
	end)
	Remotes.event("CaveDive").OnClientEvent:Connect(function(kind, a, b, c, speed, meter, gems, combo, wall)
		if kind == "start" and not active then start(a)
		elseif active then
			if kind == "state" then
				active.along, active.offset, active.deadline, active.at = a, b, c, workspace:GetServerTimeNow()
				active.speed, active.meter, active.gems, active.combo, active.wall = speed, meter, gems, combo, wall
			elseif kind == "cue" then active.cue(a, b, c)
			elseif kind == "found" then active.finish(a)
			elseif kind == "end" then
				active.destroy()
				active = nil
				if a == "cleared" then
					Hud.toast(if c then "Rare egg recovered! Collect it at the cave when a nest is free." else "Rare egg recovered! Find it in a nest on your ship.", C.Gold)
				elseif a == "oxygen" then Hud.toast("Oxygen ran out. Your tank is refilling at the cave.", C.Sea) end
			end
		end
	end)
end

return View
