--!strict
-- The redo's HUD (docs/REDO_PLAN.md stage 5), built with the cake kit (client/Kit). Only in the redo
-- world; the old Hud keeps its toasts, banner and battle bars, everything else of it is hidden.
--
--   top left      coins and pearls pills, the rank badge (rank, title, seas in range), nests x/y
--   top centre    NEXT SEA bar: how close you are to the next rank (tap: RANK UP)
--   left middle   side menu tiles: STORE, MONSTERS, INDEX, QUESTS, SETTINGS
--   bottom right  the big action button: NET CANNON (go to your bow cannon and man it), or SELL
--                 when every nest is full; BATTLE above it (counts down while your team rests)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Stats = require(Shared.Stats)

local UI = require(script.Parent.Kit.UI)
local Glyphs = require(script.Parent.Kit.Glyphs)
local InputMode = require(script.Parent.Kit.InputMode)
local State = require(script.Parent.State)
local Sound = require(script.Parent.Sound)
local Platform = require(script.Parent.Platform)

local SeaHud = {}

local C = UI.Colors
local T = UI.Theme
local player = Players.LocalPlayer

-- side menu tiles: id (SeaMenus page), caption, icon, colour
local MENU_BUTTONS = {
	{ "Shop", "STORE", "shop", Color3.fromRGB(255, 196, 28) },
	{ "Monsters", "MONSTERS", "heart", Color3.fromRGB(255, 110, 150) },
	{ "Index", "INDEX", "book", Color3.fromRGB(36, 146, 255) },
	{ "Quests", "QUESTS", "trophy", Color3.fromRGB(46, 206, 120) },
	{ "Settings", "", "gear", Color3.fromRGB(150, 160, 180) },
}

local gui: ScreenGui
local root: Frame
local coinLbl: TextLabel
local pearlLbl: TextLabel
local rankNum: TextLabel
local rankTitle: TextLabel
local rankSub: TextLabel
local nestLbl: TextLabel
local nestPill: Frame
local nextBar: TextButton
local nextFill: Frame
local nextLbl: TextLabel
local side: Frame
local actionHolder: Frame
local actionBtn: TextButton
local actionText: TextLabel
local battleHolder: Frame
local battleBtn: TextButton
local battleText: TextLabel
local keyTag: TextLabel
local badges: { [string]: Frame } = {}

local actionMode = "cannon" -- "cannon" | "sell"
local looks: { [Instance]: string } = {} -- the variant each button / pill shows now (only re-skin on a change)

local function skin(btn: TextButton, variant: string)
	if looks[btn] ~= variant then
		looks[btn] = variant
		UI.setVariant(btn, variant)
	end
end
local lastTouch = os.clock()
local hooks: { [string]: () -> () } = {}

-- What the other modules plug in (init.client wires them): open = SeaMenus.open, cannon = go and
-- man your bow cannon, cannonActive / menuOpen / inBattle = what hides parts of the HUD
function SeaHud.on(name: string, fn: any)
	hooks[name] = fn
end

local function call(name: string, ...: any): any
	local f = hooks[name] :: any
	if f then
		return f(...)
	end
	return nil
end

local function snap(): any
	return State.snapshot
end

