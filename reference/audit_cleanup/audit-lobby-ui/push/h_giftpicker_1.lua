local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.GiftPicker"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 2297447381 or #src ~= 29316 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "GiftPicker.DefaultGiftImage = \"rbxassetid://78677599692313\" -- the card's gift icon (Figma ChestSingle GiftBtn)\n", "GiftPicker.DefaultGiftImage = \"rbxassetid://78677599692313\" -- the card's gift icon (Figma ChestSingle GiftBtn)\n-- (2026-11-12, audit client_ui_lobby#17) s a send in flight survives a close and reopen (one gift at a time)\nGiftPicker.SendHold = 30\n" })
table.insert(H, { "\tlocal sending: { UserId: number, Name: string }? = nil", "\tlocal sending: { UserId: number, Name: string, At: number? }? = nil" })
table.insert(H, { "\tlocal connections: { RBXScriptConnection | any } = {}\n\tlocal self = {} :: Picker", "\tlocal connections: { RBXScriptConnection | any } = {}\n\tlocal rowConnections: { RBXScriptConnection | any } = {} -- (audit client_ui_lobby#18) the rows' clicks, per refill\n\tlocal searchToken = 0 -- (audit client_ui_lobby#16) the newest search; older answers are dropped\n\tlocal self = {} :: Picker" })
table.insert(H, { "\t\tlocal handle = UiFx.Button(b, { HoverScale = 1.02, PressScale = 0.98 })\n\t\ttable.insert(connections, handle.Activated:Connect(function()\n\t\t\tself:Select(row.UserId)\n\t\tend))", "\t\tlocal handle = UiFx.Button(b, { HoverScale = 1.02, PressScale = 0.98 })\n\t\ttable.insert(rowConnections, handle.Activated:Connect(function()\n\t\t\tself:Select(row.UserId)\n\t\tend))" })
table.insert(H, { "\tlocal function fillRows(stagger: boolean)\n\t\tfor _, b in rowButtons do\n\t\t\tb:Destroy()\n\t\tend", "\tlocal function fillRows(stagger: boolean)\n\t\t-- (2026-11-12, audit client_ui_lobby#18) the old rows' clicks go with them (they stayed until Destroy)\n\t\tfor _, connection in rowConnections do\n\t\t\tconnection:Disconnect()\n\t\tend\n\t\ttable.clear(rowConnections)\n\t\tfor _, b in rowButtons do\n\t\t\tb:Destroy()\n\t\tend" })
table.insert(H, { "\t\t\tsending = { UserId = row.UserId, Name = row.Name }\n\t\t\tpaintSend()", "\t\t\tsending = { UserId = row.UserId, Name = row.Name, At = os.clock() }\n\t\t\tpaintSend()" })
table.insert(H, { "\t\tbuild(host)\n\t\topen = true\n\t\tsending = nil\n\t\tlocal r = root :: Frame", "\t\tbuild(host)\n\t\topen = true\n\t\t-- (2026-11-12, audit client_ui_lobby#17) a send still in flight stays (one gift at a time) unless it is older than\n\t\t-- SendHold s (a purchase answer that never came)\n\t\tif sending ~= nil and os.clock() - ((sending :: any).At or -math.huge) > GiftPicker.SendHold then\n\t\t\tsending = nil\n\t\tend\n\t\tlocal r = root :: Frame" })
table.insert(H, { "\t\topen = false\n\t\tsending = nil\n\t\ttoken += 1\n\t\tlocal mine = token", "\t\topen = false -- (audit client_ui_lobby#17) a send in flight stays: its answer (Result) ends it\n\t\ttoken += 1\n\t\tlocal mine = token" })
table.insert(H, { "\t\tsetStatus(\"Looking for @\" .. name .. \"...\", nil)\n\t\tlocal lookUp = options.LookUp or defaultLookUp\n\t\tlocal userId, exact = lookUp(name)\n\t\tif not open then\n\t\t\treturn false\n\t\tend", "\t\tsearchToken += 1\n\t\tlocal mine = searchToken\n\t\tsetStatus(\"Looking for @\" .. name .. \"...\", nil)\n\t\tlocal lookUp = options.LookUp or defaultLookUp\n\t\tlocal userId, exact = lookUp(name)\n\t\t-- (2026-11-12, audit client_ui_lobby#16) a newer search (or a close) took over: this answer is dropped (a slow\n\t\t-- answer for \"alice\" used to select alice after a search for \"bob\": a paid gift's recipient)\n\t\tif not open or mine ~= searchToken then\n\t\t\treturn false\n\t\tend" })
table.insert(H, { "\tfunction self.Destroy(_self: Picker)\n\t\tfor _, connection in connections do\n\t\t\tconnection:Disconnect()\n\t\tend\n\t\ttable.clear(connections)", "\tfunction self.Destroy(_self: Picker)\n\t\tfor _, connection in connections do\n\t\t\tconnection:Disconnect()\n\t\tend\n\t\ttable.clear(connections)\n\t\tfor _, connection in rowConnections do\n\t\t\tconnection:Disconnect()\n\t\tend\n\t\ttable.clear(rowConnections)" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 160313234 or #src ~= 30635 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 2297447381 -> 160313234 live=%d bytes=%d", PATH, sum(now), #now)
