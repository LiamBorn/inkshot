-- audit-gameplay Round 6 preflight (read only, detached instances): batch B goes only if IgnoreGuiInset and
-- ScreenInsets map both ways as drafted; also the helpers and the 11 bases.
local out = {}
local g = Instance.new("ScreenGui")
g.ScreenInsets = Enum.ScreenInsets.None
local a = g.IgnoreGuiInset == true
g.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
local b = g.IgnoreGuiInset == false
g.IgnoreGuiInset = true
local c = g.ScreenInsets == Enum.ScreenInsets.None
g.IgnoreGuiInset = false
local d = g.ScreenInsets == Enum.ScreenInsets.CoreUISafeInsets
g:Destroy()
table.insert(out, "INSETS " .. (if a and b and c and d then "OK" else string.format("DIFFERENT %s %s %s %s", tostring(a), tostring(b), tostring(c), tostring(d))))
local DT = game.ServerStorage.DevTools
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
table.insert(out, "AgEdit " .. (if DT:FindFirstChild("AgEdit") then tostring(sum(DT.AgEdit.Value)) else "nil") .. " AgSpecRun " .. (if DT:FindFirstChild("AgSpecRun") then tostring(sum(DT.AgSpecRun.Value)) else "nil"))
local C = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local same, other = 0, {}
for _, row in {
	{ game.ReplicatedStorage.Shared.Weapons.WorldQuery, 4066067520, "WorldQuery" },
	{ C.BaseFieldController, 757922088, "BaseFieldController" },
	{ C.CharacterController, 3556777164, "CharacterController" },
	{ C.DisplaySettingsController.FpsCounter, 2945488971, "FpsCounter" },
	{ C.MapController.MapView, 3247639568, "MapView" },
	{ C.MapController.MinimapView, 1752809827, "MinimapView" },
	{ C.MatchTripController, 1844389971, "MatchTripController" },
	{ C.MovementController.DebugOverlay, 2607639700, "DebugOverlay" },
	{ C.PaintController, 4224271824, "PaintController" },
	{ C.RankedController.RankedPanel, 2960819778, "RankedPanel" },
	{ C.WeaponController, 3502172708, "WeaponController" },
} do
	local got = sum(row[1].Source)
	if got == row[2] then same += 1 else table.insert(other, row[3] .. " " .. got) end
end
table.insert(out, string.format("BASES %d of 11", same) .. (if #other > 0 then " OTHER " .. table.concat(other, ", ") else ""))
for _, n in { "QueryWatch.spec", "ModernApis.spec", "RequireCycles.spec" } do
	if game.ServerStorage.Tests.Audit.Gameplay:FindFirstChild(n) then table.insert(out, "EXISTS " .. n) end
end
return table.concat(out, "\n")
