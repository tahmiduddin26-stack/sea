--!strict
-- Fish and Merge Sea Animals UI kit, ported from the cake game (G:\Projects\CODES\1game) and
-- recoloured for the sea: navy outlines, ocean and aqua buttons, sunny gold, coral red, kelp green,
-- deep-sea panels. Each colour keeps its job from the cake game (see UI.Colors below).
-- Classic Roblox simulator kit.
-- White checker panels under red title bars, glossy gradient buttons with a dark lip,
-- thick black outlines everywhere, white text with a black stroke, and chunky 3D
-- icons (Icons.luau). Everything moves: buttons squash and spring, panels bounce in,
-- icons bob and wobble, numbers pop when they change.

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)

local UI = {}

UI.Colors = {
	Ink = Color3.fromRGB(12, 24, 44), -- deep navy: every outline and text stroke
	Cream = Color3.fromRGB(255, 255, 255),
	CreamDark = Color3.fromRGB(226, 240, 248), -- sea-foam white
	Water = Color3.fromRGB(26, 140, 240), -- ocean blue: default button, tabs, secondary action
	Foam = Color3.fromRGB(80, 220, 240), -- aqua: tool buttons
	Duck = Color3.fromRGB(255, 200, 40), -- sunny gold: selected tab, CLAIM, BUY, fills
	Coral = Color3.fromRGB(255, 72, 84), -- coral red: close, errors, SELL
	Green = Color3.fromRGB(46, 206, 120), -- kelp green: prices, progress, ready
	Muted = Color3.fromRGB(148, 168, 188), -- disabled, OWNED
	InkSoft = Color3.fromRGB(70, 96, 128), -- secondary text on white
	OnDarkSoft = Color3.fromRGB(168, 200, 226), -- secondary text on a dark panel
}
local C = UI.Colors

-- Colours outside the palette, by job (Menus and the HUD read these instead of hard-coding)
UI.Theme = {
	MenuBody = Color3.fromRGB(24, 52, 90), -- deep sea: the bright cards pop on it
	MenuTitle = Color3.fromRGB(0, 172, 196), -- teal title bars
	CardStrip = Color3.fromRGB(14, 36, 70), -- card description strip
	PaneDark = Color3.fromRGB(18, 40, 70), -- split-pane background
	BarTrack = Color3.fromRGB(30, 54, 84), -- empty part of a bar
	Slate = Color3.fromRGB(30, 62, 102), -- the default dark panel
	SectionPill = Color3.fromRGB(26, 56, 92),
	SectionLine = Color3.fromRGB(110, 150, 190),
	DealPurple = Color3.fromRGB(140, 80, 235),
	DealGold = Color3.fromRGB(255, 222, 60),
	LuckyGreen = Color3.fromRGB(40, 200, 150),
	Sand = Color3.fromRGB(250, 222, 160),
	-- cycled for cards and list rows: coral, gold, kelp, ocean, violet, pink, teal
	Cards = {
		Color3.fromRGB(255, 96, 110),
		Color3.fromRGB(255, 180, 40),
		Color3.fromRGB(60, 200, 120),
		Color3.fromRGB(40, 150, 255),
		Color3.fromRGB(150, 100, 255),
		Color3.fromRGB(255, 120, 200),
		Color3.fromRGB(20, 196, 200),
	},
}

local Fonts = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Fonts)
UI.Display = Fonts.Display
UI.Title = Fonts.Title
UI.Mono = Fonts.Mono

UI.RADIUS = 8 -- blocky: square-ish corners, like building blocks
UI.PANEL_RADIUS = 10
UI.OUTLINE = 4

UI.Variants = {
	water = { face = C.Water },
	duck = { face = C.Duck },
	coral = { face = C.Coral },
	red = { face = C.Coral },
	green = { face = C.Green },
	ink = { face = Color3.fromRGB(40, 62, 92) },
	muted = { face = C.Muted },
	foam = { face = C.Foam },
	cream = { face = C.Cream, text = C.Ink },
}

function UI.new(className: string, props: { [string]: any }?, children: { Instance }?): any
	local inst = Instance.new(className)
	if props then
		for k, v in props do
			if k ~= "Parent" then
				(inst :: any)[k] = v
			end
		end
	end
	if children then
		for _, c in children do
			c.Parent = inst
		end
	end
	if props and props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

function UI.corner(radius: number?): UICorner
	return UI.new("UICorner", { CornerRadius = UDim.new(0, radius or UI.RADIUS) })
end

function UI.round(): UICorner
	return UI.new("UICorner", { CornerRadius = UDim.new(0, 8) }) -- (was a full pill: bars and discs are blocks now)
end

function UI.stroke(thickness: number?, color: Color3?): UIStroke
	return UI.new("UIStroke", {
		Thickness = thickness or UI.OUTLINE,
		Color = color or C.Ink,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Round,
	})
end

function UI.padding(px: number): UIPadding
	local u = UDim.new(0, px)
	return UI.new("UIPadding", { PaddingLeft = u, PaddingRight = u, PaddingTop = u, PaddingBottom = u })
end

function UI.shade(c: Color3, f: number): Color3
	if f > 1 then
		return c:Lerp(Color3.new(1, 1, 1), f - 1)
	end
	return Color3.new(c.R * f, c.G * f, c.B * f)
end

-- Vertical light-to-dark gradient. The gui's BackgroundColor3 should be white.
function UI.gradient(face: Color3, top: number?, bottom: number?): UIGradient
	return UI.new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, UI.shade(face, top or 1.28)),
			ColorSequenceKeypoint.new(0.55, face),
			ColorSequenceKeypoint.new(1, UI.shade(face, bottom or 0.82)),
		}),
	})
end

-- The kit's signature: the STUD look. Every surface (panels, buttons, bars, HUD tiles)
-- wears a grid of raised studs, like a plate of building blocks. The tile
-- (assets/worldart/studs_tile.png, the same one the world uses) is clear in the middle
-- with a pale rim on the top-left and a grey shadow on the bottom-right, so it sits on
-- any colour. `transparency` is the old "how faint" dial (higher = fainter).
function UI.checker(transparency: number?, radius: number?, tile: number?): ImageLabel
	local faint = transparency or 0.55
	return UI.new("ImageLabel", {
		Name = "Studs",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = Config.STUD_TEXTURE,
		ImageColor3 = Color3.new(1, 1, 1),
		ImageTransparency = math.clamp(0.62 + faint * 0.2, 0.7, 0.86), -- faint: a texture, not a pattern
		ScaleType = Enum.ScaleType.Tile,
		TileSize = UDim2.fromOffset(tile or 24, tile or 24),
		ZIndex = 0,
	}, { UI.corner(radius or UI.RADIUS) })
end

-- the same, by its proper name
function UI.studs(transparency: number?, radius: number?, tile: number?): ImageLabel
	return UI.checker(transparency, radius, tile)
end

local function textStroke(parent: Instance, thickness: number?)
	UI.new("UIStroke", {
		Thickness = thickness or 3,
		Color = C.Ink,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
		LineJoinMode = Enum.LineJoinMode.Round,
		Parent = parent,
	})
end

-- Text. Role "mono" for numbers, "title" for the chunky banner face. Dark=true for ink
-- text on white surfaces; otherwise white text with a black outline.
-- The biggest TextSize that keeps `text` on ONE line inside a w x h box (offset pixels),
-- in the title font. For labels made with TextScaled = false: those skip the auto-fit
-- (UI.staticText), which measures a box mid-animation and can pin the text tiny.
local TextService = game:GetService("TextService")
function UI.oneLineSize(text: string, w: number, h: number): number
	local probe = 40
	local b = TextService:GetTextSize(text, probe, Enum.Font.FredokaOne, Vector2.new(100000, 100000))
	local byW = if b.X > 0 then probe * w / b.X else h
	return math.max(8, math.floor(math.min(h * 0.82, byW * 0.94)))
end

