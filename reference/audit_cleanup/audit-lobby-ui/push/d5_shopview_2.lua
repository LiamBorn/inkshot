local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController.ShopView"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 336913588 or #src ~= 61424 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\t\t\todds = rows\n\t\tend\n\tend\n\treturn {", "\t\t\todds = rows\n\t\tend\n\tend\n\t-- (2026-11-12, audit D5) the roll's own table when it is there: tier rows with each skin's chance, and the refund\n\tlocal refund: number? = nil\n\tif offer.Kind == \"Crate\" and type(crates) == \"table\" and type(crates.finalOdds) == \"function\" then\n\t\tlocal ok, list = pcall(crates.finalOdds, offer.ItemId)\n\t\tif ok and type(list) == \"table\" and #list > 0 then\n\t\t\tlocal rows: { any }, byTier: { [string]: any } = {}, {}\n\t\t\tfor _, row in ipairs(list) do\n\t\t\t\tif type(row) == \"table\" and type(row.Tier) == \"string\" and type(row.Percent) == \"number\" then\n\t\t\t\t\tlocal r = byTier[row.Tier]\n\t\t\t\t\tif r == nil then\n\t\t\t\t\t\tr = { Rarity = ShopView.rarityName(row.Tier) or tostring(row.Tier), Percent = 0, Skins = 0, Each = row.Percent }\n\t\t\t\t\t\tbyTier[row.Tier] = r\n\t\t\t\t\t\ttable.insert(rows, r)\n\t\t\t\t\telseif r.Each ~= nil and math.abs(r.Each - row.Percent) > 1e-9 then\n\t\t\t\t\t\tr.Each = nil -- the tier's skins differ: no single \"each\"\n\t\t\t\t\tend\n\t\t\t\t\tr.Percent += row.Percent\n\t\t\t\t\tr.Skins += 1\n\t\t\t\tend\n\t\t\tend\n\t\t\todds = rows\n\t\tend\n\t\tif type(crates.refundOf) == \"function\" then\n\t\t\tlocal okRefund, coins = pcall(crates.refundOf, offer.ItemId)\n\t\t\trefund = if okRefund then num(coins) else nil\n\t\tend\n\tend\n\treturn {" })
table.insert(H, { "\t\tBalance = balance,\n\t\tOdds = odds,\n\t}", "\t\tBalance = balance,\n\t\tOdds = odds,\n\t\tRefund = refund, -- (audit D5) coins for a duplicate skin\n\t}" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 4220906053 or #src ~= 62657 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 336913588 -> 4220906053 live=%d bytes=%d", PATH, sum(now), #now)
