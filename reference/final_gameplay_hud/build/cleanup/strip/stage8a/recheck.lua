-- stage 8a pre-push re-check after the 12:52Z Studio drop (read-only, Edit DataModel): stages 5-7 still at their after
-- sums, the 7 PUSH scripts still at their before sums, the template's attributes / descendant count, and the FinalV2
-- parts 8a's NOTES assume (no Screen.Top, KeyBar = 4 buttons and no "HudMotion" UIScale, ...).
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local SS = game:GetService("ServerStorage")
local SPS = game:GetService("StarterPlayer").StarterPlayerScripts
local Screens = SPS.Client.Controllers.UIController.MatchHud.Screens
local SES = game:GetService("ScriptEditorService")
local rows = {}
local function chk(label, inst, len, h)
	if inst == nil then table.insert(rows, label .. " MISSING") return end
	local s = SES:GetEditorSource(inst)
	local L, H = #s, sum(s)
	table.insert(rows, string.format("%s %d/%d %s", label, L, H, (L == len and H == h) and "ok" or "CHANGED"))
end
-- stages 5-7 (after sums)
chk("s5 TouchLayout.spec", SS.Tests.CrossPlatform:FindFirstChild("TouchLayout.spec"), 54493, 1584677543)
chk("s5 GameplayHUDNew.spec", SS.Tests.Hud:FindFirstChild("GameplayHUDNew.spec"), 34316, 231787056)
chk("s5 Trythis", Screens.GameplayHUDNew:FindFirstChild("Trythis"), 32267, 3206988191)
chk("s5 GameplayHUDNew", Screens:FindFirstChild("GameplayHUDNew"), 56404, 1388029802)
chk("s6 StripFeed", Screens.GameplayScreen:FindFirstChild("StripFeed"), 62109, 3442996267)
chk("s7 FinalAnnounce.spec (lead edits since: CHANGED expected)", SS.Tests.Hud:FindFirstChild("FinalAnnounce.spec"), 76104, 2615235951)
chk("s7 HudPolish.spec", SS.Tests.Hud:FindFirstChild("HudPolish.spec"), 34843, 2055906318)
chk("s7 QuestBurst.spec", SS.Tests.Quests:FindFirstChild("QuestBurst.spec"), 26556, 891649413)
local CT
for _, d in SPS:GetDescendants() do if d.Name == "CombatTextScreen" and d:IsA("LuaSourceContainer") then CT = d break end end
chk("lead CombatTextScreen", CT, 81632, 3385503964)
-- the 7 PUSH scripts (before sums; s6 StripFeed.spec, s7 HudRedesignCallouts.spec and s7 HudCallouts are among them)
chk("8a HudRedesignAim.spec", SS.Tests.Hud:FindFirstChild("HudRedesignAim.spec"), 13801, 2348184429)
chk("8a HudRedesignCallouts.spec", SS.Tests.Hud:FindFirstChild("HudRedesignCallouts.spec"), 27256, 3762360260)
chk("8a HudScreens.spec", SS.Tests.Hud:FindFirstChild("HudScreens.spec"), 71847, 143902306)
chk("8a StripFeed.spec", SS.Tests.Hud:FindFirstChild("StripFeed.spec"), 49204, 1115574945)
chk("8a FeedLook", Screens.GameplayScreen:FindFirstChild("FeedLook"), 12272, 1280727841)
chk("8a GameplayScreen", Screens:FindFirstChild("GameplayScreen"), 228640, 2929813250)
chk("8a HudCallouts", Screens:FindFirstChild("HudCallouts"), 60864, 3305414927)
-- the template
local t = game:GetService("StarterGui").UI:FindFirstChild("GameplayHUDScreen")
local pt = 0
for _, d in t:GetDescendants() do if string.sub(d.Name, 1, 3) == "PT_" then pt += 1 end end
local S = t:FindFirstChild("Screen")
local function kid(parent, name) return parent and parent:FindFirstChild(name) end
local function names(parent)
	if parent == nil then return "nil" end
	local out = {}
	for _, c in parent:GetChildren() do table.insert(out, c.Name .. ":" .. c.ClassName) end
	table.sort(out)
	return table.concat(out, ",")