function UI.label(props: { [string]: any }): TextLabel
	local dark = props.Dark == true
	local role = props.Role
	local defaults: { [string]: any } = {
		BackgroundTransparency = 1,
		FontFace = if role == "mono" then UI.Mono elseif role == "title" then UI.Title else UI.Display,
		TextColor3 = if dark then C.Ink else C.Cream,
		TextScaled = true,
		Text = "",
		ZIndex = 3,
	}
	for k, v in props do
		if k ~= "Dark" and k ~= "Role" and k ~= "StrokeThickness" then
			defaults[k] = v
		end
	end
	local l = UI.new("TextLabel", defaults)
	if not dark and props.StrokeThickness ~= 0 then
		textStroke(l, props.StrokeThickness)
	end
	return l
end

-- Panel: dark slate by default (a pop-up card: light text on it), or any colour you pass,
-- or pass Color = C.Cream for a white one (dark text). A soft top-down gradient, faint
-- studs and a thick black outline.
function UI.panel(props: { [string]: any }): Frame
	local color = props.Color
	local radius = props.Radius or UI.PANEL_RADIUS
	local white = color == C.Cream
	local slate = color == nil
	local f = UI.new("Frame", {
		Name = props.Name or "Panel",
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		Position = props.Position or UDim2.new(),
		Size = props.Size or UDim2.fromOffset(300, 200),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Visible = if props.Visible == nil then true else props.Visible,
		ZIndex = props.ZIndex or 1,
		Parent = props.Parent,
	}, {
		UI.corner(radius),
		UI.stroke(props.Outline or (UI.OUTLINE + 1)),
		if white then UI.gradient(Color3.fromRGB(238, 242, 252), 1.6, 0.94) elseif slate then UI.gradient(UI.Theme.Slate, 1.25, 0.72) else UI.gradient(color :: Color3),
		-- no studs on a big background: they stay on buttons, title bars and bars
	})
	return f
end

---------------------------------------------------------------------------
-- Idle motion: one Heartbeat drives every bobbing / wobbling / pulsing element
---------------------------------------------------------------------------
type Idle = { base: UDim2, size: UDim2, sbase: number, bob: number, rot: number, scale: number, speed: number, phase: number }
local idles: { [GuiObject]: Idle } = setmetatable({}, { __mode = "k" }) :: any
local idleConn: RBXScriptConnection? = nil
-- a pop / bounce tween owns a gui's UIScale until this os.clock (the idle pulse waits)
local popUntil: { [GuiObject]: number } = setmetatable({}, { __mode = "k" }) :: any
local scaleOf: (GuiObject) -> UIScale
local partsFor: (GuiObject) -> { UIScale }? -- a kit button's box scales (see Buttons)

-- a button's face and its holder share one box: key their timers by the holder
local function boxKey(gui: GuiObject): GuiObject
	local p = gui.Parent
	if gui.Name == "Face" and p and p:IsA("GuiObject") and partsFor(p) then
		return p
	end
	return gui
end

-- set a gui's pulse/pop scale: a kit button's box parts, else its own UIScale
local function setScale(gui: GuiObject, s: number)
	local parts = partsFor(gui)
	if parts then
		for _, sc in parts do
			sc.Scale = s
		end
	else
		scaleOf(gui).Scale = s
	end
end

