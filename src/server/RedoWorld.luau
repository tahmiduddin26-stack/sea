--!strict
-- The redo's world (Config.REDO, docs/REDO_PLAN.md): a clean island with four vendor stalls and the
-- leaderboards, a dock along its sea side with a finger pier out to each ship, the LANE of seas
-- running out from the bows, the battle arenas behind the island and a box of swim walls.
-- WorldBuilder.build calls into this when Config.REDO.world is on; the ships themselves still
-- come from WorldBuilder.buildShip (placed by Config.redoShipCf).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Stats = require(ReplicatedStorage.Shared.Stats)
local Npc = require(ReplicatedStorage.Shared.Npc)

local RedoWorld = {}

local R = Config.REDO
local WOOD = Color3.fromRGB(150, 96, 56)
local WOOD_DARK = Color3.fromRGB(105, 64, 38)
local WOOD_LIGHT = Color3.fromRGB(196, 140, 86)
local SAND = Color3.fromRGB(240, 214, 150)
local GRASS = Color3.fromRGB(110, 200, 90)
local WHITE = Color3.fromRGB(250, 248, 240)
local INK = Color3.fromRGB(12, 24, 44)

local function box(parent: Instance, frame: CFrame, size: Vector3, pos: Vector3, color: Color3, mat: Enum.Material?, extra: { [string]: any }?): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = frame * CFrame.new(pos)
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	if extra then
		for k, v in extra do
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

local function ball(parent: Instance, frame: CFrame, size: Vector3, pos: Vector3, color: Color3, mat: Enum.Material?, extra: { [string]: any }?): BasePart
	local p = box(parent, frame, size, pos, color, mat, extra)
	p.Shape = Enum.PartType.Ball
	return p
end

local function cylinder(parent: Instance, cf: CFrame, length: number, diameter: number, color: Color3, mat: Enum.Material?, extra: { [string]: any }?): BasePart
	-- a cylinder's axis is its X: `cf` points its length straight up
	local p = box(parent, cf * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(length, diameter, diameter), Vector3.zero, color, mat, extra)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- Fredoka text painted on one face of a part
local function faceText(part: BasePart, face: Enum.NormalId, lines: { { text: string, color: Color3, size: number } }, bg: Color3?)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = part
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Vertical
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Parent = gui
	if bg then
		local f = Instance.new("Frame")
		f.Size = UDim2.fromScale(1, 1)
		f.BackgroundColor3 = bg
		f.BorderSizePixel = 0
		f.ZIndex = 0
		f.Parent = gui
	end
	for _, l in lines do
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(0.94, l.size)
		t.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
		t.TextScaled = true
		t.Text = l.text
		t.TextColor3 = l.color
		t.Parent = gui
		local st = Instance.new("UIStroke")
		st.Thickness = 5
		st.Color = INK
		st.Parent = t
	end
end

local function billboard(parent: BasePart, text: string, size: UDim2, offset: Vector3, color: Color3, maxDist: number?): BillboardGui
	local bb = Instance.new("BillboardGui")
	bb.Size = size
	bb.StudsOffset = offset
	bb.AlwaysOnTop = false
	bb.LightInfluence = 0
	bb.MaxDistance = maxDist or 300
	bb.Parent = parent
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = color
	t.Parent = bb
	local st = Instance.new("UIStroke")
	st.Thickness = 4
	st.Color = INK
	st.Parent = t
	return bb
end

local function palm(parent: Instance, at: Vector3, seed: number)
	local rng = Random.new(seed)
	local h = rng:NextNumber(12, 18)
	local lean = CFrame.Angles(rng:NextNumber(-0.18, 0.18), 0, rng:NextNumber(-0.18, 0.18))
	local base = CFrame.new(at) * lean
	for k = 0, 5 do
		cylinder(parent, base * CFrame.new(0, (k + 0.5) * h / 6, 0), h / 6 + 0.1, 1.7 - k * 0.12, if k % 2 == 0 then Color3.fromRGB(150, 110, 70) else Color3.fromRGB(130, 92, 58), Enum.Material.Wood)
	end
	local top = base * CFrame.new(0, h, 0)
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2 + rng:NextNumber(0, 0.4)
		box(
			parent,
			top * CFrame.Angles(0, a, 0) * CFrame.Angles(math.rad(-22), 0, 0),
			Vector3.new(2.6, 0.35, 9),
			Vector3.new(0, 0, -4.2),
			Color3.fromRGB(70, 180, 80),
			Enum.Material.Grass,
			{ CanCollide = false }
		)
	end
	ball(parent, top, Vector3.new(1.6, 1.6, 1.6), Vector3.new(0.6, -0.8, 0.4), Color3.fromRGB(120, 80, 40))
end

---------------------------------------------------------------------------
-- The island: a sand disc and grass top, palms, four vendor stalls in a row facing the dock and
-- two leaderboards behind them. The vendor prompts carry a "Menu" attribute the client opens.
---------------------------------------------------------------------------
RedoWorld.VENDORS = {
	{ menu = "Upgrades", title = "UPGRADES", sub = "Make your cannon better", color = Color3.fromRGB(26, 140, 240), keeper = "Gunner Gus", hat = "cap" },
	{ menu = "Rank", title = "RANK UP", sub = "Shoot further out to sea", color = Color3.fromRGB(150, 90, 240), keeper = "Admiral Ada", hat = "captain" },
	{ menu = "Quests", title = "QUESTS", sub = "Jobs for coins and pearls", color = Color3.fromRGB(46, 206, 120), keeper = "Quest Quinn", hat = "cap" },
	{ menu = "Sell", title = "SELL", sub = "Sell monsters for coins", color = Color3.fromRGB(255, 72, 84), keeper = "Trader Tess", hat = "tricorn" },
}

