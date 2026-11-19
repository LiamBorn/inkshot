-- How StarterGui.UI.Drafts.LoadoutScreen_Group357 became the live StarterGui.UI.LoadoutScreen (2026-10-05),
-- as run in Studio (Edit mode, execute_luau; one undo step). The scripts were pushed separately (CHANGES.md).
local CHS = game:GetService("ChangeHistoryService")
local UI = game.StarterGui.UI
local drafts = UI.Drafts
local new = drafts:FindFirstChild("LoadoutScreen_Group357")
local old = UI:FindFirstChild("LoadoutScreen")
assert(new and old, "missing a screen")
assert(drafts:FindFirstChild("LoadoutScreen_Group326") == nil, "backup name taken")

local rec = CHS:TryBeginRecording("Make Group 357 the live LoadoutScreen")
local screen = new.Screen
-- the title section moves with the whole content under Roblox's top bar ("Header" is a lone top element for
-- Lobby/LobbyLayout.spec)
screen.Header.Name = "Heading"
local loadouts = screen.Loadouts
-- every card / EDIT button carries the same parts: DropShadow + Glow (transparent unless selected) and an Outline
local function shadows(button: Instance)
	local drop, glow
	for _, c in button:GetChildren() do
		if c.ClassName == "UIShadow" then
			if (c :: any).BlurRadius.Offset > 0 then glow = c else drop = c end
		end
	end
	return drop, glow
end
local function prepare(prefix: string, selectedIndex: number)
	local _, glowTemplate = shadows(loadouts[prefix .. selectedIndex .. "Btn"])
	assert(glowTemplate, prefix .. " selected look has no glow")
	for i = 1, 4 do
		local b = loadouts[prefix .. i .. "Btn"]
		local drop, glow = shadows(b)
		if drop then drop.Name = "DropShadow" end
		if glow then
			glow.Name = "Glow"
		else
			local copy = glowTemplate:Clone()
			copy.Name = "Glow"
			copy.Transparency = 1 -- the normal look: no glow
			copy.Parent = b
		end
	end
end
prepare("Loadout", 2)
prepare("Edit", 2)
-- Edit1Btn had no Outline in Figma (Edit2-4 do): the same faint rim as Edit3
if loadouts.Edit1Btn:FindFirstChild("Outline") == nil then
	loadouts.Edit3Btn.Outline:Clone().Parent = loadouts.Edit1Btn
end
-- swap: Group 326 parked in Drafts, Group 357 live under the registered name
old.Name = "LoadoutScreen_Group326"
old.Parent = drafts
old:SetAttribute("Note", "Backup of the live loadout screen before 2026-10-05 (Figma Group 326). Not used by the game; LobbyController's LoadoutScreen binder still binds it (rollback).")
new.Name = "LoadoutScreen"
new.Enabled = old.Enabled
new.Parent = UI
if rec then CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
