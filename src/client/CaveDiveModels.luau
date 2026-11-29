--!strict
-- Geometry exported by Blender. Native parts keep the props available without asset upload waits.
local Shapes = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").CaveDiveShapes)
local Models = {}
local templates: { [string]: Model } = {}

local function part(parent: Instance, size: Vector3, cf: CFrame, colour: Color3, wedge: boolean?): BasePart
	local p: BasePart = if wedge then Instance.new("WedgePart") else Instance.new("Part")
	p.Size, p.CFrame, p.Color = size, cf, colour
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Parent = parent
	return p
end

function Models.triangle(parent: Instance, a: Vector3, b: Vector3, c: Vector3, colour: Color3, thickness: number?)
	local ab, ac, bc = (b - a).Magnitude, (c - a).Magnitude, (c - b).Magnitude
	if ab > ac and ab > bc then a, c = c, a elseif ac > bc then a, b = b, a end
	local back = (c - b).Unit
	local cross = (c - a):Cross(b - a)
	if cross.Magnitude < 0.00001 then return end
	local right = cross.Unit
	local up = back:Cross(right)
	local height = math.abs((b - a):Dot(up))
	part(parent, Vector3.new(thickness or 0.035, height, math.abs((b - a):Dot(back))), CFrame.fromMatrix((a + b) / 2, right, up, back), colour, true)
	part(parent, Vector3.new(thickness or 0.035, height, math.abs((c - a):Dot(back))), CFrame.fromMatrix((a + c) / 2, -right, up, -back), colour, true)
end

function Models.build(name: string, parent: Instance): Model
	local template = templates[name]
	if not template then
		template = Instance.new("Model")
		template.Name = name
		for _, item in (Shapes :: any)[name] do
			if item.triangles then
				for _, points in item.triangles do
					Models.triangle(template, points[1], points[2], points[3], item.colour)
				end
			else
				local p = part(template, item.size, CFrame.new(item.pos) * CFrame.Angles(item.rot.X, item.rot.Y, item.rot.Z), item.colour)
				p.Name, p.Material, p.Transparency = item.name, Enum.Material[item.material], item.alpha
				local body = p :: Part
				if item.shape == "Ball" and (item.size.X ~= item.size.Y or item.size.Y ~= item.size.Z) then
					local mesh = Instance.new("SpecialMesh")
					mesh.MeshType = Enum.MeshType.Sphere
					mesh.Parent = p
				else
					body.Shape = Enum.PartType[item.shape]
				end
				p:SetAttribute("Rest", p.CFrame)
				p:SetAttribute("Opacity", p.Transparency)
			end
		end
		template.WorldPivot = CFrame.identity
		templates[name] = template
	end
	local model = template:Clone()
	model.Parent = parent
	return model
end

function Models.pose(model: Model, cf: CFrame, now: number)
	model:PivotTo(cf)
	for _, p in model:GetChildren() do
		if not p:IsA("BasePart") then continue end
		if string.sub(p.Name, 1, 8) == "Tentacle" then
			local phase = tonumber(string.sub(p.Name, -1)) or 0
			p.CFrame = cf * (p:GetAttribute("Rest") :: CFrame) * CFrame.Angles(0, 0, math.sin(now * 5 + phase * 0.8) * 0.13)
		elseif p.Name == "Tail" then
			p.CFrame = cf * CFrame.Angles(0, math.sin(now * 10) * 0.28, 0) * (p:GetAttribute("Rest") :: CFrame)
		end
	end
end

function Models.opacity(model: Model, alpha: number)
	if model:GetAttribute("Fade") == alpha then return end
	model:SetAttribute("Fade", alpha)
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			local rest = (p:GetAttribute("Opacity") :: number?) or 0
			p.Transparency = rest + (1 - rest) * alpha
		end
	end
end

return Models
