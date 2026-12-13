--!strict
-- The redo's menus (docs/REDO_PLAN.md stage 5): one window, the cake kit's look. Every page is a
-- builder that fills the shared scrolling `content`; SeaMenus.open(name) toggles it, and a page only
-- rebuilds when the data it shows changes (its signature).
--
-- Pages: Upgrades, Rank, Quests, Sell (the four island vendors, by their prompt's "Menu" attribute),
-- Monsters, Index, Shop and Settings (the HUD's side menu).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local GuiService = game:GetService("GuiService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Stats = require(Shared.Stats)
local Remotes = require(Shared.Remotes)
local MonsterModels = require(Shared.MonsterModels)

local UI = require(script.Parent.Kit.UI)
local Icons = require(script.Parent.Kit.Icons)
local Glyphs = require(script.Parent.Kit.Glyphs)
local State = require(script.Parent.State)
local Sound = require(script.Parent.Sound)
local Platform = require(script.Parent.Platform)
local Hud = require(script.Parent.Hud)

local SeaMenus = {}

local C = UI.Colors
local T = UI.Theme
local player = Players.LocalPlayer

local TITLES: { [string]: { string } } = {
	Upgrades = { "CANNON UPGRADES", "star" },
	Rank = { "RANK UP", "crown" },
	Quests = { "QUESTS", "trophy" },
	Sell = { "SELL MONSTERS", "coin" },
	Monsters = { "MY MONSTERS", "heart" },
	Index = { "MONSTER INDEX", "book" },
	Shop = { "STORE", "shop" },
	Settings = { "SETTINGS", "gear" },
}
-- quest kind -> the "go do it" button: label, and the page it opens (nil = just close the window)
local QUEST_GO: { [string]: { any } } = {
	catch = { "GO NET!" },
	catchRare = { "GO NET!" },
	catchFar = { "GO NET!" },
	catchGold = { "GO NET!" },
	kills = { "BATTLE!" },
	boss = { "BATTLE!" },
	sell = { "SELL", "Sell" },
	fuse = { "GO FUSE!" },
}
local UPGRADE_ICON = { Reload = "clock", NetSize = "pin", Luck = "clover", Golden = "star" }
local STAR_NAMES = { "1 STAR", "2 STARS", "3 STARS", "4 STARS", "5 STARS", "6 STARS" }

local gui: ScreenGui
local modal: Frame
local titleLbl: TextLabel
local iconHolder: Frame
local content: ScrollingFrame
local current: string? = nil
local lastSig = ""
local builders: { [string]: (any) -> () } = {}
local order = 0

function SeaMenus.isOpen(): boolean
	return current ~= nil
end

---------------------------------------------------------------------------
-- Building blocks
---------------------------------------------------------------------------
local function nextOrder(): number
	order += 1
	return order
end

-- a card across the page
local function row(height: number, color: Color3?): Frame
	local i = nextOrder()
	local f = UI.new("Frame", {
		Name = "Row",
		BackgroundColor3 = Color3.new(1, 1, 1),
		Size = UDim2.new(1, -28, 0, height),
		LayoutOrder = i,
		Parent = content,
	}, { UI.corner(8), UI.stroke(3), UI.gradient(color or T.Cards[(i - 1) % #T.Cards + 1], 1.12, 0.94) })
	return f
end

local function section(text: string)
	UI.sectionPill({ Text = text, LayoutOrder = nextOrder(), Parent = content })
end

local function grid(cell: Vector2, pad: number?): Frame
	local f = UI.new("Frame", { Name = "Grid", BackgroundTransparency = 1, Size = UDim2.new(1, -28, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = nextOrder(), Parent = content })
	UI.new("UIGridLayout", {
		CellSize = UDim2.fromOffset(cell.X, cell.Y),
		CellPadding = UDim2.fromOffset(pad or 14, pad or 14),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = f,
	})
	return f
end

local function text(parent: GuiObject, str: string, x: number, y: number, w: number, h: number, props: { [string]: any }?): TextLabel
	local p: { [string]: any } = { Text = str, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(w, h), Position = UDim2.fromOffset(x, y), Parent = parent }
	if props then
		for k, v in props do
			p[k] = v
		end
	end
	return UI.label(p)
end

-- a right-aligned button on a row
local function action(parent: GuiObject, label: string, variant: string, onClick: () -> (), w: number?, icon: string?): TextButton
	local b = UI.button({
		Text = label,
		Variant = variant,
		Role = if string.find(label, "%d") then "mono" else "title",
		Icon = icon,
		IconSize = 30,
		Size = UDim2.fromOffset(w or 176, 56),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Parent = parent,
		OnClick = function()
			Sound.play("Click")
			onClick()
		end,
	})
	return b
end

local function bar(parent: GuiObject, pct: number, x: number, y: number, w: number, h: number, label: string?, color: Color3?)
	local track = UI.new(
		"Frame",
		{ BackgroundColor3 = T.BarTrack, Size = UDim2.fromOffset(w, h), Position = UDim2.fromOffset(x, y), Parent = parent },
		{ UI.corner(6), UI.stroke(3), UI.studs(0.9, 6) }
	)
	UI.new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(math.clamp(pct, 0, 1), 1), Parent = track }, { UI.corner(6), UI.gradient(color or C.Green, 1.15, 0.85) })
	if label then
		UI.label({ Text = label, Role = "mono", Size = UDim2.new(1, -10, 1, -6), Position = UDim2.fromOffset(5, 3), ZIndex = 4, Parent = track })
	end
end

local function iconAt(parent: GuiObject, name: string, size: number, x: number, y: number): Frame
	local ic = Icons.make(name, size)
	ic.Position = UDim2.fromOffset(x, y)
	ic.ZIndex = 4
	ic.Parent = parent
	return ic
end

local function fail(msg: string?)
	Sound.play("Click", 0.5, 0.6)
	Hud.toast(msg or "Can't do that yet", C.Coral)
	UI.shake(modal)
end

local function done(msg: string?, sound: string?)
	Sound.play(sound or "Buy", 0.7)
	if msg then
		Hud.toast(msg, C.Green)
	end
end

-- ask the server; toast the answer
local function act(name: string, arg: any?, sound: string?): boolean
	local ok, msg = State.action(name, arg)
	if ok then
		done(msg, sound)
	else
		fail(msg)
	end
	return ok == true
end

-- "tap again within 3 s" for risky buttons (selling)
local armed: { [string]: number } = {}
local function confirm(key: string, btn: TextButton, label: TextLabel?): boolean
	if armed[key] and os.clock() - armed[key] < 3 then
		armed[key] = nil
		return true
	end
	armed[key] = os.clock()
	local holder = btn.Parent :: Frame
	local t = (label or holder:FindFirstChild("Text")) :: TextLabel?
	if t then
		local was = t.Text
		t.Text = "SURE?"
		task.delay(3, function()
			if t.Parent and t.Text == "SURE?" then
				t.Text = was
			end
		end)
	end
	UI.pop(btn, 1.15)
	Sound.play("Click", 0.6, 1.3)
	return false
end

-- a monster portrait (black when you haven't found it)
local function portrait(parent: GuiObject, sp: string, size: number, x: number, y: number, variant: string?, unknown: boolean?): ViewportFrame
	local vp = UI.new("ViewportFrame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(size, size),
		Position = UDim2.fromOffset(x, y),
		Ambient = Color3.fromRGB(200, 200, 210),
		LightColor = Color3.new(1, 1, 1),
		LightDirection = Vector3.new(-1, -1, -1),
		ZIndex = 4,
		Parent = parent,
	})
	local rig = MonsterModels.build(sp, 1)
	if not rig then
		return vp
	end
	MonsterModels.pose(rig, CFrame.new(), 0)
	if unknown then
		MonsterModels.tint(rig, Color3.fromRGB(14, 22, 40), 1)
	elseif variant then
		MonsterModels.applyVariant(rig, variant)
	end
	rig.model.Parent = vp
	local cf, ext = rig.model:GetBoundingBox()
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	local r = math.max(ext.X, ext.Y, ext.Z) * 0.62
	local dir = Vector3.new(-0.45, 0.22, -1).Unit
	cam.CFrame = CFrame.lookAt(cf.Position + dir * (r / math.tan(math.rad(15)) + r * 0.3), cf.Position)
	cam.Parent = vp
	vp.CurrentCamera = cam
	return vp
end

local function rarityColor(stars: number): Color3
	local r = Config.RARITY[math.clamp(stars, 1, #Config.RARITY)]
	return r.color
end

local function starsRow(parent: GuiObject, stars: number, x: number, y: number, size: number)
	for k = 1, stars do
		iconAt(parent, "star", size, x + (k - 1) * (size - 4), y)
	end
end

local function nestCounts(s: any): (number, number)
	local SeaHud = require(script.Parent.SeaHud) :: any
	return SeaHud.nests(s)
end

---------------------------------------------------------------------------
-- UPGRADES: the four cannon upgrades and the cannon's look
---------------------------------------------------------------------------
builders.Upgrades = function(s)
	local cannon = s.cannon or {}
	local tier = Stats.cannonTier(cannon)
	local total = 0
	for _, k in Config.CANNON_UPGRADE_ORDER do
		total += cannon[k] or 0
	end
	local look = row(96, Color3.fromRGB(70, 80, 120))
	iconAt(look, "star", 64, 16, 16)
	text(look, "YOUR CANNON: " .. string.upper(Config.CANNON.tiers[tier].name), 96, 12, 560, 36, { Role = "title" })
	local nxt = Config.CANNON.tiers[tier + 1]
	if nxt then
		bar(
			look,
			(total - Config.CANNON.tiers[tier].from) / (nxt.from - Config.CANNON.tiers[tier].from),
			96,
			54,
			560,
			28,
			"NEXT LOOK: " .. string.upper(nxt.name) .. "  " .. total .. "/" .. nxt.from .. " LEVELS"
		)
	else
		text(look, "THE BEST CANNON ON THE SEA!", 96, 52, 560, 30, { TextColor3 = C.Duck })
	end

	for _, id in Config.CANNON_UPGRADE_ORDER do
		local def = Config.CANNON_UPGRADES[id]
		local lvl = cannon[id] or 0
		local price = Stats.cannonPrice(id, lvl)
		local r = row(118)
		iconAt(r, UPGRADE_ICON[id] or "star", 76, 14, 20)
		text(r, string.upper(def.name), 104, 10, 360, 34, { Role = "title" })
		text(r, def.desc, 104, 46, 400, 26, { Dark = false, TextColor3 = C.Cream })
		-- the stat now -> after
		local function stat(l: number): string
			local c = table.clone(cannon)
			c[id] = l
			if id == "Reload" then
				return string.format("%.2fs", Stats.reloadSeconds(c))
			elseif id == "NetSize" then
				return string.format("%.1f", Stats.netRadius(c))
			elseif id == "Luck" then
				return string.format("x%.1f", Stats.netLuck(c))
			end
			return string.format("x%.1f", Stats.goldenMult(c))
		end
		bar(r, lvl / def.max, 104, 80, 200, 26, "LV " .. lvl .. "/" .. def.max, C.Duck)
		text(r, if price then stat(lvl) .. "  >  " .. stat(lvl + 1) else stat(lvl), 316, 80, 200, 26, { Role = "mono" })
		if price then
			local can = s.coins >= price
			action(r, Format.abbrev(price), if can then "green" else "muted", function()
				if act("CannonUp", id, "Upgrade") then
					UI.pop(r, 1.04)
				end
			end, 190, "coin")
		else
			action(r, "MAX", "duck", function() end, 150)
		end
	end
end

---------------------------------------------------------------------------
-- RANK UP: one more sea in range
---------------------------------------------------------------------------
builders.Rank = function(s)
	local rank = s.rank or 1
	local cap = Stats.rankCap(rank)
	local block = Stats.rankBlock(rank, s.bestDepth or 0, s.coins)
	local top = row(150, Color3.fromRGB(120, 80, 210))
	iconAt(top, "crown", 90, 16, 28)
	text(top, "RANK " .. rank .. "  " .. string.upper(Stats.rankTitle(rank)), 120, 14, 560, 40, { Role = "title" })
	if block == "max" then
		text(top, "YOU REACH EVERY SEA!", 120, 64, 560, 36, { TextColor3 = C.Duck })
	else
		local newSea = Config.SEAS[Stats.rankCap(rank + 1)]
		text(top, "NEXT: RANK " .. (rank + 1) .. "  " .. string.upper(Stats.rankTitle(rank + 1)), 120, 58, 560, 32, { TextColor3 = C.Duck })
		text(top, "Your cannon reaches " .. (if newSea then newSea.name else "further") .. "  (seas 1-" .. cap .. "  >  1-" .. Stats.rankCap(rank + 1) .. ")", 120, 98, 600, 30)
		-- what it takes
		local need = row(130, T.Slate)
		local depthNeed = Stats.rankNeedDepth(rank)
		local cost = Stats.rankCost(rank)
		text(need, "BEST BATTLE DEPTH", 20, 12, 260, 30, { Role = "title" })
		bar(need, (s.bestDepth or 0) / math.max(1, depthNeed), 290, 14, 260, 28, (s.bestDepth or 0) .. " / " .. depthNeed, if (s.bestDepth or 0) >= depthNeed then C.Green else C.Coral)
		text(need, "COINS", 20, 72, 260, 30, { Role = "title" })
		bar(need, s.coins / cost, 290, 74, 260, 28, Format.abbrev(s.coins) .. " / " .. Format.abbrev(cost), if s.coins >= cost then C.Green else C.Duck)
		action(need, "RANK UP!", if block == nil then "duck" else "muted", function()
			if act("RankUp", nil, "Win") then
				UI.pop(top, 1.05)
			end
		end, 190)
	end
	-- every sea, open or locked
	section("THE SEAS")
	local g = grid(Vector2.new(196, 64), 10)
	for i, sea in Config.SEAS do
		local open = i <= cap
		local tile = UI.new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), LayoutOrder = i, Parent = g }, {
			UI.corner(8),
			UI.stroke(3),
			UI.gradient(if open then sea.color else C.Muted, 1.1, 0.8),
		})
		UI.label({ Text = i .. ". " .. string.upper(sea.name), Size = UDim2.new(1, -16, 0, 30), Position = UDim2.fromOffset(8, 6), Parent = tile })
		UI.label({
			Text = if open then "OPEN" else "RANK " .. (1 + math.ceil((i - Config.RANK.firstCap) / Config.RANK.step)),
			Role = "mono",
			Size = UDim2.new(1, -16, 0, 20),
			Position = UDim2.fromOffset(8, 38),
			Parent = tile,
		})
	end
end

---------------------------------------------------------------------------
-- QUESTS: today's three
---------------------------------------------------------------------------
builders.Quests = function(s)
	local list = s.quests and s.quests.list or {}
	if #list == 0 then
		local r = row(90, T.Slate)
		text(r, "NEW QUESTS SOON! NET A MONSTER TO START.", 20, 26, 700, 38, { Role = "title" })
		return
	end
	for i, q in list do
		local def = Config.QUESTS.kinds[q.kind]
		local r = row(112, if q.claimed then C.Muted else nil)
		iconAt(r, "trophy", 70, 14, 20)
		text(r, string.upper(string.format(if def then def.label else q.kind, q.target)), 98, 10, 520, 34, { Role = "title" })
		bar(r, q.progress / q.target, 98, 52, 300, 28, q.progress .. " / " .. q.target)
		text(r, "+" .. Format.abbrev(q.coins) .. " COINS  +" .. q.pearls .. " PEARLS", 98, 84, 420, 22, { Role = "mono" })
		if q.claimed then
			action(r, "DONE", "muted", function() end, 150)
		elseif q.progress >= q.target then
			local b = action(r, "CLAIM!", "duck", function()
				act("QuestClaim", i, "Coin")
			end, 160)
			UI.shine(b, 1.6)
		else
			-- a button that leads to the thing to do
			local go = QUEST_GO[q.kind]
			action(r, if go then go[1] else "GO!", "water", function()
				if go and go[2] then
					SeaMenus.open(go[2])
				else
					SeaMenus.close()
				end
			end, 160)
		end
	end
	local bonus = row(70, if s.quests.bonus then C.Muted else Color3.fromRGB(255, 170, 40))
	text(bonus, if s.quests.bonus then "BONUS CLAIMED! NEW QUESTS TOMORROW" else "CLAIM ALL 3 FOR +" .. Config.QUESTS.bonusPearls .. " PEARLS BONUS", 20, 16, 700, 38, { Role = "title" })
end

---------------------------------------------------------------------------
-- SELL: by star level (your team and locked monsters stay)
---------------------------------------------------------------------------
local function sellable(s: any): { [number]: { n: number, value: number } }
	local out = {}
	for k = 1, 6 do
		out[k] = { n = 0, value = 0 }
	end
	local inNest = {}
	for _, n in s.nests or {} do
		if n.kind == "mon" then
			inNest[n.uid] = true
		end
	end
	for uid, m in s.monsters or {} do
		if inNest[uid] and not m.locked and not table.find(s.team or {}, uid) then
			local e = out[math.clamp(m.stars or 1, 1, 6)]
			e.n += 1
			e.value += Stats.sellPrice(m.sp, m.lvl, m.v, s.bestDepth)
		end
	end
	return out
end

builders.Sell = function(s)
	local used, cap = nestCounts(s)
	local full = used >= cap
	local head = row(80, if full then C.Coral else T.Slate)
	iconAt(head, "heart", 56, 14, 12)
	text(head, "NESTS " .. used .. " / " .. cap, 84, 8, 300, 36, { Role = "title" })
	text(head, if full then "Your ship is full! Sell to net more monsters." else "Your team and locked monsters are never sold here.", 84, 46, 640, 26)
	section("SELL BY STARS")
	local by = sellable(s)
	for k = 1, 6 do
		local e = by[k]
		if e.n > 0 then
			local r = row(84, rarityColor(k))
			starsRow(r, k, 14, 10, 30)
			text(r, string.upper(Config.RARITY[k].name) .. "  x" .. e.n, 14, 44, 360, 32, { Role = "title" })
			local b: TextButton
			b = action(r, "SELL ALL " .. Format.abbrev(e.value), "coral", function()
				if confirm("stars" .. k, b) then
					act("SellStars", k, "Coin")
				end
			end, 260, "coin")
		end
	end
	local r = row(70, T.Slate)
	text(r, "Sell one at a time in MY MONSTERS", 20, 18, 460, 34)
	action(r, "MY MONSTERS", "water", function()
		SeaMenus.open("Monsters")
	end, 210)
end

---------------------------------------------------------------------------
-- MY MONSTERS: team, lock, sell one
---------------------------------------------------------------------------
builders.Monsters = function(s)
	local used, cap = nestCounts(s)
	local team = s.team or {}
	local head = row(70, T.Slate)
	text(head, "TEAM " .. #team .. " / " .. (s.teamSlots or 1) .. "     NESTS " .. used .. " / " .. cap, 20, 16, 600, 38, { Role = "title" })
	local inNest = {}
	for _, n in s.nests or {} do
		if n.kind == "mon" then
			inNest[n.uid] = true
		end
	end
	local list = {}
	for uid, m in s.monsters or {} do
		table.insert(list, { uid = uid, m = m, power = Stats.power(m.sp, m.lvl, m.stars, m.v, m.x6, s), team = table.find(team, uid) ~= nil })
	end
	table.sort(list, function(a, b)
		if a.team ~= b.team then
			return a.team
		end
		return a.power > b.power
	end)
	if #list == 0 then
		local r = row(80, T.Slate)
		text(r, "NO MONSTERS YET! MAN YOUR NET CANNON.", 20, 20, 700, 40, { Role = "title" })
		return
	end
	local g = grid(Vector2.new(196, 262), 12)
	for i, e in list do
		local m = e.m
		local card = UI.new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), LayoutOrder = i, Parent = g }, {
			UI.corner(8),
			UI.stroke(if e.team then 5 else 3, if e.team then C.Duck else C.Ink),
			UI.gradient(rarityColor(m.stars or 1), 1.3, 0.7),
		})
		UI.rays(card, 3, 8, UDim2.fromOffset(98, 70), 110)
		portrait(card, m.sp, 120, 38, 8, m.v)
		starsRow(card, m.stars or 1, 8, 6, 24)
		local name = (Config.MONSTERS[m.sp] and Config.MONSTERS[m.sp].name or m.sp)
		UI.label({ Text = string.upper(name), Role = "title", Size = UDim2.new(1, -12, 0, 26), Position = UDim2.fromOffset(6, 128), ZIndex = 5, Parent = card })
		local tags = "LV " .. m.lvl .. (if m.v then "  " .. string.upper(m.v) else "") .. (if m.locked then "  LOCKED" else "")
		UI.label({ Text = tags, Role = "mono", Size = UDim2.new(1, -12, 0, 20), Position = UDim2.fromOffset(6, 154), ZIndex = 5, Parent = card })
		UI.label({ Text = "POWER " .. Format.abbrev(e.power), Role = "mono", TextColor3 = C.Duck, Size = UDim2.new(1, -12, 0, 20), Position = UDim2.fromOffset(6, 174), ZIndex = 5, Parent = card })
		local uid = e.uid
		local function small(label: string, variant: string, x: number, w: number, fn: (TextButton) -> ()): TextButton
			local b: TextButton
			b = UI.button({
				Text = label,
				Variant = variant,
				Role = "title",
				Size = UDim2.fromOffset(w, 44),
				Position = UDim2.fromOffset(x, 206),
				ZIndex = 6,
				Parent = card,
				OnClick = function()
					Sound.play("Click")
					fn(b)
				end,
			})
			return b
		end
		small(if e.team then "TEAM" else "+TEAM", if e.team then "duck" else "water", 6, 72, function()
			local newTeam = table.clone(team)
			local at = table.find(newTeam, uid)
			if at then
				table.remove(newTeam, at)
			elseif #newTeam >= (s.teamSlots or 1) then
				fail("Your team is full: take one out first")
				return
			else
				table.insert(newTeam, uid)
			end
			act("Team", newTeam, "Place")
		end)
		small(if m.locked then "UNLOCK" else "LOCK", "ink", 80, 52, function()
			act("Lock", uid, "Click")
		end)
		if inNest[uid] and not m.locked and not e.team then
			small("SELL", "coral", 134, 56, function(b)
				if confirm("sell" .. uid, b) then
					act("Sell", uid, "Coin")
				end
			end)
		end
	end
end

---------------------------------------------------------------------------
-- INDEX: every species, black until you find it
---------------------------------------------------------------------------
builders.Index = function(s)
	local found, total = 0, 0
	for _, sp in Config.MONSTER_ORDER do
		total += 1
		if s.index and s.index[sp] then
			found += 1
		end
	end
	local head = row(76, T.Slate)
	text(head, "FOUND " .. found .. " / " .. total, 20, 8, 400, 36, { Role = "title" })
	bar(head, found / total, 20, 46, 600, 20)
	local g = grid(Vector2.new(134, 168), 10)
	for i, sp in Config.MONSTER_ORDER do
		local def = Config.MONSTERS[sp]
		local known = s.index and s.index[sp]
		local tile = UI.new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), LayoutOrder = i, Parent = g }, {
			UI.corner(8),
			UI.stroke(3),
			UI.gradient(if known then rarityColor(def.stars or 1) else T.PaneDark, 1.25, 0.75),
		})
		portrait(tile, sp, 110, 12, 6, nil, not known)
		UI.label({ Text = if known then string.upper(def.name) else "???", Role = "title", Size = UDim2.new(1, -10, 0, 24), Position = UDim2.fromOffset(5, 116), ZIndex = 5, Parent = tile })
		UI.label({
			Text = string.upper(Config.RARITY[math.clamp(def.stars or 1, 1, 6)].name),
			Role = "mono",
			TextColor3 = C.OnDarkSoft,
			Size = UDim2.new(1, -10, 0, 18),
			Position = UDim2.fromOffset(5, 142),
			ZIndex = 5,
			Parent = tile,
		})
	end
