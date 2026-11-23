--!strict
--[[
	Types/Player — per-player settings and the profile view sent to its owner.
	Persistence (DataService, Chat 20) owns the stored schema; this is the replicated shape.
	Owner: Chat 00 (frozen contract). Chat 27B and wave H (Chat 35) additions are marked (additive only).
	(weekly quests build, server helper, 2026-10-10) ProfileView.Quests (schema v6, reference/quests/CONTRACT.md §2).
	(titles build, helper A, 2026-10-12) ProfileView.EquippedTitle (schema v7, reference/titles/build/CONTRACT.md §2).
	(skin crates build, helper A, 2026-10-12) ProfileView.Crates (schema v8, reference/skin_crates/build/CONTRACT.md §1 A).
	(2026-10-13, weapons screen build, helper S) ProfileView.Passives and ProfileView.Seen (schema v9,
	reference/weapons_redesign/build/CONTRACT.md §2.1).
	(2026-10-13, InkShot Inventory build, helper S) ProfileView.Consumables and ProfileView.Boosts (schema v10,
	reference/inventory/build/CONTRACT.md "Consumables").
	(2026-10-30, minimal Weapons screen W3, lm-weapons) ProfileView.SkinByGun (additive at schema v12, no version bump;
	reference/lobby_minimal/build/weapons/CHANGES.md).
	(2026-11-02, FinalSettings systems) PlayerSettings HitSounds / MuteInBackground / Shadows / Particles / UiScale
	(additive SettingsConfig fields; reference/final_settings/build/systems/CHANGES.md).
	(2026-11-08, PartyUI round 2) PlayerSettings PartyInvites (additive SettingsConfig field; reference/party_ui/build/r2).
	(2026-11-10) PlayerSettings MatchView (additive SettingsConfig field; reference/camera_view_setting).
	(2026-11-11) PlayerSettings LastSeenUpdate (additive Hidden SettingsConfig field; reference/update_list/build).
	(2026-11-12) PlayerSettings MissionsPanel (additive Hidden SettingsConfig field; reference/lobby_hud_polished/build/missions).
	(2026-11-18) PlayerSettings ControllerDeadzone / ScrollWheelEquip / ToggleMatchInfo / ReducedVignettes / ShowDeathEffects /
	ShowNametags / DamageMarkerType / OverrideSpecial (additive SettingsConfig fields; reference/settings_newinkshot/build/systems).
]]

local Combat = require(script.Parent.Combat)

export type GraphicsQuality = "Auto" | "Low" | "Medium" | "High"
export type CameraView = "Third" | "First" -- (2026-10-10) third / first person
export type ParticleLevel = "Low" | "Medium" | "High" -- (2026-11-02) the Particles setting
export type PartyInvitePrivacy = "Everyone" | "Friends" | "Nobody" -- (2026-11-08, PartyUI D18) the PartyInvites setting
export type DamageMarkerType = "Stacked" | "Static" | "Off" -- (2026-11-18, NewInkShot Settings) the DamageMarkerType setting