local function stall(parent: Instance, f: CFrame, v: any, seed: number)
	-- f: the stall's centre on the ground, its counter faces -Z (towards the dock)
	local m = Instance.new("Model")
	m.Name = v.menu .. "Stall"
	m.Parent = parent
	m:SetAttribute("Stand", m.Name)
	box(m, f, Vector3.new(16, 0.8, 12), Vector3.new(0, 0.4, 0), WOOD_DARK, Enum.Material.WoodPlanks)
	-- back wall and side posts
	box(m, f, Vector3.new(15, 9, 0.8), Vector3.new(0, 5, 5.4), WOOD, Enum.Material.WoodPlanks)
	for _, x in { -7.2, 7.2 } do
		box(m, f, Vector3.new(1, 10, 1), Vector3.new(x, 5.4, -4.6), WOOD_DARK)
		box(m, f, Vector3.new(1, 10, 1), Vector3.new(x, 5.4, 5), WOOD_DARK)
	end
	-- striped awning, sloping down to the front
	for k = 0, 7 do
		local x = -7 + k * 2
		box(m, f * CFrame.new(0, 11, 0) * CFrame.Angles(math.rad(14), 0, 0), Vector3.new(2, 0.5, 12.6), Vector3.new(x + 1, 0, 0), if k % 2 == 0 then v.color else WHITE)
	end
	-- the scalloped front edge
	for k = 0, 7 do
		ball(m, f, Vector3.new(2, 1.4, 1), Vector3.new(-7 + k * 2 + 1, 9.1, -6.1), if k % 2 == 0 then v.color else WHITE, nil, { CanCollide = false })
	end
	-- counter
	local counter = box(m, f, Vector3.new(14, 3.4, 2.6), Vector3.new(0, 2.5, -3.4), WOOD_LIGHT, Enum.Material.WoodPlanks)
	box(m, f, Vector3.new(14.4, 0.4, 3), Vector3.new(0, 4.4, -3.4), v.color)
	faceText(counter, Enum.NormalId.Front, { { text = v.title, color = WHITE, size = 0.9 } })
	-- the sign on the roof
	local sign = box(m, f, Vector3.new(14, 4.2, 0.8), Vector3.new(0, 15.6, 1), WHITE)
	box(m, f, Vector3.new(14.8, 5, 0.6), Vector3.new(0, 15.6, 1.4), v.color)
	faceText(sign, Enum.NormalId.Front, { { text = v.title, color = WHITE, size = 0.58 }, { text = string.upper(v.sub), color = Color3.fromRGB(255, 230, 120), size = 0.3 } }, v.color)
	-- the keeper
	Npc.build(m, f * CFrame.new(0, 0.8, 0.8) * CFrame.Angles(0, 0, 0), { name = v.keeper, anim = "wave", shirt = v.color, hat = v.hat }, seed)
	-- the prompt: an invisible anchor in front of the counter
	local anchor = box(m, f, Vector3.new(14, 5, 6), Vector3.new(0, 2.5, -7), Color3.new(1, 1, 1), nil, { Transparency = 1, CanCollide = false, CanQuery = false, Name = "Anchor" })
	local pp = Instance.new("ProximityPrompt")
	pp.Name = "VendorPrompt"
	pp.ActionText = "Open"
	pp.ObjectText = v.title
	pp.HoldDuration = 0
	pp.MaxActivationDistance = 14
	pp.RequiresLineOfSight = false
	pp:SetAttribute("Menu", v.menu)
	pp.Parent = anchor
	billboard(anchor, v.title, UDim2.fromOffset(260, 50), Vector3.new(0, 18, 0), v.color, 220)
	return m
end

local function boardFace(parent: Instance, f: CFrame, name: string, title: string, color: Color3): BasePart
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	for _, x in { -7.5, 7.5 } do
		box(m, f, Vector3.new(1.4, 22, 1.4), Vector3.new(x, 11, 0), WOOD_DARK)
	end
	-- a coloured cap on top (the title itself is drawn on the face by LeaderboardService)
	box(m, f, Vector3.new(17, 3, 1.6), Vector3.new(0, 21.5, 0), color)
	m:SetAttribute("Title", title)
	-- LeaderboardService draws the rows on this part (both faces)
	local face = box(m, f, Vector3.new(14, 14, 0.8), Vector3.new(0, 12.5, 0), Color3.fromRGB(24, 52, 90))
	face.Name = "Face"
	return face
end

function RedoWorld.buildIsland(world: Instance): { [string]: BasePart }
	local isle = Instance.new("Model")
	isle.Name = "Island"
	isle.Parent = world
	local c = CFrame.new(0, Config.SEA_LEVEL, 0)
	-- a long oval island along the dock (half-widths RX across, RZ deep) so the stalls get room
	local RZ = R.islandRadius
	local RX = R.islandHalfWidth
	-- blocky oval: a core slab plus a ring of overlapping slabs round the edge, then a grass top
	local function oval(rx: number, rz: number, y: number, h: number, color: Color3, mat: Enum.Material, n: number)
		box(isle, c, Vector3.new(rx * 1.7, h, rz * 1.7), Vector3.new(0, y, 0), color, mat)
		for i = 0, n - 1 do
			local a = i / n * math.pi * 2
			local p = Vector3.new(math.cos(a) * rx * 0.86, y, math.sin(a) * rz * 0.86)
			local tangent = Vector3.new(-math.sin(a) * rx, 0, math.cos(a) * rz).Unit
			local seg = 2 * math.pi * math.sqrt((rx * rx + rz * rz) / 2) / n + 6
			box(isle, CFrame.lookAt(c * p, c * p + tangent), Vector3.new(rz * 0.32, h, seg), Vector3.zero, color, mat)
		end
	end
	oval(RX, RZ, -1, 6, SAND, Enum.Material.Sand, 28)
	oval(RX * 0.72, RZ * 0.6, 2.6, 2, GRASS, Enum.Material.Grass, 22)
	-- a sandy plaza in front of the stalls (towards the dock)
	box(isle, c, Vector3.new(RX * 1.5, 2.1, 30), Vector3.new(0, 2.62, -RZ * 0.62), SAND, Enum.Material.Sand)
	-- palms along the back
	for i = 0, 13 do
		local x = -RX * 0.8 + i / 13 * RX * 1.6
		local z = RZ * (0.35 + (i % 3) * 0.12)
		palm(isle, Vector3.new(x, 3.6, z), 40 + i)
	end
	-- the four vendors in a row facing the dock, well apart
	local vend = Instance.new("Folder")
	vend.Name = "Vendors"
	vend.Parent = isle
	local n = #RedoWorld.VENDORS
	for i, v in RedoWorld.VENDORS do
		local x = (i - (n + 1) / 2) * R.vendorSpacing
		stall(vend, c * CFrame.new(x, 3.6, -22), v, 70 + i)
	end
	-- leaderboards at both ends, turned towards the middle of the dock
	local faces = {}
	local bx = (n + 1) / 2 * R.vendorSpacing
	faces.Depth = boardFace(isle, c * CFrame.new(-bx, 3.6, -14) * CFrame.Angles(0, math.rad(-25), 0), "DepthBoard", "DEEPEST DIVERS", Color3.fromRGB(26, 140, 240))
	faces.Catches = boardFace(isle, c * CFrame.new(bx, 3.6, -14) * CFrame.Angles(0, math.rad(25), 0), "CatchBoard", "TOP CATCHERS", Color3.fromRGB(255, 160, 30))
	return faces
end