-- nests you own (the redo's one ship: Config.REDO.shipStage) and how many hold a monster
function SeaHud.nests(s: any): (number, number)
	local cap, used = 0, 0
	for i, slot in Config.NEST_SLOTS do
		if slot.stage <= (s.shipStage or Config.REDO.shipStage) and (i <= Config.START_NESTS or (s.nestsOwned and s.nestsOwned[tostring(i)])) then
			cap += 1
		end
	end
	for _, n in s.nests or {} do
		if n.kind == "mon" or n.kind == "fuse" then
			used += 1
		end
	end
	return used, cap
end

---------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------
local function buildTop()
	local row = UI.new("Frame", { Name = "Wallet", BackgroundTransparency = 1, Size = UDim2.fromOffset(430, 52), Position = UDim2.fromOffset(30, 10), Parent = root })
	UI.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 26), VerticalAlignment = Enum.VerticalAlignment.Center, Parent = row })
	local coins
	coins, coinLbl = UI.pill({
		Icon = "coin",
		Width = 210,
		Height = 46,
		LayoutOrder = 1,
		Parent = row,
		OnPlus = function()
			Sound.play("Click")
			call("open", "Shop")
		end,
	})
	local _p
	_p, pearlLbl = UI.pill({ Icon = "gem", Width = 150, Height = 46, LayoutOrder = 2, Parent = row })
	local _ = coins

	-- the rank: a gold square with the number, the title and the seas you reach beside it
	local rank =
		UI.new("TextButton", { Name = "Rank", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromOffset(300, 50), Position = UDim2.fromOffset(14, 70), Parent = root })
	local bar = UI.new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.new(1, -30, 0, 40), Position = UDim2.fromOffset(30, 5), Parent = rank }, {
		UI.corner(8),
		UI.stroke(3),
		UI.gradient(T.Slate, 1.25, 0.8),
		UI.studs(0.9, 8),
	})
	rankTitle = UI.label({ Text = "", Role = "title", TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(0.62, -30, 1, -12), Position = UDim2.fromOffset(32, 6), Parent = bar })
	rankSub = UI.label({
		Text = "",
		Role = "mono",
		TextColor3 = C.OnDarkSoft,
		TextXAlignment = Enum.TextXAlignment.Right,
		Size = UDim2.new(0.38, -10, 1, -16),
		Position = UDim2.new(0.62, 0, 0, 8),
		Parent = bar,
	})
	local sq = UI.new("Frame", { Name = "Badge", BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromOffset(50, 50), Parent = rank }, {
		UI.corner(8),
		UI.stroke(3),
		UI.gradient(C.Duck, 1.15, 0.85),
		UI.studs(0.8, 8),
	})
	rankNum = UI.label({ Text = "1", Role = "title", Size = UDim2.new(1, -10, 1, -10), Position = UDim2.fromOffset(5, 5), ZIndex = 4, Parent = sq })
	rank.Activated:Connect(function()
		Sound.play("Click")
		call("open", "Rank")
	end)

	-- nests: the ship's space (turns coral when full)
	nestPill = UI.new(
		"TextButton",
		{ Name = "Nests", Text = "", AutoButtonColor = false, BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromOffset(170, 36), Position = UDim2.fromOffset(44, 126), Parent = root },
		{
			UI.corner(8),
			UI.stroke(3),
			UI.gradient(T.Slate, 1.25, 0.8),
			UI.studs(0.9, 8),
		}
	)
	nestLbl = UI.label({ Text = "", Role = "mono", Size = UDim2.new(1, -16, 1, -10), Position = UDim2.fromOffset(8, 5), Parent = nestPill })
	nestPill.Activated:Connect(function()
		Sound.play("Click")
		call("open", "Monsters")
	end)
end

local function buildNext()
	nextBar = UI.new("TextButton", {
		Name = "NextSea",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = T.BarTrack,
		Size = UDim2.fromOffset(380, 30),
		Position = UDim2.new(0.5, 0, 0, 6),
		AnchorPoint = Vector2.new(0.5, 0),
		Parent = root,
	}, { UI.corner(8), UI.stroke(3), UI.studs(0.9, 8) })
	nextFill = UI.new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(0, 1), Parent = nextBar }, { UI.corner(8), UI.gradient(C.Green, 1.15, 0.85) })
	nextLbl = UI.label({ Text = "", Role = "mono", Size = UDim2.new(1, -16, 1, -8), Position = UDim2.fromOffset(8, 4), ZIndex = 4, Parent = nextBar })
	nextBar.Activated:Connect(function()
		Sound.play("Click")
		call("open", "Rank")
	end)
end

local function buildSide()
	side =
		UI.new("Frame", { Name = "SideMenu", BackgroundTransparency = 1, Size = UDim2.fromOffset(152, 228), Position = UDim2.new(0, 10, 0.5, -40), AnchorPoint = Vector2.new(0, 0.5), Parent = root })
	UI.new("UIGridLayout", { CellSize = UDim2.fromOffset(70, 70), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = side })
	for i, b in MENU_BUTTONS do
		local id = b[1]
		local hit, _cap, circle = UI.circleButton({ Tile = true, CircleSize = 62, Text = b[2], Icon = b[3], Color = b[4], Phase = i * 0.7, LayoutOrder = i, Parent = side })
		badges[id] = UI.badge(circle)
		hit.Activated:Connect(function()
			Sound.play("Click")
			UI.pop(circle, 1.2)
			call("open", id)
		end)
	end