export type PlayerSettings = {
	Version: number,
	MouseSensitivity: number, -- multiplier, 1 = default
	GamepadSensitivity: number,
	TouchSensitivity: number,
	InvertY: boolean,
	FieldOfView: number, -- horizontal degrees
	ToggleSquid: boolean, -- false = hold to swim (default), true = toggle
	AimAssist: boolean, -- gamepad/touch only; never on mouse
	CameraShake: number, -- 0..1
	MasterVolume: number, -- 0..1
	MusicVolume: number,
	SfxVolume: number,
	GraphicsQuality: GraphicsQuality, -- visuals only; gameplay is identical on every tier
	ShowFps: boolean,
	-- (Chat 27B, additive; ranges in Shared/Config/SettingsConfig)
	UiVolume: number, -- 0..1, menu / interface sounds (AudioController's UI bus)
	ColorblindInks: boolean, -- colour-blind-safe inks on this client (visual remap only)
	OnboardingDone: boolean, -- the first-time tips were dismissed (hidden: not a menu option)
	CameraView: CameraView, -- (2026-10-10, additive) third (default) / first person view
	MatchView: CameraView, -- (2026-11-10, additive) the view in matches: first (default) / third person
	-- (2026-10-15, InkShot Settings, additive; ranges in SettingsConfig)
	AimSensitivity: number, -- look speed while zoomed, x the device sensitivity
	AimFovScale: number, -- 0..1 share of each gun's zoom
	ToggleAim: boolean, -- mouse: click to start / stop aiming
	WeaponsVolume: number, -- 0..1, Weapons bus
	MovementVolume: number, -- 0..1, Movement bus
	CrosshairDot: number,
	CrosshairWidth: number,
	CrosshairLength: number,
	CrosshairR: number, -- 0..255
	CrosshairG: number,
	CrosshairB: number,
	CrosshairOutline: boolean,
	CrosshairOutlineT: number, -- 0..1 outline transparency
	-- (2026-11-02, FinalSettings, additive; ranges in SettingsConfig)
	HitSounds: boolean, -- the hit-marker / headshot ticks
	MuteInBackground: boolean, -- silence while the window is in the background
	Shadows: boolean, -- Lighting.GlobalShadows on this client
	Particles: ParticleLevel, -- caps the effects' particles (High = the graphics tier alone)
	UiScale: number, -- 0.8..1.2, the HUD and menus
	PartyInvites: PartyInvitePrivacy, -- (2026-11-08, PartyUI D18) who may invite you to a party
	AvatarRig: "R6" | "R15", -- (2026-11-08, reference/avatar_r6) the body you wear
	LastSeenUpdate: number, -- (2026-11-11, Update List, additive) the newest UpdateLog Update seen (hidden, not an option)
	MissionsPanel: "Open" | "Tucked", -- (2026-11-12, Missions Panel D42, additive) the lobby panel open or tucked away (hidden)
	-- (2026-11-18, NewInkShot Settings, additive; ranges in SettingsConfig)
	ControllerDeadzone: number, -- 0..0.5, the look stick's inner dead zone (0.11 = InputConfig's LookDeadZone)
	ScrollWheelEquip: boolean, -- the mouse wheel cycles the weapon slots
	ToggleMatchInfo: boolean, -- a Match Info key press opens / closes the score-board (false = hold to show)
	ReducedVignettes: boolean, -- the screen-edge vignettes weaker
	ShowDeathEffects: boolean, -- the goo burst when someone is splatted
	ShowNametags: boolean, -- names and titles over other players' heads
	DamageMarkerType: DamageMarkerType, -- Stacked (today) / Static (one running total per enemy) / Off
	OverrideSpecial: boolean, -- every gun draws the default crosshair class
	TutorialStep: number, -- (2026-11-23, first-time tutorial, additive) finished tutorial steps 0..3 (hidden, not an option)
}

export type ProfileStats = {
	Matches: number,
	Wins: number,
	Kills: number,
	Deaths: number,
	TurfInked: number, -- turf points
}

-- (Chat 27B, additive) One finished, rewarded match in ProfileView.RecentMatches (newest first).
export type MatchSummary = {
	MatchId: string,
	ModeId: string,
	MapId: string,
	Result: "Win" | "Loss" | "Draw" | "NoContest",
	Xp: number,
	Currency: number,
	Turf: number, -- turf points inked (rounded)
	Kills: number,
	Deaths: number,
	EndedAt: number, -- unix seconds (server os.time())
}

-- (wave H, Chat 35, additive) One of the four loadouts (Documentation/WAVE_H.md §4.5). Item ids are
-- ItemCatalog ids: Primary / Secondary / Utility are arsenal items of that slot, Special a special.
-- Skins maps each slot name ("Primary" / "Secondary" / "Utility") to the skin id shown (every slot
-- filled; "Default" = the free default skin, the model as authored, when none was chosen).
export type LoadoutSlots = {
	Primary: string,
	Secondary: string,
	Utility: string,
	Special: string,
	Skins: { [string]: string },
	Random: { [string]: boolean }?, -- (profile v11, 2026-10-14, Equip frame v2) slots that roll an owned item per spawn
}

-- (wave H, Chat 35) One owned copy (an item instance) in InventoryView.Items.
export type InventoryItemView = {
	Id: string, -- instance id (stable within the profile)
	ItemId: string, -- ItemCatalog.Items id
	SkinId: string?, -- ItemCatalog.Skins id when this copy is a skin of ItemId
	Serial: number, -- its number in the exists count of its key (skin id or item id); 0 = not numbered yet
}

-- (wave H, Chat 35) The owner's inventory, loadouts and shop numbers. Version bumps on shape changes.
export type InventoryView = {
	Version: number, -- 1
	Coins: number, -- = ProfileView.Currency
	NetWorth: number, -- sum of ItemCatalog.ValueOf(key) over Items (value = price until RAP exists)
	SelectedLoadout: number, -- 1-4
	Loadouts: { LoadoutSlots }, -- exactly 4
	Items: { InventoryItemView }, -- catalog order (shop order, item before its skins)
	Favorites: { string }, -- instance ids
	Exists: { [string]: number }, -- latest known copies per ItemCatalog.CatalogKeys() key (premium skins included; cached server-side)
}

