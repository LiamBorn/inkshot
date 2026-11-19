-- testingmap round 4, the lead's condition 4 (read only for the place; Edit, under .studio_lock, in task.spawn):
-- the runtime paint grid (TurfGrid:RegisterMap, the server's own code) on TestingMap BEFORE (an unparented clone of the
-- live map with every change undone, the 6 parked copies cloned back into its Geometry) and AFTER (the live map):
--   * totals: surfaces, cells, live cells, scoreable live cells;
--   * per changed part (21): its cells before / after;
--   * every OTHER registered part: are its cells identical before / after? (no side effects);
--   * every live cell the change removes: does its centre lie on a face that is still registered after the change
--     (same normal, on the plane within 0.01, inside the face)? = the cell was a double count.
-- Result JSON in the non-Archivable StringValue ServerStorage.DevTools.TestingMapTurf.
local ENTRIES = {
	{ Id = "D1", Kind = "moveout", Class = "Part", Parked = true, Index = 129,
		Before = { CF = { -592.7822265625, 132.89918518066406, 30.176315307617188, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 2.9915969371795654, 26.92437171936035 }, Tags = { "PaintSurface" } },
		After = { CF = { -592.7822265625, 132.89918518066406, 30.176315307617188, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 2.9915969371795654, 26.92437171936035 }, Tags = { "PaintSurface" } } },
	{ Id = "D2", Kind = "moveout", Class = "Part", Parked = true, Index = 118,
		Before = { CF = { -583.8074340820312, 126.91600036621094, 30.176315307617188, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 8.974790573120117, 8.974790573120117 }, Tags = { "PaintSurface" } },
		After = { CF = { -583.8074340820312, 126.91600036621094, 30.176315307617188, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 8.974790573120117, 8.974790573120117 }, Tags = { "PaintSurface" } } },
	{ Id = "D3", Kind = "moveout", Class = "Part", Parked = true, Index = 79,
		Before = { CF = { -601.7570190429688, 126.91600036621094, 30.176315307617188, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 8.974790573120117, 8.974790573120117 }, Tags = { "PaintSurface" } },
		After = { CF = { -601.7570190429688, 126.91600036621094, 30.176315307617188, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 8.974790573120117, 8.974790573120117 }, Tags = { "PaintSurface" } } },
	{ Id = "D4", Kind = "moveout", Class = "Part", Parked = true, Index = 95,
		Before = { CF = { -568.8494262695312, 141.8739776611328, 30.176315307617188, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 44.87395477294922, 2.9915969371795654 }, Tags = { "PaintSurface" } },
		After = { CF = { -568.8494262695312, 141.8739776611328, 30.176315307617188, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 44.87395477294922, 2.9915969371795654 }, Tags = { "PaintSurface" } } },
	{ Id = "D5", Kind = "moveout", Class = "Part", Parked = true, Index = 96,
		Before = { CF = { -586.7990112304688, 165.80674743652344, 30.176315307617188, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 2.9915969371795654, 38.8907585144043 }, Tags = { "PaintSurface" } },
		After = { CF = { -586.7990112304688, 165.80674743652344, 30.176315307617188, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 2.9915969371795654, 38.8907585144043 }, Tags = { "PaintSurface" } } },
	{ Id = "D6", Kind = "moveout", Class = "Part", Parked = true, Index = 329,
		Before = { CF = { -473.11834716796875, 149.3529815673828, -179.23550415039062, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 59.831939697265625, 266.25213623046875 }, Tags = { "PaintSurface" } },
		After = { CF = { -473.11834716796875, 149.3529815673828, -179.23550415039062, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 59.831939697265625, 266.25213623046875 }, Tags = { "PaintSurface" } } },
	{ Id = "B1", Kind = "bury", Class = "Part", Parked = false, Index = 180,
		Before = { CF = { -434.22760009765625, 146.3613739013672, -77.52117156982422, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 11.966387748718262, 2.9915969371795654 }, Tags = { "PaintSurface" } },
		After = { CF = { -434.22760009765625, 146.3613739013672, -77.52117156982422, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 2.1915969848632812, 11.166387557983398, 2.1915969848632812 }, Tags = { "NoPaint" } } },
	{ Id = "B2", Kind = "bury", Class = "Part", Parked = false, Index = 69,
		Before = { CF = { -512.0090942382812, 146.3613739013672, 194.71414184570312, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 11.966387748718262, 2.9915969371795654 }, Tags = { "PaintSurface" } },
		After = { CF = { -512.0090942382812, 146.3613739013672, 194.71414184570312, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.1915969848632812, 11.166387557983398, 2.1915969848632812 }, Tags = { "NoPaint" } } },
	{ Id = "B3", Kind = "bury", Class = "Part", Parked = false, Index = 214,
		Before = { CF = { -559.8746337890625, 135.8907928466797, -108.93294525146484, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 59.831939697265625, 2.9915969371795654, 92.739501953125 }, Tags = { "PaintSurface" } },
		After = { CF = { -559.8746337890625, 135.8907928466797, -108.93294525146484, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 59.03194046020508, 2.1915969848632812, 91.93949890136719 }, Tags = { "NoPaint" } } },
	{ Id = "B4", Kind = "bury", Class = "Part", Parked = false, Index = 205,
		Before = { CF = { -559.8746337890625, 135.8907928466797, -77.52117156982422, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 2.9915969371795654, 92.739501953125 }, Tags = { "PaintSurface" } },
		After = { CF = { -559.8746337890625, 135.8907928466797, -77.52117156982422, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 2.1915969848632812, 2.1915969848632812, 91.93949890136719 }, Tags = { "NoPaint" } } },
	{ Id = "B5", Kind = "bury", Class = "Part", Parked = false, Index = 241,
		Before = { CF = { -386.3620300292969, 135.8907928466797, 226.12591552734375, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 59.831939697265625, 2.9915969371795654, 92.739501953125 }, Tags = { "PaintSurface" } },
		After = { CF = { -386.3620300292969, 135.8907928466797, 226.12591552734375, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 59.03194046020508, 2.1915969848632812, 91.93949890136719 }, Tags = { "NoPaint" } } },
	{ Id = "B6", Kind = "bury", Class = "Part", Parked = false, Index = 229,
		Before = { CF = { -386.3620300292969, 135.8907928466797, 194.71414184570312, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 2.9915969371795654, 92.739501953125 }, Tags = { "PaintSurface" } },
		After = { CF = { -386.3620300292969, 135.8907928466797, 194.71414184570312, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.1915969848632812, 2.1915969848632812, 91.93949890136719 }, Tags = { "NoPaint" } } },
	{ Id = "P1", Kind = "narrowFace", Class = "Part", Parked = false, Index = 217,
		Before = { CF = { -580.8158569335938, 135.8907928466797, -77.52117156982422, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 32.90756607055664, 2.9915969371795654 }, Tags = { "PaintSurface" } },
		After = { CF = { -580.8158569335938, 135.8907928466797, -77.5336685180664, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 2.966596841812134, 32.90756607055664, 2.9915969371795654 }, Tags = { "PaintSurface" } } },
	{ Id = "P2", Kind = "narrowFace", Class = "Part", Parked = false, Index = 332,
		Before = { CF = { -365.4208679199219, 135.8907928466797, -77.52117156982422, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 32.90756607055664, 2.9915969371795654 }, Tags = { "PaintSurface" } },
		After = { CF = { -365.4208679199219, 135.8907928466797, -77.5336685180664, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 2.966596841812134, 32.90756607055664, 2.9915969371795654 }, Tags = { "PaintSurface" } } },
	{ Id = "P3", Kind = "narrowFace", Class = "Part", Parked = false, Index = 285,
		Before = { CF = { -365.4208679199219, 135.8907928466797, 194.71414184570312, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 32.90756607055664, 2.9915969371795654 }, Tags = { "PaintSurface" } },
		After = { CF = { -365.4208679199219, 135.8907928466797, 194.7266387939453, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.966596841812134, 32.90756607055664, 2.9915969371795654 }, Tags = { "PaintSurface" } } },
	{ Id = "P4", Kind = "narrowFace", Class = "Part", Parked = false, Index = 24,
		Before = { CF = { -580.8158569335938, 135.8907928466797, 194.71414184570312, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 32.90756607055664, 2.9915969371795654 }, Tags = { "PaintSurface" } },
		After = { CF = { -580.8158569335938, 135.8907928466797, 194.7266387939453, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.966596841812134, 32.90756607055664, 2.9915969371795654 }, Tags = { "PaintSurface" } } },
	{ Id = "S1", Kind = "trim", Class = "Part", Parked = false, Index = 90,
		Before = { CF = { -580.8165283203125, 138.88238525390625, 97.4838638305664, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 5.983193874359131, 8.974790573120117, 8.974790573120117 }, Tags = { "PaintSurface" } },
		After = { CF = { -577.8245849609375, 138.88238525390625, 97.4838638305664, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 5.983193874359131, 8.974790573120117, 2.990854501724243 }, Tags = { "PaintSurface" } } },
	{ Id = "S2", Kind = "trim", Class = "Part", Parked = false, Index = 87,
		Before = { CF = { -595.7738037109375, 138.88238525390625, 19.705730438232422, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 5.983193874359131, 8.974790573120117, 20.941179275512695 }, Tags = { "PaintSurface" } },
		After = { CF = { -592.7822265625, 138.88238525390625, 19.705730438232422, 0.0, 0.0, 1.0, 0.0, 1.0, 0.0, -1.0, 0.0, 0.0 }, Size = { 5.983193874359131, 8.974790573120117, 14.957996368408203 }, Tags = { "PaintSurface" } } },
	{ Id = "S3", Kind = "trim", Class = "Part", Parked = false, Index = 312,
		Before = { CF = { -350.462890625, 138.88238525390625, 97.48725128173828, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 5.983193874359131, 8.974790573120117, 20.941179275512695 }, Tags = { "PaintSurface" } },
		After = { CF = { -353.4544677734375, 138.88238525390625, 97.48725128173828, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 5.983193874359131, 8.974790573120117, 14.957996368408203 }, Tags = { "PaintSurface" } } },
	{ Id = "S4", Kind = "trim", Class = "Part", Parked = false, Index = 306,
		Before = { CF = { -365.427734375, 138.88238525390625, 19.705703735351562, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 5.983193874359131, 8.974790573120117, 8.974790573120117 }, Tags = { "PaintSurface" } },
		After = { CF = { -368.4197082519531, 138.88238525390625, 19.705703735351562, 0.0, 0.0, 1.0, 0.0, 1.0, 0.0, -1.0, 0.0, 0.0 }, Size = { 5.983193874359131, 8.974790573120117, 2.990854501724243 }, Tags = { "PaintSurface" } } },
	{ Id = "C1", Kind = "cylinder", Class = "Part", Parked = false, Index = 1,
		Before = { CF = { -473.11834716796875, 156.83197021484375, 58.59648895263672, 0.0, 0.0, 1.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0 }, Size = { 74.78992462158203, 56.8403434753418, 56.8403434753418 }, Tags = { "PaintSurface" } },
		After = { CF = { -473.11834716796875, 156.83197021484375, 58.59648895263672, 0.0, 0.0, 1.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0 }, Size = { 74.78992462158203, 56.8403434753418, 56.8403434753418 }, Tags = { "NoPaint" } } },
}
local SS = game:GetService("ServerStorage")
local RS = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local holder = SS.DevTools:FindFirstChild("TestingMapTurf")
if not holder then
	holder = Instance.new("StringValue")
	holder.Name = "TestingMapTurf"
	holder.Archivable = false
	holder.Parent = SS.DevTools
