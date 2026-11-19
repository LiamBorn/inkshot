local function sum(src) local h = 0 for i = 1, #src do h = (h * 31 + string.byte(src, i)) % 4294967296 end return h end
local m = game.ServerStorage.Tests.QA.Integration["RemoteFuzz.spec"]
local src = m.Source
if #src ~= 26532 or sum(src) ~= 3977804726 then return "before mismatch " .. #src .. " " .. sum(src) end
local H = {
{ [====[	-- ids ride along: unknown ids, never valid together with the unknown Kind (nor with each other: one id per Kind).
	RequestStorePurchase = {]====], [====[	-- ids ride along: unknown ids, never valid together with the unknown Kind (nor with each other: one id per Kind).
	-- (Shop v2, shop2-server, 2026-11-11) The gem offer id rides along the same way (Kind "Offer" spends gems).
	RequestStorePurchase = {]====] },
{ [====[			field("DealId", "string", "QaNoSuchDeal", true),
			field("RecipientUserId", "int", 987654321, true),]====], [====[			field("DealId", "string", "QaNoSuchDeal", true),
			field("OfferId", "string", "QaNoSuchOffer", true),
			field("RecipientUserId", "int", 987654321, true),]====] },
{ [====[	},
	-- (2026-10-13, weapons screen build, helper S) InventoryService. Persisted (the profile's Passives): two independent]====], [====[	},
	-- (Shop v2, shop2-server, 2026-11-11) StoreService's gift picker check: read-only (a Notify answer), and the unknown
	-- Kind is refused by the validator whatever the Id.
	RequestGiftCheck = { Fields = { field("Kind", "string", "QaNoSuchKind"), field("Id", "string", "QaNoSuchItem") } },
	-- (2026-10-13, weapons screen build, helper S) InventoryService. Persisted (the profile's Passives): two independent]====] },
}
for i, pair in H do
	local a, b = string.find(src, pair[1], 1, true)
	if not a or string.find(src, pair[1], b + 1, true) then return "hunk " .. i .. " not unique" end
	src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, b + 1)
end
if #src ~= 26986 or sum(src) ~= 3152063161 then return "after mismatch " .. #src .. " " .. sum(src) end
if not loadstring(src) then return "compile error" end
game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return src end)
return m.Name .. " " .. #m.Source .. " " .. sum(m.Source)