end

---------------------------------------------------------------------------
-- STORE
---------------------------------------------------------------------------
local function buy(kind: string, name: string)
	local info = if kind == "Pass" then Config.GAMEPASSES[name] else Config.PRODUCTS[name]
	if not info then
		return
	end
	if info.id == 0 then
		if RunService:IsStudio() then
			local sim = ReplicatedStorage:WaitForChild("Remotes"):FindFirstChild("SimulatePurchase") :: RemoteFunction?
			if sim then
				sim:InvokeServer(kind, name)
			end
		else
			Hud.toast("Coming soon!", C.Water)
		end
		return
	end
	Remotes.event("Track"):FireServer("prompt", name)
	if kind == "Pass" then
		MarketplaceService:PromptGamePassPurchase(player, info.id)
	else
		MarketplaceService:PromptProductPurchase(player, info.id)
	end
end

local SHORT = {
	StarterPack = "A Lv3 monster, coins and pearls",
	CoinsSmall = "A chest of coins",
	CoinsBig = "A whole ship of coins",
	PearlDragonPack = "The Legendary Pearl Dragon",
	VIP = "+25% coins and a gold name",
	DoubleCoins = "Double coins from battles",
	DoubleLuck = "Double luck forever",
	FastBattle = "Unlocks x2 battle speed",
}

