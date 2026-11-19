local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 3103968657 or #src ~= 69008 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "InventoryController.ResultTimeout = 10 -- s without a CrateResult / UseItemResult: refused \"Timeout\"\n", "InventoryController.ResultTimeout = 10 -- s without a CrateResult / UseItemResult: refused \"Timeout\"\n-- (2026-11-12, audit client_ui_meta#4) an open or a use (they spend) waits ResultTimeout x this before \"Try again\": a\n-- slow server's late Ok still plays, and a second press can't spend again meanwhile\nInventoryController.PaidWaitFactor = 3\n" })
table.insert(H, { "\tif current.Phase == \"Sent\" then\n\t\tif now > current.SentAt + InventoryController.ResultTimeout then", "\tif current.Phase == \"Sent\" then\n\t\tif now > current.SentAt + InventoryController.ResultTimeout * InventoryController.PaidWaitFactor then -- (meta#4)" })
table.insert(H, { "\tif use ~= nil and t > use.SentAt + InventoryController.ResultTimeout then\n\t\tpendingUse = nil", "\tif use ~= nil and t > use.SentAt + InventoryController.ResultTimeout * InventoryController.PaidWaitFactor then -- (meta#4)\n\t\tpendingUse = nil" })
table.insert(H, { "\tlocal sent, problem = env.Fire(\"RequestMarkSeen\", { Keys = batch })\n\tif not sent then\n\t\twarnOnce(\"FireMarkSeen\", \"RequestMarkSeen could not be sent: \" .. tostring(problem))\n\tend", "\tlocal sent, problem = env.Fire(\"RequestMarkSeen\", { Keys = batch })\n\tif not sent then\n\t\twarnOnce(\"FireMarkSeen\", \"RequestMarkSeen could not be sent: \" .. tostring(problem))\n\t\t-- (2026-11-12, audit client_ui_meta#11) the batch goes back to the front of the queue (it was lost, no retry)\n\t\tfor i = #batch, 1, -1 do\n\t\t\ttable.insert(queue, 1, batch[i])\n\t\tend\n\tend" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 625826131 or #src ~= 69531 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 3103968657 -> 625826131 live=%d bytes=%d", PATH, sum(now), #now)