---------------------------------------------------------------------------
-- RULE: text is static. Auto-sized text (TextScaled) re-fits its font whenever its
-- on-screen size changes, and fonts only come in whole sizes, so anything that scales
-- it (its own UIScale, a parent's UIScale or Size, a pulse, a pop) makes the words
-- flip between one line and two. (A Studio test showed a parent's UIScale re-fits the
-- child exactly like the label's own.) So:
--   1. Every auto-sized text on a ScreenGui is fitted once and pinned at that TextSize
--      (UI.staticText). It re-fits only when its text, font or real layout size
--      changes, never because something around it is scaling.
--   2. Text never pulses or pops by itself: UI.idle ignores `scale` on text, and
--      UI.pop on text pops the block it sits on (its pill, button or badge).
-- Text still bounces in and shrinks out as a whole (UI.bounceIn / UI.shrinkOut);
-- pinned, it scales as one picture and keeps its lines.
---------------------------------------------------------------------------
local function isTextClass(g: Instance): boolean
	return g:IsA("TextLabel") or g:IsA("TextButton") or g:IsA("TextBox")
end

-- a gui that draws words (a TextButton with no text of its own is just a block)
local function showsText(g: Instance): boolean
	return isTextClass(g) and (g :: any).Text ~= ""
end

-- the product of every UIScale from this gui up to its ScreenGui
local function chainScale(g: Instance): number
	local s = 1
	local p: Instance? = g
	while p and not p:IsA("LayerCollector") do
		local u = p:FindFirstChildOfClass("UIScale")
		if u then
			s *= u.Scale
		end
		p = p.Parent
	end
	-- (and the whole screen's UIScale: phones run the UI at about half size)
	if p and p:IsA("LayerCollector") then
		local u = p:FindFirstChildOfClass("UIScale")
		if u then
			s *= u.Scale
		end
	end
	return if s > 1e-3 then s else 1e-3
end

-- Text is measured at FULL size, never through a UIScale. Measured on a phone (UI at
-- ~0.5) TextFits rounds to whole screen pixels and passes a font that is really too big
-- (a Studio test: "Legendary" in a 70x20 box fits at 15 at scale 1 but "fits" at 16 at
-- 0.55), so words spilled out of their boxes on mobile. This unscaled twin label does
-- the measuring: same text, font and box size in design pixels.
local measureLabel: TextLabel? = nil
local function measurer(): TextLabel?
	if measureLabel and measureLabel.Parent then
		return measureLabel
	end
	local lp = game:GetService("Players").LocalPlayer
	local pg = lp and lp:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return nil
	end
	local g = Instance.new("ScreenGui")
	g.Name = "TextMeasure"
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.DisplayOrder = -100
	local m = Instance.new("TextLabel")
	m.BackgroundTransparency = 1
	m.TextTransparency = 1
	m.Position = UDim2.fromOffset(-5000, -5000)
	m.Parent = g
	g.Parent = pg
	measureLabel = m
	return m
end

-- How wide `text` is on one line at `size` (design pixels, no screen scale), for boxes
-- that size themselves to their words.
function UI.textWidth(text: string, font: Font, size: number): number
	local m = measurer()
	if not m then
		return #text * size * 0.62
	end
	m.TextWrapped = false
	m.RichText = false
	m.LineHeight = 1
	m.FontFace = font
	m.TextSize = size
	m.Size = UDim2.fromOffset(4000, size * 2)
	m.Text = text
	return m.TextBounds.X
end

-- the biggest whole TextSize that fits the box (what TextScaled would pick)
local function fitTextSize(l: TextLabel)
	local lo, hi = 1, 100
	local c = l:FindFirstChildOfClass("UITextSizeConstraint")
	if c then
		lo = math.max(1, c.MinTextSize)
		hi = math.clamp(c.MaxTextSize, lo, 100)
	end
	local m = measurer()
	local sc = chainScale(l)
	if m and l.AbsoluteSize.X > 0 and l.AbsoluteSize.Y > 0 then
		m.Text = l.Text
		m.FontFace = l.FontFace
		m.RichText = l.RichText
		m.TextWrapped = l.TextWrapped
		m.LineHeight = l.LineHeight
		m.Size = UDim2.fromOffset(l.AbsoluteSize.X / sc, l.AbsoluteSize.Y / sc)
		m.TextSize = lo
		if not m.TextFits then
			l.TextSize = lo
			return
		end
		while hi - lo > 1 do
			local mid = (lo + hi) // 2
			m.TextSize = mid
			if m.TextFits then
				lo = mid
			else
				hi = mid
			end
		end
		m.TextSize = hi
		l.TextSize = if m.TextFits then hi else lo
		return
	end
	l.TextSize = hi
	if l.TextFits then
		return
	end
	l.TextSize = lo
	if not l.TextFits then
		return -- nothing fits yet (no size): it re-fits once it gets one
	end
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		l.TextSize = mid
		if l.TextFits then
			lo = mid
		else
			hi = mid
		end
	end
	-- Headroom (rich text only; plain text gets its lines frozen instead, see
	-- freezeLines): the biggest fitting size sits right on a wrap edge, and a scaled
	-- font is drawn at a rounded size, so a pulse could still tip a word onto the next
	-- line. Step down until a font 5% bigger or smaller wraps into the same lines.
	if l.TextWrapped and l.RichText then
		local function shape(size: number): number
			l.TextSize = size
			return l.TextBounds.Y / size -- lines x line height, whatever the size
		end
		local s = lo
		for _ = 1, 12 do
			if s <= 4 then
				break
			end
			local here = shape(s)
			local smaller = shape(math.floor(s * 0.95))
			local bigger = shape(math.ceil(s * 1.05))
			if math.abs(smaller - here) / here < 0.18 and math.abs(bigger - here) / here < 0.18 then
				break
			end
			s -= 1
		end
		lo = s
	end
	l.TextSize = lo
end

-- Freeze the line breaks: write in the breaks the wrap made at the fitted size and
-- turn wrapping off, so no scale can ever move a word to another line. Plain-text
-- labels only (rich-text tags can't be split safely; a TextBox is the player's).
local function freezeLines(l: TextLabel, text: string): string
	local sc = chainScale(l)
	local m = measurer()
	local width = if m then l.AbsoluteSize.X / sc else l.AbsoluteSize.X
	if m then
		m.FontFace = l.FontFace
		m.RichText = false
		m.TextWrapped = false
		m.TextSize = l.TextSize
		m.Size = UDim2.fromOffset(10000, l.AbsoluteSize.Y / sc)
	end
	l.TextWrapped = false
	local out = {}
	for para in (text .. "\n"):gmatch("(.-)\n") do
		local line = ""
		for word in para:gmatch("%S+") do
			local try = if line == "" then word else line .. " " .. word
			local wide: number
			if m then
				m.Text = try
				wide = m.TextBounds.X
			else
				l.Text = try
				wide = l.TextBounds.X
			end
			if line ~= "" and wide > width then
				table.insert(out, line)
				line = word
			else
				line = try
			end
		end
		table.insert(out, line)
	end
	local shown = table.concat(out, "\n")
	l.Text = shown
	-- the hand-made breaks can differ from Roblox's by a hair: keep it inside the box
	if m then
		m.Text = shown
		m.Size = UDim2.fromOffset(width, l.AbsoluteSize.Y / sc)
		m.TextSize = l.TextSize
		while not m.TextFits and m.TextSize > 1 do
			m.TextSize -= 1
		end
		l.TextSize = m.TextSize
	else
		while not l.TextFits and l.TextSize > 1 do
			l.TextSize -= 1
		end
	end
	return shown
end

local pinned: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
-- each pinned text's "check yourself" function, for the backstop sweep below
local checks: { [Instance]: () -> () } = setmetatable({}, { __mode = "k" }) :: any

-- Backstop: the AbsoluteSize signal misses some layout passes (menus that build rows
-- and size them a frame later, lists re-flowing), and a pinned label never re-checks on
-- its own, so it kept a size fitted for a box that has since changed: words cut off
-- ("ANIMA", "Commo") or shrunk to a few pixels. Twice a second every pinned text on
-- screen re-fits if its text overflows or its box changed since the last fit.
if RunService:IsClient() then
	task.spawn(function()
		while true do
			task.wait(0.5)
			for g, check in checks do
				if g.Parent then
					check()
				end
			end
		end
	end)
end

-- Pin an auto-sized text at its fitted size (see the rule above). Safe to call twice.
function UI.staticText(g: Instance)
	if pinned[g] or not isTextClass(g) or not (g :: any).TextScaled then
		return
	end
	pinned[g] = true
	local t = g :: TextLabel
	t.TextScaled = false
	local wraps = t.TextWrapped
	local canFreeze = wraps and not t:IsA("TextBox")
	local source = t.Text -- the text the game set, before any breaks were written in
	local shown: string? = nil -- the text with frozen breaks, as last written
	local last = Vector2.zero
	local function refit()
		last = t.AbsoluteSize / chainScale(t)
		if t.Text ~= shown then
			source = t.Text -- the game wrote new text
		end
		if canFreeze then
			t.TextWrapped = true
			t.Text = source
		end
		fitTextSize(t)
		if canFreeze and not t.RichText and source ~= "" and t.TextFits then
			shown = freezeLines(t, source)
		else
			shown = nil
		end
	end
	refit()
	-- signals run deferred: by the time a handler runs, our own writes read back as
	-- `shown`, so only the game's own changes re-fit
	t:GetPropertyChangedSignal("Text"):Connect(function()
		if t.Text ~= shown then
			refit()
		end
	end)
	for _, prop in { "FontFace", "RichText" } do
		t:GetPropertyChangedSignal(prop):Connect(refit)
	end
	t.ChildAdded:Connect(function(c)
		if c:IsA("UITextSizeConstraint") then
			refit()
		end
	end)
	-- a real layout change re-fits; a scale around it (same unscaled size) does not
	local function sizeChanged(): boolean
		local now = t.AbsoluteSize / chainScale(t)
		local slackX = math.max(2, last.X * 0.03)
		local slackY = math.max(2, last.Y * 0.03)
		return math.abs(now.X - last.X) > slackX or math.abs(now.Y - last.Y) > slackY
	end
	t:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if sizeChanged() then
			refit()
		end
	end)
	checks[t] = function()
		if t.AbsoluteSize.X <= 0 or t.AbsoluteSize.Y <= 0 or not t.Visible then
			return
		end
		if sizeChanged() or (t.Text ~= "" and not t.TextFits) then
			refit()
		end
	end
	-- code that switches auto-size back on gets it pinned again
	t:GetPropertyChangedSignal("TextScaled"):Connect(function()
		if t.TextScaled then
			t.TextScaled = false
			refit()
		end
	end)
end

-- Pin the auto-sized text inside a box that is about to pulse or pop, right then. Not
-- every text in the game at load: pinned at build time, before layouts settle, labels
-- kept sizes fitted for boxes that later changed (words cut off, side menu captions a
-- few pixels tall, auto-sized panels pushed off screen). By the time a box pulses it is
-- laid out, and only text that really gets scaled loses Roblox's own auto-fit.
-- Hold the auto-sized text inside a box still while it bounces or pops (`secs`), then
-- hand it back to Roblox's auto-fit. During the bounce the whole window scales, and
-- every auto-sized word re-fits each frame (the Animals window stuttered as it opened).
-- Held, not pinned: a wrong measure can only last as long as the bounce.
local held: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
local function holdTextIn(box: GuiObject, secs: number)
	task.spawn(function()
		RunService.Heartbeat:Wait() -- one frame for a just-built window to lay out
		local untilT = os.clock() + secs
		local list = box:GetDescendants()
		table.insert(list, box)
		local mine = {}
		for _, d in list do
			if isTextClass(d) and not pinned[d] and d:IsA("GuiObject") and d.AbsoluteSize.X > 0 and d.AbsoluteSize.Y > 0 then
				local t = d :: TextLabel
				if held[t] then
					held[t] = math.max(held[t], untilT) -- already held: just stay held longer
				elseif t.TextScaled then
					fitTextSize(t)
					t.TextScaled = false
					held[t] = untilT
					table.insert(mine, t)
				end
			end
		end
		while #mine > 0 do
			task.wait(0.05)
			for i = #mine, 1, -1 do
				local t = mine[i]
				if not t.Parent or os.clock() >= (held[t] or 0) then
					held[t] = nil
					t.TextScaled = true
					table.remove(mine, i)
				end
			end
		end
	end)
end

local pinnedBoxes: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function pinTextIn(box: GuiObject)
	if pinnedBoxes[box] or box.AbsoluteSize.X <= 0 then
		return
	end
	pinnedBoxes[box] = true
	if isTextClass(box) and (box :: any).TextScaled then
		UI.staticText(box)
	end
	for _, d in box:GetDescendants() do
		if isTextClass(d) and (d :: any).TextScaled then
			UI.staticText(d)
		end
	end
end

-- The block a text sits on (the pill, button face or badge drawn behind it), which
-- takes the text's pops. nil when the text is free-standing: then nothing pops.
local function blockOf(g: GuiObject): GuiObject?
	local p = g.Parent
	if not p or not p:IsA("GuiObject") or p:IsA("ScrollingFrame") then
		return nil
	end
	-- a parent whose UIScale already means something (a fit-to-width row) is not ours to pop
	local own = p:FindFirstChildOfClass("UIScale")
	if own and own.Name ~= "PopScale" then
		return nil
	end
	if partsFor(p) or p.BackgroundTransparency < 1 or p:IsA("ImageLabel") or p:IsA("ImageButton") then
		return p
	end
	return nil
end

local function ensureIdleLoop()
	if idleConn then
		return
	end
	idleConn = RunService.Heartbeat:Connect(function()
		local t = os.clock()
		for gui, d in idles do
			if gui.Parent == nil then
				idles[gui] = nil
			elseif gui.Visible then
				local w = t * d.speed + d.phase
				local y = math.sin(w * 2) * d.bob
				gui.Position = d.base + UDim2.fromOffset(0, y)
				gui.Rotation = math.sin(w * 1.3) * d.rot
				-- the pulse goes through the block's UIScale (never its Size: a Size change
				-- re-lays its children and shoves list neighbours around)
				if d.scale ~= 0 and t >= (popUntil[boxKey(gui)] or 0) then
					if not partsFor(gui) then
						pinTextIn(gui) -- its words must not re-fit as it swells
					end
					setScale(gui, d.sbase * (1 + (math.sin(w * 2.6) * 0.5 + 0.5) * d.scale))
				end
			end
		end
	end)
end

-- Make a gui gently float: bob (px), rot (degrees), scale (0.06 = +6% pulse).
-- Call again after moving it to rebase. Pass nil opts to stop.
function UI.idle(gui: GuiObject, opts: { [string]: number }?)
	if not opts then
		local d = idles[gui]
		if d then
			gui.Position = d.base
			gui.Size = d.size
			gui.Rotation = 0
			if d.scale ~= 0 and os.clock() >= (popUntil[boxKey(gui)] or 0) then
				setScale(gui, d.sbase)
			end
			idles[gui] = nil
		end
		return
	end
	local prev = idles[gui]
	-- text never pulses (the rule above): it may bob and tilt, but only a block pulses
	local scale = if showsText(gui) then 0 else (opts.scale or 0)
	local sbase = if prev then prev.sbase else 1
	if not prev and scale ~= 0 then
		local u = gui:FindFirstChildOfClass("UIScale")
		sbase = if u and u.Name ~= "PopScale" then u.Scale else 1
	end
	idles[gui] = {
		base = if prev then prev.base else gui.Position,
		size = if prev then prev.size else gui.Size,
		sbase = sbase,
		bob = opts.bob or 3,
		rot = opts.rot or 4,
		scale = scale,
		speed = opts.speed or 1,
		phase = opts.phase or math.random() * 6.28,
	}
	ensureIdleLoop()
end

---------------------------------------------------------------------------
-- One-shot motion
---------------------------------------------------------------------------
function UI.tween(inst: Instance, time: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local t = TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

-- RULE (VFX_PLAN.md): text never fades by transparency. A label's dark outline is
-- drawn behind its letters, so half-transparent letters show it through and the word
-- turns black on the way out. Text leaves by shrinking away instead (a quick lift,
-- then a squash to nothing), and is hidden for real only once it's gone.

-- hide a label instantly (letters and outline together), e.g. once it has shrunk away
function UI.hideText(l: GuiObject)
	if l:IsA("TextLabel") or l:IsA("TextButton") or l:IsA("TextBox") then
		(l :: any).TextTransparency = 1
	end
	for _, c in l:GetChildren() do
		if c:IsA("UIStroke") then
			c.Transparency = 1
		end
	end
end

-- Shrink a gui away (Back-in: a tiny swell, then gone). Returns the scale tween; when it
-- finishes the gui is hidden and its scale is reset, so a reused label can come back.
function UI.shrinkOut(gui: GuiObject, time: number?, hide: ((GuiObject) -> ())?): Tween
	local t = time or 0.25
	local scale = scaleOf(gui)
	popUntil[gui] = os.clock() + t + 0.05 -- an idle wobble must not fight the shrink
	local tw = TweenService:Create(scale, TweenInfo.new(t, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 })
	tw.Completed:Once(function(state)
		if state == Enum.PlaybackState.Completed and gui.Parent then
			if hide then
				hide(gui)
			end
			scale.Scale = 1
		end
	end)
	tw:Play()
	return tw
end

-- Take a text label away (the old name, kept for its callers). `extra` tweens along,
-- e.g. Position, so a word can drift as it shrinks.
function UI.fadeText(l: TextLabel, time: number, extra: { [string]: any }?): Tween
	if extra then
		UI.tween(l, time, extra)
	end
	return UI.shrinkOut(l, time, UI.hideText)
end

-- Take a whole gui away (toasts, cards): it shrinks out as one piece, fill, outline,
-- pattern, icons and text together. Nothing goes half see-through on the way.
function UI.fadeOut(gui: GuiObject, time: number)
	UI.shrinkOut(gui, time, function(g)
		g.Visible = false
	end)
end

-- Bring a text label in (the opposite of fadeText): shown at once, popping up from small.
function UI.showText(l: TextLabel, from: number?)
	l.TextTransparency = 0
	for _, c in l:GetChildren() do
		if c:IsA("UIStroke") then
			c.Transparency = 0
		end
	end
	UI.bounceIn(l, from or 0.4)
end

function scaleOf(gui: GuiObject): UIScale
	local s = gui:FindFirstChild("PopScale")
	if s and s:IsA("UIScale") then
		return s
	end
	local existing = gui:FindFirstChildOfClass("UIScale")
	if existing then
		return existing
	end
	return UI.new("UIScale", { Name = "PopScale", Parent = gui })
end

-- Punch a gui: jump to `amount` and spring back to 1. Text never pops by itself: its
-- block (pill, button, badge) pops instead, or nothing if it stands alone.
function UI.pop(gui: GuiObject, amount: number?)
	if showsText(gui) then
		local b = blockOf(gui)
		if not b then
			return
		end
		gui = b
	end
	-- a kit button pops its box only; its word stays put
	local parts = partsFor(gui)
	if parts then
		popUntil[boxKey(gui)] = os.clock() + 0.32
		local info = TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		for _, sc in parts do
			sc.Scale = amount or 1.15
			TweenService:Create(sc, info, { Scale = 1 }):Play()
		end
		return
	end
	holdTextIn(gui, 0.34) -- its words must not re-fit as it pops
	local scale = scaleOf(gui)
	popUntil[gui] = os.clock() + 0.32
	scale.Scale = amount or 1.15
	TweenService:Create(scale, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

-- Panels open with a cartoon bounce.
function UI.bounceIn(gui: GuiObject, from: number?)
	holdTextIn(gui, 0.45) -- words stay still while the window bounces in
	local scale = scaleOf(gui)
	popUntil[gui] = os.clock() + 0.42
	scale.Scale = from or 0.5
	TweenService:Create(scale, TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0), { Scale = 1 }):Play()
end

-- Click-and-drag scrolling for a ScrollingFrame (touch already drags; this adds the
-- mouse, and the mouse wheel for a sideways list). Returns a check for "that press was
-- a drag", so a button under the cursor can ignore the click a drag ends on.
function UI.dragScroll(scroller: ScrollingFrame): () -> boolean
	local UIS = game:GetService("UserInputService")
	local sideways = scroller.ScrollingDirection == Enum.ScrollingDirection.X
	local downAt: Vector2? = nil
	local startCanvas = Vector2.zero
	local dragged = false
	local releasedAt = 0
	local function inside(p: Vector2): boolean
		local a, s = scroller.AbsolutePosition, scroller.AbsoluteSize
		return p.X >= a.X and p.X <= a.X + s.X and p.Y >= a.Y and p.Y <= a.Y + s.Y
	end
	local conns = {}
	table.insert(
		conns,
		UIS.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 and scroller.Visible then
				local p = Vector2.new(input.Position.X, input.Position.Y)
				if inside(p) then
					downAt = p
					startCanvas = scroller.CanvasPosition
					dragged = false
				end
			end
		end)
	)
	table.insert(
		conns,
		UIS.InputChanged:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseMovement and downAt then
				local p = Vector2.new(input.Position.X, input.Position.Y)
				local d = p - (downAt :: Vector2)
				if not dragged and d.Magnitude > 8 then
					dragged = true
				end
				if dragged then
					local scale = 1
					local sg = scroller:FindFirstAncestorWhichIsA("ScreenGui")
					local us = sg and sg:FindFirstChildWhichIsA("UIScale", true)
					if us then
						scale = (us :: UIScale).Scale
					end
					local move = d / math.max(scale, 0.1)
					local maxX = math.max(0, scroller.AbsoluteCanvasSize.X - scroller.AbsoluteWindowSize.X)
					local maxY = math.max(0, scroller.AbsoluteCanvasSize.Y - scroller.AbsoluteWindowSize.Y)
					scroller.CanvasPosition = Vector2.new(
						if sideways or scroller.ScrollingDirection == Enum.ScrollingDirection.XY then math.clamp(startCanvas.X - move.X, 0, maxX) else startCanvas.X,
						if sideways then startCanvas.Y else math.clamp(startCanvas.Y - move.Y, 0, maxY)
					)
				end
			elseif sideways and input.UserInputType == Enum.UserInputType.MouseWheel then
				local p = Vector2.new(input.Position.X, input.Position.Y)
				if inside(p) then
					local maxX = math.max(0, scroller.AbsoluteCanvasSize.X - scroller.AbsoluteWindowSize.X)
					scroller.CanvasPosition = Vector2.new(math.clamp(scroller.CanvasPosition.X - input.Position.Z * 120, 0, maxX), 0)
				end
			end
		end)
	)
	table.insert(
		conns,
		UIS.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 and downAt then
				downAt = nil
				if dragged then
					releasedAt = os.clock()
				end
			end
		end)
	)
	scroller.Destroying:Connect(function()
		for _, c in conns do
			c:Disconnect()
		end
	end)
	return function()
		return dragged and (downAt ~= nil or os.clock() - releasedAt < 0.25)
	end
