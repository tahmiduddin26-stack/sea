--!strict
-- "Upgrade your ship!" pop-up: the moment you can buy the next ship stage (Config.SHIP_STAGES: the depth
-- and fuses are done and you have the coins), a card offers it. Later hides it for 10 minutes. The server
-- does the buying (ShopService "ShipUpgrade", the same as the Upgrade board at the quarterdeck stairs).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Stats = require(Shared.Stats)

local UI = require(script.Parent.UI)
local State = require(script.Parent.State)
local Hud = require(script.Parent.Hud)
local Menus = require(script.Parent.Menus)

local ShipUpgrade = {}

local C = UI.Colors
local player = Players.LocalPlayer

function ShipUpgrade.init(screen: ScreenGui)
	local card: Frame
	local body: Frame
	card, body = UI.window({ Title = "Upgrade Your Ship!", Accent = C.Gold, Size = UDim2.fromOffset(440, 300), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 30 }, function()
		card.Visible = false
	end)
	card.Visible = false
	card.Parent = screen
	-- no way to close it: the only button is Upgrade (remove the window's round X)
	for _, c in card:GetChildren() do
		if c:IsA("Frame") and c.Size == UDim2.fromOffset(54, 54) then
			c:Destroy()
		end
	end

	local nameLbl = UI.label({ Text = "", TextColor3 = C.Ink, Stroke = 0, MaxText = 28, Size = UDim2.new(1, -20, 0, 34), Position = UDim2.fromOffset(10, 6), Parent = body })
	local perkLbl = UI.label({ Text = "", TextColor3 = C.Gold, MaxText = 20, Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(10, 46), Parent = body })
	UI.label({ Text = "A bigger, grander ship everyone in the harbour can see!", TextColor3 = C.Ink, Stroke = 0, MaxText = 17, Size = UDim2.new(1, -20, 0, 24), Position = UDim2.fromOffset(10, 84), Parent = body })
	local buy = UI.button({ Text = "", Color = C.Kelp, Size = UDim2.new(1, -20, 0, 54), Position = UDim2.new(0, 10, 1, -64), Parent = body }, function()
		local ok = State.action("ShipUpgrade")
		if ok then
			card.Visible = false
		else
			Hud.toast("Couldn't upgrade right now", C.Coral)
		end
	end)

	-- standing on your own ship (inside its footprint, at deck height)?
	local function onMyShip(): boolean
		local ship = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Ship" .. tostring(player:GetAttribute("Ship")))
		local cf = ship and ship:GetAttribute("ShipCf") :: CFrame?
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not cf or not root then
			return false
		end
		local p = cf:PointToObjectSpace(root.Position)
		return math.abs(p.X) < 52 and p.Z > -90 and p.Z < 105 and p.Y > 4 and p.Y < 45
	end
	-- It cannot be closed: it shows whenever you can upgrade while you are on your ship (and goes away
	-- while you are off it or busy), and Upgrade is the only button.
	task.spawn(function()
		while true do
			task.wait(0.5)
			local snap = State.snapshot
			if snap and snap.tutorial >= Config.TUTORIAL_DONE then
				local stage = (snap.shipStage or 1) + 1
				local s = Config.SHIP_STAGES[stage]
				local price = Stats.shipStagePrice(stage)
				local ready = s ~= nil and Stats.shipStageBlock(stage, snap.bestDepth or 0, snap.totalFuses or 0) == nil and (snap.coins or 0) >= price
				local free = not Hud.inBattle and not Hud.fuseOpen and not State.cinematic and not State.revealing and not Menus.isOpen() and not player:GetAttribute("InLighthouse") and not player:GetAttribute("InCaveDive")
				local show = ready and free and onMyShip()
				if not show then
					card.Visible = false
				elseif not card.Visible then
					nameLbl.Text = "Your ship can become a " .. s.name .. "!"
					perkLbl.Text = s.perk
					UI.setText(buy, if price <= 0 then "Upgrade · FREE!" else "Upgrade · " .. Format.abbrev(price))
					card.Visible = true
					UI.pop(card, 0.7)
				end
			end
		end
	end)
end

return ShipUpgrade
