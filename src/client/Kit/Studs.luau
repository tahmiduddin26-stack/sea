--!strict
-- The stud look: every big block in the world (plaza floor, pads, cliffs, valley
-- ground and walls, big rocks) gets our stud tile (assets/worldart/studs_tile.png,
-- Config.STUD_TEXTURE) on its faces, on this client only so nothing extra replicates.
-- The tile is see-through except for the stud edges, so each part keeps its own
-- colour. Small parts, meshes, round shapes and glowing or see-through parts stay smooth.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)

local Studs = {}

local TILE = Config.STUD_TILE -- studs per stud cell
local MIN_TOP = 3 -- a top face this big (both sides) gets studs
local MIN_SIDE = 5 -- side faces only when they're this big (walls, cliffs)
-- folders that keep their own look
local SKIP = { PopUps = true, Training = true, Vendors = true }

local FACES = {
	{ Enum.NormalId.Top, "X", "Z", MIN_TOP },
	{ Enum.NormalId.Front, "X", "Y", MIN_SIDE },
	{ Enum.NormalId.Back, "X", "Y", MIN_SIDE },
	{ Enum.NormalId.Left, "Z", "Y", MIN_SIDE },
	{ Enum.NormalId.Right, "Z", "Y", MIN_SIDE },
}

local SMOOTH = {
	[Enum.Material.Neon] = true,
	[Enum.Material.Glass] = true,
	[Enum.Material.ForceField] = true,
	[Enum.Material.Metal] = true,
	[Enum.Material.DiamondPlate] = true,
	[Enum.Material.Foil] = true,
}

local function skipped(p: Instance): boolean
	local a = p.Parent
	while a and a ~= workspace do
		if SKIP[a.Name] or a:FindFirstChildOfClass("Humanoid") then
			return true
		end
		a = a.Parent
	end
	return false
end

local function dress(p: Instance)
	if not p:IsA("Part") or p.Shape ~= Enum.PartType.Block then
		return
	end
	if p.Transparency > 0.3 or SMOOTH[p.Material] or p:FindFirstChildOfClass("Texture") or skipped(p) then
		return
	end
	local size = p.Size
	for _, f in FACES do
		local face, a, b, min = f[1] :: Enum.NormalId, f[2] :: string, f[3] :: string, f[4] :: number
		local u = (size :: any)[a] :: number
		local v = (size :: any)[b] :: number
		if u >= min and v >= min then
			local t = Instance.new("Texture")
			t.Name = "Studs"
			t.Texture = Config.STUD_TEXTURE
			t.Face = face
			t.StudsPerTileU = TILE
			t.StudsPerTileV = TILE
			t.Color3 = Color3.fromRGB(110, 110, 110) -- darker stud edges, like the reference
			t.Parent = p
		end
	end
end

function Studs.init()
	task.spawn(function()
		local world = workspace:WaitForChild("World")
		local n = 0
		for _, d in world:GetDescendants() do
			dress(d)
			n += 1
			if n % 400 == 0 then
				task.wait()
			end
		end
		-- streamed in later (or built later, like the valley chunks)
		world.DescendantAdded:Connect(function(d)
			task.defer(dress, d)
		end)
	end)
end

return Studs
