--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Dive = require(Shared.CaveDive)
local MonsterModels = require(Shared.MonsterModels)
local PerfView = require(script.Parent.PerfView)
local Models = require(script.Parent.CaveDiveModels)

local Scene = {}
local STONE = { Color3.fromRGB(41, 86, 78), Color3.fromRGB(75, 60, 80), Color3.fromRGB(53, 43, 83), Color3.fromRGB(40, 60, 63) }
local GLOW = { Color3.fromRGB(72, 230, 173), Color3.fromRGB(255, 163, 112), Color3.fromRGB(143, 146, 255), Color3.fromRGB(226, 187, 105) }

-- The root follows the course on the server. Animate the limbs locally in their parent
-- part's axes so shoulder joints with different attachment rotations stroke the same way.
function Scene.pose(character: Model): (number?, number?) -> ()
	local joints: { [string]: { rest: CFrame, set: (CFrame) -> () } } = {}
	local tags: { BillboardGui } = {}
	local aliases = { ["Left Shoulder"] = "LeftShoulder", ["Right Shoulder"] = "RightShoulder", ["Left Hip"] = "LeftHip", ["Right Hip"] = "RightHip" }
	local animate = character:FindFirstChild("Animate")
	local animation = if animate and animate:IsA("BaseScript") then animate else nil
	local wasEnabled = animation and animation.Enabled
	if animation then animation.Enabled = false end
	local hum = character:FindFirstChildOfClass("Humanoid")
	local display = hum and hum.DisplayDistanceType
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if hum then hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end
	if animator then
		for _, track in animator:GetPlayingAnimationTracks() do track:Stop(0.12) end
	end
	for _, item in character:GetDescendants() do
		local name = aliases[item.Name] or item.Name
		if item:IsA("Motor6D") then
			joints[name] = { rest = item.C0, set = function(cf) if item.Parent then item.C0 = cf end end }
		elseif item:IsA("AnimationConstraint") and item.Attachment0 then
			local parent = item.Attachment0
			joints[name] = { rest = parent.CFrame, set = function(cf) if parent.Parent then parent.CFrame = cf end end }
		elseif item:IsA("BillboardGui") and item.Enabled then
			table.insert(tags, item)
			item.Enabled = false
		end
	end
	local function rotate(name: string, pitch: number, spread: number?)
		local j = joints[name]
		if j then
			local spin = CFrame.Angles(math.rad(pitch), 0, math.rad(spread or 0))
			j.set(CFrame.new(j.rest.Position) * spin * j.rest.Rotation)
		end
	end
	return function(t: number?, reveal: number?)
		if not t then
			for _, j in joints do j.set(j.rest) end
			for _, tag in tags do if tag.Parent then tag.Enabled = true end end
			if hum and display then hum.DisplayDistanceType = display end
			if animation and animation.Parent and wasEnabled then animation.Enabled = true end
			return
		end
		local beat = math.max(0, t - Dive.ENTRY) * math.tau / 1.04
		local thrust = (1 - math.cos(beat)) * 0.5
		local entry = math.clamp(t / Dive.ENTRY, 0, 1)
		local pickup = if reveal then math.clamp(reveal / 1.1, 0, 1) else 0
		local reach = if reveal then 154 - pickup * 100 else (25 + (129 - thrust * 71) * entry)
		local width = if reveal then 5 else (7 + thrust * 49) * entry
		local elbow = if reveal then 13 + pickup * 45 else (13 + thrust * 38) * entry
		local kick = math.sin(beat * 2) * 19 * entry * (1 - pickup)
		rotate("Neck", 54 * entry * (1 - pickup))
		rotate("Waist", -4 * math.sin(beat) * (1 - pickup))
		for _, side in { "Left", "Right" } do
			local sign = if side == "Left" then -1 else 1
			rotate(side .. "Shoulder", reach, sign * width)
			rotate(side .. "Elbow", elbow)
			rotate(side .. "Hip", sign * kick - 5)
			rotate(side .. "Knee", -8 - math.max(0, -sign * kick) * 0.95)
			rotate(side .. "Ankle", 9 + sign * kick * 0.25)
		end
	end
end

local function place(p: BasePart, parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material)
	p.Size, p.CFrame, p.Color, p.Material = size, cf, color, material
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Parent = parent
end

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	place(p, parent, size, cf, color, material)
	return p
end

local function wedge(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material)
	place(Instance.new("WedgePart"), parent, size, cf, color, material)
