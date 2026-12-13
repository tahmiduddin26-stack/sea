--!strict
-- Throw Cakes For Animals drawn icon set (no emoji, no uploads). Every icon is built from the same primitives:
-- filled shapes in one color with a 2px ink outline, on a square canvas, so the whole
-- set reads as one family at any size.

local UI = require(script.Parent.UI)

local Icons = {}

local C = UI.Colors
local OUTLINE = 2

type Canvas = Frame

local function shape(canvas: Canvas, props: { [string]: any }): Frame
	local f = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(props.x, props.y),
		Size = UDim2.fromScale(props.w, props.h or props.w),
		Rotation = props.rot or 0,
		BackgroundColor3 = props.color or C.Cream,
		BackgroundTransparency = if props.hollow then 1 else 0,
		ZIndex = canvas.ZIndex,
		Parent = canvas,
	})
	if props.circle then
		UI.round().Parent = f
	elseif props.radius then
		UI.new("UICorner", { CornerRadius = UDim.new(props.radius, 0) }).Parent = f
	end
	if props.outline ~= false then
		UI.new("UIStroke", {
			Thickness = props.thick or OUTLINE,
			Color = props.strokeColor or C.Ink,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}).Parent = f
	end
	return f
end

local drawers: { [string]: (Canvas, Color3) -> () } = {}

drawers.coin = function(c, _fg)
	shape(c, { x = 0.5, y = 0.5, w = 0.84, circle = true, color = C.Duck })
	shape(c, { x = 0.5, y = 0.5, w = 0.52, circle = true, hollow = true, thick = 2 })
	shape(c, { x = 0.5, y = 0.5, w = 0.12, h = 0.3, radius = 0.5, color = C.Ink, outline = false })
end

drawers.flask = function(c, fg)
	shape(c, { x = 0.5, y = 0.29, w = 0.24, h = 0.36, radius = 0.15, color = fg })
	shape(c, { x = 0.5, y = 0.64, w = 0.62, circle = true, color = fg })
	shape(c, { x = 0.42, y = 0.6, w = 0.12, circle = true, color = Color3.new(1, 1, 1), outline = false })
	shape(c, { x = 0.5, y = 0.12, w = 0.36, h = 0.1, radius = 0.5, color = fg })
end

drawers.star = function(c, fg)
	shape(c, { x = 0.5, y = 0.5, w = 0.6, rot = 0, radius = 0.12, color = fg })
	shape(c, { x = 0.5, y = 0.5, w = 0.6, rot = 45, radius = 0.12, color = fg })
	shape(c, { x = 0.5, y = 0.5, w = 0.42, rot = 0, radius = 0.12, color = fg, outline = false })
end

drawers.arrow = function(c, fg)
	-- Rounded candy bevel with a continuous ink border at any display size.
	local hue = fg:ToHSV()
	local function layer(color: Color3, pad: number, offset: number)
		shape(c, { x = 0.5, y = 0.57 + offset, w = 0.24 + pad, h = 0.59 + pad, radius = 0.26, color = color, outline = false })
		for _, side in { -1, 1 } do
			shape(c, { x = 0.5 + side * 0.156, y = 0.33 + offset, w = 0.23 + pad, h = 0.62 + pad, rot = -side * 45, radius = 0.34, color = color, outline = false })
		end
	end
	layer(C.Ink, 0.115, 0.015)
	layer(Color3.fromHSV((hue - 0.06) % 1, 0.95, 0.94), 0.03, 0.024)
	layer(fg, 0, -0.008)
	shape(c, { x = 0.5, y = 0.76, w = 0.16, h = 0.052, radius = 0.5, color = C.Cream, outline = false })
	shape(c, { x = 0.32, y = 0.29, w = 0.052, h = 0.24, rot = 45, radius = 0.5, color = C.Cream, outline = false })
end

drawers.tag = function(c, fg)
	shape(c, { x = 0.55, y = 0.55, w = 0.56, h = 0.56, rot = 45, radius = 0.14, color = fg })
	shape(c, { x = 0.36, y = 0.36, w = 0.3, rot = 45, radius = 0.1, color = fg })
	shape(c, { x = 0.45, y = 0.45, w = 0.3, rot = 45, color = fg, outline = false })
	shape(c, { x = 0.36, y = 0.36, w = 0.13, circle = true, color = C.Ink, outline = false })
