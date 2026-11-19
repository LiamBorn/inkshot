-- v2/template_v2.lua (2026-10-28, hit markers second pass): DamageNumbers' Side switch on the live template.
-- "Left" = beside the enemy's screen-left shoulder (the reference video); "Right" = the other one.
local CHS = game:GetService("ChangeHistoryService")
local Http = game:GetService("HttpService")
local holder = game:GetService("StarterGui").UI.CombatTextScreen.Screen.DamageNumbers
local before = { Side = holder:GetAttribute("Side"), SideNote = holder:GetAttribute("SideNote"), Look = holder:GetAttribute("Look") }
local rec = CHS:TryBeginRecording("Hit markers: DamageNumbers Side switch")
holder:SetAttribute("Side", "Left")
holder:SetAttribute("SideNote", "2026-10-28 (the user: 'have it play on the right or left on the players shoulder'): the Ink look's numbers sit beside the enemy's shoulder. Left = the screen-left shoulder, like the reference video; Right = the other one. Either moves to the other side near the screen's edge. reference/hit_kill_fx/build/CHANGES.md")
if rec then CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
return Http:JSONEncode(before) .. " -> Side " .. tostring(holder:GetAttribute("Side")) .. ", Look " .. tostring(holder:GetAttribute("Look"))
