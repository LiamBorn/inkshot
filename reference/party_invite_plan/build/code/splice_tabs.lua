local function sum(src) local h = 0 for i = 1, #src do h = (h * 31 + string.byte(src, i)) % 4294967296 end return h end
local m = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController.PartyInviteScreen
local src = m.Source
if #src ~= 45747 or sum(src) ~= 1666013192 then return "before mismatch " .. #src .. " " .. sum(src) end
local H = {
{ "})\n-- M5 the tabs: the selected one white with navy words, the other dark with white words + their shadow\nPartyInviteScreen.Tabs = table.freeze({\n\tSelected = table.freeze({ Plate = rgb(255, 255, 255), Text = rgb(8, 11, 74), Shadow = false }),\n\tIdle = table.freeze({ Plate = rgb(10, 5, 20), Text = rgb(255, 255, 255), Shadow = true }),\n})", "})\n-- M5 the tabs: the selected one white (its PlateOn picture) with navy words, the other dark at 42 % (Plate) with white\n-- words + their shadow; the two pictures cross-fade\nPartyInviteScreen.Tabs = table.freeze({\n\tSelected = table.freeze({ On = true, Text = rgb(8, 11, 74), Shadow = false }),\n\tIdle = table.freeze({ On = false, Text = rgb(255, 255, 255), Shadow = true }),\n})" },
{ "\t\tlocal label = tab:FindFirstChild(\"Label\")\n\t\ttabLook[name] = { Plate = tab:FindFirstChild(\"Plate\"), Text = if label then label:FindFirstChild(\"Text\") else nil,\n\t\t\tShadow = if label then label:FindFirstChild(\"Shadow\") else nil }", "\t\tlocal label = tab:FindFirstChild(\"Label\")\n\t\ttabLook[name] = { Plate = tab:FindFirstChild(\"Plate\"), PlateOn = tab:FindFirstChild(\"PlateOn\"),\n\t\t\tText = if label then label:FindFirstChild(\"Text\") else nil,\n\t\t\tShadow = if label then label:FindFirstChild(\"Shadow\") else nil }" },
{ "\t\t\tlocal look = if name == self.Tab then PartyInviteScreen.Tabs.Selected else PartyInviteScreen.Tabs.Idle\n\t\t\tif parts.Plate ~= nil then\n\t\t\t\tif seconds > 0 then\n\t\t\t\t\ttween(parts.Plate, seconds, CUBIC, OUT, { ImageColor3 = look.Plate })\n\t\t\t\telse\n\t\t\t\t\tparts.Plate.ImageColor3 = look.Plate\n\t\t\t\tend", "\t\t\tlocal look = if name == self.Tab then PartyInviteScreen.Tabs.Selected else PartyInviteScreen.Tabs.Idle\n\t\t\tfor _, pair in { { parts.PlateOn, if look.On then 0 else 1 }, { parts.Plate, if look.On then 1 else 0 } } do\n\t\t\t\tlocal plate, goal = pair[1], pair[2]\n\t\t\t\tif plate ~= nil then\n\t\t\t\t\tif seconds > 0 then\n\t\t\t\t\t\ttween(plate, seconds, CUBIC, OUT, { ImageTransparency = goal })\n\t\t\t\t\telse\n\t\t\t\t\t\tplate.ImageTransparency = goal\n\t\t\t\t\tend\n\t\t\t\tend" },
}
for i, pair in H do
  local a, b = string.find(src, pair[1], 1, true)
  if not a or string.find(src, pair[1], b + 1, true) then return "hunk " .. i .. " not unique" end
  src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, b + 1)
end
if #src ~= 45981 or sum(src) ~= 1762935114 then return "after mismatch " .. #src .. " " .. sum(src) end
local fn, err = loadstring(src)
if not fn then return "compile error: " .. tostring(err) end
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("splice " .. m.Name)
local ok, e = pcall(function() game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return src end) end)
if rec then CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel) end
if not ok then return "write failed: " .. tostring(e) end
return m:GetFullName() .. " " .. #m.Source .. " " .. sum(m.Source) .. " (want 45981 1762935114)"