end

drawers.gift = function(c, fg)
	shape(c, { x = 0.5, y = 0.64, w = 0.68, h = 0.5, radius = 0.12, color = fg })
	shape(c, { x = 0.5, y = 0.36, w = 0.82, h = 0.18, radius = 0.2, color = fg })
	shape(c, { x = 0.5, y = 0.55, w = 0.12, h = 0.64, color = C.Ink, outline = false })
	shape(c, { x = 0.38, y = 0.2, w = 0.22, h = 0.16, rot = -25, radius = 0.5, color = fg })
	shape(c, { x = 0.62, y = 0.2, w = 0.22, h = 0.16, rot = 25, radius = 0.5, color = fg })
end

drawers.bag = function(c, fg)
	shape(c, { x = 0.5, y = 0.34, w = 0.4, circle = true, hollow = true, thick = 4, strokeColor = C.Ink })
	shape(c, { x = 0.5, y = 0.64, w = 0.72, h = 0.54, radius = 0.16, color = fg })
	shape(c, { x = 0.5, y = 0.62, w = 0.18, circle = true, color = C.Ink, outline = false })
end

drawers.ticket = function(c, fg)
	shape(c, { x = 0.5, y = 0.5, w = 0.84, h = 0.5, rot = -14, radius = 0.15, color = fg })
	shape(c, { x = 0.5, y = 0.5, w = 0.06, h = 0.34, rot = -14, color = C.Ink, outline = false })
end

drawers.heart = function(c, fg)
	shape(c, { x = 0.5, y = 0.56, w = 0.48, rot = 45, radius = 0.1, color = fg })
	shape(c, { x = 0.35, y = 0.38, w = 0.38, circle = true, color = fg })
	shape(c, { x = 0.65, y = 0.38, w = 0.38, circle = true, color = fg })
	shape(c, { x = 0.5, y = 0.5, w = 0.4, rot = 45, color = fg, outline = false })
end

drawers.lock = function(c, fg)
	shape(c, { x = 0.5, y = 0.36, w = 0.42, circle = true, hollow = true, thick = 4 })
	shape(c, { x = 0.5, y = 0.66, w = 0.66, h = 0.46, radius = 0.14, color = fg })
	shape(c, { x = 0.5, y = 0.66, w = 0.1, h = 0.18, radius = 0.5, color = C.Ink, outline = false })
end

drawers.wind = function(c, fg)
	shape(c, { x = 0.45, y = 0.3, w = 0.62, h = 0.12, radius = 0.5, color = fg })
	shape(c, { x = 0.55, y = 0.5, w = 0.78, h = 0.12, radius = 0.5, color = fg })
	shape(c, { x = 0.4, y = 0.7, w = 0.5, h = 0.12, radius = 0.5, color = fg })
end

drawers.clock = function(c, fg)
	shape(c, { x = 0.5, y = 0.5, w = 0.84, circle = true, color = fg })
	shape(c, { x = 0.5, y = 0.38, w = 0.08, h = 0.28, radius = 0.5, color = C.Ink, outline = false })
	shape(c, { x = 0.6, y = 0.52, w = 0.24, h = 0.08, radius = 0.5, color = C.Ink, outline = false })
end

drawers.clover = function(c, fg)
	shape(c, { x = 0.62, y = 0.82, w = 0.08, h = 0.3, rot = -30, radius = 0.5, color = C.Ink, outline = false })
	for _, p in { { 0.5, 0.28 }, { 0.28, 0.5 }, { 0.72, 0.5 }, { 0.5, 0.72 } } do
		shape(c, { x = p[1], y = p[2], w = 0.38, circle = true, color = fg })
	end
	shape(c, { x = 0.5, y = 0.5, w = 0.3, circle = true, color = fg, outline = false })
end

drawers.close = function(c, fg)
	shape(c, { x = 0.5, y = 0.5, w = 0.72, h = 0.18, rot = 45, radius = 0.5, color = fg })
	shape(c, { x = 0.5, y = 0.5, w = 0.72, h = 0.18, rot = -45, radius = 0.5, color = fg })
end

