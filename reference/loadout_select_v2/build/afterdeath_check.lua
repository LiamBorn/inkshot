-- LoadoutSelect v2: the after-death check (Client datamodel, Studio in front). Three short calls, each pasted as one
-- execute_luau, with a screen_capture right after the first two in the same tool batch (play captures lag otherwise):
--   A  kill the player, wait until the controller shows the screen with its keys live (Session.Hidden == false)
--   B  E (the next slot with a choice), then key 1 (its first card)
--   C  wait for the lock and the respawn; times against the death in server time; the record's weapons
-- Every call writes its log to the LocalPlayer attribute LS2Check (read it if a call times out).

-- ===== A =====
local player = game:GetService("Players").LocalPlayer
local RS = game:GetService("ReplicatedStorage")
local ac = player.PlayerScripts:FindFirstChild("AdminController", true)
local bridge = player.PlayerScripts:FindFirstChild("EquipController", true).DevBridge
local rec = RS.Combatants:FindFirstChild(tostring(player:GetAttribute("CombatantId")))
local t0 = os.clock()
while rec:GetAttribute("Alive") ~= true and os.clock() - t0 < 10 do task.wait(0.1) end
task.wait(0.5)
ac.DevBridge:Invoke("Open")
ac.DevBridge:Invoke("Type", "kill " .. player.Name)
ac.DevBridge:Invoke("Run")
ac.DevBridge:Invoke("Close")
local death
t0 = os.clock()
while os.clock() - t0 < 8 do
	if death == nil and rec:GetAttribute("Alive") == false then death = workspace:GetServerTimeNow() end
	local st = bridge:Invoke("State")
	if st.View and st.View.Open and st.View.Shown and st.Session and st.Session.Hidden == false then break end
	task.wait(0.03)
end
player:SetAttribute("LS2Death", death)
local st = bridge:Invoke("State")
local line = string.format("A: keys live %.2f s after the death (hidden=%s) | slots %s | stroke %s | selected %s | RespawnAt +%.2f s",
	workspace:GetServerTimeNow() - (death or 0), tostring(st.Session and st.Session.Hidden), table.concat(st.View.Slots, "|"),
	tostring(st.View.StrokeStep), tostring(st.View.Selected), (rec:GetAttribute("RespawnAt") or 0) - (death or 0))
player:SetAttribute("LS2Check", line)
return line

-- ===== B =====
-- local player = game:GetService("Players").LocalPlayer
-- local bridge = player.PlayerScripts:FindFirstChild("EquipController", true).DevBridge
-- local death = player:GetAttribute("LS2Death")
-- bridge:Invoke("Key", "E")
-- task.wait(0.15)
-- local v = bridge:Invoke("State").View
-- local a = string.format("%.2f s: E -> stroke %s, cards %s, selected %s", workspace:GetServerTimeNow() - death, tostring(v.StrokeStep), table.concat(v.Cards, ","), tostring(v.Selected))
-- bridge:Invoke("Key", "One")
-- task.wait(0.15)
-- v = bridge:Invoke("State").View
-- local b = string.format("%.2f s: key 1 -> slots %s, stroke %s", workspace:GetServerTimeNow() - death, table.concat(v.Slots, "|"), tostring(v.StrokeStep))
-- player:SetAttribute("LS2Check", a .. "\n" .. b)
-- return a .. "\n" .. b

-- ===== C =====
-- (wait for the lock + respawn; see the build record for the version that ran)
