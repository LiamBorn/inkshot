local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController.EquipSender"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 1911824439 or #src ~= 5881 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tif selection ~= nil and take(self, \"RequestSelectLoadout\", now) then\n\t\tself._select = nil\n\t\tsend(self, \"RequestSelectLoadout\", { Index = selection })\n\tend", "\t-- (2026-11-12, audit client_ui_meta#11) each pending request is cleared only when its fire went out (a failed fire\n\t-- used to lose the pick with no retry; it now tries again with the next token)\n\tif selection ~= nil and take(self, \"RequestSelectLoadout\", now) then\n\t\tif send(self, \"RequestSelectLoadout\", { Index = selection }) then\n\t\t\tself._select = nil\n\t\tend\n\tend" })
table.insert(H, { "\tif equip ~= nil and take(self, \"RequestEquipLoadout\", now) then\n\t\tself._equip = nil\n\t\tsend(self, \"RequestEquipLoadout\", equip.Payload)\n\tend", "\tif equip ~= nil and take(self, \"RequestEquipLoadout\", now) then\n\t\tif send(self, \"RequestEquipLoadout\", equip.Payload) and self._equip == equip then\n\t\t\tself._equip = nil\n\t\tend\n\tend" })
table.insert(H, { "\t\tif (force or now >= item.Due) and take(self, \"RequestSaveLoadout\", now) then\n\t\t\tself._saves[index] = nil\n\t\t\tsend(self, \"RequestSaveLoadout\", item.Payload)\n\t\tend", "\t\tif (force or now >= item.Due) and take(self, \"RequestSaveLoadout\", now) then\n\t\t\tif send(self, \"RequestSaveLoadout\", item.Payload) and self._saves[index] == item then\n\t\t\t\tself._saves[index] = nil\n\t\t\tend\n\t\tend" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 3318735829 or #src ~= 6181 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 1911824439 -> 3318735829 live=%d bytes=%d", PATH, sum(now), #now)
