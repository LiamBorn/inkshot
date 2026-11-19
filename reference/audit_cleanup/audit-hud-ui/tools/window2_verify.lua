-- audit-hud-ui window 2, step 1 (read-only): every checksum this window depends on, in one call.
-- L = landed 13:43Z (after-sum), B = second-batch base, S = Audit/Hud specs, P = pinned specs (edited this window),
-- plus the 15 rollback copies (BeforeSum / AfterSum) and leftovers (drafts, the stale DsSpecsCheck copy).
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
local C = "StarterPlayer.StarterPlayerScripts.Client."
local U = C .. "Controllers.UIController"
local W = {
	{ "L", C .. "UI.SplatWipe", 3761300131 },
	{ "L", C .. "UI.GooWipe", 1400289182 },
	{ "L", C .. "UI.UiFx", 1964745552 },
	{ "L", C .. "Controllers.UiScreens.Transitions", 388085746 },
	{ "L+B", U .. ".MatchHud", 2661234697 },
	{ "L", U .. ".MatchHud.KeyHints", 2241947580 },
	{ "L", U .. ".MatchHud.Store", 1225878044 },
	{ "L", U .. ".MatchHud.Screens.EnemyBars", 1277633519 },
	{ "L", U .. ".MatchHud.Screens.LeaderboardScreen", 4275691200 },
	{ "L", U .. ".MatchHud.Screens.GameplayHUDNew", 957657885 },
	{ "L", U .. ".MatchHud.Screens.GameplayHUDNew.Trythis", 413383518 },
	{ "L", U .. ".MatchHud.Screens.GameplayHUDNew.Cards", 1570574898 },
	{ "L", U .. ".MatchHud.Screens.GameplayHUDNew.Final.Announce", 262679946 },
	{ "L", U .. ".MatchHud.Screens.GameplayHUDNew.Final.XPFeed", 1312951406 },
	{ "L", U .. ".MatchHud.Screens.GameplayHUDNew.Final.Roster", 4175451668 },
	{ "B", U .. ".Menus", 2582331186 },
	{ "B", U .. ".Menus.Kit", 3374785699 },
	{ "B", U .. ".Menus.Model.SettingsBinding", 3570412299 },
	{ "B", U .. ".Menus.Screens.SettingsFinal", 197109708 },
	{ "B", U .. ".Menus.Screens.Settings", 1241045375 },
	{ "B", U .. ".Menus.Overlays.Backdrop", 2153388128 },
	{ "B", U .. ".MatchHud.RoundEnd", 4125858973 },
	{ "B", U .. ".MatchHud.MatchEndShow", 1035844326 },
	{ "B", U .. ".MatchHud.DeathCam", 979873056 },
	{ "B", U, 706408053 },
	{ "B", U .. ".MatchHud.Screens.HudCallouts", 3334792030 },
	{ "B", U .. ".MatchHud.Screens.SplattedScreenV2", 969125808 },
	{ "B", U .. ".MatchHud.Screens.CombatTextScreen", 1261053753 },
	{ "B", U .. ".MatchHud.Screens.GameplayScreen", 2707631293 },
	{ "B", U .. ".MatchHud.Screens.SplattedScreen", 490879802 },
	{ "B", U .. ".MatchHud.Screens.MapVotingScreen", 4091063874 },
	{ "B", U .. ".MatchHud.Screens.Top5PlayersScreen", 3315166568 },
	{ "S", "ServerStorage.Tests.Audit.Hud.SplatWipeLeak.spec", 2492352379 },
	{ "S", "ServerStorage.Tests.Audit.Hud.HudFrameWork.spec", 3573922154 },
	{ "S", "ServerStorage.Tests.Audit.Hud.HudLifecycle.spec", 1665241513 },
	{ "S", "ServerStorage.Tests.Audit.Hud.KitFixes.spec", 3154225753 },
	{ "P", "ServerStorage.Tests.MatchEnd.RoundEndShow.spec", 336569274 },
	{ "P", "ServerStorage.Tests.Hud.DeathFlow.spec", 1888112126 },
}
local bad, ok = {}, 0
for _, w in W do
	local inst = resolve(w[2])
	local got = if inst ~= nil and inst:IsA("LuaSourceContainer") then sum((inst :: any).Source) else nil
	if got == w[3] then
		ok += 1
	else
		table.insert(bad, string.format("%s %s: want %d, got %s", w[1], w[2], w[3], tostring(got)))
	end
end
local rb = game.ServerStorage:FindFirstChild("AuditRollback")
rb = if rb ~= nil then rb:FindFirstChild("Hud") else nil
local copies, copyBad = 0, {}
if rb ~= nil then
	for _, c in rb:GetChildren() do
		if c:IsA("ModuleScript") then
			copies += 1
			local live = resolve(c:GetAttribute("Path") or "")
			if sum(c.Source) ~= c:GetAttribute("BeforeSum") then
				table.insert(copyBad, c.Name .. " before-copy damaged")
			elseif live == nil or sum((live :: any).Source) ~= c:GetAttribute("AfterSum") then
				table.insert(copyBad, c.Name .. " live != AfterSum")
			end
		end
	end
end
local drafts = game.ServerStorage:FindFirstChild("DevTools")
drafts = if drafts ~= nil then drafts:FindFirstChild("HudAuditDrafts") else nil
local stale = game.ServerStorage:FindFirstChild("DsSpecsCheck")
return string.format(
	"checksums %d/%d ok%s\nrollback copies %d%s\ndrafts left %d; DsSpecsCheck %s; Studio %s",
	ok,
	#W,
	if #bad > 0 then "\n  " .. table.concat(bad, "\n  ") else "",
	copies,
	if #copyBad > 0 then "\n  " .. table.concat(copyBad, "\n  ") else " (all match)",
	if drafts ~= nil then #drafts:GetChildren() else 0,
	if stale ~= nil then "present" else "gone",
	if game:GetService("RunService"):IsRunning() then "RUNNING (stop!)" else "Edit"
)
