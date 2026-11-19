local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController.PartyScreen"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 3906306488 or #src ~= 38856 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\t-- UiFx's Activated covers clicks, taps, pad A and the touch hit areas; a plain Activated without the kit\n\tlocal function onActivate(button: GuiButton, fn: () -> ())\n\t\tlocal handle = (UiFx :: any).Button(button)\n\t\tif handle ~= nil and handle.Activated ~= nil then\n\t\t\ttable.insert(self.Connections, handle.Activated:Connect(fn))\n\t\telse\n\t\t\tconnect(button.Activated, fn)\n\t\tend\n\tend", "\t-- UiFx's Activated covers clicks, taps, pad A and the touch hit areas; a plain Activated without the kit\n\t-- (audit client_ui_lobby#1) `into`: where the connection is kept (a card keeps its own and lets it go with the card)\n\tlocal function onActivate(button: GuiButton, fn: () -> (), into: { any }?)\n\t\tlocal list = into or self.Connections\n\t\tlocal handle = (UiFx :: any).Button(button)\n\t\tif handle ~= nil and handle.Activated ~= nil then\n\t\t\ttable.insert(list, handle.Activated:Connect(fn))\n\t\telse\n\t\t\ttable.insert(list, button.Activated:Connect(fn))\n\t\tend\n\tend" })
table.insert(H, { "\t\tinst.Parent = grid\n\t\ttable.insert(self.Created, inst)\n\t\tlocal card = { Inst = inst, UserId = entry.UserId, Entry = entry, Slot = -1, Fade = nil :: any }", "\t\tinst.Parent = grid\n\t\t-- (audit client_ui_lobby#1) not in self.Created: the card keeps its own connections and releaseCard lets them\n\t\t-- go with the card (every old card and its click used to stay referenced until a re-bind)\n\t\tlocal card = { Inst = inst, UserId = entry.UserId, Entry = entry, Slot = -1, Fade = nil :: any, Connections = {} }" })
table.insert(H, { "\t\t\t\tpop(inst, 0.97, 0.2)\n\t\t\t\tactions.GameInvite(card.UserId)\n\t\t\tend\n\t\tend)\n\t\tcard.Fade = fader(inst)\n\t\treturn card\n\tend", "\t\t\t\tpop(inst, 0.97, 0.2)\n\t\t\t\tactions.GameInvite(card.UserId)\n\t\t\tend\n\t\tend, card.Connections)\n\t\tcard.Fade = fader(inst)\n\t\treturn card\n\tend\n\t-- (audit client_ui_lobby#1) a card's click, its fade value and the card itself go together\n\tlocal function releaseCard(card: any)\n\t\tfor _, c in card.Connections do\n\t\t\tc:Disconnect()\n\t\tend\n\t\ttable.clear(card.Connections)\n\t\tif card.Fade ~= nil then\n\t\t\tcard.Fade.Value:Destroy()\n\t\tend\n\t\tcard.Inst:Destroy()\n\tend" })
table.insert(H, { "\t\t\t\tself.Cards[uid] = nil\n\t\t\t\tlocal inst = card.Inst\n\t\t\t\ttween(card.Fade.Value, 0.1, QUAD, IN, { Value = 0 })\n\t\t\t\ttask.delay(0.12, function() inst:Destroy() end)", "\t\t\t\tself.Cards[uid] = nil\n\t\t\t\ttween(card.Fade.Value, 0.1, QUAD, IN, { Value = 0 })\n\t\t\t\ttask.delay(0.12, releaseCard, card)" })
table.insert(H, { "\t\t\tself.Cards[uid] = nil\n\t\t\tlocal inst = card.Inst\n\t\t\ttween(card.Fade.Value, 0.09, QUAD, IN, { Value = 0 })\n\t\t\ttask.delay(0.1, function() inst:Destroy() end)", "\t\t\tself.Cards[uid] = nil\n\t\t\ttween(card.Fade.Value, 0.09, QUAD, IN, { Value = 0 })\n\t\t\ttask.delay(0.1, releaseCard, card)" })
table.insert(H, { "\tfunction self:Destroy()\n\t\tfor _, c in self.Connections do c:Disconnect() end\n\t\tfor _, inst in self.Created do inst:Destroy() end", "\tfunction self:Destroy()\n\t\tfor _, c in self.Connections do c:Disconnect() end\n\t\tfor _, card in self.Cards do releaseCard(card) end\n\t\tfor _, inst in self.Created do inst:Destroy() end" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 4079468230 or #src ~= 39532 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 3906306488 -> 4079468230 live=%d bytes=%d", PATH, sum(now), #now)