---------------------------------------------------------------------------
-- The dock: a boardwalk along the island's sea side, and a finger pier from it out to each ship's
-- port boarding stairs (WorldBuilder's buildBoardingRamp: ship z 4..16.5, x -34.4..-41).
---------------------------------------------------------------------------
function RedoWorld.buildDock(world: Instance)
	local dock = Instance.new("Model")
	dock.Name = "Dock"
	dock.Parent = world
	local top = 2 -- walking height (the island sand)
	local half = R.shipSpacing * Config.SHIP_COUNT / 2 + 10
	local z0 = R.dockZ
	local depth = 14
	local c = CFrame.new(0, Config.SEA_LEVEL, z0 + depth / 2)
	box(dock, c, Vector3.new(half * 2, 1, depth), Vector3.new(0, top - 0.5, 0), WOOD_LIGHT, Enum.Material.WoodPlanks)
	for x = -half + 4, half - 4, 12 do
		for _, z in { -depth / 2 + 1, depth / 2 - 1 } do
			cylinder(dock, c * CFrame.new(x, top - 4, z), 8, 1.4, WOOD_DARK, Enum.Material.Wood)
		end
	end
	-- the sea-side rail, with a gap at each finger pier
	local gaps = {}
	for i = 1, Config.SHIP_COUNT do
		local cf = Config.redoShipCf(i)
		table.insert(gaps, (cf * Vector3.new(RedoWorld.rampCentreX(), 0, 0)).X)
	end
	local function railSpan(x0: number, x1: number)
		if x1 - x0 < 1 then
			return
		end
		box(dock, c, Vector3.new(x1 - x0, 0.5, 0.5), Vector3.new((x0 + x1) / 2, top + 2.6, -depth / 2 + 0.3), WOOD_DARK, nil, { CanCollide = false })
		box(dock, c, Vector3.new(x1 - x0, 5, 0.4), Vector3.new((x0 + x1) / 2, top + 2.5, -depth / 2 + 0.3), Color3.new(1, 1, 1), nil, { Transparency = 1, CanQuery = false, Name = "DockWall" })
	end
	local x = -half
	table.sort(gaps)
	for _, g in gaps do
		railSpan(x, g - 4)
		x = g + 4
	end
	railSpan(x, half)
	-- one gentle ramp per ship: from the dock straight up along the hull's port side to a gap in the
	-- rail just in front of the stern castle (Config.REDO.board, WorldBuilder leaves that gap open)
	for i = 1, Config.SHIP_COUNT do
		RedoWorld.buildShipRamp(dock, Config.redoShipCf(i), top)
	end
end

-- Ship-space numbers for the boarding ramp (port side, x < 0)
local RAMP_X0, RAMP_W = Config.SHIP_WIDTH / 2 + 0.4, 9 -- inner edge (against the hull), width

function RedoWorld.rampCentreX(): number
	return -(RAMP_X0 + RAMP_W / 2)
end

function RedoWorld.buildShipRamp(parent: Instance, cf: CFrame, dockTop: number)
	local B = Config.REDO.board
	local deckTop = Config.DECK_Y + 0.4
	local zTop = B[2] -- the ramp meets the landing here (ship z)
	local zFoot = cf:PointToObjectSpace(Vector3.new(0, 0, R.dockZ)).Z -- the dock's sea edge
	local run = zFoot - zTop
	local rise = deckTop - dockTop
	local cx = RedoWorld.rampCentreX()
	local m = Instance.new("Model")
	m.Name = "BoardRamp"
	m.Parent = parent
	-- what you walk on: an invisible wedge, tallest at the bow end (-Z)
	local ramp = Instance.new("WedgePart")
	ramp.Name = "RampWalk"
	ramp.Anchored = true
	ramp.Transparency = 1
	ramp.Size = Vector3.new(RAMP_W, rise, run)
	ramp.CFrame = cf * CFrame.new(cx, dockTop + rise / 2, zTop + run / 2) * CFrame.Angles(0, math.pi, 0)
	ramp.Parent = m
	-- what you see: a sloped plank deck with cross slats on top of the wedge
	local p0 = Vector3.new(cx, dockTop - 0.3, zFoot)
	local p1 = Vector3.new(cx, deckTop - 0.3, zTop)
	local along = cf * CFrame.lookAt((p0 + p1) / 2, p1)
	local len = (p1 - p0).Magnitude
	box(m, along, Vector3.new(RAMP_W, 0.6, len), Vector3.zero, WOOD_LIGHT, Enum.Material.WoodPlanks, { CanCollide = false })
	for k = 1, math.floor(len / 3) do
		box(m, along, Vector3.new(RAMP_W, 0.25, 0.5), Vector3.new(0, 0.4, len / 2 - k * 3), WOOD_DARK, nil, { CanCollide = false })
	end
	-- the landing, flush with the deck, across the gap in the rail
	box(m, cf, Vector3.new(RAMP_W, 0.8, B[2] - B[1]), Vector3.new(cx, deckTop - 0.4, (B[1] + B[2]) / 2), WOOD_LIGHT, Enum.Material.WoodPlanks)
	-- legs down into the water
	for k = 0, math.floor(run / 12) do
		local z = zFoot - k * 12
		local h = dockTop + rise * (k * 12 / run) + 4
		for _, sx in { -RAMP_W / 2 + 0.6, RAMP_W / 2 - 0.6 } do
			cylinder(m, cf * CFrame.new(cx + sx, h / 2 - 4, z), h, 1, WOOD_DARK, Enum.Material.Wood)
		end
	end
	-- handrail on the outer side (sloped, then along the landing) with an invisible wall under it
	local outer = cx - RAMP_W / 2 + 0.2
	local r0 = Vector3.new(outer, dockTop + 2.8, zFoot)
	local r1 = Vector3.new(outer, deckTop + 2.8, zTop)
	box(m, cf * CFrame.lookAt((r0 + r1) / 2, r1), Vector3.new(0.4, 0.4, (r1 - r0).Magnitude), Vector3.zero, WOOD_DARK, nil, { CanCollide = false })
	box(
		m,
		cf * CFrame.lookAt((r0 + r1) / 2 - Vector3.new(0, 2.4, 0), r1 - Vector3.new(0, 2.4, 0)),
		Vector3.new(0.4, 6, (r1 - r0).Magnitude),
		Vector3.zero,
		Color3.new(1, 1, 1),
		nil,
		{ Transparency = 1, CanQuery = false, Name = "RampWall" }
	)
	box(m, cf, Vector3.new(0.4, 0.4, B[2] - B[1]), Vector3.new(outer, deckTop + 2.8, (B[1] + B[2]) / 2), WOOD_DARK, nil, { CanCollide = false })
	box(m, cf, Vector3.new(RAMP_W, 0.4, 0.4), Vector3.new(cx, deckTop + 2.8, B[1] + 0.2), WOOD_DARK, nil, { CanCollide = false })
	box(m, cf, Vector3.new(RAMP_W, 6, 0.4), Vector3.new(cx, deckTop + 3, B[1] + 0.2), Color3.new(1, 1, 1), nil, { Transparency = 1, CanQuery = false, Name = "RampWall" })
	box(m, cf, Vector3.new(0.4, 6, B[2] - B[1]), Vector3.new(outer, deckTop + 3, (B[1] + B[2]) / 2), Color3.new(1, 1, 1), nil, { Transparency = 1, CanQuery = false, Name = "RampWall" })
end

---------------------------------------------------------------------------
-- The cliff (user, 2026-12-13: the ships are gone). Every player owns a plot on top of a sea cliff:
-- grass, a water pen in the middle where their monsters swim, and the net cannon at the cliff edge
-- looking out over the lane. Plot i stands where ship i stood (Config.redoShipCf; plot space -Z =
-- towards the lane, y 0 = the ground). A grassy ramp runs down from the back of the plateau to the
-- island. The plot hands the services the same table a ship did (WorldBuilder.Ship), with `plot = true`.
---------------------------------------------------------------------------
local ROCK = Color3.fromRGB(128, 112, 100)
local ROCK_DARK = Color3.fromRGB(98, 86, 80)
local STONE = Color3.fromRGB(222, 214, 196)
local PLOT_COLORS = {
	Color3.fromRGB(255, 110, 120),
	Color3.fromRGB(255, 200, 60),
	Color3.fromRGB(110, 220, 120),
	Color3.fromRGB(80, 190, 255),
	Color3.fromRGB(180, 120, 255),
	Color3.fromRGB(255, 150, 70),
}
local SEA_FLOOR = -32 -- world y the cliff stands on
local PLOT_HALF = R.shipSpacing / 2

-- A block of cliff from the sea floor up to `top` (default the plateau), with a grass skin on top.
-- x0..x1, z0..z1 and top are in frame `f`, whose y 0 is the plateau's ground.
local function cliffBlock(parent: Instance, f: CFrame, x0: number, x1: number, z0: number, z1: number, top: number?)
	if x1 - x0 < 0.1 or z1 - z0 < 0.1 then
		return
	end
	local t = top or 0
	local bottom = SEA_FLOOR - R.deckY
	local h = t - 1 - bottom
	local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
	box(parent, f, Vector3.new(x1 - x0, h, z1 - z0), Vector3.new(cx, bottom + h / 2, cz), ROCK, Enum.Material.Slate)
	box(parent, f, Vector3.new(x1 - x0, 1, z1 - z0), Vector3.new(cx, t - 0.5, cz), GRASS, Enum.Material.Grass)
end

-- The shared parts of the cliff: the rocky ends, the ramp down to the island, the rail along the
-- edge and boulders on the cliff face. (The plots themselves are RedoWorld.buildPlot.)
function RedoWorld.buildCliff(world: Instance)
	local m = Instance.new("Model")
	m.Name = "Cliff"
	m.Parent = world
	local top = CFrame.new(0, R.deckY, 0)
	local half = PLOT_HALF * Config.SHIP_COUNT
	local zEdge, zBack = R.shipZ + R.edgeZ, R.shipZ + R.backZ
	-- rocky ridges close both ends of the plateau
	cliffBlock(m, top, -half - 30, -half, zEdge, zBack, 10)
	cliffBlock(m, top, half, half + 30, zEdge, zBack, 10)
	-- the ramp down to the island: a grassy wedge (tall end at the cliff), filled underneath
	local footZ, footY = -78, 2 -- where it meets the island's sand
	local run, rise = footZ - zBack, R.deckY - footY
	local w = half * 2 + 60
	local wedge = Instance.new("WedgePart")
	wedge.Anchored = true
	wedge.Size = Vector3.new(w, rise, run)
	local c = Vector3.new(0, footY + rise / 2, (footZ + zBack) / 2)
	wedge.CFrame = CFrame.lookAt(c, c + Vector3.zAxis)
	wedge.Color = GRASS
	wedge.Material = Enum.Material.Grass
	wedge.TopSurface = Enum.SurfaceType.Smooth
	wedge.Name = "Ramp"
	wedge.Parent = m
	box(m, CFrame.new(0, (SEA_FLOOR + footY) / 2, (footZ + zBack) / 2), Vector3.new(w, footY - SEA_FLOOR, run), Vector3.zero, ROCK, Enum.Material.Slate)
	-- a stone path up the ramp to each plot
	for i = 1, Config.SHIP_COUNT do
		local x = Config.redoShipCf(i).Position.X
		local path = wedge:Clone()
		path.Size = Vector3.new(10, rise, run)
		path.CFrame = CFrame.lookAt(c + Vector3.new(x, 0.12, 0), c + Vector3.new(x, 0.12, 1))
		path.Color = STONE
		path.Material = Enum.Material.Pavement
		path.Name = "Path"
		path.Parent = m
	end
	-- a wooden rail along the cliff edge, and an invisible wall so nobody falls off
	local railZ = zEdge + 1
	for x = -half, half, 8 do
		box(m, top, Vector3.new(0.8, 3.4, 0.8), Vector3.new(x, 1.7, railZ), WOOD_DARK, Enum.Material.Wood)
	end
	box(m, top, Vector3.new(half * 2, 0.6, 0.6), Vector3.new(0, 3.1, railZ), WOOD, Enum.Material.Wood)
	box(m, top, Vector3.new(half * 2, 0.5, 0.5), Vector3.new(0, 1.6, railZ), WOOD, Enum.Material.Wood)
	box(m, top, Vector3.new(half * 2 + 60, 12, 1), Vector3.new(0, 6, railZ), WHITE, nil, { Transparency = 1, CanQuery = false, Name = "EdgeWall" })
	-- boulders on the cliff face, and a strip of beach at its foot
	local rng = Random.new(77)
	for _ = 1, 26 * Config.SHIP_COUNT do
		local s = rng:NextNumber(4, 11)
		local x = rng:NextNumber(-half - 20, half + 20)
		local y = rng:NextNumber(-6, R.deckY - 7)
		local f = CFrame.new(x, y, zEdge - s * 0.2) * CFrame.Angles(rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28))
		box(m, f, Vector3.new(s, s * rng:NextNumber(0.6, 1), s), Vector3.zero, if rng:NextNumber() < 0.5 then ROCK else ROCK_DARK, Enum.Material.Slate)
	end
	box(m, CFrame.new(0, Config.SEA_LEVEL - 0.6, zEdge - 5), Vector3.new(half * 2 + 60, 2, 12), Vector3.zero, SAND, Enum.Material.Sand)
