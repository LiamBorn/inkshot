--!strict
--[[
	MapPictures (lead, 2026-10-22; reference/map_voting/build/CONTRACT.md): the pictures on the map vote's cards. The user
	(2026-10-22): "Replace the images with the actual pics of the map". Each map has a Default picture and may have one per
	mode, so three cards on the same map (an arcade server: Tidewater only) still look different.

	For(mapId, modeId) -> "rbxassetid://..." or nil (nil = the card hides its picture and shows its own gradient).

	Pictures (2026-10-23): real Studio captures of each map (reference/map_voting/build/lead/capture/: setup.lua clones the
	map away from the lobby, screen_capture at FOV 50, crop_maps.py to the card's 393:210; ids in
	build/captures/maps/uploads.json). Add a map: capture it, upload, add a row here.
]]

local Immutable = require(script.Parent.Parent.Core.Immutable) -- (audit 2026-11-13, Round 5, shared#42) deep-frozen

export type Entry = { Default: string?, [string]: string? }

local MapPictures = {}

MapPictures.Pictures = {
	TidewaterPlaza = {
		Default = "rbxassetid://86001896754087", -- the whole deck from above (Alpha corner)
		CaptureTheFlag = "rbxassetid://127807476283988", -- a base end: the spawn pad on its platform, the palm planter
		TeamDeathmatch = "rbxassetid://81297703493685", -- the centre seen from the side: the tower, its ramps, both palms
		FreeForAll = "rbxassetid://86001896754087", -- the whole deck from above
	},
	TestingMap = {
		Default = "rbxassetid://96577321993672", -- the whole arena from above
		CaptureTheFlag = "rbxassetid://104464226035177", -- a base end: the arches and walls
		TeamDeathmatch = "rbxassetid://99862110954309", -- the centre: the yellow tower and the jump pads
		FreeForAll = "rbxassetid://79866181185643", -- the centre from the other side
	},
} :: { [string]: Entry }

function MapPictures.For(mapId: string?, modeId: string?): string?
	if mapId == nil then
		return nil
	end
	local entry = MapPictures.Pictures[mapId]
	if entry == nil then
		return nil
	end
	if modeId ~= nil then
		local byMode = entry[modeId]
		if byMode ~= nil then
			return byMode
		end
	end
	return entry.Default
end

return Immutable.deepFreeze(MapPictures)
