local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.ShopModel"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 2973656652 or #src ~= 13416 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "export type Grid = { Owned: { Entry }, ForSale: { Entry }, Premium: { Entry } }", "-- (2026-11-13, audit Modular client_ui_lobby#37) what a buy press needs: the item and skin (an Entry is one too); the\n-- price is the server's and ownership is the profile's, never the request's\nexport type BuyRef = { ItemId: string, SkinId: string }\n\nexport type Grid = { Owned: { Entry }, ForSale: { Entry }, Premium: { Entry } }" })
table.insert(H, { "function ShopModel.press(purchase: Purchase, entry: Entry, now: number): (Purchase, boolean)", "function ShopModel.press(purchase: Purchase, entry: BuyRef, now: number): (Purchase, boolean)" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 932129095 or #src ~= 13670 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 2973656652 -> 932129095 live=%d bytes=%d", PATH, sum(now), #now)
