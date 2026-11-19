-- read-only: live facts for the dead-spec triage (audit-hud-ui, 11-13)
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local function resolve(path)
	local segs = string.split(path, ".")
	local cur = game
	local i = 1
	while i <= #segs do
		local found = nil
		for j = #segs, i, -1 do
			local child = cur:FindFirstChild(table.concat(segs, ".", i, j))
			if child ~= nil then
				found = child
				i = j + 1
				break
			end
		end
		if found == nil then
			return nil
		end
		cur = found
	end
	return cur
end
local out = {}
local ATTRS = { "Design", "Version", "Layout", "Spawn", "Look", "Style", "MotionStyle", "Bound" }
local function attrs(inst)
	local t = {}
	for _, a in ATTRS do
		local v = inst:GetAttribute(a)
		if v ~= nil then
			table.insert(t, a .. "=" .. tostring(v))
		end
	end
	return table.concat(t, " ")
end
local ui = game.StarterGui:FindFirstChild("UI")
table.insert(out, "UI:")
for _, c in ui:GetChildren() do
	if c.Name ~= "Drafts" then
		table.insert(out, "  " .. c.Name .. " [" .. c.ClassName .. "] " .. attrs(c))
	end
end
local drafts = ui:FindFirstChild("Drafts")
local names = {}
for _, c in (if drafts then drafts:GetChildren() else {}) do
	table.insert(names, c.Name .. (if attrs(c) ~= "" then "{" .. attrs(c) .. "}" else ""))
end
table.sort(names)
table.insert(out, "Drafts (" .. #names .. "): " .. table.concat(names, ", "))
local ss = {}
for _, c in game.ServerStorage:GetChildren() do
	table.insert(ss, c.Name .. "[" .. c.ClassName .. "]")
end
table.sort(ss)
table.insert(out, "ServerStorage: " .. table.concat(ss, ", "))
local SPECS = {{"ServerStorage.Tests.UI.JudgeScreen.spec",103638738},{"ServerStorage.Tests.Menus.RankedPanel.spec",4293137038},{"ServerStorage.Tests.Menus.SettingsInkShot.spec",3306615261},{"ServerStorage.Tests.Menus.FinalRows.spec",689846940},{"ServerStorage.Tests.Menus.SettingsFinal.spec",2518047841},{"ServerStorage.Tests.Menus.SettingsLobby.spec",577115752},{"ServerStorage.Tests.UIKit.Contracts.spec",2367758726},{"ServerStorage.Tests.UIKit.InkSplatter.spec",4146077510},{"ServerStorage.Tests.UIKit.UiFx.spec",3405595101},{"ServerStorage.Tests.UIKit.UiScreens.spec",3053079892},{"ServerStorage.Tests.UIKit.GooWipe.spec",4291017317},{"ServerStorage.Tests.UIKit.SplatWipe.spec",184302107},{"ServerStorage.Tests.UIKit.Integration.UiTemplatesLive.spec",1624343359},{"ServerStorage.Tests.Hud.HudData.spec",4179087343},{"ServerStorage.Tests.Hud.HudScreens.spec",604645113},{"ServerStorage.Tests.Hud.SplattedScreen.spec",423710034},{"ServerStorage.Tests.Hud.HudPolish.spec",2055906318},{"ServerStorage.Tests.Hud.Leaderboard.spec",2952329455},{"ServerStorage.Tests.Hud.CrosshairNew.spec",78469837},{"ServerStorage.Tests.Hud.HudRedesignAim.spec",2740450077},{"ServerStorage.Tests.Hud.HudRedesignCallouts.spec",1069940852},{"ServerStorage.Tests.Hud.HudMotion.spec",2768751351},{"ServerStorage.Tests.Hud.HudCues.spec",1799372597},{"ServerStorage.Tests.Hud.CrosshairRig.spec",104128562},{"ServerStorage.Tests.Hud.FinalXPFeed.spec",3033027436},{"ServerStorage.Tests.Hud.CrosshairSettings.spec",1430823507},{"ServerStorage.Tests.Hud.SplattedScreenV2.spec",3773995351},{"ServerStorage.Tests.Hud.StripFeed.spec",3225868264},{"ServerStorage.Tests.Hud.MinimapRound.spec",3494837206},{"ServerStorage.Tests.Hud.GameplayHUDCards.spec",1190911034},{"ServerStorage.Tests.Hud.FinalAnnounce.spec",346327284},{"ServerStorage.Tests.Hud.FinalCoins.spec",3311065880},{"ServerStorage.Tests.Hud.FinalRoster.spec",3071720391},{"ServerStorage.Tests.Hud.DeathLeave.spec",2360517928},{"ServerStorage.Tests.Hud.MapVotingScreenV2.spec",2754128304},{"ServerStorage.Tests.Hud.InspectPill.spec",2461390207},{"ServerStorage.Tests.MatchEnd.Top3Screen.spec",848077880},{"ServerStorage.Tests.MatchEnd.Top3Spots.spec",1916698181},{"ServerStorage.Tests.Loading.LoadingArrival.spec",4228738973},{"ServerStorage.Tests.Audit.Hud.KitFixes.spec",3154225753},{"ServerStorage.Tests.Audit.Hud.SplattedParts.spec",0}}

local diff = {}
for _, s in SPECS do
	local inst = resolve(s[1])
	if inst == nil then
		table.insert(diff, "MISSING " .. s[1])
	elseif sum(inst.Source) ~= s[2] then
		table.insert(diff, "CHANGED " .. s[1] .. " live " .. sum(inst.Source) .. " (" .. #inst.Source .. " B) autosave " .. s[2])
	end
end
table.insert(out, "spec diffs vs autosave: " .. #diff)
for _, d in diff do
	table.insert(out, "  " .. d)
end
return table.concat(out, "\n")
