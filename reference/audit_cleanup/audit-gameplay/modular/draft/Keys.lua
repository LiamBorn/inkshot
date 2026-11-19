--!strict
--[[
	Keys — every attribute name, CollectionService tag and well-known instance name in one place.

	Never type these strings inline: typos in attribute/tag names fail silently in Roblox.
	Owner: Chat 00 (frozen contract). New keys are added by the integrator on request.
	Reference: Documentation/CONTRACTS.md §Replicated state, Documentation/PAINT_API.md §Map authoring.
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

return Immutable.deepFreeze({
	-- Attributes on ReplicatedStorage.Combatants.<CombatantId> (Folder). Written only by the server.
	CombatantAttributes = {
		Id = "Id", -- number (CombatantId)
		Kind = "Kind", -- "Player" | "Bot"
		UserId = "UserId", -- number (players only)
		DisplayName = "DisplayName", -- string
		TeamId = "TeamId", -- number
		PaintOwnerId = "PaintOwnerId", -- number 0..255
		State = "State", -- number (CharacterState.Id), server-confirmed
		HP = "HP", -- number
		MaxHP = "MaxHP", -- number
		Ink = "Ink", -- number (quantised, ≤10 Hz updates)
		MaxInk = "MaxInk", -- number
		SpecialCharge = "SpecialCharge", -- number 0..1
		SpecialReady = "SpecialReady", -- boolean
		-- (2026-10-07, Gameplay Polishing) number (ServerTime): the special can't be used before this (SpecialConfig.Lock:
		-- the seconds after a spawn and after a use); the HUD's ability slot counts it down
		SpecialLockedUntil = "SpecialLockedUntil",
		WeaponId = "WeaponId", -- string
		SubWeaponId = "SubWeaponId", -- string
		SpecialId = "SpecialId", -- string
		Alive = "Alive", -- boolean
		RespawnAt = "RespawnAt", -- number (ServerTime) while dead: the automatic respawn
		-- (2026-10-11, respawn grace) number (ServerTime) while dead: the death screen's countdown ends and RESPAWN NOW is
		-- allowed from here; RespawnAt = this + PlayerConfig.Respawn.RespawnNow.AutoGrace for a player, = this for a bot.
		-- Written just before RespawnAt (RespawnService RespawnModel._publish).
		RespawnReadyAt = "RespawnReadyAt",
		SpawnProtected = "SpawnProtected", -- boolean, mirrors the SpawnProtected modifier
		-- (2026-10-16, Teleporting InkShot D9) boolean: true while the combatant dealt or took weapon / ability damage in
		-- the last 4 s (DamageService; CombatWindow); false otherwise, after a splat or a respawn, and once the match ends
		InCombat = "InCombat",
		Kills = "Kills", -- number (current match)
		Deaths = "Deaths",
		Assists = "Assists",
		TurfPoints = "TurfPoints", -- number (current match)
		-- (2026-10-21, FinalGameplayHUD D11; reference/final_gameplay_hud/build/CHANGES.md) number: the combatant's live splat
		-- streak this match (MatchMachine.HandleElimination; 0 after a splat and at a match start), so every client can
		-- announce anyone's streak, players who join mid-round included
		Streak = "Streak",
		-- (wave H, Chat 30; Documentation/WAVE_H.md §4.3; written by Chats 32 / 36)
		AvatarUserId = "AvatarUserId", -- number: whose avatar the combatant wears (players: own UserId; thumbnails)
		ActiveSlot = "ActiveSlot", -- number 1-3 (Primary / Secondary / Utility)
		Ammo = "Ammo", -- number: rounds in the active slot's magazine
		MagSize = "MagSize", -- number: the active slot's magazine size
		Reloading = "Reloading", -- boolean
		ReloadEndsAt = "ReloadEndsAt", -- number (ServerTime) while reloading
		InspectEndsAt = "InspectEndsAt", -- number (ServerTime) while the gun inspect plays; nil otherwise (gun inspect, 2026-10-10)
		InspectHoldAt = "InspectHoldAt", -- number (seconds into the motion) while its player holds the inspect still; nil otherwise (weapon inspect build, 2026-11-10)
		WeaponPrimary = "WeaponPrimary", -- string (item id)
		WeaponSecondary = "WeaponSecondary", -- string (item id)
		WeaponUtility = "WeaponUtility", -- string (item id)
		SkinPrimary = "SkinPrimary", -- string (skin id)
		SkinSecondary = "SkinSecondary", -- string (skin id)
		SkinUtility = "SkinUtility", -- string (skin id)
		-- (titles build, 2026-10-12; reference/titles/build/CONTRACT.md §2) string: the TitleConfig id worn over the
		-- head, nil = none. Written only by TitleService (a player's from their profile; a bot's only by the admin test)
		TitleId = "TitleId",
	},

	-- Attributes on character models (players' and bots').
	CharacterAttributes = {
		CombatantId = "CombatantId", -- number: which combatant this character belongs to
	},

	-- Attributes on Player objects.
	PlayerAttributes = {
		CombatantId = "CombatantId", -- number: the player's combatant (set by CharacterService)
		-- (Chat 28, additive) the player's visible ranked rank for lobby / scoreboard UI, written by
		-- RankedService with every RankedStatus publish (Types/Net RankedRank.Tier / .Division).
		RankTier = "RankTier", -- number
		RankDivision = "RankDivision", -- number
		-- (wave H, Chat 30) written by RotationService / InventoryService (Chats 31 / 35)
		Deployed = "Deployed", -- boolean: the player is a combatant in the running round (false = lobby)
		LoadoutIndex = "LoadoutIndex", -- number 1-4: the selected loadout
		-- (admin panel, 2026-10-08) written by AdminService: reference/admin_panel/CONTRACT.md
		IsAdmin = "IsAdmin", -- boolean: the player's UserId is on the admin list (enables the command bar)
		CanPickR15 = "CanPickR15", -- boolean: may pick R15 in Settings (AvatarService sets it; the list is server-only) (audit 2026-11-12, shared#47)
		AdminFly = "AdminFly", -- boolean: admin fly mode is on (MovementController flies the character)
		AdminFrozen = "AdminFrozen", -- boolean: an admin froze this player (UI hint only; the server locks them)
		AdminNameTags = "AdminNameTags", -- boolean: this admin sees name tags through walls (the nametags command, "me")
		-- (admin dashboard, 2026-10-14) the admin powers, written only by AdminService.Powers ("Admin" .. power;
		-- reference/admin_dashboard/build/CONTRACT.md §2): flags true / nil, scales a number / nil (nil = 1x), text / nil
		AdminGod = "AdminGod", -- boolean: god mode (the god command; PowerEffects keeps the Invulnerable modifier on)
		AdminInfInk = "AdminInfInk", -- boolean: no ink cost, magazines stay full
		AdminExplosive = "AdminExplosive", -- boolean: every shot that lands explodes
		AdminSpeed = "AdminSpeed", -- number 0.5-3: movement speed multiplier
		AdminJump = "AdminJump", -- number 1-4: jump height multiplier
		AdminFireRate = "AdminFireRate", -- number 1-3: fire rate multiplier
		AdminAutoAim = "AdminAutoAim", -- boolean: full aim assist on mouse
		AdminOneShot = "AdminOneShot", -- boolean: weapon / bomb hits splat
		AdminFastRespawn = "AdminFastRespawn", -- boolean: respawn ready at once, auto respawn in 1.5 s
		AdminInfSpecial = "AdminInfSpecial", -- boolean: the special is always ready
		AdminBigInk = "AdminBigInk", -- boolean: paint radius x2
		AdminWeapon = "AdminWeapon", -- string: the weapon id this player spawns with until changed
		AdminSpectate = "AdminSpectate", -- string: the UserId of the player this admin's camera follows
		-- (titles build, 2026-10-12) string: the player's equipped title (TitleConfig id), nil = none; written only by
		-- TitleService from the profile's EquippedTitle (the lobby reads it: no combatant record there)
		TitleId = "TitleId",
		-- (Lobby HUD, 2026-10-12) number: the player's all-time wins (profile Stats.Wins), mirrored by DataService on every
		-- profile sync, for the lobby's Players list
		Wins = "Wins",
	},

	-- Attributes on ReplicatedStorage.Teams.<TeamId> folders (written by TeamService).
	TeamAttributes = {
		TeamId = "TeamId", -- number
		DisplayName = "DisplayName", -- string
		Color = "Color", -- Color3
	},

	-- Attributes on ReplicatedStorage describing the current match (written by MatchService).
	MatchAttributes = {
		MatchId = "MatchId", -- string
		MatchPhase = "MatchPhase", -- Types/Match.MatchPhase
		ModeId = "ModeId", -- string
		MapId = "MapId", -- string
		PhaseEndsAt = "PhaseEndsAt", -- number (ServerTime)
		MatchEndsAt = "MatchEndsAt", -- number (ServerTime)
	},

	-- (matchmaking, 2026-10-20; reference/matchmaking/build/CONTRACT.md) cross-server matchmaking. On ReplicatedStorage,
	-- written only by the server: ServerRole by Server.Bootstrap before any remote exists, the Match* roster values by
	-- MatchmakingService's MatchPlaceReceiver on a match server (the arrival screen reads them); MatchTeamId is on each
	-- arriving Player (the record's team, before MatchService assigns teams at Loading).
	MatchmakingAttributes = {
		ServerRole = "ServerRole", -- "Lobby" | "Match": a lobby server (rotation + queues) or a reserved match server
		MatchQueueId = "MatchQueueId", -- string: the playlist the match server's match was formed from
		MatchTeamSize = "MatchTeamSize", -- number: players per team (nil in free-for-all)
		MatchSize = "MatchSize", -- number: the match's seats (TeamSize x TeamCount, or the playlist's MaxPlayers)
		MatchBots = "MatchBots", -- number: the seats bots took when the match started
		MatchRosterExpected = "MatchRosterExpected", -- number: the humans the match record names
		MatchRosterReady = "MatchRosterReady", -- number: of those, arrived with their profile loaded
		RoundCountdown = "RoundCountdown", -- (2026-11-08) string: "Waiting" (for everyone to load in), "Running" (the number counts to PhaseEndsAt), nil = no countdown
		MatchTeamId = "MatchTeamId", -- number on a Player: the team the match record gives them (0 = free-for-all)
	},

	-- (admin panel, 2026-10-08) Attributes on ReplicatedStorage written only by AdminService (admin commands):
	-- session state, never saved; a new server starts without them. reference/admin_panel/CONTRACT.md
	AdminAttributes = {
		NameTagsForAll = "NameTagsForAll", -- boolean: every player sees name tags (the nametags command, "everyone")
		-- (admin dashboard, 2026-10-14) the match tools' switches, written by the services the admin commands call
		-- (MatchService:PauseClock, BotService:SetFrozen, RotationService:SetRoundsEnabled); nil = off
		MatchClockPaused = "MatchClockPaused", -- boolean: the match clock is paused (pausetimer)
		BotsFrozen = "BotsFrozen", -- boolean: every bot is frozen (freezebots)
		RotationOff = "RotationOff", -- boolean: the round rotation starts no new rounds (rotation)
	},

	-- Attributes on services / roots used for diagnostics and tests.
	BootAttributes = {
		BootState = "BootState", -- "Booting" | "Ready" | "Failed" (on Server and Client roots)
		BootError = "BootError", -- string
		ServerBootState = "ServerBootState", -- on ReplicatedStorage, mirrors the server's BootState
		-- Chat 25 (additive, Studio perf tools): on ReplicatedStorage while a stress capture runs,
		-- "<label>|<window end, server time>"; clients (DiagnosticsController) capture the same window.
		PerfCaptureWindow = "PerfCaptureWindow",
	},

	-- Attributes on map models (ServerStorage.Maps.<MapId>).
	MapAttributes = {
		DisplayName = "DisplayName", -- string
		SupportedModes = "SupportedModes", -- comma-separated mode ids, or "*"
		MaxPlayers = "MaxPlayers", -- number
		IsTestMap = "IsTestMap", -- boolean
		Symmetry = "Symmetry", -- string, e.g. "Rotate180" (Chat 16 conventions)
	},

	-- Attributes on parts tagged PaintSurface (all optional; defaults in PAINT_API.md).
	PaintAttributes = {
		Paintable = "Paintable", -- boolean, default true
		Scoreable = "Scoreable", -- boolean, default: true for Floor/Slope faces, false otherwise
		WallSwimmable = "WallSwimmable", -- boolean, default: true for Wall faces
		PaintFaces = "PaintFaces", -- string "Top,Front,..." limiting which faces are registered
		-- (Chat 28, QA-03) written by the SERVER on every map part before the map replicates: the
		-- part's exact CFrame as text (SurfaceMapping.EncodeFrame). Roblox replicates off-axis part
		-- rotations lossily; clients build their paint grid from this instead (bit-identical grids).
		CanonicalFrame = "CanonicalFrame",
	},

	-- Attributes on spawn / objective markers.
	MarkerAttributes = {
		TeamId = "TeamId", -- number (0 = any team / FFA)
		ObjectiveId = "ObjectiveId", -- string
		ObjectiveKind = "ObjectiveKind", -- string, e.g. "FlagBase"
		BotNodeKind = "BotNodeKind", -- string (Chat 16 conventions)
	},

	-- Folder names inside a map model (Documentation/MAP_AUTHORING.md).
	MapFolders = {
		Geometry = "Geometry",
		Spawns = "Spawns",
		Volumes = "Volumes",
		Objectives = "Objectives",
		BotNodes = "BotNodes",
		Decor = "Decor",
		-- (2026-10-11, base forcefields; Shared/Config/BaseFieldConfig) TeamForcefields.<TeamId>: field panels + zones
		TeamForcefields = "TeamForcefields",
	},

	-- CollectionService tags.
	Tags = {
		PaintSurface = "PaintSurface", -- BasePart whose faces are registered with the TurfGrid
		SpawnPoint = "SpawnPoint", -- BasePart marking a team spawn pad
		KillVolume = "KillVolume", -- BasePart; entering it kills the combatant (water, pits)
		ObjectiveMarker = "ObjectiveMarker", -- BasePart/Attachment for mode objectives
		BotNode = "BotNode", -- navigation hint for bots
		MapBounds = "MapBounds", -- BasePart describing the playable volume
		NoPaint = "NoPaint", -- BasePart that must never receive paint (overrides PaintSurface)
		-- Chat 06B (additive): grates and rails (INKWAVE level blocks; MAP_AUTHORING §4). The server puts
		-- tagged parts in CollisionGroups.Grate at runtime; they are never inked.
		Grate = "Grate", -- kids stand on it; squids, ink, shots and the camera pass through
		Rail = "Rail", -- a grate kids cannot walk through but can balance on (feet snap to its top)
		-- (2026-10-11, base forcefields; Shared/Maps/BaseFields) parts in a map's TeamForcefields.<TeamId> folder
		BaseForcefield = "BaseForcefield", -- a field panel: stops every shot, enemies of its team cannot pass it
		BaseZone = "BaseZone", -- the protected inside of a team's base (no enemies, no hostile damage, no enemy ink)
	},

	-- Physics collision group names (values are the registered PhysicsService group names).
	CollisionGroups = {
		CharacterBody = "InkwaveBody", -- gameplay root colliders (Chat 03 CharacterRig); kid form
		CharacterVisual = "InkwaveVisual", -- non-colliding visual/puppet parts
		Grate = "InkwaveGrate", -- grates: kids stand on them; squids, ink, shots and camera pass through
		CharacterSquid = "InkwaveSquid", -- Chat 06B (additive): squid-form collider; passes through grates
		GratePass = "InkwaveGratePass", -- Chat 06B (additive): query-only group (camera rays) that passes grates
	},

	-- Well-known instance names.
	Instances = {
		SharedRoot = "Shared", -- ReplicatedStorage.Shared
		RemotesFolder = "Remotes", -- ReplicatedStorage.Remotes (created by the server Net layer)
		CombatantsFolder = "Combatants", -- ReplicatedStorage.Combatants (replicated records)
		TeamsFolder = "Teams", -- ReplicatedStorage.Teams (team folders with attributes)
		PaintOwnersFolder = "PaintOwners", -- ReplicatedStorage.PaintOwners.<OwnerId> Color3Values
		ActiveMap = "ActiveMap", -- Workspace.ActiveMap (the loaded map)
		BotCharacters = "BotCharacters", -- Workspace.BotCharacters
		MapsFolder = "Maps", -- ServerStorage.Maps (map sources, not managed by sync)
		ServerRoot = "Server", -- ServerScriptService.Server
		ClientRoot = "Client", -- PlayerScripts.Client
		DevBridge = "DevBridge", -- ServerScriptService.Server.DevBridge (Studio-only BindableFunction)
		AvatarsFolder = "Avatars", -- ReplicatedStorage.Avatars.<CombatantId> (+ Default) appearance templates (AvatarService)
		-- (wave H, Chat 30) the designer's ScreenGuis: authored in Studio as StarterGui.UI (never synced);
		-- UiTemplateService moves the folder to ReplicatedStorage.UITemplates at server boot (runtime only)
		-- and the client (UiScreens) clones each screen once into PlayerGui.
		StarterUi = "UI", -- StarterGui.UI (Folder, the authored screens)
		UiTemplates = "UITemplates", -- ReplicatedStorage.UITemplates (the same folder while a server runs)
	},

	-- (wave H, Chat 30) ScreenGui names inside StarterGui.UI / ReplicatedStorage.UITemplates.
	UiScreens = {
		LobbyScreen = "LobbyScreen",
		WeaponsScreen = "WeaponsScreen", -- (2026-10-13) replaces LoadoutScreen + LoadoutEditScreen (now in StarterGui.UI.Drafts)
		InventoryScreen = "InventoryScreen", -- (2026-10-13, Inventory build; reference/inventory) crates + consumables (InventoryController)
		WeaponShopScreen = "WeaponShopScreen",
		GameplayHUDScreen = "GameplayHUDScreen",
		CombatTextScreen = "CombatTextScreen",
		SplattedScreen = "SplattedScreen",
		StageMapScreen = "StageMapScreen",
		ResultsScreen = "ResultsScreen",
		MapVotingScreen = "MapVotingScreen",
		JudgingScreen = "JudgingScreen",
		InkSplatterScreen = "InkSplatterScreen",
		-- (2026-10-08, weapon showroom) the bundle card (a popup over the lobby) and the showroom's showcase HUD
		MonetizationPackScreen = "MonetizationPackScreen",
		GunPreviewScreen = "GunPreviewScreen",
		-- (match end build, 2026-10-09) the round-end show: the MVP banner, the team bars, the top-5 line-up
		MVPWinnerScreen = "MVPWinnerScreen",
		JudgingMeterScreen = "JudgingMeterScreen",
		Top5PlayersScreen = "Top5PlayersScreen",
		-- (2026-10-10) the Tab leaderboard (MatchHud) with the weekly quests panel (QuestController)
		LeaderboardQuestsScreen = "LeaderboardQuestsScreen",
		-- (2026-10-10) the SETTINGS panel (UIController Menus: Screens/Settings -> SettingsDesigner; ScreenPolicy "Settings")
		SettingsScreen = "SettingsScreen",
		-- (2026-10-11) the "Quest Completed" banner (QuestController.QuestToast; ScreenPolicy "Toast")
		QuestCompletedScreen = "QuestCompletedScreen",
		-- (2026-10-13, Equip frame; reference/equip_frame/PLAN.md) the loadout picker on respawn and at the lobby
		-- SPAWN (Controllers.EquipController; ScreenPolicy "Popup" Order 7)
		EquipScreen = "EquipScreen",
		-- (2026-10-19, LobbyHUDNew build; reference/lobby_hud_new/build/CONTRACT.md) the lobby's Gamemodes screen (Figma
		-- InkShot Gamemodes 962:26; Controllers.GamemodesController) and Pass screen (this week's quests until a Season
		-- Pass is designed; Controllers.PassController); ScreenPolicy "Menu" 45 / 39
		GamemodesScreen = "GamemodesScreen",
		PassScreen = "PassScreen",
		-- (2026-10-29, Lobby Minimal C15; reference/lobby_minimal/build/crates) the crate opening's results frame
		CrateOpenScreen = "CrateOpenScreen",
		-- (2026-10-20, matchmaking build; reference/matchmaking/build/CONTRACT.md) the search banner (Figma 1160:242;
		-- Controllers.MatchmakingController; ScreenPolicy "Toast" Order -1 -> DisplayOrder 54)
		MatchmakingScreen = "MatchmakingScreen",
		-- (2026-11-08, PartyUI build; reference/party_ui/build/CHANGES.md) the party screen (Figma InkShot PartyUI 1761:1812;
		-- Controllers.PartyController; ScreenPolicy "Menu" Order -3 -> DisplayOrder 37)
		PartyScreen = "PartyScreen",
		-- (2026-11-11, Update List build; reference/update_list/build/CONTRACT.md) the WHAT'S NEW screen (Figma InkShot
		-- UpdateList 1701:101; Controllers.UpdateListController; ScreenPolicy "Menu" Order -4 -> DisplayOrder 36)
		UpdateListScreen = "UpdateListScreen",
	},

	-- (wave H, Chat 30) Designer attributes on the authored screens (read by Client/UI UiScale and BigText).
	UiAttributes = {
		DesignWidth = "DesignWidth", -- number on a ScreenGui: authoring width (default 1920)
		DesignHeight = "DesignHeight", -- number on a ScreenGui: authoring height (default 1080)
		BaseThickness = "BaseThickness", -- number on a UIStroke: thickness at the design size
		BaseBlur = "BaseBlur", -- number on a UIShadow: blur radius at the design size
		BaseOffset = "BaseOffset", -- Vector2 on a UIShadow: offset at the design size
		BaseSpread = "BaseSpread", -- number on a UIShadow: spread at the design size
		FitLine = "FitLine", -- boolean on a one-line TextLabel: may be drawn above Roblox's 100 px text cap
		BaseSize = "BaseSize", -- UDim2 written on a FitLine label: its authored Size
		BaseMaxTextSize = "BaseMaxTextSize", -- number on a UITextSizeConstraint: MaxTextSize at the design size
		BaseMinTextSize = "BaseMinTextSize", -- number on a UITextSizeConstraint: MinTextSize at the design size
		BigText = "BigText", -- boolean on a Frame: an image-digit text container (BigText)
		Text = "Text", -- string on a BigText container
		FillColor = "FillColor", -- Color3 on a BigText container
		LineColor = "LineColor", -- Color3 on a BigText container
		Align = "Align", -- "Center" | "Left" | "Right" on a BigText container
		DesignSize = "DesignSize", -- number on a BigText container: font px at 1920x1080 (default 150)
		DW = "DW", -- number: the container's design width (px)
		DH = "DH", -- number: the container's design height (px)
	},
})
