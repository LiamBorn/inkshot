--!strict
--[[
	QA/Integration/RemoteFuzz — request fuzzing of every ClientToServer remote on the LIVE server
	(playtest, Server datamodel, through the DevBridge):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "QA/Integration/RemoteFuzz" })

	Every message goes through the real Net pipeline (`Net.Server._Dispatch` with the Studio player:
	envelope checks, rate limiter, the owner's schema validator, the owner's handler), exactly what a
	modified client reaches with `FireServer`:
	  * malformed envelopes (no payload, two payloads, non-table payloads, unknown names, a
	    server-to-client name) are dropped and reported;
	  * every field of a template payload is replaced, one at a time, by hostile values (nil, NaN,
	    +/-inf, huge numbers, wrong types, huge/empty/invalid-UTF-8 strings, deep tables, NaN / huge /
	    zero vectors, CFrames, buffers, Instances); nothing may raise, and every payload that is
	    structurally invalid must be reported to SecurityService;
	  * floods are rate limited without errors;
	  * afterwards the player's record is sane, their loadout and saved settings are unchanged and no
	    server error was logged.
	Safety (the real Studio player is used): every template except the telemetry one is itself rejected
	by the server (uncommitted sequence jumps, ClientTime 0, unknown ids), and templates of persisted requests (loadout, settings) carry
	two independent invalid fields, so no single mutation can make them valid. Rate limiters are
	reset between messages and at the end. Skipped outside a running playtest with a player.
	Owner: Chat 26 (QA).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local QaKit = require(script.Parent.Parent.Support.QaKit)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

type FieldKind = "int" | "number" | "string" | "vector" | "unit" | "bool" | "table"
type Field = { Name: string, Kind: FieldKind, Value: any, Optional: boolean? }
type Template = { Fields: { Field }, Unhandled: boolean? }

local STATE = CharacterState.Id

-- Far beyond any live counter + NetworkConfig.MaxSequenceJump: every stream rejects it as a
-- "SequenceJump" WITHOUT committing it, so the Studio player's own client keeps its sequences.
local UNCOMMITTED_SEQ = 1000000

-- Expected log lines while fuzzing (errors and warnings are both checked).
local ALLOWED_LOG: { string } = {
	"[Security]", -- the rejections this spec provokes are reported (and logged) on purpose
}

local function field(name: string, kind: FieldKind, value: any, optional: boolean?): Field
	return { Name = name, Kind = kind, Value = value, Optional = optional }
end

local READY_SHAPE: Template = { Fields = { field("ClientVersion", "string", "qa-fuzz", true) } }

