local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "ServerStorage.Tests.Lobby.GamemodesScreen.spec"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 1600430867 or #src ~= 28603 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "local Model = require(Controllers.GamemodesController.GamemodesModel) :: any\n", "local Model = require(Controllers.GamemodesController.GamemodesModel) :: any\n-- (2026-11-13, round 4, Remove Ranked) RankedConfig.Enabled = false (as the model reads it): the binder hides the Ranked\n-- card and leaves it unbound; the cases expect what the live switch says\nlocal RANKED = type(Model.rankedShown) ~= \"function\" or Model.rankedShown()\n" })
table.insert(H, { "\t\t\tlocal r = rig()\n\t\t\tController:Press(\"RankedCard\")\n\t\t\tt.expect(has(r.Calls, \"Soon RankedCard\")).toBe(true)\n", "\t\t\tlocal r = rig()\n\t\t\tif RANKED then\n\t\t\t\tController:Press(\"RankedCard\")\n\t\t\t\tt.expect(has(r.Calls, \"Soon RankedCard\")).toBe(true)\n\t\t\telse -- (2026-11-13, round 4, Remove Ranked) the Ranked card is hidden and not bound: nothing to press\n\t\t\t\tt.expect(Controller:Press(\"RankedCard\")).toBe(false)\n\t\t\t\tt.expect(has(r.Calls, \"Soon RankedCard\")).toBe(false)\n\t\t\t\tt.expect(card(r, \"RankedCard\").Visible).toBe(false)\n\t\t\tend\n" })
table.insert(H, { "\t\t\tbinder():SetHover(\"RankedCard\", true)\n", "\t\t\tbinder():SetHover(if RANKED then \"RankedCard\" else \"Squad4v4Card\", true) -- (round 4, Remove Ranked) a bound card\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 2962624886 or #src ~= 29255 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 1600430867 -> 2962624886 live=%d bytes=%d", PATH, sum(now), #now)
