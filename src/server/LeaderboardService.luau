--!strict
-- Global leaderboards: each board's stat goes into its own OrderedDataStore and the top 10 are
-- drawn on a board on the island. "Deepest Divers" (best depth) always; in the redo world also
-- "Top Catchers" (monsters netted). Falls back to this server's players when DataStores are
-- unavailable (Studio without API access).

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)
local Format = require(ReplicatedStorage:WaitForChild("Shared").Format)

local DataService = require(script.Parent.DataService)
local WorldBuilder = require(script.Parent.WorldBuilder)

local LeaderboardService = {}

local REFRESH = 60

type Board = {
	title: string,
	storeName: string,
	face: () -> BasePart?,
	value: (data: any) -> number,
	show: (n: number) -> string,
	store: OrderedDataStore?,
	rows: { { { name: TextLabel, value: TextLabel } } },
}

local BOARDS: { Board } = {
	{
		title = "DEEPEST DIVERS",
		storeName = "_BestDepth",
		face = function()
			return WorldBuilder.leaderboardFace
		end,
		value = function(data)
			return math.max(data.bestDepth or 0, data.peakDepth or 0)
		end,
		show = function(n)
			return "Depth " .. n
		end,
		rows = {},
	},
	{
		title = "TOP CATCHERS",
		storeName = "_Catches",
		face = function()
			return WorldBuilder.catchesFace
		end,
		value = function(data)
			return data.totalCatches or 0
		end,
		show = function(n)
			return Format.abbrev(n) .. " caught"
		end,
		rows = {},
	},
}

local nameCache: { [number]: string } = {}

-- the redo's boards are deep sea blue; the old harbour board is timber
local THEME = if Config.REDO.world
	then { ink = Color3.fromRGB(12, 24, 44), back = Color3.fromRGB(18, 40, 70), header = Color3.fromRGB(0, 172, 196), rowA = Color3.fromRGB(30, 62, 102), rowB = Color3.fromRGB(24, 52, 90) }
	else { ink = Color3.fromRGB(46, 28, 18), back = Color3.fromRGB(34, 22, 14), header = Color3.fromRGB(150, 98, 56), rowA = Color3.fromRGB(86, 58, 38), rowB = Color3.fromRGB(70, 46, 30) }

local function buildBoard(board: Board)
	local face = board.face()
	if not face then
		return
	end
	-- the same board is drawn on both faces, so it reads from either side
	for _, side in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = side
		gui.CanvasSize = Vector2.new(560, 560)
		gui.LightInfluence = 0
		gui.Parent = face
		-- one clean row per player: rank | name (cut with ... if long) | value, so nothing overlaps
		local function text(parent: Instance, str: string, x: number, w: number, color: Color3, align: Enum.TextXAlignment, size: number): TextLabel
			local t = Instance.new("TextLabel")
			t.BackgroundTransparency = 1
			t.Position = UDim2.new(0, x, 0, 0)
			t.Size = UDim2.new(0, w, 1, 0)
			t.Font = Enum.Font.FredokaOne
			t.TextSize = size
			t.TextScaled = false
			t.TextTruncate = Enum.TextTruncate.AtEnd
			t.Text = str
			t.TextColor3 = color
			t.TextXAlignment = align
			t.Parent = parent
			local st = Instance.new("UIStroke")
			st.Thickness = 2
			st.Color = THEME.ink
			st.Parent = t
			return t
		end
		local back = Instance.new("Frame")
		back.Size = UDim2.fromScale(1, 1)
		back.BackgroundColor3 = THEME.back
		back.BorderSizePixel = 0
		back.Parent = gui
		local header = Instance.new("Frame")
		header.Size = UDim2.new(1, -24, 0, 64)
		header.Position = UDim2.fromOffset(12, 10)
		header.BackgroundColor3 = THEME.header
		header.BorderSizePixel = 0
		header.Parent = back
		local hc = Instance.new("UICorner")
		hc.CornerRadius = UDim.new(0, 14)
		hc.Parent = header
		local hs = Instance.new("UIStroke")
		hs.Thickness = 4
		hs.Color = THEME.ink
		hs.Parent = header
		text(header, board.title, 0, 536, Color3.fromRGB(255, 215, 60), Enum.TextXAlignment.Center, 40)
		for i = 1, 10 do
			local col = if i == 1 then Color3.fromRGB(255, 215, 60) elseif i == 2 then Color3.fromRGB(220, 230, 245) elseif i == 3 then Color3.fromRGB(240, 160, 90) else Color3.fromRGB(255, 255, 255)
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -24, 0, 42)
			row.Position = UDim2.fromOffset(12, 84 + (i - 1) * 46)
			row.BackgroundColor3 = if i % 2 == 0 then THEME.rowB else THEME.rowA
			row.BorderSizePixel = 0
			row.Parent = back
			local rc = Instance.new("UICorner")
			rc.CornerRadius = UDim.new(0, 8)
			rc.Parent = row
			text(row, tostring(i), 8, 44, col, Enum.TextXAlignment.Center, 28)
			local nameL = text(row, "", 58, 300, col, Enum.TextXAlignment.Left, 28)
			local valueL = text(row, "", 362, 164, col, Enum.TextXAlignment.Right, 26)
			board.rows[i] = board.rows[i] or {}
			table.insert(board.rows[i], { name = nameL, value = valueL })
		end
	end
end

local function nameOf(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	local n = if ok and name then name else ("Player " .. userId)
	nameCache[userId] = n
	return n
end

local function draw(board: Board, entries: { { id: number, value: number } })
	for i = 1, 10 do
		local e = entries[i]
		for _, l in board.rows[i] or {} do
			l.name.Text = if e then nameOf(e.id) else "---"
			l.value.Text = if e then board.show(e.value) else ""
		end
	end
end

local function refresh(board: Board)
	local store = board.store
	-- push everyone here first
	if store then
		for _, p in Players:GetPlayers() do
			local data = DataService.get(p)
			local v = if data then board.value(data) else 0
			if data and v > 0 and DataService.canSave(p) then
				pcall(function()
					store:SetAsync(tostring(p.UserId), v)
				end)
			end
		end
	end
	local entries = {}
	local ok = false
	if store then
		ok = pcall(function()
			local page = store:GetSortedAsync(false, 10):GetCurrentPage()
			for _, item in page do
				table.insert(entries, { id = tonumber(item.key) :: number, value = item.value })
			end
		end)
	end
	if not ok or #entries == 0 then
		-- this server only
		entries = {}
		for _, p in Players:GetPlayers() do
			local data = DataService.get(p)
			if data then
				nameCache[p.UserId] = p.DisplayName
				table.insert(entries, { id = p.UserId, value = board.value(data) })
			end
		end
		table.sort(entries, function(a, b)
			return a.value > b.value
		end)
	end
	draw(board, entries)
end

function LeaderboardService.init()
	for _, board in BOARDS do
		if board.face() then
			pcall(function()
				board.store = DataStoreService:GetOrderedDataStore(Config.DATASTORE_NAME .. board.storeName)
			end)
			buildBoard(board)
		end
	end
	task.spawn(function()
		task.wait(5)
		while true do
			for _, board in BOARDS do
				if board.face() then
					refresh(board)
				end
			end
			task.wait(REFRESH)
		end
	end)
end

return LeaderboardService
