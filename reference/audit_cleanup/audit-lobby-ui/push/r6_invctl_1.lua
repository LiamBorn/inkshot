local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 1772393615 or #src ~= 69963 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tHudHidden: boolean, -- (HideLobbyHud) the lobby HUD went away for the show\n}\n", "\tHudHidden: boolean, -- (HideLobbyHud) the lobby HUD went away for the show\n\tBalance: number?, -- (audit 2026-11-14, round 6, client_ui_meta#32) the server's coins after the open (CrateResult Balance)\n}\n" })
table.insert(H, { "\t\tGems = state.Gems,\n\t\tActions = {\n", "\t\tGems = state.Gems,\n\t\tBalance = current.Balance, -- (audit 2026-11-14, round 6, client_ui_meta#32) nil = not in the answer\n\t\tActions = {\n" })
table.insert(H, { "\tcurrent.WasShown = env.IsShown()\n\tif openFrame(current) then\n", "\tcurrent.WasShown = env.IsShown()\n\tlocal balance = data.Balance -- (audit 2026-11-14, round 6, client_ui_meta#32)\n\tcurrent.Balance = if type(balance) == \"number\" and balance == balance then balance else nil\n\tif openFrame(current) then\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 4190780433 or #src ~= 70364 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 1772393615 -> 4190780433 live=%d bytes=%d", PATH, sum(now), #now)