end
local x, kf, cf, gs, kb = kid(S, "Crosshair"), kid(S, "KillFeed"), kid(S, "CoinFeed"), kid(S, "GunSlots"), kid(S, "KeyBar")
table.insert(rows, string.format("template desc=%d Design=%s Layout=%s Version=%s Redesign=%s MotionStyle=%s AmmoCount=%s PT_=%d",
	#t:GetDescendants(), tostring(t:GetAttribute("Design")), tostring(t:GetAttribute("Layout")), tostring(t:GetAttribute("Version")),
	tostring(t:GetAttribute("Redesign")), tostring(t:GetAttribute("MotionStyle")), tostring(t:GetAttribute("AmmoCount")), pt))
table.insert(rows, string.format("CrosshairStyle=%s CoinFeed.Style=%s SlotStyle=%s KillFeed=%s/%s KillBanner=%s SpecialPrompt=%s",
	tostring(x and x:GetAttribute("CrosshairStyle")), tostring(cf and cf:GetAttribute("Style")), tostring(gs and gs:GetAttribute("SlotStyle")),
	tostring(kf and kf:GetAttribute("FeedStyle")), tostring(kf and kf:GetAttribute("FeedAnchor")),
	tostring(kid(S, "KillBanner") ~= nil), tostring(kid(S, "SpecialPrompt") ~= nil)))
local absent = {}
for _, n in { "Top", "Loadout", "HealthBar", "Controls", "WeaponPanel", "Killstreak", "InkTank", "ReloadBar" } do
	if kid(S, n) then table.insert(absent, n .. " PRESENT") end
end
table.insert(rows, "8a assumed absent under Screen: " .. (if #absent == 0 then "all absent" else table.concat(absent, ", ")))
table.insert(rows, "KeyBar: " .. names(kb))
local hm = {}
if kb then for _, d in kb:GetDescendants() do if d:IsA("UIScale") then table.insert(hm, d:GetFullName():gsub("^.-KeyBar%.", "") .. "") end end end
table.insert(rows, "KeyBar UIScales: " .. (if #hm == 0 then "none" else table.concat(hm, ", ")))
table.insert(rows, "KillFeed: " .. names(kf))
table.insert(rows, "Crosshair: " .. names(x))
table.insert(rows, "Actions: " .. names(kid(S, "Actions")))
table.insert(rows, string.format("ModeLabel.Mode=%s ToastSlot=%s Minimap.MapStyle=%s Announce=%s",
	tostring(kid(kid(S, "ModeLabel"), "Mode") ~= nil), tostring(kid(S, "ToastSlot") ~= nil),
	tostring(kid(S, "Minimap") and kid(S, "Minimap"):GetAttribute("MapStyle")), tostring(kid(S, "Announce") ~= nil)))
table.insert(rows, "V1 parts feeding live code: InkTank.Fill=" .. tostring(kid(kid(x, "InkTank"), "Fill") ~= nil)
	.. " Points.Label=" .. tostring(kid(kid(x, "Points"), "Label") ~= nil)
	.. " ReloadKey.Keycap=" .. tostring(kid(kid(kid(S, "Actions"), "ReloadKey"), "Keycap") ~= nil)
	.. " ModeLabel=" .. tostring(kid(S, "ModeLabel") ~= nil))
local left = {}
for _, svc in { workspace, game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"), game:GetService("StarterGui") } do
	for _, d in svc:GetChildren() do if string.sub(d.Name, 1, 3) == "PT_" or string.find(d.Name, "^Spec") then table.insert(left, d:GetFullName()) end end
end
table.insert(rows, "leftovers: " .. (if #left == 0 then "none" else table.concat(left, ", ")))
return table.concat(rows, "\n")