end

function RedoWorld.buildPlot(world: Instance, index: number): { [string]: any }
	local cf = Config.redoShipCf(index)
	local g = cf * CFrame.new(0, R.deckY, 0) -- plot space on the ground
	local P = R.pen
	local model = Instance.new("Model")
	model.Name = "Ship" .. index -- (kept: services and client modules find a player's spot by this name)
	model.Parent = world
	local color = PLOT_COLORS[(index - 1) % #PLOT_COLORS + 1]
	local x0, x1, e, b = -PLOT_HALF, PLOT_HALF, R.edgeZ, R.backZ
	local cz, lz = (P.z0 + P.z1) / 2, P.z1 - P.z0

	-- the ground, round the pen's hole
	cliffBlock(model, g, x0, x1, e, P.z0)
	cliffBlock(model, g, x0, x1, P.z1, b)
	cliffBlock(model, g, x0, -P.x, P.z0, P.z1)
	cliffBlock(model, g, P.x, x1, P.z0, P.z1)
	-- a stripe in the plot's colour round its edge
	for _, s in { { x1 - x0 - 2, 1.2, 0, b - 1.6 }, { 1.2, b - e - 4, x0 + 1.6, (e + b) / 2 }, { 1.2, b - e - 4, x1 - 1.6, (e + b) / 2 } } do
		box(model, g, Vector3.new(s[1], 0.1, s[2]), Vector3.new(s[3], 0.05, s[4]), color, Enum.Material.SmoothPlastic, { CanCollide = false })
	end

	-- the pen: sand floor, tiled walls, a stone rim with coloured posts, steps out, and real (terrain)
	-- water so you can swim in it with your monsters
	local floorTop = -P.depth
	box(model, g, Vector3.new(P.x * 2, 2, lz), Vector3.new(0, floorTop - 1, cz), SAND, Enum.Material.Sand)
	local under = SEA_FLOOR - R.deckY
	box(model, g, Vector3.new(P.x * 2, floorTop - 2 - under, lz), Vector3.new(0, (floorTop - 2 + under) / 2, cz), ROCK, Enum.Material.Slate)
	local TILE = Color3.fromRGB(120, 205, 235)
	box(model, g, Vector3.new(P.x * 2, P.depth, 0.4), Vector3.new(0, floorTop / 2, P.z0 + 0.2), TILE, Enum.Material.Glass)
	box(model, g, Vector3.new(P.x * 2, P.depth, 0.4), Vector3.new(0, floorTop / 2, P.z1 - 0.2), TILE, Enum.Material.Glass)
	box(model, g, Vector3.new(0.4, P.depth, lz), Vector3.new(-P.x + 0.2, floorTop / 2, cz), TILE, Enum.Material.Glass)
	box(model, g, Vector3.new(0.4, P.depth, lz), Vector3.new(P.x - 0.2, floorTop / 2, cz), TILE, Enum.Material.Glass)
	local rimW = 2.4
	box(model, g, Vector3.new(P.x * 2 + rimW * 2, 0.6, rimW), Vector3.new(0, 0.3, P.z0 - rimW / 2), STONE, Enum.Material.Limestone)
	box(model, g, Vector3.new(P.x * 2 + rimW * 2, 0.6, rimW), Vector3.new(0, 0.3, P.z1 + rimW / 2), STONE, Enum.Material.Limestone)
	box(model, g, Vector3.new(rimW, 0.6, lz), Vector3.new(-P.x - rimW / 2, 0.3, cz), STONE, Enum.Material.Limestone)
	box(model, g, Vector3.new(rimW, 0.6, lz), Vector3.new(P.x + rimW / 2, 0.3, cz), STONE, Enum.Material.Limestone)
	for _, sx in { -1, 1 } do
		for _, z in { P.z0 - rimW / 2, P.z1 + rimW / 2 } do
			box(model, g, Vector3.new(2.8, 2.6, 2.8), Vector3.new(sx * (P.x + rimW / 2), 1.3, z), STONE, Enum.Material.Limestone)
			ball(model, g, Vector3.new(2.4, 2.4, 2.4), Vector3.new(sx * (P.x + rimW / 2), 3.4, z), color)
		end
		-- steps up out of the water in both back corners
		for k = 1, 3 do
			local t = -k * 1.5 + 0.3
			box(model, g, Vector3.new(5, t - floorTop, 2), Vector3.new(sx * (P.x - 3), (t + floorTop) / 2, P.z1 - k * 2 + 1), STONE, Enum.Material.Limestone)
		end
	end
	workspace.Terrain:FillBlock(g * CFrame.new(0, (floorTop - 0.8) / 2, cz), Vector3.new(P.x * 2, P.depth - 0.8, lz), Enum.Material.Water)

	-- the nests: spots in a ring just inside the rim, each with a lily pad. The monster on a spot swims
	-- round it (client/ShipView, the "Swim" radius). Nests 1-3 (the free ones) are at the back middle,
	-- nearest where you walk in.
	local nests = {}
	local ix, iz0, iz1 = P.x - P.inset, P.z0 + P.inset, P.z1 - P.inset
	local pw, pd = ix * 2, iz1 - iz0
	local per = 2 * (pw + pd)
	local function along(s: number): Vector3
		if s < ix then
			return Vector3.new(-s, 0, iz1)
		end
		s -= ix
		if s < pd then
			return Vector3.new(-ix, 0, iz1 - s)
		end
		s -= pd
		if s < pw then
			return Vector3.new(-ix + s, 0, iz0)
		end
		s -= pw
		if s < pd then
			return Vector3.new(ix, 0, iz0 + s)
		end
		s -= pd
		return Vector3.new(ix - s, 0, iz1)
	end
	local n = #Config.NEST_SLOTS
	local LILY = Color3.fromRGB(90, 196, 96)
	for i = 1, n do
		local p = along(((i - 2) * per / n) % per)
		local f = g * CFrame.new(p.X, -0.8, p.Z)
		local pad = box(model, f, Vector3.new(5, 0.3, 5), Vector3.zero, LILY, nil, { Transparency = 1, CanCollide = false, Name = "Nest" .. i })
		pad:SetAttribute("NestIndex", i)
		pad:SetAttribute("Ghost", true)
		pad:SetAttribute("Swim", 2.6)
		cylinder(pad, f * CFrame.new(0, 0.05, 0), 0.25, 5.4, LILY, Enum.Material.SmoothPlastic, { Name = "Lily" })
		local pp = Instance.new("ProximityPrompt")
		pp.Name = "NestPrompt"
		pp.ActionText = "Place Egg"
		pp.ObjectText = "Nest"
		pp.MaxActivationDistance = 14
		pp.RequiresLineOfSight = false
		pp.KeyboardKeyCode = Enum.KeyCode.E
		pp.Parent = pad
		nests[i] = pad
	end

	-- the net cannon on a stone dais at the cliff edge
	local c = R.cannon
	cylinder(model, g * CFrame.new(c.X, 0.2, c.Z), 0.4, 20, STONE, Enum.Material.Limestone)
	cylinder(model, g * CFrame.new(c.X, 0.15, c.Z), 0.3, 21.5, color, Enum.Material.SmoothPlastic)
	RedoWorld.buildBowCannon(model, cf, index)

	-- hedges between plots (open at the back, where you walk in, and along the rail)
	if index < Config.SHIP_COUNT then
		box(model, g, Vector3.new(2.4, 3, b - e - 34), Vector3.new(x1, 1.5, (e + 12 + b - 22) / 2), Color3.fromRGB(70, 150, 70), Enum.Material.Grass)
	end
	palm(model, (g * CFrame.new(x0 + 8, 0, b - 8)).Position, 300 + index)
	palm(model, (g * CFrame.new(x1 - 8, 0, b - 8)).Position, 320 + index)

	-- the owner's name over the pen (FarmService fills in "Text" and "Best")
	local signPart = box(model, g, Vector3.new(1, 1, 1), Vector3.new(0, 24, cz), WHITE, nil, { Transparency = 1, CanCollide = false, CanQuery = false, Name = "SignAnchor" })
	local sign = Instance.new("BillboardGui")
	sign.Size = UDim2.fromScale(30, 5.4)
	sign.LightInfluence = 0
	sign.MaxDistance = 600
	sign.Enabled = false
	sign.Parent = signPart
	for _, spec in { { "Text", 0, 1, WHITE }, { "Best", 1, 0.6, Color3.fromRGB(120, 230, 255) } } do
		local t = Instance.new("TextLabel")
		t.Name = spec[1]
		t.BackgroundTransparency = 1
		t.Position = UDim2.fromScale(0, spec[2])
		t.Size = UDim2.fromScale(1, spec[3])
		t.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
		t.TextScaled = true
		t.Text = ""
		t.TextColor3 = spec[4]
		t.Parent = sign
		local st = Instance.new("UIStroke")
		st.Thickness = 3
		st.Color = INK
		st.Parent = t
	end

	-- What the old ship gave the services but a plot doesn't have (rods, egg mats, ship-upgrade board,
	-- deck gates): hidden stand-ins far underground, their prompts off, so that code keeps running.
	local unused = Instance.new("Folder")
	unused.Name = "Unused"
	unused.Parent = model
	local function stub(name: string, promptName: string?): BasePart
		local p = box(unused, g, Vector3.new(1, 1, 1), Vector3.new(0, -300, 0), WHITE, nil, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Name = name })
		if promptName then
			local pp = Instance.new("ProximityPrompt")
			pp.Name = promptName
			pp.Enabled = false
			pp.MaxActivationDistance = 0
			pp.Parent = p
		end
		return p
	end

	local arenaCf = RedoWorld.arenaCf(index)
	local spawn = g * CFrame.new(0, 3, b - 8)
	model:SetAttribute("ShipIndex", index)
	model:SetAttribute("ArenaCf", arenaCf)
	model:SetAttribute("ShipCf", cf)
	return {
		index = index,
		cf = cf,
		model = model,
		nests = nests,
		winch = stub("Winch", "WinchPrompt"),
		deepWinch = stub("DeepWinch", "DeepRodPrompt"),
		abyssWinch = stub("AbyssWinch", "AbyssRodPrompt"),
		pedestals = {},
		boards = { Floor = stub("FloorBoard", "UpgradePrompt") },
		arenaCf = arenaCf,
		spawnCf = spawn,
		sign = sign,
		quarterBarrier = stub("QuarterBarrier"),
		floor3Barrier = stub("Floor3Barrier"),
		tierShown = -1,
		sections = {},
		caps = {},
		baseSpawnCf = spawn,
		plot = true,
	}
