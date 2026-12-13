--!strict
-- The cliff cannon deploys (user, 2026-12-13): you carry a mini cannon on your back (server
-- RedoWorld.holster); step up to your cliff and it flies off your back onto the dais and grows into
-- the big net cannon. Step away and it shrinks back onto your back. While nobody mans a cannon its
-- dais stands empty.
--
-- The server flags a manned cannon with the "Deployed" attribute (LaneService). Every client plays
-- the animation for every cannon; your own also starts it straight away (CannonDeploy.set from
-- NetCannon) so there is no wait for the round trip. The real parts stay on the server; this hides
-- and shows them locally (LocalTransparencyModifier) and animates a copy.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Sound = require(script.Parent.Sound)

local CannonDeploy = {}

local DURATION = 0.75
local shown: { [Model]: boolean } = {} -- what each cannon shows now (true = the big cannon)
local busy: { [Model]: boolean } = {}

local function parts(cannon: Model): { BasePart }
	local list = {}
	for _, name in { "Barrel", "Look" } do
		local f = cannon:FindFirstChild(name)
		if f then
			for _, d in f:GetDescendants() do
				if d:IsA("BasePart") then
					table.insert(list, d)
				end
			end
		end
	end
	return list
end

local function setVisible(cannon: Model, on: boolean)
	for _, p in parts(cannon) do
		p.LocalTransparencyModifier = if on then 0 else 1
	end
end

-- Where the owner's mini cannon is (the start or end of the flight): their back, or just behind the
-- dais if they have none
local function backFrame(cannon: Model): CFrame
	local pivot = cannon:GetAttribute("Pivot") :: CFrame
	local idx = cannon:GetAttribute("ShipIndex")
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("Ship") == idx and p.Character then
			local mini = p.Character:FindFirstChild("MiniCannon") :: Model?
			if mini then
				return mini:GetPivot()
			end
			local root = p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				return root.CFrame * CFrame.new(0, 1, 1)
			end
		end
	end
	return pivot * CFrame.new(0, -2, 8)
end

local function play(cannon: Model, deploy: boolean)
	if busy[cannon] then
		return
	end
	local pivot = cannon:GetAttribute("Pivot") :: CFrame?
	if not pivot then
		setVisible(cannon, deploy)
		return
	end
	busy[cannon] = true
	-- a copy of the big cannon to fly and grow (the real one stays hidden until it lands)
	local copy = Instance.new("Model")
	copy.Name = "CannonDeployFx"
	for _, p in parts(cannon) do
		local c = p:Clone()
		c:ClearAllChildren()
		c.LocalTransparencyModifier = 0
		c.Transparency = p.Transparency
		c.Anchored, c.CanCollide, c.CanQuery, c.CanTouch = true, false, false, false
		c.Parent = copy
	end
	copy.WorldPivot = pivot
	setVisible(cannon, false)
	copy.Parent = workspace.CurrentCamera
	local back = backFrame(cannon)
	local _, size = copy:GetBoundingBox()
	local small = math.clamp(4.6 / math.max(size.X, size.Y, size.Z, 1), 0.05, 1)
	Sound.play(if deploy then "Upgrade" else "Place", 0.55, if deploy then 1 else 1.2)
	local t0 = os.clock()
	local scale = 1
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local k = math.clamp((os.clock() - t0) / DURATION, 0, 1)
		local e = if deploy then 1 - (1 - k) ^ 3 else k * k
		local u = if deploy then e else 1 - e -- 0 = on the back, 1 = on the dais
		-- the flight: a hop up and over, spinning once, growing as it lands (a little overshoot)
		local pos = back.Position:Lerp(pivot.Position, u) + Vector3.new(0, math.sin(u * math.pi) * 6, 0)
		local rot = back.Rotation:Lerp(pivot.Rotation, u) * CFrame.Angles(0, (1 - u) * math.pi * 2, 0)
		local s = small + (1 - small) * u
		if deploy and k > 0.75 then
			s *= 1 + math.sin((k - 0.75) / 0.25 * math.pi) * 0.12
		end
		if math.abs(s - scale) > 0.001 then
			copy:ScaleTo(math.max(s, 0.02))
			scale = s
		end
		copy:PivotTo(CFrame.new(pos) * rot)
		if k >= 1 then
			conn:Disconnect()
			copy:Destroy()
			busy[cannon] = nil
			setVisible(cannon, deploy)
			-- the server may have changed its mind while we flew
			local want = shown[cannon] == true
			if want ~= deploy and cannon.Parent then
				shown[cannon] = want
				play(cannon, want)
			end
		end
	end)
end

-- Show (deploy) or put away a cannon now; your own client calls this the moment you man yours
function CannonDeploy.set(cannon: Model, on: boolean)
	if (shown[cannon] or false) == on then
		return
	end
	shown[cannon] = on
	play(cannon, on)
end

local function watch(cannon: Model)
	if shown[cannon] ~= nil then
		return
	end
	shown[cannon] = cannon:GetAttribute("Deployed") == true
	setVisible(cannon, shown[cannon])
	cannon:GetAttributeChangedSignal("Deployed"):Connect(function()
		local on = cannon:GetAttribute("Deployed") == true
		-- (your own cannon: a stale "off" can arrive just after you manned it; the next change fixes it)
		CannonDeploy.set(cannon, on)
	end)
	-- the server swaps the parts when the tier changes: keep new ones hidden too
	cannon.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") and not busy[cannon] then
			task.defer(function()
				if d.Parent then
					d.LocalTransparencyModifier = if shown[cannon] then 0 else 1
				end
			end)
		end
	end)
	cannon.Destroying:Connect(function()
		shown[cannon] = nil
		busy[cannon] = nil
	end)
end

function CannonDeploy.init()
	local world = workspace:WaitForChild("World")
	local function take(d: Instance)
		if d:IsA("Model") and d.Name == "NetCannon" then
			task.defer(watch, d)
		end
	end
	for _, d in world:GetDescendants() do
		take(d)
	end
	world.DescendantAdded:Connect(take)
end

return CannonDeploy
