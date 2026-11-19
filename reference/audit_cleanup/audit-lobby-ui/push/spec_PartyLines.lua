local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local NAME = "PartyLines.spec"
local SRC = "--!strict\n--[[\n\tAudit/Lobby/PartyLines (2026-11-13, round 4 item 1; reference/audit_cleanup/audit-lobby-ui/CHANGES.md \"Round 4\"):\n\taudit-server's party refusal TargetLoading (an invite to a player whose profile is still loading) reads its own line\n\tthrough PartyModel.refusal, the path the party toast's News uses, instead of the generic fallback; unknown codes keep\n\tthe fallback. PartyController asks IsFriendsWithAsync, with the deprecated IsFriendsWith only as its fallback.\n]]\n\nlocal StarterPlayer = game:GetService(\"StarterPlayer\")\n\nlocal TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)\n\nlocal PartyControllerModule = StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController\nlocal PartyModel = require(PartyControllerModule.PartyModel) :: any\n\nreturn function(t: TestKit.Context)\n\tt.describe(\"party lines (round 4)\", function()\n\t\tt.it(\"TargetLoading has its own line, with the name in it\", function()\n\t\t\tt.expect(PartyModel.refusal(\"TargetLoading\", \"Ana\")).toBe(\"Ana is still loading in: invite again in a moment\")\n\t\t\tt.expect(PartyModel.refusal(\"NotARealCode\", \"Ana\")).toBe(\"Couldn't invite Ana\") -- unknown codes: the fallback\n\t\tend)\n\t\tt.it(\"PartyController asks IsFriendsWithAsync, the deprecated call only after it\", function()\n\t\t\tlocal src = (PartyControllerModule :: ModuleScript).Source\n\t\t\tlocal async = string.find(src, \":IsFriendsWithAsync(\", 1, true)\n\t\t\tlocal old = string.find(src, \":IsFriendsWith(\", 1, true)\n\t\t\tt.expect(async ~= nil).toBe(true)\n\t\t\tt.expect(old == nil or (async ~= nil and old > async)).toBe(true)\n\t\tend)\n\tend)\nend\n"
if sum(SRC) ~= 3834083168 or #SRC ~= 1586 then return "PAYLOAD MISMATCH " .. sum(SRC) end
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