end

-- Menus burst open: from small, past full size, then settle back (a cartoon pulse)
function UI.pulseOpen(gui: GuiObject)
	holdTextIn(gui, 0.6) -- the elastic wobble must not make the words re-fit (stutter)
	local scale = scaleOf(gui)
	scale.Scale = 0.2
	local out = TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.1 })
	out.Completed:Once(function(state)
		if state == Enum.PlaybackState.Completed then
			TweenService:Create(scale, TweenInfo.new(0.32, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
	end)
	out:Play()
end

-- ...and snap shut: a tiny swell, then shrink away; done() runs once it's gone
function UI.pulseClose(gui: GuiObject, done: () -> ())
	holdTextIn(gui, 0.25)
	local scale = scaleOf(gui)
	local swell = TweenService:Create(scale, TweenInfo.new(0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = scale.Scale * 1.05 })
	swell.Completed:Once(function()
		local shrink = TweenService:Create(scale, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0.2 })
		shrink.Completed:Once(function()
			scale.Scale = 1
			done()
		end)
		shrink:Play()
	end)
	swell:Play()
end
-- Quick side-to-side shake (errors, locked items).
function UI.shake(gui: GuiObject)
	task.spawn(function()
		for _, r in { -9, 8, -6, 4, -2, 0 } do
			gui.Rotation = r
			task.wait(0.035)
		end
	end)
end

-- A white glint that sweeps across a button face every few seconds.
-- (a gradient band on a full-size overlay, so it stays inside the rounded face)
function UI.shine(face: GuiObject, every: number?)
	local overlay = UI.new("Frame", {
		Name = "Shine",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		ZIndex = face.ZIndex + 2,
		Parent = face,
	}, { UI.corner(UI.RADIUS) })
	local corner = face:FindFirstChildOfClass("UICorner")
	if corner then
		(overlay:FindFirstChildOfClass("UICorner") :: UICorner).CornerRadius = corner.CornerRadius
	end
	local grad = UI.new("UIGradient", {
		Rotation = 20,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.42, 1),
			NumberSequenceKeypoint.new(0.5, 0.35),
			NumberSequenceKeypoint.new(0.58, 1),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Offset = Vector2.new(-1, 0),
		Parent = overlay,
	})
	task.spawn(function()
		while overlay.Parent do
			grad.Offset = Vector2.new(-1, 0)
			UI.tween(grad, 0.6, { Offset = Vector2.new(1, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
			task.wait(every or 2.6)
		end
	end)
end

---------------------------------------------------------------------------
-- Buttons
---------------------------------------------------------------------------
-- A kit button's box: the UIScales of the parts that squash and pulse (lip + face).
-- Its text sits beside them, outside every one of these scales, so a button's hover,
-- press, pop and pulse move only the box; the word never grows or shrinks.
local boxParts: { [GuiObject]: { UIScale } } = setmetatable({}, { __mode = "k" }) :: any

-- the box scales for a button holder, or for its face
partsFor = function(gui: GuiObject): { UIScale }?
	local parts = boxParts[gui]
	if parts then
		return parts
	end
	local p = gui.Parent
	if p and p:IsA("GuiObject") and gui.Name == "Face" then
		return boxParts[p]
	end
	return nil
end

local function wireMotion(holder: GuiObject, hit: GuiButton, face: GuiObject?, lip: number, text: GuiObject?, scales: { UIScale })
	boxParts[holder] = scales
	local hovering = false
	local function to(s: number, t: number, style: Enum.EasingStyle?)
		local info = TweenInfo.new(t, style or Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		for _, sc in scales do
			TweenService:Create(sc, info, { Scale = s }):Play()
		end
	end
	-- pressing pushes the face down onto its lip, and the word rides along with it
	local faceUp = if face then face.Position else UDim2.new()
	local textUp = if text then text.Position else UDim2.new()
	local function pressed(down: boolean)
		local dy = if down then lip - 2 else 0
		if face then
			face.Position = faceUp + UDim2.fromOffset(0, dy)
		end
		if text then
			text.Position = textUp + UDim2.fromOffset(0, dy)
		end
	end
	hit.MouseEnter:Connect(function()
		hovering = true
		to(1.07, 0.18)
	end)
	hit.MouseLeave:Connect(function()
		hovering = false
		to(1, 0.18)
		pressed(false)
	end)
	hit.MouseButton1Down:Connect(function()
		to(0.9, 0.08, Enum.EasingStyle.Quad)
		pressed(true)
	end)
	hit.MouseButton1Up:Connect(function()
		for _, sc in scales do
			sc.Scale = 1.12
		end
		to(if hovering then 1.07 else 1, 0.35)
		pressed(false)
	end)
	hit.SelectionGained:Connect(function()
		to(1.08, 0.18)
	end)
	hit.SelectionLost:Connect(function()
		to(1, 0.18)
	end)
end

-- Glossy kit button: dark lip + gradient face + checker + gloss + stroked label.
-- Optional Icon (3D render or drawn fallback) to the left of the text.
function UI.button(props: { [string]: any }): (TextButton, TextLabel)
	local variant = UI.Variants[props.Variant or "water"] or UI.Variants.water
	local faceColor = props.Color or variant.face
	local radius = props.Radius or UI.RADIUS
	local z = props.ZIndex or 1
	local LIP = 7
	-- holder: an invisible frame the caller places. Inside it the box (dark lip + face,
	-- each with its own PopScale, scaled about their centres together) and, beside the
	-- box, the word, which no box motion ever scales.
	local holder = UI.new("Frame", {
		Name = props.Name or "Button",
		Size = props.Size or UDim2.fromOffset(160, 58),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		BackgroundTransparency = 1,
		LayoutOrder = props.LayoutOrder or 0,
		Visible = if props.Visible == nil then true else props.Visible,
		ZIndex = z,
		Parent = props.Parent,
	})
	local lipFrame = UI.new("Frame", {
		Name = "Lip",
		Size = UDim2.fromScale(1, 1),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = UI.shade(faceColor, 0.55),
		ZIndex = z,
		Parent = holder,
	}, { UI.corner(radius), UI.stroke(UI.OUTLINE), UI.new("UIScale", { Name = "PopScale" }) })
	local btn = UI.new("TextButton", {
		Name = "Face",
		Size = UDim2.new(1, 0, 1, -LIP),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, -LIP / 2),
		BackgroundColor3 = Color3.new(1, 1, 1),
		AutoButtonColor = false,
		Text = "",
		Selectable = true,
		ZIndex = z + 1,
		Parent = holder,
	}, { UI.corner(radius), UI.gradient(faceColor), UI.checker(0.86, radius, 26), UI.new("UIScale", { Name = "PopScale" }) })
	btn:FindFirstChildOfClass("UIGradient").Name = "Grad"
	-- gloss: soft white cap on the top half
	UI.new("Frame", {
		Name = "Gloss",
		Size = UDim2.new(1, -12, 0.42, 0),
		Position = UDim2.fromOffset(6, 4),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.72,
		ZIndex = z + 2,
		Parent = btn,
	}, { UI.corner(math.max(radius - 4, 4)) })
	local iconW = 0
	if props.Icon then
		local Icons = require(script.Parent.Icons)
		local s = props.IconSize or 34
		local icon = Icons.make(props.Icon, s, props.IconColor or C.Cream)
		icon.AnchorPoint = Vector2.new(0, 0.5)
		icon.Position = UDim2.new(0, 8, 0.5, 0)
		icon.ZIndex = z + 3
		icon.Parent = btn
		iconW = s + 4
	end
	local dark = variant.text == C.Ink
	-- the word sits on the face's spot but in the holder, outside the box's scales
	local text = UI.label({
		Name = "Text",
		Size = UDim2.new(1, -16 - iconW, 1, -12 - LIP),
		Position = UDim2.fromOffset(8 + iconW, 6),
		Text = props.Text or "",
		Dark = dark,
		Role = props.Role,
		ZIndex = z + 3,
		Parent = holder,
	})
	if props.TextColor then
		text.TextColor3 = props.TextColor
	end
	wireMotion(holder, btn, btn, LIP, text, {
		lipFrame:FindFirstChild("PopScale") :: UIScale,
		btn:FindFirstChild("PopScale") :: UIScale,
	})
	if props.OnClick then
		btn.Activated:Connect(props.OnClick)
	end
	return btn, text
end

function UI.setVariant(btn: TextButton, variantName: string)
	local v = UI.Variants[variantName] or UI.Variants.water
	local g = btn:FindFirstChild("Grad")
	if g then
		g:Destroy()
	end
	local grad = UI.gradient(v.face)
	grad.Name = "Grad"
	grad.Parent = btn
	local holder = btn.Parent :: Frame
	local lipFrame = holder:FindFirstChild("Lip") :: Frame?
	if lipFrame then
		lipFrame.BackgroundColor3 = UI.shade(v.face, 0.55)
	end
	local t = (holder:FindFirstChild("Text") or btn:FindFirstChild("Text")) :: TextLabel?
	if t then
		t.TextColor3 = v.text or C.Cream
	end
end

-- Standalone 3D icon button (side menu): big icon, stroked caption, no plate.
function UI.iconButton(props: { [string]: any }): (TextButton, TextLabel)
	local Icons = require(script.Parent.Icons)
	local size = props.IconSize or 76
	local holder = UI.new("Frame", {
		Name = props.Name or "IconButton",
		Size = props.Size or UDim2.fromOffset(size + 8, size + 26),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		BackgroundTransparency = 1,
		LayoutOrder = props.LayoutOrder or 0,
		Parent = props.Parent,
	})
	local hit = UI.new("TextButton", {
		Name = "Face",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		Selectable = true,
		ZIndex = 4,
		Parent = holder,
	})
	local icon = Icons.make(props.Icon, size)
	icon.Name = "Icon"
	icon.AnchorPoint = Vector2.new(0.5, 0)
	icon.Position = UDim2.new(0.5, 0, 0, 0)
	icon.ZIndex = 5
	icon.Parent = hit
	UI.idle(icon, { bob = 3, rot = 5, speed = 1.1, phase = props.Phase })
	local caption = UI.label({
		Name = "Text",
		Text = props.Text or "",
		Size = UDim2.new(1, 14, 0, 24),
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, 0),
		StrokeThickness = 3,
		ZIndex = 6,
		Parent = hit,
	})
	-- the box is the icon; the caption under it never scales
	wireMotion(holder, hit, nil, 0, nil, { scaleOf(icon) })
	hit.MouseEnter:Connect(function()
		UI.pop(icon, 1.12)
	end)
	if props.OnClick then
		hit.Activated:Connect(props.OnClick)
	end
	return hit, caption
end

-- A section title: a dark pill in the middle with a thin line running out to each side
-- ("Lucky Cakes", "Gamepasses"). Returns the row frame.
function UI.sectionPill(props: { [string]: any }): Frame
	local text = props.Text or ""
	local row = UI.new("Frame", {
		Name = "Section",
		Size = props.Size or UDim2.new(1, -16, 0, 44),
		BackgroundTransparency = 1,
		LayoutOrder = props.LayoutOrder or 0,
		Parent = props.Parent,
	})
	local w = math.max(150, #text * 17 + 56)
	for _, side in { -1, 1 } do
		UI.new("Frame", {
			Size = UDim2.new(0.5, -w / 2 - 14, 0, 3),
			AnchorPoint = Vector2.new(if side < 0 then 0 else 1, 0.5),
			Position = UDim2.new(if side < 0 then 0 else 1, 0, 0.5, 0),
			BackgroundColor3 = UI.Theme.SectionLine,
			BackgroundTransparency = 0.45,
			BorderSizePixel = 0,
			Parent = row,
		}, { UI.corner(2) })
	end
	local pill = UI.new("Frame", {
		Size = UDim2.fromOffset(w, 40),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = UI.Theme.SectionPill,
		ZIndex = 2,
		Parent = row,
	}, { UI.corner(10), UI.stroke(3), UI.studs(0.93, 10) })
	UI.label({
		Text = text,
		Size = UDim2.new(1, -20, 1, -12),
		Position = UDim2.fromOffset(10, 6),
		TextColor3 = C.Cream,
		StrokeThickness = 2,
		ZIndex = 3,
		Parent = pill,
	})
	return row
end

-- Red title banner that sits over a panel's top edge, with an optional 3D icon
-- poking out of its left end. Returns (bar, label, iconHolder).
function UI.titleBar(panel: GuiObject, text: string, z: number?, color: Color3?): (Frame, TextLabel, Frame)
	local zi = z or 6
	local bar = UI.new("Frame", {
		Name = "TitleBar",
		Size = UDim2.new(1, -96, 0, 60),
		Position = UDim2.fromOffset(18, -24),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = zi,
		Parent = panel,
	}, {
		UI.corner(8),
		UI.stroke(UI.OUTLINE + 1),
		UI.gradient(color or C.Coral, 1.3, 0.78),
		UI.studs(0.9, 8),
	})
	-- two slanted shine stripes near the left end, behind the title (one wide, one thin),
	-- not a pattern across the whole bar. Drawn as hard-edged bands in a gradient on a
	-- fixed-size frame, so they stay inside the bar even when its card is tilted.
	local function band(from: number, to: number): { NumberSequenceKeypoint }
		return {
			NumberSequenceKeypoint.new(from - 0.001, 1),
			NumberSequenceKeypoint.new(from, 0.72),
			NumberSequenceKeypoint.new(to, 0.72),
			NumberSequenceKeypoint.new(to + 0.001, 1),
		}
	end
	local keys = { NumberSequenceKeypoint.new(0, 1) }
	for _, k in band(0.24, 0.5) do
		table.insert(keys, k)
	end
	for _, k in band(0.6, 0.71) do
		table.insert(keys, k)
	end
	table.insert(keys, NumberSequenceKeypoint.new(1, 1))
	UI.new("Frame", {
		Name = "Stripes",
		Size = UDim2.new(0, 230, 1, 0),
		Position = UDim2.fromOffset(64, 0),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		ZIndex = zi,
		Parent = bar,
	}, {
		UI.new("UIGradient", { Rotation = 28, Transparency = NumberSequence.new(keys) }),
	})
	UI.new("Frame", {
		Name = "Gloss",
		Size = UDim2.new(1, -16, 0.38, 0),
		Position = UDim2.fromOffset(8, 5),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.75,
		ZIndex = zi + 1,
		Parent = bar,
	}, { UI.corner(10) })
	local label = UI.label({
		Name = "Title",
		Text = text,
		Role = "title",
		Size = UDim2.new(1, -110, 0, 40),
		Position = UDim2.fromOffset(86, 10),
		TextXAlignment = Enum.TextXAlignment.Left,
		StrokeThickness = 4,
		ZIndex = zi + 2,
		Parent = bar,
	})
	local iconHolder = UI.new("Frame", {
		Name = "IconHolder",
		Size = UDim2.fromOffset(84, 84),
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, -14, 0.5, -2),
		BackgroundTransparency = 1,
		ZIndex = zi + 3,
		Parent = bar,
	})
	return bar, label, iconHolder
end

-- Card light rays: a sunburst of wide white wedges (Config.UI_TEX.Sunburst: narrow at the
-- middle, wide at the edges, fading outward) filling the card and turning slowly, with a
-- soft glow in the middle. A plain ClipsDescendants frame clips it to the card, inset a
-- few pixels so the square clip hides inside the card's round corners. (Not a
-- CanvasGroup: Studio showed them not clipping at all, and Roblox drops CanvasGroups to
-- an unclipped fallback when it runs short of their memory, e.g. 22 cards in the store.
-- ClipsDescendants does clip a rotated child; it only stops working if the card itself
-- or an ancestor is rotated.) `y` is the centre it turns round: 0..1 down the card, or a
-- UDim2 to centre it on the item itself.
-- `reach`, if given, is the rays' length in pixels from the centre (a small disc round
-- it instead of filling the card).
-- `asGroup` makes the holder a CanvasGroup (no clipping wanted) for a full-screen burst
-- that fades with GroupTransparency (RankUp).
function UI.rays(parent: GuiObject, z: number?, radius: number?, y: (number | UDim2)?, reach: number?, asGroup: boolean?): GuiObject
	local zi = z or 2
	local r = radius or UI.RADIUS
	local inset = if r > 0 then math.ceil(r * 0.35) else 0
	local group = UI.new(if asGroup then "CanvasGroup" else "Frame", {
		Name = "Rays",
		Size = UDim2.new(1, -inset * 2, 1, -inset * 2),
		Position = UDim2.fromOffset(inset, inset),
		BackgroundTransparency = 1,
		ClipsDescendants = not asGroup,
		ZIndex = zi,
		Parent = parent,
	})
	local spin = UI.new("Frame", {
		Size = if reach then UDim2.fromOffset(reach * 2, reach * 2) else UDim2.fromScale(1.7, 1.7),
		SizeConstraint = if reach then Enum.SizeConstraint.RelativeXY else Enum.SizeConstraint.RelativeYY,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = if typeof(y) == "UDim2" then y else UDim2.fromScale(0.5, y or 0.42), -- the point the rays turn round
		BackgroundTransparency = 1,
		ZIndex = zi,
		Parent = group,
	})
	if not reach then
		-- big enough that the wedges reach every corner of the card at any angle, wherever
		-- the centre sits (a wide banner needs more than its height)
		local function cover()
			local k = chainScale(parent)
			local size = parent.AbsoluteSize / k
			local c = spin.AbsolutePosition / k - parent.AbsolutePosition / k + spin.AbsoluteSize / k / 2
			local far = 0
			for _, corner in { Vector2.zero, Vector2.new(size.X, 0), Vector2.new(0, size.Y), size } do
				far = math.max(far, (corner - c).Magnitude)
			end
			if far > 0 then
				spin.SizeConstraint = Enum.SizeConstraint.RelativeXY
				spin.Size = UDim2.fromOffset(far * 2 + 8, far * 2 + 8)
				-- the glow stays card-sized (about its short side), however big the spin is
				local glow = spin:FindFirstChild("Glow") :: GuiObject?
				if glow then
					local g = math.min(size.X, size.Y) * 0.95
					glow.Size = UDim2.fromOffset(g, g)
				end
			end
		end
		task.defer(cover) -- once the glow below exists
		parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(cover)
	end
	UI.new("ImageLabel", {
		Name = "Sunburst",
		Image = Config.UI_TEX.Sunburst,
		ImageTransparency = 0.45,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = zi,
		Parent = spin,
	}, if reach then { UI.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }) } else nil)
	UI.new("ImageLabel", {
		Name = "Glow",
		Image = Config.VFX.Glow,
		ImageTransparency = 0.2,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(0.55, 0.55),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		ZIndex = zi,
		Parent = spin,
	})
	TweenService:Create(spin, TweenInfo.new(30, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Rotation = 360 }):Play()
	return group
