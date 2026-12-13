--!strict
-- The shared FX kit (VFX_PLAN.md, Phase 1). Every effect takes a strength from 0 to 1,
-- so a Perfect hits harder than a Good and a Mythic harder than a Common.
--
--   camera     Juice.shake(strength, seconds)    trauma-style shake with falloff
--              Juice.kick(strength)               a single sharp jolt that settles
--              Juice.fov(amount, seconds)         FOV punch (+ wider, - tighter)
--   time       Juice.hitstop(seconds)             a freeze-frame on a big hit
--              Juice.slowmo(scale, seconds)       slow motion for the biggest moments
--              Juice.dt(dt)                       a frame's dt after hitstop/slowmo: our
--                                                 own animations read this
--   screen     Juice.flash(color, strength)       a full-screen colour flash (no text)
--              Juice.tint(color, strength, secs)  a colour-correction pulse
--   numbers    Juice.popWorld(pos, text, color, strength)   pooled "+123" over the world
--   rewards    Juice.fly(from, target, icon, count, color, onEach)  icons arc into a
--                                                 HUD counter registered with Juice.target
--   budget     Juice.quality ("High" | "Low"), Juice.count(n) scales particle counts;
--              Low turns itself on when the frame rate stays low
--
-- The camera effects are applied after Roblox's (and our own) camera each frame and
-- undone before the next, so they never pile up, whatever is driving the camera.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")

local UI = require(script.Parent.UI)
local Icons = require(script.Parent.Icons)

local Juice = {}

local player = Players.LocalPlayer
local screen: ScreenGui? = nil
local overlay: ScreenGui? = nil -- flashes and flying icons, above the HUD

---------------------------------------------------------------------------
-- Quality and budget
---------------------------------------------------------------------------
Juice.quality = "High"
local autoLow = true -- drops to Low by itself on a slow device (Settings can pin it)

function Juice.setQuality(q: string, pinned: boolean?)
	Juice.quality = if q == "Low" then "Low" else "High"
	if pinned then
		autoLow = false
	end
end

-- how many particles to really spawn for a wanted `n`
function Juice.count(n: number): number
	if Juice.quality == "Low" then
		return math.max(1, math.floor(n * 0.5))
	end
	return n
end

---------------------------------------------------------------------------
-- Time: hitstop and slow motion
---------------------------------------------------------------------------
local frozenUntil = 0
local slowUntil, slowScale = 0, 1

function Juice.hitstop(seconds: number)
	frozenUntil = math.max(frozenUntil, os.clock() + math.clamp(seconds, 0, 0.2))
end

function Juice.slowmo(scale: number, seconds: number)
	slowScale = math.clamp(scale, 0.1, 1)
	slowUntil = os.clock() + seconds
end

-- our own animations multiply by this instead of raw dt
function Juice.dt(dt: number): number
	local now = os.clock()
	if now < frozenUntil then
		return 0
	end
	if now < slowUntil then
		-- ease back to full speed over the last quarter
		local left = slowUntil - now
		return dt * (slowScale + (1 - slowScale) * math.clamp(1 - left / 0.4, 0, 1))
	end
	return dt
end

---------------------------------------------------------------------------
-- Camera: shake, kick, FOV punch
---------------------------------------------------------------------------
local trauma = 0 -- 0..1, the shake decays it
local traumaDecay = 1.6
local kickVel = Vector2.zero
local kickPos = Vector2.zero
local fovAdd, fovFrom, fovT0, fovDur = 0, 0, 0, 0
local applied = CFrame.identity
local appliedFov = 0
local wroteCF: CFrame? = nil -- what we left the camera at: undo only if nobody has set it since
local wroteFov: number? = nil

function Juice.shake(strength: number, seconds: number?)
	trauma = math.clamp(math.max(trauma, strength), 0, 1)
	traumaDecay = 1 / math.max(0.15, seconds or 0.5)
end

function Juice.kick(strength: number)
	local a = math.random() * math.pi * 2
	kickVel += Vector2.new(math.cos(a), math.sin(a)) * strength * 60
end

function Juice.fov(amount: number, seconds: number?)
	fovFrom = amount
	fovT0 = os.clock()
	fovDur = seconds or 0.35
end

local function noise(t: number, seed: number): number
	return math.noise(t * 18, seed) * 2
end

-- before the camera updates: take last frame's offset back off
RunService:BindToRenderStep("JuiceUndo", Enum.RenderPriority.Camera.Value - 1, function()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	-- a script that set the camera itself this frame already wiped our offset: leave it
	if applied ~= CFrame.identity and wroteCF and cam.CFrame:FuzzyEq(wroteCF, 1e-4) then
		cam.CFrame = cam.CFrame * applied:Inverse()
	end
	applied, wroteCF = CFrame.identity, nil
	if appliedFov ~= 0 and wroteFov and math.abs(cam.FieldOfView - wroteFov) < 1e-3 then
		cam.FieldOfView -= appliedFov
	end
	appliedFov, wroteFov = 0, nil
end)

