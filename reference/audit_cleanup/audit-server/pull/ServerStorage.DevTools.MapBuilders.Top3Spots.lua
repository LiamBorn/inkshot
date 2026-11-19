--!strict
--[[
	MapBuilders/Top3Spots — installs the Top 3 show's announce spots (Shared/Maps/Top3Spots) into map models
	(DevTools only; Top 3 build, t3-spots, 2026-10-21; reference/top3_show/build/spots/CHANGES.md).

	Each spot is one invisible marker part in <map>.Showcase.Top3: Anchored, CanCollide / CanQuery / CanTouch false,
	Transparency 1, its Position the 1st's feet on the floor, its front the way the three face (toward the camera);
	attributes Weight 1, Enabled true and BuiltBy "Top3Spots".
	Plans (studs, map space): TidewaterPlaza's nine and TestingMap's four are placed by hand on the maps' geometry
	(every one passes Top3Spots.check for 3, 2 and 1 players with either SecondSide); the Duels starter arenas
	(PadMaps) get AlphaDeck / BravoDeck: on each team's pad top, facing the pad's front, the end wall behind.

		local DevTools = game:GetService("ServerStorage").DevTools
		local FreshRequire = loadstring(DevTools.FreshRequire.Source)()
		return FreshRequire.new():Require(DevTools.MapBuilders.Top3Spots).Run()              -- every planned map
		return FreshRequire.new():Require(DevTools.MapBuilders.Top3Spots).Run("TestingMap")  -- one map

	Install(model, plan?) replaces the spots it built before (BuiltBy) and keeps any other part in the folder (a
	hand-made spot of the same name wins). StarterArena.Create calls it, so a rebuilt arena keeps its spots (and
	Tests/Maps/StarterArenas still finds the installed copies equal to their builders). After rebuilding Tidewater
	Plaza or TestingMap, run Run() again (Tests/MatchEnd/Top3Spots fails while a planned map has none).
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery)
local Top3Spots = require(ReplicatedStorage.Shared.Maps.Top3Spots)

export type SpotPlan = {
	Name: string,
	Position: Vector3, -- the 1st's feet on the floor
	Facing: Vector3, -- the way the three face (flattened)
	Weight: number?,
	Enabled: boolean?,
	Fov: number?,
}

local Top3SpotsBuilder = {}

Top3SpotsBuilder.BuiltBy = "Top3Spots"
Top3SpotsBuilder.Size = Vector3.new(2, 0.2, 3) -- longer along the facing, so a selected spot shows its way
Top3SpotsBuilder.Color = Color3.fromRGB(255, 140, 0)

-- The 180-degree turn about the map centre (Alpha's half at -Z, Bravo's at +Z): Alpha<Name> -> Bravo<Name>.
local function mirrored(list: { SpotPlan }): { SpotPlan }
	local out: { SpotPlan } = table.clone(list)
	for _, spot in list do
		local suffix = string.match(spot.Name, "^Alpha(.+)$")
		if suffix ~= nil then
			table.insert(out, {
				Name = "Bravo" .. suffix,
				Position = Vector3.new(-spot.Position.X, spot.Position.Y, -spot.Position.Z),
				Facing = Vector3.new(-spot.Facing.X, 0, -spot.Facing.Z),
				Weight = spot.Weight,
				Enabled = spot.Enabled,
				Fov = spot.Fov,
			})
		end
	end
	return out
end

local S60 = math.sqrt(3) / 2

Top3SpotsBuilder.Plans = {
	-- WIP's Tidewater (spawn deck top 8.8, pad top 9.2, tower top 11.2, harbour deck 0); Bravo = the turn of Alpha
	TidewaterPlaza = mirrored({
		-- on the pad, the back wall behind; the camera stays inside the base's forcefields
		{ Name = "AlphaStage", Position = Vector3.new(0, 9.2, -161), Facing = Vector3.zAxis },
		-- in front of the containers, east of the stacked one's overhang
		{ Name = "AlphaKraken", Position = Vector3.new(-56, 0, -120), Facing = Vector3.xAxis },
		-- the kiosk behind, north of the deck's east ramp
		{ Name = "AlphaKiosk", Position = Vector3.new(61.5, 0, -146.5), Facing = -Vector3.xAxis },
		-- the planter and palm behind, facing the middle (the mock-up's yaw -60)
		{ Name = "AlphaPalm", Position = Vector3.new(25.1, 0, -57.1), Facing = Vector3.new(-S60, 0, 0.5) },
		-- the tower top, facing Alpha's side
		{ Name = "Tower", Position = Vector3.new(0, 11.2, -10.3), Facing = -Vector3.zAxis },
	}),
	-- TestingMap (centre x -473.12, mirror plane z 58.6): the centre platform's top with the tower behind, and the
	-- yards in front of its walls (the jump pads between the 2nd and the 3rd, behind the 1st)
	TestingMap = {
		{ Name = "CentreNorth", Position = Vector3.new(-473.12, 149.353, 20), Facing = -Vector3.zAxis },
		{ Name = "CentreSouth", Position = Vector3.new(-473.12, 149.353, 97.2), Facing = Vector3.zAxis },
		{ Name = "NorthYard", Position = Vector3.new(-473.12, 119.437, -10), Facing = -Vector3.zAxis },
		{ Name = "SouthYard", Position = Vector3.new(-473.12, 119.437, 127.2), Facing = Vector3.zAxis },
	},
}

-- Maps whose spots stand on their team pads (AlphaDeck / BravoDeck).
Top3SpotsBuilder.PadMaps = { "Starter1v1", "Starter2v2", "Starter3v3", "Starter4v4" }

--[[
	The pad spots of a map: AlphaDeck on team 1's pad top and BravoDeck on team 2's, facing each pad's front.
]]
function Top3SpotsBuilder.padPlan(model: Instance): { SpotPlan }
	local plan: { SpotPlan } = {}
	for team, name in { "AlphaDeck", "BravoDeck" } do
		local pad = MapQuery.getSpawnPad(model, team)
		if pad ~= nil then
			local look = pad.CFrame.LookVector
			table.insert(plan, { Name = name, Position = MapQuery.getPadTop(pad), Facing = Vector3.new(look.X, 0, look.Z) })
		end
	end
	return plan
end

--[[
	The plan for a map model (by its name), or nil when it has none.
]]
function Top3SpotsBuilder.planFor(model: Instance): { SpotPlan }?
	local plan = (Top3SpotsBuilder.Plans :: any)[model.Name]
	if plan ~= nil then
		return plan
	elseif table.find(Top3SpotsBuilder.PadMaps, model.Name) then
		return Top3SpotsBuilder.padPlan(model)
	end
	return nil
end

--[[
	Every map id with a plan, sorted.
]]
function Top3SpotsBuilder.Ids(): { string }
	local ids: { string } = table.clone(Top3SpotsBuilder.PadMaps)
	for id in Top3SpotsBuilder.Plans do
		table.insert(ids, id)
	end
	table.sort(ids)
	return ids
end

local function folderIn(parent: Instance, name: string): Instance
	local found = parent:FindFirstChild(name)
	if found ~= nil then
		return found
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

local function spotPart(plan: SpotPlan): Part
	local facing = Vector3.new(plan.Facing.X, 0, plan.Facing.Z)
	facing = if facing.Magnitude > 1e-6 then facing.Unit else Vector3.zAxis
	local part = Instance.new("Part")
	part.Name = plan.Name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Top3SpotsBuilder.Size
	part.Color = Top3SpotsBuilder.Color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CFrame = CFrame.lookAt(plan.Position, plan.Position + facing)
	part:SetAttribute("Weight", plan.Weight or 1)
	part:SetAttribute("Enabled", if plan.Enabled == nil then true else plan.Enabled)
	if plan.Fov ~= nil then
		part:SetAttribute("Fov", plan.Fov)
	end
	part:SetAttribute("BuiltBy", Top3SpotsBuilder.BuiltBy)
	return part
end

--[[
	Installs a plan (default: the map's own) into <model>.Showcase.Top3 and returns the parts it built. Spots it built
	before are replaced; other parts stay (a hand-made spot of the same name wins over the plan's).
]]
function Top3SpotsBuilder.Install(model: Instance, plan: { SpotPlan }?): { BasePart }
	local spots = plan or Top3SpotsBuilder.planFor(model)
	local built: { BasePart } = {}
	if spots == nil or #spots == 0 then
		return built
	end
	local folder = folderIn(folderIn(model, Top3Spots.FOLDER), Top3Spots.SUB)
	for _, child in folder:GetChildren() do
		if child:GetAttribute("BuiltBy") == Top3SpotsBuilder.BuiltBy then
			child:Destroy()
		end
	end
	for _, spot in spots do
		if folder:FindFirstChild(spot.Name) == nil then
			local part = spotPart(spot)
			part.Parent = folder
			table.insert(built, part)
		end
	end
	return built
end

--[[
	Installs the spots into ServerStorage.Maps (one map, or every map with a plan) inside one ChangeHistory recording
	and returns a line per map.
]]
function Top3SpotsBuilder.Run(mapId: string?): string
	local maps = ServerStorage:FindFirstChild(Keys.Instances.MapsFolder)
	local ids = if mapId ~= nil then { mapId } else Top3SpotsBuilder.Ids()
	local lines: { string } = {}
	local recording = ChangeHistoryService:TryBeginRecording("Top3Spots install")
	local ok, err = pcall(function()
		for _, id in ids do
			local model = if maps ~= nil then maps:FindFirstChild(id) else nil
			if model == nil then
				table.insert(lines, id .. ": not in ServerStorage.Maps")
				continue
			end
			local built = Top3SpotsBuilder.Install(model)
			local names: { string } = {}
			for _, part in built do
				table.insert(names, part.Name)
			end
			table.insert(lines, string.format("%s: %d spots (%s)", id, #built, table.concat(names, ", ")))
		end
	end)
	if recording ~= nil then
		ChangeHistoryService:FinishRecording(
			recording,
			if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel
		)
	end
	if not ok then
		error(err, 0)
	end
	return table.concat(lines, "\n")
end

return Top3SpotsBuilder
