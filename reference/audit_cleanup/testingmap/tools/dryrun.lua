-- testingmap round 4, step 1 (read-only): validate TestingMap and a CHANGED CLONE of it.
-- Nothing in the place changes: two unparented clones are made, the plan is applied to clone B, both are validated
-- (MapValidator), registered in a fresh TurfGrid and built into a bot nav graph; the summary (JSON) goes into the
-- non-Archivable StringValue ServerStorage.DevTools.TestingMapProbe. Run in task.spawn under .studio_lock.
local SS = game:GetService("ServerStorage")
local RS = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local holder = SS.DevTools:FindFirstChild("TestingMapProbe")
if not holder then
	holder = Instance.new("StringValue")
	holder.Name = "TestingMapProbe"
	holder.Archivable = false
	holder.Parent = SS.DevTools
end
holder.Value = "RUNNING"

--@@LIB@@ (tools/lib.lua is pasted here as `local L = (function() ... end)()`)

local function num(x: number): string
	return string.format("%.17g", x)
end
local function cfList(cf: CFrame)
	local t = { cf:GetComponents() }
	for i, v in t do
		t[i] = num(v)
	end
	return t
end
local function vList(v: Vector3)
	return { num(v.X), num(v.Y), num(v.Z) }
end
local function tagList(p: Instance)
	local t = p:GetTags()
	table.sort(t)
	return t
end
local function attrMap(p: Instance)
	local out = {}
	for k, v in p:GetAttributes() do
		local t = typeof(v)
		out[k] = { T = t, V = if t == "number" then num(v) elseif t == "string" or t == "boolean" then v else tostring(v) }
	end
	return out
end
local function snap(p: BasePart)
	return { CFrame = cfList(p.CFrame), Size = vList(p.Size), Tags = tagList(p), Attributes = attrMap(p), Parent = p.Parent and p.Parent:GetFullName() or "nil" }
end