-- (weekly quests, 2026-10-10, schema v6) One quest of the week in QuestsView.Slots (slot 1 Easy, 2 Medium, 3 Hard).
export type QuestSlotView = {
	Tier: string, -- "Easy" | "Medium" | "Hard" (QuestConfig.Tiers)
	Text: string, -- "Splat 25 enemies with the Ink Pistol"
	Target: number,
	Progress: number, -- 0..Target (Round-scoped quests: the best round so far)
	Reward: { Kind: string, Amount: number }, -- { Kind = "Coins", Amount = 500 }
	Done: boolean, -- completed (and paid)
}

-- (weekly quests, 2026-10-10, schema v6) The owner's quests of the week (QuestService draws and counts them).
export type QuestsView = {
	Enabled: boolean, -- QuestConfig.Enabled (false: the panel hides the quests)
	Week: number, -- the Shared/Quests/QuestWeek week the slots belong to; 0 = none drawn yet
	ResetsAt: number, -- unix time the week resets (QuestWeek.resetsAt(Week)); 0 while none are drawn
	Slots: { QuestSlotView }, -- 0..QuestConfig.SlotsPerWeek, tier order
}

-- Sent to the owning client in PlayerDataSync. Never trusted when sent back.
export type ProfileView = {
	SchemaVersion: number,
	Level: number,
	Xp: number,
	XpToNextLevel: number,
	Currency: number,
	-- (wave H) legacy view of the selected loadout (WeaponId = Primary) for code that predates slots
	Loadout: Combat.Loadout,
	OwnedWeapons: { Combat.WeaponId }, -- (wave H) owned weapon item ids (derived from Inventory.Items)
	OwnedCosmetics: { string },
	Settings: PlayerSettings,
	Stats: ProfileStats,
	RecentMatches: { MatchSummary }?, -- (Chat 27B) newest first, at most ProgressionConfig.RecentMatchesKept
	Inventory: InventoryView?, -- (wave H, Chat 35) set from profile schema v4 on
	-- (weapon showroom, 2026-10-08, schema v5) all-time splats per weapon item id (the showroom's KILLS chip)
	WeaponKills: { [string]: number }?,
	-- (weekly quests, 2026-10-10, schema v6) the week's quests and when they reset
	Quests: QuestsView?,
	-- (titles build, 2026-10-12, schema v7) the equipped title (a Shared/Config/TitleConfig id), "" = none. The owned
	-- titles are the OwnedCosmetics whose ItemCatalog Slot is "Title".
	EquippedTitle: string?,
	-- (skin crates build, 2026-10-12, schema v8) unopened crates per Shared/Config/CrateConfig crate id (absent = 0); the
	-- opening log stays server-only. Crate skins are ordinary skin copies in Inventory.Items.
	Crates: { [string]: number }?,
	-- (weapons screen build, 2026-10-13, schema v9) the passives equipped per weapon item id (Shared/Config/PassiveConfig
	-- passive ids, at most PassiveConfig.Slots each, kept in every loadout; the unlocks are worked out from WeaponKills)
	-- and the NEW-badge keys already seen ("Skin:<SkinId>", "Passive:<ItemId>.<PassiveId>": PassiveConfig.seenKey),
	-- oldest first, at most PassiveConfig.MaxSeen.
	Passives: { [string]: { string } }?,
	Seen: { string }?,
	-- (InkShot Inventory build, 2026-10-13, schema v10) the consumables held per Shared/Config/ConsumableConfig item id
	-- (0..MaxOwned; a used-up item can stay at 0) and the 2× boosts as unix seconds they run until (Xp / Coins; a boost is
	-- active while workspace:GetServerTimeNow() < until; absent = never used).
	Consumables: { [string]: number }?,
	Boosts: { Xp: number?, Coins: number? }?,
	-- (InkShot Settings build, 2026-10-15, schema v12) the player's rebound keys: Shared/Input/KeyBinds action id -> { main,
	-- spare? } key names (Enum.KeyCode / mouse-button names); only rows that differ from the defaults (KeyBindsController)
	KeyBinds: { [string]: { string } }?,
	-- (minimal Weapons screen W3, 2026-10-30, additive at schema v12) the skin worn per gun: arsenal item id -> skin id
	-- (only non-default skins; absent = "Default"). RequestWearSkin writes it and every saved loadout slot holding the gun.
	SkinByGun: { [string]: string }?,
}

return {}
