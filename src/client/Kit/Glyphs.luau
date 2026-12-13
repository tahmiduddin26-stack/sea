--!strict
-- Controller button icons. While a gamepad is what you're using, buttons that have a
-- controller shortcut show the matching icon for the pad in your hands: ✕ ○ □ △ and
-- L1 R1 on PlayStation, A B X Y and LB RB on Xbox. Switch to mouse, keyboard or touch
-- and they disappear. (Adapted from the slap project's Glyphs.)

local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local UI = require(script.Parent.UI)
local InputMode = require(script.Parent.InputMode)

local Glyphs = {}

local C = UI.Colors
local INK = C.Ink
local DISC = Color3.fromRGB(30, 34, 60)

-- On a console there's only the controller: icons are always on.
local console = GuiService:IsTenFootInterface()

function Glyphs.using(): boolean
	return console or InputMode.mode == "Gamepad"
end

-- Set to "PlayStation" or "Xbox" to preview that console's buttons without the pad.
Glyphs.forceKind = nil :: string?

-- "PlayStation" or "Xbox", from how Roblox names the pad's buttons.
function Glyphs.padKind(): string
	if Glyphs.forceKind then
		return Glyphs.forceKind
	end
	local ok, name = pcall(function()
		return UserInputService:GetStringForKeyCode(Enum.KeyCode.ButtonA)
	end)
	return if ok and name == "ButtonCross" then "PlayStation" else "Xbox"
end

-- The four face buttons are drawn like the real ones: a dark round button with its
-- symbol in the classic colour. PlayStation: blue ✕, red ○, pink □, green △.
-- Xbox: green A, red B, blue X, yellow Y.
local FACE: { [Enum.KeyCode]: { ps: string, psColor: Color3, xbox: string, xboxColor: Color3 } } = {
	[Enum.KeyCode.ButtonA] = { ps = "Cross", psColor = Color3.fromRGB(124, 178, 232), xbox = "A", xboxColor = Color3.fromRGB(110, 200, 60) },
	[Enum.KeyCode.ButtonB] = { ps = "Circle", psColor = Color3.fromRGB(255, 102, 102), xbox = "B", xboxColor = Color3.fromRGB(235, 70, 70) },
	[Enum.KeyCode.ButtonX] = { ps = "Square", psColor = Color3.fromRGB(232, 140, 196), xbox = "X", xboxColor = Color3.fromRGB(70, 140, 235) },
	[Enum.KeyCode.ButtonY] = { ps = "Triangle", psColor = Color3.fromRGB(64, 222, 176), xbox = "Y", xboxColor = Color3.fromRGB(250, 205, 45) },
}

-- Plain words for hint text ("Press CROSS ..."), per pad.
local WORDS: { [Enum.KeyCode]: { ps: string, xbox: string } } = {
	[Enum.KeyCode.ButtonA] = { ps = "CROSS", xbox = "A" },
	[Enum.KeyCode.ButtonB] = { ps = "CIRCLE", xbox = "B" },
	[Enum.KeyCode.ButtonX] = { ps = "SQUARE", xbox = "X" },
	[Enum.KeyCode.ButtonY] = { ps = "TRIANGLE", xbox = "Y" },
	[Enum.KeyCode.ButtonL1] = { ps = "L1", xbox = "LB" },
	[Enum.KeyCode.ButtonR1] = { ps = "R1", xbox = "RB" },
	[Enum.KeyCode.ButtonL2] = { ps = "L2", xbox = "LT" },
	[Enum.KeyCode.ButtonR2] = { ps = "R2", xbox = "RT" },
	[Enum.KeyCode.ButtonSelect] = { ps = "TOUCHPAD", xbox = "VIEW" },
	[Enum.KeyCode.DPadUp] = { ps = "D-PAD UP", xbox = "D-PAD UP" },
	[Enum.KeyCode.DPadDown] = { ps = "D-PAD DOWN", xbox = "D-PAD DOWN" },
	[Enum.KeyCode.DPadLeft] = { ps = "D-PAD LEFT", xbox = "D-PAD LEFT" },
	[Enum.KeyCode.DPadRight] = { ps = "D-PAD RIGHT", xbox = "D-PAD RIGHT" },
}

-- The button's name on the pad in your hands, e.g. word(ButtonY) -> "TRIANGLE" / "Y".
function Glyphs.word(key: Enum.KeyCode): string
	local w = WORDS[key]
	if not w then
		return key.Name
	end
	return if Glyphs.padKind() == "PlayStation" then w.ps else w.xbox
end

-- A key hint for text: `keyboard` on PC, the pad button's name (CROSS / A) on a
-- controller, "" on touch.
function Glyphs.hint(keyboard: string, pad: Enum.KeyCode): string
	if Glyphs.using() then
		return Glyphs.word(pad)
	elseif InputMode.mode == "Keyboard" then
		return keyboard
	end
	return ""
end

type Prompt = { key: Enum.KeyCode, badge: Frame, icon: ImageLabel?, face: Frame?, drawnFor: string? }
local prompts: { [Frame]: Prompt } = {}

local function bar(parent: Instance, centre: Vector2, length: number, thickness: number, rotation: number, color: Color3)
	UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(centre.X, centre.Y),
		Size = UDim2.fromScale(length, thickness),
		Rotation = rotation,
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		ZIndex = 23,
		Parent = parent,
	}, { UI.corner(10) })
end