end

-- Red X that sits on a panel's top-right corner.
function UI.closeButton(panel: GuiObject, onClick: () -> (), z: number?): TextButton
	local Icons = require(script.Parent.Icons)
	local btn = UI.button({
		Name = "Close",
		Variant = "coral",
		Size = UDim2.fromOffset(62, 62),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -16, 0, 4),
		Radius = 10,
		ZIndex = z or 8,
		Parent = panel,
		OnClick = onClick,
	})
	local x = Icons.drawn("close", 32, C.Cream)
	x.AnchorPoint = Vector2.new(0.5, 0.5)
	x.Position = UDim2.fromScale(0.5, 0.5)
	x.ZIndex = (z or 8) + 4
	x.Parent = btn
	return btn
end

-- Red "!" bubble for menu icons; pulses while visible.
function UI.badge(parent: GuiObject): Frame
	local b = UI.new("Frame", {
		Name = "Badge",
		Size = UDim2.fromOffset(24, 24),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -4, 0, 4),
		BackgroundColor3 = Color3.fromRGB(255, 60, 80),
		Visible = false,
		ZIndex = 9,
		Parent = parent,
	}, { UI.round(), UI.stroke(2.5, Color3.new(1, 1, 1)) })
	UI.label({ Text = "!", Role = "title", Size = UDim2.new(1, -6, 1, -6), Position = UDim2.fromOffset(3, 3), ZIndex = 10, StrokeThickness = 0, Parent = b })
	UI.idle(b, { bob = 0, rot = 10, scale = 0.14, speed = 1.6 })
	return b
