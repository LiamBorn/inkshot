local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local NAME = "ShopReasons.spec"
local SRC = "--!strict\n--[[\n\tAudit/Lobby/ShopReasons (2026-11-12; reference/audit_cleanup/audit-lobby-ui/CHANGES.md): audit-server's StoreService\n\trefusal \"BalanceFull\" (server_meta #29: a coin / gem pack that would pass the balance cap is refused before its prompt)\n\treads the Shop page's existing Full line, not the generic \"Purchase didn't go through\" (the lead: no new wording).\n]]\n\nlocal StarterPlayer = game:GetService(\"StarterPlayer\")\n\nlocal TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)\n\nlocal ShopView = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController.ShopView) :: any\n\nreturn function(t: TestKit.Context)\n\tt.describe(\"StoreService's BalanceFull on the Shop page\", function()\n\t\tt.it(\"reads the page's Full line, the same words as Full\", function()\n\t\t\tt.expect(ShopView.pageReasonText(\"BalanceFull\")).toBe(ShopView.PageReasons.Full)\n\t\t\tt.expect(ShopView.pageReasonText(\"BalanceFull\") ~= ShopView.Reasons.Failed).toBe(true)\n\t\tend)\n\n\t\tt.it(\"leaves the other reasons as they were\", function()\n\t\t\tt.expect(ShopView.pageReasonText(\"Full\")).toBe(ShopView.PageReasons.Full)\n\t\t\tt.expect(ShopView.pageReasonText(\"TryAgain\")).toBe(ShopView.Reasons.TryAgain)\n\t\t\tt.expect(ShopView.pageReasonText(\"SomethingNew\")).toBe(ShopView.Reasons.Failed)\n\t\tend)\n\tend)\nend\n"
if sum(SRC) ~= 1574280040 or #SRC ~= 1297 then return "PAYLOAD MISMATCH " .. sum(SRC) end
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
