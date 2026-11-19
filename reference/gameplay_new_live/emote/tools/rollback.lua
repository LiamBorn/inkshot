-- Emote rollback (Edit mode, execute_luau). Soft rollback = the two Enabled switches (no code change):
--   EmoteController.Enabled = false  -> no wheel, no B, no requests, no playback on clients
--   EmoteService.Enabled   = false  -> every RequestEmote ignored, playing emotes cleared
-- Pass HARD = true to also delete the new modules (then restore the shared files from ../before/ with multi_edit).
local HARD = false
local SP = game:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers
local SSS = game:GetService("ServerScriptService").Server.Services
local out = {}
local controller = SP:FindFirstChild("EmoteController")
local service = SSS:FindFirstChild("EmoteService")
if controller then controller:SetAttribute("Enabled", false); table.insert(out, "EmoteController.Enabled=false") end
if service then service:SetAttribute("Enabled", false); table.insert(out, "EmoteService.Enabled=false") end
if HARD then
	-- NOTE: KidPoser requires EmotePoser and Remotes declares RequestEmote: revert those hunks FIRST
	-- (before/ copies), or the client boot fails on the missing module.
	for _, item in { controller, service, game.ServerStorage.Tests.Hud:FindFirstChild("Emote.spec") } do
		if item then item:Destroy() end
	end
	table.insert(out, "deleted EmoteController, EmoteService, Hud/Emote.spec (EmoteConfig / EmotePoser kept: KidPoser needs EmotePoser)")
end
return table.concat(out, "; ")
