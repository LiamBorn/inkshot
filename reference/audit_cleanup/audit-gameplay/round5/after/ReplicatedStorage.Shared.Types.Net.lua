--!strict
--[[
	Types/Net — payload type for every message in Networking/Remotes.

	Wire rules (Documentation/NETWORK.md): payloads are a single table; dictionaries use string keys
	only; arrays are contiguous; no mixed tables; no Instances except where stated; buffers are
	allowed (and preferred for dense data). Unreliable payloads must stay under 900 bytes.
	Clients REQUEST, the server DECIDES: every ClientToServer payload is treated as hostile input.
	Owner: Chat 00 (frozen contract).
]]

local Core = require(script.Parent.Core)
local Combat = require(script.Parent.Combat)
local Match = require(script.Parent.Match)
local Player = require(script.Parent.Player)

type CombatantId = Core.CombatantId
type TeamId = Core.TeamId
type ServerTime = Core.ServerTime

------------------------------------------------------------------------------------------------
-- Client -> Server
------------------------------------------------------------------------------------------------

export type ClientReady = { ClientVersion: string? }
-- (audit 2026-11-14, shared#20: not a bug) also the payload of the empty requests RequestCancelSuperJump,
-- RequestLeaveQueue, MatchLoadedIn, RequestPaintSnapshot, RequestRespawnNow and RequestSlide: the client sends {},
-- and the validators that check them accept this shape, the optional ClientVersion included

export type CharacterStateRequest = {
	Seq: number,
	State: number, -- CharacterState.Id (validated with CharacterState.IsValidId)
	ClientTime: ServerTime,
}

export type AimUpdate = {
	Yaw: number, -- radians
	Pitch: number, -- radians
}

export type WeaponFireRequest = Combat.WeaponFireRequest
export type WeaponActionRequest = Combat.WeaponActionRequest

export type DodgeRollRequest = {
	Seq: number,
	Direction: Vector3, -- desired horizontal roll direction
	ClientTime: ServerTime,
}

export type BombThrowRequest = {
	Seq: number,
	SubWeaponId: Combat.SubWeaponId,
	Origin: Vector3,
	Direction: Vector3,
	ClientTime: ServerTime,
}

export type SpecialUseRequest = {
	Seq: number,
	SpecialId: Combat.SpecialId,
	ClientTime: ServerTime,
	AimDirection: Vector3?,
}

-- (audit 2026-11-13, Round 5, server_match#45) neither special request carries TargetPosition any more (never sent or read)
export type SpecialActionRequest = {
	Seq: number,
	SpecialId: Combat.SpecialId,
	Action: string, -- special-specific ("Throw", "Release", ...)
	ClientTime: ServerTime,
	AimDirection: Vector3?,
}

export type SuperJumpRequest = {
	TargetKind: "Spawn" | "Combatant",
	TargetCombatantId: CombatantId?,
}

export type ObjectiveActionRequest = {
	ObjectiveId: string,
	Action: string,
}

export type SetLoadoutRequest = Combat.Loadout

export type SaveSettingsRequest = Player.PlayerSettings

-- (2026-10-15, InkShot Settings build: key rebinding) DataService: Version = Shared/Input/KeyBinds.Version; Binds = the
-- KeyBinds rows that differ from the defaults (action id -> 0..2 Enum.KeyCode / MouseButton1-3 names, no key twice).
export type SaveKeyBindsRequest = { Version: number, Binds: { [string]: { string } } }

export type JoinQueueRequest = { QueueId: string }

export type PartyActionRequest = {
	-- (2026-11-08, PartyUI D19) GameInvite: the sender just sent TargetUserId a Roblox invite from the party screen (the
	-- server remembers it for QueueConfig.Party.GameInviteTtl, so their arrival with LaunchData PartyFrom joins the party)
	Action: "Create" | "Invite" | "Accept" | "Decline" | "Leave" | "Kick" | "Promote" | "GameInvite",
	TargetUserId: number?,
	PartyId: string?,
}

export type SetReadyRequest = { Ready: boolean }

export type CustomLobbyActionRequest = {
	Action: "Create" | "Join" | "Leave" | "Kick" | "UpdateSettings" | "AssignTeam" | "Start" | "Close",
	Code: string?, -- lobby code for Join
	Settings: Match.MatchSettings?,
	TargetUserId: number?,
	TeamId: TeamId?,
}

-- (Chat 27B) QUIT MATCH: the MatchId (the MatchId attribute) of the match being quit. MatchService
-- answers every request with Notify { Kind = "LeftMatch", Data = { MatchId, Ok, Reason? } }.
export type LeaveMatchRequest = { MatchId: string }

-- (2026-10-12, live fix: slow devices) MapReady: this client has the new Workspace.ActiveMap, named by MapId (the MapId
-- match attribute, else MatchConfig.Map.LobbyMapId). MatchService ignores a MapId that is not the active map's.
export type MapReadyRequest = { MapId: string }

export type ClientDiagnostics = {
	Fps: number,
	Ping: number, -- milliseconds
	GraphicsQuality: Player.GraphicsQuality?,
}

export type DebugCommandRequest = {
	Command: string,
	Args: { any }?,
}

-- (wave H, Chat 30; Documentation/WAVE_H.md §4.2) Shapes are contracts; Shared/Networking/RequestSchemas
-- holds a strict validator for each (ranges below). The owners decide everything else server-side.

-- RotationService: lobby SPAWN. LoadoutIndex 1-4 (nil = the player's selected loadout).
export type DeployRequest = { LoadoutIndex: number? }

-- RotationService: one vote per player, changeable until the vote locks. MapId must be an offered option.
-- (map voting 2026-10-22, reference/map_voting/build/CONTRACT.md) Exactly one field (RequestSchemas: 1-64 chars each):
-- OptionId = an offered RotationVoteOption.Id (the vote screen V2; "Lobby" is reserved for the arcade show's LOBBY,
-- handled by a match server's vote), MapId = the V1 screen (the rollback): the first offered option on that map.
export type MapVoteRequest = { OptionId: string?, MapId: string? }

-- WeaponService: Slot 1 = Primary, 2 = Secondary, 3 = Utility (WeaponSlot). Seq increases per stream.
export type SwitchSlotRequest = { Seq: number, Slot: number, ClientTime: ServerTime }

-- WeaponService: reload Slot's magazine from the ink tank (partial reloads allowed).
export type ReloadRequest = { Seq: number, Slot: number, ClientTime: ServerTime }

-- (2026-10-14, GameplayNew quick melee) WeaponService/Melee: a gun-butt swing starts at ClientTime, aimed along
-- Direction (a unit vector: the crosshair); the server lands it MeleeConfig.WindUp later.
export type MeleeRequest = { Seq: number, ClientTime: ServerTime, Direction: Vector3 }

-- InventoryService: Index 1-4; item ids (ItemCatalog); Skins maps a slot name ("Primary" / "Secondary" /
-- "Utility") to a skin id.
export type SaveLoadoutRequest = {
	Index: number,
	Primary: string,
	Secondary: string,
	Utility: string,
	Special: string,
	Skins: { [string]: string }?,
	Random: { [string]: boolean }?, -- (2026-10-14, Equip frame v2) slots that roll an owned item at every spawn
}

-- (2026-10-14, Equip frame v2) InventoryService: the Equip frame's slots for the next spawn of this match (not saved).
-- The slots hold real items (a Random slot holds its fallback); Random lists the slots that roll at the spawn.
export type EquipLoadoutRequest = {
	Primary: string,
	Secondary: string,
	Utility: string,
	Special: string,
	Skins: { [string]: string }?,
	Random: { [string]: boolean }?,
}

-- InventoryService: equip loadout Index 1-4 (applies on the next spawn).
export type SelectLoadoutRequest = { Index: number }

-- InventoryService: buy ItemId (optionally one of its skins); the server prices and validates it.
export type PurchaseItemRequest = { ItemId: string, SkinId: string? }

-- (weapon showroom, 2026-10-08) StoreService: buy (Kind "Buy") or gift (Kind "Gift", to RecipientUserId; Studio test
-- players have negative ids) the Robux bundle BundleId (Shared/Config/BundleCatalog). The server checks it and prompts
-- the developer product itself; the answers come on Notify (StoreResult / StoreCatalog / GiftReceived, below).
-- (Shop build, shop-systems, 2026-11-04) Or buy a gem pack (Kind "Pack", PackId: Shared/Config/ShopCatalog Packs) or one
-- of today's daily deals (Kind "Deal", DealId: a ShopCatalog DealPool id). A request carries only the id its Kind needs
-- (RequestSchemas); RecipientUserId only with a bundle.
-- (Shop v2, shop2-server, 2026-11-11) Or buy a CRATES & BOOSTS offer with gems (Kind "Offer", OfferId: ShopCatalog
-- Offers), and a Gift names exactly one of BundleId / DealId / PackId (with RecipientUserId). Offers are never gifted.
export type StorePurchaseRequest = {
	Kind: "Buy" | "Gift" | "Pack" | "Deal" | "Offer",
	BundleId: string?, -- Buy / Gift
	PackId: string?, -- (Shop build) Pack; (Shop v2) or Gift
	DealId: string?, -- (Shop build) Deal; (Shop v2) or Gift
	OfferId: string?, -- (Shop v2) Offer
	RecipientUserId: number?, -- Gift
}

-- (Shop v2, shop2-server, 2026-11-11) StoreService: the Shop's gift picker asks which players in this server own the item
-- (answered on Notify GiftCheck, below; read-only).
export type GiftCheckRequest = { Kind: "Bundle" | "Deal" | "Pack", Id: string }

-- (2026-10-13, weapons screen build, helper S) InventoryService: equip Passives (0..PassiveConfig.Slots of the weapon's
-- PassiveConfig ids, unlocked by the profile's WeaponKills; empty = take them all off) on the owned weapon ItemId,
-- answered on Notify PassiveResult { ItemId, Ok, Reason? }; and mark NEW-badge Keys as seen ("Skin:<SkinId>",
-- "Passive:<ItemId>.<PassiveId>"; at most PassiveConfig.MaxSeenPerRequest, unknown keys ignored, no answer).
export type SetPassivesRequest = { ItemId: string, Passives: { string } }
export type MarkSeenRequest = { Keys: { string } }
-- (2026-10-30, minimal Weapons screen W3, lm-weapons) InventoryService: wear SkinId ("Default" = none) on the owned gun
-- ItemId, saved per gun; answered on Notify WearSkinResult { ItemId, SkinId, Ok, Reason? }.
export type WearSkinRequest = { ItemId: string, SkinId: string }
-- (2026-11-08, FinalWeapons FAVORITE) InventoryService: On adds the owned gun ItemId to the saved favourites (the profile's
-- Favorites, instance ids), off removes it; answered on Notify SetFavoriteResult { Ok, ItemId?, On?, Reason? }.
export type SetFavoriteRequest = { ItemId: string, On: boolean }

-- (2026-10-13, InkShot Inventory build, helper S) CrateService: open Count (1..CrateConfig.MaxOpen) crates of CrateId from
-- the Inventory (lobby only), answered on Notify CrateResult. ConsumableService: use one ItemId
-- (Shared/Config/ConsumableConfig; Slot = the weekly quest slot 1..3 for a Quest Reroll), answered on Notify UseItemResult.
export type OpenCrateRequest = { CrateId: string, Count: number }
export type UseItemRequest = { ItemId: string, Slot: number? }
-- (2026-11-04, Missions build, ms-systems; reference/missions/build/CONTRACT.md §4) MissionsService: CLAIM a done, unclaimed
-- Daily (1..6) / Special (1 Daily3, 2 Weekly3) mission or a reached season-track Tier (1..19), answered on Notify
-- MissionClaimResult; RESET today's unfinished, unclaimed daily challenges once a UTC day (Day = the UTC day the client's view
-- shows; another day is refused), answered on Notify MissionsResetResult.
export type ClaimMissionRequest = { Kind: "Daily" | "Special" | "Tier", Slot: number }
export type MissionsResetRequest = { Day: number }
-- (2026-10-14, GameplayNew emote session) EmoteService: Index 1..6 plays that emote (Shared/Config/EmoteConfig), 0 stops it;
-- no answer (the Player attributes Emote / EmoteAt are the result).
export type EmoteRequest = { Index: number }
-- (2026-11-11, FinalInventory pages build, inv2-data; reference/final_inventory_v2/build/CONTRACT.md §4.6) TitleService:
-- wear the owned title TitleId (Shared/Config/TitleConfig; "" takes the worn one off; Developer only for developers),
-- answered on Notify EquipTitleResult.
export type EquipTitleRequest = { TitleId: string }

------------------------------------------------------------------------------------------------
-- Server -> Client
------------------------------------------------------------------------------------------------

export type MatchStateChanged = {
	MatchId: string,
	Phase: Match.MatchPhase,
	ModeId: string,
	MapId: string,
	PhaseEndsAt: ServerTime?,
	MatchEndsAt: ServerTime?,
	Overtime: boolean,
	Data: { [string]: any }?,
}

export type ScoreEntry = { Id: number, Score: number } -- Id = TeamId or CombatantId

export type MatchScoreUpdated = {
	MatchId: string,
	Hidden: boolean, -- true while the mode hides scores (Turf War)
	Teams: { ScoreEntry },
	Combatants: { ScoreEntry },
}

export type MatchResults = Match.MatchResults

-- Encoded SplatRecords (binary layout owned by Shared/Paint/PaintCodec, Chat 04).
export type PaintSplatBatch = {
	Session: number, -- increments on every PaintReset; stale batches are ignored
	FirstSequence: number,
	Count: number,
	Data: buffer,
}

export type PaintSnapshot = {
	Session: number,
	Sequence: number, -- the last SplatRecord sequence included
	Data: buffer, -- encoded ownership of every registered surface (PaintCodec)
}

export type PaintReset = {
	Session: number,
	Reason: string,
}

export type CharacterStateCorrection = {
	Seq: number, -- the rejected request's Seq (0 for server-initiated corrections)
	State: number, -- authoritative CharacterState.Id
	Reason: string,
}

export type AimSnapshots = {
	Data: buffer, -- packed { CombatantId u16, Yaw i16, Pitch i16 } entries
}

export type ShotFired = {
	ShooterId: CombatantId,
	WeaponId: Combat.WeaponId,
	Origin: Vector3,
	Direction: Vector3,
	Seed: number,
	ServerTime: ServerTime,
	Charge: number?,
	Variant: string?,
}

-- Chat 25 (additive): several ShotFired payloads in one unreliable message; binary layout owned by
-- Shared/Weapons/ShotCodec (decode with ShotCodec.Decode(payload.Data)).
export type ShotsFired = {
	Data: buffer,
}

export type BombEvent = {
	Kind: "Thrown" | "Bounced" | "Exploded" | "Removed",
	BombId: number,
	OwnerId: CombatantId,
	SubWeaponId: Combat.SubWeaponId,
	Position: Vector3,
	Velocity: Vector3?,
	ServerTime: ServerTime,
	FuseEndsAt: ServerTime?,
}

-- To the attacker: hit markers and kill confirmations.
export type CombatFeedback = {
	VictimId: CombatantId,
	Amount: number,
	Killed: boolean,
	Blocked: boolean, -- hit an invulnerable target ("immune" tick)
	Position: Vector3,
	-- (wave H, Chat 30; filled by Chat 32) the hit zone of this hit and the damage dealt after the zone
	-- multiplier, for the CombatTextScreen (nil for sources without zones: ink, splash, environment).
	Zone: Combat.HitZone?,
	Damage: number?,
}

-- To the victim: damage direction and intensity.
export type DamageTaken = {
	AttackerId: CombatantId?,
	Amount: number,
	SourcePosition: Vector3?,
	SourceKind: Combat.DamageSourceKind,
}

export type CombatantEliminated = Combat.EliminationEvent

-- (audit 2026-11-13, Round 4, client_ui_hud #13) The server's own numbers for one splat, sent right after
-- CombatantEliminated to each player who earned from it: the killer (Role "Killer") and each assister (Role "Assist").
-- ServerTime is that CombatantEliminated's own, so a client pairs the two by VictimId + ServerTime. Lines use
-- Modes/KillRewards' Line shape (Kind "Splat" | "Headshot" | "Dominating" | "Assist", Label, Amount); Total is their sum.
-- KillerStreak (the killer's streak after this splat) and FirstSplat (the match's first splat) are set for "Killer" only.
export type SplatPayoutLine = { Kind: string, Label: string, Amount: number }
export type SplatPayout = {
	VictimId: CombatantId,
	ServerTime: ServerTime,
	Role: "Killer" | "Assist",
	Lines: { SplatPayoutLine },
	Total: number,
	KillerStreak: number?,
	FirstSplat: boolean?,
	MatchId: string?,
}

export type SpecialEvent = {
	CombatantId: CombatantId,
	SpecialId: Combat.SpecialId,
	Phase: string, -- special-specific ("Activate", "Rise", "Slam", "Cloud", "End", ...)
	ServerTime: ServerTime,
	Position: Vector3?,
	Data: { [string]: any }?,
}

export type SuperJumpEvent = {
	CombatantId: CombatantId,
	Phase: "Charge" | "Launch" | "Land" | "Cancel",
	From: Vector3?,
	To: Vector3?,
	StartTime: ServerTime,
	LandTime: ServerTime?,
	-- (Chat 28, additive) Charge / Launch: the teammate jumped to (nil = the spawn pad), so the
	-- charge marker can follow a moving teammate; Cancel: why (SuperJumpModel.Reason), for the map.
	TargetCombatantId: CombatantId?,
	Reason: string?,
}

export type ObjectiveUpdated = {
	ObjectiveId: string,
	Kind: string,
	State: { [string]: any },
}

export type Notify = {
	Kind: string, -- UI message kind ("Callout", "Toast", "Banner", ...)
	Text: string?,
	Data: { [string]: any }?,
}

-- (weapon showroom, 2026-10-08) Notify Data of the Robux store (StoreService), by Notify Kind:
-- "StoreCatalog": every bundle as this player sees it; sent on join (and again a few seconds later) and after grants.
export type StoreBundleState = {
	PriceRobux: number?, -- the product's price (GetProductInfo, cached); nil while the product id is 0 or unknown
	OnSale: boolean, -- StartsAt <= now < EndsAt
	Owned: boolean, -- the player owns every skin of the bundle
	Purchasable: boolean, -- on sale, not owned, the product exists
	Giftable: boolean, -- on sale, the gift product exists
}
-- (Shop build, 2026-11-04) ... and the gem packs and today's daily deals: price, whether they can be bought (a product,
-- or Studio test purchases of a product id 0: StudioTest = true) and a deal's ownership; Day = the server's UTC day
-- (ShopCatalog.dayIndex) those deals belong to. Sent again when the UTC day turns.
export type StoreShopState = {
	PriceRobux: number?, -- nil while the product id is 0 or unknown
	Purchasable: boolean,
	Owned: boolean?, -- deals only
	Giftable: boolean?, -- (Shop v2) its gift product exists, or this server runs Studio test purchases
}
-- (Shop v2, shop2-server, 2026-11-11) CRATES & BOOSTS (ShopCatalog Offers): OnSale = false for a crate where paid random
-- items are restricted (PolicyService, D36); Gems = its price.
export type StoreOfferState = { OnSale: boolean, Gems: number }
export type StoreCatalog = {
	Bundles: { [string]: StoreBundleState },
	Packs: { [string]: StoreShopState }?, -- (Shop build) by PackId; (Shop v2) every gem and coin pack
	Deals: { [string]: StoreShopState }?, -- (Shop build) today's, by DealId
	Day: number?, -- (Shop build)
	StudioTest: boolean?, -- (Shop build) this server runs Studio test purchases of product id 0
	Offers: { [string]: StoreOfferState }?, -- (Shop v2) by OfferId
	Policy: { PaidRandomItemsRestricted: boolean }?, -- (Shop v2) PolicyService, fail closed (true until it answers)
}
-- "StoreResult": the answer to a RequestStorePurchase or to its receipt. Refusals: Ok = false with Reason Busy |
-- NotLoaded | UnknownBundle | Unavailable | NotOnSale | AlreadyOwned | NoProduct | NoRecipient | SelfGift |
-- UnknownRecipient | RecipientOwns | TryAgain | TooManyGifts | UpdateFailed | PromptFailed | Failed, and Cancelled
-- when the prompt was closed. A granted purchase: Ok = true, Granted = the new copies' keys (a missing base weapon
-- first), Serials = key -> serial (0 = numbered shortly), Reason = "GiftToken" when it was owned meanwhile and became
-- a gift to send. A gift: Ok = true once delivered to RecipientUserId (in this server or their inbox), else Ok = false,
-- Reason = "GiftKept" (Detail says why) and the buyer keeps the gift: their next Gift request for that bundle sends it
-- without a new purchase.
-- (Shop build, 2026-11-04) Every StoreResult names its request's Kind (a bundle's = its Action). A pack / deal answer:
-- Action "Buy", PackId / DealId; refusals also UnknownPack | UnknownDeal (NotOnSale = not one of today's deals); granted:
-- Gems (a pack's gems, or a deal's RefundGems with Reason "Refunded" when the skin was owned meanwhile) and Balance (the
-- gem balance after it), a deal's Granted / Serials. Simulated = true: a Studio test purchase of a product id 0 (no Robux).
-- (Shop v2, shop2-server, 2026-11-11) An Offer answer: Kind "Offer", Action "Buy", OfferId; Ok = true with Gems = -price (spent),
-- Balance (gems after) and Granted = { Kind = "Crate" | "Consumable", Id, Count }; refusals NotEnough (Need = the gems
-- missing) | Restricted (a crate where PolicyService restricts paid random items) | Full (999 owned) | NotOnSale |
-- UnknownOffer. A coin pack: Coins (coins granted) and CoinBalance (the coin balance after) instead of Gems / Balance.
-- A gift of a deal / pack: Kind "Gift", Action "Gift", DealId / PackId instead of BundleId (+ RecipientName when known);
-- a deal gift receipt whose PendingGift was lost pays the tier's RefundGems: Ok = false, Reason "Refunded", Gems, Balance.
export type StoreOfferGrant = { Kind: "Crate" | "Consumable", Id: string, Count: number }
export type StoreResult = {
	Kind: ("Buy" | "Gift" | "Pack" | "Deal" | "Offer")?, -- (Shop build) always sent
	BundleId: string?,
	PackId: string?, -- (Shop build)
	DealId: string?, -- (Shop build)
	OfferId: string?, -- (Shop v2)
	Action: "Buy" | "Gift", -- (Shop v2) an Offer answer says "Buy"
	Ok: boolean,
	Reason: string?,
	Detail: string?,
	Granted: ({ string } | StoreOfferGrant)?, -- (Shop v2) an offer's grant
	Serials: { [string]: number }?,
	RecipientUserId: number?,
	RecipientName: string?, -- (Shop v2) gifts of deals / packs
	Gems: number?, -- (Shop build) gems granted; (Shop v2) negative = spent on an offer
	Balance: number?, -- (Shop build) the gem balance after the grant
	Coins: number?, -- (Shop v2) coins granted by a coin pack
	CoinBalance: number?, -- (Shop v2) the coin balance after it
	Need: number?, -- (Shop v2) NotEnough: the gems missing
	Simulated: boolean?, -- (Shop build) a Studio test purchase
}
-- "GiftReceived": FromName (a user name) gave this player BundleId; AsToken: they owned it already, so it became a
-- gift for them to send on.
-- (Shop v2, shop2-server, 2026-11-11) Kind ("Bundle" | "Deal" | "Pack") and Id name the gift; a deal / pack gift has no
-- BundleId (11-05 readers skip it); a pack gift says Gems or Coins (granted).
export type GiftReceived = {
	BundleId: string?, -- (Shop v2) bundles only
	Kind: ("Bundle" | "Deal" | "Pack")?, -- (Shop v2)
	Id: string?, -- (Shop v2)
	FromUserId: number,
	FromName: string,
	Granted: { string }?,
	Serials: { [string]: number }?,
	AsToken: boolean?,
	Gems: number?, -- (Shop v2) a gem pack gift
	Coins: number?, -- (Shop v2) a coin pack gift
}
-- (Shop v2, shop2-server, 2026-11-11) "GiftCheck": the answer to a RequestGiftCheck: the loaded players in this server who
-- own the item, by tostring(UserId) (packs: never owned; an unknown item: nobody).
export type GiftCheck = { Kind: string, Id: string, Owned: { [string]: boolean } }

-- (2026-10-13, InkShot Inventory build) Notify Data of the Inventory, by Notify Kind (to the requesting player only):
-- "CrateResult": the answer to a RequestOpenCrate. Ok = true: SessionId of the show (its Notify CrateShow went out just
-- before), StartAt and End in server time (workspace:GetServerTimeNow()); End = StartAt + CrateMath.duration(Count, best,
-- CrateId), the show's end (the results strip leaves 2 s later). Ok = false: Reason Unknown | NotInLobby | BadCount |
-- NotEnough | Busy | Error, and the Notify's Text is the line to show.
export type CrateResult = {
	Ok: boolean,
	Reason: string?,
	CrateId: string?,
	Count: number?,
	SessionId: string?,
	StartAt: ServerTime?,
	End: ServerTime?,
}
-- "UseItemResult": the answer to a RequestUseItem. Until = the boost's new end (unix seconds, like ProfileView.Boosts);
-- Slot = the rerolled quest slot. Reason Unknown | NotLoaded | NotEnough | Capped | NoSlot | QuestDone | NoQuests | Error
-- (the Notify's Text is the line to show).
export type UseItemResult = { Ok: boolean, Reason: string?, ItemId: string?, Until: number?, Slot: number? }
-- (2026-11-11, FinalInventory pages build, inv2-data) "EquipTitleResult": the answer to a RequestEquipTitle (to the player
-- only). Ok: EquippedTitle is saved and the TitleId attributes republished (the PlayerDataSync follows); Reason Malformed |
-- NotLoaded | UnknownTitle | DevelopersOnly | NotOwned | a DataService:Update reason (the Notify's Text is the line to
-- show; a refusal re-sends the profile view).
export type EquipTitleResult = { Ok: boolean, Reason: string?, TitleId: string? }
-- (2026-11-04, Missions build, ms-systems) Notify Data of the Missions screen, to the player only:
-- "MissionClaimResult": the answer to a RequestClaimMission. Coins / Gems = what was paid, Xp = the season-track XP it added,
-- ItemId / Amount = a tier's consumable, crate or title (Duplicate = a title already owned, paid as coins instead). Reason
-- Disabled | NotLoaded | BadSlot | NotDone | AlreadyClaimed | Error (the Notify's Text is the line to show).
export type MissionClaimResult = {
	Ok: boolean,
	Reason: string?,
	Kind: string?,
	Slot: number?,
	Coins: number,
	Gems: number,
	Xp: number,
	ItemId: string?,
	Amount: number?,
	Duplicate: boolean?,
}
-- "MissionsResetResult": the answer to a RequestMissionsReset; Slots = the redrawn daily slots. Reason Disabled | NotLoaded |
-- Stale | AlreadyUsed | NothingToReset | NoReplacement | Error.
export type MissionsResetResult = { Ok: boolean, Reason: string?, Slots: { number } }
-- "MissionComplete": one of the player's daily missions reached its target; nothing is paid until its CLAIM (D3). Text = its
-- quest text; the client shows the Quest Completed banner with "Claim it in Missions".
export type MissionComplete = { Kind: "Daily", Slot: number, Day: number, Title: string, Coins: number, Gems: number }

export type PlayerDataSync = Player.ProfileView

export type RewardLine = { Label: string, Amount: number }

export type RewardGranted = {
	Xp: number,
	Currency: number,
	Lines: { RewardLine },
	LeveledUp: boolean,
}

export type QueueStatus = {
	QueueId: string?,
	State: "Idle" | "Searching" | "Found" | "Joining",
	SearchStartedAt: ServerTime?,
	EstimatedWait: number?,
	Reason: string?, -- why a request was rejected or a search ended (e.g. "ModeUnavailable", "Timeout")
	-- (matchmaking 2026-10-20, reference/matchmaking/build/CONTRACT.md) State: Searching -> Found (a match was formed:
	-- MATCH FOUND!) -> Joining (the server calls the teleport, TeleportDelay 3 s after Found; Reason "TeleportRetry" on a
	-- retry) -> gone (teleported) or Searching + Reason "TeleportFailed" (back to searching with the original start).
	-- New refusal / end reasons: "InRound", "Deployed", "MatchServer", "Cooldown", "RotationRunning", "Full",
	-- "ReserveFailed", "RecordFailed", "NoMatchPlace".
}

export type PartyMember = { UserId: number, DisplayName: string, Ready: boolean }

-- (2026-11-08, party UI; reference/party_ui/build/CHANGES.md) an invite and its seconds left
export type PartyInviteInfo = { UserId: number, ExpiresIn: number }

export type PartyUpdated = {
	PartyId: string?, -- nil = not in a party
	LeaderUserId: number?,
	Members: { PartyMember },
	PendingInviteFrom: number?, -- most recent inviter (kept for compatibility)
	PendingInvites: { number }?, -- every pending inviter's UserId, newest first (filled since 2026-11-08)
	-- (2026-11-08, party UI) each pending invite's seconds left (PendingInvites' order); the party's own live invites (the
	-- invitee's UserId, seconds left); on the resync after a refused request: what was refused
	PendingInviteInfo: { PartyInviteInfo }?,
	SentInvites: { PartyInviteInfo }?,
	Rejected: { Action: string, Reason: string, TargetUserId: number? }?,
}

export type CustomLobbyUpdated = {
	LobbyId: string?,
	HostUserId: number?,
	Settings: Match.MatchSettings?,
	Members: { PartyMember },
	Teams: { [string]: TeamId }?, -- tostring(UserId) -> TeamId
}

export type MatchFound = {
	MatchId: string,
	ModeId: string,
	MapId: string,
	Teleporting: boolean,
	-- (matchmaking 2026-10-20, additive; reference/matchmaking/build/CONTRACT.md) the playlist, players per team (team
	-- modes) and an arcade drop-in into a running match (the arrival screen skips the roster wait)
	QueueId: string?,
	TeamSize: number?,
	JoinInProgress: boolean?,
}

-- (matchmaking 2026-10-20) TeleportData of a matchmaking teleport: a display hint only (it passes through the client;
-- a match server trusts its MemoryStore record). SentAt = the sending server's GetServerTimeNow() at TeleportAsync.
export type MatchTeleportData = {
	Kind: "Match",
	MatchId: string,
	QueueId: string?,
	ModeId: string?,
	MapId: string?,
	TeamSize: number?,
	SentAt: number,
	Late: boolean?, -- an arcade drop-in or a reconnect: the match already runs
	Reconnect: boolean?,
}
export type ReturnTeleportData = { Kind: "Return", FromMatchId: string?, Reason: string?, RewardLine: string? }

-- (Chat 22, additive) Ranked ---------------------------------------------------------------------

-- A visible rank: Tier 0 = unranked (placements); Division is the displayed number (3 = III ... 1 = I).
export type RankedRank = { Tier: number, Division: number, Points: number }

-- One player's ranked outcome for one match (sent in RankedStatus.LastResult after the match).
export type RankedMatchResult = {
	MatchId: string,
	QueueId: string,
	ModeId: string,
	Rated: boolean,
	Reason: string?, -- why it was not rated ("Remake", "Error", "TooShort", "BotsPresent", "Excluded", ...)
	Outcome: ("Win" | "Loss" | "Draw")?,
	Abandoned: boolean,
	Before: RankedRank,
	After: RankedRank,
	PointsDelta: number,
	Promoted: boolean,
	Demoted: boolean,
	TierChanged: boolean,
	Protected: boolean, -- a demotion was prevented by promotion protection
	PlacementPlayed: number,
	PlacementRequired: number,
	JustPlaced: boolean, -- this match completed the placements (After is the placed rank)
	LossForgiven: boolean,
	PenaltySeconds: number?, -- ranked queue lockout applied by this match (abandons)
	RatingDelta: number?, -- hidden rating change; Studio sandbox only (diagnostics)
}

-- The owner's ranked state (sent on join, after every ranked match / abandon, on eligibility changes).
export type RankedStatus = {
	Loaded: boolean,
	SeasonId: number,
	SeasonName: string,
	SeasonState: "Active" | "Extended" | "Preseason",
	SeasonEndsIn: number?, -- seconds (nil when extended)
	Rank: RankedRank,
	Placed: boolean,
	Protection: number, -- rated matches of demotion protection left
	PlacementPlayed: number,
	PlacementRequired: number,
	SeasonMatches: number,
	SeasonWins: number,
	SeasonLosses: number,
	SeasonDraws: number,
	PeakRank: RankedRank?,
	PenaltySeconds: number, -- ranked queue lockout left (0 = none)
	CanQueue: boolean,
	BlockReason: string?, -- RankedConfig.Reasons value when CanQueue is false
	InRankedMatch: boolean,
	Sandbox: boolean, -- Studio sandbox store (nothing persists)
	LastResult: RankedMatchResult?,
}

export type RankedLeaderboardEntry = {
	Rank: number,
	UserId: number,
	DisplayName: string,
	Tier: number,
	Division: number,
	Points: number,
}

export type RankedLeaderboard = {
	SeasonId: number,
	Entries: { RankedLeaderboardEntry },
	Sandbox: boolean,
}

-- (wave H, Chat 30) Rotation (RotationService, Chat 31; Documentation/WAVE_H.md §3-§4.2) ---------------

-- Round: the round runs (players deploy from the lobby); Results: the results screen; Voting: the map
-- vote is open (Vote.EndsAt); Loading: the next map loads (Vote.WinnerMapId is the chosen map).
-- (map voting 2026-10-22) ... and Vote.WinnerOptionId the chosen option (with mode options: the next mode too).
export type RotationPhase = "Round" | "Results" | "Voting" | "Loading"

-- Votes = how many ballots are on this map. (Chat 31, 2026-10-04, additive, integrator request) Voters = the
-- UserIds of the human players whose ballot is on this map now, in vote order (a changed ballot moves to the end
-- of its new map's list; bots never vote); the same list for every recipient. RotationService always sends it
-- (empty when nobody voted for the map). (Chat 39) Required: every producer fills it (RotationMachine, the HUD
-- previews); clients still treat a missing list as {} (VoteModel.voters) for untyped fakes.
-- (map voting 2026-10-22, reference/map_voting/build/CONTRACT.md) An option is a mode on a map (RotationConfig.VoteModes
-- on the lobby rotation; QueueConfig's arcade vote on match servers): Votes / Voters per option, not per map.
export type RotationVoteOption = {
	Id: string, -- the ballot key: "<MapId>:<ModeId>" (e.g. "TidewaterPlaza:TeamDeathmatch"); = MapId on the map-only path
	MapId: string,
	ModeId: string?, -- the mode this card plays ("CaptureTheFlag" | "TeamDeathmatch" | "FreeForAll" ...); nil only on the
	-- rotation's map-only path (RotationConfig.VoteModes = nil, the rollback: the mode is picked after the lock)
	DisplayName: string, -- the MAP's display name ("Tidewater Plaza")
	Replay: boolean?, -- true = the map + mode just played (the REPLAY! tag, D5)
	Votes: number,
	Voters: { number }, -- UserIds, oldest ballot first
}

export type RotationVote = {
	Options: { RotationVoteOption }, -- (map voting 2026-10-22) in VoteModes order: CTF, TDM, FFA (D18)
	EndsAt: ServerTime,
	MyVote: string?, -- per recipient: the option Id this player voted for (the MapId on the map-only path)
	WinnerOptionId: string?, -- (map voting 2026-10-22) set once the vote locked
	WinnerMapId: string?, -- set once the vote locked (= the winner's MapId: the lobby notice, the V1 screen)
}

export type RotationState = {
	Phase: RotationPhase,
	MapId: string,
	ModeId: string,
	RoundEndsAt: ServerTime?,
	Vote: RotationVote?,
	Deployed: boolean, -- per recipient: this player is a combatant in the running round
	-- (map voting 2026-10-22) "Match" = sent by a match server's next-match vote (MatchmakingService.MatchVote); nil = the
	-- lobby rotation (RotationService)
	Source: "Match"?,
}

export type RotationStateChanged = RotationState

return {}
