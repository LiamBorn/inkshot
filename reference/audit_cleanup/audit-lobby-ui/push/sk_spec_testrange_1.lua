local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "ServerStorage.Tests.Lobby.TestRange.spec"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 136385188 or #src ~= 26151 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tNet: { string },\n\tModel: Model,\n", "\tNet: { string },\n\tNotices: { string }, -- (2026-11-13, audit client_ui_lobby#39) the range HUD's Notice / Deny lines\n\tModel: Model,\n" })
table.insert(H, { "\t\tNet = {},\n\t\tModel = model,\n", "\t\tNet = {},\n\t\tNotices = {},\n\t\tModel = model,\n" })
table.insert(H, { "\tlocal Showroom = loader:Require(Room)\n\tprobe.Showroom = Showroom\n", "\t-- (2026-11-13, audit client_ui_lobby#39) the range HUD, recorded: its Notice / Deny lines go into probe.Notices and\n\t-- on to the real HUD (a no-op without a GunPreviewScreen)\n\tlocal realRangeHud = loader:Require(child(\"Hud\") :: ModuleScript)\n\tloader._cache[child(\"Hud\") :: ModuleScript] = { value = setmetatable({\n\t\tnew = function(gui: any): any\n\t\t\tlocal inner = realRangeHud.new(gui)\n\t\t\treturn setmetatable({\n\t\t\t\tNotice = function(_self: any, text: string?)\n\t\t\t\t\ttable.insert(probe.Notices, text or \"\")\n\t\t\t\t\tinner:Notice(text)\n\t\t\t\tend,\n\t\t\t\tDeny = function(_self: any, text: string)\n\t\t\t\t\ttable.insert(probe.Notices, \"Deny \" .. text)\n\t\t\t\t\tinner:Deny(text)\n\t\t\t\tend,\n\t\t\t}, { __index = inner })\n\t\tend,\n\t}, { __index = realRangeHud }) }\n\tlocal Showroom = loader:Require(Room)\n\tprobe.Showroom = Showroom\n" })
table.insert(H, { "\t\t\t\tt.expect(owned.Log).toEqual({})\n\t\t\tend)\n\t\tend)\n", "\t\t\t\tt.expect(owned.Log).toEqual({})\n\t\t\tend)\n\t\tend)\n\t\tt.it(\"a BUY the lobby drops for its purchase spacing says so, not BUYING... (audit client_ui_lobby#39)\", function()\n\t\t\tlocal dropped = fakeShop(3000, 9000, false)\n\t\t\tdropped.Hooks.Buy = function()\n\t\t\t\t-- LobbyController's buy(entry) inside PURCHASE_SPACING: the sending press goes back to Idle, nothing is sent\n\t\t\t\ttable.insert(dropped.Log, \"Buy\")\n\t\t\t\tdropped.State.Phase = if dropped.State.Phase == \"Confirm\" then \"Idle\" else \"Confirm\"\n\t\t\tend\n\t\t\tinRange(\"InkSniper\", dropped, function(probe)\n\t\t\t\tprobe.RangeHandlers.Action(\"Buy\", true)\n\t\t\t\tprobe.RangeHandlers.Action(\"Buy\", false)\n\t\t\t\tt.expect(dropped.Log).toEqual({ \"Buy\", \"Buy\" })\n\t\t\t\tt.expect(table.find(probe.Notices, \"BUYING...\")).toBeNil()\n\t\t\t\tt.expect(table.find(probe.Notices, \"Deny Please wait a moment\")).never.toBeNil()\n\t\t\tend)\n\t\t\tlocal sent = fakeShop(3000, 9000, false)\n\t\t\tinRange(\"InkSniper\", sent, function(probe)\n\t\t\t\tprobe.RangeHandlers.Action(\"Buy\", true)\n\t\t\t\tprobe.RangeHandlers.Action(\"Buy\", false)\n\t\t\t\tt.expect(sent.State.Phase).toBe(\"Pending\")\n\t\t\t\tt.expect(table.find(probe.Notices, \"BUYING...\")).never.toBeNil()\n\t\t\t\tt.expect(table.find(probe.Notices, \"Deny Please wait a moment\")).toBeNil()\n\t\t\tend)\n\t\tend)\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 38401159 or #src ~= 28183 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 136385188 -> 38401159 live=%d bytes=%d", PATH, sum(now), #now)
