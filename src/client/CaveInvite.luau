--!strict
-- Cave Rush was easy to miss (it's only in the missions). Until you have visited it, a card invites you
-- once a session, two minutes in: "Take me there!" flies you to the harbour beside the cave and arrows
-- lead you to its entrance.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local UI = require(script.Parent.UI)
local State = require(script.Parent.State)
local Hud = require(script.Parent.Hud)
local Menus = require(script.Parent.Menus)
local Guide = require(script.Parent.Guide)
local Travel = require(script.Parent.Travel)

local CaveInvite = {}

local C = UI.Colors
local player = Players.LocalPlayer
local AFTER = 120 -- seconds into a session

local function entrance(): BasePart?
	local world = workspace:FindFirstChild("World")
	local cave = world and world:FindFirstChild("CaveDiveEntrance", true)
	return cave and cave:FindFirstChild("Anchor") :: BasePart?
end

function CaveInvite.init(screen: ScreenGui)
	local card: Frame
	local body: Frame
	card, body = UI.window({ Title = "NEW: Cave Rush!", Accent = Color3.fromRGB(40, 190, 190), Size = UDim2.fromOffset(440, 290), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 30 }, function()
		card.Visible = false
	end)
	card.Visible = false
	card.Parent = screen
	UI.label({ Text = "Swim through an underwater cave!", TextColor3 = C.Ink, Stroke = 0, MaxText = 26, Size = UDim2.new(1, -20, 0, 32), Position = UDim2.fromOffset(10, 8), Parent = body })
	UI.label({ Text = "Dodge the rocks, grab gems and WIN A RARE EGG", TextColor3 = C.Gold, MaxText = 20, Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(10, 46), Parent = body })
	UI.label({ Text = "It's in the harbour town, under the glowing beacon.", TextColor3 = C.Ink, Stroke = 0, MaxText = 17, Size = UDim2.new(1, -20, 0, 24), Position = UDim2.fromOffset(10, 82), Parent = body })

	-- arrows to the cave until you get there (or a minute passes)
	local function guideThere()
		local untilAt = os.clock() + 60
		Guide.helper = {
			text = function()
				return "Follow the arrows to <CAVE RUSH>!"
			end,
			world = function()
				return entrance()
			end,
			gui = function()
				return nil
			end,
		}
		task.spawn(function()
			while Guide.helper and os.clock() < untilAt do
				task.wait(0.5)
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				local e = entrance()
				local snap = State.snapshot
				if (root and e and (root.Position - e.Position).Magnitude < 16) or (snap and snap.caveVisited) or player:GetAttribute("InCaveDive") then
					break
				end
			end
			Guide.helper = nil
		end)
	end

	UI.button({ Text = "Take me there!", Color = C.Kelp, Size = UDim2.new(1, -20, 0, 56), Position = UDim2.new(0, 10, 1, -66), Parent = body }, function()
		card.Visible = false
		local e = entrance()
		if e then
			-- land on the grass a few studs in front of the cave (toward the island centre), then arrows
			local toCentre = (Vector3.new(0, e.Position.Y, 0) - e.Position)
			local spot = e.Position + (if toCentre.Magnitude > 1 then toCentre.Unit * 14 else Vector3.zero) + Vector3.new(0, 3, 0)
			Travel.fly(spot)
		end
		guideThere()
	end)

	local offered = false
	task.spawn(function()
		while not offered do
			task.wait(2)
			local snap = State.snapshot
			if snap and snap.tutorial >= Config.TUTORIAL_DONE and not snap.caveVisited then
				local played = State.now() - (snap.sessionStart or State.now())
				local free = not Hud.inBattle and not Hud.fuseOpen and not State.cinematic and not State.revealing and not Menus.isOpen() and not player:GetAttribute("InLighthouse") and not player:GetAttribute("InCaveDive")
				if played >= AFTER and free then
					offered = true
					card.Visible = true
					UI.pop(card, 0.7)
				end
			elseif snap and snap.caveVisited then
				offered = true -- (already found it: never ask)
			end
		end
	end)
end

return CaveInvite
