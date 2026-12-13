--!strict
-- Tracks whether the player is on keyboard/mouse, gamepad or touch so UI hints and
-- controls adapt (PC, console and mobile).

local UserInputService = game:GetService("UserInputService")

local InputMode = {}

export type Mode = "Keyboard" | "Gamepad" | "Touch"

local changed = Instance.new("BindableEvent")
InputMode.Changed = changed.Event

local function classify(t: Enum.UserInputType): Mode?
	if t == Enum.UserInputType.Touch then
		return "Touch"
	end
	if string.find(t.Name, "Gamepad") then
		return "Gamepad"
	end
	-- touch-only devices (phones, Studio's device emulator) report taps as mouse input too
	if string.find(t.Name, "Mouse") and UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return "Touch"
	end
	-- once on touch, a touchscreen device stays on the phone layout for keyboard and mouse
	-- input (Studio's phone emulator sends WASD and mouse moves too, which flipped the HUD
	-- to the PC layout every time you walked); only a gamepad switches it away
	if InputMode.mode == "Touch" and UserInputService.TouchEnabled and (t == Enum.UserInputType.Keyboard or string.find(t.Name, "Mouse")) then
		return "Touch"
	end
	if t == Enum.UserInputType.Keyboard or string.find(t.Name, "Mouse") then
		return "Keyboard"
	end
	return nil
end

InputMode.mode = (
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then "Touch" elseif UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then "Gamepad" else "Keyboard"
) :: Mode

UserInputService.LastInputTypeChanged:Connect(function(t)
	local m = classify(t)
	if m and m ~= InputMode.mode then
		InputMode.mode = m
		changed:Fire(m)
	end
end)

-- Key hint shown on buttons, e.g. "[E]" on PC, "Y" on console, nothing on touch.
function InputMode.hint(keyboard: string, gamepad: string): string
	if InputMode.mode == "Keyboard" then
		return keyboard
	elseif InputMode.mode == "Gamepad" then
		return gamepad
	end
	return ""
end

return InputMode