-- after every camera (Roblox's and our scripted ones): add this frame's offset
RunService:BindToRenderStep("JuiceApply", Enum.RenderPriority.Last.Value, function(dt)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local now = os.clock()
	trauma = math.max(0, trauma - dt * traumaDecay)
	-- a spring for the kick
	kickVel += (-kickPos * 240 - kickVel * 18) * dt
	kickPos += kickVel * dt
	local s = trauma * trauma -- squared feels better: small ones stay subtle
	local rx = noise(now, 1) * s * 2.2 + kickPos.Y * 0.04
	local ry = noise(now, 2) * s * 2.2 + kickPos.X * 0.04
	local rz = noise(now, 3) * s * 1.5
	local off = CFrame.Angles(math.rad(rx), math.rad(ry), math.rad(rz))
	if off ~= CFrame.identity and (s > 0.0001 or kickPos.Magnitude > 0.01) then
		cam.CFrame = cam.CFrame * off
		applied = off
		wroteCF = cam.CFrame
	end
	if fovDur > 0 then
		local a = (now - fovT0) / fovDur
		if a >= 1 then
			fovDur = 0
		else
			-- out fast, back with a little overshoot
			local k = (1 - a) ^ 2
			local add = fovFrom * k
			cam.FieldOfView += add
			appliedFov = add
			wroteFov = cam.FieldOfView
		end
	end
end)

---------------------------------------------------------------------------
-- Screen: flash and tint
---------------------------------------------------------------------------
-- A full-screen flash. It holds no text, so fading it is fine.
function Juice.flash(color: Color3, strength: number?, seconds: number?)
	local o = overlay
	if not o then
		return
	end
	local st = math.clamp(strength or 0.5, 0, 1)
	local f = UI.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = color,
		BackgroundTransparency = 1 - st * 0.65,
		BorderSizePixel = 0,
		ZIndex = 1,
		Parent = o,
	})
	local tw = UI.tween(f, seconds or 0.35, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	tw.Completed:Once(function()
		f:Destroy()
	end)
end

local cc: ColorCorrectionEffect? = nil
function Juice.tint(color: Color3, strength: number?, seconds: number?)
	if not cc or not cc.Parent then
		cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "JuiceTint"
		cc.Parent = Lighting
	end
	local c = cc :: ColorCorrectionEffect
	local st = math.clamp(strength or 0.4, 0, 1)
	c.TintColor = Color3.new(1, 1, 1):Lerp(color, st * 0.5)
	c.Brightness = st * 0.08
	c.Saturation = st * 0.25
	TweenService:Create(c, TweenInfo.new(seconds or 0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		TintColor = Color3.new(1, 1, 1),
		Brightness = 0,
		Saturation = 0,
	}):Play()
end

---------------------------------------------------------------------------
-- Numbers over the world: pooled "+123"
---------------------------------------------------------------------------
type Pop = { part: Part, bb: BillboardGui, label: TextLabel, busy: boolean }
local pool: { Pop } = {}

local function getPop(): Pop
	for _, p in pool do
		if not p.busy then
			return p
		end
	end
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one * 0.2
	local bb = UI.new("BillboardGui", { LightInfluence = 0, AlwaysOnTop = true, Adornee = part, MaxDistance = 140, Parent = part })
	local label = UI.label({ Text = "", Role = "title", Size = UDim2.fromScale(1, 1), StrokeThickness = 3, Parent = bb })
	local p = { part = part, bb = bb, label = label, busy = false }
	table.insert(pool, p)
	return p
end

-- "+123" rises from `pos`, pops big, holds, then squashes away (never fades).
-- strength 0..1 sets its size and how high it jumps.
function Juice.popWorld(pos: Vector3, text: string, color: Color3, strength: number?)
	local st = math.clamp(strength or 0.3, 0, 1)
	local p = getPop()
	p.busy = true
	local w0, h0 = 110 + st * 140, 40 + st * 44
	p.label.Text = text
	p.label.TextColor3 = color
	p.label.TextTransparency = 0
	local stroke = p.label:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Transparency = 0
	end
	p.label.Rotation = (math.random() - 0.5) * 16 * st
	local start = pos + Vector3.new((math.random() - 0.5) * 1.2, 0, (math.random() - 0.5) * 0.6)
	p.part.Position = start
	p.part.Parent = workspace
	local rise = 1.4 + st * 1.8
	local life = 0.8 + st * 0.5
	local t = 0
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function(dt)
		t += Juice.dt(dt)
		local a = t / life
		if a >= 1 then
			conn:Disconnect()
			p.part.Parent = nil
			p.busy = false
			return
		end
		-- up fast, then hang (ease-out)
		p.part.Position = start + Vector3.new(0, rise * (1 - (1 - a) ^ 3), 0)
		local s = if a < 0.1 then 0.4 + a / 0.1 * 0.8 elseif a < 0.22 then 1.2 - (a - 0.1) / 0.12 * 0.2 elseif a < 0.75 then 1 else 1 - (a - 0.75) / 0.25
		p.bb.Size = UDim2.fromOffset(w0 * s, h0 * s)
	end)
