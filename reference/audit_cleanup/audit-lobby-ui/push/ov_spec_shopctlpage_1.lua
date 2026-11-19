local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "ServerStorage.Tests.Shop.ShopControllerPage.spec"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 2427965269 or #src ~= 21583 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\t\tt.it(\"falls back to SOON rows while ShopCatalog has no offers or coin packs\", function()\n\t\t\tlocal w = world()\n\t\t\tw.Catalog = catalog(false)\n\t\t\tlocal view = page(w)\n\t\t\tt.expect(#section(view, \"Offers\").Cards).toBe(3) -- the plan's three rows, SOON until the server sells them\n\t\t\tfor _, card in section(view, \"Offers\").Cards do\n\t\t\t\tt.expect(card.Price.State).toBe(\"Soon\")\n\t\t\tend\n\t\t\tlocal coins = section(view, \"CoinPacks\").Cards\n\t\t\tt.expect(#coins).toBe(5)\n\t\t\tt.expect(coins[1].Price.State).toBe(\"Soon\")\n\t\t\tt.expect(coins[5].Wide).toBe(true)\n\t\t\tt.expect(section(view, \"GemPacks\").Cards[3].Price.Text).toBe(\"R$ 479\") -- the three 11-05 packs still sell", "\t\tt.it(\"shows no offer / coin rows while ShopCatalog has none (no old fallback prices, 2026-11-13)\", function()\n\t\t\tlocal w = world()\n\t\t\tw.Catalog = catalog(false)\n\t\t\tlocal view = page(w)\n\t\t\t-- (2026-11-13, overnight decision via the lead) ShopView's fallback rows are emptied: ShopCatalog owns them\n\t\t\tt.expect(#section(view, \"Offers\").Cards).toBe(0)\n\t\t\tt.expect(#section(view, \"CoinPacks\").Cards).toBe(0)\n\t\t\tt.expect(section(view, \"GemPacks\").Cards[3].Price.Text).toBe(\"R$ 479\") -- the three 11-05 packs still sell" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 2211556421 or #src ~= 21447 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 2427965269 -> 2211556421 live=%d bytes=%d", PATH, sum(now), #now)