end

local function buildAction()
	actionHolder =
		UI.new("Frame", { Name = "Action", BackgroundTransparency = 1, Size = UDim2.fromOffset(230, 84), Position = UDim2.new(1, -24, 1, -24), AnchorPoint = Vector2.new(1, 1), Parent = root })
	actionBtn, actionText = UI.button({ Text = "NET CANNON", Variant = "green", Role = "title", Icon = "star", IconSize = 44, Radius = 10, Size = UDim2.fromScale(1, 1), Parent = actionHolder })
	UI.shine(actionBtn, 2.2)
	actionBtn.Activated:Connect(function()
		SeaHud.act()
	end)
	keyTag = UI.label({ Text = "", Role = "title", Size = UDim2.fromOffset(44, 30), Position = UDim2.new(1, -18, 0, -12), ZIndex = 12, Parent = actionHolder })
	Glyphs.attach(actionHolder, Enum.KeyCode.ButtonY, { Position = UDim2.new(1, -8, 0, 0) })

	battleHolder =
		UI.new("Frame", { Name = "Battle", BackgroundTransparency = 1, Size = UDim2.fromOffset(190, 60), Position = UDim2.new(1, -44, 1, -118), AnchorPoint = Vector2.new(1, 1), Parent = root })
	battleBtn, battleText = UI.button({ Text = "BATTLE!", Variant = "coral", Role = "title", Radius = 10, Size = UDim2.fromScale(1, 1), Parent = battleHolder })
	battleBtn.Activated:Connect(function()
		Sound.play("Click")
		call("battle")
	end)
	Glyphs.attach(battleHolder, Enum.KeyCode.ButtonX, { Position = UDim2.new(1, -8, 0, 0) })

	ContextActionService:BindAction("SeaAction", function(_, st)
		if st == Enum.UserInputState.Begin and actionHolder.Visible and root.Visible then
			SeaHud.act()
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.F, Enum.KeyCode.ButtonY)
end

-- the big button: man the cannon, or sell when the ship is full
function SeaHud.act()
	lastTouch = os.clock()
	Sound.play("Click")
	UI.pop(actionBtn, 1.15)
	if actionMode == "sell" then
		call("open", "Sell")
	else
		call("cannon")
	end
end

-- on a touch screen, keep the action buttons above the jump button
local function dodgeJump()
	local raise = 0
	if UserInputService.TouchEnabled then
		local tg = player.PlayerGui:FindFirstChild("TouchGui")
		local jump = tg and tg:FindFirstChild("JumpButton", true) :: GuiObject?
		if jump and jump.Visible then
			local scale = gui:FindFirstChildOfClass("UIScale")
			local s = if scale then scale.Scale else 1
			local screenH = gui.AbsoluteSize.Y
			-- the jump button's top, in design pixels from the bottom of the screen
			raise = math.max(0, (screenH - jump.AbsolutePosition.Y + gui.AbsolutePosition.Y) / s - 10)
		end
	end
	actionHolder.Position = UDim2.new(1, -24, 1, -24 - raise)
	battleHolder.Position = UDim2.new(1, -44, 1, -118 - raise)
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------
local shownCoins = -1