drawers.pin = function(c, fg)
	shape(c, { x = 0.5, y = 0.6, w = 0.36, rot = 45, radius = 0.1, color = fg })
	shape(c, { x = 0.5, y = 0.42, w = 0.54, circle = true, color = fg })
	shape(c, { x = 0.5, y = 0.6, w = 0.3, rot = 45, color = fg, outline = false })
	shape(c, { x = 0.5, y = 0.42, w = 0.2, circle = true, color = C.Ink, outline = false })
end

drawers.trophy = function(c, fg)
	shape(c, { x = 0.5, y = 0.36, w = 0.56, h = 0.44, radius = 0.25, color = fg })
	shape(c, { x = 0.5, y = 0.66, w = 0.12, h = 0.2, color = fg })
	shape(c, { x = 0.5, y = 0.8, w = 0.46, h = 0.12, radius = 0.3, color = fg })
end

drawers.dumbbell = function(c, fg)
	shape(c, { x = 0.5, y = 0.5, w = 0.6, h = 0.1, radius = 0.5, color = fg })
	shape(c, { x = 0.22, y = 0.5, w = 0.16, h = 0.5, radius = 0.3, color = fg })
	shape(c, { x = 0.78, y = 0.5, w = 0.16, h = 0.5, radius = 0.3, color = fg })
end

drawers.gear = function(c, fg)
	for k = 0, 7 do
		local a = k * math.pi / 4
		shape(c, { x = 0.5 + 0.36 * math.cos(a), y = 0.5 + 0.36 * math.sin(a), w = 0.2, h = 0.2, rot = math.deg(a) + 45, radius = 0.2, color = fg })
	end
	shape(c, { x = 0.5, y = 0.5, w = 0.68, circle = true, color = fg })
	shape(c, { x = 0.5, y = 0.5, w = 0.26, circle = true, color = C.Ink, outline = false })
end

drawers.egg = function(c, fg)
	shape(c, { x = 0.5, y = 0.54, w = 0.62, h = 0.8, radius = 0.5, color = fg })
	shape(c, { x = 0.4, y = 0.42, w = 0.14, circle = true, color = C.Foam, outline = false })
	shape(c, { x = 0.6, y = 0.62, w = 0.18, circle = true, color = C.Foam, outline = false })
	shape(c, { x = 0.42, y = 0.74, w = 0.1, circle = true, color = C.Foam, outline = false })
end

drawers.cake = function(c, fg)
	shape(c, { x = 0.5, y = 0.72, w = 0.8, h = 0.32, radius = 0.2, color = Color3.fromRGB(255, 214, 150) })
	shape(c, { x = 0.5, y = 0.47, w = 0.6, h = 0.26, radius = 0.2, color = fg })
	shape(c, { x = 0.5, y = 0.6, w = 0.8, h = 0.08, radius = 0.5, color = fg, outline = false })
	shape(c, { x = 0.5, y = 0.22, w = 0.18, circle = true, color = C.Coral })
	shape(c, { x = 0.36, y = 0.64, w = 0.1, h = 0.14, radius = 0.5, color = fg, outline = false })
	shape(c, { x = 0.66, y = 0.65, w = 0.1, h = 0.16, radius = 0.5, color = fg, outline = false })
end

drawers.paw = function(c, fg)
	shape(c, { x = 0.5, y = 0.64, w = 0.46, h = 0.38, radius = 0.5, color = fg })
	shape(c, { x = 0.22, y = 0.42, w = 0.18, h = 0.22, radius = 0.5, color = fg })
	shape(c, { x = 0.4, y = 0.26, w = 0.18, h = 0.22, radius = 0.5, color = fg })
	shape(c, { x = 0.6, y = 0.26, w = 0.18, h = 0.22, radius = 0.5, color = fg })
	shape(c, { x = 0.78, y = 0.42, w = 0.18, h = 0.22, radius = 0.5, color = fg })
end

drawers.oven = function(c, fg)
	shape(c, { x = 0.5, y = 0.54, w = 0.8, h = 0.72, radius = 0.12, color = fg })
	shape(c, { x = 0.5, y = 0.62, w = 0.58, h = 0.38, radius = 0.12, color = C.Ink })
	shape(c, { x = 0.5, y = 0.66, w = 0.44, h = 0.18, radius = 0.3, color = C.Duck, outline = false })
	for i = 0, 2 do
		shape(c, { x = 0.3 + i * 0.2, y = 0.3, w = 0.1, circle = true, color = C.Coral })
	end
