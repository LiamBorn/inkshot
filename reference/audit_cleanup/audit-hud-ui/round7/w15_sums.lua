-- audit-hud-ui round 7, window 1 (READ-ONLY): live checksums of the scripts round 7 / 8 may touch (h = h*31 + byte mod 2^32).
local function sum(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local C = game.StarterPlayer.StarterPlayerScripts.Client
local U = C.Controllers.UIController
local list = {
	U.Menus.Screens.SettingsFinal,
	U.MatchHud,
	U.MatchHud.Screens.SplattedScreenV2,
	U.MatchHud.Screens.GameplayHUDNew,
	U.MatchHud.Screens.GameplayScreen,
	U.MatchHud.Screens.ResultsScreen,
	U.MatchHud.Screens.JudgingMeterScreen,
	U.MatchHud.Screens.StageMapScreen,
	U.MatchHud.Screens.CombatTextScreen,
	U.MatchHud:FindFirstChild("MatchEndShow"),
	C.UI.SplatWipe,
	C.UI.GooWipe,
	C.UI.InkSplatter,
	C.Controllers.UiScreens,
}
local out = {}
for _, m in list do
	if m ~= nil then
		table.insert(out, string.format("%s %d %d B", m:GetFullName(), sum(m.Source), #m.Source))
	end
end
local hud = U.MatchHud.Screens.GameplayHUDNew
for _, c in hud:GetChildren() do
	if c:IsA("ModuleScript") then
		table.insert(out, string.format("%s %d %d B", c:GetFullName(), sum(c.Source), #c.Source))
	end
end
local tests = game.ServerStorage:FindFirstChild("Tests")
local audit = if tests ~= nil then tests:FindFirstChild("Audit") else nil
local hudSpecs = if audit ~= nil then audit:FindFirstChild("Hud") else nil
table.insert(out, "Audit/Hud specs: " .. (if hudSpecs ~= nil then tostring(#hudSpecs:GetChildren()) else "none"))
table.insert(out, "rollback copies: " .. tostring(#game.ServerStorage.AuditRollback.Hud:GetChildren()))
return table.concat(out, "\n")