end

---------------------------------------------------------------------------
-- The lane: for every sea a tinted sheet under the surface (the water is see-through), a buoy
-- line where it starts, its name floating over the middle and themed rocks along both edges.
-- Clients add the locks and the leaping monsters on top of this (client/LaneView, stage 4).
---------------------------------------------------------------------------
local SEA_DECOR = {
	Shallows = { rock = Color3.fromRGB(240, 220, 160), accent = Color3.fromRGB(255, 255, 255) },
	Kelp = { rock = Color3.fromRGB(90, 120, 80), accent = Color3.fromRGB(70, 200, 90) },
	Reef = { rock = Color3.fromRGB(255, 150, 170), accent = Color3.fromRGB(255, 110, 60) },
	Wreck = { rock = Color3.fromRGB(120, 90, 60), accent = Color3.fromRGB(80, 60, 40) },
	Glimmer = { rock = Color3.fromRGB(200, 240, 255), accent = Color3.fromRGB(120, 235, 255) },
	Frostkelp = { rock = Color3.fromRGB(230, 245, 255), accent = Color3.fromRGB(170, 230, 255) },
	Thunder = { rock = Color3.fromRGB(110, 110, 130), accent = Color3.fromRGB(255, 230, 80) },
	Ghostwreck = { rock = Color3.fromRGB(80, 100, 100), accent = Color3.fromRGB(150, 255, 200) },
	Vents = { rock = Color3.fromRGB(60, 50, 50), accent = Color3.fromRGB(255, 120, 40) },
	Crystal = { rock = Color3.fromRGB(120, 140, 200), accent = Color3.fromRGB(140, 200, 255) },
	Stormdeep = { rock = Color3.fromRGB(70, 90, 80), accent = Color3.fromRGB(200, 255, 90) },
	Ember = { rock = Color3.fromRGB(70, 40, 40), accent = Color3.fromRGB(255, 70, 90) },
	Midnight = { rock = Color3.fromRGB(40, 40, 80), accent = Color3.fromRGB(120, 110, 255) },
	Maw = { rock = Color3.fromRGB(60, 30, 60), accent = Color3.fromRGB(255, 60, 200) },
}

