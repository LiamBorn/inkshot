--!strict
--[[
	CrateLod — which crate shows draw and how much (skin crates build, helper C2, 2026-10-12; build/CONTRACT.md §4
	"CrateController: LOD"). Pure: no instances, no yields.

	  CrateLod.choose(entries, cameraPosition) -> { [id]: "Full" | "Lite" }   (ids left out = not drawn)
	      entries: { { Id, Position: Vector3?, IsOpener: boolean, Current: Lod? } }
	      * the opener's own show is always Full (and counts toward MaxFull);
	      * the others, nearest first: Full within FullRadius while fewer than MaxFull Full shows, Lite within
	        LiteRadius, none beyond;
	      * a show keeps its current LOD across a small Margin (no flapping at the edges).
	A switch mid-show is the controller's business (CrateController applies it only where the handle supports it).
]]

export type Lod = "Full" | "Lite"
export type Entry = { Id: string, Position: Vector3?, IsOpener: boolean, Current: Lod? }

local CrateLod = {}

CrateLod.FullRadius = 110 -- studs from the camera
CrateLod.LiteRadius = 220
CrateLod.MaxFull = 3 -- Full shows at once, the own one included
CrateLod.Margin = 10 -- studs a show may drift past a radius before it loses its LOD
CrateLod.Interval = 0.25 -- seconds between re-evaluations (~4 per second)

function CrateLod.choose(entries: { Entry }, cameraPosition: Vector3?): { [string]: Lod }
	local out: { [string]: Lod } = {}
	local full = 0
	local others: { { Entry: Entry, Distance: number } } = {}
	for _, entry in entries do
		if entry.IsOpener then
			out[entry.Id] = "Full"
			full += 1
		else
			-- no position or no camera (a boot frame): treat as near
			local distance = 0
			if entry.Position ~= nil and cameraPosition ~= nil then
				distance = ((entry.Position :: Vector3) - (cameraPosition :: Vector3)).Magnitude
			end
			if distance == distance then
				table.insert(others, { Entry = entry, Distance = distance })
			end
		end
	end
	table.sort(others, function(a, b): boolean
		if a.Distance ~= b.Distance then
			return a.Distance < b.Distance
		end
		return a.Entry.Id < b.Entry.Id
	end)
	for _, item in others do
		local entry = item.Entry
		local fullEdge = CrateLod.FullRadius + (if entry.Current == "Full" then CrateLod.Margin else 0)
		local liteEdge = CrateLod.LiteRadius + (if entry.Current ~= nil then CrateLod.Margin else 0)
		if item.Distance <= fullEdge and full < CrateLod.MaxFull then
			out[entry.Id] = "Full"
			full += 1
		elseif item.Distance <= liteEdge then
			out[entry.Id] = "Lite"
		end
	end
	return out
end

return table.freeze(CrateLod)
