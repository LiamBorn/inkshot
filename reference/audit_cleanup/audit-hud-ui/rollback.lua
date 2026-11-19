-- audit-hud-ui ROLLBACK (2026-11-12, "Audit fixes: HUD, menus + UI kit").
-- Paste into execute_luau (Edit mode). Restores every script this session changed from the exact before-copies kept in
-- ServerStorage.AuditRollback.Hud (one ModuleScript "<Name>_before" per script, attributes Path / BeforeSum / AfterSum;
-- the same texts are in reference/audit_cleanup/audit-hud-ui/before/). ALL OR NONE: it refuses unless every live
-- script still has the AfterSum recorded for it (a later edit by anyone = refuse, re-check by hand).
-- Specs this session added (ServerStorage.Tests.Audit.Hud) are left in place; delete that folder by hand if wanted.
-- The two existing specs it edited (Tests.MatchEnd.RoundEndShow.spec #5, Tests.Hud.DeathFlow.spec #58) have before-copies
-- here too and are restored with the code (they pin the old behaviour). 34 copies since the 21:58Z second landing;
-- 36 since the 11-13 Modular holds (+ SplattedScreenV1, QueueModel); 38 since the 11-13 06:18Z dead-specs window
-- (+ Tests.Hud.FinalRoster.spec, Tests.Hud.FinalAnnounce.spec: restoring them only brings back their unreachable
-- Drafts.GameplayHUDScreen_Final fallback, harmless); 40 since the 11-13 06:49Z skips batch (+ MatchHud.Screens.StageMapScreen,
-- Tests.SuperJump.Map.MapDiorama.spec; SplattedScreenV1's copy stays its pre-audit original, AfterSum now 3538146153);
-- 45 since round 4 (11-13 12:44Z / 13:03Z: + ResultsScreen, Final.Coins, Menus.Model.QuitModel, MatchHud.Models.LobbyLeave,
-- Menus.Model.FinalLayout); 46 since 13:39Z (+ MatchHud.Bindings; MatchHud's copy stays its pre-audit original). New
-- Audit/Hud specs (ResultsReward, CoinPayout, LeaveBudget, SplatPayout) stay, like the others. NOTE: restoring MatchHud
-- and Bindings takes the client off SplatPayout (back to the estimate); for that alone, MatchHud.ServerPayout = false.
-- 50 since 11-13 22:53Z (Remove Ranked: + Menus.Model.RankedModel, Menus.Model.PlaylistModel, Menus.Screens.Room,
-- Tests.Menus.RankedPanel.spec; restoring them brings the ranked column / cards / room note back only while
-- RankedConfig.Enabled is on: audit-server's switch). Round 5 (22:54Z, client_ui_hud#62) moved GameplayHUDNew and Trythis
-- on (their copies stay the pre-audit originals, AfterSum now 2847309414 / 188653275); for #62 alone, keep
-- GameplayHUDNew.SameGPress = false (its default: today's answers). New specs Audit/Hud/RankedOff and GPress stay.
-- 23:11Z (R5-1 taken, the lead): SameGPress = true, GameplayHUDNew's AfterSum now 816128839; to undo #62's answers
-- alone, set GameplayHUDNew.SameGPress = false (no rollback needed).
-- 51 since 11-14 01:55Z (round 6: + MatchHud.Screens.MapVotingScreenV2; SettingsFinal's copy stays its pre-audit
-- original, AfterSum now 2682798292). The round 6 switches default off: MapVotingScreenV2.VoteCooldown,
-- SettingsFinal.SettleDevice. New specs Audit/Hud/LeaveTiming, VoteCooldown, DeviceSettle stay.
-- 01:59Z (R6-13 taken, the lead): VoteCooldown = true, MapVotingScreenV2's AfterSum now 412913608; undo it alone by setting false.
-- 54 since 11-14 02:24Z (round 6 item 0, the leave queue: + MatchHud.RespawnFlow, Tests.Hud.DeathLeave.spec,
-- Tests.Hud.SplattedScreenV2.spec; SplattedScreenV2 / MatchHud AfterSum now 3954081616 / 28609225). For the queue alone:
-- SplattedScreenV2.LeaveQueue = false (and LobbyBack = false), no rollback needed.
-- 55 since 11-14 03:5xZ (round 7, phone layout: + MatchHud.Screens.GameplayHUDNew.ServerStatus; SettingsFinal /
-- GameplayHUDNew AfterSum now 209820269 / 2611754077). The round 7 switches default OFF: SettingsFinal.PhoneTap,
-- SettingsFinal.PhoneEdge, GameplayHUDNew.TopBarClear (ServerStatus keeps a home's offsets: no change today). New specs
-- Audit/Hud/PhoneLayout, SafeScreens, TopBar stay.
-- 57 since 11-14 04:2xZ (round 8, client_ui_hud#10 teardown: + MatchHud.Screens.JudgingMeterScreen, Tests.Hud.FinalHud.spec,
-- Client.UI.UiRestore (a NEW module: its copy holds its first text; after a full rollback nothing requires it, delete it by
-- hand); MatchHud, MatchEndShow, StageMapScreen, CombatTextScreen, ResultsScreen, SettingsFinal, SplattedScreenV2,
-- GameplayScreen AfterSums moved). Round 8 changed teardown (Destroy) paths only: nothing while a screen is bound.
-- New spec Audit/Hud/Teardown stays.
-- The new MatchHud/Screens/SplattedScreenParts
-- (11-13, #61) has no before-copy: after a rollback V1 / V2 no longer require it; delete it by hand.
local SES = game:GetService("ScriptEditorService")
local DRY_RUN = true -- set false to restore
local function sum(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local function resolve(path: string): Instance?
	local segs = string.split(path, ".")
	local cur: Instance = game
	local i = 1
	while i <= #segs do
		local found: Instance? = nil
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
local batch = game.ServerStorage:FindFirstChild("AuditRollback")
local folder = if batch ~= nil then batch:FindFirstChild("Hud") else nil
assert(folder ~= nil, "no ServerStorage.AuditRollback.Hud")
local plan = {}
local problems = {}
for _, copy in folder:GetChildren() do
	if not copy:IsA("ModuleScript") then
		continue
	end
	local path = copy:GetAttribute("Path")
	local before, after = copy:GetAttribute("BeforeSum"), copy:GetAttribute("AfterSum")
	local live = if type(path) == "string" then resolve(path) else nil
	if live == nil or not live:IsA("LuaSourceContainer") then
		table.insert(problems, "missing script " .. tostring(path))
	elseif sum(copy.Source) ~= before then
		table.insert(problems, "before-copy damaged: " .. path)
	elseif sum((live :: any).Source) ~= after then
		table.insert(problems, string.format("%s: live %d, expected after %d", path, sum((live :: any).Source), after))
	else
		table.insert(plan, { Live = live, Source = copy.Source, Path = path, Before = before })
	end
end
if #problems > 0 then
	return "REFUSED (nothing restored):\n" .. table.concat(problems, "\n")
end
if DRY_RUN then
	local names = {}
	for _, p in plan do
		table.insert(names, p.Path)
	end
	return "DRY RUN ok, would restore " .. #plan .. ":\n" .. table.concat(names, "\n")
end
local out = {}
for _, p in plan do
	local source = p.Source
	SES:UpdateSourceAsync(p.Live, function()
		return source
	end)
	table.insert(out, string.format("%s -> %d%s", p.Path, sum(p.Live.Source), if sum(p.Live.Source) == p.Before then "" else " MISMATCH"))
end
return "RESTORED " .. #out .. ":\n" .. table.concat(out, "\n")