function RedoWorld.buildLane(world: Instance)
	local lane = Instance.new("Model")
	lane.Name = "Lane"
	lane.Parent = world
	local hw = Config.LANE.halfWidth
	for i, sea in Config.SEAS do
		local folder = Instance.new("Model")
		folder.Name = "Sea" .. i
		folder:SetAttribute("SeaIndex", i)
		folder.Parent = lane
		local a, b = Stats.seaSpan(i)
		local mid = Config.lanePoint(0, (a + b) / 2)
		local decor = SEA_DECOR[sea.id] or SEA_DECOR.Shallows
		-- tint under the surface
		box(
			folder,
			CFrame.new(mid),
			Vector3.new(hw * 2, 0.2, b - a),
			Vector3.new(0, 0.15, 0),
			sea.color,
			Enum.Material.SmoothPlastic,
			{ Transparency = 0.78, CanCollide = false, CanQuery = false, CastShadow = false, Name = "Tint" }
		)
		-- buoy line where the sea starts (every 30 studs, alternating the sea's colour and white)
		local k = 0
		for x = -hw + 15, hw - 15, 30 do
			local p = Config.lanePoint(x, a, 0.4)
			ball(folder, CFrame.new(p), Vector3.new(2.4, 2.4, 2.4), Vector3.zero, if k % 2 == 0 then sea.color else WHITE, nil, { CanCollide = false, CanQuery = false, Name = "Buoy" })
			k += 1
		end
		-- the rope between the buoys
		box(folder, CFrame.new(Config.lanePoint(0, a, 0.6)), Vector3.new(hw * 2 - 30, 0.25, 0.25), Vector3.zero, Color3.fromRGB(230, 210, 160), nil, { CanCollide = false, CanQuery = false })
		-- the sea's name lying flat on the water in the middle of its band, see-through, reading
		-- the right way up from the bows (a SurfaceGui on the top of an invisible sheet)
		-- (a Top-face SurfaceGui runs its width along the part's Z, so the sheet is turned a quarter
		-- turn to lay the words across the lane)
		local sheet = box(
			folder,
			CFrame.new(Config.lanePoint(0, (a + b) / 2, 0.3)) * CFrame.Angles(0, math.rad(-90), 0),
			Vector3.new((b - a) * 0.7, 0.2, 220),
			Vector3.zero,
			WHITE,
			nil,
			{ Transparency = 1, CanCollide = false, CanQuery = false, CastShadow = false, Name = "SeaName" }
		)
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Top
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 8
		gui.LightInfluence = 0
		gui.Parent = sheet
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
		t.TextScaled = true
		t.Text = string.upper(sea.name)
		t.TextColor3 = Color3.new(1, 1, 1)
		t.TextTransparency = 0.45
		t.Parent = gui
		-- themed rocks along both edges
		local rng = Random.new(i * 31)
		for _, side in { -1, 1 } do
			for n = 0, 2 do
				local d = a + (n + 0.5) / 3 * (b - a) + rng:NextNumber(-6, 6)
				local x = side * (hw + rng:NextNumber(6, 20))
				local s = rng:NextNumber(8, 16)
				local p = Config.lanePoint(x, d, s * 0.25)
				box(
					folder,
					CFrame.new(p) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6), rng:NextNumber(-0.3, 0.3)),
					Vector3.new(s, s * 0.9, s * 0.8),
					Vector3.zero,
					decor.rock,
					Enum.Material.Slate
				)
				ball(folder, CFrame.new(p), Vector3.new(s * 0.35, s * 0.35, s * 0.35), Vector3.new(0, s * 0.45, 0), decor.accent, Enum.Material.Neon, { CanCollide = false })
			end
		end
	end
	return lane
