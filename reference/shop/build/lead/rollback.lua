-- Shop build rollback (lead, 2026-11-04): puts the Group 364 screen back as StarterGui.UI.WeaponShopScreen and parks the
-- Final Shop as StarterGui.UI.Drafts.WeaponShopScreen_Final. No code change: the dispatcher binds V1 again, the SHOP tab
-- goes back to "The Shop is on its way" (LobbyController.shopFinal() is false). Run in Edit mode (inline execute_luau).
local UI = game.StarterGui:FindFirstChild("UI")
local drafts = UI and UI:FindFirstChild("Drafts")
if UI == nil or drafts == nil then return "refused: StarterGui.UI.Drafts missing" end
local live = UI:FindFirstChild("WeaponShopScreen")
local parked = drafts:FindFirstChild("WeaponShopScreen_Group364")
if live == nil or live:GetAttribute("Version") ~= "ShopFinal" then return "refused: the live WeaponShopScreen isn't the Final Shop" end
if parked == nil or not parked:IsA("ScreenGui") then return "refused: Drafts.WeaponShopScreen_Group364 missing" end
if drafts:FindFirstChild("WeaponShopScreen_Final") then return "refused: Drafts.WeaponShopScreen_Final already exists" end
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("Shop build: roll back to the Group 364 shop")
live.Name = "WeaponShopScreen_Final"
live.Enabled = false
live.Parent = drafts
parked.Name = "WeaponShopScreen"
parked:SetAttribute("Note", nil)
parked.Parent = UI
if rec then CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
return "rolled back: UI.WeaponShopScreen = Group 364, the Final Shop parked as Drafts.WeaponShopScreen_Final"