end

drawers.dice = function(c, fg)
	shape(c, { x = 0.5, y = 0.5, w = 0.74, rot = 10, radius = 0.2, color = fg })
	local dots = { { 0.33, 0.33 }, { 0.67, 0.33 }, { 0.5, 0.5 }, { 0.33, 0.67 }, { 0.67, 0.67 } }
	for _, d in dots do
		shape(c, { x = d[1], y = d[2], w = 0.12, circle = true, color = C.Ink, outline = false })
	end
end

drawers.chef = function(c, fg)
	shape(c, { x = 0.5, y = 0.72, w = 0.52, h = 0.22, radius = 0.15, color = fg })
	shape(c, { x = 0.3, y = 0.42, w = 0.34, circle = true, color = fg })
	shape(c, { x = 0.5, y = 0.32, w = 0.4, circle = true, color = fg })
	shape(c, { x = 0.7, y = 0.42, w = 0.34, circle = true, color = fg })
	shape(c, { x = 0.5, y = 0.52, w = 0.48, h = 0.3, color = fg, outline = false })
end

drawers.crown = function(c, fg)
	shape(c, { x = 0.5, y = 0.66, w = 0.76, h = 0.3, radius = 0.12, color = fg })
	for i = 0, 2 do
		shape(c, { x = 0.24 + i * 0.26, y = 0.42, w = 0.24, rot = 45, radius = 0.1, color = fg })
	end
	shape(c, { x = 0.5, y = 0.6, w = 0.7, h = 0.2, color = fg, outline = false })
	shape(c, { x = 0.5, y = 0.66, w = 0.14, circle = true, color = C.Coral })
end

drawers.arm = function(c, fg)
	shape(c, { x = 0.4, y = 0.62, w = 0.24, h = 0.56, rot = -30, radius = 0.4, color = fg })
	shape(c, { x = 0.62, y = 0.3, w = 0.36, circle = true, color = fg })
	shape(c, { x = 0.7, y = 0.2, w = 0.3, h = 0.14, radius = 0.4, color = C.Coral })
end

drawers.book = function(c, fg)
	shape(c, { x = 0.5, y = 0.5, w = 0.72, h = 0.8, radius = 0.1, color = fg })
	shape(c, { x = 0.22, y = 0.5, w = 0.1, h = 0.8, color = C.Ink, outline = false })
	shape(c, { x = 0.55, y = 0.38, w = 0.4, h = 0.1, radius = 0.5, color = C.Cream })
	shape(c, { x = 0.55, y = 0.56, w = 0.3, h = 0.08, radius = 0.5, color = C.Cream })
end

drawers.person = function(c, fg)
	shape(c, { x = 0.5, y = 0.34, w = 0.36, circle = true, color = fg })
	shape(c, { x = 0.5, y = 0.78, w = 0.66, h = 0.4, radius = 0.45, color = fg })
end

drawers.plus = function(c, fg)
	shape(c, { x = 0.5, y = 0.5, w = 0.7, h = 0.2, radius = 0.5, color = fg })
	shape(c, { x = 0.5, y = 0.5, w = 0.2, h = 0.7, radius = 0.5, color = fg })
	shape(c, { x = 0.5, y = 0.5, w = 0.2, h = 0.2, color = fg, outline = false })
end

drawers.rebirth = drawers.arrow
drawers.shop = drawers.tag
drawers.gem = drawers.star

local function canvasFor(name: string, size: number): Frame
	local canvas = UI.new("Frame", {
		Name = "Icon_" .. name,
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		ZIndex = 4,
	})
	-- children inherit ZIndex when the canvas ZIndex is set later
	canvas:GetPropertyChangedSignal("ZIndex"):Connect(function()
		for _, d in canvas:GetChildren() do
			if d:IsA("GuiObject") then
				d.ZIndex = canvas.ZIndex
			end
		end
	end)
	return canvas
end