end

---------------------------------------------------------------------------
-- The bow net cannon (Config.REDO.cannon): a round turntable on the bow with a gold ring, the
-- cannon's base and a barrel model ("Barrel") the owner's client swings to aim (client/NetCannon).
-- "Man the cannon" prompt on it. Plain parts for now; the Blender cannon tiers replace the barrel.
---------------------------------------------------------------------------
function RedoWorld.buildBowCannon(parent: Instance, shipCf: CFrame, index: number)
	local c = Config.REDO.cannon
	local base = shipCf * CFrame.new(c.X, R.deckY + 0.4, c.Z)
	local m = Instance.new("Model")
	m.Name = "NetCannon"
	m:SetAttribute("ShipIndex", index)
	m.Parent = parent
	local GOLD = Color3.fromRGB(255, 205, 60)
	local IRON = Color3.fromRGB(52, 60, 78)
	local plat = cylinder(m, base * CFrame.new(0, 0.4, 0), 0.8, 16, WOOD_DARK, Enum.Material.WoodPlanks)
	plat.Name = "Turntable"
	for k = 0, 19 do
		box(m, base * CFrame.Angles(0, k / 20 * math.pi * 2, 0), Vector3.new(2.4, 0.3, 0.6), Vector3.new(0, 0.9, 7.6), GOLD, Enum.Material.Neon, { CanCollide = false })
	end
	-- the carriage (a stand-in in "Look" until the Blender tier loads: RedoWorld.setCannonTier)
	local look = Instance.new("Folder")
	look.Name = "Look"
	look.Parent = m
	box(look, base, Vector3.new(6, 2.6, 7), Vector3.new(0, 2.1, 0.5), WOOD, Enum.Material.WoodPlanks)
	for _, x in { -3.2, 3.2 } do
		local w = cylinder(look, base * CFrame.new(x, 1.5, -2) * CFrame.Angles(0, 0, math.rad(90)), 0.8, 3, WOOD_DARK)
		w.Name = "Wheel"
		local w2 = cylinder(look, base * CFrame.new(x, 1.5, 3) * CFrame.Angles(0, 0, math.rad(90)), 0.8, 3, WOOD_DARK)
		w2.Name = "Wheel"
	end
	-- the barrel (its own model so the client can swing it about the pivot)
	local barrel = Instance.new("Model")
	barrel.Name = "Barrel"
	barrel.Parent = m
	local pivot = base * CFrame.new(0, c.Y, 0)
	local tube = cylinder(barrel, pivot * CFrame.new(0, 0, -1.5) * CFrame.Angles(math.rad(90), 0, 0), 9, 3.2, IRON, Enum.Material.Metal)
	tube.Name = "Tube"
	local mouth = cylinder(barrel, pivot * CFrame.new(0, 0, -6) * CFrame.Angles(math.rad(90), 0, 0), 1, 4, GOLD, Enum.Material.Metal)
	mouth.Name = "Mouth"
	ball(barrel, pivot, Vector3.new(3.6, 3.6, 3.6), Vector3.new(0, 0, 3), IRON, Enum.Material.Metal)
	-- a rolled-up net poking out of the muzzle
	ball(barrel, pivot, Vector3.new(2.4, 2.4, 2.4), Vector3.new(0, 0, -6.4), Color3.fromRGB(240, 225, 180), Enum.Material.Fabric, { Name = "NetBall" })
	for _, p in barrel:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = false
		end
	end
	barrel.WorldPivot = pivot -- (no PrimaryPart: it would override this pivot and PivotTo would twist the tube)
	-- the prompt
	local anchor = box(m, base, Vector3.new(10, 6, 10), Vector3.new(0, 3, 0), Color3.new(1, 1, 1), nil, { Transparency = 1, CanCollide = false, CanQuery = false, Name = "Anchor" })
	local pp = Instance.new("ProximityPrompt")
	pp.Name = "CannonPrompt"
	pp.ActionText = "Man the cannon"
	pp.ObjectText = "Net Cannon"
	pp.HoldDuration = 0
	pp.MaxActivationDistance = 16
	pp.RequiresLineOfSight = false
	pp.KeyboardKeyCode = Enum.KeyCode.E
	pp.Parent = anchor
	billboard(anchor, "NET CANNON", UDim2.fromOffset(240, 46), Vector3.new(0, 9, 0), GOLD, 160)
	m:SetAttribute("Pivot", pivot)
	return m
end

-- The Blender cannons (Config.REDO.cannonAsset): every part is named T<tier>_<B|C>_<Class>; the class
-- picks its colour and material here. Neon classes glow.
local CANNON_LOOK: { [string]: { any } } = {
	Wood = { Color3.fromRGB(176, 118, 70), Enum.Material.Wood },
	WoodDark = { Color3.fromRGB(110, 68, 40), Enum.Material.Wood },
	Iron = { Color3.fromRGB(56, 62, 78), Enum.Material.Metal },
	Steel = { Color3.fromRGB(170, 178, 192), Enum.Material.Metal },
	Brass = { Color3.fromRGB(222, 164, 70), Enum.Material.Metal },
	Gold = { Color3.fromRGB(255, 200, 50), Enum.Material.Metal },
	Rope = { Color3.fromRGB(222, 196, 140), Enum.Material.Fabric },
	Net = { Color3.fromRGB(246, 236, 196), Enum.Material.Fabric },
	Navy = { Color3.fromRGB(34, 58, 120), Enum.Material.SmoothPlastic },
	Coral = { Color3.fromRGB(255, 120, 140), Enum.Material.SmoothPlastic },
	CoralDark = { Color3.fromRGB(205, 70, 105), Enum.Material.SmoothPlastic },
	Crystal = { Color3.fromRGB(110, 240, 255), Enum.Material.Neon },
	Purple = { Color3.fromRGB(110, 50, 180), Enum.Material.SmoothPlastic },
	PurpleDark = { Color3.fromRGB(78, 30, 130), Enum.Material.SmoothPlastic },
	Pink = { Color3.fromRGB(255, 130, 215), Enum.Material.Neon },
	Gem = { Color3.fromRGB(255, 215, 80), Enum.Material.Neon },
	White = { Color3.fromRGB(250, 250, 245), Enum.Material.SmoothPlastic },
}

