--!strict
-- The daily "Invite a friend" task: five minutes into a session (tutorial long done) a pop-up offers
-- x2 coins and x2 luck for ten minutes if you send an invite. It shows once per session, and only
-- while the daily reward is still unclaimed. The server pays when the invite prompt closes with at
-- least one friend invited (ExtrasService.inviteSent, also reachable from the Gift Chest button).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local UI = require(script.Parent.UI)
local State = require(script.Parent.State)
local Hud = require(script.Parent.Hud)
local Menus = require(script.Parent.Menus)

local InviteTask = {}

local C = UI.Colors
local player = Players.LocalPlayer

function InviteTask.init(screen: ScreenGui)
	local T = Config.INVITE_TASK
	local mins = T.boostSeconds // 60

	-- tell the server whenever an invite actually went out (it ignores repeats the same day)
	pcall(function()
		SocialService.GameInvitePromptClosed:Connect(function(_who: any, recipients: { number }?)
			if recipients and #recipients > 0 then
				State.action("InviteSent", #recipients)
			end
		end)
	end)

	local card: Frame
	local body: Frame
	card, body = UI.window({ Title = "Daily Task", Accent = Color3.fromRGB(255, 140, 60), Size = UDim2.fromOffset(420, 300), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 30 }, function()
		card.Visible = false
	end)
	card.Visible = false
	card.Parent = screen

	UI.label({ Text = "Invite a friend!", TextColor3 = C.Ink, Stroke = 0, MaxText = 30, Size = UDim2.new(1, -20, 0, 36), Position = UDim2.fromOffset(10, 6), Parent = body })
	UI.label({ Text = "Get x" .. T.mult .. " coins and x" .. T.mult .. " luck for " .. mins .. " minutes!", TextColor3 = C.Gold, MaxText = 24, Size = UDim2.new(1, -20, 0, 34), Position = UDim2.fromOffset(10, 46), Parent = body })
	UI.label({ Text = "Send an invite to a friend to play with you.", TextColor3 = C.Ink, Stroke = 0, MaxText = 18, Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(10, 90), Parent = body })
	UI.button({ Text = "Invite Friends", Color = Color3.fromRGB(255, 140, 60), Size = UDim2.new(0.55, -8, 0, 52), Position = UDim2.new(0, 10, 1, -62), Parent = body }, function()
		local ok, can = pcall(function()
			return SocialService:CanSendGameInviteAsync(player)
		end)
		if ok and can then
			card.Visible = false
			pcall(function()
				SocialService:PromptGameInvite(player)
			end)
		else
			Hud.toast("Invites aren't available right now", C.Coral)
		end
	end)
	UI.button({ Text = "Later", Color = C.Muted, Size = UDim2.new(0.45, -18, 0, 52), Position = UDim2.new(0.55, 8, 1, -62), Parent = body }, function()
		card.Visible = false
	end)

	local offered = false
	task.spawn(function()
		while not offered do
			task.wait(2)
			local snap = State.snapshot
			if snap and snap.tutorial >= Config.TUTORIAL_DONE and snap.inviteDay ~= State.now() // 86400 then
				local played = State.now() - (snap.sessionStart or State.now())
				local free = not Hud.inBattle and not Hud.fuseOpen and not State.cinematic and not State.revealing and not Menus.isOpen() and not player:GetAttribute("InLighthouse") and not player:GetAttribute("InCaveDive")
				if played >= T.afterSeconds and free then
					offered = true
					card.Visible = true
					UI.pop(card, 0.7)
				end
			end
		end
	end)
end

return InviteTask
