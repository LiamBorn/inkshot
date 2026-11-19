-- testingmap round 4 (read-only): attributes of every part in the 22 overlaps + the cylinder, and what touches the
-- corner pillars' Z faces and the step blocks (so a trim / nudge opens no visible gap).
local map = game.ServerStorage.Maps.TestingMap
local geo = map.Geometry
local kids = geo:GetChildren()
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local loader = F.new()
local MapGeometry = loader:Require(game.ReplicatedStorage.Shared.Maps.MapGeometry)
local wanted = {
	"-592.782,132.899,30.176", "-583.807,126.916,30.176", "-434.228,146.361,-77.521", "-434.228,135.891,-77.521",
	"-601.757,126.916,30.176", "-568.849,141.874,30.176", "-586.799,165.807,30.176", "-580.817,138.882,97.484",
	"-582.312,140.378,97.484", "-512.009,146.361,194.714", "-512.009,135.891,194.714", "-603.253,140.378,19.706",
	"-595.774,138.882,19.706", "-365.421,135.891,194.714", "-386.362,135.891,194.714", "-386.362,135.891,224.630",
	"-473.118,149.353,-179.236", "-365.421,135.891,-77.521", "-386.362,135.891,-105.941", "-342.984,140.378,97.487",
	"-350.463,138.882,97.487", "-365.428,138.882,19.706", "-363.933,140.378,19.706", "-559.875,135.891,-107.437",
	"-559.875,135.891,-108.933", "-580.816,135.891,-77.521", "-559.875,135.891,-77.521", "-386.362,135.891,226.126",
	"-559.875,135.891,223.134", "-580.816,135.891,194.714",
}
local want = {}
for _, w in wanted do
	want[w] = true
end
local out = {}
local function line(idx, p)
	local attrs = {}
	for k, v in p:GetAttributes() do
		table.insert(attrs, k .. "=" .. tostring(v))
	end
	table.sort(attrs)
	local c = p.Color
	local shape = if p:IsA("Part") then p.Shape.Name else p.ClassName
	return string.format(
		"[%d] %s %s pos=(%.3f,%.3f,%.3f) size=(%.3f,%.3f,%.3f) rgb=%d,%d,%d %s tr=%.2f cc=%s cq=%s tags=%s attrs={%s} kids=%d",
		idx, p.ClassName, shape, p.Position.X, p.Position.Y, p.Position.Z, p.Size.X, p.Size.Y, p.Size.Z,
		math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255), p.Material.Name, p.Transparency,
		tostring(p.CanCollide), tostring(p.CanQuery), table.concat(p:GetTags(), "|"), table.concat(attrs, ", "), #p:GetChildren()
	)
end
for idx, p in kids do
	if p:IsA("BasePart") then
		local pos = string.format("%.3f,%.3f,%.3f", p.Position.X, p.Position.Y, p.Position.Z)
		local odd = p:IsA("Part") and p.Shape ~= Enum.PartType.Block
		if want[pos] or odd then
			table.insert(out, line(idx, p))
		end
	end
end
-- neighbours (touching within 0.06, not overlapping more than that) of the corner pillars and the step blocks
local probes = {
	Vector3.new(-580.816, 135.891, -77.521), Vector3.new(-365.421, 135.891, -77.521), Vector3.new(-365.421, 135.891, 194.714),
	Vector3.new(-580.816, 135.891, 194.714), Vector3.new(-580.817, 138.882, 97.484), Vector3.new(-595.774, 138.882, 19.706),
	Vector3.new(-350.463, 138.882, 97.487), Vector3.new(-365.428, 138.882, 19.706),
}
local all = {}
for _, d in map:GetDescendants() do
	if d:IsA("BasePart") then
		table.insert(all, { Part = d, Shape = MapGeometry.fromPart(d) })
	end
end
for _, pos in probes do
	local me
	for _, e in all do
		if (e.Part.Position - pos).Magnitude < 0.003 and e.Part.Parent == geo then
			me = e
		end
	end
	if me then
		local list = {}
		for _, e in all do
			if e ~= me then
				local d = MapGeometry.overlapDepth(me.Shape, e.Shape)
				if d >= -0.06 then
					table.insert(list, string.format("%s %s depth=%.3f pos=(%.2f,%.2f,%.2f) size=(%.2f,%.2f,%.2f) top=%.3f", e.Part.Parent.Name, e.Part.ClassName, d, e.Part.Position.X, e.Part.Position.Y, e.Part.Position.Z, e.Part.Size.X, e.Part.Size.Y, e.Part.Size.Z, e.Shape.Max.Y))
				end
			end
		end
		table.insert(out, string.format("NEIGHBOURS of (%.3f,%.3f,%.3f) top=%.3f [%d]:\n    %s", pos.X, pos.Y, pos.Z, me.Shape.Max.Y, #list, table.concat(list, "\n    ")))
	else
		table.insert(out, "NO PART at " .. tostring(pos))
	end
end
return table.concat(out, "\n")