end

---------------------------------------------------------------------------
-- Rewards flying into the HUD
---------------------------------------------------------------------------
local targets: { [string]: GuiObject } = {}

-- the HUD is drawn at 1280x720 and scaled; flying icons are placed in real pixels, so
-- they take its scale by hand to match its icons
local function hudScale(): number
	local s = screen and screen:FindFirstChildOfClass("UIScale")
	return if s then s.Scale else 1
end

-- the HUD registers what icons fly into ("coins", "xp", "gems"...)
function Juice.target(name: string, gui: GuiObject)
	targets[name] = gui
end

-- `from` is a world position or a screen point (pixels). Icons arc up and into the
-- target, the target squashes as each lands, and onEach runs per icon (tick sounds,
-- roll the number). count is capped and scaled for quality.
function Juice.fly(from: Vector3 | Vector2, targetName: string, icon: string, count: number, color: Color3?, onEach: ((i: number) -> ())?)
	local o = overlay
	local target = targets[targetName]
	if not o or not target or not target.Parent then
		if onEach then
			onEach(1)
		end
		return
	end
	local cam = workspace.CurrentCamera
	local start: Vector2
	if typeof(from) == "Vector3" then
		local v, onScreen = cam:WorldToViewportPoint(from)
		start = if onScreen then Vector2.new(v.X, v.Y) else cam.ViewportSize / 2
	else
		start = from
	end
	local n = math.clamp(Juice.count(count), 1, 14)
	for i = 1, n do
		task.delay((i - 1) * 0.045, function()
			local goal = target.AbsolutePosition + target.AbsoluteSize / 2
			local ic = Icons.drawn(icon, math.floor(34 * hudScale()), color)
			local icScale = Instance.new("UIScale")
			icScale.Parent = ic
			ic.AnchorPoint = Vector2.new(0.5, 0.5)
			ic.ZIndex = 5
			ic.Parent = o
			local spread = Vector2.new((math.random() - 0.5) * 120, (math.random() - 0.5) * 60)
			local p0 = start + spread * 0.3
			local p1 = start + spread + Vector2.new(0, -90 - math.random() * 60) -- the arc's top
			local dur = 0.5 + math.random() * 0.15
			local t0 = os.clock()
			local conn: RBXScriptConnection
			conn = RunService.RenderStepped:Connect(function()
				local a = math.clamp((os.clock() - t0) / dur, 0, 1)
				local e = a * a * (3 - 2 * a)
				-- a quadratic arc: start, up over the top, down into the counter
				local q = p0:Lerp(p1, e):Lerp(p1:Lerp(goal, e), e)
				ic.Position = UDim2.fromOffset(q.X, q.Y)
				ic.Rotation = a * 200
				-- drawn icons are laid out in pixels, so they grow with a UIScale, not Size
				icScale.Scale = if a < 0.2 then 0.6 + a * 3 else 1.2 - (a - 0.2) * 0.6
				if a >= 1 then
					conn:Disconnect()
					ic:Destroy()
					UI.pop(target, 1.12)
					if onEach then
						onEach(i)
					end
				end
			end)
		end)
	end
end

---------------------------------------------------------------------------
-- Init
---------------------------------------------------------------------------
function Juice.init(main: ScreenGui)
	screen = main
	overlay = UI.new("ScreenGui", {
		Name = "Juice",
		DisplayOrder = (main.DisplayOrder or 0) + 5, -- above the HUD and menus
		IgnoreGuiInset = true,
		-- the whole screen, notch area included: flashes reach every edge on phones, and
		-- flying icons (placed in whole-screen pixels) land where they are aimed
		ScreenInsets = Enum.ScreenInsets.None,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
	})
	-- auto Low: a few seconds under ~40 fps
	local slow = 0
	RunService.Heartbeat:Connect(function(dt)
		if not autoLow or Juice.quality == "Low" then
			return
		end
		if dt > 1 / 40 then
			slow += dt
			if slow > 6 then
				Juice.quality = "Low"
			end
		else
			slow = math.max(0, slow - dt * 0.5)
		end
	end)
end

return Juice
