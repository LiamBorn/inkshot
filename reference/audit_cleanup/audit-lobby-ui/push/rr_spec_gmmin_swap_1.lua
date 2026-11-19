local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "ServerStorage.Tests.Lobby.GamemodesMinimal.spec"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 2903793995 or #src ~= 37113 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tlocal live = ui:FindFirstChild(\"GamemodesScreen\")\n\tif live ~= nil and live:IsA(\"ScreenGui\") then\n\t\treturn live\n\tend\n\t-- (2026-11-13, audit dead specs) no draft fallback: Drafts.GamemodesScreen_V2 went live in the 10-19 swap and no\n\t-- script parks the screen under that name again\n\treturn nil\n", "\tlocal live = ui:FindFirstChild(\"GamemodesScreen\")\n\tif live ~= nil and live:IsA(\"ScreenGui\") and live:GetAttribute(\"Version\") ~= \"GamemodeSelector\" then\n\t\treturn live\n\tend\n\t-- (2026-11-13, Gamemode Selector swap; reference/gamemode_selector/build/specs/SWAP_IMPACT.md) the selector is live:\n\t-- today's gui (the InkShot board + the Minimal frame) is parked as Drafts.GamemodesScreen_Minimal, the rollback\n\tlocal drafts = ui:FindFirstChild(\"Drafts\")\n\tlocal parked = if drafts ~= nil then drafts:FindFirstChild(\"GamemodesScreen_Minimal\") else nil\n\tif parked ~= nil and parked:IsA(\"ScreenGui\") then\n\t\treturn parked\n\tend\n\t-- (2026-11-13, audit dead specs) no other draft fallback: Drafts.GamemodesScreen_V2 went live in the 10-19 swap and no\n\t-- script parks the screen under that name again\n\treturn nil\n" })
table.insert(H, { "\tlocal live = find(ui, \"GamemodesScreen.Minimal\")\n\tif live ~= nil then\n\t\treturn live\n\tend\n\treturn find(ui, \"Drafts.LobbyMinimal.GamemodesScreen.Minimal\")\n", "\tlocal live = find(ui, \"GamemodesScreen.Minimal\")\n\tif live ~= nil then\n\t\treturn live\n\tend\n\t-- (2026-11-13, Gamemode Selector swap) the parked rollback's own frame\n\tlocal parked = find(ui, \"Drafts.GamemodesScreen_Minimal.Minimal\")\n\tif parked ~= nil then\n\t\treturn parked\n\tend\n\treturn find(ui, \"Drafts.LobbyMinimal.GamemodesScreen.Minimal\")\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 1398326783 or #src ~= 37803 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 2903793995 -> 1398326783 live=%d bytes=%d", PATH, sum(now), #now)
