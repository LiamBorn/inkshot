_G.R6S = _G.R6S or {}
_G.R6S.s_boot = [=====[local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local NAME = "BootOrder.spec"
local SRC = "--!strict\n--[[\n\tAudit/Lobby/BootOrder (audit 2026-11-14, round 6, client_ui_lobby#26; ROUND6.md \"audit-lobby-ui\" 4): the lobby's\n\tearly start is a switch that ships OFF. LobbyController starts once LobbyScreen is bound only while its ModuleScript\n\tcarries the attribute StartEarly = true (the slow-boot playtest: reference/audit_cleanup/audit-lobby-ui/r6); unset =\n\tthe five screen waits in a row, as before. The early path binds the rest through catchUp (the late-screen path).\n]]\n\nlocal StarterPlayer = game:GetService(\"StarterPlayer\")\n\nlocal TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)\n\nlocal Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers\n\nreturn function(t: TestKit.Context)\n\tt.describe(\"Audit/Lobby: the lobby's early start (client_ui_lobby#26)\", function()\n\t\tt.it(\"ships off: the LobbyController ModuleScript has no StartEarly = true\", function()\n\t\t\tlocal module = Controllers:FindFirstChild(\"LobbyController\")\n\t\t\tt.expect(module ~= nil and module:IsA(\"ModuleScript\")).toBe(true)\n\t\t\tt.expect((module :: Instance):GetAttribute(\"StartEarly\") == true).toBe(false)\n\t\tend)\n\n\t\tt.it(\"the early path waits for LobbyScreen only, then binds the rest behind the start through catchUp\", function()\n\t\t\tlocal module = Controllers:FindFirstChild(\"LobbyController\") :: ModuleScript\n\t\t\tlocal source = module.Source\n\t\t\tlocal at = string.find(source, \"script:GetAttribute(\\\"StartEarly\\\") == true\", 1, true)\n\t\t\tt.expect(at ~= nil).toBe(true)\n\t\t\tlocal branch = string.sub(source, at :: number, (at :: number) + 900)\n\t\t\tt.expect(string.find(branch, \"i == 2\", 1, true) == nil).toBe(true) -- the condition comes before the read\n\t\t\tt.expect(string.find(branch, \"task.spawn(function()\", 1, true) ~= nil).toBe(true)\n\t\t\tt.expect(string.find(branch, \"catchUp(rest, restGui)\", 1, true) ~= nil).toBe(true)\n\t\t\tt.expect(string.find(branch, \"bindShowroomScreens(tracker, lobbyGui, binders)\", 1, true) ~= nil).toBe(true)\n\t\t\tt.expect(string.find(branch, \"tracker:Watch()\", 1, true) ~= nil).toBe(true)\n\t\t\tlocal head = string.sub(source, math.max(1, (at :: number) - 120), at :: number)\n\t\t\tt.expect(string.find(head, \"if i == 2 and guis[order[1]] ~= nil and \", 1, true) ~= nil).toBe(true)\n\t\tend)\n\tend)\nend\n"
if sum(SRC) ~= 3020887575 or #SRC ~= 2223 then return "PAYLOAD MISMATCH " .. sum(SRC) end
local fn, err = loadstring(SRC)
if fn == nil then return "COMPILE " .. tostring(err) end
local tests = game.ServerStorage:FindFirstChild("Tests")
local audit = tests:FindFirstChild("Audit")
if audit == nil then audit = Instance.new("Folder") audit.Name = "Audit" audit.Archivable = true audit.Parent = tests end
local lobby = audit:FindFirstChild("Lobby")
if lobby == nil then lobby = Instance.new("Folder") lobby.Name = "Lobby" lobby.Archivable = true lobby.Parent = audit end
local m = lobby:FindFirstChild(NAME)
local made = false
if m == nil then m = Instance.new("ModuleScript") m.Name = NAME m.Archivable = true made = true end
if m.Source ~= SRC then if made then m.Source = SRC else SES:UpdateSourceAsync(m, function() return SRC end) end end
m.Parent = lobby
return string.format("%s %s bytes=%d sum=%d", m:GetFullName(), if made then "created" else "updated", #m.Source, sum(m.Source))
]=====]
local s = _G.R6S.s_boot
local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end
return "s_boot " .. #s .. " " .. h .. " want 3552 2311595457"