local function shopCard(parent: GuiObject, kind: string, name: string, i: number, s: any)
	local info = if kind == "Pass" then Config.GAMEPASSES[name] else Config.PRODUCTS[name]
	if not info then
		return
	end
	local owned = kind == "Pass" and State.hasPass(name)
	local card = UI.new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), LayoutOrder = i, Parent = parent }, {
		UI.corner(8),
		UI.stroke(4),
		UI.gradient(T.Cards[(i - 1) % #T.Cards + 1], 1.4, 0.72),
	})
	UI.label({ Text = string.upper(info.name), Role = "title", Size = UDim2.new(1, -14, 0, 30), Position = UDim2.fromOffset(7, 8), ZIndex = 5, Parent = card })
	UI.rays(card, 3, 8, UDim2.fromOffset(95, 94), 120)
	local img =
		UI.new("ImageLabel", { BackgroundTransparency = 1, Image = Config.STORE_ICONS[name] or "", Size = UDim2.fromOffset(100, 100), Position = UDim2.fromOffset(45, 44), ZIndex = 4, Parent = card })
	UI.idle(img, { bob = 3, rot = 3, speed = 1, phase = i })
	local strip = UI.new(
		"Frame",
		{ BackgroundColor3 = T.CardStrip, BackgroundTransparency = 0.2, Size = UDim2.new(1, -16, 0, 46), Position = UDim2.fromOffset(8, 150), ZIndex = 4, Parent = card },
		{ UI.corner(10) }
	)
	local line = SHORT[name] or info.desc
	if Config.COIN_PACK_MINUTES[name] then
		line = "+" .. Format.abbrev(Stats.coinPack(name, s.bestDepth or 0)) .. " COINS"
	end
	UI.label({ Text = line, Size = UDim2.new(1, -12, 1, -10), Position = UDim2.fromOffset(6, 5), ZIndex = 5, Parent = strip })
	UI.button({
		Text = if owned then "OWNED" else "R$ " .. info.price,
		Variant = if owned then "muted" else "green",
		Role = "mono",
		Size = UDim2.new(1, -24, 0, 50),
		Position = UDim2.new(0, 12, 1, -60),
		ZIndex = 5,
		Parent = card,
		OnClick = function()
			Sound.play("Click")
			if not owned then
				buy(kind, name)
			end
		end,
	})
end

builders.Shop = function(s)
	if not s.starterBought then
		section("STARTER PACK")
		local g = grid(Vector2.new(190, 270), 18)
		shopCard(g, "Product", "StarterPack", 1, s)
	end
	section("COINS")
	local g1 = grid(Vector2.new(190, 270), 18)
	for i, n in { "CoinsSmall", "CoinsBig", "PearlDragonPack" } do
		shopCard(g1, "Product", n, i + 1, s)
	end
	section("GAME PASSES")
	local g2 = grid(Vector2.new(190, 270), 18)
	for i, n in { "VIP", "DoubleCoins", "DoubleLuck", "FastBattle" } do
		shopCard(g2, "Pass", n, i + 4, s)
	end
end

---------------------------------------------------------------------------
-- SETTINGS: volumes and codes
---------------------------------------------------------------------------
builders.Settings = function(_s)
	for _, kind in { "music", "sfx" } do
		local r = row(84, T.Slate)
		text(r, if kind == "music" then "MUSIC" else "SOUND EFFECTS", 20, 22, 300, 40, { Role = "title" })
		local pct = text(
			r,
			math.floor(Sound.getVolume(kind) * 100 + 0.5) .. "%",
			0,
			0,
			100,
			36,
			{ Role = "mono", TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -96, 0.5, 0) }
		)
		local function set(d: number)
			local v = math.clamp(math.floor(Sound.getVolume(kind) * 10 + 0.5) / 10 + d, 0, 1)
			Sound.setVolume(kind, v)
			pct.Text = math.floor(v * 100 + 0.5) .. "%"
			State.action("Volume", { music = Sound.getVolume("music"), sfx = Sound.getVolume("sfx") })
		end
		UI.button({
			Text = "-",
			Variant = "ink",
			Role = "title",
			Size = UDim2.fromOffset(60, 56),
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -210, 0.5, 0),
			Parent = r,
			OnClick = function()
				Sound.play("Click")
				set(-0.1)
			end,
		})
		UI.button({
			Text = "+",
			Variant = "green",
			Role = "title",
			Size = UDim2.fromOffset(60, 56),
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -16, 0.5, 0),
			Parent = r,
			OnClick = function()
				Sound.play("Click")
				set(0.1)
			end,
		})
	end
	section("CODES")
	local r = row(84, T.Slate)
	local box = UI.new("TextBox", {
		PlaceholderText = "ENTER CODE",
		Text = "",
		FontFace = UI.Title,
		TextScaled = true,
		TextColor3 = C.Ink,
		BackgroundColor3 = Color3.new(1, 1, 1),
		ClearTextOnFocus = false,
		Size = UDim2.new(1, -240, 0, 52),
		Position = UDim2.fromOffset(16, 16),
		ZIndex = 4,
		Parent = r,
	}, { UI.corner(8), UI.stroke(3), UI.padding(8) })
	action(r, "REDEEM", "green", function()
		if act("Code", box.Text, "Coin") then
			box.Text = ""
		end
	end, 190)
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
-- what each page shows; it rebuilds only when this changes
local function signature(name: string, s: any): string
	local pick: any = { name = name, coins = s.coins }
	if name == "Upgrades" then
		pick.c = s.cannon
	elseif name == "Rank" then
		pick.r, pick.d = s.rank, s.bestDepth
	elseif name == "Quests" then
		pick.q = s.quests
	elseif name == "Sell" or name == "Monsters" then
		pick.m, pick.n, pick.t, pick.ts = s.monsters, s.nests, s.team, s.teamSlots
	elseif name == "Index" then
		pick = { name = name, i = s.index }
	elseif name == "Shop" then
		pick.p, pick.sb = s.passes, s.starterBought
	elseif name == "Settings" then
		pick = { name = name }
	end
	local ok, enc = pcall(HttpService.JSONEncode, HttpService, pick)
	return if ok then enc else tostring(os.clock())
