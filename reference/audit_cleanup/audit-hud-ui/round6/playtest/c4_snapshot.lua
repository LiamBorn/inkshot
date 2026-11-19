-- Client: the gates (MatchHud Inspect via UIController.DevBridge) + the screens + the death timing
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local p = Players.LocalPlayer
local gui = p.PlayerGui
local C = p.PlayerScripts.Client.Controllers
local v = C.UIController.DevBridge:Invoke("Inspect")
local function flat(t, depth)
	if type(t) ~= "table" then
		return tostring(t)
	end
	if depth <= 0 then
		return "{..}"
	end
	local parts = {}
	for k, x in t do
		table.insert(parts, tostring(k) .. "=" .. flat(x, depth - 1))
	end
	table.sort(parts)
	return "{" .. table.concat(parts, ", ") .. "}"
end
local sp = v.Splatted
local lobby = if sp and sp.View then sp.View.Lobby else nil
local id = p:GetAttribute("CombatantId")
local rec = RS.Combatants:FindFirstChild(tostring(id))
local hist = v.History or {}
local tail = {}
for i = math.max(1, #hist - 10), #hist do
	table.insert(tail, tostring(hist[i]))
end
local function enabled(name)
	local g = gui:FindFirstChild(name)
	return if g == nil then "none" elseif g:IsA("ScreenGui") then tostring(g.Enabled) else g.ClassName
end
local sel = GuiService.SelectedObject
return table.concat({
	string.format("serverNow=%.2f alive=%s readyAt=%s respawnAt=%s deployed=%s phase=%s", workspace:GetServerTimeNow(), tostring(rec and rec:GetAttribute("Alive")), tostring(rec and rec:GetAttribute("RespawnReadyAt")), tostring(rec and rec:GetAttribute("RespawnAt")), tostring(p:GetAttribute("Deployed")), tostring(RS:GetAttribute("MatchPhase"))),
	"HudAllowed=" .. tostring(v.HudAllowed) .. " HudHidden=" .. tostring(v.HudHidden) .. " LastPill=" .. tostring(v.InspectPill and v.InspectPill.LastPill),
	"Respawn=" .. flat(v.Respawn, 1),
	"Splatted.Showing=" .. tostring(sp and sp.Showing) .. " Lobby=" .. flat(lobby, 1),
	"Row=" .. flat(v.Lobby, 1),
	"Screens: Equip=" .. enabled("EquipScreen") .. " Splatted=" .. enabled("SplattedScreen") .. " Backdrop=" .. enabled("EquipBackdropDim") .. " sel=" .. (if sel then sel:GetFullName() else "nil"),
	"Keys: " .. tostring(gui:GetAttribute("LeaveProbeKeys")),
	"History tail: " .. table.concat(tail, " ; "),
	"LeaveCover=" .. tostring(p:GetAttribute("LeaveCover")),
}, "\n")
