-- audit-gameplay Round 4 (client_ui_hud #13, agreed with audit-server): the SplatPayout follow-up event in Shared.Networking.
-- Two scripts: Types.Net gets the payload type, Remotes gets the entry. OWNER and the BEFORE sums are filled in at push time.
local DRY = true
local OWNER = "MatchService"
local edit = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local results = {}
table.insert(results, edit("ReplicatedStorage.Shared.Types.Net", 0, {
	{
		[==[export type CombatantEliminated = Combat.EliminationEvent
]==],
		[==[export type CombatantEliminated = Combat.EliminationEvent

-- (audit 2026-11-13, Round 4, client_ui_hud #13) The server's own numbers for one splat, sent right after
-- CombatantEliminated to each player who earned from it: the killer (Role "Killer") and each assister (Role "Assist").
-- ServerTime is that CombatantEliminated's own, so a client pairs the two by VictimId + ServerTime. Lines use
-- Modes/KillRewards' Line shape (Kind "Splat" | "Headshot" | "Dominating" | "Assist", Label, Amount); Total is their sum.
-- KillerStreak (the killer's streak after this splat) and FirstSplat (the match's first splat) are set for "Killer" only.
export type SplatPayoutLine = { Kind: string, Label: string, Amount: number }
export type SplatPayout = {
<T>VictimId: CombatantId,
<T>ServerTime: ServerTime,
<T>Role: "Killer" | "Assist",
<T>Lines: { SplatPayoutLine },
<T>Total: number,
<T>KillerStreak: number?,
<T>FirstSplat: boolean?,
<T>MatchId: string?,
}
]==],
	},
}, { Raw = true, DryRun = DRY }))
table.insert(results, edit("ReplicatedStorage.Shared.Networking.Remotes", 0, {
	{
		[==[<T>RotationStateChanged   = s2c("RotationStateChanged", "RotationService", "Server rotation state (round / results / voting / loading, vote options), per recipient."),
}]==],
		[==[<T>RotationStateChanged   = s2c("RotationStateChanged", "RotationService", "Server rotation state (round / results / voting / loading, vote options), per recipient."),
<T>-- (audit 2026-11-13, Round 4, client_ui_hud #13) ---------------------------------------------------------------------
<T>SplatPayout            = s2c("SplatPayout", "]==] .. OWNER .. [==[", "The coins, streak and first-splat flag one splat paid a player (after CombatantEliminated)."),
}]==],
	},
}, { Raw = true, DryRun = DRY }))
return table.concat(results, "\n")