end

local function build(name: string, keepScroll: boolean)
	local s = State.snapshot
	if not s then
		return
	end
	local scroll = content.CanvasPosition
	for _, ch in content:GetChildren() do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end
	order = 0
	local ok, err = pcall(builders[name], s)
	if not ok then
		warn("[SeaMenus]", name, err)
	end
	lastSig = signature(name, s)
	if keepScroll then
		content.CanvasPosition = scroll
	else
		content.CanvasPosition = Vector2.zero
	end
end

local controls: any = nil
local function lockWorld(on: boolean)
	if not controls then
		local ok, pm = pcall(function()
			-- (no wait: a game with its own control scripts has no PlayerModule, and then nothing is locked)
			local ps = player:FindFirstChild("PlayerScripts")
			local pm = ps and ps:FindFirstChild("PlayerModule")
			return if pm then require(pm :: ModuleScript) :: any else nil
		end)
		if ok and pm then
			controls = pm:GetControls()
		end
	end
	if controls then
		if on then
			controls:Disable()
		else
			controls:Enable()
		end
	end
end

function SeaMenus.close()
	if not current then
		return
	end
	current = nil
	lockWorld(false)
	GuiService.SelectedObject = nil
	UI.pulseClose(modal, function()
		modal.Visible = false
	end)
	Platform.menuChanged(false)
