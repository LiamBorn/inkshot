-- Shop build swap (lead, 2026-11-04): the Final Shop template goes live as StarterGui.UI.WeaponShopScreen; the Group 364
-- screen is parked as StarterGui.UI.Drafts.WeaponShopScreen_Group364. Run in Edit mode (inline execute_luau). Refuses
-- unless the live screen is the Group 364 one and the Final template is in Drafts. Undo: rollback.lua.
local UI = game.StarterGui:FindFirstChild("UI")
local drafts = UI and UI:FindFirstChild("Drafts")
if UI == nil or drafts == nil then return "refused: StarterGui.UI.Drafts missing" end
local live = UI:FindFirstChild("WeaponShopScreen")
local final = drafts:FindFirstChild("WeaponShopScreen_Final")
if live == nil or not live:IsA("ScreenGui") then return "refused: no live WeaponShopScreen" end
if live:GetAttribute("Version") == "ShopFinal" then return "refused: the Final Shop is already live" end
if not string.find(tostring(live:GetAttribute("Figma")), "Group 364", 1, true) then return "refused: the live screen isn't Group 364: " .. tostring(live:GetAttribute("Figma")) end
if final == nil or not final:IsA("ScreenGui") or final:GetAttribute("Version") ~= "ShopFinal" then return "refused: Drafts.WeaponShopScreen_Final missing or without Version = ShopFinal" end
if drafts:FindFirstChild("WeaponShopScreen_Group364") then return "refused: Drafts.WeaponShopScreen_Group364 already exists" end
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("Shop build: swap the Final Shop live")
local props = { "DisplayOrder", "IgnoreGuiInset", "ResetOnSpawn", "ZIndexBehavior", "ScreenInsets", "Enabled" }
local kept = {}
for _, p in props do kept[p] = (live :: any)[p] end
live.Name = "WeaponShopScreen_Group364"
live.Enabled = false
live:SetAttribute("Note", "Parked 2026-11-04 by the Shop build (rollback: reference/shop/build/lead/rollback.lua)")
live.Parent = drafts
final.Name = "WeaponShopScreen"
for _, p in props do pcall(function() (final :: any)[p] = kept[p] end) end
final.Parent = UI
if rec then CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
local n = #final:GetDescendants()
return "swapped: UI.WeaponShopScreen = Final (" .. n .. " descendants, Version " .. tostring(final:GetAttribute("Version")) .. "), Group 364 parked in Drafts"
