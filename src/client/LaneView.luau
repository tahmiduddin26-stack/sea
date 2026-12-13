--!strict
-- The redo's lane, drawn on every client (server/LaneService rolls it; shared/Lane does the maths):
--   * every leap record becomes a monster model that arcs out of the water and back in, with a
--     splash each way
--   * every net shot flies from its ship's bow; a hit freezes the monster in the net (slow motion
--     while the luck dice roll), then reels it back to that ship
-- NetCannon reads LaneView.live() for aim assist and calls LaneView.onCaught for its own catches.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Lane = require(Shared.Lane)
local MonsterModels = require(Shared.MonsterModels)

local Sound = require(script.Parent.Sound)

local LaneView = {}

type Entry = {
	leap: Lane.Leap,
	rig: any?,
	out: boolean, -- has splashed out of the water
	inn: boolean, -- has splashed back in
	net: { from: Vector3, tl: number, uid: number, ship: number }?,
	netPart: BasePart?,
	rope: BasePart?,
}
type Shot = { from: Vector3, to: Vector3, t: number, tl: number, leap: number?, part: BasePart, landed: boolean, own: boolean?, confirmed: boolean? }

local entries: { [number]: Entry } = {}
local shots: { Shot } = {}
local folder: Folder
local player = Players.LocalPlayer
local SLOW = 0.12 -- how fast a netted monster still drifts while the dice roll
local CULL = 1100 -- no model beyond this far from the camera

local function now(): number
	return workspace:GetServerTimeNow()
end

local function part(props: { [string]: any }): BasePart
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = folder
	return p
end