end

function SeaMenus.open(name: string)
	if not builders[name] then
		return
	end
	if current == name then
		SeaMenus.close()
		return
	end
	local fresh = current == nil
	current = name
	Remotes.event("Track"):FireServer("vendor", name)
	Sound.play("Click", 0.7, 1.1)
	local t = TITLES[name]
	titleLbl.Text = t[1]
	for _, ch in iconHolder:GetChildren() do
		ch:Destroy()
	end
	local ic = Icons.make(t[2], 78)
	ic.AnchorPoint = Vector2.new(0.5, 0.5)
	ic.Position = UDim2.fromScale(0.5, 0.5)
	ic.ZIndex = 9
	ic.Parent = iconHolder
	UI.idle(ic, { bob = 3, rot = 5, speed = 1 })
	build(name, false)
	modal.Visible = true
	if fresh then
		UI.pulseOpen(modal)
		lockWorld(true)
		Platform.menuChanged(true)
	end
end

function SeaMenus.refresh()
	if not current or not State.snapshot then
		return
	end
	-- never under a typing finger
	local focused = game:GetService("UserInputService"):GetFocusedTextBox()
	if focused and focused:IsDescendantOf(modal) then
		return
	end
	if signature(current, State.snapshot) ~= lastSig then
		build(current, true)
	end
