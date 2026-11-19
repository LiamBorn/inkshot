--[[
	Numeric check of MatchEndShow's stages on the rotation maps (match end build, helper C, 2026-10-09). Edit mode, no
	captures (Studio may not be drawing): clones ServerStorage.Maps.<id> as Workspace.MatchEndCheck_Map (non-Archivable),
	runs the MVP and line-up stages with recording fakes (no puppets, a detached Camera, a Folder for Lighting) and
	measures what a viewer would see: the camera's clearance (geometry rays + the non-query decor / forcefield parts as
	boxes), the floor under every foot, the sight lines to every player, the cards' projection error, and how far the
	background is behind the MVP. Returns a text report; removes the clone.
	  local check = loadstring(HttpService:GetAsync("http://127.0.0.1:8823/preview/numbers.lua"))()
	  check.run("TestArena", 1)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local F = loadstring(ServerStorage.DevTools.FreshRequire.Source)()
local fresh = F.new()
local Hud = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
local MatchEndShow = fresh:Require(Hud.MatchEndShow)
local Lineup = fresh:Require(Hud.Models.Lineup)

local Check = {}

local function boxes(map: Instance): { BasePart }
	local list = {}
	for _, d in map:GetDescendants() do
		if d:IsA("BasePart") and not d.CanQuery and d.Transparency < 0.9 and not d:HasTag("KillVolume") and not d:HasTag("MapBounds") then
			table.insert(list, d)
		end
	end
	return list
end

-- Fraction of the segment before it enters a part's box (1 = never).
local function segmentBox(part: BasePart, from: Vector3, to: Vector3): number
	local a = part.CFrame:PointToObjectSpace(from)
	local b = part.CFrame:PointToObjectSpace(to)
	local half = part.Size / 2
	local tMin, tMax = 0, 1
	local d = b - a
	for _, axis in { "X", "Y", "Z" } do
		local o, v, h = (a :: any)[axis], (d :: any)[axis], (half :: any)[axis]
		if math.abs(v) < 1e-9 then
			if o < -h or o > h then
				return 1
			end
		else
			local t1, t2 = (-h - o) / v, (h - o) / v
			if t1 > t2 then
				t1, t2 = t2, t1
			end
			tMin, tMax = math.max(tMin, t1), math.min(tMax, t2)
			if tMin > tMax then
				return 1
			end
		end
	end
	return tMin
end

local function blockers(map: Instance, list: { BasePart }, from: Vector3, to: Vector3): (number, string)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { map }
	local offset = to - from
	local best, what = 1, ""
	local hit = Workspace:Raycast(from, offset, params)
	if hit then
		best = hit.Distance / offset.Magnitude
		what = hit.Instance.Name
	end
	for _, part in list do
		local t = segmentBox(part, from, to)
		if t < best then
			best, what = t, part.Name .. "(decor)"
		end
	end
	return best, what
end

local function fmt(v: Vector3): string
	return string.format("(%.1f, %.1f, %.1f)", v.X, v.Y, v.Z)
end

function Check.run(mapId: string, teamId: number, count: number?): string
	local old = Workspace:FindFirstChild("MatchEndCheck_Map")
	if old then
		old:Destroy()
	end
	local map = ServerStorage.Maps[mapId]:Clone()
	map.Name = "MatchEndCheck_Map"
	map.Archivable = false
	map.Parent = Workspace
	local lines = { string.format("== %s team %d", mapId, teamId) }
	local ok, problem = pcall(function()
		local decor = boxes(map)
		local camera = Instance.new("Camera")
		camera.FieldOfView = 70
		local controller = { Mode = "Follow" }
		function controller.GetMode(self: any)
			return self.Mode
		end
		function controller.SetMode(self: any, mode: string)
			self.Mode = mode
		end
		function controller.GetCamera()
			return camera
		end
		local placed: { [number]: CFrame } = {}
		local made = 0
		local visuals = {}
		function visuals.CreateDisplayPuppet(_self: any, options: any)
			made += 1
			local index = made
			local handle = {}
			function handle.SetCFrame(_h: any, cf: CFrame)
				placed[index] = cf
			end
			function handle.SetEmote() end
			function handle.Destroy() end
			return handle
		end
		function visuals.SetLiveHidden() end
		local lighting = Instance.new("Folder")
		local viewport = Vector2.new(1920, 1080)
		local show = MatchEndShow.new({ Visuals = visuals, Camera = controller, Lighting = lighting, Workspace = Workspace, RenderStep = false, GuiOrigin = function()
			return Vector2.zero
		end })
		show:SetMap(map)
		show:PrepareMvp({ CombatantId = 1, TeamId = teamId, WeaponId = "InkAK" }, Color3.new(1, 0.5, 0))
		show:Enter("Mvp", { Viewport = viewport })
		local shot = (show :: any)._mvpShot
		if shot == nil then
			table.insert(lines, "MVP: no stage")
		else
			local feet = shot.Feet.Position
			local start = MatchEndShow.mvpPose(shot, 0, false)
			local final = MatchEndShow.mvpPose(shot, 5.25, false)
			table.insert(lines, string.format("MVP %s feet %s facing (%.2f, %.2f) cam0 %s cam5 %s fov %d", shot.Source, fmt(feet), shot.Feet.LookVector.X, shot.Feet.LookVector.Z, fmt(start.Position), fmt(final.Position), shot.Fov))
			for label, pose in { start = start, final = final } do
				local worst, worstWhat = 1, ""
				for _, h in { 0.4, 2.6, 5.4 } do
					local f, what = blockers(map, decor, pose.Position, feet + Vector3.new(0, h, 0))
					if f < worst then
						worst, worstWhat = f, what
					end
				end
				table.insert(lines, string.format("  sight from %s: %s", label, if worst >= 0.999 then "clear" else string.format("BLOCKED at %.2f by %s", worst, worstWhat)))
			end
			-- what is behind the MVP (through the chest, past them)
			local chest = feet + Vector3.new(0, 2.6, 0)
			local dir = (chest - final.Position).Unit
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Include
			params.FilterDescendantsInstances = { map }
			local beyond = Workspace:Raycast(chest + dir * 1.5, dir * 400, params)
			table.insert(lines, string.format("  background %s", if beyond then string.format("%.0f studs behind (%s)", beyond.Distance + 1.5, beyond.Instance.Name) else "none within 400 (sky)"))
			-- the screen: feet, head, mid
			local p1 = Lineup.project(final, shot.Fov, viewport, feet)
			local p2 = Lineup.project(final, shot.Fov, viewport, feet + Vector3.new(0, 6, 0))
			table.insert(lines, string.format("  final frame: feet (%.0f, %.0f) top (%.0f, %.0f) of 1920x1080", p1.X, p1.Y, p2.X, p2.Y))
		end
		show:Enter("Judge")
		local entries = {}
		local n = count or 5
		for rank = 1, n do
			entries[rank] = { CombatantId = rank + 10, TeamId = if rank == 1 then teamId else (rank % 2) + 1, WeaponId = "InkAK" }
		end
		show:PrepareLineup(entries, {})
		local cards = Lineup.defaultCards(viewport)
		show:Enter("Lineup", { CardPoints = cards, Viewport = viewport })
		local ls = (show :: any)._lineupShot
		if ls == nil then
			table.insert(lines, "LINEUP: no stage")
		else
			local final = ls.Final
			table.insert(lines, string.format("LINEUP %s cam %s look (%.2f, %.2f, %.2f) fov %d", ls.Source, fmt(final.Position), final.LookVector.X, final.LookVector.Y, final.LookVector.Z, ls.Fov))
			local start = MatchEndShow.lineupPose(ls, 0, false)
			local f0, w0 = blockers(map, decor, (ls.Pivot :: Vector3), start.Position)
			table.insert(lines, string.format("  pull-back start %s %s", fmt(start.Position), if f0 >= 0.999 then "clear" else "BLOCKED by " .. w0))
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Include
			params.FilterDescendantsInstances = { map }
			for rank = 1, n do
				local cf = ls.Feet[rank]
				if cf == nil then
					table.insert(lines, string.format("  rank %d: NO FEET (card above the horizon)", rank))
					continue
				end
				local feet = cf.Position
				local floor = Workspace:Raycast(feet + Vector3.new(0, 2, 0), Vector3.new(0, -12, 0), params)
				local floorText = if floor then string.format("floor %+.2f", floor.Position.Y - feet.Y) else "NO FLOOR within 10"
				local worst, worstWhat = 1, ""
				for _, h in { 0.4, 2.6, 5.4 } do
					local f, what = blockers(map, decor, final.Position, feet + Vector3.new(0, h, 0))
					if f < worst then
						worst, worstWhat = f, what
					end
				end
				local p = Lineup.project(final, ls.Fov, viewport, feet)
				local err = (p - ls.Cards[rank]).Magnitude
				table.insert(lines, string.format("  rank %d feet %s %s sight %s card err %.2f px dist %.1f", rank, fmt(feet), floorText, if worst >= 0.999 then "clear" else string.format("BLOCKED %.2f by %s", worst, worstWhat), err, (feet - final.Position).Magnitude))
			end
		end
		show:Leave()
		table.insert(lines, "  errors: " .. table.concat((show:Inspect()).Errors, " | "))
		lighting:Destroy()
		camera:Destroy()
	end)
	map:Destroy()
	if not ok then
		table.insert(lines, "ERROR " .. tostring(problem))
	end
	return table.concat(lines, "\n")
end

return Check