end

local function point(parent: BasePart, color: Color3, range: number, power: number)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = color, range, power
	light.Parent = parent
	return light
end

local function triangle(parent: Folder, a: Vector3, b: Vector3, c: Vector3, color: Color3)
	local ab, ac, bc = (b - a).Magnitude, (c - a).Magnitude, (c - b).Magnitude
	if ab > ac and ab > bc then
		a, c = c, a
	elseif ac > bc then
		a, b = b, a
	end
	local long = c - b
	local back = long.Unit
	local right = (c - a):Cross(b - a).Unit
	local up = back:Cross(right)
	local height = math.abs((b - a):Dot(up))
	wedge(parent, Vector3.new(2.2, height, math.abs((b - a):Dot(back))), CFrame.fromMatrix((a + b) / 2, right, up, back), color, Enum.Material.Slate)
	wedge(parent, Vector3.new(2.2, height, math.abs((c - a):Dot(back))), CFrame.fromMatrix((a + c) / 2, -right, up, -back), color, Enum.Material.Slate)
end

local function ring(parent: Instance, center: Vector3, radius: number, count: number, width: number, color: Color3): { BasePart }
	local pieces: { BasePart } = {}
	for i = 1, count do
		local a = (i - 1) * math.tau / count
		local b = i * math.tau / count
		local first = center + Vector3.new(math.cos(a), math.sin(a), 0) * radius
		local last = center + Vector3.new(math.cos(b), math.sin(b), 0) * radius
		local pivot = (first + last) / 2
		table.insert(pieces, part(parent, Vector3.new(width, width, (last - first).Magnitude + 0.08), CFrame.lookAt(pivot, last, Vector3.zAxis), color, Enum.Material.Neon))
	end
	return pieces
end

local function opening(parent: Folder, origin: Vector3, section: Dive.Section): { BasePart }
	local count = 24
	local color = STONE[section.theme]:Lerp(Color3.fromRGB(47, 66, 84), 0.36)
	local function edge(angle: number): (Vector3, Vector3)
		local direction = Vector2.new(math.cos(angle), math.sin(angle))
		local gap = section.gap
		local dot = gap:Dot(direction)
		local outside = -dot + math.sqrt(dot * dot + 22 * 22 - gap:Dot(gap))
		return Dive.pos(origin, section.at, gap + direction * Dive.GAP_RADIUS), Dive.pos(origin, section.at, gap + direction * outside)
	end
	for i = 1, count do
		local a, b = edge((i - 1) * math.tau / count)
		local c, d = edge(i * math.tau / count)
		local shade = color:Lerp(Color3.fromRGB(25, 45, 55), (1 + math.sin(i * 2)) * 0.035)
		triangle(parent, a, b, d, shade)
		triangle(parent, a, d, c, shade)
	end
	return ring(parent, Dive.pos(origin, section.at - 1.2, section.gap), Dive.GAP_RADIUS, count, 0.2, Color3.fromRGB(102, 233, 197))
end

local function roomDetail(parent: Folder, cf: CFrame, theme: number, rng: Random)
	local glow = GLOW[theme]
	if theme == 1 then
		for i = 1, 5 do
			local stalk = 3.7 + rng:NextNumber(0, 4.5)
			wedge(parent, Vector3.new(0.64, stalk, 1.05), cf * CFrame.new((i - 3) * 0.85, stalk / 2, rng:NextNumber(-2, 2)) * CFrame.Angles(0, 0, rng:NextNumber(-0.35, 0.35)), Color3.fromRGB(49 + i * 6, 106 + i * 13, 69), Enum.Material.LeafyGrass)
		end
	elseif theme == 2 then
		for i = 1, 5 do
			local forms = cf * CFrame.new((i - 3) * 1.1, 0.5, (i % 2) * 0.7) * CFrame.Angles(0.22 * i, 0.35 * i, (i - 3) * 0.3)
			local branch = 2.6 + rng:NextNumber(0, 3)
			local color = glow:Lerp(Color3.fromRGB(197, 76, 117), i * 0.14)
			part(parent, Vector3.new(0.55, branch, 0.55), forms * CFrame.new(0, branch / 2, 0), color, Enum.Material.SmoothPlastic)
			part(parent, Vector3.new(0.44, branch * 0.48, 0.54), forms * CFrame.new(0.65, branch * 0.68, 0) * CFrame.Angles(0, 0, -0.8), color, Enum.Material.SmoothPlastic)
		end
	elseif theme == 3 then
		for i = 1, 5 do
			local stem = 2 + rng:NextNumber(0, 3.2)
			local axis = cf * CFrame.new((i - 3) * 1.15, 0, (i % 2) * 0.8) * CFrame.Angles(0.25, 0.14 * i, (i - 3) * 0.25)
			local color = glow:Lerp(Color3.fromRGB(182, 102, 251), i * 0.12)
			part(parent, Vector3.new(0.93, stem, 0.93), axis * CFrame.new(0, stem / 2, 0), color, Enum.Material.Glass)
			wedge(parent, Vector3.new(0.94, 0.96, 0.94), axis * CFrame.new(0, stem + 0.47, 0), color, Enum.Material.Neon)
		end
	else
		for i = -2, 2 do
			part(parent, Vector3.new(0.8, 3 + math.abs(i), 5.2), cf * CFrame.new(i * 1.25, 0.95, i * 0.42) * CFrame.Angles(0.26 * i, 0.05 * i, 0.11 * i), Color3.fromRGB(101, 64, 45), Enum.Material.WoodPlanks)
		end
		local lamp = part(parent, Vector3.new(0.83, 1.1, 0.83), cf * CFrame.new(0.2, 3.2, 0.9), glow, Enum.Material.Neon)
		point(lamp, glow, 21, 1.1)
	end
