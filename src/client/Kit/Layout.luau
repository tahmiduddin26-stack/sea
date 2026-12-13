--!strict
-- One screen layout for everything that pops up (VFX_PLAN.md rule 2). A module asks for
-- a slot in a named lane and never picks its own spot, so popups can't land on each
-- other. Lanes (on the 1280x720 design canvas):
--
--   banner  top centre        level up, new biome, big catches   (Hud.announce)
--   toast   under the banner  info messages, stacking            (Hud.toast)
--   coach   lower centre      "do this now" hints, max 2, newest on top
--   reveal  middle            rarity reveals and big moments, ONE at a time (queued)
--   action  bottom right      the main button and the hints that point at it
--
-- Hud keeps the banner and toast lanes (they already queue and stack). This module
-- owns coach and reveal, and reports the rectangles every lane uses so the gallery
-- and the overlap checks can draw them.

local UI = require(script.Parent.UI)

local Layout = {}

-- Each lane's box on the 1280x720 canvas: x, y, width, height (offsets from the top left)
Layout.RECTS = {
	banner = { 210, 70, 860, 120 },
	toast = { 420, 190, 440, 230 },
	coach = { 400, 560, 480, 92 },
	reveal = { 340, 220, 600, 300 },
	action = { 1006, 470, 250, 226 },
}

local lanes: { [string]: Frame } = {}

local function laneFrame(screen: ScreenGui, name: string, list: boolean): Frame
	local r = Layout.RECTS[name]
	local f = UI.new("Frame", {
		Name = "Lane_" .. name,
		Position = UDim2.fromOffset(r[1], r[2]),
		Size = UDim2.fromOffset(r[3], r[4]),
		BackgroundTransparency = 1,
		ZIndex = 60,
		Parent = screen,
	})
	if list then
		UI.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 6),
			Parent = f,
		})
	end
	lanes[name] = f
	return f
end

function Layout.lane(name: string): Frame?
	return lanes[name]
end

---------------------------------------------------------------------------
-- Coach: short "do this now" pills, lower centre. Same text again just re-pops it.
---------------------------------------------------------------------------
local coachOrder = 0
local coachUp: { [string]: { frame: Frame, untilT: number } } = {}

function Layout.coach(text: string, color: Color3?, seconds: number?)
	local lane = lanes.coach
	if not lane then
		return
	end
	local now = os.clock()
	local have = coachUp[text]
	if have and have.frame.Parent then
		have.untilT = now + (seconds or 3)
		UI.pop(have.frame, 1.1)
		return
	end
	-- at most two: the oldest leaves first
	local count, oldest, oldestKey = 0, math.huge, nil
	for k, c in coachUp do
		if c.frame.Parent then
			count += 1
			if c.untilT < oldest then
				oldest, oldestKey = c.untilT, k
			end
		end
	end
	if count >= 2 and oldestKey then
		coachUp[oldestKey].untilT = 0
	end
	coachOrder -= 1 -- newest on top
	local f = UI.panel({
		Name = "Coach",
		LayoutOrder = coachOrder,
		Size = UDim2.fromOffset(440, 42),
		Color = color or UI.Colors.Duck,
		Radius = 21,
		Outline = 3,
		ZIndex = 61,
		Parent = lane,
	})
	UI.label({ Text = text, Role = "title", Size = UDim2.new(1, -24, 1, -10), Position = UDim2.fromOffset(12, 5), StrokeThickness = 2.5, ZIndex = 62, Parent = f })
	UI.bounceIn(f, 0.5)
	local entry = { frame = f, untilT = now + (seconds or 3) }
	coachUp[text] = entry
	task.spawn(function()
		while f.Parent and os.clock() < entry.untilT do
			task.wait(0.1)
		end
		if coachUp[text] == entry then
			coachUp[text] = nil
		end
		if f.Parent then
			UI.shrinkOut(f, 0.22).Completed:Wait()
			f:Destroy()
		end
	end)
end

---------------------------------------------------------------------------
-- Reveal: one big moment at a time in the middle. `show` builds into the lane frame
-- and returns how long it stays; the next one waits its turn.
---------------------------------------------------------------------------
local revealQueue: { (Frame) -> number } = {}
local revealing = false

local function nextReveal()
	if revealing then
		return
	end
	local show = table.remove(revealQueue, 1)
	local lane = lanes.reveal
	if not show or not lane then
		return
	end
	revealing = true
	task.spawn(function()
		local holder = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 70, Parent = lane })
		local ok, stay = pcall(show, holder)
		task.wait(if ok and typeof(stay) == "number" then stay else 1.5)
		if holder.Parent then
			UI.shrinkOut(holder, 0.25).Completed:Wait()
			holder:Destroy()
		end
		revealing = false
		nextReveal()
	end)
end

function Layout.reveal(show: (Frame) -> number)
	table.insert(revealQueue, show)
	nextReveal()
end

function Layout.init(screen: ScreenGui)
	laneFrame(screen, "coach", true)
	laneFrame(screen, "reveal", false)
end

return Layout
