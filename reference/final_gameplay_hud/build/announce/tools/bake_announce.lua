-- Bakes Screen.Announce into the Final draft (paste into execute_luau, Edit mode). Announce.bake replaces only its own
-- earlier bake (BakedBy = "Announce.bake") and refuses an Announce someone else made; nothing else in the draft changes.
local draft = game.StarterGui.UI.Drafts:FindFirstChild("GameplayHUDScreen_Final")
if draft == nil or draft:GetAttribute("Design") ~= "Final" then
	return "no Final draft"
end
local screen = draft:FindFirstChild("Screen")
local before = #screen:GetChildren()
local MatchHud = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local Announce = F.new():Require(MatchHud.Screens.GameplayHUDNew.Final.Announce)
local root = Announce.bake(screen)
local count, notArchivable, runtime, unscaled = 0, 0, 0, 0
for _, d in ipairs(root:GetDescendants()) do
	count += 1
	if not d.Archivable then
		notArchivable += 1
	end
	if d:GetAttribute("AnnounceRuntime") ~= nil or d:GetAttribute("HudNewRuntime") ~= nil then
		runtime += 1
	end
	if d:IsA("TextLabel") and not d.TextScaled then
		unscaled += 1
	end
end
return string.format(
	"baked: Screen children %d -> %d; %d parts, %d not archivable, %d runtime-tagged, %d unscaled labels",
	before,
	#screen:GetChildren(),
	count,
	notArchivable,
	runtime,
	unscaled
)
