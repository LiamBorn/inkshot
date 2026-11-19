local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "ServerStorage.Tests.Lobby.GamemodesMinimal.spec"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 394589777 or #src ~= 33632 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tlive StarterGui.UI.GamemodesScreen, else Drafts.GamemodesScreen_V2) holding a `Minimal` frame (the live one, else", "\tlive StarterGui.UI.GamemodesScreen) holding a `Minimal` frame (the live one, else" })
table.insert(H, { "\tlocal drafts = ui:FindFirstChild(\"Drafts\")\n\tlocal draft = if drafts ~= nil then drafts:FindFirstChild(\"GamemodesScreen_V2\") else nil\n\treturn if draft ~= nil and draft:IsA(\"ScreenGui\") then draft else nil\nend", "\t-- (2026-11-13, audit dead specs) no draft fallback: Drafts.GamemodesScreen_V2 went live in the 10-19 swap and no\n\t-- script parks the screen under that name again\n\treturn nil\nend" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 1239695572 or #src ~= 33572 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 394589777 -> 1239695572 live=%d bytes=%d", PATH, sum(now), #now)