local function outline(parent: Instance, size: number, round: number, color: Color3)
	local f = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(size, size),
		BackgroundTransparency = 1,
		ZIndex = 23,
		Parent = parent,
	}, { UI.new("UICorner", { CornerRadius = UDim.new(round, 0) }) })
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3.5
	stroke.Color = color
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = f
end

local function drawFace(prompt: Prompt, kind: string)
	local holder = prompt.face :: Frame
	for _, child in holder:GetChildren() do
		child:Destroy()
	end
	prompt.drawnFor = kind
	local spec = FACE[prompt.key]
	if kind == "PlayStation" then
		local color = spec.psColor
		if spec.ps == "Circle" then
			outline(holder, 0.5, 0.5, color)
		elseif spec.ps == "Square" then
			outline(holder, 0.44, 0.08, color)
		elseif spec.ps == "Cross" then
			bar(holder, Vector2.new(0.5, 0.5), 0.6, 0.085, 45, color)
			bar(holder, Vector2.new(0.5, 0.5), 0.6, 0.085, -45, color)
		else -- Triangle: three sides round the middle
			local s, h = 0.5, 0.5 * math.sqrt(3) / 2
			local cy = 0.54
			bar(holder, Vector2.new(0.5, cy + h / 3), s, 0.075, 0, color)
			bar(holder, Vector2.new(0.5 - s / 4, cy - h / 6), s, 0.075, -60, color)
			bar(holder, Vector2.new(0.5 + s / 4, cy - h / 6), s, 0.075, 60, color)
		end
	else
		UI.label({
			Text = spec.xbox,
			Role = "title",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.52),
			Size = UDim2.fromScale(0.62, 0.62),
			TextColor3 = spec.xboxColor,
			StrokeThickness = 0,
			ZIndex = 23,
			Parent = holder,
		})
	end
end

local function refresh()
	local using = Glyphs.using()
	local kind = Glyphs.padKind()
	for badge, prompt in prompts do
		local wasShown = badge.Visible
		if prompt.face then
			if using and prompt.drawnFor ~= kind then
				drawFace(prompt, kind)
			end
			badge.Visible = using
		else
			local icon = prompt.icon :: ImageLabel
			if using then
				-- Re-read each time: the icon set follows whichever pad is plugged in.
				local ok, image = pcall(function()
					return UserInputService:GetImageForKeyCode(prompt.key)
				end)
				icon.Image = if ok and image then image else ""
			end
			badge.Visible = using and icon.Image ~= ""
		end
		if badge.Visible and not wasShown then
			UI.pop(badge, 1.25)
		end
	end
end

UserInputService.GamepadConnected:Connect(function()
	task.defer(refresh)
end)
InputMode.Changed:Connect(refresh)

-- A button icon on `parent`. Placed like any GuiObject (defaults: top-right corner,
-- 52px); visible only while a gamepad is in use. props.Caption adds a word beside it
-- (e.g. "CURSOR").
function Glyphs.attach(parent: GuiObject, key: Enum.KeyCode, props: { [string]: any }?): Frame
	local badge = UI.new("Frame", {
		Name = "Glyph" .. key.Name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -6, 0, 6),
		Size = UDim2.fromOffset(52, 52),
		BackgroundTransparency = 1,
		ZIndex = 20,
		Visible = false,
		Parent = parent,
	})
	local isFace = FACE[key] ~= nil
	-- a hard ink shadow, down and right
	UI.new("Frame", {
		Name = "Shadow",
		Position = UDim2.fromOffset(3, 3),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = INK,
		ZIndex = 20,
		Parent = badge,
	}, { UI.new("UICorner", { CornerRadius = if isFace then UDim.new(1, 0) else UDim.new(0, 12) }) })
	local icon: ImageLabel? = nil
	local face: Frame? = nil
	if isFace then
		local button = UI.new("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = DISC,
			ZIndex = 21,
			Parent = badge,
		}, { UI.corner(10), UI.stroke(3) })
		UI.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -8, 1, -8),
			BackgroundTransparency = 1,
			ZIndex = 21,
			Parent = button,
		}, { UI.corner(10), UI.stroke(1.5, Color3.fromRGB(150, 160, 200)) })
		face = UI.new("Frame", {
			Name = "Symbol",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 22,
			Parent = button,
		})
	else
		-- Roblox's icons are white shapes with the symbol cut out; tinted ink they read
		-- as a dark button with a white symbol, framed by the plate's rim.
		local plate = UI.new("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = C.Cream,
			ZIndex = 21,
			Parent = badge,
		}, { UI.corner(10), UI.stroke(3) })
		icon = UI.new("ImageLabel", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.8, 0.8),
			BackgroundTransparency = 1,
			ImageColor3 = INK,
			ScaleType = Enum.ScaleType.Fit,
			ZIndex = 22,
			Parent = plate,
		})
	end
	if props then
		for k, v in props do
			if k ~= "Caption" then
				(badge :: any)[k] = v
			end
		end
		if type(props.Caption) == "string" then
			UI.label({
				Text = props.Caption,
				Role = "title",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(1, 10, 0.5, 0),
				Size = UDim2.fromOffset(120, 26),
				TextXAlignment = Enum.TextXAlignment.Left,
				StrokeThickness = 3,
				ZIndex = 22,
				Parent = badge,
			})
		end
	end
	prompts[badge] = { key = key, badge = badge, icon = icon, face = face, drawnFor = nil }
	badge.Destroying:Connect(function()
		prompts[badge] = nil
	end)
	refresh()
	return badge
end

return Glyphs
