local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "ServerStorage.Tests.Lobby.PassScreen.spec"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 1917801364 or #src ~= 21397 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\t    Drafts.PassScreen_V2. ScreenGui settings and gui attributes, the parts (BackBtn, Version, Backdrop, Heading,", "\t    Drafts.PassScreen_QuestsPass. ScreenGui settings, gui attributes, parts (BackBtn, Version, Backdrop, Heading," })
table.insert(H, { "\t-- Drafts.PassScreen_QuestsPass (the swap's rollback); Drafts.PassScreen_V2 stays the last resort\n\tlocal drafts = ui:FindFirstChild(\"Drafts\")\n\tlocal draft = if drafts ~= nil then (drafts:FindFirstChild(\"PassScreen_QuestsPass\") or drafts:FindFirstChild(\"PassScreen_V2\")) else nil", "\t-- Drafts.PassScreen_QuestsPass (the swap's rollback). (2026-11-13, audit dead specs) the old last resort,\n\t-- Drafts.PassScreen_V2, went live in the 10-19 swap and nothing parks it under that name again: dropped\n\tlocal drafts = ui:FindFirstChild(\"Drafts\")\n\tlocal draft = if drafts ~= nil then drafts:FindFirstChild(\"PassScreen_QuestsPass\") else nil" })
table.insert(H, { "t.skip(\"Lobby/PassScreen (no QuestsPass screen: neither Drafts.PassScreen_QuestsPass nor Drafts.PassScreen_V2)\", function() end)", "t.skip(\"Lobby/PassScreen (no QuestsPass screen, live or Drafts.PassScreen_QuestsPass)\", function() end)" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 3339851049 or #src ~= 21444 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 1917801364 -> 3339851049 live=%d bytes=%d", PATH, sum(now), #now)