end

---------------------------------------------------------------------------
-- Side-menu button: a big Blender icon on its own (no bubble behind it), with a
-- stroked caption laid over the bottom of the icon.
---------------------------------------------------------------------------
function UI.circleButton(props: { [string]: any }): (TextButton, TextLabel, Frame)
	local Icons = require(script.Parent.Icons)
	local size = props.CircleSize or 74
	local holder = UI.new("Frame", {
		Name = props.Name or "CircleButton",
		Size = if props.Tile then UDim2.fromOffset(size, size) else UDim2.fromOffset(size + 14, size + 12),
		BackgroundTransparency = 1,
		LayoutOrder = props.LayoutOrder or 0,
		Parent = props.Parent,
	})
	local hit = UI.new("TextButton", {
		Name = "Face",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		Selectable = true,
		ZIndex = 4,
		Parent = holder,
	})
	-- an invisible frame the size of the icon (the "!" badge sits on its corner)
	local circle = UI.new("Frame", {
		Name = "Circle",
		Size = UDim2.fromOffset(size, size),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 0),
		BackgroundTransparency = 1,
		ZIndex = 4,
		Parent = hit,
	})
	-- Tile = true: a glossy rounded square in the button's colour behind the icon,
	-- with the caption sitting across its bottom edge (the side menu)
	local iconSize = size
	if props.Tile then
		-- a clean squircle: smooth top-lit gradient, a thin outline in a deep shade of
		-- its own colour, a glass shine across the top half and a soft drop shadow
		local face = props.Color or C.Water
		-- centred in its grid cell (the cell is a little bigger than the tile)
		circle.AnchorPoint = Vector2.new(0.5, 0.5)
		circle.Position = UDim2.fromScale(0.5, 0.5)
		circle.BackgroundTransparency = 0
		circle.BackgroundColor3 = Color3.new(1, 1, 1)
		UI.corner(8).Parent = circle
		UI.studs(0.55, 8, 22).Parent = circle
		UI.stroke(3, Color3.fromRGB(22, 20, 40)).Parent = circle
		UI.new("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new(UI.shade(face, 1.15), UI.shade(face, 0.8)),
		}).Parent = circle
		UI.new("Frame", {
			Name = "Shine",
			Size = UDim2.new(1, -10, 0.42, 0),
			Position = UDim2.fromOffset(5, 4),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.78,
			ZIndex = 5,
			Parent = circle,
		}, {
			UI.corner(6),
			UI.new("UIGradient", {
				Rotation = 90,
				Transparency = NumberSequence.new(0, 1),
			}),
		})
		UI.new("Frame", {
			Name = "Shadow",
			Size = UDim2.fromOffset(size, size),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 3),
			BackgroundColor3 = Color3.fromRGB(20, 10, 30),
			BackgroundTransparency = 0.6,
			ZIndex = 3,
			Parent = hit,
		}, { UI.corner(8), UI.new("UIScale", { Name = "PopScale" }) })
		iconSize = math.floor(size * 0.8)
	end
	local icon = Icons.make(props.Icon or "star", iconSize, props.IconColor or C.Cream)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, if props.Tile then 0.4 else 0.5)
	icon.ZIndex = 6
	icon.Parent = circle
	UI.idle(icon, { bob = 1.5, rot = 6, speed = 1.1, phase = props.Phase })
	local caption: TextLabel
	if props.Tile then
		-- the name in white capitals across the bottom of the tile, dark-outlined. It
		-- sits on the hit area (same spot), not in the tile, so the tile's hover, pop and
		-- pulse never scale the word.
		caption = UI.label({
			Name = "Text",
			Text = string.upper(props.Text or ""),
			Role = "title",
			Size = UDim2.new(1, -6, 0, math.floor(size * 0.27)),
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -3),
			StrokeThickness = 2.5,
			ZIndex = 9,
			Parent = hit,
		})
		-- whatever sets it later ("READY!", "3 LEFT") still shows in capitals
		caption:GetPropertyChangedSignal("Text"):Connect(function()
			local up = string.upper(caption.Text)
			if caption.Text ~= up then
				caption.Text = up
			end
		end)
	else
		caption = UI.label({
			Name = "Text",
			Text = props.Text or "",
			Size = UDim2.new(1, 14, 0, 26),
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, 0),
			StrokeThickness = 3.5,
			ZIndex = 8,
			Parent = hit,
		})
	end
	-- the box: the tile (or plain icon circle) and its shadow; the caption stays still
	local circleScale = UI.new("UIScale", { Name = "PopScale", Parent = circle })
	local scales = { circleScale }
	local shadow = hit:FindFirstChild("Shadow")
	if shadow then
		table.insert(scales, shadow:FindFirstChild("PopScale") :: UIScale)
	end
	wireMotion(holder, hit, nil, 0, nil, scales)
	hit.MouseEnter:Connect(function()
		UI.pop(icon, 1.15)
	end)
	if props.OnClick then
		hit.Activated:Connect(props.OnClick)
	end
	return hit, caption, circle