-- Resolves every plan step to parts of `map` (a template or a clone). Returns { step, part(s), index }.
local function resolve(map: Instance)
	local geo = map:FindFirstChild("Geometry") :: Instance
	local out = {}
	for _, step in L.PLAN do
		if step.Kind == "cylinder" then
			local found = {}
			for index, child in geo:GetChildren() do
				if child:IsA("Part") and child.Shape == Enum.PartType.Cylinder and child:HasTag(L.TAG_PAINT) then
					table.insert(found, { Part = child, Index = index })
				end
			end
			assert(#found == 1, "expected one PaintSurface cylinder, found " .. #found)
			table.insert(out, { Step = step, Part = found[1].Part, Index = found[1].Index })
		elseif step.Kind == "trim" then
			local lower, li = L.pick(geo, step.Pos, step.Size, 1)
			local upper = L.pick(geo, step.UpperPos, step.UpperSize, 1)
			table.insert(out, { Step = step, Part = lower, Index = li, Upper = upper })
		else
			local part, index = L.pick(geo, step.Pos, step.Size, step.Count or 1)
			table.insert(out, { Step = step, Part = part, Index = index })
		end
	end
	return out
end

local function apply(targets, parkFolder: Instance)
	local records = {}
	for _, t in targets do
		local p = t.Part
		local rec = { Id = t.Step.Id, Kind = t.Step.Kind, Issue = t.Step.Issue, ChildIndex = t.Index, Class = p.ClassName, Before = snap(p) }
		if t.Step.Kind == "bury" then
			L.bury(p)
		elseif t.Step.Kind == "narrowFace" then
			L.narrowFace(p, t.Step.Sign)
		elseif t.Step.Kind == "trim" then
			L.trim(p, t.Upper)
		elseif t.Step.Kind == "cylinder" then
			L.swapTag(p)
		elseif t.Step.Kind == "moveout" then
			p.Parent = parkFolder
		else
			error("unknown kind " .. tostring(t.Step.Kind))
		end
		rec.After = snap(p)
		table.insert(records, rec)
	end
	return records
end

local function summary(MapValidator, report)
	local errors = {}
	for _, e in report.Errors do
		table.insert(errors, e.Rule .. " [" .. tostring(e.Path) .. "] " .. e.Message)
	end
	local warnings = {}
	for _, w in report.Warnings do
		warnings[w.Rule] = (warnings[w.Rule] or 0) + 1
	end
	local s = report.Stats
	return {
		Line = MapValidator.Summary(report),
		Errors = errors,
		WarningCounts = warnings,
		Stats = { Turf = s.TurfCells, Wall = s.WallCells, Dead = s.DeadCells, Faces = s.PaintFaces, Cells = s.PaintCells, Surfaces = s.PaintSurfaces, Walkable = s.WalkableNodes, Reachable = s.ReachableNodes, Parts = s.Parts },
	}
end

task.spawn(function()
	local result = { Started = os.clock() }
	local ok, err = pcall(function()
		local F = loadstring(SS.DevTools.FreshRequire.Source)()
		local loader = F.new()
		local MapValidator = loader:Require(SS.DevTools:FindFirstChild("MapValidator") or RS.Shared.Maps.MapValidator) -- shared #37 moved it (23:3xZ)
		local live = SS.Maps.TestingMap
		-- the live parts' values, read only (before.json comes from this)
		local liveBefore = {}
		for _, t in resolve(live) do
			local rec = snap(t.Part)
			rec.Id = t.Step.Id
			rec.Kind = t.Step.Kind
			rec.Issue = t.Step.Issue
			rec.ChildIndex = t.Index
			rec.Class = t.Part.ClassName
			rec.Path = t.Part:GetFullName()
			table.insert(liveBefore, rec)
		end
		result.LiveBefore = liveBefore
		local a = live:Clone()
		local b = live:Clone()
		local park = Instance.new("Folder")
		local targets = resolve(b)
		result.Records = apply(targets, park)
		holder.Value = "RUNNING validate A"
		result.A = summary(MapValidator, MapValidator.Validate(a))
		task.wait()
		holder.Value = "RUNNING validate B"
		result.B = summary(MapValidator, MapValidator.Validate(b))
		task.wait()
		holder.Value = "RUNNING turf"
		local okT, errT = pcall(function()
			local TurfGrid = loader:Require(RS.Shared.Paint.TurfGrid)
			local function turf(map)
				local g = TurfGrid.new()
				local n = g:RegisterMap(map)
				return { Surfaces = n, Total = g._totalCells, Scoreable = g._totalScoreable, Warnings = #g._warnings }
			end
			result.TurfA = turf(a)
			task.wait()
			result.TurfB = turf(b)
		end)
		if not okT then
			result.TurfError = tostring(errT)
		end
		task.wait()
		holder.Value = "RUNNING nav"
		local okN, errN = pcall(function()
			local NavBuilder = loader:Require(game:GetService("ServerScriptService").Server.Bots.NavBuilder)
			local function nav(map)
				local graph = NavBuilder.Build(map)
				local stats = {}
				if type(graph.Stats) == "table" then
					for k, v in graph.Stats do
						if type(v) == "number" then
							stats[k] = v
						end
					end
				end
				-- node set hash: positions rounded to 0.01 studs, order-free sum
				local hash, count = 0, 0
				local X, Y, Z = (graph :: any).X, (graph :: any).Y, (graph :: any).Z
				if type(X) == "table" and type(Y) == "table" and type(Z) == "table" then
					for i = 1, #X do
						local key = string.format("%.2f,%.2f,%.2f", X[i], Y[i], Z[i])
						local h = 0
						for c = 1, #key do
							h = (h * 31 + string.byte(key, c)) % 4294967296
						end
						hash = (hash + h) % 4294967296
						count += 1
					end
				end
				return { Stats = stats, Nodes = count, NodeHash = hash, Signature = NavBuilder.Signature(map) }
			end
			result.NavA = nav(a)
			task.wait()
			result.NavB = nav(b)
		end)
		if not okN then
			result.NavError = tostring(errN)
		end
		a:Destroy()
		b:Destroy()
		park:Destroy()
	end)
	result.Ok = ok
	result.Error = if ok then nil else tostring(err)
	result.Seconds = os.clock() - result.Started
	holder.Value = HttpService:JSONEncode(result)
end)
return "started"