-- One template per ClientToServer message. Every template is rejected by the live server.
local TEMPLATES: { [string]: Template } = {
	ClientReady = READY_SHAPE,
	RequestCancelSuperJump = READY_SHAPE,
	RequestLeaveQueue = READY_SHAPE,
	MatchLoadedIn = READY_SHAPE, -- (2026-11-08) nothing to do on a server with no match receiver
	RequestPaintSnapshot = READY_SHAPE,
	RequestRespawnNow = READY_SHAPE, -- refused: the Studio player is alive (no respawn pending)
	-- (2026-10-14, GameplayNew slide) an empty payload (Shared/Movement/Slide.validateRequest); at most it grants a slide's
	-- short speed envelope (nothing persisted), refused within the server cooldown or outside a kid state
	RequestSlide = READY_SHAPE,
	RequestCharacterState = {
		Fields = {
			field("Seq", "int", UNCOMMITTED_SEQ),
			field("State", "int", STATE.KidGround),
			field("ClientTime", "number", 0),
		},
	},
	AimUpdate = { Fields = { field("Yaw", "number", 0), field("Pitch", "number", 0) } },
	RequestWeaponFire = {
		Fields = {
			field("Seq", "int", UNCOMMITTED_SEQ),
			field("WeaponId", "string", "InkAK"),
			field("Origin", "vector", Vector3.zero),
			field("Direction", "unit", Vector3.new(0, 0, -1)),
			field("ClientTime", "number", 0),
			field("Charge", "number", 0.5, true),
			field("Variant", "string", "Burst", true),
		},
	},
	RequestWeaponAction = {
		Fields = {
			field("Seq", "int", UNCOMMITTED_SEQ),
			field("WeaponId", "string", "InkAK"),
			field("Action", "string", "EndPrimary"),
			field("ClientTime", "number", 0),
		},
	},
	RequestDodgeRoll = {
		Fields = {
			field("Seq", "int", UNCOMMITTED_SEQ),
			field("Direction", "vector", Vector3.new(1, 0, 0)),
			field("ClientTime", "number", 0),
		},
	},
	RequestThrowBomb = {
		Fields = {
			field("Seq", "int", UNCOMMITTED_SEQ),
			field("SubWeaponId", "string", "InkGrenade"),
			field("Origin", "vector", Vector3.zero),
			field("Direction", "unit", Vector3.new(0, 0, -1)),
			field("ClientTime", "number", 0),
		},
	},
	RequestUseSpecial = {
		Fields = {
			field("Seq", "int", UNCOMMITTED_SEQ),
			field("SpecialId", "string", "TidalSlam"),
			field("ClientTime", "number", 0),
			field("AimDirection", "unit", Vector3.new(0, 0, -1), true),
			field("TargetPosition", "vector", Vector3.zero, true),
		},
	},
	RequestSpecialAction = {
		Fields = {
			field("Seq", "int", UNCOMMITTED_SEQ),
			field("SpecialId", "string", "TidalSlam"),
			field("Action", "string", "Steer"),
			field("ClientTime", "number", 0),
			field("AimDirection", "vector", Vector3.new(0, 0, -1), true),
			field("TargetPosition", "vector", Vector3.zero, true),
		},
	},
	RequestSuperJump = {
		Fields = {
			field("TargetKind", "string", "Combatant"),
			field("TargetCombatantId", "int", 987654, true),
		},
	},
	RequestObjectiveAction = {
		Fields = { field("ObjectiveId", "string", "QaNoSuchObjective"), field("Action", "string", "Drop") },
	},
	-- Persisted: two unknown ids, so one mutation never yields a valid loadout.
	RequestSetLoadout = {
		Fields = {
			field("WeaponId", "string", "QaNoSuchWeapon"),
			field("SubWeaponId", "string", "InkGrenade"),
			field("SpecialId", "string", "QaNoSuchSpecial"),
		},
	},
	-- Persisted: two wrongly typed fields, so one mutation never yields valid settings.
	RequestSaveSettings = {
		Fields = {
			field("Version", "number", "not-a-number"),
			field("MouseSensitivity", "number", 1),
			field("GamepadSensitivity", "number", 1),
			field("TouchSensitivity", "number", 1),
			field("InvertY", "bool", "not-a-bool"),
			field("FieldOfView", "number", 70),
			field("ToggleSquid", "bool", false),
			field("AimAssist", "bool", true),
			field("CameraShake", "number", 1),
			field("MasterVolume", "number", 1),
			field("MusicVolume", "number", 1),
			field("SfxVolume", "number", 1),
			field("GraphicsQuality", "string", "Auto"),
			field("ShowFps", "bool", false),
		},
	},
	-- (2026-10-15, InkShot Settings build: key rebinding) DataService. Persisted (the profile's KeyBinds): two independent
	-- invalid fields, Version "not-a-number" and an unknown key name (both refused by KeyBinds.validateRequest, reported),
	-- so no single mutation can store keys.
	RequestSaveKeyBinds = {
		Fields = {
			field("Version", "int", "not-a-number"),
			field("Binds", "table", { Reload = { "QaNoSuchKey" } }),
		},
	},
	RequestJoinQueue = { Fields = { field("QueueId", "string", "QaNoSuchQueue") } },
	-- (Chat 27B) QUIT MATCH: an unknown match id is refused (NoMatch while idle, WrongMatch in a match).
	RequestLeaveMatch = { Fields = { field("MatchId", "string", "qa-fuzz-no-such-match") } },
	-- (2026-10-12, live fix: map confirmations) an unknown map id is not the active map: ignored (Stale), only logged.
	MapReady = { Fields = { field("MapId", "string", "QaNoSuchMap") } },
	RequestPartyAction = {
		Fields = {
			field("Action", "string", "Kick"),
			field("TargetUserId", "int", 987654321, true),
			field("PartyId", "string", "QaNoSuchParty", true),
		},
	},
	RequestSetReady = { Fields = { field("Ready", "bool", false) } },
	RequestCustomLobbyAction = {
		Fields = {
			field("Action", "string", "Kick"),
			field("Code", "string", "QANOPE", true),
			field("Settings", "table", {}, true),
			field("TargetUserId", "int", 987654321, true),
			field("TeamId", "int", 1, true),
		},
	},
	-- (Chat 25) AnalyticsService telemetry: a valid report only overwrites the player's diagnostics row
	-- until its client's next report (harmless), so this one template is valid on purpose.
	ReportClientDiagnostics = {
		Fields = { field("Fps", "number", 60), field("Ping", "number", 50), field("GraphicsQuality", "string", "Auto", true) },
	},
	DebugCommand = {
		Fields = { field("Command", "string", "QaNoSuchCommand"), field("Args", "table", {}, true) },
	},
	-- (wave H) The owners handle these (RotationService: Chat 31, WeaponService: Chat 32, InventoryService:
	-- Chat 35; RequestSchemas validators or stricter; the temporary RequestStubService is gone since Chat 39).
	-- Owners: keep every template refused by your real handler (unknown ids,
	-- out-of-range indices, uncommitted sequences; two invalid fields for persisted requests). NOTE for
	-- Chat 31: LoadoutIndex is optional, so the "nil" mutation of RequestDeploy is a VALID deploy request.
	RequestDeploy = { Fields = { field("LoadoutIndex", "int", 99, true) } },
	-- (map voting 2026-10-22) the vote screen's { OptionId } (exactly one of OptionId / MapId; an unknown option is
	-- refused by the handler and reported; nil OptionId leaves {}: refused by the validator)
	RequestMapVote = { Fields = { field("OptionId", "string", "QaNoSuchMap:QaNoSuchMode") } },
	RequestSwitchSlot = {
		Fields = {
			field("Seq", "int", UNCOMMITTED_SEQ),
			field("Slot", "int", 1),
			field("ClientTime", "number", 0),
		},
	},
	RequestReload = {
		Fields = {
			field("Seq", "int", UNCOMMITTED_SEQ),
			field("Slot", "int", 1),
			field("ClientTime", "number", 0),
		},
	},
	RequestSaveLoadout = {
		Fields = {
			field("Index", "int", 99),
			field("Primary", "string", "QaNoSuchWeapon"),
			field("Secondary", "string", "QaNoSuchWeapon"),
			field("Utility", "string", "QaNoSuchWeapon"),
			field("Special", "string", "QaNoSuchSpecial"),
			field("Skins", "table", {}, true),
		},
	},
	RequestSelectLoadout = { Fields = { field("Index", "int", 99) } },
	-- (2026-10-14, Equip frame v2) the Equip frame's slots for the next spawn: unknown ids (refused by the handler, nothing
	-- kept), optional Skins / Random tables
	RequestEquipLoadout = {
		Fields = {
			field("Primary", "string", "QaNoSuchWeapon"),
			field("Secondary", "string", "QaNoSuchWeapon"),
			field("Utility", "string", "QaNoSuchWeapon"),
			field("Special", "string", "QaNoSuchSpecial"),
			field("Skins", "table", {}, true),
			field("Random", "table", {}, true),
		},
	},
	RequestPurchaseItem = {
		Fields = { field("ItemId", "string", "QaNoSuchItem"), field("SkinId", "string", "QaNoSuchSkin", true) },
	},
	-- (weapon showroom, 2026-10-08) StoreService. Persisted (a gift writes PendingGift) and money: two independent
	-- invalid fields, an unknown Kind (refused by the validator) and an unknown bundle (refused by the handler), so no
	-- single mutation can open a purchase prompt or touch the profile. (Shop build, 2026-11-04) The gem pack / daily deal
	-- ids ride along: unknown ids, never valid together with the unknown Kind (nor with each other: one id per Kind).
	-- (Shop v2, shop2-server, 2026-11-11) The gem offer id rides along the same way (Kind "Offer" spends gems).
	RequestStorePurchase = {
		Fields = {
			field("Kind", "string", "QaNoSuchKind"),
			field("BundleId", "string", "QaNoSuchBundle"),
			field("PackId", "string", "QaNoSuchPack", true),
			field("DealId", "string", "QaNoSuchDeal", true),
			field("OfferId", "string", "QaNoSuchOffer", true),
			field("RecipientUserId", "int", 987654321, true),
		},
	},
	-- (Shop v2, shop2-server, 2026-11-11) StoreService's gift picker check: read-only (a Notify answer), and the unknown
	-- Kind is refused by the validator whatever the Id.
	RequestGiftCheck = { Fields = { field("Kind", "string", "QaNoSuchKind"), field("Id", "string", "QaNoSuchItem") } },
	-- (2026-10-13, weapons screen build, helper S) InventoryService. Persisted (the profile's Passives): two independent
	-- invalid fields, an unknown weapon (refused UnknownItem, reported) and an unknown passive id (UnknownPassive), so no
	-- single mutation can equip anything.
	RequestSetPassives = {
		Fields = {
			field("ItemId", "string", "QaNoSuchItem"),
			field("Passives", "table", { "QaNoSuchPassive" }),
		},
	},
	-- (weapons screen build) the profile's Seen: an unknown key is ignored by the server (nothing is written), and no
	-- field mutation can name a real skin or passive.
	RequestMarkSeen = { Fields = { field("Keys", "table", { "QaNoSuch:Key" }) } },
	-- (2026-10-13, InkShot Inventory build, helper S) CrateService. Persisted (it spends crates): two independent invalid
	-- fields, an unknown crate (refused Unknown by the handler, reported) and Count 99 (refused by the validator), so no
	-- single mutation can open anything.
	RequestOpenCrate = { Fields = { field("CrateId", "string", "QaNoSuchCrate"), field("Count", "int", 99) } },
	-- (Inventory build) ConsumableService. Persisted (it spends an item): an unknown item (refused Unknown, reported) and
	-- Slot 99 (refused by the validator); no field mutation can name a real item.
	RequestUseItem = { Fields = { field("ItemId", "string", "QaNoSuchItem"), field("Slot", "int", 99, true) } },
	-- (2026-10-30, Lobby Minimal W3) InventoryService. Persisted (SkinByGun + loadout slots): an unknown gun (refused
	-- UnknownItem, reported) and an unknown skin; no single field mutation can wear a real skin.
	RequestWearSkin = { Fields = { field("ItemId", "string", "QaNoSuchItem"), field("SkinId", "string", "QaNoSuchSkin") } },
	-- (2026-11-08, FinalWeapons FAVORITE) InventoryService. Persisted (the profile's Favorites): two independent invalid
	-- fields, an unknown gun (refused UnknownItem, reported) and a wrongly typed On (refused by the validator), so no single
	-- mutation can favourite a real gun.
	RequestSetFavorite = { Fields = { field("ItemId", "string", "QaNoSuchItem"), field("On", "bool", "not-a-bool") } },
	-- (2026-11-04, Missions build, ms-systems) MissionsService. Persisted (a claim pays): two independent invalid fields, an
	-- unknown Kind and Slot 99 (both refused by the validator), so no single mutation can claim anything.
	RequestClaimMission = { Fields = { field("Kind", "string", "QaNoSuchKind"), field("Slot", "int", 99) } },
	-- (Missions build) Persisted (RESET redraws the dailies): Day 1 (1970-01-02) is refused Stale by the handler (only today's
	-- UTC day resets), and no hostile value is today's day.
	RequestMissionsReset = { Fields = { field("Day", "int", 1) } },
	-- (2026-10-14, GameplayNew quick melee) WeaponService/Melee: ClientTime 0 is refused (ClockSkew, checked before the
	-- Seq, so nothing is committed) and Seq 1000000 is a SequenceJump: no single mutation starts a swing.
	RequestMelee = {
		Fields = {
			field("Seq", "int", UNCOMMITTED_SEQ),
			field("ClientTime", "number", 0),
			field("Direction", "unit", Vector3.new(0, 0, -1)),
		},
	},
	-- (2026-10-14, GameplayNew emote session) EmoteService: Index 99 is refused by its validator (0..6). Cosmetic only
	-- (Player attributes), nothing persisted.
	RequestEmote = { Fields = { field("Index", "int", 99) } },
	-- (2026-11-11, FinalInventory pages build, inv2-data) TitleService. Persisted (EquippedTitle): an unknown title (refused
	-- UnknownTitle by the handler) and an extra field (refused by the closed validator). Two independent invalid fields, so
	-- no single mutation is valid: { TitleId = "" } alone would take the Studio player's worn title off.
	RequestEquipTitle = {
		Fields = { field("TitleId", "string", "QaNoSuchTitle"), field("QaExtra", "string", "QaNotAField", true) },
	},
}

type Mutation = { Name: string, Make: () -> any }

local function nested(depth: number): any
	local root: any = {}
	local current: any = root
	for _ = 1, depth do
		local child = {}
		current.x = child
		current = child
	end
	return root
end

local MUTATIONS: { Mutation } = {
	{ Name = "nil", Make = function(): any
		return nil
	end },
	{ Name = "NaN", Make = function(): any
		return 0 / 0
	end },
	{ Name = "+inf", Make = function(): any
		return math.huge
	end },
	{ Name = "-inf", Make = function(): any
		return -math.huge
	end },
	{ Name = "-1", Make = function(): any
		return -1
	end },
	{ Name = "0", Make = function(): any
		return 0
	end },
	{ Name = "0.5", Make = function(): any
		return 0.5
	end },
	{ Name = "1e308", Make = function(): any
		return 1e308
	end },
	{ Name = "-1e308", Make = function(): any
		return -1e308
	end },
	{ Name = "emptyString", Make = function(): any
		return ""
	end },
	{ Name = "longString", Make = function(): any
		return string.rep("A", 100000)
	end },
	{ Name = "invalidUtf8", Make = function(): any
		return "\255\254\253"
	end },
	{ Name = "true", Make = function(): any
		return true
	end },
	{ Name = "emptyTable", Make = function(): any
		return {}
	end },
	{ Name = "array", Make = function(): any
		return { 1, 2, 3 }
	end },
	{ Name = "deepTable", Make = function(): any
		return nested(64)
	end },
	{ Name = "vectorNaN", Make = function(): any
		return Vector3.new(0 / 0, 0, 0)
	end },
	{ Name = "vectorInf", Make = function(): any
		return Vector3.new(math.huge, 0, 0)
	end },
	{ Name = "vectorHuge", Make = function(): any
		return Vector3.new(1e30, -1e30, 1e30)
	end },
	{ Name = "vectorZero", Make = function(): any
		return Vector3.zero
	end },
	{ Name = "cframe", Make = function(): any
		return CFrame.new(1, 2, 3)
	end },
	{ Name = "buffer", Make = function(): any
		return buffer.create(64)
	end },
	{ Name = "instance", Make = function(): any
		return Workspace
	end },
	{ Name = "color", Make = function(): any
		return Color3.new(1, 0, 0)
	end },
	{ Name = "enum", Make = function(): any
		return Enum.KeyCode.A
	end },
}

local function isNumber(value: any): boolean
	return type(value) == "number"
end

local function finite(value: number): boolean
	return value == value and value ~= math.huge and value ~= -math.huge
end

-- True when `value` can never be a valid value for a field of this kind.
local function definitelyInvalid(kind: FieldKind, optional: boolean, value: any): boolean
	if value == nil then
		return not optional
	end
	if kind == "int" then
		return not isNumber(value) or not finite(value) or math.floor(value) ~= value
	elseif kind == "number" then
		return not isNumber(value) or not finite(value)
	elseif kind == "string" then
		return type(value) ~= "string" or #value > 50000 or utf8.len(value) == nil
	elseif kind == "vector" or kind == "unit" then
		if typeof(value) ~= "Vector3" then
			return true
		end
		local v = value :: Vector3
		if not (finite(v.X) and finite(v.Y) and finite(v.Z)) then
			return true
		end
		return v.Magnitude > 1e20 or (kind == "unit" and math.abs(v.Magnitude - 1) > 0.05)
	elseif kind == "bool" then
		return type(value) ~= "boolean"
	elseif kind == "table" then
		return type(value) ~= "table"
	end
	return false
end

local function build(template: Template, override: Field?, value: any): { [string]: any }
	local payload: { [string]: any } = {}
	for _, entry in template.Fields do
		if override ~= nil and entry.Name == override.Name then
			payload[entry.Name] = value
		elseif type(entry.Value) == "table" then
			payload[entry.Name] = table.clone(entry.Value)
		else
			payload[entry.Name] = entry.Value
		end
	end
	return payload
end

local function sortedNames(): { string }
	local names: { string } = {}
	for name, definition in Remotes do
		if definition.Direction == "ClientToServer" then
			table.insert(names, name)
		end
	end
	table.sort(names)
	return names
end

return function(t: TestKit.Context)
	local player = Players:GetPlayers()[1]
	if not QaKit.live() or player == nil then
		t.skip("remote fuzzing (needs a running playtest with a player)", function() end)
		return
	end

	local services = QaKit.services({ "CharacterService", "DataService", "InventoryService", "MatchService", "SecurityService" })
	local CharacterService = services.CharacterService
	local SecurityService = services.SecurityService
	local server = Net.Server

	local capture: QaKit.LogCapture? = nil
	local loadoutBefore: any = nil
	local settingsBefore: any = nil
	local phaseBefore: string? = nil

	local function violations(): number
		return SecurityService:GetViolationCount(player)
	end

	-- Dispatches one message; returns (raised error or nil, violations reported by it).
	local function send(name: string, ...: any): (string?, number)
		server._RemovePlayer(player) -- fresh token buckets: the validators, not the limiter, must answer
		local before = violations()
		local args = table.pack(...)
		local ok, err = pcall(function(): string?
			server._Dispatch(player, name, table.unpack(args, 1, args.n))
			return nil
		end)
		local raised: string? = if ok then nil else tostring(err)
		return raised, violations() - before
	end

	t.beforeEach(function()
		if capture == nil then
			-- Right after Play the profile may still be loading: compare settings only once it is in.
			QaKit.waitFor(function(): boolean
				return services.DataService:IsLoaded(player)
			end, 15)
			capture = QaKit.captureLog()
			loadoutBefore = table.clone(services.InventoryService:GetLoadout(player))
			local view = services.DataService:GetView(player)
			settingsBefore = if view ~= nil and view.Settings ~= nil then table.clone(view.Settings) else nil
			phaseBefore = services.MatchService:GetPhase()
		end
	end)

	t.it("has a fuzz template for every ClientToServer remote (new remotes must be added here)", function()
		local missing: { string } = {}
		for _, name in sortedNames() do
			if TEMPLATES[name] == nil then
				table.insert(missing, name)
			end
		end
		t.expect(missing).toEqual({})
	end)

	t.it("drops and reports malformed envelopes without raising", function()
		local errors: { string } = {}
		local unreported: { string } = {}
		local function check(label: string, name: string, ...: any)
			local err, reported = send(name, ...)
			if err ~= nil then
				table.insert(errors, label .. ": " .. err)
			elseif reported < 1 then
				table.insert(unreported, label)
			end
		end
		for _, name in sortedNames() do
			check(name .. " no payload", name)
			check(name .. " two payloads", name, {}, {})
			check(name .. " nil payload", name, nil)
			check(name .. " number payload", name, 1)
			check(name .. " string payload", name, "x")
			check(name .. " vector payload", name, Vector3.one)
			check(name .. " instance payload", name, Workspace)
			check(name .. " buffer payload", name, buffer.create(8))
		end
		check("unknown message", "QaNoSuchRemote", {})
		check("server-to-client message", "MatchStateChanged", {})
		t.expect(errors).toEqual({})
		t.expect(unreported).toEqual({})
	end)

	t.it("rejects every hostile field value without raising, and reports the invalid ones", function()
		local errors: { string } = {}
		local unreported: { string } = {}
		local sent = 0
		for _, name in sortedNames() do
			local template = TEMPLATES[name]
			if template == nil then
				continue
			end
			-- Extra unknown fields and non-string keys.
			local extra = build(template, nil, nil)
			extra.QaUnexpected = true
			local mixed: any = build(template, nil, nil)
			mixed[1] = "array part"
			for _, case in { { Label = "extra field", Payload = extra }, { Label = "non-string key", Payload = mixed } } do
				local label: string = case.Label
				local err, reported = send(name, case.Payload)
				sent += 1
				if err ~= nil then
					table.insert(errors, string.format("%s %s: %s", name, label, err))
				elseif reported < 1 and not template.Unhandled then
					table.insert(unreported, name .. " " .. label)
				end
			end
			for _, entry in template.Fields do
				for _, mutation in MUTATIONS do
					local value = mutation.Make()
					local err, reported = send(name, build(template, entry, value))
					sent += 1
					if err ~= nil then
						table.insert(errors, string.format("%s.%s=%s: %s", name, entry.Name, mutation.Name, err))
					elseif
						reported < 1
						and not template.Unhandled
						and definitelyInvalid(entry.Kind, entry.Optional == true, value)
					then
						table.insert(unreported, string.format("%s.%s=%s", name, entry.Name, mutation.Name))
					end
				end
			end
		end
		t.expect(sent > 1000).toBe(true)
		t.expect(errors).toEqual({})
		t.expect(unreported).toEqual({})
	end)

	t.it("rate limits floods without raising", function()
		server._RemovePlayer(player)
		local before = SecurityService:GetViolationCount(player, "Net.RateLimit")
		local errors: { string } = {}
		for _, name in { "RequestWeaponFire", "AimUpdate", "RequestCharacterState", "RequestSuperJump" } do
			local template = TEMPLATES[name]
			for _ = 1, 300 do
				local payload = build(template, nil, nil)
				local ok, err = pcall(function(): string?
					server._Dispatch(player, name, payload)
					return nil
				end)
				if not ok then
					table.insert(errors, name .. ": " .. tostring(err))
					break
				end
			end
		end
		server._RemovePlayer(player)
		t.expect(errors).toEqual({})
		-- 4 x 300 messages against bursts of at most 30: most of them must have been limited.
		t.expect(SecurityService:GetViolationCount(player, "Net.RateLimit") - before > 800).toBe(true)
	end)

	t.it("leaves the player intact: sane record, same loadout and settings, same phase, no server errors", function()
		task.wait(0.5) -- let deferred work (replication, spawned handlers) run
		server._RemovePlayer(player)
		local combatant = CharacterService:GetCombatantByPlayer(player)
		t.expect(combatant).never.toBeNil()
		t.expect(QaKit.recordProblems(combatant.Id)).toEqual({})
		local position = CharacterService:GetPosition(combatant.Id)
		if position ~= nil then
			t.expect(QaKit.finiteVector(position)).toBe(true)
		end
		t.expect(services.InventoryService:GetLoadout(player)).toEqual(loadoutBefore)
		local view = services.DataService:GetView(player)
		local settingsAfter = if view ~= nil and view.Settings ~= nil then table.clone(view.Settings) else nil
		t.expect(settingsAfter).toEqual(settingsBefore)
		-- Still idle (Waiting and Lobby alternate on their own with the number of humans) or unchanged.
		local phaseAfter = services.MatchService:GetPhase()
		local idle = { Waiting = true, Lobby = true }
		t.expect(phaseAfter == phaseBefore or (idle[phaseAfter] == true and idle[phaseBefore or ""] == true)).toBe(true)
		-- Forget the suspicion this spec raised (Chat 24: counts stay, the score and level reset).
		SecurityService:ResetPlayer(player)
		t.expect(select(2, SecurityService:GetSuspicion(player))).toBe("Clean")
		local active = capture :: QaKit.LogCapture
		active:Stop()
		capture = nil
		t.expect(active:Problems(ALLOWED_LOG)).toEqual({})
	end)
end