end

local function layout()
	local cam = workspace.CurrentCamera
	local scale = gui:FindFirstChildOfClass("UIScale")
	local s = if scale then scale.Scale else 1
	local vw, vh = cam.ViewportSize.X / s, cam.ViewportSize.Y / s
	modal.Size = UDim2.fromOffset(math.max(700, math.min(920, vw - 24)), math.max(300, math.min(540, vh - 70)))
end

function SeaMenus.init()
	gui = UI.new("ScreenGui", {
		Name = "SeaMenus",
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 20,
		Parent = player:WaitForChild("PlayerGui"),
	})
	local scale = UI.new("UIScale", { Parent = gui })
	Platform.bindScale(gui, scale)
	modal = UI.panel({
		Name = "Modal",
		Color = T.MenuBody,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.54),
		Size = UDim2.fromOffset(920, 520),
		Visible = false,
		ZIndex = 30,
		Parent = gui,
	})
	local _bar
	_bar, titleLbl, iconHolder = UI.titleBar(modal, "", 36, T.MenuTitle)
	UI.closeButton(modal, function()
		SeaMenus.close()
	end, 40)
	Glyphs.attach(modal, Enum.KeyCode.ButtonB, { Position = UDim2.new(0.5, -40, 1, 34), Caption = "CLOSE" })
	content = UI.new("ScrollingFrame", {
		Name = "Content",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(12, 50),
		Size = UDim2.new(1, -24, 1, -64),
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = C.Cream,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ZIndex = 31,
		Parent = modal,
	}, {
		UI.new("UIListLayout", { Padding = UDim.new(0, 16), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }),
		UI.new("UIPadding", { PaddingTop = UDim.new(0, 12), PaddingBottom = UDim.new(0, 18), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 12) }),
	})
	layout()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)
	State.Changed:Connect(SeaMenus.refresh)
	-- the island vendors
	ProximityPromptService.PromptTriggered:Connect(function(pp: ProximityPrompt, who: Player)
		if who == player and pp.Name == "VendorPrompt" then
			local menu = pp:GetAttribute("Menu")
			if typeof(menu) == "string" then
				SeaMenus.open(menu)
			end
		end
	end)
	-- Studio test hook: set the player's "DevMenu" attribute to a page name to open it
	if RunService:IsStudio() then
		player:GetAttributeChangedSignal("DevMenu"):Connect(function()
			local name = player:GetAttribute("DevMenu")
			if typeof(name) == "string" and name ~= "" then
				if current ~= name then
					SeaMenus.open(name)
				end
			else
				SeaMenus.close()
			end
		end)
	end
	-- B / Escape-like close on a pad
	game:GetService("UserInputService").InputBegan:Connect(function(input, processed)
		if current and input.KeyCode == Enum.KeyCode.ButtonB then
			SeaMenus.close()
		elseif current and not processed and input.KeyCode == Enum.KeyCode.Backspace then
			SeaMenus.close()
		end
	end)
end

return SeaMenus
