-- Undoes lit_rest.lua (2026-11-03): LitRest back to the value kept in LitRestBefore (D1 "Loadout"). DRY = true only reports.
local DRY = true
local gui = game:GetService("StarterGui").UI:FindFirstChild("LobbyScreen")
assert(gui ~= nil and gui:GetAttribute("Version") == "LobbyHUDNewPolished", "UI.LobbyScreen is not the LobbyHUDNewPolished template")
local before = gui:GetAttribute("LitRestBefore")
assert(type(before) == "string", "no LitRestBefore on the template")
if DRY then
	return "DRY RUN ok: LitRest " .. tostring(gui:GetAttribute("LitRest")) .. " -> " .. before
end
gui:SetAttribute("LitRest", before)
gui:SetAttribute("LitRestBefore", nil)
return "undone: LitRest -> " .. before
