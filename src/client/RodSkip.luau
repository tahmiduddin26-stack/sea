--!strict
-- Pay coins to shorten a rod's cooldown: stand next to your Deep or Abyss Rod while it cools down and a
-- "Skip 1 min" button shows with its price. Each press takes a minute off (the server charges and checks).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Stats = require(Shared.Stats)

local UI = require(script.Parent.UI)
local State = require(script.Parent.State)
local Hud = require(script.Parent.Hud)

local RodSkip = {}

local C = UI.Colors
local player = Players.LocalPlayer
local NEAR = 22 -- studs from the rod's station

function RodSkip.init(screen: ScreenGui)
	local kind: string? = nil
	local btn: TextButton
	btn = UI.button({ Text = "", Color = Color3.fromRGB(255, 180, 60), Size = UDim2.fromOffset(250, 56), Position = UDim2.new(0.5, 0, 1, -170), AnchorPoint = Vector2.new(0.5, 1), Visible = false, ZIndex = 20, Parent = screen }, function()
		if kind then
			local ok, msg = State.action("SkipRod", kind)
			if msg then
				Hud.toast(msg, if ok then C.Kelp else C.Coral)
			end
		end
	end)
	local lbl = UI.label({ Text = "", MaxText = 20, Size = UDim2.new(1, -16, 0, 26), Position = UDim2.fromOffset(8, 4), ZIndex = 21, Parent = btn })
	local sub = UI.label({ Text = "", Stroke = 0, TextColor3 = C.Ink, MaxText = 15, Size = UDim2.new(1, -16, 0, 18), Position = UDim2.fromOffset(8, 32), ZIndex = 21, Parent = btn })

	task.spawn(function()
		while true do
			task.wait(0.4)
			local snap = State.snapshot
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local shipIdx = player:GetAttribute("Ship")
			local ship = shipIdx and workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Ship" .. tostring(shipIdx))
			local found: string? = nil
			local left = 0
			if snap and root and ship and not Hud.inBattle and not State.cinematic and not State.hasPass("NoRodTimer") then
				local now = State.now()
				for _, k in { "deep", "abyss" } do
					local station = ship:FindFirstChild(if k == "deep" then "DeepWinch" else "AbyssWinch", true) :: BasePart?
					local unlockAt = player:GetAttribute(if k == "deep" then "DeepUnlockAt" else "AbyssUnlockAt") :: number? or 0
					local readyAt = player:GetAttribute(if k == "deep" then "DeepReadyAt" else "AbyssReadyAt") :: number? or 0
					local open = now >= unlockAt and (k == "deep" or player:GetAttribute("AbyssFloor") == true)
					if station and open and readyAt > now and (station.Position - root.Position).Magnitude < NEAR then
						found, left = k, readyAt - now
						break
					end
				end
			end
			kind = found
			btn.Visible = found ~= nil
			if found and snap then
				local cut = math.min(Config.ROD_SKIP.seconds, left)
				local price = math.max(1, math.ceil(Stats.rodSkipPrice(snap.bestDepth or 0) * cut / Config.ROD_SKIP.seconds))
				lbl.Text = "Skip " .. math.floor(cut / 60 + 0.5) .. " min"
				sub.Text = Format.abbrev(price) .. " coins · " .. Format.time(left) .. " left"
			end
		end
	end)
end

return RodSkip
