local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "ServerStorage.Tests.Inventory.InventoryPages.spec"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 2153243924 or #src ~= 43265 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tlocal Pages = Motion.Pages\n\n\tt.afterEach(function()", "\tlocal Pages = Motion.Pages\n\n\t-- (2026-11-12, audit D5) the tests below were written for the 11-11 look (no CONTENTS on a crate): they run it\n\t-- through its switch; the D5 test turns CONTENTS on itself\n\tt.beforeEach(function()\n\t\tif Pages ~= nil then\n\t\t\tPages.Contents = false\n\t\tend\n\tend)\n\n\tt.afterEach(function()" })
table.insert(H, { "\t\t\tPages.SelectPop = true\n\t\t\tPages.Contents = false\n\t\tend", "\t\t\tPages.SelectPop = true\n\t\t\tPages.Contents = true -- (2026-11-12, audit D5) the shipped value (was false, 11-11)\n\t\tend" })
table.insert(H, { "\t\t\tdone(r)\n\t\tend)\n\n\t\tt.it(\"a boost shows its Desc first and USE x5 is five Uses, one per answer, paced after the 3rd\", function()", "\t\t\tdone(r)\n\t\tend)\n\n\t\tt.it(\"D5 (11-12): with CONTENTS on, a crate's CONTENTS lists the roll's odds per tier (finalTiers) and goes back\", function()\n\t\t\tPages.Contents = true\n\t\t\tlocal r = rig()\n\t\t\tready(r, \"big\")\n\t\t\tt.expect(press(r, \"Card_Crate:KoiCrate\")).toBe(true)\n\t\t\tsteps(r, 0.6)\n\t\t\tt.expect(I(r).Popup.ContentsShown).toBe(true)\n\t\t\tt.expect(press(r, \"Contents\")).toBe(true)\n\t\t\tsteps(r, 0.8)\n\t\t\tlocal p = I(r).Popup\n\t\t\tt.expect(p.Contents).toBe(true)\n\t\t\tlocal tiers = Model.finalTiers(\"KoiCrate\", {})\n\t\t\tt.expect(#p.Rows).toBe(#tiers)\n\t\t\tfor j, row in tiers do\n\t\t\t\tt.expect(p.Rows[j].Tier).toBe(row.Label)\n\t\t\t\tt.expect(p.Rows[j].Chance).toBe(row.Text)\n\t\t\tend\n\t\t\tt.expect(press(r, \"Contents\")).toBe(true)\n\t\t\tsteps(r, 0.6)\n\t\t\tt.expect(I(r).Popup.Contents).toBe(false)\n\t\t\tt.expect(I(r).Popup.Open).toBe(true)\n\t\t\tdone(r)\n\t\tend)\n\n\t\tt.it(\"a boost shows its Desc first and USE x5 is five Uses, one per answer, paced after the 3rd\", function()" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 4254121698 or #src ~= 44396 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 2153243924 -> 4254121698 live=%d bytes=%d", PATH, sum(now), #now)
