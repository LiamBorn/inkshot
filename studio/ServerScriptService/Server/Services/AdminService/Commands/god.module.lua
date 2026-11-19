--!strict
--[[
	Commands/god — god mode: players can't splat them (PLAN §6 Players; admin dashboard PLAN §5.2 N6).
	(admin dashboard 2026-10-14, commands helper) The command only sets the session power God (AdminService.Powers:
	the Player attribute AdminGod; a bot's lives on its combatant). AdminService.PowerEffects keeps CharacterService's
	"Invulnerable" modifier (math.huge) on while the power is on: at once, on every RespawnService.Respawned (a
	respawn, SpawnNow, a lobby player's deploy) and when something removes it while the combatant is alive (a Super
	Jump cut short); off takes it away. A bot that leaves is forgotten. Until 2026-10-14 the command kept that watch
	itself (per service set); now the command and the dashboard share one source of truth.
	Args: [players = me, bots too] [state = on | off | toggle]. toggle (the default) is off only when every target
	already has it: the old `god` / `god <players>`. A lobby target gets it at the deploy (" · starts when you
	deploy"); before 2026-10-14 it was refused ("No character yet").
	Forced splats (the sea, kill volumes, the kill command) still splat: DamageService:Kill bypasses it.
	Owner: players helper (wave 2), admin panel 2026-10-08; commands helper 2026-10-14. Contract:
	reference/admin_panel/CONTRACT.md §4.2, reference/admin_dashboard/build/CONTRACT.md §5.
]]

local PowerCommand = require(script.Parent.Parent.PowerEffects.PowerCommand)

local NOTE = "the sea and kill volumes still splat"

return PowerCommand.flag({
	Name = "god",
	Power = "God",
	Label = "God mode",
	Description = "God mode: players can't splat them (the sea and kill volumes still do)",
	Order = 115,
	Bots = true,
	Format = function(on: boolean, who: string): string
		if on then
			return string.format("God mode on for %s (%s)", who, NOTE)
		end
		return string.format("God mode off for %s", who)
	end,
})
