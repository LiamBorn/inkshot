--!strict
--[[
	Remotes — the canonical list of every network message. Frozen by Chat 00.

	* Payload types live in Types/Net under the same name (see each entry's Payload field).
	* The server Net layer (Chat 01) creates one RemoteEvent / UnreliableRemoteEvent per entry under
	  ReplicatedStorage.Remotes; clients never create remotes.
	* ClientToServer entries MUST declare a RateLimit (token bucket: Burst tokens, refilling at
	  PerSecond). Over-limit requests are dropped and reported to SecurityService.
	* Unreliable is only for data that may be lost: aim snapshots, cosmetic shots, diagnostics.
	  Match state, score, deaths, objectives, paint ownership and rewards are always Reliable.
	* New messages are added by the integrator on request (document it in your handoff).
	Spec: Documentation/NETWORK.md.
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

export type Direction = "ClientToServer" | "ServerToClient"
export type Reliability = "Reliable" | "Unreliable"
export type RateLimit = { Burst: number, PerSecond: number }

export type RemoteDefinition = {
	Direction: Direction,
	Reliability: Reliability,
	Payload: string, -- type name in Types/Net
	Owner: string, -- service/controller that owns the message
	RateLimit: RateLimit?, -- required for ClientToServer
	Description: string,
}

local function c2s(payload: string, owner: string, burst: number, perSecond: number, description: string, unreliable: boolean?): RemoteDefinition
	return {
		Direction = "ClientToServer",
		Reliability = if unreliable then "Unreliable" else "Reliable",
		Payload = payload,
		Owner = owner,
		RateLimit = { Burst = burst, PerSecond = perSecond },
		Description = description,
	}
end

local function s2c(payload: string, owner: string, description: string, unreliable: boolean?): RemoteDefinition
	return {
		Direction = "ServerToClient",
		Reliability = if unreliable then "Unreliable" else "Reliable",
		Payload = payload,
		Owner = owner,
		Description = description,
	}
end

-- stylua: ignore
local Remotes: { [string]: RemoteDefinition } = {
	-- Client -> Server ------------------------------------------------------------------------
	ClientReady            = c2s("ClientReady", "CharacterService", 3, 0.2, "Client finished loading and booting controllers."),
	RequestCharacterState  = c2s("CharacterStateRequest", "CharacterService", 30, 30, "Client-predicted locomotion state change (kid/squid/swim/wall/air)."),
	AimUpdate              = c2s("AimUpdate", "CharacterService", 10, 25, "Aim yaw/pitch snapshot for remote upper-body aim.", true),
	RequestWeaponFire      = c2s("WeaponFireRequest", "WeaponService", 30, 40, "Fire the equipped weapon (one shot/flick/burst tick)."),
	RequestWeaponAction    = c2s("WeaponActionRequest", "WeaponService", 20, 20, "Begin/end primary, secondary (charge start, roller down, ...)."),
	RequestDodgeRoll       = c2s("DodgeRollRequest", "WeaponService", 4, 4, "Dualies dodge roll."),
	RequestThrowBomb       = c2s("BombThrowRequest", "BombService", 4, 3, "Throw the equipped sub weapon."),
	RequestUseSpecial      = c2s("SpecialUseRequest", "SpecialService", 3, 2, "Activate the charged special."),
	RequestSpecialAction   = c2s("SpecialActionRequest", "SpecialService", 10, 8, "In-special input (aim/throw/release)."),
	RequestSuperJump       = c2s("SuperJumpRequest", "SuperJumpService", 3, 2, "Super Jump to the spawn pad or a teammate."),
	RequestCancelSuperJump = c2s("ClientReady", "SuperJumpService", 3, 2, "Cancel a charging Super Jump (empty payload table)."),
	RequestObjectiveAction = c2s("ObjectiveActionRequest", "ObjectiveService", 6, 4, "Mode objective interaction (e.g. drop flag)."),
	RequestSetLoadout      = c2s("SetLoadoutRequest", "InventoryService", 5, 2, "Choose weapon/sub/special (validated against ownership)."),
	RequestSaveSettings    = c2s("SaveSettingsRequest", "DataService", 3, 1, "Persist client settings (validated and clamped)."),
	-- (2026-10-15, InkShot Settings build: key rebinding; reference/settings_inkshot/build/rebind) the CONTROLS tab's keys
	RequestSaveKeyBinds    = c2s("SaveKeyBindsRequest", "DataService", 3, 1, "Persist the rebound keyboard / mouse keys (Shared/Input/KeyBinds rows that differ from the defaults; validated, stored as the profile's KeyBinds)."),
	RequestJoinQueue       = c2s("JoinQueueRequest", "QueueService", 3, 1, "Join a matchmaking queue."),
	RequestLeaveQueue      = c2s("ClientReady", "QueueService", 3, 1, "Leave the current queue (empty payload table)."),
	MatchLoadedIn          = c2s("ClientReady", "MatchmakingService", 2, 0.2, "(2026-11-08) This player's arrival screen revealed the match server's world (empty payload table): the round's countdown starts once everyone here has."),
	RequestPartyAction     = c2s("PartyActionRequest", "PartyService", 6, 2, "Party create/invite/accept/decline/leave/kick/promote."),
	RequestSetReady        = c2s("SetReadyRequest", "PartyService", 6, 2, "Ready state in a party or custom lobby."),
	RequestCustomLobbyAction = c2s("CustomLobbyActionRequest", "MatchmakingService", 10, 4, "Private/custom lobby host actions."),
	RequestPaintSnapshot   = c2s("ClientReady", "PaintService", 2, 0.2, "Ask for a full paint resync (empty payload table)."),
	ReportClientDiagnostics = c2s("ClientDiagnostics", "AnalyticsService", 2, 0.2, "FPS/ping/quality telemetry.", true),
	DebugCommand           = c2s("DebugCommandRequest", "SecurityService", 10, 5, "Developer commands; honoured only in Studio or for allow-listed admins."),
	RequestLeaveMatch      = c2s("LeaveMatchRequest", "MatchService", 2, 0.2, "QUIT MATCH: leave the running match (counts as leaving it); answered with Notify LeftMatch. (Chat 27B)"),
	RequestRespawnNow      = c2s("ClientReady", "MatchService", 3, 1, "RESPAWN NOW on the splatted screen: skip the rest of the respawn timer (empty payload table; MatchService RespawnNowRules decide)."),
	-- (2026-10-12, live fix: slow devices; reference/live_fix_mapready) one per new Workspace.ActiveMap a client has.
	MapReady               = c2s("MapReadyRequest", "MatchService", 4, 0.5, "The client has the new map (PaintController bound it): MatchService checks MapId against the active map; spawns and Loading wait for it (capped)."),
	-- (wave H, Chat 30; Documentation/WAVE_H.md §4.2) ---------------------------------------------
	-- The owners validate them with Shared/Networking/RequestSchemas (or stricter) in their handlers; the
	-- temporary RequestStubService that refused them before the owners existed was deleted by Chat 39.
	RequestDeploy          = c2s("DeployRequest", "RotationService", 3, 1, "Lobby SPAWN (F / ButtonX / tap): join the running round with loadout LoadoutIndex (1-4); the server picks the team."),
	-- (map voting 2026-10-22) { OptionId } (a mode on a map) or { MapId } (the V1 screen); a match server's vote takes it
	-- through RotationService:SetVoteDelegate
	RequestMapVote         = c2s("MapVoteRequest", "RotationService", 5, 2, "Vote for one of the offered options (a mode on a map; OptionId, or MapId from the V1 screen) while the vote is open (changeable until it locks)."),
	RequestSwitchSlot      = c2s("SwitchSlotRequest", "WeaponService", 12, 10, "Make weapon slot 1-3 (primary / secondary / utility) active."),
	RequestReload          = c2s("ReloadRequest", "WeaponService", 4, 4, "Reload the slot's magazine from the ink tank (R / ButtonX / reload button)."),
	-- (2026-10-14, GameplayNew quick melee) WeaponService/Melee; no result words (Damage/NoClientDamage)
	RequestMelee           = c2s("MeleeRequest", "WeaponService", 3, 2, "Quick Melee (F / R3 / MELEE): a gun-butt swing starts at ClientTime; the server lands it MeleeConfig.WindUp later."),
	-- (2026-10-14, GameplayNew slide; reference/gameplay_new_live/slide) the client started a slide: MovementValidationService
	-- grants its speed envelope (Shared/Movement/Slide rules, a server cooldown); refusals are silent.
	RequestSlide           = c2s("ClientReady", "MovementValidationService", 4, 2, "Slide (C / LB / SLIDE) started: the movement checks allow its burst (empty payload table; Shared/Movement/Slide rules, server cooldown)."),
	RequestSaveLoadout     = c2s("SaveLoadoutRequest", "InventoryService", 4, 1, "Save loadout 1-4 (weapons per slot, special, skins); validated against ownership."),
	RequestSelectLoadout   = c2s("SelectLoadoutRequest", "InventoryService", 5, 2, "Equip loadout 1-4 (applies on the next spawn)."),
	-- (2026-10-14, Equip frame v2; reference/equip_frame_v2/PLAN.md §10.2) the Equip frame's 4 slots for the next spawn of this
	-- match, not saved (Random slots roll at the spawn); InventoryService validates them like a save.
	RequestEquipLoadout    = c2s("EquipLoadoutRequest", "InventoryService", 4, 1, "The Equip frame's slots for the next spawn in this match (not saved); validated like a save, Random slots roll at the spawn."),
	RequestPurchaseItem    = c2s("PurchaseItemRequest", "InventoryService", 3, 1, "Buy a shop item (weapon or skin) with coins; the server prices it."),
	-- (2026-10-13, weapons screen build, helper S) InventoryService: the passives of one weapon (answered on Notify
	-- PassiveResult) and the NEW badges seen (no answer; the PlayerDataSync carries Seen).
	RequestSetPassives     = c2s("SetPassivesRequest", "InventoryService", 4, 1, "Equip 0-2 unlocked passives on an owned weapon; validated by InventoryService, answered on Notify PassiveResult."),
	RequestMarkSeen        = c2s("MarkSeenRequest", "InventoryService", 4, 1, "Mark NEW badges (skins, passives) as seen; unknown keys are ignored."),
	-- (2026-10-30, minimal Weapons screen W3, lm-weapons) InventoryService: the skin worn per gun (profile SkinByGun and
	-- every saved loadout slot holding the gun; answered on Notify WearSkinResult).
	RequestWearSkin        = c2s("WearSkinRequest", "InventoryService", 4, 1, "Wear an owned skin on one owned gun, saved per gun (\"Default\" takes it off); validated by InventoryService, answered on Notify WearSkinResult."),
	-- (2026-11-08, FinalWeapons FAVORITE; reference/final_weapons/build_v2/favorite) InventoryService: a gun's favourite
	-- star, saved in the profile's Favorites (instance ids; answered on Notify SetFavoriteResult).
	RequestSetFavorite     = c2s("SetFavoriteRequest", "InventoryService", 4, 1, "FAVORITE on the weapon-select screen: On adds the owned copy of ItemId to the saved Favorites, off removes it; validated by InventoryService, answered on Notify SetFavoriteResult."),
	-- (2026-10-13, InkShot Inventory build, helper S) the Inventory: OPEN ×N (CrateService; answered on Notify
	-- CrateResult) and USE (ConsumableService; answered on Notify UseItemResult).
	RequestOpenCrate       = c2s("OpenCrateRequest", "CrateService", 2, 0.67, "Inventory OPEN ×N: open Count (1-10) crates of CrateId on the lobby plate; validated by CrateService, answered on Notify CrateResult."),
	RequestUseItem         = c2s("UseItemRequest", "ConsumableService", 3, 1, "Inventory USE: use one consumable (boost / quest reroll); answered on Notify UseItemResult."),
	-- (2026-11-04, Missions build, ms-systems; reference/missions/build/CONTRACT.md §4) MissionsService: CLAIM a done daily / special
	-- mission or a reached season-track tier (answered on Notify MissionClaimResult) and the daily RESET (answered on Notify
	-- MissionsResetResult); the server checks everything and pays in one profile write.
	RequestClaimMission    = c2s("ClaimMissionRequest", "MissionsService", 8, 4, "Missions CLAIM: Kind Daily | Special | Tier and its Slot; MissionsService checks it is done and unclaimed, then pays coins / gems / track XP / the tier's item in one profile write; answered on Notify MissionClaimResult."),
	RequestMissionsReset   = c2s("MissionsResetRequest", "MissionsService", 2, 0.5, "Missions RESET (after SURE?): redraws today's unfinished, unclaimed daily challenges once a UTC day; Day = the UTC day the client's view shows (another day is refused); answered on Notify MissionsResetResult."),
	-- (weapon showroom, 2026-10-08) StoreService: Robux skin bundles (Shared/Config/BundleCatalog); answered on Notify
	-- (StoreResult / StoreCatalog / GiftReceived).
	RequestStorePurchase   = c2s("StorePurchaseRequest", "StoreService", 2, 1, "Buy or gift a Robux skin bundle; the server validates it, prompts the developer product and grants it from ProcessReceipt."),
	-- (Shop v2, shop2-server, 2026-11-11) StoreService: the Shop's gift picker asks which players in this server own the
	-- item it is about to gift (D41: their rows read OWNED); answered on Notify GiftCheck, nothing is written.
	RequestGiftCheck       = c2s("GiftCheckRequest", "StoreService", 2, 0.5, "Shop gift picker: which players in this server own a bundle / deal / pack (Kind Bundle | Deal | Pack, Id); answered on Notify GiftCheck, read-only."),
	-- (2026-10-14, GameplayNew emote session; reference/gameplay_new_live/emote) the emote wheel: EmoteService validates it
	-- (its own schema) and replicates it as the Player attributes Emote + EmoteAt; cosmetic only.
	RequestEmote           = c2s("EmoteRequest", "EmoteService", 4, 2, "Emote wheel: Index 1-6 plays that emote, 0 stops it; EmoteService checks deployed / alive / kid form / 1 s apart and replicates it as Player attributes Emote + EmoteAt."),
	-- (2026-11-11, FinalInventory pages build, inv2-data; reference/final_inventory_v2/build/CONTRACT.md §4.6) TitleService:
	-- the Inventory's EQUIP on a title (answered on Notify EquipTitleResult).
	RequestEquipTitle      = c2s("EquipTitleRequest", "TitleService", 4, 1, "Inventory EQUIP on a title: wear an owned title (TitleId; \"\" takes the worn one off; Developer only for developers); validated by TitleService, answered on Notify EquipTitleResult."),

	-- Server -> Client ------------------------------------------------------------------------
	MatchStateChanged      = s2c("MatchStateChanged", "MatchService", "Match phase changes and timers."),
	MatchScoreUpdated      = s2c("MatchScoreUpdated", "MatchService", "Mode scores (may be hidden)."),
	MatchResults           = s2c("MatchResults", "MatchService", "Final results for the results screen."),
	PaintSplatBatch        = s2c("PaintSplatBatch", "PaintService", "Confirmed SplatRecords (encoded), ~20 Hz batches."),
	PaintSnapshot          = s2c("PaintSnapshot", "PaintService", "Full ownership snapshot for joiners / resync."),
	PaintReset             = s2c("PaintReset", "PaintService", "All paint cleared; new paint session."),
	CharacterStateCorrection = s2c("CharacterStateCorrection", "CharacterService", "Server rejected or overrode a predicted state."),
	AimSnapshots           = s2c("AimSnapshots", "CharacterService", "Other combatants' aim (packed).", true),
	ShotFired              = s2c("ShotFired", "WeaponService", "Cosmetic shot for remote rendering.", true),
	-- Chat 25 (additive): the same shots batched per recipient per server frame (Shared/Weapons/ShotCodec).
	ShotsFired             = s2c("ShotsFired", "WeaponService", "Cosmetic shots batched per server frame (ShotCodec).", true),
	BombEvent              = s2c("BombEvent", "BombService", "Bomb thrown/bounced/exploded."),
	CombatFeedback         = s2c("CombatFeedback", "DamageService", "Hit marker / kill confirm to the attacker."),
	DamageTaken            = s2c("DamageTaken", "DamageService", "Damage direction/intensity to the victim."),
	CombatantEliminated    = s2c("CombatantEliminated", "DamageService", "Kill feed and death screens."),
	SpecialEvent           = s2c("SpecialEvent", "SpecialService", "Special phases for FX/HUD."),
	SuperJumpEvent         = s2c("SuperJumpEvent", "SuperJumpService", "Super Jump charge/launch/land/cancel."),
	ObjectiveUpdated       = s2c("ObjectiveUpdated", "ObjectiveService", "Objective state for HUD/markers."),
	Notify                 = s2c("Notify", "MatchService", "Callouts, toasts and banners."),
	PlayerDataSync         = s2c("PlayerDataSync", "DataService", "Owner's profile view."),
	RewardGranted          = s2c("RewardGranted", "ProgressionService", "Match rewards summary."),
	QueueStatus            = s2c("QueueStatus", "QueueService", "Queue search state."),
	PartyUpdated           = s2c("PartyUpdated", "PartyService", "Party membership/ready state."),
	CustomLobbyUpdated     = s2c("CustomLobbyUpdated", "MatchmakingService", "Custom lobby settings/members."),
	MatchFound             = s2c("MatchFound", "MatchmakingService", "A match was formed (maybe teleporting)."),
	-- (Chat 22, additive; brief: ranked status / leaderboard remotes) --------------------------
	RankedStatus           = s2c("RankedStatus", "RankedService", "Owner's ranked rank, season, queue eligibility and last ranked result."),
	RankedLeaderboard      = s2c("RankedLeaderboard", "RankedService", "Top of the current ranked season ladder."),
	-- (wave H, Chat 30) ---------------------------------------------------------------------------
	RotationStateChanged   = s2c("RotationStateChanged", "RotationService", "Server rotation state (round / results / voting / loading, vote options), per recipient."),
	-- (audit 2026-11-13, Round 4, client_ui_hud #13) ---------------------------------------------------------------------
	SplatPayout            = s2c("SplatPayout", "MatchService", "The coins, streak and first-splat flag one splat paid a player (after CombatantEliminated)."),
}

return Immutable.deepFreeze(Remotes)
