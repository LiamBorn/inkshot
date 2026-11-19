-- Round 4 (Edit, read-only): shared#22 + shared#31 map check. Per map template: grates (tag Grate / CollisionGroup Grate),
-- rails (tag Rail); the deepest stack of grates any vertical line crosses (XZ boxes overlapping a grate's centre), and
-- the cost of RailProbe's per-rail loop (the property reads it does for every rail) per call.
local CS = game:GetService("CollectionService")
local RS = game:GetService("ReplicatedStorage")
local Keys = require(RS.Shared.Types.Keys) :: any
local maps = game:GetService("ServerStorage"):FindFirstChild(Keys.Instances.MapsFolder)
local GRATE_TAG, RAIL_TAG, GROUP = Keys.Tags.Grate, Keys.Tags.Rail, Keys.CollisionGroups.Grate
local out = {}
for _, map in (maps :: Instance):GetChildren() do
	local grates, rails = {}, {}
	for _, d in map:GetDescendants() do
		if d:IsA("BasePart") then
			if d:HasTag(RAIL_TAG) then table.insert(rails, d) end
			if d:HasTag(GRATE_TAG) or d:HasTag(RAIL_TAG) or d.CollisionGroup == GROUP then table.insert(grates, d) end
		end
	end
	-- deepest vertical stack: for each grate's centre, how many grates' world AABBs contain that XZ point
	local deepest = 0
	for _, g in grates do
		local p = g.Position
		local n = 0
		for _, h in grates do
			local cf, size = h.CFrame, h.Size
			local half = (cf.RightVector * size.X / 2):Abs() + (cf.UpVector * size.Y / 2):Abs() + (cf.LookVector * size.Z / 2):Abs()
			local c = h.Position
			if math.abs(p.X - c.X) <= half.X and math.abs(p.Z - c.Z) <= half.Z then n += 1 end
		end
		deepest = math.max(deepest, n)
	end
	-- RailProbe's per-rail work (Parent, CanCollide, Size, Position, a distance test), timed over the map's rails
	local perRailUs = 0
	if #rails > 0 then
		local feet = Vector3.zero
		local t0 = os.clock()
		local loops = math.max(1, math.floor(20000 / #rails))
		local hits = 0
		for _ = 1, loops do
			for _, rail in rails do
				if rail.Parent == nil or not rail.CanCollide then continue end
				local size = rail.Size
				local position = rail.Position
				local reach = 2 + 0.5 * size.Magnitude
				local fx, fz = feet.X - position.X, feet.Z - position.Z
				if fx * fx + fz * fz <= reach * reach then hits += 1 end
			end
		end
		perRailUs = (os.clock() - t0) / (loops * #rails) * 1e6
	end
	table.insert(out, string.format("%-18s grates %3d  rails %3d  deepest vertical grate stack %d  RailProbe ~%.3f us/rail -> %.1f us/call",
		map.Name, #grates, #rails, deepest, perRailUs, perRailUs * #rails))
end
return table.concat(out, "\n")
