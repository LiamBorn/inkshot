--!strict
--[[
	MapPictures (lead, 2026-10-22; reference/map_voting/build/CONTRACT.md): the pictures on the map vote's cards. The user
	(2026-10-22): "Replace the images with the actual pics of the map". Each map has a Default picture and may have one per
	mode, so three cards on the same map (an arcade server: Tidewater only) still look different.

	For(mapId, modeId) -> "rbxassetid://..." or nil (nil = the card keeps its template picture).

	Pictures today: Tidewater views rendered from its real geometry (stand-ins until Studio captures replace them; record
	reference/map_voting/build/lead/CHANGES.md). Add a map: capture it, upload, add a row here.
]]

export type Entry = { Default: string?, [string]: string? }

local MapPictures = {}

MapPictures.Pictures = {
	TidewaterPlaza = {
		Default = "rbxassetid://106462000877136", -- the centre plaza
		CaptureTheFlag = "rbxassetid://81190150391940", -- the Alpha base deck
		TeamDeathmatch = "rbxassetid://106462000877136", -- the centre plaza
		FreeForAll = "rbxassetid://101121258042302", -- the palm planter and the Kraken containers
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

return MapPictures