-- a white ring that spreads and fades on the water
local function splash(pos: Vector3, size: number, loud: boolean?)
	local cam = workspace.CurrentCamera
	local dist = (cam.CFrame.Position - pos).Magnitude
	if dist > 600 then
		return
	end
	local ring = part({
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(235, 250, 255),
		Transparency = 0.25,
		Size = Vector3.new(0.3, size, size),
		CFrame = CFrame.new(pos.X, Config.SEA_LEVEL + 0.35, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
	})
	local spout = part({
		Shape = Enum.PartType.Ball,
		Material = Enum.Material.Glass,
		Color = Color3.fromRGB(200, 240, 255),
		Transparency = 0.35,
		Size = Vector3.new(size * 0.5, size * 0.9, size * 0.5),
		CFrame = CFrame.new(pos.X, Config.SEA_LEVEL + size * 0.2, pos.Z),
	})
	local t0 = os.clock()
	local c: RBXScriptConnection
	c = RunService.RenderStepped:Connect(function()
		local u = (os.clock() - t0) / 0.7
		if u >= 1 then
			c:Disconnect()
			ring:Destroy()
			spout:Destroy()
			return
		end
		ring.Size = Vector3.new(0.3, size * (1 + u * 2.2), size * (1 + u * 2.2))
		ring.Transparency = 0.25 + u * 0.75
		spout.Size = Vector3.new(size * 0.5 * (1 - u * 0.5), size * 0.9 * (1 - u), size * 0.5 * (1 - u * 0.5))
		spout.Transparency = 0.35 + u * 0.65
	end)
	if loud or dist < 160 then
		Sound.play("Splash", math.clamp(0.5 - dist / 400, 0.08, 0.5), 0.9 + math.random() * 0.3)
	end
end

local function addLeap(leap: Lane.Leap)
	if entries[leap.id] then
		return
	end
	entries[leap.id] = { leap = leap, out = false, inn = false }
end

local function dropRig(e: Entry)
	if e.rig then
		e.rig.model:Destroy()
		e.rig = nil
	end
	if e.netPart then
		e.netPart:Destroy()
		e.netPart = nil
	end
	if e.rope then
		e.rope:Destroy()
		e.rope = nil
	end
end

-- where a netted monster is: on its arc until the net lands, drifting in slow motion while the dice
-- roll, then reeled back to the muzzle
local function nettedPos(e: Entry, t: number): (Vector3, number)
	local net = e.net :: any
	local H = Config.CANNON.holdSeconds
	local R = Config.CANNON.reelSeconds - H
	if t < net.tl then
		return Lane.position(e.leap, t), 0
	end
	local held = Lane.position(e.leap, net.tl + math.min(t - net.tl, H) * SLOW)
	if t < net.tl + H then
		return held, 0
	end
	local u = math.clamp((t - net.tl - H) / R, 0, 1)
	local e2 = u * u * (3 - 2 * u)
	local lift = math.min(30, (held - net.from).Magnitude * 0.1)
	return held:Lerp(net.from, e2) + Vector3.new(0, lift * 4 * e2 * (1 - e2), 0), u
end

local function step()
	local t = now()
	local cam = workspace.CurrentCamera
	local eye = cam.CFrame.Position
	local Hd = Config.CANNON.holdSeconds
	for id, e in entries do
		local leap = e.leap
		local u = Lane.progress(leap, t)
		local done = if e.net then t > e.net.tl + Config.CANNON.reelSeconds else u > 1.08
		if done then
			if e.net and e.rig then
				-- the reel-in ends at the bow: a little splash of sparkle
				splash(e.net.from - Vector3.new(0, e.net.from.Y - Config.SEA_LEVEL, 0), 6)
			end
			dropRig(e)
			if t > leap.t0 + leap.T + 2 then
				entries[id] = nil
			end
			continue
		end
		if u < -0.05 then
			continue
		end
		local pos, reel = Lane.position(leap, t), 0
		if e.net then
			pos, reel = nettedPos(e, t)
		end
		local far = (pos - eye).Magnitude > CULL
		if far and not e.net then
			dropRig(e)
			continue
		end
		-- splashes out and back in
		if not e.out and u > 0.04 then
			e.out = true
			splash(pos, 3 * leap.s)
		end
		if not e.inn and not e.net and u > 0.94 then
			e.inn = true
			splash(pos, 3 * leap.s)
		end
		if not e.rig then
			local rig = MonsterModels.build(leap.sp, leap.s)
			if not rig then
				continue
			end
			for _, p in rig.parts do
				p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			end
			rig.model.Name = "Leap" .. id
			rig.model.Parent = folder
			e.rig = rig
		end
		-- face the way it travels, nose tipping up then down with the arc
		local ahead = if e.net and t >= e.net.tl then (e.net.from - pos) else Lane.position(leap, t + 0.05) - pos
		if ahead.Magnitude < 0.01 then
			ahead = Vector3.new(0, 0, 1)
		end
		local face = CFrame.lookAt(pos, pos + ahead)
		local spin = if e.net and t >= e.net.tl and t < e.net.tl + Hd then CFrame.Angles(0, 0, math.sin((t - e.net.tl) * 3) * 0.3) else CFrame.identity
		MonsterModels.pose(e.rig, face * spin, t, true, true)
		-- the net wrapped round it, and the rope back to the ship
		if e.net and t >= e.net.tl then
			local r = Lane.radius(leap) * 1.5
			if not e.netPart then
				e.netPart = part({
					Shape = Enum.PartType.Ball,
					Material = Enum.Material.ForceField,
					Color = Color3.fromRGB(255, 236, 170),
					Size = Vector3.one * r * 2,
				})
				e.rope = part({ Material = Enum.Material.Fabric, Color = Color3.fromRGB(226, 200, 150), Size = Vector3.new(0.35, 0.35, 1) })
				splash(pos, 2 * leap.s)
				if e.net.uid == player.UserId then
					Sound.play("Winch", 0.6, 1.1)
				end
			end
			local np = e.netPart :: BasePart
			np.CFrame = CFrame.new(pos + Vector3.new(0, r * 0.15, 0))
			local rope = e.rope :: BasePart
			local len = (pos - e.net.from).Magnitude
			rope.Size = Vector3.new(0.35, 0.35, math.max(0.5, len))
			rope.CFrame = CFrame.lookAt(e.net.from:Lerp(pos, 0.5), pos)
			if reel > 0.85 then
				np.Transparency = (reel - 0.85) / 0.15
			end
		end
	end
	-- nets in flight
	for i = #shots, 1, -1 do
		local s = shots[i]
		local u = (t - s.t) / math.max(0.05, s.tl - s.t)
		if u >= 1 then
			if not s.landed then
				s.landed = true
				if not s.leap then
					splash(s.to, 5)
				end
			end
			s.part:Destroy()
			table.remove(shots, i)
		elseif u > 0 then
			s.part.Transparency = 0
			local p = Lane.netPoint(s.from, s.to, u)
			s.part.CFrame = CFrame.new(p) * CFrame.Angles(u * 9, u * 6, 0)
			s.part.Size = Vector3.one * (1.6 + u * 2)
		end
	end
end

-- The leaps a net can be fired at right now (for aim assist)
function LaneView.live(): { Lane.Leap }
	local out = {}
	local t = now()
	for _, e in entries do
		if not e.net and not e.leap.claimed and Lane.airborne(e.leap, t) then
			table.insert(out, e.leap)
		end
	end
	return out
end

function LaneView.leap(id: number): Lane.Leap?
	local e = entries[id]
	return if e then e.leap else nil
end

-- The blast out of a cannon's muzzle: a white-hot flash, a shockwave ring, smoke puffs and sparks
function LaneView.blast(pos: Vector3, dir: Vector3, big: boolean?)
	local k = if big then 1.4 else 1
	local look = CFrame.lookAt(pos, pos + dir)
	local flash = part({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = Color3.fromRGB(255, 240, 190), Size = Vector3.one * 2, CFrame = look })
	local ring = part({
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(255, 210, 90),
		Size = Vector3.new(0.3, 3, 3),
		CFrame = look * CFrame.new(0, 0, -1.5) * CFrame.Angles(0, math.rad(90), 0),
	})
	local puffs = {}
	for i = 1, 7 do
		local off = Vector3.new(math.random() - 0.5, math.random() * 0.6, -(0.5 + math.random())) * 4 * k
		puffs[i] = {
			p = part({ Shape = Enum.PartType.Ball, Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(235, 235, 240), Size = Vector3.one * 2, CFrame = look * CFrame.new(off * 0.3) }),
			off = off,
			s = (1.5 + math.random() * 1.8) * k,
		}
	end
	local sparks = {}
	for i = 1, 8 do
		sparks[i] = {
			p = part({ Material = Enum.Material.Neon, Color = Color3.fromRGB(255, 190, 60), Size = Vector3.new(0.25, 0.25, 1.4), CFrame = look }),
			v = (look * CFrame.Angles((math.random() - 0.5) * 1.2, (math.random() - 0.5) * 1.2, 0)).LookVector * (40 + math.random() * 40),
		}
	end
	local t0 = os.clock()
	local c: RBXScriptConnection
	c = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		local u = math.clamp(t / 0.22, 0, 1)
		flash.Size = Vector3.one * (2 + u * 7) * k
		flash.Transparency = u
		local w = math.clamp(t / 0.4, 0, 1)
		ring.Size = Vector3.new(0.3, (3 + w * 16) * k, (3 + w * 16) * k)
		ring.Transparency = 0.2 + w * 0.8
		local sm = math.clamp(t / 1.3, 0, 1)
		for _, pf in puffs do
			local e = 1 - (1 - sm) ^ 3
			pf.p.CFrame = look * CFrame.new(pf.off * (0.3 + e) + Vector3.new(0, sm * 3, 0))
			pf.p.Size = Vector3.one * pf.s * (0.6 + e)
			pf.p.Transparency = 0.55 + sm * 0.45
		end
		for _, sp in sparks do
			local pos2 = look.Position + sp.v * t + Vector3.new(0, -30 * t * t, 0)
			sp.p.CFrame = CFrame.lookAt(pos2, pos2 + sp.v)
			sp.p.Transparency = math.clamp(t / 0.45, 0, 1)
		end
		if t > 1.3 then
			c:Disconnect()
			flash:Destroy()
			ring:Destroy()
			for _, pf in puffs do
				pf.p:Destroy()
			end
			for _, sp in sparks do
				sp.p:Destroy()
			end
		end
	end)
