local function sum(src) local h = 0 for i = 1, #src do h = (h * 31 + string.byte(src, i)) % 4294967296 end return h end
local m = game.ServerScriptService.Server.Services.StoreService.GiftInbox
local src = m.Source
if #src ~= 8289 or sum(src) ~= 3053551226 then return "before mismatch " .. #src .. " " .. sum(src) end
local H = {
{ [====[	Owner: weapon showroom stream B.
]]]====], [====[	Owner: weapon showroom stream B.
	(Shop v2, shop2-server, 2026-11-11; reference/shop_v2/build/CONTRACT.md §4.7) Gifts of deals and packs: an Entry may
	also carry Kind ("Bundle" | "Deal" | "Pack") and Id; BundleId stays required and holds the gift's ref (the bundle id,
	"Deal:<DealId>" or "Pack:<PackId>"), so an 11-05 server keeps such an entry (it finds no bundle and leaves it) instead
	of dropping it. An entry without Kind is a bundle's (11-05 entries claim as before). Same Format 1.
]]]====] },
{ [====[	PurchaseId: string,
	BundleId: string,
	FromUserId: number,]====], [====[	PurchaseId: string,
	BundleId: string, -- (Shop v2) the gift's ref
	Kind: string?, -- (Shop v2) "Bundle" | "Deal" | "Pack"; nil = a bundle (11-05)
	Id: string?, -- (Shop v2) with Kind
	FromUserId: number,]====] },
{ [====[	At: number,
}

export type Record = {]====], [====[	At: number,
}

local KINDS: { [string]: boolean } = { Bundle = true, Deal = true, Pack = true } -- (Shop v2)

export type Record = {]====] },
{ [====[

-- A storable gift entry.
function GiftInbox.validEntry(entry: any): boolean]====], [====[

-- A storable gift entry. (Shop v2) Kind / Id: both absent (a bundle's, 11-05), or a known Kind with its Id.
function GiftInbox.validEntry(entry: any): boolean]====] },
{ [====[		and entry.At >= 0
end]====], [====[		and entry.At >= 0
		and (
			(entry.Kind == nil and entry.Id == nil)
			or (type(entry.Kind) == "string" and KINDS[entry.Kind] == true and shortString(entry.Id, ID_LENGTH))
		)
end]====] },
{ [====[		BundleId = entry.BundleId,
		FromUserId = entry.FromUserId,]====], [====[		BundleId = entry.BundleId,
		Kind = entry.Kind, -- (Shop v2)
		Id = entry.Id,
		FromUserId = entry.FromUserId,]====] },
}
for i, pair in H do
	local a, b = string.find(src, pair[1], 1, true)
	if not a or string.find(src, pair[1], b + 1, true) then return "hunk " .. i .. " not unique" end
	src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, b + 1)
end
if #src ~= 9281 or sum(src) ~= 2524943774 then return "after mismatch " .. #src .. " " .. sum(src) end
if not loadstring(src) then return "compile error" end
game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return src end)
return m.Name .. " " .. #m.Source .. " " .. sum(m.Source)
