-- audit-hud-ui window 2: lands the 18 second-batch drafts (each gated on draft Base = live), then the two pinned
-- spec edits with rollback copies (AuditRollback.Hud, so rollback.lua restores them with the code). Needs _G.HudAudit.
local H = _G.HudAudit
local out = {}
local paths = {
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Kit",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Model.SettingsBinding",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Screens.SettingsFinal",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Screens.Settings",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Overlays.Backdrop",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.RoundEnd",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.MatchEndShow",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.DeathCam",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.HudCallouts",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.SplattedScreenV2",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.CombatTextScreen",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayScreen",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.SplattedScreen",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.MapVotingScreen",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.Top5PlayersScreen",
}
local missing = {}
for _, p in paths do
	local inst = H.resolve(p)
	if inst == nil or H.findDraft(inst:GetFullName()) == nil then
		table.insert(missing, p)
	end
end
if #missing > 0 then
	return "NOTHING LANDED, no draft for:\n" .. table.concat(missing, "\n")
end
for _, p in paths do
	local ok, r = pcall(H.land, p)
	table.insert(out, if ok then r else "ERROR " .. p .. ": " .. tostring(r))
end
local function tracked(path, old, new)
	local spec = H.resolve(path)
	H.recordBefore(spec, spec.Source)
	local ok, r = pcall(H.editSpec, path, old, new)
	H.recordAfter(spec)
	return if ok then r else "ERROR " .. path .. ": " .. tostring(r)
end
table.insert(out, tracked("ServerStorage.Tests.MatchEnd.RoundEndShow.spec",
	"t.expect(self.RoundEnd:Inspect().Show.Finished).toBe(true)",
	"t.expect(self.RoundEnd:Inspect().Show).toBeNil() -- (2026-11-12, audit client_ui_hud#5) the settled board stands in"))
table.insert(out, tracked("ServerStorage.Tests.Hud.DeathFlow.spec",
	't.expect(other.Calls[#other.Calls]).toBe("SetMode:Spectate")',
	't.expect(other.Calls[#other.Calls]).toBe("Target:nil") -- (2026-11-12, audit client_ui_hud#58) the target goes; the mode stays theirs'))
return table.concat(out, "\n")