end
holder.Value = "RUNNING"
local EPS = 1e-4
local function sameCF(cf, t)
	local c = { cf:GetComponents() }
	for i = 1, 12 do
		if math.abs(c[i] - t[i]) > EPS then
			return false
		end
	end
	return true
end
local function sameV(v, t)
	return math.abs(v.X - t[1]) <= EPS and math.abs(v.Y - t[2]) <= EPS and math.abs(v.Z - t[3]) <= EPS
end
task.spawn(function()
	local result = {}
	local ok, err = pcall(function()
		local F = loadstring(SS.DevTools.FreshRequire.Source)()
		local loader = F.new()
		local TurfGrid = loader:Require(RS.Shared.Paint.TurfGrid)
		local SurfaceMapping = loader:Require(RS.Shared.Paint.SurfaceMapping)
		local live = SS.Maps.TestingMap
		local park = SS.AuditRollback.TestingMap
		-- BEFORE: undo every change on a clone
		local before = live:Clone()
		local geoB = before:FindFirstChild("Geometry") :: Instance
		local beforePart, afterPart = {}, {}
		for _, e in ENTRIES do
			if e.Parked then
				local m = {}
				for _, c in park:GetChildren() do
					if sameCF(c.CFrame, e.After.CF) and sameV(c.Size, e.After.Size) then
						table.insert(m, c)
					end
				end
				assert(#m == 1, e.Id .. " parked copies " .. #m)
				local copy = m[1]:Clone()
				copy.Parent = geoB
				beforePart[e.Id] = copy
			else
				local m, liveM = {}, {}
				for _, c in geoB:GetChildren() do
					if c:IsA("BasePart") and sameCF(c.CFrame, e.After.CF) and sameV(c.Size, e.After.Size) then
						table.insert(m, c)
					end
				end
				for _, c in live.Geometry:GetChildren() do
					if c:IsA("BasePart") and sameCF(c.CFrame, e.After.CF) and sameV(c.Size, e.After.Size) then
						table.insert(liveM, c)
					end
				end
				assert(#m == 1 and #liveM == 1, e.Id .. " matches " .. #m .. "/" .. #liveM)
				local p = m[1]
				p.Size = Vector3.new(table.unpack(e.Before.Size))
				p.CFrame = CFrame.new(table.unpack(e.Before.CF))
				for _, tag in p:GetTags() do
					if not table.find(e.Before.Tags, tag) then
						p:RemoveTag(tag)
					end
				end
				for _, tag in e.Before.Tags do
					p:AddTag(tag)
				end
				beforePart[e.Id] = p
				afterPart[e.Id] = liveM[1]
			end
		end
		holder.Value = "RUNNING register"
		local gA = TurfGrid.new()
		gA:RegisterMap(before)
		task.wait()
		local gB = TurfGrid.new()
		gB:RegisterMap(live)
		task.wait()
		local function totals(g)
			local live, score = 0, 0
			for _, d in g._defs do
				local n = d.CellsU * d.CellsV - d.DeadCells - d.VoidCells
				live += n
				if d.Scoreable then
					score += n
				end
			end
			return { Surfaces = #g._defs, Cells = g._totalCells, Live = live, Scoreable = g._totalScoreable, ScoreableCheck = score }
		end
		result.Before = totals(gA)
		result.After = totals(gB)
		-- build warnings (the cylinder's "unsupported PaintSurface shape" should be the only one that goes)
		local function warnSet(g)
			local set = {}
			for _, w in g._warnings or {} do
				set[w] = (set[w] or 0) + 1
			end
			return set
		end
		local wa, wb = warnSet(gA), warnSet(gB)
		local onlyBefore, onlyAfter = {}, {}
		for w, n in wa do
			if wb[w] ~= n and #onlyBefore < 6 then
				table.insert(onlyBefore, string.sub(w, 1, 200))
			end
		end
		for w, n in wb do
			if wa[w] ~= n and #onlyAfter < 6 then
				table.insert(onlyAfter, string.sub(w, 1, 200))
			end
		end
		result.Warnings = { Before = #(gA._warnings or {}), After = #(gB._warnings or {}), OnlyBefore = onlyBefore, OnlyAfter = onlyAfter }
		local function partCells(g, part)
			local ids = part and g._partSurfaces[part]
			local cells, live, score = 0, 0, 0
			if ids then
				for _, id in ids do
					local d = g._defs[id]
					local n = d.CellsU * d.CellsV
					cells += n
					local l = n - d.DeadCells - d.VoidCells
					live += l
					if d.Scoreable then
						score += l
					end
				end
			end
			return cells, live, score
		end
		-- per changed part
		result.Parts = {}
		local sum = { Cells = 0, Live = 0, Scoreable = 0 }
		for _, e in ENTRIES do
			local c0, l0, s0 = partCells(gA, beforePart[e.Id])
			local c1, l1, s1 = partCells(gB, afterPart[e.Id])
			table.insert(result.Parts, { Id = e.Id, Before = { c0, l0, s0 }, After = { c1, l1, s1 } })
			sum.Cells += c0 - c1
			sum.Live += l0 - l1
			sum.Scoreable += s0 - s1
		end
		result.SumOfChangedParts = sum
		-- every other registered part: identical cells? (keyed by exact CFrame + Size, as every part is "Part")
		local function key(p: BasePart): string
			local c = { p.CFrame:GetComponents() }
			for i, x in c do
				c[i] = string.format("%.6f", x)
			end
			return table.concat(c, ",") .. "|" .. string.format("%.6f,%.6f,%.6f", p.Size.X, p.Size.Y, p.Size.Z)
		end
		local changedBefore, changedAfter = {}, {}
		for _, e in ENTRIES do
			if beforePart[e.Id] then
				changedBefore[beforePart[e.Id]] = true
			end
			if afterPart[e.Id] then
				changedAfter[afterPart[e.Id]] = true
			end
		end
		local function others(g, changed)
			local map = {}
			for part in g._partSurfaces do
				if not changed[part] then
					local c, l, s = partCells(g, part)
					local k = key(part)
					map[k] = (map[k] or "") .. string.format("[%d,%d,%d]", c, l, s)
				end
			end
			return map
		end
		local oa, ob = others(gA, changedBefore), others(gB, changedAfter)
		local same, differ, onlyA, onlyB, nDiffer = 0, {}, 0, 0, 0
		for k, v in oa do
			if ob[k] == nil then
				onlyA += 1
			elseif ob[k] == v then
				same += 1
			else
				nDiffer += 1
				if #differ < 20 then
					table.insert(differ, k .. " " .. v .. " -> " .. ob[k])
				end
			end
		end
		for k in ob do
			if oa[k] == nil then
				onlyB += 1
			end
		end
		result.OtherParts = { Same = same, DifferCount = nDiffer, Differ = differ, OnlyBefore = onlyA, OnlyAfter = onlyB }
		task.wait()
		-- coverage of every removed live cell (D copies, B buried twins, S trimmed ends): on a face still registered?
		local BUCKET = 8
		local MARGIN = 0.05 -- a face plane right on a bucket edge still lands in both buckets
		local buckets = {}
		for id, d in gB._defs do
			for bx = math.floor((d.MinX - MARGIN) / BUCKET), math.floor((d.MaxX + MARGIN) / BUCKET) do
				for bz = math.floor((d.MinZ - MARGIN) / BUCKET), math.floor((d.MaxZ + MARGIN) / BUCKET) do
					local k = bx .. "," .. bz
					buckets[k] = buckets[k] or {}
					table.insert(buckets[k], id)
				end
			end
		end
		local function coveredBy(point: Vector3, nx, ny, nz): (boolean, boolean)
			local list = buckets[math.floor(point.X / BUCKET) .. "," .. math.floor(point.Z / BUCKET)]
			if list == nil then
				return false, false
			end
			for _, id in list do
				local d = gB._defs[id]
				if d.NX * nx + d.NY * ny + d.NZ * nz > 0.999 then
					local u, v, n = SurfaceMapping.WorldToFace(d, point)
					if math.abs(n) < 0.01 and u >= -0.001 and u <= d.SizeU + 0.001 and v >= -0.001 and v <= d.SizeV + 0.001 then
						-- is the covering cell live? (the grid's own lookup)
						local i, j = SurfaceMapping.FaceToCell(d, u, v)
						local flag = buffer.readu8(d.Flags, j * d.CellsU + i)
						return true, flag == 0
					end
				end
			end
			return false, false
		end
		result.Coverage = {}
		for _, e in ENTRIES do
			if e.Kind ~= "narrowFace" and e.Kind ~= "cylinder" then
				local ids = gA._partSurfaces[beforePart[e.Id]]
				local removedLive, covered, coveredLive, uncovered = 0, 0, 0, {}
				for _, id in ids or {} do
					local d = gA._defs[id]
					for j = 0, d.CellsV - 1 do
						for i = 0, d.CellsU - 1 do
							if buffer.readu8(d.Flags, j * d.CellsU + i) == 0 then
								local point = SurfaceMapping.CellCenter(d, i, j)
								-- a trimmed block's own remaining face counts as "still registered"
								local onFace, liveThere = coveredBy(point, d.NX, d.NY, d.NZ)
								removedLive += 1
								if onFace then
									covered += 1
									if liveThere then
										coveredLive += 1
									end
								elseif #uncovered < 5 then
									table.insert(uncovered, string.format("%s (%.2f,%.2f,%.2f)", d.FaceName, point.X, point.Y, point.Z))
								end
							end
						end
					end
				end
				table.insert(result.Coverage, { Id = e.Id, LiveCellsBefore = removedLive, OnARegisteredFaceAfter = covered, ThatCellLive = coveredLive, Uncovered = uncovered })
			end
		end
		before:Destroy()
	end)
	result.Ok = ok
	result.Error = if ok then nil else tostring(err)
	holder.Value = HttpService:JSONEncode(result)
end)
return "started"