end

-- Currency pill: white rounded bar, big icon overlapping its left end, a number, and an
-- optional green "+" on the right. Returns (pill, valueLabel, plusButton?).
function UI.pill(props: { [string]: any }): (Frame, TextLabel, TextButton?)
	local Icons = require(script.Parent.Icons)
	local w = props.Width or 220
	local h = props.Height or 46
	-- an invisible frame the caller places; the white bar and coin are its box (they
	-- pop when coins land), the number and the "+" sit beside the box and never scale
	local pill = UI.new("Frame", {
		Name = props.Name or "Pill",
		Size = UDim2.fromOffset(w, h),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		BackgroundTransparency = 1,
		LayoutOrder = props.LayoutOrder or 0,
		ZIndex = 3,
		Parent = props.Parent,
	})
	local bar = UI.new("Frame", {
		Name = "Bar",
		Size = UDim2.fromScale(1, 1),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 3,
		Parent = pill,
	}, {
		UI.round(),
		UI.stroke(UI.OUTLINE),
		UI.gradient(props.Color or C.Cream, 1.05, 0.9),
		UI.new("UIScale", { Name = "PopScale" }),
	})
	boxParts[pill] = { bar:FindFirstChild("PopScale") :: UIScale }
	local icon = Icons.make(props.Icon or "coin", h + 14, props.IconColor)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.new(0, 4, 0.5, 0)
	icon.ZIndex = 5
	icon.Parent = bar
	local plusW = if props.OnPlus then h - 6 else 0
	local value = UI.label({
		Name = "Value",
		Text = props.Text or "0",
		Role = "mono",
		Size = UDim2.new(1, -(h / 2 + 22) - plusW, 1, -10),
		Position = UDim2.fromOffset(h / 2 + 16, 5),
		TextXAlignment = Enum.TextXAlignment.Left,
		Dark = props.Dark,
		ZIndex = 4,
		Parent = pill,
	})
	if props.TextColor then
		value.TextColor3 = props.TextColor
	end
	local plus: TextButton? = nil
	if props.OnPlus then
		local p = UI.button({
			Name = "Plus",
			Variant = "green",
			Size = UDim2.fromOffset(plusW, plusW),
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -3, 0.5, 0),
			Radius = 10,
			Text = "+",
			Role = "title",
			ZIndex = 5,
			Parent = pill,
			OnClick = props.OnPlus,
		})
		plus = p
	end
	return pill, value, plus
