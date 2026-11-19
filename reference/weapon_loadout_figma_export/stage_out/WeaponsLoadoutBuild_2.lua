local f = game.ServerStorage:FindFirstChild("ImportStage")
if not f then f = Instance.new("Folder"); f.Name = "ImportStage"; f.Archivable = true; f.Parent = game.ServerStorage end
local v = f:FindFirstChild("WeaponsLoadoutBuild")
if not v then v = Instance.new("StringValue"); v.Name = "WeaponsLoadoutBuild"; v.Archivable = true; v.Parent = f end
v.Value = v.Value .. [====[	gui:Destroy()
	error("build not placed: " .. tostring(placeError))
end

local summary = {}
for class, n in counts do
	table.insert(summary, class .. "=" .. n)
end
table.sort(summary)
local anchors = ""
if META.Center then -- every GuiObject must be anchored at its centre
	local off = {}
	for _, d in gui:GetDescendants() do
		if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
			table.insert(off, d:GetFullName())
		end
	end
	anchors = " | anchors not 0.5,0.5: " .. #off .. (if #off > 0 then " (" .. table.concat(off, ", ", 1, math.min(#off, 5)) .. ")" else "")
end
return gui:GetFullName() .. " built: " .. table.concat(summary, ", ") .. anchors .. (if #missing > 0 then " | MISSING ASSETS: " .. table.concat(missing, ",") else "")
]====]
return "WeaponsLoadoutBuild part 2/2: " .. #v.Value
