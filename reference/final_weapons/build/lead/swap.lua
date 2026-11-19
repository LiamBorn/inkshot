-- FinalWeapons swap (lead, 2026-11-04). Run inline in execute_luau (Edit). Local HTTP is blocked, so paste it whole.
-- Puts the imported template (StarterGui.UI.Drafts.WeaponsScreen_Import.Final, by wf-import) into the live
-- StarterGui.UI.WeaponsScreen as `Final` and turns the design on (gui attribute Design = "Final"); the dispatcher then
-- binds WeaponsScreenFinal (a failure warns once and falls back to the Minimal frame). The Minimal and Screen frames stay
-- in the ScreenGui as the rollback (rollback.lua). Refuses to run twice, and refuses when a piece is missing.
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local drafts = UI:FindFirstChild("Drafts")
local src = drafts and drafts:FindFirstChild("WeaponsScreen_Import")
local final = src and src:FindFirstChild("Final")
local gui = UI:FindFirstChild("WeaponsScreen")
local lc = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController
local problems = {}
if final == nil or not final:IsA("GuiObject") then table.insert(problems, "no Drafts.WeaponsScreen_Import.Final") end
if gui == nil or not gui:IsA("ScreenGui") then table.insert(problems, "no live UI.WeaponsScreen") end
if gui ~= nil and gui:FindFirstChild("Final") ~= nil then table.insert(problems, "UI.WeaponsScreen already has a Final frame") end
if lc.Screens:FindFirstChild("WeaponsScreenFinal") == nil then table.insert(problems, "no LobbyController.Screens.WeaponsScreenFinal yet") end
if lc:FindFirstChild("WeaponsFinalLayout") == nil then table.insert(problems, "no LobbyController.WeaponsFinalLayout yet") end
if #problems > 0 then
	return "swap refused: " .. table.concat(problems, "; ")
end
local copy = (final :: GuiObject):Clone()
copy.Name = "Final"
copy.Parent = gui
gui:SetAttribute("Design", "Final")
gui:SetAttribute("FinalFigma", "1639:2455 FinalWeapons (board Base Color 1639:2456)")
gui:SetAttribute("FinalNote", "FinalWeapons runtime template, swapped in 2026-11-04 from Drafts.WeaponsScreen_Import by reference/final_weapons/build/lead/swap.lua; rollback.lua sets Design = Minimal")
local n = 0
for _ in copy:GetDescendants() do n += 1 end
return string.format("swapped: UI.WeaponsScreen.Final (%d descendants), Design = %s", n, tostring(gui:GetAttribute("Design")))
