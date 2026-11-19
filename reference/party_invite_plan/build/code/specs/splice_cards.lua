local function sum(src) local h = 0 for i = 1, #src do h = (h * 31 + string.byte(src, i)) % 4294967296 end return h end
local m = game.ServerStorage.Tests.Audit.Lobby["PartyCards.spec"]
local src = m.Source
if #src ~= 6164 or sum(src) ~= 1637382603 then return "before mismatch " .. #src .. " " .. sum(src) end
local H = {
{ "\tA real PartyScreen binder on a copy of StarterGui.UI.PartyScreen (skips when the template is missing).\n]]", "\tA real PartyScreen binder on a copy of StarterGui.UI.PartyScreen (skips when the template is missing).\n\t(2026-11-17, Party Invite go-live) the same cases run on both designs: the live template and the other one in Drafts\n\t(PartyScreen_PartyUI = the PartyUI rollback, PartyScreen_PartyInvite before the swap), through the dispatcher.\n]]" },
{ "\nlocal function world(): any\n\tlocal ui = StarterGui:FindFirstChild(\"UI\")\n\tlocal live = if ui ~= nil then ui:FindFirstChild(\"PartyScreen\") else nil\n\tif live == nil or not live:IsA(\"ScreenGui\") then", "\n-- \"live\": StarterGui.UI.PartyScreen; \"other\": the other design parked in Drafts\nlocal function source(which: string): Instance?\n\tlocal ui = StarterGui:FindFirstChild(\"UI\")\n\tlocal live = if ui ~= nil then ui:FindFirstChild(\"PartyScreen\") else nil\n\tif which == \"live\" or live == nil then\n\t\treturn live\n\tend\n\tlocal drafts = ui:FindFirstChild(\"Drafts\")\n\tlocal want = if live:GetAttribute(\"Version\") == \"PartyInvite\" then \"PartyScreen_PartyUI\" else \"PartyScreen_PartyInvite\"\n\treturn if drafts ~= nil then drafts:FindFirstChild(want) else nil\nend\n\nlocal function world(which: string): any\n\tlocal live = source(which)\n\tif live == nil or not live:IsA(\"ScreenGui\") then" },
{ "\t})\n\tw.Grid = find(gui, \"Board.InviteColumn.Grid\")\n\tw.State = PartyModel.state(nil, 1)", "\t})\n\tw.Grid = find(gui, \"Board.InviteColumn.Grid\") or find(gui, \"Screen.Board.Grid\")\n\tw.State = PartyModel.state(nil, 1)" },
{ "\n\tt.describe(\"client_ui_lobby#1: invite cards go with their connections\", function()\n\t\tt.it(\"a new list: 20 cards shown and removed leave the connection and instance counts as they were\", function()\n\t\t\tlocal w = world()\n\t\t\tif w == nil then", "\n\tfor _, which in { \"live\", \"other\" } do\n\tt.describe(\"client_ui_lobby#1: invite cards go with their connections (\" .. which .. \" design)\", function()\n\t\tt.it(\"a new list: 20 cards shown and removed leave the connection and instance counts as they were\", function()\n\t\t\tlocal w = world(which)\n\t\t\tif w == nil then" },
{ "\t\t\tfor _, card in old do\n\t\t\t\tt.expect(#card.Connections).toBe(1)\n\t\t\tend", "\t\t\tfor _, card in old do\n\t\t\t\tt.expect(#card.Connections >= 1).toBe(true) -- (PartyInvite: the click + its hover look)\n\t\t\tend" },
{ "\t\tt.it(\"a tab switch, twice: the counts stay where they were\", function()\n\t\t\tlocal w = world()\n\t\t\tif w == nil then", "\t\tt.it(\"a tab switch, twice: the counts stay where they were\", function()\n\t\t\tlocal w = world(which)\n\t\t\tif w == nil then" },
{ "\t\tt.it(\"Destroy lets go of the cards on screen too\", function()\n\t\t\tlocal w = world()\n\t\t\tif w == nil then", "\t\tt.it(\"Destroy lets go of the cards on screen too\", function()\n\t\t\tlocal w = world(which)\n\t\t\tif w == nil then" },
{ "\t\tt.it(\"a card's click still reaches the controller (INVITE)\", function()\n\t\t\tlocal w = world()\n\t\t\tif w == nil then", "\t\tt.it(\"a card's click still reaches the controller (INVITE)\", function()\n\t\t\tlocal w = world(which)\n\t\t\tif w == nil then" },
{ "\t\tend)\n\tend)\nend\n", "\t\tend)\n\tend)\n\tend\nend\n" },
}
for i, pair in H do
  local a, b = string.find(src, pair[1], 1, true)
  if not a or string.find(src, pair[1], b + 1, true) then return "hunk " .. i .. " not unique" end
  src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, b + 1)
end
if #src ~= 7037 or sum(src) ~= 1262970577 then return "after mismatch " .. #src .. " " .. sum(src) end
local fn, err = loadstring(src)
if not fn then return "compile error: " .. tostring(err) end
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("splice " .. m.Name)
local ok, e = pcall(function() game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return src end) end)
if rec then CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel) end
if not ok then return "write failed: " .. tostring(e) end
return m:GetFullName() .. " " .. #m.Source .. " " .. sum(m.Source) .. " (want 7037 1262970577)"