-- Flat drawn icon (always available; also used for glyphs like the close X).
function Icons.drawn(name: string, size: number, color: Color3?): Frame
	local canvas = canvasFor(name, size)
	local draw = drawers[name] or drawers.star
	draw(canvas, color or C.Cream)
	return canvas
end

---------------------------------------------------------------------------
-- 3D icon renders (Config.UI_ICONS). If the place can't fetch them (asset
-- permissions not granted yet), every image icon swaps to its drawn twin.
---------------------------------------------------------------------------
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)

local imagesFailed = false
local live: { [Frame]: { name: string, color: Color3? } } = setmetatable({}, { __mode = "k" }) :: any

-- Raw rbxassetid on purpose: an image still in moderation (or rejected) fails to load
-- and the check below swaps in the drawn set. rbxthumb:// would "load" Roblox's grey
-- "image unavailable" placeholder instead, so players would see grey boxes.
local function imageId(name: string): string?
	local key = Config.UI_ICON_ALIAS[name] or name
	return Config.UI_ICONS[key]
end

-- while the 3D renders are blocked, drawn stand-ins still get the kit colours
local FALLBACK_COLOR: { [string]: Color3 } = {
	coin = C.Duck,
	flask = C.Green,
	rebirth = C.Green,
	arrow = C.Green,
	shop = C.Duck,
	tag = C.Duck,
	bag = C.Duck,
	gift = C.Coral,
	star = C.Duck,
	gem = C.Foam,
	ticket = C.Duck,
	trophy = C.Duck,
	lock = C.Duck,
	clock = C.Coral,
	clover = C.Green,
	wind = C.Foam,
	dumbbell = C.Water,
	gear = C.Muted,
	cake = Color3.fromRGB(255, 130, 190),
	paw = C.Coral,
	oven = C.Muted,
	dice = C.Cream,
	chef = C.Cream,
	crown = C.Duck,
	arm = Color3.fromRGB(255, 200, 160),
	book = C.Water,
	person = C.Green,
}

local function fallbackColor(name: string, color: Color3?): Color3
	return FALLBACK_COLOR[name] or color or C.Cream
end

local function toDrawn(canvas: Frame, info: { name: string, color: Color3? })
	for _, ch in canvas:GetChildren() do
		if ch:IsA("ImageLabel") then
			ch:Destroy()
		end
	end
	local draw = drawers[info.name] or drawers.star
	draw(canvas, fallbackColor(info.name, info.color))
	for _, d in canvas:GetChildren() do
		if d:IsA("GuiObject") then
			d.ZIndex = canvas.ZIndex
		end
	end
end

local function onScreen(g: GuiObject): boolean
	local x: Instance? = g
	while x do
		if x:IsA("GuiObject") and not x.Visible then
			return false
		elseif x:IsA("LayerCollector") then
			return x.Enabled
		end
		x = x.Parent
	end
	return false
end

-- Judge by what actually renders. (PreloadAsync gave false failures here: bare id
-- strings make it guess the asset type, and unparented probes fail instantly.)
task.spawn(function()
	task.wait(8)
	local shown, loaded = 0, 0
	for canvas in live do
		local img = canvas:FindFirstChild("Img")
		if img and img:IsA("ImageLabel") and onScreen(img) then
			shown += 1
			if img.IsLoaded then
				loaded += 1
			end
		end
	end
	if shown > 0 and loaded == 0 then
		warn(("[Icons] none of the %d on-screen icon images loaded; using drawn icons. Check the images' moderation status in the Creator Dashboard."):format(shown))
		imagesFailed = true
		for canvas, info in live do
			if canvas.Parent then
				toDrawn(canvas, info)
			end
		end
	end
end)

function Icons.make(name: string, size: number, color: Color3?): Frame
	local id = imageId(name)
	if not id then
		return Icons.drawn(name, size, color)
	elseif imagesFailed then
		return Icons.drawn(name, size, fallbackColor(name, color))
	end
	local canvas = canvasFor(name, size)
	UI.new("ImageLabel", {
		Name = "Img",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = id,
		ScaleType = Enum.ScaleType.Fit,
		ZIndex = canvas.ZIndex,
		Parent = canvas,
	})
	live[canvas] = { name = name, color = color }
	return canvas
end

return Icons
