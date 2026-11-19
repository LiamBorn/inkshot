--!strict
--[[
	HudV1Template (2026-10-14, GameplayNew: reference/gameplay_new_live/CHANGES.md) — the specs written for the V1 match
	HUD (the old top bar + top-10 kill bar, the health bar, the weapon plate, the ability bar, the old key column) bind
	the parked V1 template once the live StarterGui.UI.GameplayHUDScreen is the GameplayNew (or, since 2026-10-16, the
	GameplayHUDNew) layout, so the rollback
	(swapping the parked template back) stays tested. Before the swap, and in playtests (ReplicatedStorage.UITemplates,
	no Drafts there), it returns what it was given.
	  HudV1Template(found: Instance?) -> Instance?
]]
local StarterGui = game:GetService("StarterGui")

local PARKED = "GameplayHUDScreen_PreGameplayNew"

return function(found: Instance?): Instance?
	local layout = if found ~= nil then found:GetAttribute("Layout") else nil
	if layout == "GameplayNew" or layout == "GameplayHUDNew" then
		local ui = StarterGui:FindFirstChild("UI")
		local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
		local parked = if drafts ~= nil then drafts:FindFirstChild(PARKED) else nil
		if parked ~= nil and parked:IsA("ScreenGui") then
			return parked
		end
	end
	return found
end
