--!strict
-- The game's one typeface, Fredoka One (built into Roblox, nothing to upload), for words,
-- titles and numbers alike. Shared so the server-built signs and boards match the client UI.

local function family(name: string, weight: Enum.FontWeight): Font
	return Font.new("rbxasset://fonts/families/" .. name .. ".json", weight)
end

return {
	-- words: buttons, labels, captions
	Display = family("FredokaOne", Enum.FontWeight.Regular),
	-- titles and banners
	Title = family("FredokaOne", Enum.FontWeight.Regular),
	-- every number: coins, scores, timers, prices
	Mono = family("FredokaOne", Enum.FontWeight.Regular),
}