-- the loaded asset, fitted so its pivot is the cannon's own frame (origin = the barrel pivot) and its
-- scale is 1 stud per unit; nil if it failed to load (the stand-in parts stay)
local cannonTemplate: Model? = nil
local cannonTried = false
local function loadCannons(): Model?
	if cannonTried then
		return cannonTemplate
	end
	cannonTried = true
	local ok, asset = pcall(function()
		return game:GetService("InsertService"):LoadAsset(Config.REDO.cannonAsset)
	end)
	if not ok or not asset then
		warn("[Cannon] tiers failed to load", asset)
		return nil
	end
	local m = Instance.new("Model")
	m.Name = "CannonTiers"
	for _, d in asset:GetDescendants() do
		if d:IsA("BasePart") then
			d.Parent = m
		end
	end
	asset:Destroy()
	local a = m:FindFirstChild("Anchor") :: BasePart?
	local b = m:FindFirstChild("AnchorZ") :: BasePart?
	local c = m:FindFirstChild("AnchorY") :: BasePart?
	if not a or not b or not c then
		warn("[Cannon] tiers have no markers")
		return nil
	end
	for _, p in m:GetChildren() do
		local part = p :: BasePart
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		local cls = string.split(part.Name, "_")[3]
		local lk = cls and CANNON_LOOK[string.split(cls, ".")[1]]
		if lk then
			part.Color = lk[1]
			part.Material = lk[2]
		end
	end
	-- (same fit as the ship hulls: the markers are 100 studs from Anchor along +Z and +Y)
	m:ScaleTo(m:GetScale() * 100 / (b.Position - a.Position).Magnitude)
	local zAxis = (b.Position - a.Position).Unit
	local yAxis = (c.Position - a.Position).Unit
	m.WorldPivot = CFrame.fromMatrix(a.Position, yAxis:Cross(zAxis).Unit, yAxis, zAxis)
	cannonTemplate = m
	return m
end

-- Dress a bow cannon (from buildBowCannon) as tier 1..5: the carriage parts go in its "Look" folder,
-- the barrel parts in its "Barrel" model (which the owner's client swings about the pivot).
function RedoWorld.setCannonTier(cannon: Model, tier: number)
	if cannon:GetAttribute("Tier") == tier then
		return
	end
	local tpl = loadCannons()
	if not tpl then
		return
	end
	cannon:SetAttribute("Tier", tier)
	local pivot = cannon:GetAttribute("Pivot") :: CFrame
	local look = cannon:FindFirstChild("Look") :: Folder
	local barrel = cannon:FindFirstChild("Barrel") :: Model
	look:ClearAllChildren()
	barrel:ClearAllChildren()
	barrel.WorldPivot = pivot
	local frame = tpl.WorldPivot
	local prefix = "T" .. tier .. "_"
	for _, p in tpl:GetChildren() do
		if string.sub(p.Name, 1, #prefix) == prefix then
			local part = (p :: BasePart):Clone()
			part.CFrame = pivot * frame:ToObjectSpace((p :: BasePart).CFrame)
			part.Parent = if string.sub(p.Name, #prefix + 1, #prefix + 1) == "B" then barrel else look
		end
	end
end

-- The mini cannon you carry (user: "it sits on your back like a holster"): a small copy of your
-- tier's barrel welded diagonally across your back, muzzle up over the right shoulder. Hidden while
-- you man the big one (client/CannonDeploy flies it off your back and grows it into the big cannon).
local MINI_LENGTH = 4.6 -- studs, end to end
function RedoWorld.holster(char: Model, tier: number, hidden: boolean)
	local torso = (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")) :: BasePart?
	if not torso then
		return
	end
	local mini = char:FindFirstChild("MiniCannon") :: Model?
	if mini and mini:GetAttribute("Tier") ~= tier then
		mini:Destroy()
		mini = nil
	end
	if not mini then
		local tpl = loadCannons()
		if not tpl then
			return
		end
		local m = Instance.new("Model")
		m.Name = "MiniCannon"
		m:SetAttribute("Tier", tier)
		local prefix = "T" .. tier .. "_B"
		for _, p in tpl:GetChildren() do
			if string.sub(p.Name, 1, #prefix) == prefix then
				local part = (p :: BasePart):Clone()
				part.CFrame = tpl.WorldPivot:ToObjectSpace((p :: BasePart).CFrame) -- the barrel pivot at the origin
				part.Parent = m
			end
		end
		if #m:GetChildren() == 0 then
			m:Destroy()
			return
		end
		m.WorldPivot = CFrame.new()
		local _, size = m:GetBoundingBox()
		m:ScaleTo(MINI_LENGTH / math.max(size.X, size.Y, size.Z))
		local centre = m:GetBoundingBox().Position
		-- barrel -Z (the muzzle) turned to point up the back, leaning over the right shoulder
		local mount = torso.CFrame * CFrame.new(0, 0.1, torso.Size.Z / 2 + 0.45) * CFrame.Angles(0, 0, math.rad(-35)) * CFrame.Angles(math.rad(90), 0, 0)
		m:PivotTo(mount * CFrame.new(-centre))
		for _, p in m:GetChildren() do
			local part = p :: BasePart
			part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, false, true
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = torso
			weld.Part1 = part
			weld.Parent = part
		end
		m.Parent = char
		mini = m
	end
	local m = mini :: Model
	if m:GetAttribute("Hidden") ~= hidden then
		m:SetAttribute("Hidden", hidden)
		for _, p in m:GetChildren() do
			if p:IsA("BasePart") then
				p.Transparency = if hidden then 1 else 0
			end
		end
	end
end

-- Swim limit: a box of invisible walls round the island, dock, ships and arenas. The lane is outside
-- it (players never swim into it: they shoot into it from their bows).
function RedoWorld.buildSwimBox(world: Instance)
	local m = Instance.new("Model")
	m.Name = "SwimLimit"
	m.Parent = world
	local x0, x1 = -R.shipSpacing * Config.SHIP_COUNT / 2 - 40, R.shipSpacing * Config.SHIP_COUNT / 2 + 40
	local z0, z1 = R.bowZ, 470
	local h = 90
	local function wall(size: Vector3, pos: Vector3)
		box(m, CFrame.new(pos), size, Vector3.zero, Color3.new(1, 1, 1), nil, { Transparency = 1, CanQuery = false, Name = "SwimWall" })
	end
	wall(Vector3.new(x1 - x0, h, 4), Vector3.new((x0 + x1) / 2, 10, z0))
	wall(Vector3.new(x1 - x0, h, 4), Vector3.new((x0 + x1) / 2, 10, z1))
	wall(Vector3.new(4, h, z1 - z0), Vector3.new(x0, 10, (z0 + z1) / 2))
	wall(Vector3.new(4, h, z1 - z0), Vector3.new(x1, 10, (z0 + z1) / 2))
end

-- Ocean terrain big enough for the lane (it reaches about 900 studs past the bows)
function RedoWorld.oceanBounds(): (Vector2, Vector2)
	local _, far = Stats.seaSpan(#Config.SEAS)
	local zMin = R.bowZ - far - 200
	return Vector2.new(-768, zMin), Vector2.new(768, 640)
end

-- Battle arena i: its centre at the water surface; -Z (local) faces the enemy side, away from the island
function RedoWorld.arenaCf(i: number): CFrame
	local a = R.arenas[i] or R.arenas[1]
	local p = Vector3.new(a[1], Config.SEA_LEVEL, a[2])
	return CFrame.lookAt(p, p + Vector3.zAxis)
end

return RedoWorld