end

-- the flying net: a glowing ball with a bright trail so you can follow it out
local function netBall(from: Vector3): BasePart
	local p = part({
		Shape = Enum.PartType.Ball,
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(255, 226, 140),
		Size = Vector3.one * 1.6,
		Transparency = 1,
		CFrame = CFrame.new(from),
	})
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.6, 0)
	a0.Parent = p
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.6, 0)
	a1.Parent = p
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Lifetime = 0.35
	trail.LightEmission = 1
	trail.FaceCamera = true
	trail.Color = ColorSequence.new(Color3.fromRGB(255, 240, 170), Color3.fromRGB(255, 150, 60))
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.WidthScale = NumberSequence.new(1, 0.2)
	trail.Parent = p
	return p
end

-- Our own shot, drawn the moment we fire (the server's copy of it then just corrects it)
local ownShot: Shot? = nil
function LaneView.localShot(from: Vector3, to: Vector3, t: number, tl: number): Shot
	local s: Shot = { from = from, to = to, t = t, tl = tl, part = netBall(from), landed = false, own = true }
	-- (our camera rides right behind our own net: its trail would fill the screen, so only others' nets have one)
	local trail = s.part:FindFirstChildOfClass("Trail")
	if trail then
		trail.Enabled = false
	end
	table.insert(shots, s)
	ownShot = s
	return s
end

-- the server refused our shot (reloading, ship full ...): take the net back out of the air
function LaneView.cancelShot(s: Shot)
	local i = table.find(shots, s)
	if i then
		table.remove(shots, i)
	end
	s.part:Destroy()
	if ownShot == s then
		ownShot = nil
	end
end

-- the cannon look (1..5) on ship i, for its firing sound
local cannons: { [number]: Model } = {}
local function cannonTier(i: number?): number
	if not i then
		return 1
	end
	local m = cannons[i]
	if not m or not m.Parent then
		for _, d in workspace:GetDescendants() do
			if d.Name == "NetCannon" and d:IsA("Model") and d:GetAttribute("ShipIndex") == i then
				m = d
				cannons[i] = d
				break
			end
		end
	end
	return if m then (m:GetAttribute("Tier") or 1) :: number else 1
end

local function onShot(s: any)
	local mine = s.uid == player.UserId and ownShot ~= nil and not (ownShot :: Shot).confirmed
	if mine then
		-- our own net is already flying: follow the server's numbers from here
		local o = ownShot :: Shot
		o.confirmed = true
		o.from, o.to, o.t, o.tl, o.leap = s.from, s.to, s.t, s.tl, s.leap
	else
		table.insert(shots, { from = s.from, to = s.to, t = s.t, tl = s.tl, leap = s.leap, part = netBall(s.from), landed = false })
		local d = (workspace.CurrentCamera.CFrame.Position - s.from).Magnitude
		if d < 400 then
			LaneView.blast(s.from, (s.to - s.from).Unit)
		end
	end
	if s.leap then
		local e = entries[s.leap]
		if e then
			e.leap.claimed = s.uid
			e.net = { from = s.from, tl = s.tl, uid = s.uid, ship = s.ship }
		end
	end
	local cam = workspace.CurrentCamera
	local d = (cam.CFrame.Position - s.from).Magnitude
	if s.uid ~= player.UserId and d < 200 then
		Sound.play("NetCannon" .. cannonTier(s.ship), math.clamp(0.4 - d / 600, 0.06, 0.4))
	end
end

function LaneView.init()
	if not Config.REDO.world then
		return
	end
	folder = Instance.new("Folder")
	folder.Name = "Lane"
	folder.Parent = workspace
	Remotes.event("Lane").OnClientEvent:Connect(function(kind: string, payload: any)
		if kind == "leaps" then
			for _, leap in payload do
				addLeap(leap)
			end
		elseif kind == "shot" then
			onShot(payload)
		end
	end)
	task.spawn(function()
		local ok, list = pcall(function()
			return Remotes.func("NetFire"):InvokeServer("sync")
		end)
		if ok and type(list) == "table" then
			for _, leap in list do
				addLeap(leap)
			end
		end
	end)
	RunService:BindToRenderStep("LaneView", Enum.RenderPriority.Camera.Value + 2, step)
end

return LaneView
