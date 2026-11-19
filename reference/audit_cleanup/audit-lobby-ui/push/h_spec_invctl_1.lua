local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "ServerStorage.Tests.Inventory.InventoryController.spec"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 1120322482 or #src ~= 60536 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\t\tt.it(\"gives up on a missing answer after ResultTimeout\", function()\n\t\t\tready()\n\t\t\tInventoryController:RequestOpen(CRATE, 1)\n\t\t\tInventoryController:Step(1 / 60, w.Now + InventoryController.ResultTimeout - 0.1)\n\t\t\tt.expect(InventoryController:Inspect().Opening).never.toBeNil()\n\t\t\tInventoryController:Step(1 / 60, w.Now + InventoryController.ResultTimeout + 0.1)\n\t\t\tt.expect(InventoryController:Inspect().Opening).toBeNil()", "\t\tt.it(\"gives up on a missing answer after ResultTimeout x PaidWaitFactor (audit client_ui_meta#4: still pending at 10 s)\", function()\n\t\t\tready()\n\t\t\tInventoryController:RequestOpen(CRATE, 1)\n\t\t\tlocal wait = InventoryController.ResultTimeout * InventoryController.PaidWaitFactor\n\t\t\tInventoryController:Step(1 / 60, w.Now + InventoryController.ResultTimeout + 0.1)\n\t\t\tt.expect(InventoryController:Inspect().Opening).never.toBeNil() -- (2026-11-12) a slow server's Ok can still land\n\t\t\tInventoryController:Step(1 / 60, w.Now + wait - 0.1)\n\t\t\tt.expect(InventoryController:Inspect().Opening).never.toBeNil()\n\t\t\tInventoryController:Step(1 / 60, w.Now + wait + 0.1)\n\t\t\tt.expect(InventoryController:Inspect().Opening).toBeNil()" })
table.insert(H, { "\t\t\tInventoryController:Step(1 / 60, w.Now + InventoryController.ResultTimeout + 0.1)\n\t\t\tt.expect(binder:last(\"Feedback\")).toEqual({ \"Feedback\", \"UseRefused\", \"XpBoost\", Flow.notice(\"Use\", \"Timeout\") })", "\t\t\t-- (2026-11-12, audit client_ui_meta#4) a use waits ResultTimeout x PaidWaitFactor before it times out\n\t\t\tInventoryController:Step(1 / 60, w.Now + InventoryController.ResultTimeout + 0.1)\n\t\t\tt.expect(InventoryController:Inspect().PendingUse).never.toBeNil()\n\t\t\tInventoryController:Step(1 / 60, w.Now + InventoryController.ResultTimeout * InventoryController.PaidWaitFactor + 0.1)\n\t\t\tt.expect(binder:last(\"Feedback\")).toEqual({ \"Feedback\", \"UseRefused\", \"XpBoost\", Flow.notice(\"Use\", \"Timeout\") })" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 840983222 or #src ~= 61130 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 1120322482 -> 840983222 live=%d bytes=%d", PATH, sum(now), #now)
