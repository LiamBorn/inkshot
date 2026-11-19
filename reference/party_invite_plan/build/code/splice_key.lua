local function sum(src) local h = 0 for i = 1, #src do h = (h * 31 + string.byte(src, i)) % 4294967296 end return h end
local m = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController.PartyInviteScreen
local src = m.Source
if #src ~= 47056 or sum(src) ~= 956035856 then return "before mismatch " .. #src .. " " .. sum(src) end
local H = {
{ "\t\tlocal platform = if mem then deviceOf(mem.UserId, mem.Me) else nil\n\t\tlocal key = tostring(platform) .. \"|\" .. (if s.Name then s.Name.Text else \"\") .. \"|\" .. tostring(s.Btn.AbsoluteSize)\n\t\tif key == s.DeviceKey then", "\t\tlocal platform = if mem then deviceOf(mem.UserId, mem.Me) else nil\n\t\t-- (the name's measured width too: Luckiest Guy loads after the first layout, live 2026-11-17)\n\t\tlocal key = tostring(platform) .. \"|\" .. (if s.Name then s.Name.Text .. \"|\" .. tostring(s.Name.TextBounds) else \"\") .. \"|\"\n\t\t\t.. tostring(s.Btn.AbsoluteSize)\n\t\tif key == s.DeviceKey then" },
}
for i, pair in H do
  local a, b = string.find(src, pair[1], 1, true)
  if not a or string.find(src, pair[1], b + 1, true) then return "hunk " .. i .. " not unique" end
  src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, b + 1)
end
if #src ~= 47194 or sum(src) ~= 2246913504 then return "after mismatch " .. #src .. " " .. sum(src) end
local fn, err = loadstring(src)
if not fn then return "compile error: " .. tostring(err) end
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("splice " .. m.Name)
local ok, e = pcall(function() game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return src end) end)
if rec then CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel) end
if not ok then return "write failed: " .. tostring(e) end
return m:GetFullName() .. " " .. #m.Source .. " " .. sum(m.Source) .. " (want 47194 2246913504)"
