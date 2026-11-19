local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.TitleController.OverheadTitles"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 1850660683 or #src ~= 16628 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tLod: Lod,\n\tReason: string,\n}\n\nlocal OverheadTitles = {}", "\tLod: Lod,\n\tReason: string,\n\tDeclined: boolean?, -- (2026-11-12, audit client_ui_meta#20) the renderer declined this look: not built again until it changes\n}\n\nlocal OverheadTitles = {}" })
table.insert(H, { "\t\tentry.TitleId = titleId\n\t\tentry.Name = name\n\t\tentry.Ink = ink\n\t\tentry.Pending = true\n\tend\n\tif entry == nil then\n\t\tlocal made: Entry = {\n\t\t\tId = id,", "\t\tentry.TitleId = titleId\n\t\tentry.Name = name\n\t\tentry.Ink = ink\n\t\tentry.Pending = true\n\t\tentry.Declined = nil -- (audit client_ui_meta#20) a new look is tried again\n\tend\n\tif entry == nil then\n\t\tlocal made: Entry = {\n\t\t\tId = id," })
table.insert(H, { "\tif found.Handle == nil then\n\t\tlocal getRender = self._options.Render\n\t\tlocal Render = if getRender ~= nil then getRender() else nil\n\t\tif Render ~= nil then", "\tif found.Handle == nil and found.Declined ~= true then\n\t\tlocal getRender = self._options.Render\n\t\tlocal Render = if getRender ~= nil then getRender() else nil\n\t\tif Render ~= nil then" })
table.insert(H, { "\t\t\t\tmade.Root.Name = \"Title\" .. id\n\t\t\t\tfound.Handle = made\n\t\t\t\tfound.Pending = true\n\t\t\telseif shell ~= nil and shell.Parent ~= nil then\n\t\t\t\ttable.insert(self._shells, shell)\n\t\t\tend", "\t\t\t\tmade.Root.Name = \"Title\" .. id\n\t\t\t\tfound.Handle = made\n\t\t\t\tfound.Pending = true\n\t\t\telse\n\t\t\t\tfound.Declined = true -- (audit client_ui_meta#20)\n\t\t\t\tif shell ~= nil and shell.Parent ~= nil then\n\t\t\t\t\ttable.insert(self._shells, shell)\n\t\t\t\tend\n\t\t\tend" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 2761626106 or #src ~= 16930 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 1850660683 -> 2761626106 live=%d bytes=%d", PATH, sum(now), #now)