end

function Scene.new(origin: Vector3, route: { Dive.Section }, character: Model, seed: number)
	local folder = Instance.new("Folder")
	folder.Name = "PrivateCaveDive"
	folder.Parent = workspace
	local chunks: { [number]: Folder } = {}
	local animations: { [number]: (number, number, Vector3) -> () } = {}
	local visuals: { [number]: Folder } = {}
	local collected: { [number]: boolean } = {}
	local mobile = PerfView.mobile or game:GetService("Players").LocalPlayer:GetAttribute("PreviewDevice") == "phone"
	local hatch: Model? = nil
	local eggGlow = part(folder, Vector3.one, CFrame.new(Dive.pos(origin, Dive.LENGTH + 4, Vector2.zero)), Color3.fromRGB(255, 201, 90), Enum.Material.SmoothPlastic)
	eggGlow.Transparency = 1
	local eggLight = point(eggGlow, eggGlow.Color, 12, 0)
	local body = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	local tank = part(folder, Vector3.new(2.15, 0.86, 0.86), CFrame.new(origin), Color3.fromRGB(184, 224, 56), Enum.Material.Metal)
	tank.Name, tank.Shape = "OxygenTank", Enum.PartType.Cylinder
	local caps: { BasePart } = {}
	for _ = 1, 2 do
		local cap = part(folder, Vector3.new(0.16, 0.93, 0.93), tank.CFrame, Color3.fromRGB(36, 56, 66), Enum.Material.Metal)
		cap.Shape = Enum.PartType.Cylinder
		table.insert(caps, cap)
	end
	local diverLight = part(folder, Vector3.one, CFrame.new(origin), Color3.fromRGB(99, 225, 252), Enum.Material.Neon)
	diverLight.Transparency = 1
	local swimLight = point(diverLight, diverLight.Color, 24, 0.74)
	local bubble = Instance.new("ParticleEmitter")
	bubble.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	bubble.Color = ColorSequence.new(Color3.fromRGB(170, 238, 255))
	bubble.LightEmission = 0.5
	bubble.EmissionDirection = Enum.NormalId.Top
	bubble.Rate, bubble.SpreadAngle = if mobile then 5 else 9, Vector2.new(18, 23)
	bubble.Lifetime, bubble.Speed = NumberRange.new(0.65, 1.4), NumberRange.new(0.65, 1.55)
	bubble.Size = NumberSequence.new(0.12, 0.33)
	bubble.Transparency = NumberSequence.new(0.35, 1)
	bubble.Parent = tank
	local fx = part(folder, Vector3.one, CFrame.new(origin), Color3.new(), Enum.Material.SmoothPlastic)
	fx.Transparency = 1
	local burst = bubble:Clone()
	burst.Rate, burst.LightEmission = 0, 0.38
	burst.SpreadAngle, burst.Lifetime, burst.Speed = Vector2.new(180, 180), NumberRange.new(0.3, 0.75), NumberRange.new(4, 12)
	burst.Parent = fx
	local confetti = burst:Clone()
	confetti.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(128, 240, 225)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(184, 154, 248)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 212, 120)),
	})
	confetti.Rotation, confetti.RotSpeed = NumberRange.new(-180, 180), NumberRange.new(-130, 130)
	confetti.Acceleration, confetti.Lifetime = Vector3.new(0, -3, 0), NumberRange.new(0.55, 1.25)
	confetti.Parent = fx
	local plankton = bubble:Clone()
	plankton.Rate, plankton.LightEmission = if mobile then 6 else 13, 0.2
	plankton.Lifetime, plankton.Speed = NumberRange.new(0.6, 1.2), NumberRange.new(1, 4)
	plankton.Shape = Enum.ParticleEmitterShape.Box
	local dust = part(folder, Vector3.new(19, 17, 20), CFrame.new(origin), Color3.new(), Enum.Material.SmoothPlastic)
	dust.Transparency = 1
	plankton.Parent = dust
	local chamber = Instance.new("Folder")
	chamber.Name = "EggChamber"
	chamber.Parent = folder
	local chamberCenter = Dive.pos(origin, Dive.LENGTH + 5, Vector2.zero)
	local pedestal = part(chamber, Vector3.new(1, 7, 7), CFrame.new(chamberCenter - Vector3.yAxis * 2.25) * CFrame.Angles(0, 0, math.pi / 2), STONE[4], Enum.Material.Slate)
	pedestal.Shape = Enum.PartType.Cylinder
	for j = 0, 11 do
		local theta = j * math.pi / 6
		local edge = Vector3.new(math.cos(theta) * 18, math.sin(theta) * 18, 0)
		part(chamber, Vector3.new(6, 12, 20), CFrame.new(chamberCenter + edge) * CFrame.Angles(0, 0, theta), STONE[4], Enum.Material.Slate)
	end
	part(chamber, Vector3.new(34, 35, 3), CFrame.new(chamberCenter - Vector3.zAxis * 10), STONE[4], Enum.Material.Slate)
	local function build(i: number)
		local s = route[i]
		if not s then return end
		local chunk = Instance.new("Folder")
		chunk.Name = "Section" .. i
		chunk.Parent = folder
		chunks[i] = chunk
		local color, glow = STONE[s.theme], GLOW[s.theme]
		local rng = Random.new(seed + i * 341)
		local base = (i - 1) * Dive.SECTION_LENGTH
		local length = Dive.SECTION_LENGTH / 5
		-- Wide bays give the route a silhouette, but the safe steering radius stays consistent.
		for slice = (if i == 1 then -1 else 0), 4 do
			local center = base + (slice + 0.5) * length
			local swell = math.sin((slice + 0.5) * math.pi / 5) * (if i % 4 == 0 then 4.4 else 1.65)
			for j = 0, 11 do
				local theta = j * math.pi / 6
				local radial = Vector2.new(math.cos(theta), math.sin(theta))
				local radius = Dive.RADIUS + 3.8 + swell + math.sin(j * 3.7 + slice * 2 + i) * 1.2
				local cf = CFrame.new(Dive.pos(origin, center, radial * radius)) * CFrame.Angles(0, 0, theta)
				local shade = color:Lerp(Color3.fromRGB(21, 33, 45), rng:NextNumber(0.05, 0.5))
				part(chunk, Vector3.new(7.2, 14.9, length + 1.6), cf, shade, Enum.Material.Rock)
				if j % (if mobile then 3 else 2) == 0 then
					local facet = cf * CFrame.new(-2.75, rng:NextNumber(-2.6, 2.6), rng:NextNumber(-7.5, 7.5)) * CFrame.Angles(0.9, rng:NextNumber(-0.4, 0.4), math.pi / 2)
					wedge(chunk, Vector3.new(rng:NextNumber(5.5, 8.2), rng:NextNumber(2.6, 4.4), rng:NextNumber(10, 17)), facet, shade:Lerp(color, 0.55), Enum.Material.Slate)
				end
				if j % 4 == slice % 4 and (not mobile or slice % 2 == 0) then
					local ledge = cf * CFrame.new(-3.0, rng:NextNumber(-1, 1), 1) * CFrame.Angles(0, 0, math.pi / 2)
					roomDetail(chunk, ledge, s.theme, rng)
				end
			end
			if slice == 0 or (not mobile and slice == 3) then
				local lantern = part(chunk, Vector3.one, CFrame.new(Dive.pos(origin, center, Vector2.new(if slice % 4 == 0 then 9 else -9, 5))), glow, Enum.Material.Neon)
				lantern.Transparency = 1
				point(lantern, glow, 24, 0.78)
			end
		end
		local pickups: { { item: Model, pick: Dive.Pickup } } = {}
		for j, pick in s.pickups do
			local id = (i - 1) * 8 + j
			if collected[id] then continue end
			local model = Instance.new("Folder")
			model.Name, model.Parent = pick.kind .. id, chunk
			visuals[id] = model
			local center = Dive.pos(origin, pick.at, pick.offset)
			if pick.kind == "ring" then
				Models.build("Ring", model):PivotTo(CFrame.new(center))
			elseif pick.kind == "air" then
				local orb = Models.build("Air", model)
				orb:PivotTo(CFrame.new(center))
				local mark = Instance.new("BillboardGui")
				mark.Size, mark.AlwaysOnTop, mark.MaxDistance = UDim2.fromOffset(44, 36), false, 62
				mark.StudsOffsetWorldSpace = Vector3.new(0, 1.8, 0)
				mark.Parent = orb:FindFirstChild("Pearl")
				local label = Instance.new("TextLabel")
				label.Size, label.BackgroundTransparency = UDim2.fromScale(1, 1), 1
				label.Text, label.Font, label.TextSize = "+4s", Enum.Font.GothamBold, 17
				label.TextColor3, label.TextStrokeTransparency = Color3.new(1, 1, 1), 0.15
				label.Parent = mark
				table.insert(pickups, { item = orb, pick = pick })
			else
				local gem = Models.build("Gem", model)
				gem:PivotTo(CFrame.new(center))
				table.insert(pickups, { item = gem, pick = pick })
			end
		end
		local lip = if s.hazard == 1 then opening(chunk, origin, s) else nil
		local hazard: Model? = nil
		local warnings: { BasePart } = {}
		if not lip then
			local jelly = s.hazard == 2
			hazard = Models.build(if jelly then "Jelly" else "Rock", chunk)
			local lanes = if jelly then { 0 } else { -8.5, 0, 8.5 }
			for _, x in lanes do
				local p = part(chunk, if jelly then Vector3.new(24, 0.25, 0.35) else Vector3.new(0.32, 27, 0.35), CFrame.new(Dive.pos(origin, s.at - 1.4, Vector2.new(x, if jelly then s.gap.Y * 0.55 else 0))), Color3.fromRGB(255, 156, 72), Enum.Material.Neon)
				table.insert(warnings, p)
			end
		end
		local fish: { Model } = {}
		for j = 1, if mobile then 3 else 6 do
			local f = Models.build("Fish", chunk)
			table.insert(fish, f)
		end
		animations[i] = function(now, along, diver)
			for _, visual in pickups do
				if not visual.item.Parent then continue end
				local pick = visual.pick
				local center = Dive.pos(origin, pick.at, pick.offset)
				visual.item:PivotTo(if pick.kind == "air" then CFrame.new(center + Vector3.yAxis * math.sin(now * 2.1) * 0.15)
					else CFrame.new(center) * CFrame.Angles(0, now * 1.6 + pick.at * 0.15, math.sin(now * 2) * 0.1))
			end
			if lip then
				local near = math.clamp(1 - math.abs(s.at - along) / 72, 0, 1)
				for _, piece in lip do piece.Transparency = 0.31 - (0.19 + math.sin(now * 7) * 0.09) * near end
			elseif hazard then
				local center, live, cycle = Dive.hazard(s, now)
				local cf = CFrame.new(Dive.pos(origin, s.at, center)) * CFrame.Angles(0, math.pi, if s.hazard == 3 then math.sin(now * 3) * 0.06 else 0)
				Models.pose(hazard, cf, now)
				Models.opacity(hazard, if s.hazard == 2 then (if live then 0 else 0.82) else (if live then 0 else 1))
				for j, line in warnings do
					local warn = if s.hazard == 2 then cycle < 0.65 else cycle < 0.8 and j == math.floor(center.X / 8.5) + 2
					line.Transparency = if warn then 0.21 + math.sin(now * 14) * 0.13 else 0.87
				end
			end
			for j, visual in fish do
				local at = base + 69 + j * 1.6
				local near = math.clamp(1 - math.abs(diver.Z - (origin.Z - at)) / 18, 0, 1)
				local offset = Vector2.new(6.0 + j * 0.56 + near * 2 + math.sin(now * 1.7 + j * 0.24) * 1.4, 6.4 + math.cos(now * 1.8 + j) * 1.65)
				Models.pose(visual, CFrame.new(Dive.pos(origin, at, offset)) * CFrame.Angles(0, -0.8 - near, 0), now + j * 0.2)
			end
		end
	end

	local view = {}
	local finishRing: { BasePart }? = nil
	function view.cue(kind: string, id: number?, pos: Vector3)
		if id then
			collected[id] = true
			local visual = visuals[id]
			if visual then visual:Destroy() visuals[id] = nil end
			local pick = route[(id - 1) // 8 + 1].pickups[(id - 1) % 8 + 1]
			if pick then pos = Dive.pos(origin, pick.at, pick.offset) end
		end
		fx.Position = pos
		burst.Color = ColorSequence.new(if kind == "hit" then Color3.fromRGB(179, 145, 116) elseif kind == "gem" or kind == "found" then Color3.fromRGB(255, 226, 140) else Color3.fromRGB(126, 241, 255))
		if kind == "found" then
			burst:Emit(if mobile then 9 else 16)
			confetti:Emit(if mobile then 12 else 22)
		else
			burst:Emit(if mobile then 4 else 8)
		end
	end
	function view.step(along: number, pos: Vector3, sp: string?, reveal: number?, now: number)
		local i = math.clamp(math.floor(along / Dive.SECTION_LENGTH) + 1, 1, Dive.SECTIONS)
		local within = along - (i - 1) * Dive.SECTION_LENGTH
		for n, chunk in chunks do
			if n < i - 1 or (n == i - 1 and within > 25) then
				chunk:Destroy()
				chunks[n], animations[n] = nil, nil
				for j in route[n].pickups do visuals[(n - 1) * 8 + j] = nil end
			end
		end
		if not chunks[i] then
			build(i)
		elseif within > 80 and i < Dive.SECTIONS and not chunks[i + 1] then
			build(i + 1)
		end
		diverLight.Position = pos - Vector3.zAxis * 5 + Vector3.yAxis * 2
		dust.Position = pos - Vector3.zAxis * 17
		if not reveal then
			for _, animate in animations do animate(now, along, pos) end
		end
		if body and body:IsA("BasePart") then
			tank.CFrame = body.CFrame * CFrame.new(0, 0, body.Size.Z * 0.5 + 0.4) * CFrame.Angles(0, 0, math.pi / 2)
			for k, cap in caps do cap.CFrame = tank.CFrame * CFrame.new(if k == 1 then -0.68 else 0.68, 0, 0) end
		end
		if sp and reveal then
			local center = pos + Vector3.new(0, 0.3 + math.min(reveal, 1), -3.2)
			if not hatch then
				local egg = MonsterModels.buildEgg(sp, 1.65, false, nil)
				for _, item in egg:GetDescendants() do
					if item:IsA("BasePart") and item.Material == Enum.Material.Neon then item.Material = Enum.Material.SmoothPlastic end
					if item:IsA("Light") or item:IsA("ParticleEmitter") then item.Enabled = false end
				end
				egg.Parent = folder
				hatch = egg
				finishRing = ring(folder, center, 1, 16, 0.14, Color3.fromRGB(243, 225, 154))
				swimLight.Enabled, bubble.Enabled, plankton.Enabled = false, false, false
				for _, item in folder:GetDescendants() do
					if item:IsA("Light") and item ~= eggLight then item.Enabled = false end
				end
				view.cue("found", nil, center)
			end
			hatch:PivotTo(CFrame.new(center) * CFrame.Angles(0, reveal * 0.65, 0))
			eggGlow.Position = center
			eggLight.Brightness = 0.9 * math.clamp(reveal / 0.6, 0, 1)
			local rim = finishRing
			if rim then
				for j, segment in rim do
					local u = math.clamp(reveal / 0.65, 0, 1)
					local a = (j - 1) * math.tau / #rim
					local radial = Vector3.new(math.cos(a), math.sin(a), 0)
					local centerline = center + radial * (1 + 6 * u)
					segment.CFrame = CFrame.lookAt(centerline, centerline + Vector3.new(-radial.Y, radial.X, 0), Vector3.zAxis)
					segment.Size, segment.Transparency = Vector3.new(0.13, 0.13, 0.5 + u * 2.3), u
				end
			end
		end
	end
	function view.destroy() folder:Destroy() end
	return view
end

return Scene
