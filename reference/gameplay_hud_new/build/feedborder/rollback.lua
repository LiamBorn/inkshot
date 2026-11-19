-- feedborder rollback (2026-10-16, GameplayHUDNew D25 / D26). Edit mode, execute_luau.
-- Quick switches first (no code change; set them on the template StarterGui.UI.GameplayHUDScreen, or on a running
-- clone in PlayerGui for a live test):
--   Screen.KillFeed        FeedColors = false   -> the 2026-10-08 feed (dark pills, the viewer's rows outlined yellow)
--   Screen.EnemyInkBorder  HitGoo = false       -> no hit goo, droplets or squeeze
--   Screen.EnemyInkBorder  InkDrops = false     -> no dropping ink, drip ooze or breathing
-- Full code rollback: serve this folder first
--   python3 ~/.claude/skills/roblox-ui-go-live/scripts/serve.py 8864 "<repo>/reference/gameplay_hud_new/build/feedborder"
-- then run this. It puts back the pre-change GameplayScreen (212107 / 1259179625) and the two specs, and removes the
-- FeedLook / HitInk children. It refuses if the live script is not the one this build pushed (220596 / 3622858290).
local Http = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local gs = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayScreen
if #gs.Source ~= 220596 or sum(gs.Source) ~= 3622858290 then
	return "ABORT: GameplayScreen is not the feedborder build (someone changed it since): merge by hand"
end
local before = Http:GetAsync("http://127.0.0.1:8864/before/GameplayScreen.lua", true)
assert(#before == 212107 and sum(before) == 1259179625, "before/GameplayScreen.lua is not the pulled copy")
SES:UpdateSourceAsync(gs, function()
	return before
end)
for _, name in { "FeedLook", "HitInk" } do
	local child = gs:FindFirstChild(name)
	if child ~= nil then
		child:Destroy()
	end
end
local out = { string.format("GameplayScreen %d %d", #gs.Source, sum(gs.Source)) }
for _, spec in { "HudScreens.spec", "HudPolish.spec" } do
	local module = game.ServerStorage.Tests.Hud:FindFirstChild(spec)
	local source = Http:GetAsync("http://127.0.0.1:8864/before/" .. spec .. ".lua", true)
	SES:UpdateSourceAsync(module, function()
		return source
	end)
	table.insert(out, string.format("%s %d %d", spec, #module.Source, sum(module.Source)))
end
return table.concat(out, "\n")
