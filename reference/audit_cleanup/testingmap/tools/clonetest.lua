-- testingmap round 4 (read-only for the place): apply the plan to clone B, check its values equal after.json's (as
-- built into ENTRIES), run rollback.lua's restore on it, then compare every BasePart of B with untouched clone A
-- (CFrame, Size, tags, parent name). Also returns the spec's source as base64 for before/.
--@@LIB@@
--@@RESTORE@@
local SS = game:GetService("ServerStorage")
local live = SS.Maps.TestingMap
local a = live:Clone()
local b = live:Clone()
local park = Instance.new("Folder")
local geoB = b:FindFirstChild("Geometry") :: Instance

-- apply the plan to B (same resolve rules as the dry run)
local applied = 0
for _, step in L.PLAN do
	if step.Kind == "cylinder" then
		local found = {}
		for _, child in geoB:GetChildren() do
			if child:IsA("Part") and child.Shape == Enum.PartType.Cylinder and child:HasTag(L.TAG_PAINT) then
				table.insert(found, child)
			end
		end
		assert(#found == 1)
		L.swapTag(found[1])
	elseif step.Kind == "trim" then
		local lower = L.pick(geoB, step.Pos, step.Size, 1)
		local upper = L.pick(geoB, step.UpperPos, step.UpperSize, 1)
		L.trim(lower, upper)
	else
		local part = L.pick(geoB, step.Pos, step.Size, step.Count or 1)
		if step.Kind == "bury" then
			L.bury(part)
		elseif step.Kind == "narrowFace" then
			L.narrowFace(part, step.Sign)
		elseif step.Kind == "moveout" then
			part.Parent = park
		end
	end
	applied += 1
end

local restored = restoreClone(geoB, park)

local function key(p: BasePart): string
	local c = { p.CFrame:GetComponents() }
	for i, v in c do
		c[i] = string.format("%.6f", v)
	end
	local tags = p:GetTags()
	table.sort(tags)
	return table.concat(c, ",") .. "|" .. string.format("%.6f,%.6f,%.6f", p.Size.X, p.Size.Y, p.Size.Z) .. "|" .. table.concat(tags, ",") .. "|" .. p.Parent.Name .. "|" .. #p:GetChildren()
end
local count: { [string]: number } = {}
local na, nb = 0, 0
for _, d in a:GetDescendants() do
	if d:IsA("BasePart") then
		local k = key(d)
		count[k] = (count[k] or 0) + 1
		na += 1
	end
end
for _, d in b:GetDescendants() do
	if d:IsA("BasePart") then
		local k = key(d)
		count[k] = (count[k] or 0) - 1
		nb += 1
	end
end
local diff = 0
for _, n in count do
	if n ~= 0 then
		diff += math.abs(n)
	end
end
local leftInPark = #park:GetChildren()
a:Destroy()
b:Destroy()
park:Destroy()

local spec = SS.Tests.Maps["TidewaterPlaza.spec"]
local src = spec.Source
local h = 0
for i = 1, #src do
	h = (h * 31 + string.byte(src, i)) % 4294967296
end
local b64 = game:GetService("HttpService"):JSONEncode({ s = src })
return string.format("applied %d, restored %d, parts A %d B %d, mismatched keys %d, left in park %d\nSPEC %d %d\n%s", applied, restored, na, nb, diff, leftInPark, h, #src, b64)