end

-- Incremental numbers: the label ticks from what it shows now up to `target`, with a
-- pop at the end. fmt turns a number into text.
local counting: { [TextLabel]: { from: number, to: number, t0: number, dur: number, fmt: (number) -> string } } = setmetatable({}, { __mode = "k" }) :: any
local countConn: RBXScriptConnection? = nil
local shownValue: { [TextLabel]: number } = setmetatable({}, { __mode = "k" }) :: any

function UI.countUp(label: TextLabel, target: number, fmt: (number) -> string, duration: number?)
	local from = shownValue[label] or target
	if from == target then
		shownValue[label] = target
		label.Text = fmt(target)
		return
	end
	counting[label] = { from = from, to = target, t0 = os.clock(), dur = duration or 0.6, fmt = fmt }
	if not countConn then
		countConn = RunService.Heartbeat:Connect(function()
			local now = os.clock()
			for l, c in counting do
				local a = math.clamp((now - c.t0) / c.dur, 0, 1)
				local e = 1 - (1 - a) ^ 3
				local v = c.from + (c.to - c.from) * e
				shownValue[l] = v
				l.Text = c.fmt(v)
				if a >= 1 then
					counting[l] = nil
					shownValue[l] = c.to
					-- only pop for a real jump (a cake, a gift), not the per-second income tick
					if c.to > c.from * 1.05 + 10 then
						UI.pop(l, 1.18)
					end
				end
			end
		end)
	end
end

-- Set a counter's value with no animation (first fill).
function UI.setCount(label: TextLabel, value: number, fmt: (number) -> string)
	counting[label] = nil
	shownValue[label] = value
	label.Text = fmt(value)
end

return UI