function SeaHud.refresh()
	local s = snap()
	if not s or not root then
		return
	end
	local cannon = call("cannonActive") == true
	local menu = call("menuOpen") == true
	local battle = call("inBattle") == true
	root.Visible = not State.cinematic and not State.revealing and not cannon

	-- wallet
	if shownCoins < 0 then
		UI.setCount(coinLbl, s.coins, Format.abbrev)
	else
		UI.countUp(coinLbl, s.coins, Format.abbrev)
	end
	shownCoins = s.coins
	pearlLbl.Text = Format.abbrev(s.pearls or 0)

	-- rank
	local rank = s.rank or 1
	local cap = Stats.rankCap(rank)
	rankNum.Text = tostring(rank)
	rankTitle.Text = string.upper(Stats.rankTitle(rank))
	rankSub.Text = "SEAS 1-" .. cap

	-- nests
	local used, nestCap = SeaHud.nests(s)
	local full = used >= nestCap and nestCap > 0
	nestLbl.Text = "NESTS " .. used .. "/" .. nestCap
	if looks[nestPill] ~= tostring(full) then
		looks[nestPill] = tostring(full)
		local g = nestPill:FindFirstChildOfClass("UIGradient")
		if g then
			g:Destroy()
		end
		UI.gradient(if full then C.Coral else T.Slate, 1.25, 0.8).Parent = nestPill
	end

	-- next sea
	local block = Stats.rankBlock(rank, s.bestDepth or 0, s.coins)
	if block == "max" then
		nextLbl.Text = "ALL SEAS OPEN!"
		nextFill.Size = UDim2.fromScale(1, 1)
	else
		local sea = Config.SEAS[Stats.rankCap(rank + 1)]
		local name = string.upper(if sea then sea.name else "NEXT SEA")
		if block == "depth" then
			local need = Stats.rankNeedDepth(rank)
			nextLbl.Text = "NEXT: " .. name .. "  BATTLE TO DEPTH " .. need
			nextFill.Size = UDim2.fromScale(math.clamp((s.bestDepth or 0) / math.max(1, need), 0, 1), 1)
		else
			local cost = Stats.rankCost(rank)
			local pct = math.clamp(s.coins / cost, 0, 1)
			nextLbl.Text = if pct >= 1 then "RANK UP READY: " .. name .. "!" else "NEXT: " .. name .. " " .. math.floor(pct * 100) .. "%"
			nextFill.Size = UDim2.fromScale(pct, 1)
		end
	end
	nextBar.Visible = not menu and not battle

	-- badges: quests to claim, rank up ready, the store until the starter pack is bought
	local claim = false
	if s.quests and s.quests.list then
		for _, q in s.quests.list do
			if q.progress >= q.target and not q.claimed then
				claim = true
			end
		end
	end
	badges.Quests.Visible = claim
	badges.Shop.Visible = not s.starterBought
	badges.Monsters.Visible = full

	-- the action buttons
	actionMode = if full then "sell" else "cannon"
	actionText.Text = if full then "SHIP FULL! SELL" else "NET CANNON"
	skin(actionBtn, if full then "coral" else "green")
	actionHolder.Visible = not menu and not battle
	keyTag.Text = InputMode.hint("[F]", "")

	local monsters = 0
	for _ in s.monsters or {} do
		monsters += 1
	end
	local left = math.ceil((s.fightReadyAt or 0) - State.now())
	battleHolder.Visible = not menu and not battle and monsters > 0
	battleText.Text = if left > 0 then "RESTING " .. left .. "s" else "BATTLE!"
	skin(battleBtn, if left > 0 then "muted" else "coral")
	side.Visible = not battle
end

function SeaHud.init()
	gui = UI.new("ScreenGui", {
		Name = "SeaHud",
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 5,
		Parent = player:WaitForChild("PlayerGui"),
	})
	local scale = UI.new("UIScale", { Parent = gui })
	Platform.bindScale(gui, scale)
	root = UI.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui })
	buildTop()
	buildNext()
	buildSide()
	buildAction()
	State.Changed:Connect(SeaHud.refresh)
	-- countdowns, hiding while you man the cannon, the jump-button dodge and the idle nag
	local lastTick, lastNag = 0, 0
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now - lastTick > 0.25 then
			lastTick = now
			SeaHud.refresh()
			dodgeJump()
		end
		-- the action button nags (its box pops, the words stay still) when nothing has happened for a while
		if actionHolder.Visible and root.Visible and now - lastTouch > 4 and now - lastNag > 1.5 then
			lastNag = now
			UI.pop(actionBtn, 1.1)
		end
	end)
	UserInputService.InputBegan:Connect(function()
		lastTouch = os.clock()
	end)
	State.waitForData()
	SeaHud.refresh()
end

return SeaHud
