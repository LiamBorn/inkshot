local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "ServerStorage.Tests.Shop.ShopController.spec"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 1789950834 or #src ~= 43820 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\t\t\tt.expect(f.Price.Text).toBe(\"R$ 799\")", "\t\t\tt.expect(f.Price.Text).toBe(ShopView.NoPriceText) -- (2026-11-12, audit client_ui_meta#5) no store price: no ListPrice" })
table.insert(H, { "\t\t\tt.expect(view.Deals[1].Price.Text).toBe(\"R$ 149\")\n\t\t\tt.expect(view.Deals[3].Price.Text).toBe(\"R$ 299\")", "\t\t\tt.expect(view.Deals[1].Price.Text).toBe(ShopView.NoPriceText) -- (audit client_ui_meta#5)\n\t\t\tt.expect(view.Deals[3].Price.Text).toBe(ShopView.NoPriceText)" })
table.insert(H, { "\t\t\tt.expect(view.Packs[3].Tag).toBe(\"BEST VALUE\")\n\t\t\tt.expect(view.Packs[1].Price.Text).toBe(\"R$ 99\")", "\t\t\tt.expect(view.Packs[3].Tag).toBe(\"BEST VALUE\")\n\t\t\tt.expect(view.Packs[1].Price.Text).toBe(ShopView.NoPriceText) -- (audit client_ui_meta#5)" })
table.insert(H, { "\t\t\tt.expect(view.Packs[1].Price.State).toBe(\"Wait\")\n\t\t\tt.expect(view.Packs[1].Price.Text).toBe(\"R$ 99\")", "\t\t\tt.expect(view.Packs[1].Price.State).toBe(\"Wait\")\n\t\t\tt.expect(view.Packs[1].Price.Text).toBe(ShopView.NoPriceText) -- (audit client_ui_meta#5)" })
table.insert(H, { "\t\t\tt.expect(state.Targets.Featured.Text).toBe(\"R$ 799\")", "\t\t\tt.expect(state.Targets.Featured.Text).toBe(ShopView.NoPriceText) -- (audit client_ui_meta#5) no store price yet" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 1120981765 or #src ~= 44094 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 1789950834 -> 1120981765 live=%d bytes=%d", PATH, sum(now), #now)
