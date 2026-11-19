--!strict
--[[
	RequestSchemas — strict payload validators (Schema) for the wave H client requests
	(Documentation/WAVE_H.md §4.2; payload types in Types/Net). Each validator checks the shape and the
	contract ranges only (closed tables, finite numbers, integer slots / indices, bounded ids); the owner
	still checks state, ownership, rates and sequences.

		Net.Server.SetValidator("RequestDeploy", RequestSchemas.Validators.RequestDeploy)

	Owners (RotationService: Chat 31, WeaponService: Chat 32, InventoryService: Chat 35) should register
	these (or stricter ones) with their handlers; they all do (the temporary RequestStubService is gone, Chat 39).
	Owner: Chat 30 (wave H contracts).
]]

local Schema = require(script.Parent.Schema)

type Validator = Schema.Validator

local MAX_ID_LENGTH = 64 -- item / skin / map / special ids
local LOADOUT_COUNT = 4
local SLOT_COUNT = 3 -- 1 Primary, 2 Secondary, 3 Utility

local function id(): Validator
	return Schema.string({ minLength = 1, maxLength = MAX_ID_LENGTH })
end

local sequence = Schema.number({ min = 0, integer = true })
local clientTime = Schema.number({ min = 0 })
local slot = Schema.number({ min = 1, max = SLOT_COUNT, integer = true })
local loadoutIndex = Schema.number({ min = 1, max = LOADOUT_COUNT, integer = true })

local RequestSchemas = {}

RequestSchemas.LoadoutCount = LOADOUT_COUNT
RequestSchemas.SlotCount = SLOT_COUNT
RequestSchemas.SlotNames = table.freeze({ "Primary", "Secondary", "Utility" })

RequestSchemas.Validators = table.freeze({
	RequestDeploy = Schema.table({ LoadoutIndex = Schema.optional(loadoutIndex) }),
	RequestMapVote = Schema.table({ MapId = id() }),
	RequestSwitchSlot = Schema.table({ Seq = sequence, Slot = slot, ClientTime = clientTime }),
	RequestReload = Schema.table({ Seq = sequence, Slot = slot, ClientTime = clientTime }),
	RequestSaveLoadout = Schema.table({
		Index = loadoutIndex,
		Primary = id(),
		Secondary = id(),
		Utility = id(),
		Special = id(),
		Skins = Schema.optional(Schema.table({
			Primary = Schema.optional(id()),
			Secondary = Schema.optional(id()),
			Utility = Schema.optional(id()),
		})),
	}),
	RequestSelectLoadout = Schema.table({ Index = loadoutIndex }),
	RequestPurchaseItem = Schema.table({ ItemId = id(), SkinId = Schema.optional(id()) }),
} :: { [string]: Validator })

return RequestSchemas
